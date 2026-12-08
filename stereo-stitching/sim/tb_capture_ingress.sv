`timescale 1ns/1ps
module tb_capture_ingress;
 reg pclk=0,clk=0;always #20 pclk=~pclk;always #5 clk=~clk;
 reg rst=0,vs=1,href=0;reg [7:0] byte_data=0;
 wire tv,tr,ce;wire [42:0] token;wire ss,sd,sb,wv;wire [27:0] addr;wire [255:0] data;wire [2:0] code;
 wire [1:0] busy,lw,rw,ld,rd;wire dv,pc;wire [31:0] pairs,drops,repeats,skew;
 reg ready=0,ack=0;integer delay_count=0,seed=427,words=0,good=0,bad=0,id=1,x,y,k;
 reg [15:0] pixel,expected;
 camera_ready_stream #(.FIFO_ADDR_BITS(4)) cap(rst,pclk,clk,1'b1,vs,href,byte_data,tr,tv,token,ce);
 camera_frame_ingress #(.SRC_W(64),.SRC_H(3),.SLOT_STRIDE(28'h1000))
   ingress(clk,rst,tv,tr,token,ce,busy[0],lw,ss,sd,sb,wv,ready,addr,data,ack,1'b0,code);
 stereo_frame_slots slots(clk,rst,{1'b0,ss},{1'b0,sd},{1'b0,sb},32'd0,1'b0,
   busy,lw,rw,ld,rd,dv,pc,pairs,drops,repeats,skew);
 always @(negedge clk) if(rst) ready=($unsigned($random(seed))%3!=0);
 always @(posedge clk) begin
  if(!rst) begin ack<=0;delay_count=0;words=0;good=0;bad=0;end
  else begin
   ack<=0;
   if(wv && ready) begin
    if(addr!==lw*4096+words*32) $fatal(1,"DVP to DDR address");
    for(k=0;k<16;k=k+1) begin
     expected=(id*256)^((words*16+k)*2);
     if(data[k*16+:16]!==expected) $fatal(1,"DVP data order word=%0d lane=%0d got=%h expected=%h",words,k,data[k*16+:16],expected);
    end
    words=words+1;delay_count=4;
   end else if(delay_count>0) begin delay_count=delay_count-1;if(delay_count==0) ack<=1;end
   if(sd) begin if(sb) bad=bad+1;else good=good+1;end
  end
 end
 task send_byte;
 input h;input [7:0] d;
 begin @(negedge pclk);href=h;byte_data=d;end
 endtask
 task start_frame;
 begin
  repeat(10) @(negedge pclk);vs=0;href=0;
  repeat(2) @(negedge pclk);
 end
 endtask
 task line;
 input integer row;input odd;
 begin
  for(x=0;x<64;x=x+1) begin
   pixel=(id*256)^(row*64+x);send_byte(1,pixel[15:8]);send_byte(1,pixel[7:0]);
  end
  if(odd) send_byte(1,8'haa);
  send_byte(0,0);repeat(4) @(negedge pclk);
 end
 endtask
 initial begin
  repeat(4) @(negedge pclk);rst=1;
  start_frame();for(y=0;y<3;y=y+1) line(y,0);
  send_byte(0,0);vs=1;repeat(100) @(negedge clk);
  if(good!=1 || bad || words!=6 || ce || busy[0] || slots.pending!=1) $fatal(1,"good capture end-to-end");
  // A first-line odd byte must reach storage as a frame error, retaining the old good pending frame.
  id=2;words=0;start_frame();line(0,1);vs=1;repeat(100) @(negedge clk);
  if(!ce || bad!=1 || good!=1 || busy[0] || slots.pending!=1) $fatal(1,"odd line error propagation");
  @(negedge pclk);rst=0;vs=1;href=0;repeat(4) @(negedge pclk);id=3;rst=1;
  start_frame();for(y=0;y<3;y=y+1) line(y,0);send_byte(0,0);vs=1;
  repeat(100) @(negedge clk);
  if(good!=1 || bad || words!=6 || ce) $fatal(1,"capture reset recovery");
  id=4;words=0;start_frame();line(0,0);line(1,0);line(2,1);vs=1;
  repeat(100) @(negedge clk);
  if(!ce || bad!=1 || good!=1 || busy[0]) $fatal(1,"final line odd byte published");
  $display("PASS capture ingress: DVP bytes -> CDC FIFO -> ready stream -> allocated frame writes; first/final-line odd-byte rejection and reset recovery");$finish;
 end
 initial begin #1000000;$fatal(1,"watchdog");end
endmodule

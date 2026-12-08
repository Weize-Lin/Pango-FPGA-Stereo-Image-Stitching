`timescale 1ns/1ps
module tb_packer_full;
 reg clk=0;always #5 clk=~clk;
 reg rst=0,start=0,tv=0;wire ready,busy,wv,fd,fb;wire [27:0] addr;wire [255:0] data;wire [2:0] code;
 reg [42:0] token=0;reg wr=0,ack=0,end_sent=0;integer delay_count=0,received=0,words=0,cycles=0,k,rawindex;
 reg [15:0] expected;
 frame_pixel_packer dut(clk,rst,start,28'h100000,1'b0,tv,ready,token,busy,wv,wr,addr,data,ack,1'b0,fd,fb,code);
 always @(negedge clk) if(rst) begin
  wr=(cycles%5!=0);
  tv=(!end_sent && received<=1280*720 && busy);
  token=(received==1280*720) ? {1'b0,1'b1,1'b0,12'd720,12'd0,16'd0} : {2'b00,(received==0),12'(received/1280),12'(received%1280),16'(received^16'ha55a)};
 end
 always @(posedge clk) if(rst) begin
  cycles=cycles+1;ack<=0;
  if(tv && ready) begin if(token[41]) end_sent=1;else received=received+1;end
  if(wv && wr) begin
   if(addr!==28'h100000+words*32) $fatal(1,"full frame address");
   for(k=0;k<16;k=k+1) begin
    rawindex=(words*16+k)*2;expected=rawindex^16'ha55a;
    if(data[k*16+:16]!==expected) $fatal(1,"full frame data word=%0d lane=%0d",words,k);
   end
   if(delay_count!=0) $fatal(1,"outstanding");
   words=words+1;delay_count=3;
  end else if(delay_count>0) begin delay_count=delay_count-1;if(delay_count==0) ack<=1;end
  #1;if(fd) begin
   if(fb || code || received!=1280*720 || words!=28800 || delay_count!=0) $fatal(1,"full frame count/state");
   $display("PASS full packer: 921600 raw pixels -> 460800 retained pixels / 28800 acknowledged words in %0d clocks",cycles);$finish;
  end
 end
 initial begin
  repeat(3) @(negedge clk);rst=1;start=1;
  @(negedge clk);start=0;
 end
 initial begin #20000000;$fatal(1,"watchdog");end
endmodule

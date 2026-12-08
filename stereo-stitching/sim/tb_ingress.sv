`timescale 1ns/1ps
module tb_ingress;
 reg clk=0;always #5 clk=~clk;
 reg rst=0,tv=0,fe=0,boundary=0;reg [42:0] token=0;reg [31:0] ts=0;
 wire tr,ss,sd,sb,wv,wr;wire [27:0] addr;wire [255:0] data;wire [2:0] code;
 wire [1:0] busy,lw,rw,ld,rd;wire dv,pc;wire [31:0] pairs,drops,repeats,skew;
 reg ack=0;integer ack_delay=0,seed=792,words=0,completed=0,rejected=0,i,j,id,waits;
 reg hold_ack=0,ready=0;reg [1:0] writing_slot;
 camera_frame_ingress #(.SRC_W(64),.SRC_H(3),.BASE_ADDR(28'h20000),.SLOT_STRIDE(28'h1000),.WATCHDOG_CYCLES(100))
   ingress(clk,rst,tv,tr,token,fe,busy[0],lw,ss,sd,sb,wv,ready,addr,data,ack,1'b0,code);
 stereo_frame_slots #(.MAX_SKEW(10)) slots(clk,rst,{1'b0,ss},{1'b0,sd},{1'b0,sb},ts,boundary,
   busy,lw,rw,ld,rd,dv,pc,pairs,drops,repeats,skew);
 always @(negedge clk) begin ready=($unsigned($random(seed))%3!=0);ts=ts+1;end
 always @(posedge clk) if(rst) begin
  ack<=0;
  if(wv && ready) begin
   if(ack_delay!=0) $fatal(1,"outstanding overlap");
   if(!busy[0] || addr<28'h20000+lw*4096 || addr>=28'h20000+lw*4096+192) $fatal(1,"write outside allocated slot");
   ack_delay=3;words=words+1;
  end else if(ack_delay>0 && !hold_ack) begin ack_delay=ack_delay-1;if(ack_delay==0) ack<=1;end
  if(sd) begin if(sb) rejected=rejected+1;else completed=completed+1;end
 end
 task send;
 input integer x,y;input sof;
 begin
  @(negedge clk);tv=1;token={sof,12'(y),12'(x),16'(id*256+y*64+x)};
   #1;waits=0;
  while(!tr) begin @(negedge clk);#1;waits=waits+1;if(waits>100) $fatal(1,"ingress stalled");end
  @(posedge clk);#2;@(negedge clk);tv=0;
 end
 endtask
 task end_frame;
 begin
  @(negedge clk);tv=1;token={1'b0,1'b1,1'b0,12'd3,12'd0,16'd0};#1;
  while(!tr) begin @(negedge clk);#1;end
  @(posedge clk);#2;@(negedge clk);tv=0;
 end
 endtask
 initial begin
  repeat(3) @(negedge clk);rst=1;
  id=0;send(15,2,0);if(busy[0]) $fatal(1,"started without SOF");
  for(id=1;id<=3;id=id+1) begin
   for(j=0;j<3;j=j+1) for(i=0;i<64;i=i+1) send(i,j,i==0&&j==0);
   end_frame();
   repeat(6) @(negedge clk);
   if(busy[0] || completed!=id || rejected!=0) $fatal(1,"complete frame publication busy=%b complete=%0d expected=%0d rejected=%0d code=%0d",busy,completed,id,rejected,code);
  end
  if(drops!=2 || slots.pending!=1 || dv || words!=18) $fatal(1,"pending replacement state");
  id=4;send(0,0,1);send(2,0,0);repeat(6) @(negedge clk);
  if(rejected!=1 || completed!=3 || drops!=3 || busy[0]) $fatal(1,"bad frame publication");
  id=5;for(j=0;j<3;j=j+1) for(i=0;i<64;i=i+1) send(i,j,i==0&&j==0);
   end_frame();
  repeat(6) @(negedge clk);
  if(completed!=4 || rejected!=1 || words!=24 || drops!=4) $fatal(1,"ingress recovery");
  id=6;send(0,0,1);repeat(120) @(negedge clk);
  if(rejected!=2 || busy[0] || completed!=4 || code!=7) $fatal(1,"missing pixels/EOF watchdog");
  id=7;hold_ack=1;
  for(i=0;i<31;i=i+1) send(i,0,i==0);
  repeat(120) @(negedge clk);
  if(!busy[0] || rejected!=2 || ack_delay==0) $fatal(1,"watchdog released an outstanding write");
  hold_ack=0;repeat(12) @(negedge clk);
  if(busy[0] || rejected!=3 || code!=7) $fatal(1,"watchdog did not drain outstanding write");
  id=8;for(j=0;j<3;j=j+1) for(i=0;i<64;i=i+1) send(i,j,i==0&&j==0);
  end_frame();repeat(6) @(negedge clk);
  if(completed!=5 || rejected!=3 || busy[0]) $fatal(1,"watchdog recovery");
  $display("PASS ingress: %0d words, %0d complete frames, %0d bad; SOF allocation, slot address bounds, replacement, recovery",words,completed,rejected);$finish;
 end
 initial begin #1000000;$fatal(1,"watchdog");end
endmodule

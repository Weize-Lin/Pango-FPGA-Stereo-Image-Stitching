`timescale 1ns/1ps
module tb_stereo_capture_full;
 reg clk=0,lc=0,rc=0;always #5 clk=~clk;always #6.734 lc=~lc;always #6.720 rc=~rc;
 reg rst=0,lv=1,lh=0,rv=1,rh=0,boundary=0;reg [7:0] lb=0,rb=0;
 wire mv,dv,changed;reg mr=0,ack=0;wire [27:0] addr,lbase,rbase;wire [255:0] data;
 wire [31:0] pairs,drops,repeats,skew;wire [1:0] ce;wire [2:0] le,re;
 integer seed=931,delay_count=0,cam,wordno,k,writes[0:1],cycles=0,first_cycle=-1;
 reg [15:0] expected;
 stereo_capture_writer dut(clk,rst,lc,lv,lh,lb,rc,rv,rh,rb,2'b11,boundary,
   mv,mr,addr,data,ack,1'b0,dv,changed,lbase,rbase,pairs,drops,repeats,skew,ce,le,re);
 always @(negedge clk) if(rst) mr=($unsigned($random(seed))%4!=0);
 always @(posedge clk) if(rst) begin
  cycles=cycles+1;ack<=0;
  if(ce || le || re) $fatal(1,"full camera capture error ce=%b left=%0d right=%0d",ce,le,re);
  if(mv && mr) begin
   if(delay_count!=0 || addr[4:0]!=0) $fatal(1,"memory handshake");
   cam=addr>=28'h300000;wordno=(addr%28'h100000)/32;
   if(addr!=(cam?28'h300000:0)+writes[cam]*32 || wordno>=28800) $fatal(1,"full stereo address");
   for(k=0;k<16;k=k+1) begin
    expected=16'((wordno*16+k)*2)^(cam?16'h5aa5:16'ha55a);
    if(data[k*16+:16]!==expected) $fatal(1,"full stereo payload cam=%0d word=%0d lane=%0d",cam,wordno,k);
   end
   writes[cam]=writes[cam]+1;delay_count=2+($unsigned($random(seed))%7);
   if(first_cycle<0) first_cycle=cycles;
  end else if(delay_count>0) begin delay_count=delay_count-1;if(delay_count==0) ack<=1;end
 end
 task left_frame;
 integer x,y;reg [15:0] p;
 begin
  repeat(10) @(negedge lc);lv=0;repeat(2) @(negedge lc);
  for(y=0;y<720;y=y+1) begin
   for(x=0;x<1280;x=x+1) begin
    p=16'(y*1280+x)^16'ha55a;@(negedge lc);lh=1;lb=p[15:8];@(negedge lc);lb=p[7:0];
   end
   @(negedge lc);lh=0;repeat(739) @(negedge lc);
  end
  @(negedge lc);lv=1;
 end
 endtask
 task right_frame;
 integer x,y;reg [15:0] p;
 begin
  repeat(11) @(negedge rc);rv=0;repeat(2) @(negedge rc);
  for(y=0;y<720;y=y+1) begin
   for(x=0;x<1280;x=x+1) begin
    p=16'(y*1280+x)^16'h5aa5;@(negedge rc);rh=1;rb=p[15:8];@(negedge rc);rb=p[7:0];
   end
   @(negedge rc);rh=0;repeat(739) @(negedge rc);
  end
  @(negedge rc);rv=1;
 end
 endtask
 initial begin
  writes[0]=0;writes[1]=0;repeat(4) @(negedge clk);rst=1;
  fork left_frame();right_frame();join
  repeat(200) @(negedge clk);
  if(writes[0]!=28800 || writes[1]!=28800 || dut.slot_busy || dut.slots.pending!=3 || drops || dv) $fatal(1,"full stereo completion");
  @(negedge clk);boundary=1;@(negedge clk);boundary=0;
  if(!dv || pairs!=1 || lbase!=0 || rbase!=28'h300000) $fatal(1,"full stereo publication");
  $display("PASS full stereo capture: 2x1280x720 raw frames, 57600 checked/acknowledged words, no capture overflow, one atomic pair, %0d storage clocks",cycles-first_cycle);$finish;
 end
 initial begin #40000000;$fatal(1,"watchdog");end
endmodule

`timescale 1ns/1ps
module tb_write_arbiter;
 reg clk=0;always #5 clk=~clk;
 reg rst=0;reg [1:0] valid=0;wire [1:0] ready,complete,error;
 reg [27:0] la=0,ra=28'h8000000;reg [255:0] ld=0,rd=256'h80000000;
 wire mv;reg mr=0,ack=0,ackerr=0;wire [27:0] ma;wire [255:0] md;
 reg immediate=0,force_stall=0;wire done=ack || (immediate && mv && mr);
 wire fault=ackerr || (immediate && mv && ma[5]);
 stereo_write_arbiter dut(clk,rst,valid,ready,la,ra,ld,rd,complete,error,mv,mr,ma,md,done,fault);
 integer seed=781,phase=0,cycles=0,delay_count=0,accepted=0,finished=0,counts[0:1],last_owner=-1;
 reg outstanding=0,selected,expected_error,stalled=0;reg [27:0] ea,sa;reg [255:0] ed,sd;
 reg [1:0] last_complete;
 always @(negedge clk) if(rst) begin
  if(phase==1) valid=3;
  else if(phase==2) valid=$random(seed);
  else valid=0;
  mr=force_stall?0:($unsigned($random(seed))%4!=0);
 end
 always @(posedge clk) if(rst) begin
  cycles=cycles+1;ack<=0;ackerr<=0;
  if(ready!=0) begin
   if(outstanding || (ready!=1 && ready!=2) || !(|(ready&valid))) $fatal(1,"bad client grant");
   selected=ready[1];ea=selected?ra:la;ed=selected?rd:ld;
   if(phase==1 && last_owner==int'(selected)) $fatal(1,"round robin starvation");
   last_owner=selected;outstanding=1;accepted=accepted+1;
   if(selected) begin ra<=ra+32;rd<=rd+1;end else begin la<=la+32;ld<=ld+1;end
  end
  if(stalled && (!mv || ma!==sa || md!==sd)) $fatal(1,"memory request changed under backpressure");
  stalled=mv && !mr;sa=ma;sd=md;
  if(mv && mr) begin
   if(!outstanding || ma!==ea || md!==ed) $fatal(1,"memory payload routing");
   expected_error=ma[5];
   if(!immediate) delay_count=2+($unsigned($random(seed))%8);
  end else if(delay_count>0) begin
   delay_count=delay_count-1;if(delay_count==0) begin ack<=1;ackerr<=expected_error;end
  end
  #1;if(complete!=0) begin
   if(!outstanding || complete!==(selected?2'b10:2'b01) || error!==(expected_error?complete:2'b00)) $fatal(1,"completion routing");
   counts[selected]=counts[selected]+1;outstanding=0;finished=finished+1;
  end
 end
 initial begin
  counts[0]=0;counts[1]=0;
  repeat(3) @(negedge clk);rst=1;phase=1;
  repeat(1000) @(negedge clk);
  phase=0;repeat(30) @(negedge clk);
  if(outstanding || accepted!=finished || counts[0]<10 || counts[1]<10) $fatal(1,"fairness/drain");
  phase=2;repeat(10000) @(negedge clk);
  phase=0;repeat(30) @(negedge clk);immediate=1;
  phase=1;last_owner=-1;repeat(1000) @(negedge clk);
  phase=0;repeat(30) @(negedge clk);
  if(outstanding || accepted!=finished) $fatal(1,"final drain");
  @(negedge clk);rst=0;#1;if(mv || ready || complete) $fatal(1,"reset");
  $display("PASS write arbiter: %0d completed requests, left=%0d right=%0d; fair grants, backpressure, delayed/immediate completion, errors",finished,counts[0],counts[1]);$finish;
 end
 initial begin #1000000;$fatal(1,"watchdog");end
endmodule

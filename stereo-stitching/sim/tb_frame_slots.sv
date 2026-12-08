`timescale 1ns/1ps
module tb_frame_slots;
 reg clk=0;always #5 clk=~clk;
 reg rst=0;reg [1:0] start=0,done=0,bad=0;reg [31:0] ts=0;reg boundary=0;
 wire [1:0] busy,lw,rw,ld,rd;wire dv,change;wire [31:0] pairs,drops,repeats,skew;
 stereo_frame_slots #(.MAX_SKEW(10)) dut(clk,rst,start,done,bad,ts,boundary,busy,lw,rw,ld,rd,dv,change,pairs,drops,repeats,skew);
 integer checks=0,i,c,seed=89121;reg [1:0] oldl,oldr;reg oldv;
 task tick;
 input [1:0] s,d,b;input integer t;input f;
 begin
  @(negedge clk);oldl=ld;oldr=rd;oldv=dv;start=s;done=d;bad=b;ts=t;boundary=f;
  @(posedge clk);#1;
  if(!f && ({ld,rd,dv}!={oldl,oldr,oldv})) $fatal(1,"display changed mid-frame");
  if(change && !f) $fatal(1,"change without boundary");
  if(dv && skew>10) $fatal(1,"accepted excessive skew");
  for(c=0;c<2;c=c+1) begin
   if(dut.ws[c]>2 || dut.ps[c]>2 || dut.ds[c]>2) $fatal(1,"slot range");
   if(dut.active[c] && dut.pending[c] && dut.ws[c]==dut.ps[c]) $fatal(1,"write/pending collision");
   if(dut.active[c] && dv && dut.ws[c]==dut.ds[c]) $fatal(1,"write/display collision");
   if(dut.pending[c] && dv && dut.ps[c]==dut.ds[c]) $fatal(1,"pending/display collision");
  end
  checks=checks+1;
 end
 endtask
 initial begin
  repeat(3) @(negedge clk);rst=1;
  tick(1,0,0,100,0);tick(2,0,0,105,0);tick(0,1,0,0,0);tick(0,0,0,0,1);
  if(dv || repeats!=1) $fatal(1,"partial pair");
  tick(0,2,0,0,1);if(!dv || !change || pairs!=1 || skew!=5) $fatal(1,"first pair");
  tick(3,0,0,200,0);if(lw==ld || rw==rd) $fatal(1,"active display reused");
  tick(0,3,1,0,1);if(change || drops!=1 || pairs!=1) $fatal(1,"bad frame accepted");
  tick(1,0,0,300,0);tick(0,1,0,0,1);
  if(change || drops!=2 || dut.pending!=1) $fatal(1,"older skewed frame not discarded");
  tick(2,0,0,306,0);tick(0,2,0,0,1);
  if(!change || pairs!=2 || skew!=6) $fatal(1,"skew recovery");
  tick(3,0,0,400,0);tick(3,0,0,405,0);if(drops!=4) $fatal(1,"busy starts not counted");
  tick(0,3,0,0,0);tick(3,0,0,500,0);tick(0,3,0,0,0);
  if(drops!=6) $fatal(1,"pending replacement");
  tick(0,0,0,0,1);if(!change || pairs!=3) $fatal(1,"latest complete pair");
  tick(1,0,0,32'hfffffffc,0);tick(2,0,0,3,0);tick(0,3,0,0,1);
  if(!change || skew!=7) $fatal(1,"timestamp wrap");
  for(i=0;i<20000;i=i+1)
   tick($random(seed),$random(seed),$random(seed),i*3,($unsigned($random(seed))%7==0));
  @(negedge clk);rst=0;#1;if(dv || busy || pairs || drops || repeats) $fatal(1,"reset");
  $display("PASS frame slots: %0d cycles; atomic pairs, ownership, bad frames, replacement, skew, wrap, random events",checks);$finish;
 end
 initial begin #1000000;$fatal(1,"watchdog");end
endmodule

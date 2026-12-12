`timescale 1ns/1ps
module tb_stereo_capture;
 reg clk=0,lc=0,rc=0;always #5 clk=~clk;always #20 lc=~lc;always #23 rc=~rc;
 reg rst=0,lv=1,lh=0,rv=1,rh=0,boundary=0;reg [7:0] lb=0,rb=0;
 wire mv,dv,changed;reg mr=0,ack=0,ackerr=0;wire [27:0] addr,lbase,rbase;wire [255:0] data;
 wire [31:0] pairs,drops,repeats,skew;wire [1:0] ce;wire [2:0] le,re;
 stereo_capture_writer #(.SRC_W(64),.SRC_H(3),.FIFO_ADDR_BITS(5),
   .SLOT_STRIDE(28'h1000),.RIGHT_BASE(28'h3000),.MAX_SKEW(1000),.WATCHDOG_CYCLES(10000)) dut(
   clk,rst,lc,lv,lh,lb,rc,rv,rh,rb,2'b11,boundary,mv,mr,addr,data,ack,ackerr,
   dv,changed,lbase,rbase,pairs,drops,repeats,skew,ce,le,re);
 reg [255:0] mem[0:767];integer writes[0:1],ids[0:1],seed=813,delay_count=0,cam,slot,wordno,k,n=0;
 reg inject_error=0,pending_error=0,stalled=0;reg [27:0] sa;reg [255:0] sd;
 reg [15:0] expected;reg [27:0] oldl,oldr;reg oldv;
 always @(negedge clk) if(rst) mr=($unsigned($random(seed))%4!=0);
 always @(posedge clk) if(rst) begin
   ack<=0;ackerr<=0;
   if(stalled && (!mv || addr!==sa || data!==sd)) $fatal(1,"memory request changed");
   stalled=mv && !mr;sa=addr;sd=data;
   if(mv && mr) begin
    if(delay_count!=0 || addr[4:0]!=0 || addr>=28'h6000) $fatal(1,"memory protocol/address");
    cam=(addr>=28'h3000);slot=(addr%28'h3000)/4096;wordno=(addr%4096)/32;
    if(wordno>=6 || !dut.slot_busy[cam] || (dv && addr[27:12]==(cam?rbase[27:12]:lbase[27:12]))) $fatal(1,"slot ownership");
    for(k=0;k<16;k=k+1) begin
     expected=(ids[cam]*256)^((wordno*16+k)*2)^(cam?16'h8000:0);
     if(data[k*16+:16]!==expected) $fatal(1,"camera/data mix cam=%0d word=%0d lane=%0d got=%h expected=%h",cam,wordno,k,data[k*16+:16],expected);
    end
    mem[addr/32]=data;writes[cam]=writes[cam]+1;delay_count=2+($unsigned($random(seed))%7);
    pending_error=inject_error && cam==1;
   end else if(delay_count>0) begin
    delay_count=delay_count-1;if(delay_count==0) begin ack<=1;ackerr<=pending_error;end
   end
   oldl=lbase;oldr=rbase;oldv=dv;
   #1;
   if(!boundary && {lbase,rbase,dv}!={oldl,oldr,oldv}) $fatal(1,"display changed outside boundary");
   if(ce) $fatal(1,"unexpected capture overflow/odd byte");
   n=n+1;
 end
 task left_frame;
 input integer id;
 integer x,y;reg [15:0] p;
 begin
  ids[0]=id;repeat(10) @(negedge lc);lv=0;lh=0;repeat(2) @(negedge lc);
  for(y=0;y<3;y=y+1) begin
   for(x=0;x<64;x=x+1) begin
    p=(id*256)^(y*64+x);@(negedge lc);lh=1;lb=p[15:8];@(negedge lc);lb=p[7:0];
   end
   @(negedge lc);lh=0;repeat(4) @(negedge lc);
  end
  @(negedge lc);lv=1;
 end
 endtask
 task right_frame;
 input integer id;
 integer x,y;reg [15:0] p;
 begin
  ids[1]=id;repeat(11) @(negedge rc);rv=0;rh=0;repeat(2) @(negedge rc);
  for(y=0;y<3;y=y+1) begin
   for(x=0;x<64;x=x+1) begin
    p=16'h8000^(id*256)^(y*64+x);@(negedge rc);rh=1;rb=p[15:8];@(negedge rc);rb=p[7:0];
   end
   @(negedge rc);rh=0;repeat(4) @(negedge rc);
  end
  @(negedge rc);rv=1;
 end
 endtask
 task settle;
 begin repeat(100) @(negedge clk);if(dut.slot_busy || dut.arbiter.state!=0) $fatal(1,"did not drain");end
 endtask
 task swap;
 begin @(negedge clk);boundary=1;@(negedge clk);boundary=0;end
 endtask
 initial begin
  writes[0]=0;writes[1]=0;ids[0]=0;ids[1]=0;
  repeat(4) @(negedge clk);rst=1;
  fork left_frame(1);right_frame(1);join
  settle();if(dv || writes[0]!=6 || writes[1]!=6) $fatal(1,"first frame capture");
  swap();if(!dv || pairs!=1 || lbase!=0 || rbase!=28'h3000 || skew>1000) $fatal(1,"first atomic pair");
  fork left_frame(2);right_frame(2);join
  settle();swap();if(pairs!=2 || lbase!=28'h1000 || rbase!=28'h4000) $fatal(1,"second pair");
  left_frame(3);settle();swap();if(pairs!=2 || repeats!=1 || lbase!=28'h1000) $fatal(1,"missing right must repeat");
  inject_error=1;right_frame(3);settle();inject_error=0;
  if(re!=3 || !dut.slots.pending[0] || dut.slots.pending[1]) $fatal(1,"failed right write published");
  fork left_frame(4);right_frame(4);join
  settle();swap();if(pairs!=3 || drops<2 || le!=0 || re!=0) $fatal(1,"recovery pair");
  for(cam=0;cam<2;cam=cam+1) for(wordno=0;wordno<6;wordno=wordno+1) for(k=0;k<16;k=k+1) begin
   expected=16'h0400^((wordno*16+k)*2)^(cam?16'h8000:0);
   if(mem[((cam?rbase:lbase)/32)+wordno][k*16+:16]!==expected) $fatal(1,"displayed frame contents");
  end
  $display("PASS stereo capture: %0d storage clocks, left=%0d/right=%0d words, %0d atomic pairs; unrelated PCLKs, backpressure, missing camera, write error, recovery",n,writes[0],writes[1],pairs);$finish;
 end
 initial begin #1000000;$fatal(1,"watchdog");end
endmodule

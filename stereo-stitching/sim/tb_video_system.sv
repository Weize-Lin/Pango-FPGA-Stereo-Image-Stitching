`timescale 1ns/1ps
module tb_video_system;
 reg sc=0,pc=0,lc=0,rc=0;always #5 sc=~sc;always #7 pc=~pc;always #20 lc=~lc;always #23 rc=~rc;
 reg rst=0,lv=1,lh=0,rv=1,rh=0;reg [7:0] lb=0,rb=0;reg [1:0] requested=0;
 wire wv,rvld,de,hs,vs;reg wr=0,rr=0,wdone=0,rdone=0;wire [27:0] wa,ra;wire [255:0] wd;reg [255:0] rd=0;
 wire [15:0] pixel;wire [31:0] pairs,drops,repeats,skew,missing;wire [1:0] ce;wire [2:0] le,re;
 stereo_video_system #(.SRC_W(64),.SRC_H(8),.OVERLAP(8),.FIFO_ADDR_BITS(5),
  .SLOT_STRIDE(28'h1000),.RIGHT_BASE(28'h3000),.MAX_SKEW(1000),
  .H_ACTIVE(64),.H_FRONT(8),.H_SYNC(4),.H_BACK(16),.V_ACTIVE(8),.V_FRONT(2),.V_SYNC(2),.V_BACK(6)) dut(
  rst,sc,pc,lc,lv,lh,lb,rc,rv,rh,rb,2'b11,requested,
  wv,wr,wa,wd,wdone,1'b0,rvld,rr,ra,rdone,1'b0,rd,de,hs,vs,pixel,
  pairs,drops,repeats,skew,missing,ce,le,re);
 integer source_generation=1,display_generation=1;
 reg [255:0] mem[0:767];integer wdelay=0,rdelay=0,seed=632,writes=0,reads=0;reg [27:0] raddr;
 function [15:0] scene;
 input integer cam,x,y,generation;
 begin scene={5'(x),6'(y*2+(cam?7:3)+(generation-1)*8),5'(x^y)};end
 endfunction
 always @(negedge sc) if(rst) begin wr=($unsigned($random(seed))%4!=0);rr=($unsigned($random(seed))%3!=0);end
 always @(posedge sc) if(rst) begin
  wdone<=0;rdone<=0;
  if(ce || le || re) $fatal(1,"capture/write fault");
  if(wv && wr) begin
   if(wdelay || wa>=28'h6000 || wa[4:0]) $fatal(1,"write protocol");
   mem[wa/32]=wd;wdelay=2+($unsigned($random(seed))%5);writes=writes+1;
  end else if(wdelay>0) begin wdelay=wdelay-1;if(wdelay==0) wdone<=1;end
  if(rvld && rr) begin
   if(rdelay || ra>=28'h6000 || ra[4:0]) $fatal(1,"read protocol");
   raddr=ra;rdelay=2+($unsigned($random(seed))%5);reads=reads+1;
  end else if(rdelay>0) begin rdelay=rdelay-1;if(rdelay==0) begin rd<=mem[raddr/32];rdone<=1;end end
 end
 task left_frame;
 integer x,y;reg [15:0] p;
 begin
  repeat(10) @(negedge lc);lv=0;repeat(2) @(negedge lc);
  for(y=0;y<8;y=y+1) begin
   for(x=0;x<64;x=x+1) begin
    p=scene(0,x/2,y,source_generation);@(negedge lc);lh=1;lb=p[15:8];@(negedge lc);lb=p[7:0];
   end
   @(negedge lc);lh=0;repeat(4) @(negedge lc);
  end
  @(negedge lc);lv=1;
 end
 endtask
 task right_frame;
 integer x,y;reg [15:0] p;
 begin
  repeat(11) @(negedge rc);rv=0;repeat(2) @(negedge rc);
  for(y=0;y<8;y=y+1) begin
   for(x=0;x<64;x=x+1) begin
    p=scene(1,x/2+24,y,source_generation);@(negedge rc);rh=1;rb=p[15:8];@(negedge rc);rb=p[7:0];
   end
   @(negedge rc);rh=0;repeat(4) @(negedge rc);
  end
  @(negedge rc);rv=1;
 end
 endtask
 integer frame=-1,mode=0,checks=0,xx,yy,source_y,origin,vl,vr,a,pl,pr,r,g,b;reg [31:0] baseline_missing;
 reg [15:0] exp[0:1];reg [2:0] sig[0:1];reg compare[0:1];
 always @(posedge pc) if(rst) begin
  xx=dut.display.x;yy=dut.display.y;
  if(xx==0 && yy==0) begin frame=frame+1;display_generation=(pairs>=2)?2:1;if(frame==3) baseline_missing=missing;end
  if(xx==0 && yy==8) mode=requested;
  origin=mode==2?32:24;
  source_y=(yy-2)*2;vl=(xx<32 && yy>=2 && yy<6);vr=(xx>=origin && xx<origin+32 && yy>=2 && yy<6);
  a=0;if(!vl && vr) a=256;else if(vl && vr) a=mode==1?(xx>=28?256:0):(xx-24)*256/7;
  pl=vl?scene(0,xx,source_y,display_generation):0;pr=vr?scene(1,xx-origin+24,source_y,display_generation):0;
  r=((((pl>>11)&31)*(256-a)+((pr>>11)&31)*a+128)>>8);
  g=((((pl>>5)&63)*(256-a)+((pr>>5)&63)*a+128)>>8);
  b=(((pl&31)*(256-a)+(pr&31)*a+128)>>8);
  #1;
  if(compare[1]) begin
   if({de,hs,vs,pixel}!=={sig[1],exp[1]}) $fatal(1,"video system pixel mismatch frame=%0d x=%0d y=%0d mode=%0d got=%h expected=%h",frame,xx,yy,mode,pixel,exp[1]);
   checks=checks+1;
  end
  exp[1]=exp[0];sig[1]=sig[0];compare[1]=compare[0];
  exp[0]=(xx<64 && yy<8)?16'((r<<11)|(g<<5)|b):0;
  sig[0]={(xx<64 && yy<8),(xx>=72 && xx<76),(yy>=10 && yy<12)};
  compare[0]=frame>=3 && frame<=8;
 end
 initial begin
  exp[0]=0;exp[1]=0;sig[0]=0;sig[1]=0;compare[0]=0;compare[1]=0;
  repeat(4) @(negedge sc);rst=1;
  fork left_frame();right_frame();join
  wait(frame==3);@(negedge pc);requested=1;source_generation=2;
  fork
   left_frame();
   right_frame();
  join_none
  wait(frame==4);@(negedge pc);requested=2;
  wait(frame==9);repeat(4) @(negedge pc);
  if(writes!=64 || pairs!=2 || drops || missing!=baseline_missing || checks<9900) $fatal(1,"system coverage/stability writes=%0d pairs=%0d drops=%0d underflows=%0d",writes,pairs,drops,missing-baseline_missing);
  $display("PASS video system: DVP -> frame writes -> shared memory -> paired line prefetch -> three-mode output; %0d checked clocks, %0d writes/%0d reads, aspect-preserving row sampling, concurrent next-frame capture, no active-frame underflow",checks,writes,reads);$finish;
 end
 initial begin #500000;$fatal(1,"watchdog");end
endmodule

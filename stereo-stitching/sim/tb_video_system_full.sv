`timescale 1ns/1ps
module tb_video_system_full;
 reg sc=0,pc=0,lc=0,rc=0;always #5 sc=~sc;always #6.734 pc=~pc;always #6.734 lc=~lc;always #6.720 rc=~rc;
 reg rst=0,lv=1,lh=0,rv=1,rh=0;reg [7:0] lb=0,rb=0;
 wire wv,rvld,de,hs,vs;reg wr=0,rr=0,wdone=0,rdone=0;wire [27:0] wa,ra;wire [255:0] wd;reg [255:0] rd=0;
 wire [15:0] pixel;wire [31:0] pairs,drops,repeats,skew,missing;wire [1:0] ce;wire [2:0] le,re;
 stereo_video_system dut(rst,sc,pc,lc,lv,lh,lb,rc,rv,rh,rb,2'b11,2'b00,
  wv,wr,wa,wd,wdone,1'b0,rvld,rr,ra,rdone,1'b0,rd,de,hs,vs,pixel,pairs,drops,repeats,skew,missing,ce,le,re);
 reg [255:0] mem[0:196607];integer wdelay=0,rdelay=0,seed=821,writes=0,reads=0;reg [27:0] raddr;
 function [15:0] scene;
 input integer cam,x,y;
 begin scene={5'(x>>4),6'((y>>3)+(cam?2:0)),5'((x>>4)^(y>>4))};end
 endfunction
 always @(negedge sc) if(rst) begin wr=($unsigned($random(seed))%4!=0);rr=($unsigned($random(seed))%3!=0);end
 always @(posedge sc) if(rst) begin
  wdone<=0;rdone<=0;
  if(ce || le || re) $fatal(1,"full video capture fault");
  if(wv && wr) begin
   if(wdelay || wa>=28'h600000 || wa[4:0]) $fatal(1,"write protocol");
   mem[wa/32]=wd;wdelay=2+($unsigned($random(seed))%5);writes=writes+1;
  end else if(wdelay>0) begin wdelay=wdelay-1;if(wdelay==0) wdone<=1;end
  if(rvld && rr) begin
   if(rdelay || ra>=28'h600000 || ra[4:0]) $fatal(1,"read protocol");
   raddr=ra;rdelay=2+($unsigned($random(seed))%5);reads=reads+1;
  end else if(rdelay>0) begin rdelay=rdelay-1;if(rdelay==0) begin rd<=mem[raddr/32];rdone<=1;end end
 end
 task left_frame;
 integer x,y;reg [15:0] p;
 begin
  repeat(10) @(negedge lc);lv=0;repeat(2) @(negedge lc);
  for(y=0;y<720;y=y+1) begin
   for(x=0;x<1280;x=x+1) begin p=scene(0,x/2,y);@(negedge lc);lh=1;lb=p[15:8];@(negedge lc);lb=p[7:0];end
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
   for(x=0;x<1280;x=x+1) begin p=scene(1,x/2+576,y);@(negedge rc);rh=1;rb=p[15:8];@(negedge rc);rb=p[7:0];end
   @(negedge rc);rh=0;repeat(739) @(negedge rc);
  end
  @(negedge rc);rv=1;
 end
 endtask
 integer frame=-1,checks=0,active_checks=0,xx,yy,source_y,vl,vr,a,pl,pr,r,g,b,f;reg [31:0] baseline_missing;
 reg [15:0] exp[0:1];reg [2:0] sig[0:1];reg compare[0:1];
 always @(posedge pc) if(rst) begin
  xx=dut.display.x;yy=dut.display.y;
  if(xx==0 && yy==0) begin frame=frame+1;if(frame==2) baseline_missing=missing;end
  if(frame==2) begin
   source_y=(yy-180)*2;vl=(xx<640 && yy>=180 && yy<540);vr=(xx>=576 && xx<1216 && yy>=180 && yy<540);
   a=0;if(!vl && vr) a=256;else if(vl && vr) a=(xx-576)*256/63;
   pl=vl?scene(0,xx,source_y):0;pr=vr?scene(1,xx,source_y):0;
   r=((((pl>>11)&31)*(256-a)+((pr>>11)&31)*a+128)>>8);
   g=((((pl>>5)&63)*(256-a)+((pr>>5)&63)*a+128)>>8);
   b=(((pl&31)*(256-a)+(pr&31)*a+128)>>8);
  end else begin r=0;g=0;b=0;end
  #1;
  if(compare[1]) begin
   if({de,hs,vs,pixel}!=={sig[1],exp[1]}) $fatal(1,"full system pixel mismatch x=%0d y=%0d got=%h expected=%h",xx,yy,pixel,exp[1]);
   checks=checks+1;
   if(de) begin
    active_checks=active_checks+1;
    $fwrite(f,"%c%c%c",{pixel[15:11],pixel[15:13]},{pixel[10:5],pixel[10:9]},{pixel[4:0],pixel[4:2]});
   end
  end
  exp[1]=exp[0];sig[1]=sig[0];compare[1]=compare[0];
  exp[0]=(xx<1280 && yy<720)?16'((r<<11)|(g<<5)|b):0;
  sig[0]={(xx<1280 && yy<720),(xx>=1390 && xx<1430),(yy>=725 && yy<730)};
  compare[0]=frame==2;
 end
 initial begin
  f=$fopen("system_panorama.ppm","wb");$fwrite(f,"P6\n1280 720\n255\n");
  exp[0]=0;exp[1]=0;sig[0]=0;sig[1]=0;compare[0]=0;compare[1]=0;
  repeat(4) @(negedge sc);rst=1;
  fork left_frame();right_frame();join
  wait(frame==3);repeat(4) @(negedge pc);$fclose(f);
  if(writes!=57600 || pairs!=1 || drops || missing!=baseline_missing || active_checks!=921600 || checks!=1237500)
   $fatal(1,"full system coverage/stability writes=%0d pairs=%0d drops=%0d underflows=%0d active=%0d clocks=%0d",writes,pairs,drops,missing-baseline_missing,active_checks,checks);
  $display("PASS full video system: 2x1280x720 DVP -> 57600 writes -> paired frames -> line cache -> 921600 exact 720p canvas pixels, centered 1216x360 panorama, no active-frame underflow; %0d read words",reads);$finish;
 end
 initial begin #60000000;$fatal(1,"watchdog");end
endmodule

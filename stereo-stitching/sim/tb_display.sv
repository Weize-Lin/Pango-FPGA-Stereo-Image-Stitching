`timescale 1ns/1ps
module tb_display;
 reg sc=0,pc=0;always #5 sc=~sc;always #7 pc=~pc;
 reg rst=0;reg [1:0] requested=0;wire boundary,mv,de,hs,vs;wire [27:0] ma;wire [15:0] rgb;wire [31:0] missing;
 reg mr=0,ack=0,error=0;reg [255:0] md=0;reg [27:0] lb=28'h10000,rb=28'h20000;
 stereo_display #(.IMAGE_W(32),.IMAGE_H(8),.OVERLAP(8),.DY(2),
  .H_ACTIVE(64),.H_FRONT(8),.H_SYNC(4),.H_BACK(16),.V_ACTIVE(8),.V_FRONT(2),.V_SYNC(2),.V_BACK(6))
  dut(rst,pc,sc,requested,boundary,1'b1,lb,rb,mv,mr,ma,ack,error,md,de,hs,vs,rgb,missing);
 integer generation=0,delay_count=0,seed=997,k,row,col,read_words=0;
 reg [27:0] pending_addr;reg pending_error,late_once=0;
 function [15:0] scene;
 input [27:0] base;input integer y,x;
 begin scene={5'((base>>12)+x+y),6'((base>>8)+2*y+x),5'(x^y^(base>>12))};end
 endfunction
 always @(negedge sc) if(rst) mr=($unsigned($random(seed))%3!=0);
 always @(posedge sc) if(rst) begin
  ack<=0;error<=0;
  if(boundary) begin generation=generation+1;lb<=28'h10000+generation*4096;rb<=28'h20000+generation*4096;end
  if(mv && mr) begin
   if(delay_count) $fatal(1,"multiple reads");pending_addr=ma;delay_count=2+($unsigned($random(seed))%4);read_words=read_words+1;
   if(generation==4 && ma<28'h20000 && ((ma%4096)/64)==2) delay_count=200;
   if(generation==5 && ma<28'h20000 && ((ma%4096)/64)==0 && !late_once) begin delay_count=5000;late_once=1;end
   pending_error=(generation==2 && ma<28'h20000 && ((ma%4096)/64)==3);
  end else if(delay_count>0) begin
   delay_count=delay_count-1;
   if(delay_count==0) begin
    row=(pending_addr%4096)/64;col=(pending_addr%64)/2;
    for(k=0;k<16;k=k+1) md[k*16+:16]<=scene(pending_addr&28'hffff000,row,col+k);
    ack<=1;error<=pending_error;
   end
  end
 end
 integer frame=-1,expected_mode=0,checks=0,xx,yy,origin,ry,lv,rv,a,pl,pr,r,g,b;
 reg [15:0] expected[0:1];reg [2:0] signals[0:1];reg compare[0:1];integer fmeta[0:1],xmeta[0:1],ymeta[0:1],blank_rows=0,recovered_rows=0;reg black_line=0;
 reg [27:0] expected_lb,expected_rb;reg [31:0] initial_missing=0;
 always @(posedge pc) if(rst) begin
  xx=dut.x;yy=dut.y;
  if(xx==0 && yy==0) begin
   frame=frame+1;expected_lb=lb;expected_rb=rb;
   if(frame==1) initial_missing=missing;
  end
  if(xx==0 && yy==8) expected_mode=requested;
  origin=(expected_mode==2)?32:24;ry=(expected_mode==2)?yy:yy-2;
  lv=(xx<32 && yy<8);rv=(xx>=origin && xx<origin+32 && ry>=0 && ry<8);
  if(frame==2 && yy==3) lv=0;
  a=0;if(!lv && rv) a=256;
  else if(lv && rv) a=(expected_mode==1)?((xx>=28)?256:0):((xx-24)*256/7);
  pl=lv?scene(expected_lb,yy,xx):0;pr=rv?scene(expected_rb,ry,xx-origin):0;
  r=((((pl>>11)&31)*(256-a)+((pr>>11)&31)*a+128)>>8);
  g=((((pl>>5)&63)*(256-a)+((pr>>5)&63)*a+128)>>8);
  b=(((pl&31)*(256-a)+(pr&31)*a+128)>>8);
  #1;
  if(compare[1]) begin
   if({de,hs,vs,rgb}!=={signals[1],expected[1]}) $fatal(1,"display x=%0d y=%0d frame=%0d mode=%0d got=%h expected=%h",xx,yy,frame,expected_mode,rgb,expected[1]);
   checks=checks+1;
  end
  if(fmeta[1]==4 && signals[1][2]) begin
   if(xmeta[1]==0) begin black_line=(rgb==0);if(black_line) blank_rows=blank_rows+1;else if(blank_rows>0) recovered_rows=recovered_rows+1;end
   if(rgb!==(black_line?16'd0:expected[1])) $fatal(1,"late line mixed/stale pixels row=%0d x=%0d",ymeta[1],xmeta[1]);
  end
  if((fmeta[1]==5 || fmeta[1]==6) && signals[1][2] && rgb!==0) $fatal(1,"late first line did not blank whole frame");
  if(fmeta[1]==7 && {de,hs,vs,rgb}!=={signals[1],expected[1]}) $fatal(1,"late prefetch did not recover cleanly frame=%0d row=%0d x=%0d generation=%0d got=%h expected=%h",frame,ymeta[1],xmeta[1],generation,rgb,expected[1]);
  fmeta[1]=fmeta[0];xmeta[1]=xmeta[0];ymeta[1]=ymeta[0];fmeta[0]=frame;xmeta[0]=xx;ymeta[0]=yy;
  expected[1]=expected[0];signals[1]=signals[0];compare[1]=compare[0];
  expected[0]=(xx<64 && yy<8)?16'((r<<11)|(g<<5)|b):0;
  signals[0]={(xx<64 && yy<8),(xx>=72 && xx<76),(yy>=10 && yy<12)};
  compare[0]=(frame>=1 && frame<=3);
  if(dut.swap_done && (dut.left_base!==lb || dut.right_base!==rb)) $fatal(1,"incoherent frame descriptor");
 end
 initial begin
  expected[0]=0;expected[1]=0;signals[0]=0;signals[1]=0;compare[0]=0;compare[1]=0;fmeta[0]=-1;fmeta[1]=-1;xmeta[0]=0;xmeta[1]=0;ymeta[0]=0;ymeta[1]=0;
  repeat(4) @(negedge sc);rst=1;
  wait(frame==1);@(negedge pc);requested=1;
  wait(frame==2);@(negedge pc);requested=2;
  wait(frame==4);repeat(4) @(negedge pc);
  if(missing-initial_missing!=32) $fatal(1,"read-error missing count");
  wait(frame==8);repeat(4) @(negedge pc);
  if(checks<4900 || blank_rows<1 || blank_rows>=8 || recovered_rows<1) $fatal(1,"display coverage/missing pixels checks=%0d missing=%0d",checks,missing-initial_missing);
  $display("PASS display: %0d checked clocks, %0d read words; coherent frame CDC, three modes, DY, line prefetch, read error, missed line/frame deadlines and recovery",checks,read_words);$finish;
 end
 initial begin #500000;$fatal(1,"watchdog");end
endmodule

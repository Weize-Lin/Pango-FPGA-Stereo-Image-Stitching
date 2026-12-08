`timescale 1ns/1ps
module tb_stereo;
 reg clk=0;always #5 clk=~clk;
 reg rst=0,vin=0,hi=0,vi=0,lv=0,rv=0;
 reg [15:0] l=0,r=0;reg [8:0] a=0;
 wire vo,ho,so;wire [15:0] out;
 rgb565_blend dut(clk,rst,vin,hi,vi,lv,rv,l,r,a,vo,ho,so,out);
 reg [11:0] x=0,y=0;reg [1:0] mode=0;
 wire ml,mr;wire [11:0] lx,ly,rx,ry;wire [8:0] ma;
 stitch_map #(.IMAGE_W(640),.IMAGE_H(720),.OVERLAP(64),.DY(14)) map(x,y,mode,ml,mr,lx,ly,rx,ry,ma);
 integer checks=0,seed=14591,aa,rr,gg,bb,ev,eh,es;reg [15:0] expected;reg primed=0;
 integer i,j,m,exl,exr,exa,origin,ey;
 task blend_tick;
   input integer il,ir,al,vl,vr,v,h,s;
   integer eff,pl,pr;
   begin
    @(negedge clk);
    l=il;r=ir;a=al;lv=vl;rv=vr;vin=v;hi=h;vi=s;
    @(posedge clk);#1;
    if(primed && {vo,ho,so,out} !== {1'(ev),1'(eh),1'(es),expected})
      $fatal(1,"blend mismatch at %0d got=%h expected=%h",checks,out,expected);
    pl=vl?il:0;pr=vr?ir:0;eff=!vl?256:(!vr?0:al);
    rr=((((pl>>11)&31)*(256-eff)+((pr>>11)&31)*eff+128)>>8);
    gg=((((pl>>5)&63)*(256-eff)+((pr>>5)&63)*eff+128)>>8);
    bb=(((pl&31)*(256-eff)+(pr&31)*eff+128)>>8);
    expected=v?((rr<<11)|(gg<<5)|bb):0;ev=v;eh=h;es=s;primed=1;checks=checks+1;
   end
 endtask
 initial begin
  repeat(3) @(negedge clk);rst=1;
  for(aa=0;aa<=256;aa=aa+1) begin
   blend_tick(16'hffff,0,aa,1,1,1,0,0);
   blend_tick(16'hf800,16'h001f,aa,1,1,1,1,0);
  end
  for(i=0;i<10000;i=i+1)
   blend_tick($random(seed),$random(seed),$unsigned($random(seed))%257,
     $random(seed)&1,$random(seed)&1,$random(seed)&1,$random(seed)&1,$random(seed)&1);
  blend_tick(0,0,0,0,0,0,0,0);
  for(m=0;m<3;m=m+1) begin
   mode=m;
   for(j=0;j<750;j=j+1) for(i=0;i<1280;i=i+1) begin
    x=i;y=j;#1;
    origin=(m==2)?640:576;ey=(m==2)?j:j-14;
    exl=(i<640 && j<720);exr=(i>=origin && i<origin+640 && ey>=0 && ey<720);
    exa=0;
    if(!exl && exr) exa=256;
    else if(exl && exr) exa=(m==1)?((i>=608)?256:0):((i-576)*256/63);
    if(ml!==1'(exl) || mr!==1'(exr) || ma!==9'(exa)) $fatal(1,"map validity/alpha x=%0d y=%0d mode=%0d",i,j,m);
    if(ml && (lx!==12'(i)||ly!==12'(j))) $fatal(1,"left coordinates");
    if(mr && (rx!==12'(i-origin)||ry!==12'(ey))) $fatal(1,"right coordinates");
    checks=checks+1;
   end
  end
  @(negedge clk);rst=0;#1;
  if(vo!==0 || out!==0) $fatal(1,"reset");
  $display("PASS stereo: %0d checks; alpha endpoints, rounding, random bubbles, all 720p coordinates, modes, DY, reset",checks);
  $finish;
 end
 initial begin #10000000;$fatal(1,"watchdog");end
endmodule

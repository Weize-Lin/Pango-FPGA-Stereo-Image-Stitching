`timescale 1ns/1ps
module tb_stream;
 reg clk=0;always #5 clk=~clk;
 reg rst=0,di=0,hi=0,vi=0;reg [11:0] x=0,y=0;reg [1:0] mode=0;
 wire lq,rq;wire [11:0] lx,ly,rx,ry;reg [15:0] lp=0,rp=0;
 reg lvalid=0,rvalid=0;reg inject=0;
 wire dout,hout,vout;wire [15:0] out;wire [31:0] missing;
 stereo_stream_core #(.IMAGE_W(16),.IMAGE_H(8),.OVERLAP(4),.DY(-2))
   dut(clk,rst,x,y,di,hi,vi,mode,lq,rq,lx,ly,rx,ry,lp,rp,lvalid,rvalid,dout,hout,vout,out,missing);
 function [15:0] scene;
 input integer xx,yy;
 begin scene={5'(xx),6'(yy*3),5'(xx^yy)};end
 endfunction
 always @(posedge clk) begin
  lp<=scene(lx,ly);rp<=scene(rx+12,ry-2);
  lvalid<=lq && !inject;rvalid<=rq && !inject;
 end
 reg [15:0] exp[0:2];reg [2:0] ds=0,hs=0,vs=0;
 integer xx,yy,m,n=0,expected_missing=0;
 integer le,ri,org,ryy,al,pl,pr,rr,gg,bb;
 always @(posedge clk) if(rst) begin
  #1;
  if(dout!==ds[1] || hout!==hs[1] || vout!==vs[1] || out!==exp[1])
    $fatal(1,"stream pipeline mismatch n=%0d out=%h expected=%h",n,out,exp[1]);
  ds={ds[1:0],di};hs={hs[1:0],hi};vs={vs[1:0],vi};
  exp[2]=exp[1];exp[1]=exp[0];
  org=(mode==2)?16:12;ryy=(mode==2)?y:y+2;
  le=(x<16 && y<8 && di);ri=(x>=org && x<org+16 && ryy<8 && di);
  if(inject && (le||ri)) expected_missing=expected_missing+1;
  if(inject) begin le=0;ri=0;end
  al=0;if(!le && ri) al=256;
  else if(le && ri) al=(mode==1)?((x>=14)?256:0):((x-12)*256/3);
  pl=le?scene(x,y):0;pr=ri?scene(x-org+12,ryy-2):0;
  rr=((((pl>>11)&31)*(256-al)+((pr>>11)&31)*al+128)>>8);
  gg=((((pl>>5)&63)*(256-al)+((pr>>5)&63)*al+128)>>8);
  bb=(((pl&31)*(256-al)+(pr&31)*al+128)>>8);
  exp[0]=di?((rr<<11)|(gg<<5)|bb):0;
  n=n+1;
 end
 initial begin
  exp[0]=0;exp[1]=0;exp[2]=0;
  repeat(3) @(negedge clk);rst=1;
  for(m=0;m<3;m=m+1) begin
   for(yy=0;yy<10;yy=yy+1) for(xx=0;xx<36;xx=xx+1) begin
    @(negedge clk);x=xx;y=yy;mode=m;di=(xx<32 && yy<8);hi=(xx>=33);vi=(yy==9);inject=(xx==10 || xx==20);
   end
  end
  repeat(5) begin @(negedge clk);di=0;hi=0;vi=0;inject=0;end
  #1;if(missing!=expected_missing) $fatal(1,"missing count %0d expected %0d",missing,expected_missing);
  $display("PASS stream: %0d cycles; synchronous memory, negative DY, modes, blanking, %0d missing responses",n,missing);$finish;
 end
 initial begin #100000;$fatal(1,"watchdog");end
endmodule

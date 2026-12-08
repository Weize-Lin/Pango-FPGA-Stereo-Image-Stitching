`timescale 1ns/1ps
module tb_capture_timing;
 reg clk=0;always #5 clk=~clk;
 reg rst=0,ready=0,vs=1,href=0;reg [7:0] data=0;
 wire [15:0] pixel;wire valid,sof,odd,eof,bad_frame;wire [11:0] cx,cy;
 dvp_rgb565 cap(clk,rst,ready,vs,href,data,pixel,valid,sof,cx,cy,odd,eof,bad_frame);
 wire [11:0] x,y;wire de,hs,tvs;
 video_timing #(.H_ACTIVE(8),.H_FRONT(2),.H_SYNC(2),.H_BACK(2),.V_ACTIVE(4),.V_FRONT(1),.V_SYNC(1),.V_BACK(1)) timing(clk,rst,x,y,de,hs,tvs);
 task tick;
 input v,h;input [7:0] d;
 begin @(negedge clk);vs=v;href=h;data=d;@(posedge clk);#1;end
 endtask
 integer i,j,n=0;
 initial begin
  repeat(3) @(negedge clk);rst=1;
  tick(1,0,0);ready=1;tick(0,0,0);
  tick(0,1,8'hf8);if(valid) $fatal(1,"half pixel");
  tick(0,1,0);if(!valid || pixel!==16'hf800 || !sof || cx!=0 || cy!=0) $fatal(1,"first pixel");
  tick(0,1,8'h07);tick(0,1,8'he0);
  if(!valid || pixel!==16'h07e0 || sof || cx!=1 || cy!=0) $fatal(1,"second pixel");
  tick(0,1,8'haa);tick(0,0,0);if(!odd || valid) $fatal(1,"odd line");
  tick(0,1,8'h00);tick(0,1,8'h1f);
  if(!valid || pixel!==16'h001f || cx!=0 || cy!=1) $fatal(1,"line alignment");
  ready=0;tick(0,1,255);tick(0,1,255);if(valid) $fatal(1,"not ready");
  ready=1;tick(0,1,255);tick(0,1,255);if(valid) $fatal(1,"midframe restart");
  tick(1,0,0);tick(0,0,0);tick(0,1,255);tick(0,1,255);
  if(!valid||!sof||pixel!==16'hffff||cx!=0||cy!=0) $fatal(1,"new frame");
  @(negedge clk);rst=0;#1;@(negedge clk);rst=1;
  for(j=0;j<3*7;j=j+1) for(i=0;i<14;i=i+1) begin
    #1;
    if(x!=i || y!=(j%7) || de!==((i<8)&&(j%7<4)) || hs!==((i>=10)&&(i<12)) || tvs!==(j%7==5)) $fatal(1,"timing x=%0d y=%0d expected %0d %0d",x,y,i,j%7);
    n=n+1;@(posedge clk);#1;@(negedge clk);
  end
  $display("PASS capture and timing: byte order, odd line, readiness, restart, %0d timing clocks",n);$finish;
 end
 initial begin #100000;$fatal(1,"watchdog");end
endmodule

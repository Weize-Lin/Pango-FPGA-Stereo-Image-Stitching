`timescale 1ns/1ps
module tb_colorbars;
 reg clk=0;always #5 clk=~clk;reg rst=0;
 wire hs,vs,de;wire [7:0] r,g,b;
 video_colorbars dut(clk,rst,hs,vs,de,r,g,b);
 integer frame,x,y,f,pixels=0;reg ed,eh,ev;reg [23:0] color;
 initial begin
  f=$fopen("colorbars.ppm","wb");$fwrite(f,"P6\n1280 720\n255\n");
  repeat(3) @(negedge clk);rst=1;
  for(frame=0;frame<2;frame=frame+1)
   for(y=0;y<750;y=y+1) for(x=0;x<1650;x=x+1) begin
    ed=x<1280 && y<720;eh=x>=1390 && x<1430;ev=y>=725 && y<730;
    case(x/160)
     0:color=24'hffffff;1:color=24'hffff00;2:color=24'h00ffff;3:color=24'h00ff00;
     4:color=24'hff00ff;5:color=24'hff0000;6:color=24'h0000ff;default:color=0;
    endcase
    if(!ed) color=0;
    @(posedge clk);#1;
    if({hs,vs,de,r,g,b}!=={eh,ev,ed,color}) $fatal(1,"colorbar timing/data x=%0d y=%0d frame=%0d",x,y,frame);
    if(ed) begin
     pixels=pixels+1;
     if(frame==0) $fwrite(f,"%c%c%c",r,g,b);
    end
   end
  $fclose(f);
  $display("PASS colorbars: two 1650x750 frames, %0d active pixels, eight RGB bars, blanking and sync checked",pixels);$finish;
 end
 initial begin #30000000;$fatal(1,"watchdog");end
endmodule

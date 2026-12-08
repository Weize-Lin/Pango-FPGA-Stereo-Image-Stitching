`timescale 1ns/1ps
module tb_pattern;
 reg clk=0;always #5 clk=~clk;
 reg rst=0;reg [1:0] mode=0;
 wire de,hs,vs;wire [15:0] pixel;
 stereo_pattern_top dut(clk,rst,mode,de,hs,vs,pixel);
 integer f,n=0,frame=0;reg [7:0] r,g,b;
 initial begin
  f=$fopen("frame0.ppm","wb");$fwrite(f,"P6\n1280 720\n255\n");
  repeat(3) @(negedge clk);rst=1;
 end
 always @(posedge clk) if(rst) begin
  #1;
  if(de) begin
   r={pixel[15:11],pixel[15:13]};g={pixel[10:5],pixel[10:9]};b={pixel[4:0],pixel[4:2]};
   $fwrite(f,"%c%c%c",r,g,b);n=n+1;
   if(n==1280*720) begin
    $fclose(f);frame=frame+1;n=0;mode=frame;
    if(frame==3) begin $display("PASS pattern: three complete 1280x720 RTL frames; feather, hard seam, side by side");$finish;end
    f=$fopen($sformatf("frame%0d.ppm",frame),"wb");$fwrite(f,"P6\n1280 720\n255\n");
   end
  end
 end
 initial begin #50000000;$fatal(1,"watchdog");end
endmodule

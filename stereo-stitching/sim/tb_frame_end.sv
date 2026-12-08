`timescale 1ns/1ps
module tb_frame_end;
 reg clk=0;always #5 clk=~clk;
 reg rst=0,start=0,tv=0;reg [42:0] token=0;
 wire ready,busy,wv,fd,fb;wire [27:0] addr;wire [255:0] data;wire [2:0] code;
 integer good=0,bad=0,words=0,x,y,expected_code=0;
 frame_pixel_packer #(.SRC_W(64),.SRC_H(2)) dut(clk,rst,start,28'd0,1'b0,tv,ready,token,busy,wv,1'b1,addr,data,wv,1'b0,fd,fb,code);
 always @(posedge clk) if(rst) begin
  if(wv) words=words+1;
  #1;if(fd) begin
   if(fb) begin bad=bad+1;if(code!=expected_code) $fatal(1,"error code got=%0d expected=%0d",code,expected_code);end
   else good=good+1;
  end
 end
 task launch;
 begin @(negedge clk);start=1;@(negedge clk);start=0;end
 endtask
 task send;
 input [42:0] value;
 begin
  @(negedge clk);token=value;tv=1;#1;
  while(!ready) begin @(negedge clk);#1;end
  @(posedge clk);#2;@(negedge clk);tv=0;
 end
 endtask
 task raw_frame;
 begin
  for(y=0;y<2;y=y+1) for(x=0;x<64;x=x+1) send({2'b00,(x==0&&y==0),12'(y),12'(x),16'(y*64+x)});
  repeat(10) @(negedge clk);
  if(!busy || fd) $fatal(1,"published before ordered EOF");
 end
 endtask
 initial begin
  repeat(3) @(negedge clk);rst=1;
  expected_code=6;launch();raw_frame();send({3'b000,12'd2,12'd0,16'd0});
  if(bad!=1 || good) $fatal(1,"extra pixel accepted");
  expected_code=5;launch();send({3'b001,12'd0,12'd0,16'd0});send({3'b010,12'd1,12'd0,16'd0});
  if(bad!=2) $fatal(1,"short frame accepted");
  expected_code=6;launch();raw_frame();send({3'b010,12'd3,12'd0,16'd0});
  if(bad!=3) $fatal(1,"extra empty line accepted");
  expected_code=2;launch();raw_frame();send({3'b110,12'd2,12'd0,16'd0});
  if(bad!=4) $fatal(1,"late frame error accepted");
  expected_code=6;launch();raw_frame();send({3'b011,12'd2,12'd0,16'd0});
  if(bad!=5) $fatal(1,"ambiguous SOF/EOF accepted");
  launch();raw_frame();send({3'b010,12'd2,12'd0,16'd0});
  if(good!=1 || bad!=5 || busy) $fatal(1,"EOF recovery");
  $display("PASS frame end: no early publication, extra pixel, short frame, extra line, EOF error, ambiguous marker, recovery");$finish;
 end
 initial begin #1000000;$fatal(1,"watchdog");end
endmodule

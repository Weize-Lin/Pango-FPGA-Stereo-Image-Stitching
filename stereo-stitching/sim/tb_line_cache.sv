`timescale 1ns/1ps
module tb_line_cache;
 reg sc=0,pc=0;always #5 sc=~sc;always #7 pc=~pc;
 reg rst=0,jv=0,jb=0,rb=0,lr=0,rr=0;reg [27:0] lb=28'h10000,rbaddr=28'h20000;
 reg [11:0] ly=0,ry=0,lx=0,rx=0;reg [1:0] need=3;
 wire jr,done,mv,lpv,rpv;wire [1:0] loaded;wire [27:0] ma;wire [15:0] lp,rp;
 reg mr=0,ack=0,error=0;reg [255:0] md=0;wire [255:0] returned_data;
 reg fail_left=0,immediate=0;
 stereo_line_cache #(.IMAGE_W(32)) dut(rst,pc,sc,jv,jr,jb,lb,rbaddr,ly,ry,need,
  done,loaded,mv,mr,ma,(immediate && mv && mr) || ack,immediate ? (fail_left && ma<28'h20000) : error,returned_data,rb,lr,rr,lx,rx,lp,rp,lpv,rpv);
 integer seed=352,delay_count=0,words=0,k,x,jobs=0;
 reg [27:0] pending_addr,saved_addr;reg stalled=0;
 genvar lane;
 generate for(lane=0;lane<16;lane=lane+1) begin: response_data
  assign returned_data[lane*16+:16]=immediate ? (16'(ma/2+lane)^16'h5aa5) : md[lane*16+:16];
 end endgenerate
 function [15:0] pixel;
 input [27:0] base;input integer row,col;
 begin pixel=16'((base+row*64)/2+col)^16'h5aa5;end
 endfunction
 always @(negedge sc) if(rst) mr=($unsigned($random(seed))%3!=0);
 always @(posedge sc) if(rst) begin
  ack<=0;error<=0;
  if(stalled && (!mv || ma!==saved_addr)) $fatal(1,"read request changed under backpressure");
  stalled=mv && !mr;saved_addr=ma;
  if(mv && mr) begin
   if(delay_count) $fatal(1,"multiple pending reads");
   pending_addr=ma;if(!immediate) delay_count=2+($unsigned($random(seed))%5);words=words+1;
  end else if(delay_count>0) begin
   delay_count=delay_count-1;
   if(delay_count==0) begin
    for(k=0;k<16;k=k+1) md[k*16+:16]<=16'(pending_addr/2+k)^16'h5aa5;
    error<=fail_left && pending_addr<28'h20000;ack<=1;
   end
  end
 end
 task launch;
 input bank;input integer left_row,right_row;input [1:0] valid_rows;
 begin
  @(negedge pc);while(!jr) @(negedge pc);
  jb=bank;ly=left_row;ry=right_row;need=valid_rows;jv=1;
  @(negedge pc);jv=0;
 end
 endtask
 task finish;
 input [1:0] expected;
 begin
  wait(jr);#1;if(loaded!==expected || !jr) $fatal(1,"loaded line validity");jobs=jobs+1;
  @(negedge pc);
 end
 endtask
 task read_line;
 input bank;input integer left_row,right_row;input [1:0] valid_rows;
 begin
  for(x=0;x<32;x=x+1) begin
   @(negedge pc);rb=bank;lx=x;rx=31-x;lr=valid_rows[0];rr=valid_rows[1];
   @(posedge pc);#1;
   if(lpv!==valid_rows[0] || rpv!==valid_rows[1]) $fatal(1,"read valid alignment");
   if(lr && lp!==pixel(lb,left_row,x)) $fatal(1,"left cached pixel");
   if(rr && rp!==pixel(rbaddr,right_row,31-x)) $fatal(1,"right cached pixel");
  end
  @(negedge pc);lr=0;rr=0;
 end
 endtask
 initial begin
  repeat(4) @(negedge sc);rst=1;
  launch(0,0,1,3);finish(3);read_line(0,0,1,3);
  launch(1,2,3,3);
  // Reading the active bank while the opposite bank fills must not change it.
  read_line(0,0,1,3);finish(3);read_line(1,2,3,3);
  fail_left=1;launch(0,4,5,3);finish(2);fail_left=0;read_line(0,4,5,2);
  launch(1,6,7,1);finish(1);read_line(1,6,7,1);
  launch(0,0,0,0);finish(0);
  launch(1,8,9,3);finish(3);read_line(1,8,9,3);
  immediate=1;launch(0,10,11,3);finish(3);read_line(0,10,11,3);
  $display("PASS line cache: %0d paired jobs, %0d read words; bank isolation, CDC handshake, order, errors, invalid rows, recovery",jobs,words);$finish;
 end
 initial begin #1000000;$fatal(1,"watchdog");end
endmodule

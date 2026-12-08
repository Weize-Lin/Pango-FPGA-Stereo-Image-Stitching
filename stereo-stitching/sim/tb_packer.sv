`timescale 1ns/1ps
module tb_packer;
 reg clk=0;always #5 clk=~clk;
 reg rst=0,begin_frame=0,err=0,tv=0;reg [27:0] base=0;reg [42:0] token=0;
 wire tr,busy,wv,fd,fb;wire [27:0] wa;wire [255:0] wd;wire [2:0] code;
 reg wr=0,ack=0,ackerr=0,force_stall=0,immediate=0,fail_write=0;
 wire done=ack || (immediate && wv && wr);
 wire we=ackerr || (immediate && fail_write);
 frame_pixel_packer #(.SRC_W(64),.SRC_H(3)) dut(clk,rst,begin_frame,base,err,tv,tr,token,busy,wv,wr,wa,wd,done,we,fd,fb,code);
 integer i,seed=1009,delay_count=0,word_index=0,frame_id=0,accepted=0,good=0,bad=0,j,k,tries;
 reg fail_pending=0,stalled=0;reg [27:0] saved_addr;reg [255:0] saved_data;
 reg [2:0] last_code;reg [15:0] exp_pixel;
 function [15:0] pix;
 input integer id,x,y;
 begin pix=(id*256)^(y*64+x);end
 endfunction
 always @(negedge clk) wr=force_stall?0:($unsigned($random(seed))%4!=0);
 always @(posedge clk) begin
  if(!rst) begin delay_count=0;ack<=0;ackerr<=0;stalled=0;end
  else begin
   ack<=0;ackerr<=0;
   if(stalled && (!wv || wa!==saved_addr || wd!==saved_data)) $fatal(1,"request changed under backpressure");
   stalled=wv && !wr;saved_addr=wa;saved_data=wd;
   if(begin_frame && !busy) word_index=0;
   if(wv && wr) begin
    if(delay_count!=0) $fatal(1,"more than one outstanding write");
    if(wa!==base+word_index*32) $fatal(1,"address %h expected %h",wa,base+word_index*32);
    for(k=0;k<16;k=k+1) begin
     exp_pixel=pix(frame_id,((word_index*16+k)%32)*2,(word_index*16+k)/32);
     if(wd[k*16+:16]!==exp_pixel) $fatal(1,"pack order word=%0d lane=%0d",word_index,k);
    end
    word_index=word_index+1;accepted=accepted+1;
    if(!immediate) begin delay_count=2+($unsigned($random(seed))%8);fail_pending=fail_write;end
   end else if(delay_count>0) begin
    delay_count=delay_count-1;
    if(delay_count==0) begin ack<=1;ackerr<=fail_pending;end
   end
   #1;
   if(fd) begin
    if(wv || delay_count!=0) $fatal(1,"frame released before writes drained");
    if(fb) bad=bad+1;else good=good+1;
    last_code=code;
   end
  end
 end
 task begin_it;
 input integer id;
 begin
  @(negedge clk);frame_id=id;base=id*4096;begin_frame=1;
  @(negedge clk);begin_frame=0;
 end
 endtask
 task send_pixel;
 input integer x,y;input s;
 begin
  @(negedge clk);tv=1;token={s,12'(y),12'(x),pix(frame_id,x,y)};
  tries=0;
  while(!tr) begin @(negedge clk);tries=tries+1;if(tries>100) $fatal(1,"token deadlock");end
  @(posedge clk);#2;@(negedge clk);tv=0;
 end
 endtask
 task send_eof;
 begin
  @(negedge clk);tv=1;token={1'b0,1'b1,1'b0,12'd3,12'd0,16'd0};#1;
  while(!tr) begin @(negedge clk);#1;end
  @(posedge clk);#2;@(negedge clk);tv=0;
 end
 endtask
 task full_frame;
 begin
  for(j=0;j<3;j=j+1) for(i=0;i<64;i=i+1) send_pixel(i,j,(i==0&&j==0));
  if(!busy || fd) $fatal(1,"published without EOF");
  send_eof();
 end
 endtask
 initial begin
  repeat(3) @(negedge clk);rst=1;
  begin_it(1);full_frame();#2;
  if(good!=1 || word_index!=6 || busy) $fatal(1,"good frame incomplete");
  immediate=1;begin_it(2);full_frame();#2;
  if(good!=2 || word_index!=6) $fatal(1,"immediate completion");immediate=0;
  begin_it(3);send_pixel(0,0,1);send_pixel(2,0,0);#2;
  if(bad!=1 || last_code!=1 || busy) $fatal(1,"coordinate fault");
  begin_it(4);force_stall=1;
  for(i=0;i<31;i=i+1) send_pixel(i,0,i==0);
  if(!wv) $fatal(1,"no pending word");
  @(negedge clk);err=1;repeat(4) @(negedge clk);
  if(fd || !wv || !busy) $fatal(1,"aborted stalled request");
  err=0;force_stall=0;wait(!busy);#2;
  if(bad!=2 || last_code!=2) $fatal(1,"error did not drain");
  begin_it(5);fail_write=1;
  for(i=0;i<31;i=i+1) send_pixel(i,0,i==0);
  wait(!busy);#2;fail_write=0;
  if(bad!=3 || last_code!=3) $fatal(1,"write error");
  begin_it(6);send_pixel(0,0,1);send_pixel(1,0,1);#2;
  if(bad!=4 || last_code!=1) $fatal(1,"unexpected SOF");
  begin_it(7);full_frame();#2;
  if(good!=3 || word_index!=6) $fatal(1,"recovery frame");
  @(negedge clk);rst=0;#1;if(busy || wv || fd) $fatal(1,"reset");
  $display("PASS packer: %0d words, %0d complete frames, %0d rejected; backpressure, write ack/error, coordinates, SOF, recovery",accepted,good,bad);$finish;
 end
 initial begin #1000000;$fatal(1,"watchdog");end
endmodule

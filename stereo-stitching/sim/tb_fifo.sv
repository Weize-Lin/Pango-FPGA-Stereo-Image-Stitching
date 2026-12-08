`timescale 1ns/1ps
module tb_fifo;
 reg wc=0,rc=0,rst=0,we=0,re=0;reg [31:0] wd=0;
 always #7 wc=~wc;
 always #11 rc=~rc;
 wire full,ov,valid,empty,un;wire [31:0] data;
 async_pixel_fifo #(.WIDTH(32),.ADDR_BITS(3)) dut(rst,wc,we,wd,full,ov,rc,re,data,valid,empty,un);
 reg [31:0] queue[0:20000];integer put=0,get=0,count=0,phase=0,ws=123,rs=678;
 reg accept,expected_ov,expected_un;
 always @(posedge wc) begin
  if(rst && dut.wr_ready) begin
   expected_ov=we && full;
   if(we && !full) begin queue[put]=wd;put=put+1;end
   #1;if(ov!==expected_ov) $fatal(1,"overflow flag");
  end
 end
 always @(posedge rc) begin
  if(rst && dut.rd_ready) begin
   accept=re && !empty;expected_un=re && empty;
   #1;
   if(valid!==accept || un!==expected_un) $fatal(1,"read flags");
   if(valid) begin
    if(get>=put || data!==queue[get]) $fatal(1,"FIFO order get=%0d put=%0d got=%h expected=%h",get,put,data,queue[get]);
    get=get+1;count=count+1;
   end
  end
 end
 always @(negedge wc) begin
  if(phase==1 || phase==3) we=1;
  else if(phase==2) we=($unsigned($random(ws))%4!=0);
  else we=0;
  wd=wd+1;
 end
 always @(negedge rc) begin
  if(phase==2) re=($unsigned($random(rs))%4!=0);
  else if(phase==4) re=1;
  else re=0;
 end
 initial begin
  #100;rst=1;#200;phase=1;#1000;
  if(!full || put!=8) $fatal(1,"full capacity");
  phase=2;#100000;phase=4;#2000;
  if(!empty || get!=put) $fatal(1,"drain");
  phase=3;#1000;
  phase=0;rst=0;#100;put=0;get=0;rst=1;#200;
  if(!empty || full) $fatal(1,"reset pointers");
  phase=2;#100000;phase=4;#2000;
  if(get!=put || !empty) $fatal(1,"second drain");
  $display("PASS FIFO: %0d ordered transfers; unrelated clocks, full, empty, wraps, random traffic, reset",count);$finish;
 end
 initial begin #1000000;$fatal(1,"watchdog");end
endmodule

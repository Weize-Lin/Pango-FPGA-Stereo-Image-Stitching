`timescale 1ns/1ps
module tb_token_reader;
 reg clk=0;always #5 clk=~clk;
 reg rst=0,empty=1,valid=0,ready=0;reg [31:0] data=0;
 wire read,tv;wire [31:0] token;
 fifo_token_reader #(.WIDTH(32)) dut(clk,rst,empty,read,valid,data,tv,ready,token);
 integer put=0,get=0,seed=998,phase=0,i;
 reg stalled=0;reg [31:0] saved;
 always @(negedge clk) if(rst) begin
  empty=(phase==0)?1:((phase==1)?0:($unsigned($random(seed))%7==0));
  ready=(phase==1)?0:((phase==3)?1:($unsigned($random(seed))%3!=0));
 end
 always @(posedge clk) begin
  if(!rst) begin valid<=0;data<=0;put=0;get=0;stalled=0;end
  else begin
   if(stalled && (!tv || token!==saved)) $fatal(1,"stalled token changed");
   stalled=tv && !ready;saved=token;
   valid<=read;
   if(read) begin data<=put;put=put+1;end
   if(tv && ready) begin
    if(get>=put || token!==32'(get)) $fatal(1,"token order %0d got %0d",get,token);
    get=get+1;
   end
   #1;if(dut.count+dut.pending>2 || dut.count>2 || dut.pending>1) $fatal(1,"credits overflow");
  end
 end
 initial begin
  repeat(3) @(negedge clk);rst=1;phase=1;repeat(20) @(negedge clk);
  if(put!=2 || get!=0 || !tv) $fatal(1,"did not reserve exactly two entries");
  phase=2;repeat(20000) @(negedge clk);
  phase=3;repeat(100) @(negedge clk);
  phase=0;ready=1;repeat(10) @(negedge clk);
  if(get!=put || tv) $fatal(1,"drain");
  rst=0;#1;if(tv || read) $fatal(1,"reset");
  $display("PASS token reader: %0d ordered tokens; reserved reads, prolonged stall, random ready/empty, drain",get);$finish;
 end
 initial begin #1000000;$fatal(1,"watchdog");end
endmodule

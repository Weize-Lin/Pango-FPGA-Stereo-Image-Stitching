// Power-of-two dual-clock FIFO; registered read result and read_valid.
// Both domains share one reset assertion. Release is synchronized per domain.
// Memory is not reset. Pointers invalidate old entries on reset.
module async_pixel_fifo #(parameter WIDTH=41, ADDR_BITS=9)(
    input wire rst_n,
    input wire wr_clk,wr_en,
    input wire [WIDTH-1:0] wr_data,
    output reg full,overflow,
    input wire rd_clk,rd_en,
    output reg [WIDTH-1:0] rd_data,
    output reg rd_valid,empty,underflow
);
    reg [WIDTH-1:0] mem[0:(1<<ADDR_BITS)-1];
    reg [ADDR_BITS:0] wb,wg,rb,rg;
    (* async_reg="true" *) reg [ADDR_BITS:0] rgs1,rgs2,wgs1,wgs2;
    (* async_reg="true" *) reg [1:0] wr_reset,rd_reset;
    wire wr_ready=wr_reset[1],rd_ready=rd_reset[1];
    always @(posedge wr_clk or negedge rst_n)
        if(!rst_n) wr_reset<=0;else wr_reset<={wr_reset[0],1'b1};
    always @(posedge rd_clk or negedge rst_n)
        if(!rst_n) rd_reset<=0;else rd_reset<={rd_reset[0],1'b1};
    wire push=wr_en && !full && wr_ready;
    wire pop=rd_en && !empty && rd_ready;
    wire [ADDR_BITS:0] wnext=wb+push,rnext=rb+pop;
    wire [ADDR_BITS:0] wgray=(wnext>>1)^wnext,rgray=(rnext>>1)^rnext;
    always @(posedge wr_clk or negedge rst_n) begin
        if(!rst_n) begin wb<=0;wg<=0;rgs1<=0;rgs2<=0;full<=0;overflow<=0;end
        else if(!wr_ready) begin wb<=0;wg<=0;rgs1<=0;rgs2<=0;full<=0;overflow<=0;end
        else begin
            rgs1<=rg;rgs2<=rgs1;
            wb<=wnext;wg<=wgray;
            full<=(wgray=={~rgs2[ADDR_BITS:ADDR_BITS-1],rgs2[ADDR_BITS-2:0]});
            overflow<=wr_en && full;
            if(push) mem[wb[ADDR_BITS-1:0]]<=wr_data;
        end
    end
    always @(posedge rd_clk or negedge rst_n) begin
        if(!rst_n) begin rb<=0;rg<=0;wgs1<=0;wgs2<=0;empty<=1;rd_valid<=0;underflow<=0;rd_data<=0;end
        else if(!rd_ready) begin rb<=0;rg<=0;wgs1<=0;wgs2<=0;empty<=1;rd_valid<=0;underflow<=0;rd_data<=0;end
        else begin
            wgs1<=wg;wgs2<=wgs1;
            rb<=rnext;rg<=rgray;empty<=(rgray==wgs2);
            rd_valid<=pop;underflow<=rd_en && empty;
            if(pop) rd_data<=mem[rb[ADDR_BITS-1:0]];
        end
    end
endmodule

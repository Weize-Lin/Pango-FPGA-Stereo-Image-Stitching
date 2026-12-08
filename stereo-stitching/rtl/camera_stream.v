// DVP -> byte assembly -> asynchronous FIFO -> storage clock domain.
// Token layout: {start_of_frame, y[11:0], x[11:0], RGB565}.
// ready is synchronized here. rst_n is shared across capture and storage.
// capture_error is sticky until reset: storage must reject incomplete frames.
module camera_stream #(parameter FIFO_ADDR_BITS=9)(
    input wire rst_n,pclk,storage_clk,capture_ready,
    input wire vsync,href,
    input wire [7:0] data,
    input wire read_en,
    output wire [40:0] token,
    output wire token_valid,empty,
    output reg capture_error
);
    (* async_reg="true" *) reg [1:0] ready_sync,reset_sync;
    always @(posedge pclk or negedge rst_n)
        if(!rst_n) begin ready_sync<=0;reset_sync<=0;end
        else begin ready_sync<={ready_sync[0],capture_ready};reset_sync<={reset_sync[0],1'b1};end
    wire [15:0] pixel;wire valid,sof,odd;wire [11:0] x,y;
    wire full,overflow,unused_underflow;
    dvp_rgb565 capture(pclk,reset_sync[1],ready_sync[1],vsync,href,data,pixel,valid,sof,x,y,odd);
    async_pixel_fifo #(.WIDTH(41),.ADDR_BITS(FIFO_ADDR_BITS))
      fifo(rst_n,pclk,valid,{sof,y,x,pixel},full,overflow,
           storage_clk,read_en,token,token_valid,empty,unused_underflow);
    always @(posedge pclk or negedge rst_n)
        if(!rst_n) capture_error<=0;
        else if(overflow || odd) capture_error<=1;
endmodule

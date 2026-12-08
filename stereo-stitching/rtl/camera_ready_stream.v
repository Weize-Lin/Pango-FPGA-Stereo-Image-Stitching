// Complete capture front end with a storage-domain ready/valid token port.
module camera_ready_stream #(parameter FIFO_ADDR_BITS=9)(
    input wire rst_n,pclk,storage_clk,capture_ready,
    input wire vsync,href,
    input wire [7:0] data,
    input wire token_ready,
    output wire token_valid,
    output wire [42:0] token,
    output wire capture_error
);
    wire read_en,fifo_valid,empty,source_error;
    wire [42:0] fifo_data;
    (* async_reg="true" *) reg [1:0] error_sync;
    always @(posedge storage_clk or negedge rst_n)
        if(!rst_n) error_sync<=0;
        else error_sync<={error_sync[0],source_error};
    assign capture_error=error_sync[1];
    camera_stream #(.FIFO_ADDR_BITS(FIFO_ADDR_BITS)) capture(
        rst_n,pclk,storage_clk,capture_ready,vsync,href,data,read_en,
        fifo_data,fifo_valid,empty,source_error);
    fifo_token_reader #(.WIDTH(43)) reader(storage_clk,rst_n,empty,read_en,fifo_valid,fifo_data,
        token_valid,token_ready,token);
endmodule

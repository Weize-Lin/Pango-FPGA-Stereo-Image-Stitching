// Integrated video path. Normalized memory read/write ports connect to the
// board's DDR controller adapter; pixel timing continues through missing data.
module stereo_video_system #(
    parameter SRC_W=1280,SRC_H=720,OVERLAP=64,DY=0,FIFO_ADDR_BITS=9,
    parameter SLOT_STRIDE=28'd1048576,LEFT_BASE=28'd0,RIGHT_BASE=28'd3145728,
    parameter MAX_SKEW=100000,WATCHDOG_CYCLES=10000000,
    parameter H_ACTIVE=1280,H_FRONT=110,H_SYNC=40,H_BACK=220,
    parameter V_ACTIVE=720,V_FRONT=5,V_SYNC=5,V_BACK=20,
    parameter ROW_STEP=2,TOP_OFFSET=(V_ACTIVE-SRC_H/ROW_STEP)/2
)(
    input wire rst_n,storage_clk,pixel_clk,
    input wire left_pclk,left_vsync,left_href,
    input wire [7:0] left_data,
    input wire right_pclk,right_vsync,right_href,
    input wire [7:0] right_data,
    input wire [1:0] capture_ready,requested_mode,
    output wire write_valid,
    input wire write_ready,
    output wire [27:0] write_addr,
    output wire [255:0] write_data,
    input wire write_done,write_error,
    output wire read_valid,
    input wire read_ready,
    output wire [27:0] read_addr,
    input wire read_done,read_error,
    input wire [255:0] read_data,
    output wire de,hs,vs,
    output wire [15:0] rgb565,
    output wire [31:0] displayed_pairs,dropped_frames,repeated_frames,display_skew,missing_pixels,
    output wire [1:0] capture_error,
    output wire [2:0] left_error,right_error
);
    wire frame_boundary,display_valid,pair_changed;
    wire [27:0] left_display_base,right_display_base;
    stereo_capture_writer #(.SRC_W(SRC_W),.SRC_H(SRC_H),.FIFO_ADDR_BITS(FIFO_ADDR_BITS),
        .SLOT_STRIDE(SLOT_STRIDE),.LEFT_BASE(LEFT_BASE),.RIGHT_BASE(RIGHT_BASE),
        .MAX_SKEW(MAX_SKEW),.WATCHDOG_CYCLES(WATCHDOG_CYCLES)) capture(
        storage_clk,rst_n,left_pclk,left_vsync,left_href,left_data,
        right_pclk,right_vsync,right_href,right_data,capture_ready,frame_boundary,
        write_valid,write_ready,write_addr,write_data,write_done,write_error,
        display_valid,pair_changed,left_display_base,right_display_base,
        displayed_pairs,dropped_frames,repeated_frames,display_skew,capture_error,left_error,right_error);
    stereo_display #(.IMAGE_W(SRC_W/2),.IMAGE_H(SRC_H),.OVERLAP(OVERLAP),.DY(DY),
        .H_ACTIVE(H_ACTIVE),.H_FRONT(H_FRONT),.H_SYNC(H_SYNC),.H_BACK(H_BACK),
        .V_ACTIVE(V_ACTIVE),.V_FRONT(V_FRONT),.V_SYNC(V_SYNC),.V_BACK(V_BACK),
        .ROW_STEP(ROW_STEP),.TOP_OFFSET(TOP_OFFSET)) display(
        rst_n,pixel_clk,storage_clk,requested_mode,frame_boundary,
        display_valid,left_display_base,right_display_base,read_valid,read_ready,read_addr,
        read_done,read_error,read_data,de,hs,vs,rgb565,missing_pixels);
endmodule

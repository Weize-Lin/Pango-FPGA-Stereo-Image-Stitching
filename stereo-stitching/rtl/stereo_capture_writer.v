// Two DVP cameras -> independent CDC queues -> shared frame-slot manager and
// round-robin 256-bit memory write port. All memory/control outputs use clk.
// frame_boundary is a storage-domain handshake after display reads drain.
module stereo_capture_writer #(
    parameter SRC_W=1280,SRC_H=720,FIFO_ADDR_BITS=9,
    parameter SLOT_STRIDE=28'd1048576,LEFT_BASE=28'd0,RIGHT_BASE=28'd3145728,
    parameter MAX_SKEW=100000,WATCHDOG_CYCLES=10000000
)(
    input wire clk,rst_n,
    input wire left_pclk,left_vsync,left_href,
    input wire [7:0] left_data,
    input wire right_pclk,right_vsync,right_href,
    input wire [7:0] right_data,
    input wire [1:0] capture_ready,
    input wire frame_boundary,
    output wire memory_valid,
    input wire memory_ready,
    output wire [27:0] memory_addr,
    output wire [255:0] memory_data,
    input wire memory_done,memory_error,
    output wire display_valid,pair_changed,
    output wire [27:0] left_display_base,right_display_base,
    output wire [31:0] displayed_pairs,dropped_frames,repeated_frames,display_skew,
    output wire [1:0] capture_error,
    output wire [2:0] left_error,right_error
);
    wire [42:0] lt,rt;
    wire [1:0] tv,tr,start,done,bad,slot_busy,wv,wr,complete,error;
    wire [1:0] lw,rw,ld,rd;
    wire [27:0] la,ra;
    wire [255:0] lp,rp;
    reg [31:0] timestamp;
    always @(posedge clk or negedge rst_n)
        if(!rst_n) timestamp<=0;else timestamp<=timestamp+1'b1;
    camera_ready_stream #(.FIFO_ADDR_BITS(FIFO_ADDR_BITS)) left_capture(
        rst_n,left_pclk,clk,capture_ready[0],left_vsync,left_href,left_data,
        tr[0],tv[0],lt,capture_error[0]);
    camera_ready_stream #(.FIFO_ADDR_BITS(FIFO_ADDR_BITS)) right_capture(
        rst_n,right_pclk,clk,capture_ready[1],right_vsync,right_href,right_data,
        tr[1],tv[1],rt,capture_error[1]);
    camera_frame_ingress #(.SRC_W(SRC_W),.SRC_H(SRC_H),.BASE_ADDR(LEFT_BASE),
        .SLOT_STRIDE(SLOT_STRIDE),.WATCHDOG_CYCLES(WATCHDOG_CYCLES)) left_ingress(
        clk,rst_n,tv[0],tr[0],lt,capture_error[0],slot_busy[0],lw,
        start[0],done[0],bad[0],wv[0],wr[0],la,lp,complete[0],error[0],left_error);
    camera_frame_ingress #(.SRC_W(SRC_W),.SRC_H(SRC_H),.BASE_ADDR(RIGHT_BASE),
        .SLOT_STRIDE(SLOT_STRIDE),.WATCHDOG_CYCLES(WATCHDOG_CYCLES)) right_ingress(
        clk,rst_n,tv[1],tr[1],rt,capture_error[1],slot_busy[1],rw,
        start[1],done[1],bad[1],wv[1],wr[1],ra,rp,complete[1],error[1],right_error);
    stereo_frame_slots #(.MAX_SKEW(MAX_SKEW)) slots(
        clk,rst_n,start,done,bad,timestamp,frame_boundary,slot_busy,lw,rw,ld,rd,
        display_valid,pair_changed,displayed_pairs,dropped_frames,repeated_frames,display_skew);
    stereo_write_arbiter arbiter(clk,rst_n,wv,wr,la,ra,lp,rp,complete,error,
        memory_valid,memory_ready,memory_addr,memory_data,memory_done,memory_error);
    assign left_display_base=LEFT_BASE+ld*SLOT_STRIDE;
    assign right_display_base=RIGHT_BASE+rd*SLOT_STRIDE;
endmodule

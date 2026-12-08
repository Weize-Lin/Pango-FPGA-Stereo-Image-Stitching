// One camera's storage-domain path: acquire a slot at SOF, pack the frame,
// release/publish only after the packer's write-completion check.
// Input is a ready/valid token stream; the FIFO reader must hold stalled tokens.
module camera_frame_ingress #(
    parameter SRC_W=1280,SRC_H=720,
    parameter BASE_ADDR=28'd0,SLOT_STRIDE=28'd1048576,
    parameter WATCHDOG_CYCLES=10000000
)(
    input wire clk,rst_n,
    input wire token_valid,
    output wire token_ready,
    input wire [42:0] token,
    input wire frame_error,
    input wire slot_busy,
    input wire [1:0] write_slot,
    output wire slot_start,slot_done,slot_bad,
    output wire word_valid,
    input wire word_ready,
    output wire [27:0] word_addr,
    output wire [255:0] word_data,
    input wire write_done,write_error,
    output wire [2:0] error_code
);
    localparam SEEK=0,ALLOCATE=1,LAUNCH=2,RUN=3;
    reg [1:0] state;
    wire pack_ready,pack_done,pack_bad,unused_pack_busy;
    wire [2:0] pack_error;
    localparam TIMER_BITS=(WATCHDOG_CYCLES>1)?$clog2(WATCHDOG_CYCLES+1):1;
    reg [TIMER_BITS-1:0] idle_cycles;
    reg timed_out;
    reg [2:0] last_error;
    wire progress=(token_valid && pack_ready && state==RUN) ||
                  (word_valid && word_ready) || write_done;
    assign error_code=last_error;
    always @(posedge clk or negedge rst_n)
        if(!rst_n) last_error<=0;
        else if(pack_done) last_error<=timed_out ? 3'd7 : pack_error;
    wire [27:0] frame_base=write_slot==0 ? BASE_ADDR :
        (write_slot==1 ? BASE_ADDR+SLOT_STRIDE : BASE_ADDR+2*SLOT_STRIDE);
    assign slot_start=(state==SEEK && token_valid && token[40] && !token[41] && !slot_busy && !frame_error);
    assign token_ready=(state==SEEK) ? (!token[40] || token[41]) : (state==RUN && pack_ready);
    assign slot_done=pack_done;
    assign slot_bad=pack_bad;
    always @(posedge clk or negedge rst_n) begin
        if(!rst_n) begin idle_cycles<=0;timed_out<=0;end
        else if(state!=RUN) begin idle_cycles<=0;timed_out<=0;end
        else if(!timed_out && WATCHDOG_CYCLES!=0) begin
            if(progress) idle_cycles<=0;
            else if(idle_cycles==WATCHDOG_CYCLES-1) timed_out<=1;
            else idle_cycles<=idle_cycles+1'b1;
        end
    end
    always @(posedge clk or negedge rst_n) begin
        if(!rst_n) state<=SEEK;
        else case(state)
            SEEK: if(slot_start) state<=ALLOCATE;
            ALLOCATE: if(slot_busy) state<=LAUNCH;
            LAUNCH: state<=RUN;
            RUN: if(pack_done) state<=SEEK;
            default: state<=SEEK;
        endcase
    end
    frame_pixel_packer #(.SRC_W(SRC_W),.SRC_H(SRC_H)) packer(
        clk,rst_n,state==LAUNCH,frame_base,frame_error || timed_out,
        token_valid && state==RUN,pack_ready,token,unused_pack_busy,
        word_valid,word_ready,word_addr,word_data,write_done,write_error,
        pack_done,pack_bad,pack_error);
endmodule

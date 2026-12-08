// One camera's storage-domain path: acquire a slot at SOF, pack the frame,
// release/publish only after the packer's write-completion check.
// Input is a ready/valid token stream; the FIFO reader must hold stalled tokens.
module camera_frame_ingress #(
    parameter SRC_W=1280,SRC_H=720,
    parameter BASE_ADDR=28'd0,SLOT_STRIDE=28'd1048576
)(
    input wire clk,rst_n,
    input wire token_valid,
    output wire token_ready,
    input wire [40:0] token,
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
    wire [27:0] frame_base=write_slot==0 ? BASE_ADDR :
        (write_slot==1 ? BASE_ADDR+SLOT_STRIDE : BASE_ADDR+2*SLOT_STRIDE);
    assign slot_start=(state==SEEK && token_valid && token[40] && !slot_busy && !frame_error);
    assign token_ready=(state==SEEK) ? !token[40] : (state==RUN && pack_ready);
    assign slot_done=pack_done;
    assign slot_bad=pack_bad;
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
        clk,rst_n,state==LAUNCH,frame_base,frame_error,
        token_valid && state==RUN,pack_ready,token,unused_pack_busy,
        word_valid,word_ready,word_addr,word_data,write_done,write_error,
        pack_done,pack_bad,error_code);
endmodule

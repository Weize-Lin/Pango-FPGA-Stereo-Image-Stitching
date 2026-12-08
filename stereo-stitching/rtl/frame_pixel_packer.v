// Storage-clock ingress: validate raw frame coordinates, retain even columns,
// pack 16 RGB565 pixels into one 256-bit write (earliest pixel in low bits).
// SRC_W must be a positive multiple of 32; base_addr is 32-byte aligned.
// One write outstanding. word_ready accepts the request; write_done later
// confirms completion. write_done may coincide with request acceptance.
// An error never withdraws a stalled request or reuses its slot before completion.
module frame_pixel_packer #(parameter SRC_W=1280,SRC_H=720)(
    input wire clk,rst_n,
    input wire begin_frame,
    input wire [27:0] base_addr,
    input wire frame_error,
    input wire token_valid,
    output wire token_ready,
    input wire [42:0] token,
    output wire busy,
    output reg word_valid,
    input wire word_ready,
    output reg [27:0] word_addr,
    output reg [255:0] word_data,
    input wire write_done,write_error,
    output reg frame_done,frame_bad,
    output reg [2:0] error_code
);
    localparam IDLE=0,COLLECT=1,SEND=2,WAIT_WRITE=3,WAIT_END=4;
    reg [2:0] state;
    reg [11:0] ex,ey;
    reg [3:0] lane;
    reg [255:0] pack;
    reg [27:0] next_addr;
    reg poisoned;
    wire sof=token[40];
    wire eof=token[41],token_error=token[42];
    wire [11:0] ty=token[39:28],tx=token[27:16];
    wire [15:0] pixel=token[15:0];
    wire coordinate_error=(tx!=ex || ty!=ey || sof!=(ex==0 && ey==0));
    assign busy=(state!=IDLE);
    assign token_ready=((state==COLLECT || state==WAIT_END) && !frame_error);
    always @(posedge clk or negedge rst_n) begin
        if(!rst_n) begin
            state<=IDLE;ex<=0;ey<=0;lane<=0;pack<=0;next_addr<=0;poisoned<=0;
            word_valid<=0;word_addr<=0;word_data<=0;frame_done<=0;frame_bad<=0;error_code<=0;
        end else begin
            frame_done<=0;frame_bad<=0;
            case(state)
            IDLE: begin
                if(begin_frame) begin
                    ex<=0;ey<=0;lane<=0;pack<=0;next_addr<=base_addr;poisoned<=0;error_code<=0;
                    if(base_addr[4:0]!=0 || frame_error) begin
                        frame_done<=1;frame_bad<=1;error_code<=frame_error?3'd2:3'd4;
                    end else state<=COLLECT;
                end
            end
            COLLECT: begin
                if(frame_error) begin
                    state<=IDLE;frame_done<=1;frame_bad<=1;error_code<=2;
                end else if(token_valid) begin
                    if(eof || token_error) begin
                        state<=IDLE;frame_done<=1;frame_bad<=1;error_code<=token_error?3'd2:3'd5;
                    end else if(coordinate_error) begin
                        state<=IDLE;frame_done<=1;frame_bad<=1;error_code<=1;
                    end else begin
                        if(!ex[0]) begin
                            pack[lane*16 +: 16]<=pixel;
                            if(lane==15) begin
                                word_data<={pixel,pack[239:0]};word_addr<=next_addr;
                                word_valid<=1;state<=SEND;lane<=0;
                            end else lane<=lane+1'b1;
                        end
                        if(ex==SRC_W-1) begin
                            ex<=0;
                            if(ey==SRC_H-1) state<=WAIT_END;
                            else ey<=ey+1'b1;
                        end else ex<=ex+1'b1;
                    end
                end
            end
            WAIT_END: begin
                if(frame_error) begin state<=IDLE;frame_done<=1;frame_bad<=1;error_code<=2;end
                else if(token_valid) begin
                    state<=IDLE;frame_done<=1;
                    if(token_error) begin frame_bad<=1;error_code<=2;end
                    else if(!eof || sof || ty!=SRC_H) begin frame_bad<=1;error_code<=6;end
                end
            end
            SEND: begin
                if(frame_error) begin poisoned<=1;error_code<=2;end
                if(word_ready) begin
                    word_valid<=0;next_addr<=next_addr+28'd32;
                    if(write_done) begin
                        if(poisoned || frame_error || write_error) begin
                            state<=IDLE;frame_done<=1;frame_bad<=1;
                            if(write_error) error_code<=3;
                        end else state<=COLLECT;
                    end else state<=WAIT_WRITE;
                end
            end
            WAIT_WRITE: begin
                if(frame_error) begin poisoned<=1;error_code<=2;end
                if(write_done) begin
                    if(poisoned || frame_error || write_error) begin
                        state<=IDLE;frame_done<=1;frame_bad<=1;
                        if(write_error) error_code<=3;
                    end else state<=COLLECT;
                end
            end
            default: state<=IDLE;
            endcase
        end
    end
endmodule

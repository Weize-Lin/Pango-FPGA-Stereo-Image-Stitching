// One paired-line fetch outstanding across pixel/storage clock domains.
// Descriptor fields stay stable from job acceptance through done_pixel.
// Caller chooses an inactive bank and must not read it until done_pixel.
// IMAGE_W is a positive multiple of 16; memory addresses are byte addresses.
module stereo_line_cache #(parameter IMAGE_W=640)(
    input wire rst_n,pixel_clk,storage_clk,
    input wire job_valid,
    output wire job_ready,
    input wire job_bank,
    input wire [27:0] left_base,right_base,
    input wire [11:0] left_row,right_row,
    input wire [1:0] row_valid,
    output reg done_pixel,
    output reg [1:0] loaded_valid,
    output reg memory_valid,
    input wire memory_ready,
    output reg [27:0] memory_addr,
    input wire memory_done,memory_error,
    input wire [255:0] memory_data,
    input wire read_bank,left_read,right_read,
    input wire [11:0] left_x,right_x,
    output wire [15:0] left_pixel,right_pixel,
    output reg left_pixel_valid,right_pixel_valid
);
    localparam WORDS=IMAGE_W/16;
    localparam AW=(WORDS>1)?$clog2(WORDS):1;
    reg [255:0] left_ram[0:2*WORDS-1],right_ram[0:2*WORDS-1];
    reg [255:0] left_q,right_q;
    reg [3:0] left_lane,right_lane;
    assign left_pixel=left_q[left_lane*16 +: 16];
    assign right_pixel=right_q[right_lane*16 +: 16];
    always @(posedge pixel_clk) begin
        if(left_read) left_q<=left_ram[(read_bank?WORDS:0)+(left_x>>4)];
        if(right_read) right_q<=right_ram[(read_bank?WORDS:0)+(right_x>>4)];
        left_lane<=left_x[3:0];right_lane<=right_x[3:0];
    end
    always @(posedge pixel_clk or negedge rst_n)
        if(!rst_n) begin left_pixel_valid<=0;right_pixel_valid<=0;end
        else begin left_pixel_valid<=left_read;right_pixel_valid<=right_read;end
    reg request_toggle,ack_toggle;
    reg [27:0] desc_left,desc_right;
    reg [1:0] desc_valid;
    reg desc_bank;
    (* async_reg="true" *) reg [1:0] ack_sync,request_sync;
    reg [1:0] result_valid;
    reg waiting;
    assign job_ready=!waiting;
    always @(posedge pixel_clk or negedge rst_n) begin
        if(!rst_n) begin
            ack_sync<=0;request_toggle<=0;waiting<=0;done_pixel<=0;loaded_valid<=0;
            desc_left<=0;desc_right<=0;desc_valid<=0;desc_bank<=0;
        end else begin
            ack_sync<={ack_sync[0],ack_toggle};done_pixel<=0;
            if(job_valid && job_ready) begin
                desc_left<=left_base+left_row*(IMAGE_W*2);
                desc_right<=right_base+right_row*(IMAGE_W*2);
                desc_valid<=row_valid;desc_bank<=job_bank;
                request_toggle<=~request_toggle;waiting<=1;
            end
            if(waiting && ack_sync[1]==request_toggle) begin
                loaded_valid<=result_valid;done_pixel<=1;waiting<=0;
            end
        end
    end
    localparam IDLE=0,SELECT_CAMERA=1,ISSUE=2,WAIT_DATA=3,COMPLETE=4;
    reg [2:0] state;
    reg camera,bank;
    reg [AW-1:0] word_index;
    reg [27:0] address[0:1];
    reg [1:0] need;
    wire response=(state==WAIT_DATA && memory_done) ||
                  (state==ISSUE && memory_ready && memory_done);
    always @(posedge storage_clk) begin
        if(response && !memory_error) begin
            if(!camera) left_ram[(bank?WORDS:0)+word_index]<=memory_data;
            else right_ram[(bank?WORDS:0)+word_index]<=memory_data;
        end
    end
    always @(posedge storage_clk or negedge rst_n) begin
        if(!rst_n) begin
            request_sync<=0;ack_toggle<=0;state<=IDLE;camera<=0;bank<=0;
            word_index<=0;need<=0;result_valid<=0;memory_valid<=0;memory_addr<=0;
            address[0]<=0;address[1]<=0;
        end else begin
            request_sync<={request_sync[0],request_toggle};
            case(state)
            IDLE: if(request_sync[1]!=ack_toggle) begin
                address[0]<=desc_left;address[1]<=desc_right;need<=desc_valid;
                bank<=desc_bank;camera<=0;word_index<=0;result_valid<=desc_valid;
                state<=SELECT_CAMERA;
            end
            SELECT_CAMERA: begin
                if(need[camera]) begin
                    memory_addr<=address[camera];memory_valid<=1;state<=ISSUE;
                end else if(!camera) begin camera<=1;word_index<=0;end
                else state<=COMPLETE;
            end
            ISSUE,WAIT_DATA: begin
                if(state==ISSUE && memory_ready) begin memory_valid<=0;state<=WAIT_DATA;end
                if(response) begin
                    if(memory_error) result_valid[camera]<=0;
                    if(memory_error || word_index==WORDS-1) begin
                        if(!camera) begin camera<=1;word_index<=0;state<=SELECT_CAMERA;end
                        else state<=COMPLETE;
                    end else begin
                        word_index<=word_index+1'b1;memory_addr<=memory_addr+28'd32;
                        memory_valid<=1;state<=ISSUE;
                    end
                end
            end
            COMPLETE: begin ack_toggle<=request_sync[1];state<=IDLE;end
            default: state<=IDLE;
            endcase
        end
    end
endmodule

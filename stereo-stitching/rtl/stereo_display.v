// Paired frame descriptor -> ping-pong line prefetch -> fixed-rate panorama.
// A missed first-line deadline blanks the whole frame. A missed later line
// blanks that line, and subsequent look-ahead jobs resume without tearing.
module stereo_display #(
    parameter IMAGE_W=640,IMAGE_H=720,OVERLAP=64,DY=0,
    parameter H_ACTIVE=1280,H_FRONT=110,H_SYNC=40,H_BACK=220,
    parameter V_ACTIVE=720,V_FRONT=5,V_SYNC=5,V_BACK=20,
    parameter ROW_STEP=1,TOP_OFFSET=0
)(
    input wire rst_n,pixel_clk,storage_clk,
    input wire [1:0] requested_mode,
    output wire frame_boundary,
    input wire storage_frame_valid,
    input wire [27:0] storage_left_base,storage_right_base,
    output wire memory_valid,
    input wire memory_ready,
    output wire [27:0] memory_addr,
    input wire memory_done,memory_error,
    input wire [255:0] memory_data,
    output wire de,hs,vs,
    output wire [15:0] rgb565,
    output wire [31:0] missing_pixels
);
    wire [11:0] x,y,lx,ly,rx,ry;
    localparam DISPLAY_HEIGHT=IMAGE_H/ROW_STEP;
    wire signed [13:0] visible_y=$signed({2'b00,y})-TOP_OFFSET;
    wire [11:0] map_y=(visible_y<0)?12'hfff:visible_y[11:0];
    wire td,th,tv,lreq,rreq;
    reg [1:0] mode;
    wire blank=(y>=V_ACTIVE),blank_start=(x==0 && y==V_ACTIVE);
    wire line_start=(x==0 && y<V_ACTIVE);
    wire frame_valid,swap_ready,swap_done;
    wire [27:0] left_base,right_base;
    reg swap_needed,preload_needed,epoch;
    wire cache_ready,cache_done;wire [1:0] loaded_valid;
    wire swap_request=swap_needed && blank && cache_ready && swap_ready && !cache_done;
    display_frame_bridge bridge(rst_n,pixel_clk,storage_clk,swap_request,swap_ready,swap_done,
        frame_valid,left_base,right_base,frame_boundary,storage_frame_valid,storage_left_base,storage_right_base);
    video_timing #(.H_ACTIVE(H_ACTIVE),.H_FRONT(H_FRONT),.H_SYNC(H_SYNC),.H_BACK(H_BACK),
        .V_ACTIVE(V_ACTIVE),.V_FRONT(V_FRONT),.V_SYNC(V_SYNC),.V_BACK(V_BACK))
        timing(pixel_clk,rst_n,x,y,td,th,tv);
    reg active_bank,frame_enabled,line_enabled;
    reg [1:0] tag_valid,tag_epoch;
    reg [11:0] tag_row[0:1];
    reg [1:0] tag_cameras[0:1];
    wire match0=tag_valid[0] && tag_epoch[0]==epoch && tag_row[0]==y;
    wire match1=tag_valid[1] && tag_epoch[1]==epoch && tag_row[1]==y;
    wire match_line=match0 || match1;
    wire line_bank=line_start && match_line ? !match0 : active_bank;
    wire enabled_now=(line_start && y==0) ? (match_line && frame_valid) : frame_enabled;
    wire line_available=enabled_now && (line_start ? match_line : line_enabled);
    wire [11:0] next_row=y+1'b1;
    wire next_ready=(tag_valid[0] && tag_epoch[0]==epoch && tag_row[0]==next_row) ||
                    (tag_valid[1] && tag_epoch[1]==epoch && tag_row[1]==next_row);
    wire first_job=blank && preload_needed && !swap_needed;
    wire following_job=!blank && enabled_now && next_row<V_ACTIVE && !next_ready;
    wire job_valid=cache_ready && !cache_done && !blank_start && frame_valid && (first_job || following_job);
    wire [11:0] job_row=first_job ? 12'd0 : next_row;
    wire job_bank=~line_bank;
    wire signed [13:0] left_logical_row=$signed({2'b00,job_row})-TOP_OFFSET;
    wire signed [13:0] right_logical_row=(mode==2)?left_logical_row:left_logical_row-DY;
    wire [11:0] job_left_row=left_logical_row*ROW_STEP;
    wire [11:0] job_right_row=right_logical_row*ROW_STEP;
    wire [1:0] need_rows={(left_logical_row>=0 && right_logical_row>=0 && right_logical_row<DISPLAY_HEIGHT),
                          (left_logical_row>=0 && left_logical_row<DISPLAY_HEIGHT)};
    reg pending_bank,pending_epoch,pending_discard;
    reg [11:0] pending_row;
    always @(posedge pixel_clk or negedge rst_n) begin
        if(!rst_n) begin
            mode<=0;swap_needed<=0;preload_needed<=0;epoch<=0;
            active_bank<=0;frame_enabled<=0;line_enabled<=0;tag_valid<=0;tag_epoch<=0;
            tag_row[0]<=0;tag_row[1]<=0;tag_cameras[0]<=0;tag_cameras[1]<=0;
            pending_bank<=0;pending_epoch<=0;pending_row<=0;pending_discard<=0;
        end else begin
            if(blank_start) begin
                swap_needed<=1;preload_needed<=0;epoch<=~epoch;tag_valid<=0;
                frame_enabled<=0;mode<=requested_mode;pending_discard<=1;
            end
            if(swap_request) swap_needed<=0;
            if(swap_done && !blank_start) preload_needed<=1;
            if(job_valid) begin
                pending_bank<=job_bank;pending_row<=job_row;pending_epoch<=epoch;
                pending_discard<=0;
                tag_valid[job_bank]<=0;
                if(first_job) preload_needed<=0;
            end
            if(cache_done && !pending_discard && !blank_start) begin
                tag_valid[pending_bank]<=1;tag_epoch[pending_bank]<=pending_epoch;
                tag_row[pending_bank]<=pending_row;tag_cameras[pending_bank]<=loaded_valid;
            end
            if(line_start) begin
                if(y==0) frame_enabled<=match_line && frame_valid;
                line_enabled<=match_line;
                if(match_line) active_bank<=line_bank;
            end
        end
    end
    wire [15:0] lp,rp;wire lp_valid,rp_valid;
    stereo_line_cache #(.IMAGE_W(IMAGE_W)) cache(
        rst_n,pixel_clk,storage_clk,job_valid,cache_ready,job_bank,left_base,right_base,
        job_left_row,job_right_row,need_rows,cache_done,loaded_valid,memory_valid,memory_ready,
        memory_addr,memory_done,memory_error,memory_data,line_bank,
        lreq && line_available && tag_cameras[line_bank][0],
        rreq && line_available && tag_cameras[line_bank][1],lx,rx,lp,rp,lp_valid,rp_valid);
    stereo_stream_core #(.IMAGE_W(IMAGE_W),.IMAGE_H(DISPLAY_HEIGHT),.OVERLAP(OVERLAP),.DY(DY))
        core(pixel_clk,rst_n,x,map_y,td,th,tv,mode,lreq,rreq,lx,ly,rx,ry,
             lp,rp,lp_valid,rp_valid,de,hs,vs,rgb565,missing_pixels);
endmodule

// Pixel-domain request -> storage frame boundary -> coherent descriptor return.
// The caller drains all old reads before requesting. Result fields are held
// stable through the next request; only toggles pass through synchronizers.
module display_frame_bridge(
    input wire rst_n,pixel_clk,storage_clk,
    input wire swap_request,
    output wire swap_ready,
    output reg swap_done,
    output reg frame_valid,
    output reg [27:0] left_base,right_base,
    output reg frame_boundary,
    input wire storage_frame_valid,
    input wire [27:0] storage_left_base,storage_right_base
);
    reg req,ack,waiting;
    (* async_reg="true" *) reg [1:0] ack_sync,req_sync;
    reg result_valid;reg [27:0] result_left,result_right;
    reg [1:0] state;
    assign swap_ready=!waiting;
    always @(posedge pixel_clk or negedge rst_n) begin
        if(!rst_n) begin
            req<=0;waiting<=0;ack_sync<=0;swap_done<=0;frame_valid<=0;left_base<=0;right_base<=0;
        end else begin
            ack_sync<={ack_sync[0],ack};swap_done<=0;
            if(swap_request && swap_ready) begin req<=~req;waiting<=1;end
            if(waiting && ack_sync[1]==req) begin
                waiting<=0;swap_done<=1;frame_valid<=result_valid;
                left_base<=result_left;right_base<=result_right;
            end
        end
    end
    always @(posedge storage_clk or negedge rst_n) begin
        if(!rst_n) begin
            req_sync<=0;ack<=0;state<=0;frame_boundary<=0;
            result_valid<=0;result_left<=0;result_right<=0;
        end else begin
            req_sync<={req_sync[0],req};frame_boundary<=0;
            case(state)
            0: if(req_sync[1]!=ack) begin frame_boundary<=1;state<=1;end
            1: state<=2; // Producer samples the boundary pulse at this edge.
            2: begin
                result_valid<=storage_frame_valid;result_left<=storage_left_base;result_right<=storage_right_base;
                ack<=req_sync[1];state<=0;
            end
            default: state<=0;
            endcase
        end
    end
endmodule

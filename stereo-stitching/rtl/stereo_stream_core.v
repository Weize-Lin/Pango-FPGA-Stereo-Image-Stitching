// Fixed-latency interface to two independent line/frame read ports.
// Requests sampled at edge N must return data/valid after edge N.
// Source memory may not stall display timing. A missing response blanks that
// camera contribution and increments missing_pixels for the affected output.
module stereo_stream_core #(
    parameter IMAGE_W=640,IMAGE_H=720,OVERLAP=64,DY=0
)(
    input wire clk,rst_n,
    input wire [11:0] x,y,
    input wire de_in,hs_in,vs_in,
    input wire [1:0] mode,
    output wire left_req,right_req,
    output wire [11:0] left_x,left_y,right_x,right_y,
    input wire [15:0] left_pixel,right_pixel,
    input wire left_response_valid,right_response_valid,
    output wire de_out,hs_out,vs_out,
    output wire [15:0] pixel_out,
    output reg [31:0] missing_pixels
);
    wire lv,rv;wire [8:0] alpha;
    reg l1,r1,d1,h1,v1;reg [8:0] a1;
    stitch_map #(.IMAGE_W(IMAGE_W),.IMAGE_H(IMAGE_H),.OVERLAP(OVERLAP),.DY(DY))
      mapping(x,y,mode,lv,rv,left_x,left_y,right_x,right_y,alpha);
    assign left_req=de_in && lv;
    assign right_req=de_in && rv;
    always @(posedge clk or negedge rst_n) begin
        if(!rst_n) begin l1<=0;r1<=0;d1<=0;h1<=0;v1<=0;a1<=0;missing_pixels<=0;end
        else begin
            l1<=left_req;r1<=right_req;d1<=de_in;h1<=hs_in;v1<=vs_in;a1<=alpha;
            if(d1 && ((l1 && !left_response_valid)||(r1 && !right_response_valid)))
                missing_pixels<=missing_pixels+1'b1;
        end
    end
    rgb565_blend blend(clk,rst_n,d1,h1,v1,l1 && left_response_valid,
      r1 && right_response_valid,left_pixel,right_pixel,a1,de_out,hs_out,vs_out,pixel_out);
endmodule

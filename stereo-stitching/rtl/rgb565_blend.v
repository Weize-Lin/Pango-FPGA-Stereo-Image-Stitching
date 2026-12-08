// Alpha 0 = left, 256 = right; per-channel round-to-nearest.
// Inputs at edge N produce outputs after edge N+1 (two register stages).
module rgb565_blend(
    input wire clk, rst_n,
    input wire valid_in, hs_in, vs_in,
    input wire left_valid, right_valid,
    input wire [15:0] left_pixel, right_pixel,
    input wire [8:0] alpha,
    output reg valid_out, hs_out, vs_out,
    output reg [15:0] pixel_out
);
    wire [8:0] a= !left_valid ? 9'd256 : (!right_valid ? 9'd0 : alpha);
    wire [15:0] l=left_valid ? left_pixel : 16'd0;
    wire [15:0] r=right_valid ? right_pixel : 16'd0;
    reg [13:0] red_sum, blue_sum;
    reg [14:0] green_sum;
    reg v1,h1,s1;
    always @(posedge clk or negedge rst_n) begin
        if(!rst_n) begin
            red_sum<=0; green_sum<=0; blue_sum<=0;
            v1<=0;h1<=0;s1<=0;
            valid_out<=0;hs_out<=0;vs_out<=0;pixel_out<=0;
        end else begin
            red_sum<=l[15:11]*(9'd256-a)+r[15:11]*a+14'd128;
            green_sum<=l[10:5]*(9'd256-a)+r[10:5]*a+15'd128;
            blue_sum<=l[4:0]*(9'd256-a)+r[4:0]*a+14'd128;
            v1<=valid_in; h1<=hs_in; s1<=vs_in;
            valid_out<=v1;hs_out<=h1;vs_out<=s1;
            pixel_out<=v1 ? {red_sum[12:8],green_sum[13:8],blue_sum[12:8]} : 16'd0;
        end
    end
endmodule

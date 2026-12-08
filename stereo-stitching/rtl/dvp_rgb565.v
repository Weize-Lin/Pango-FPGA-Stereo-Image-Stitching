// DVP: high VSYNC = blanking; HREF high = bytes, most significant byte first.
// ready is already synchronous to pclk. Start capture only at a frame boundary.
// Odd line byte is discarded; frame start discards any partial pixel.
module dvp_rgb565(
    input wire pclk,rst_n,ready,vsync,href,
    input wire [7:0] data,
    output reg [15:0] pixel,
    output reg valid,sof,
    output reg [11:0] x,y,
    output reg odd_line
);
    reg [7:0] high_byte;
    reg half,vs_d,href_d,active,first_pixel;
    reg [11:0] column,row;
    always @(posedge pclk or negedge rst_n) begin
        if(!rst_n) begin
            pixel<=0;valid<=0;sof<=0;x<=0;y<=0;odd_line<=0;
            high_byte<=0;half<=0;vs_d<=1;href_d<=0;
            active<=0;first_pixel<=1;column<=0;row<=0;
        end else begin
            vs_d<=vsync;href_d<=href;valid<=0;sof<=0;odd_line<=0;
            if(!ready) begin active<=0;half<=0;end
            else if(vsync) begin
                active<=0;half<=0;column<=0;row<=0;first_pixel<=1;
            end else if(vs_d && !vsync) begin
                active<=1;half<=0;column<=0;row<=0;first_pixel<=1;
            end else if(active) begin
                if(href) begin
                    if(!half) begin high_byte<=data;half<=1;end
                    else begin
                        pixel<={high_byte,data};valid<=1;half<=0;
                        x<=column;y<=row;column<=column+1'b1;
                        sof<=first_pixel;first_pixel<=0;
                    end
                end else begin
                    half<=0;column<=0;
                    if(href_d) begin row<=row+1'b1;odd_line<=half;end
                end
            end
        end
    end
endmodule

// Eight 160-column RGB888 bars in a 1280x720 canvas, one output register stage.
module video_colorbars(
    input wire clk,rst_n,
    output reg hs,vs,de,
    output reg [7:0] red,green,blue
);
    wire [11:0] x,y;wire th,tv,td;
    reg [23:0] color;
    video_timing timing(clk,rst_n,x,y,td,th,tv);
    always @* begin
        if(x<160) color=24'hffffff;
        else if(x<320) color=24'hffff00;
        else if(x<480) color=24'h00ffff;
        else if(x<640) color=24'h00ff00;
        else if(x<800) color=24'hff00ff;
        else if(x<960) color=24'hff0000;
        else if(x<1120) color=24'h0000ff;
        else color=24'h000000;
    end
    always @(posedge clk or negedge rst_n) begin
        if(!rst_n) begin hs<=0;vs<=0;de<=0;red<=0;green<=0;blue<=0;end
        else begin
            hs<=th;vs<=tv;de<=td;
            {red,green,blue}<=td ? color : 24'd0;
        end
    end
endmodule

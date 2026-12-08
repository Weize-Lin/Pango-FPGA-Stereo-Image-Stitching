// 1280x720, 1650x750 total. 74.25MHz -> 60Hz, 37.125MHz -> 30Hz.
module video_timing #(
    parameter H_ACTIVE=1280,H_FRONT=110,H_SYNC=40,H_BACK=220,
    parameter V_ACTIVE=720,V_FRONT=5,V_SYNC=5,V_BACK=20
)(
    input wire clk,rst_n,
    output reg [11:0] x,y,
    output wire de,hs,vs
);
    localparam HT=H_ACTIVE+H_FRONT+H_SYNC+H_BACK;
    localparam VT=V_ACTIVE+V_FRONT+V_SYNC+V_BACK;
    always @(posedge clk or negedge rst_n) begin
        if(!rst_n) begin x<=0;y<=0;end
        else if(x==HT-1) begin
            x<=0; y<=(y==VT-1)?0:y+1'b1;
        end else x<=x+1'b1;
    end
    assign de=(x<H_ACTIVE && y<V_ACTIVE);
    assign hs=(x>=H_ACTIVE+H_FRONT && x<H_ACTIVE+H_FRONT+H_SYNC);
    assign vs=(y>=V_ACTIVE+V_FRONT && y<V_ACTIVE+V_FRONT+V_SYNC);
endmodule

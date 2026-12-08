// Output-to-source mapping. One request per clock, combinational coordinates.
// Right image origin = (IMAGE_W-OVERLAP, DY). Positive DY moves it down.
// Mode 0: feather; 1: hard seam; 2: side-by-side. Mode is stable for a frame.
module stitch_map #(
    parameter IMAGE_W=640, IMAGE_H=720, OVERLAP=64, DY=0
)(
    input wire [11:0] x, y,
    input wire [1:0] mode,
    output wire left_valid, right_valid,
    output wire [11:0] left_x, left_y, right_x, right_y,
    output reg [8:0] alpha
);
    localparam RIGHT_X=IMAGE_W-OVERLAP;
    wire split=(mode==2);
    wire signed [13:0] ry=$signed({2'b00,y})-DY;
    wire [12:0] origin=split ? IMAGE_W : RIGHT_X;
    assign left_x=x;
    assign left_y=y;
    assign right_x={1'b0,x}-origin;
    assign right_y=split ? y : ry[11:0];
    assign left_valid=(x<IMAGE_W && y<IMAGE_H);
    assign right_valid=({1'b0,x}>=origin && {1'b0,x}<origin+IMAGE_W &&
                         (split ? y<IMAGE_H : (ry>=0 && ry<IMAGE_H)));
    always @* begin
        alpha=0;
        if (!left_valid && right_valid) alpha=256;
        else if (left_valid && right_valid) begin
            if (mode==1) alpha=(x>=RIGHT_X+OVERLAP/2) ? 256 : 0;
            else alpha=((x-RIGHT_X)*256)/(OVERLAP-1);
        end
    end
endmodule

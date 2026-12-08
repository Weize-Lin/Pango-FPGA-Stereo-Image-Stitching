// Pixel-domain integration target; source reads model one-cycle line RAM.
// Caller supplies pixel clock, reset and a synchronized requested_mode.
module stereo_pattern_top(
    input wire pixel_clk,rst_n,
    input wire [1:0] requested_mode,
    output wire de,hs,vs,
    output wire [15:0] rgb565
);
    wire [11:0] x,y,lx,ly,rx,ry;
    wire lreq,rreq,td,th,tv;
    wire [31:0] unused_missing;
    reg [1:0] mode;
    reg [15:0] lp,rp;
    reg lv,rv;
    wire [11:0] scene_rx=rx+12'd576;
    always @(posedge pixel_clk or negedge rst_n) begin
        if(!rst_n) begin mode<=0;lp<=0;rp<=0;lv<=0;rv<=0;end
        else begin
            if(x==0 && y==720) mode<=requested_mode;
            lp<={lx[8:4],ly[8:3],(lx[8:4]^ly[8:4])};
            rp<={scene_rx[8:4],ry[8:3],(scene_rx[8:4]^ry[8:4])};
            lv<=lreq;rv<=rreq;
        end
    end
    video_timing timing(pixel_clk,rst_n,x,y,td,th,tv);
    stereo_stream_core core(pixel_clk,rst_n,x,y,td,th,tv,mode,
        lreq,rreq,lx,ly,rx,ry,lp,rp,lv,rv,de,hs,vs,rgb565,unused_missing);
endmodule

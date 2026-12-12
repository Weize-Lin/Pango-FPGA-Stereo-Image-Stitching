// Candidate for the local 100H/27MHz/MS7210 reference, pending real-board check.
// No camera, DDR or external reset connection is required by this diagnostic.
module hdmi_colorbar_top(
    input wire sys_clk,
    output wire pix_clk,
    output wire hs_out,vs_out,de_out,
    output wire [7:0] r_out,g_out,b_out,
    output wire rstn_out,iic_tx_scl,
    inout wire iic_tx_sda,
    output reg heart_beat_led,
    output wire hdmi_int_led
);
    wire pixel_clk,cfg_clk,unused_clk,locked;
    hdmi_demo_pll u_pll(.clkin1(sys_clk),.clkout0(pixel_clk),.clkout1(cfg_clk),
        .clkout2(unused_clk),.lock(locked));
    // Data changes on pixel_clk rising edges; the forwarded rising edge is
    // half a pixel period later, giving the external receiver setup time.
    assign pix_clk=~pixel_clk;
    (* async_reg="true" *) reg [1:0] cfg_release,pixel_release;
    reg [13:0] startup;
    always @(posedge cfg_clk or negedge locked)
        if(!locked) cfg_release<=0;else cfg_release<={cfg_release[0],1'b1};
    always @(posedge cfg_clk or negedge locked) begin
        if(!locked) startup<=0;
        else if(!cfg_release[1]) startup<=0;
        else if(startup!=10000) startup<=startup+1'b1;
    end
    assign rstn_out=(startup==10000);
    // Each domain releases its reset from PLL lock in its own clock domain.
    // Video need not wait for the transmitter's 1ms configuration reset.
    always @(posedge pixel_clk or negedge locked)
        if(!locked) pixel_release<=0;else pixel_release<={pixel_release[0],1'b1};
    video_colorbars bars(pixel_clk,pixel_release[1],hs_out,vs_out,de_out,r_out,g_out,b_out);
    ms72xx_ctl transmitter(.clk(cfg_clk),.rst_n(rstn_out),.init_over_rx(),
        .init_over(hdmi_int_led),.iic_scl(iic_tx_scl),.iic_sda(iic_tx_sda));
    reg [23:0] heartbeat_count;
    always @(posedge sys_clk or negedge locked) begin
        if(!locked) begin heartbeat_count<=0;heart_beat_led<=0;end
        else if(heartbeat_count==13499999) begin
            heartbeat_count<=0;heart_beat_led<=~heart_beat_led;
        end else heartbeat_count<=heartbeat_count+1'b1;
    end
endmodule

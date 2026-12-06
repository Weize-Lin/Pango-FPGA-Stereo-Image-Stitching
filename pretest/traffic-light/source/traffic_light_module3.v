`timescale 1ns/1ps
// Remote lab module 3: J25. Official example: LED0 red, LED1 yellow, LED2 green.
module traffic_light_module3 #(
    parameter integer CLK_HZ = 27000000,
    parameter integer DEBOUNCE_CYCLES = 540000
)(
    input wire clk,
    input wire rst_n,
    input wire force_red_n,
    output wire [11:0] traffic_led_n,
    output wire heartbeat
);
    traffic_light_top #(
        .CLK_HZ(CLK_HZ), .DEBOUNCE_CYCLES(DEBOUNCE_CYCLES),
        .GREEN_INDEX(2), .YELLOW_INDEX(1), .RED_INDEX(0)
    ) u_traffic (
        .clk(clk), .rst_n(rst_n), .force_red_n(force_red_n),
        .traffic_led_n(traffic_led_n)
    );
    reg [31:0] heartbeat_count = 0;
    always @(posedge clk) begin
        if (heartbeat_count == CLK_HZ - 1) heartbeat_count <= 0;
        else heartbeat_count <= heartbeat_count + 1'b1;
    end
    assign heartbeat = (heartbeat_count < CLK_HZ / 2);
endmodule

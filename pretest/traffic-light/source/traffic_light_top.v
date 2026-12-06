`timescale 1ns/1ps
module traffic_light_top #(
    parameter integer CLK_HZ = 27000000,
    parameter integer DEBOUNCE_CYCLES = 540000, // 20 ms at 27 MHz
    // Provisional LED slots, to be matched to physical colors remotely.
    parameter integer GREEN_INDEX = 0,
    parameter integer YELLOW_INDEX = 1,
    parameter integer RED_INDEX = 2
)(
    input wire clk,
    input wire rst_n,
    input wire force_red_n,
    output reg [11:0] traffic_led_n
);
    // Asynchronous assertion and two-clock synchronous reset release.
    // Initial value also supplies a short power-up reset on this FPGA.
    reg [1:0] reset_pipe = 2'b00;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) reset_pipe <= 2'b00;
        else reset_pipe <= {reset_pipe[0], 1'b1};
    end
    wire reset_ok = reset_pipe[1];

    reg [1:0] key_sync;
    reg key_stable_n;
    reg [31:0] debounce_count;
    reg force_press;
    always @(posedge clk or negedge reset_ok) begin
        if (!reset_ok) begin
            key_sync <= 2'b11;
            key_stable_n <= 1'b1;
            debounce_count <= 0;
            force_press <= 1'b0;
        end else begin
            key_sync <= {key_sync[0], force_red_n};
            force_press <= 1'b0;
            if (key_sync[1] == key_stable_n) begin
                debounce_count <= 0;
            end else if (debounce_count == DEBOUNCE_CYCLES - 1) begin
                debounce_count <= 0;
                key_stable_n <= key_sync[1];
                force_press <= !key_sync[1];
            end else begin
                debounce_count <= debounce_count + 1'b1;
            end
        end
    end

    wire green, yellow, red;
    traffic_light_core #(.CLK_HZ(CLK_HZ)) u_core (
        .clk(clk), .rst_n(reset_ok), .force_press(force_press),
        .green(green), .yellow(yellow), .red(red)
    );
    always @* begin
        traffic_led_n = 12'hfff;
        traffic_led_n[GREEN_INDEX] = !green;
        traffic_led_n[YELLOW_INDEX] = !yellow;
        traffic_led_n[RED_INDEX] = !red;
    end
endmodule

`timescale 1ns/1ps
// Single-clock controller. force_press is a one-cycle, debounced pulse.
module traffic_light_core #(
    parameter integer CLK_HZ = 27000000
)(
    input wire clk,
    input wire rst_n,
    input wire force_press,
    output wire green,
    output wire yellow,
    output wire red
);
    localparam [1:0] GREEN = 2'd0, YELLOW = 2'd1,
                     RED = 2'd2, FORCED_RED = 2'd3;
    reg [1:0] state;
    reg [31:0] tick_count;
    reg [2:0] seconds_count;
    wire [2:0] duration = (state == YELLOW) ? 3'd1 :
                          (state == FORCED_RED) ? 3'd5 : 3'd3;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= GREEN;
            tick_count <= 0;
            seconds_count <= 0;
        end else if (force_press && state != FORCED_RED) begin
            // Start a fresh five-second interval, even during normal red.
            state <= FORCED_RED;
            tick_count <= 0;
            seconds_count <= 0;
        end else if (tick_count == CLK_HZ - 1) begin
            tick_count <= 0;
            if (seconds_count == duration - 1) begin
                seconds_count <= 0;
                case (state)
                    GREEN: state <= YELLOW;
                    YELLOW: state <= RED;
                    default: state <= GREEN;
                endcase
            end else begin
                seconds_count <= seconds_count + 1'b1;
            end
        end else begin
            tick_count <= tick_count + 1'b1;
        end
    end

    assign green = (state == GREEN);
    assign yellow = (state == YELLOW);
    assign red = (state == RED || state == FORCED_RED);
endmodule

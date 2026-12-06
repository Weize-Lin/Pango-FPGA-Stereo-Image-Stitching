`timescale 1ns/1ps
module tb_traffic_light_module3;
    reg clk = 0;
    always #5 clk = !clk;
    reg rst_n = 0, request = 0;
    wire g, y, r;
    traffic_light_core #(.CLK_HZ(8)) dut (
        .clk(clk), .rst_n(rst_n), .force_press(request),
        .green(g), .yellow(y), .red(r)
    );
    reg top_rst_n = 0, key_n = 1;
    wire [11:0] leds;
    wire heartbeat;
    traffic_light_module3 #(.CLK_HZ(40), .DEBOUNCE_CYCLES(4)) top_dut (
        .clk(clk), .rst_n(top_rst_n), .force_red_n(key_n),
        .traffic_led_n(leds), .heartbeat(heartbeat)
    );
    integer i, phase, pulses = 0;
    always @(posedge clk) begin
        #2;
        if (top_dut.u_traffic.force_press) pulses = pulses + 1;
        if (rst_n && {g,y,r} != 3'b100 && {g,y,r} != 3'b010 &&
                     {g,y,r} != 3'b001) $fatal(1, "Core outputs not one-hot");
        if (top_dut.u_traffic.reset_ok && leds != 12'hffb &&
            leds != 12'hffd && leds != 12'hffe)
            $fatal(1, "Top polarity/mapping/unused LEDs incorrect");
    end

    task step;
        @(posedge clk); #1;
    endtask
    task check(input [2:0] expected);
        if ({g,y,r} !== expected)
            $fatal(1, "Expected GYR=%b got %b at %t", expected, {g,y,r}, $time);
    endtask
    task reset_core;
        @(negedge clk); rst_n = 0; request = 0;
        step();
        @(negedge clk); rst_n = 1;
        check(3'b100);
    endtask
    // Check every edge, including the exact last edge of each phase.
    task hold_phase(input integer cycles, input [2:0] before_color,
                    input [2:0] after_color);
        for (integer n = 1; n <= cycles; n = n + 1) begin
            step();
            if (n == cycles) check(after_color);
            else check(before_color);
        end
    endtask

    initial begin
        reset_core();
        repeat (3) begin
            hold_phase(24, 3'b100, 3'b010);
            hold_phase(8, 3'b010, 3'b001);
            hold_phase(24, 3'b001, 3'b100);
        end
        $display("PASS: three complete cycles, exact 3/1/3 durations");

        for (phase = 0; phase < 3; phase = phase + 1) begin
            reset_core();
            if (phase > 0) repeat (24) step();
            if (phase > 1) repeat (8) step();
            repeat (3) step();
            @(negedge clk); request = 1;
            step(); check(3'b001);
            @(negedge clk); request = 0;
            // Another pulse during forced red must not extend the interval.
            repeat (10) begin step(); check(3'b001); end
            @(negedge clk); request = 1;
            step(); check(3'b001);
            @(negedge clk); request = 0;
            hold_phase(29, 3'b001, 3'b100);
            hold_phase(24, 3'b100, 3'b010);
        end
        $display("PASS: preemption from all three colors; five seconds; repeat ignored; restart green");

        reset_core();
        repeat (23) step();
        @(negedge clk); request = 1;
        step(); check(3'b001); // Request wins over green-to-yellow transition.
        @(negedge clk); request = 0;
        hold_phase(40, 3'b001, 3'b100);
        reset_core();
        $display("PASS: boundary priority and reset");

        @(negedge clk); top_rst_n = 1;
        repeat (10) step();
        if (leds !== 12'hffb) $fatal(1, "Initial top green failed");
        // A short low pulse is below the four-sample debounce threshold.
        @(negedge clk); key_n = 0;
        repeat (2) step();
        @(negedge clk); key_n = 1;
        repeat (10) step();
        if (pulses != 0) $fatal(1, "Bounce triggered a press");
        @(negedge clk); key_n = 0;
        i = 0;
        while (leds !== 12'hffe && i < 15) begin step(); i = i + 1; end
        if (leds !== 12'hffe) $fatal(1, "Debounced press did not force red");
        for (i = 1; i <= 200; i = i + 1) begin
            step();
            if (i < 200 && leds !== 12'hffe) $fatal(1, "Forced red ended early");
        end
        if (leds !== 12'hffb) $fatal(1, "Forced red did not end at five seconds");
        repeat (10) step();
        if (pulses != 1 || leds !== 12'hffb) $fatal(1, "Held key retriggered");
        @(negedge clk); key_n = 1;
        repeat (10) step();
        @(negedge clk); key_n = 0;
        repeat (10) step();
        if (pulses != 2 || leds !== 12'hffe) $fatal(1, "Release/repress failed");
        @(negedge clk); top_rst_n = 0;
        step();
        if (leds !== 12'hffb) $fatal(1, "Reset during forced red failed");
        $display("PASS: synchronization, debounce, active-low mapping, held key, repress and reset");
        $display("ALL TESTS PASSED");
        $finish;
    end
    initial begin
        #100000;
        $fatal(1, "Simulation timeout");
    end
endmodule

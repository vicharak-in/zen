// tb-tetris-pad.v - checks tetris_pad: one event per tap, auto repeat of a held direction, counter-clockwise = three turns, hard drop, no event while busy

`timescale 1ns/1ps
`default_nettype none

module tb_tetris_pad;
    // Clock, millisecond tick and the fake core busy flag
    reg clk = 0, tick = 0, busy = 0;
    // Button inputs
    reg left = 0, right = 0, up = 0, down = 0, a = 0, b = 0;
    // Pad outputs
    wire ev_left, ev_right, ev_rot, ev_drop, softd;
    // Event counters and failures
    integer n_left = 0, n_right = 0, n_rot = 0, n_drop = 0, fails = 0;
    // Clocks since the last tick pulse
    integer tc = 0;

    // This contains the instantiation for the pad under test
    tetris_pad #(.DAS_MS(20), .ARR_MS(5)) dut (
        .clk(clk), .tick(tick), .busy(busy), .left(left), .right(right), .up(up), .down(down), .a(a), .b(b),
        .ev_left(ev_left), .ev_right(ev_right), .ev_rot(ev_rot), .ev_drop(ev_drop), .softd(softd)
    );

    // 25 MHz clock
    always #20 clk = ~clk;
    // A tick every 100 clocks (stands in for the millisecond)
    always @(posedge clk) begin tc <= (tc == 99) ? 0 : tc + 1; tick <= (tc == 99); end
    // The fake core: busy for 10 clocks after an event, and an event during busy is a failure
    integer bz = 0;
    always @(posedge clk) begin
        if (bz > 0) bz <= bz - 1;
        busy <= (bz > 1);
        if (ev_left | ev_right | ev_rot | ev_drop) begin
            if (busy) begin $display("FAIL: event while busy"); fails = fails + 1; end
            bz <= 10;
        end
        if (ev_left)  n_left  <= n_left + 1;
        if (ev_right) n_right <= n_right + 1;
        if (ev_rot)   n_rot   <= n_rot + 1;
        if (ev_drop)  n_drop  <= n_drop + 1;
    end

    // Waits for the given number of ticks
    task wait_ms(input integer n); integer i; begin for (i = 0; i < n; i = i + 1) @(posedge tick); end endtask
    // Checks one counter against its expected value
    task check(input [127:0] name, input integer got, input integer want); begin
        if (got != want) begin $display("FAIL %0s: got %0d want %0d", name, got, want); fails = fails + 1; end
    end endtask

    // The test sequence
    initial begin
        wait_ms(5);
        // A tap on Left: exactly one move
        left = 1; wait_ms(3); left = 0; wait_ms(10);
        check("tap left", n_left, 1);
        // A tap on Right: exactly one move
        right = 1; wait_ms(3); right = 0; wait_ms(10);
        check("tap right", n_right, 1);
        // Hold Left for 50 ms: the first move at once, then repeats after DAS (20) every ARR (5): about 1 + 6
        n_left = 0; left = 1; wait_ms(50); left = 0; wait_ms(10);
        if (n_left < 5 || n_left > 9) begin $display("FAIL repeat: %0d", n_left); fails = fails + 1; end
        // A: one clockwise turn
        n_rot = 0; a = 1; wait_ms(3); a = 0; wait_ms(10);
        check("A rot", n_rot, 1);
        // B: three clockwise turns
        n_rot = 0; b = 1; wait_ms(3); b = 0; wait_ms(10);
        check("B rot", n_rot, 3);
        // Up: one hard drop
        up = 1; wait_ms(3); up = 0; wait_ms(10);
        check("up drop", n_drop, 1);
        // Down is passed on as the softd drop level
        down = 1; wait_ms(1); if (!softd) begin $display("FAIL softd"); fails = fails + 1; end
        down = 0; wait_ms(1);
        if (fails == 0) $display("PASS: tetris_pad"); else $display("FAILED: %0d", fails);
        $finish;
    end
endmodule

`default_nettype wire

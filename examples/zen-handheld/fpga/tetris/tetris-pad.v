// tetris_pad.v - turns the six buttons into Tetris events for the unchanged tetris_core
//   Left / Right   move the piece, held = auto repeat (first repeat after DAS_MS, then every ARR_MS)
//   A              rotate clockwise        B   rotate counter-clockwise (three clockwise turns)
//   Up             hard drop               Down held   softd drop (the level `softd` makes tetris_game add gravity steps)
// The core only takes an event while it is idle, so presses are remembered here and handed over one at a time

`default_nettype none

module tetris_pad #(
    parameter DAS_MS = 200,   // time (ms) a direction is held before it starts repeating
    parameter ARR_MS = 60     // time (ms) between repeats
) (
    input  wire clk,        // fabric clock
    input  wire tick,       // one-clock pulse every millisecond
    input  wire busy,       // the core is working on an event
    input  wire left,       // D-pad Left, 1 = pressed
    input  wire right,      // D-pad Right, 1 = pressed
    input  wire up,         // D-pad Up, 1 = pressed
    input  wire down,       // D-pad Down, 1 = pressed
    input  wire a,          // button A, 1 = pressed
    input  wire b,          // button B, 1 = pressed
    output reg  ev_left,    // one-clock pulse: move left
    output reg  ev_right,   // one-clock pulse: move right
    output reg  ev_rot,     // one-clock pulse: rotate clockwise
    output reg  ev_drop,    // one-clock pulse: hard drop
    output wire softd        // level: softd drop is held
);
    // Soft drop is simply the Down button
    assign softd = down;

    // Button levels one clock earlier, for the press edges
    reg left_q = 1'b0, right_q = 1'b0, up_q = 1'b0, a_q = 1'b0, b_q = 1'b0;
    // Milliseconds each direction has been held, and the repeat phase (0 = waiting for DAS_MS, 1 = repeating)
    reg [9:0] tl = 10'd0, tr = 10'd0;
    reg       rl = 1'b0,  rr = 1'b0;
    // Requests waiting for the core: sideways moves, rotations still to do (0..7) and a hard drop
    reg       pl = 1'b0, pr = 1'b0, pd = 1'b0;
    reg [2:0] prot = 3'd0;
    // Clocks to wait after an event, so the core has time to raise busy before the next one
    reg [2:0] cool = 3'd0;
    // Next values of the requests, worked out step by step inside the block so that a press and a hand-over in the same clock both count
    reg       n_pl, n_pr, n_pd;
    reg [2:0] n_rot;

    // This block remembers presses, makes the auto repeat and hands one event at a time to the core
    always @(posedge clk) begin
        // Sample the buttons for the edge detectors
        left_q <= left; right_q <= right; up_q <= up; a_q <= a; b_q <= b;
        // No event by default: events last one clock
        ev_left <= 1'b0; ev_right <= 1'b0; ev_rot <= 1'b0; ev_drop <= 1'b0;
        // Start from the current requests
        n_pl = pl; n_pr = pr; n_pd = pd; n_rot = prot;
        // Count down the wait after an event
        if (cool != 3'd0) cool <= cool - 3'd1;
        // When the core is idle and the last event is old enough, hand over one request (drop, then rotate, then left, then right)
        if (!busy && cool == 3'd0) begin
            if (pd)             begin ev_drop  <= 1'b1; n_pd = 1'b0; cool <= 3'd4; end
            else if (prot != 0) begin ev_rot   <= 1'b1; n_rot = prot - 3'd1; cool <= 3'd4; end
            else if (pl)        begin ev_left  <= 1'b1; n_pl = 1'b0; cool <= 3'd4; end
            else if (pr)        begin ev_right <= 1'b1; n_pr = 1'b0; cool <= 3'd4; end
        end
        // A new press of Left or Right asks for one move and restarts the repeat timer
        if (left && !left_q)   begin n_pl = 1'b1; tl <= 10'd0; rl <= 1'b0; end
        if (right && !right_q) begin n_pr = 1'b1; tr <= 10'd0; rr <= 1'b0; end
        // A new press of A asks for one clockwise turn, of B for three (= one counter-clockwise turn)
        if (a && !a_q && n_rot <= 3'd6) n_rot = n_rot + 3'd1;
        if (b && !b_q && n_rot <= 3'd4) n_rot = n_rot + 3'd3;
        // A new press of Up asks for a hard drop
        if (up && !up_q) n_pd = 1'b1;
        // Every millisecond: time the held directions and ask for a repeat when it is due
        if (tick) begin
            if (left && !right) begin
                if (tl < 10'd1023) tl <= tl + 10'd1;
                if (!rl && tl >= DAS_MS) begin rl <= 1'b1; tl <= 10'd0; n_pl = 1'b1; end
                else if (rl && tl >= ARR_MS) begin tl <= 10'd0; n_pl = 1'b1; end
            end
            if (right && !left) begin
                if (tr < 10'd1023) tr <= tr + 10'd1;
                if (!rr && tr >= DAS_MS) begin rr <= 1'b1; tr <= 10'd0; n_pr = 1'b1; end
                else if (rr && tr >= ARR_MS) begin tr <= 10'd0; n_pr = 1'b1; end
            end
        end
        // Store the new requests
        pl <= n_pl; pr <= n_pr; pd <= n_pd; prot <= n_rot;
    end
endmodule

`default_nettype wire

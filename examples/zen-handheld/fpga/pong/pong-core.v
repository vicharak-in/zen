// pong_core.v - the rules of "Chip Pong" in hardware: your paddle, an AI paddle, the ball with angles and growing speed, first to 7
// One tick event runs the whole step in a few clocks. Everything here equals model/pong_game.py.
`default_nettype none

module pong_core (
    input  wire         clk,        // 25 MHz fabric clock
    input  wire         rst,        // synchronous reset, starts a new game
    input  wire         restart,    // one-clock pulse: new game
    input  wire         ev_tick,    // one-clock pulse: run one game tick
    input  wire         a_in,       // button A held (paddle up)
    input  wire         b_in,       // button B held (paddle down)
    output wire         busy,       // 1 while a tick is being worked out
    output wire         over,       // game over
    output wire         hold_p,     // one-clock pulse: ask for a pause (not used by this game)
    output wire [9*8-1:0] state_o   // state bytes, same layout as pack() of the model
);
    // State machine states
    localparam [2:0] S_START = 3'd0;   // new game
    localparam [2:0] S_IDLE  = 3'd1;   // wait for a tick
    localparam [2:0] S_CTRL  = 3'd2;   // random step and both paddles
    localparam [2:0] S_BALL  = 3'd3;   // move the ball, bounce off the top and bottom
    localparam [2:0] S_HIT   = 3'd4;   // paddle hits
    localparam [2:0] S_GOAL  = 3'd5;   // goals and the end of the game

    // State, and the random generator (it keeps running across games)
    reg  [2:0]  state = S_START;
    reg  [15:0] lfsr = 16'hACE1;
    // Paddles (top y), scores, game over and the rally length (saturates at 15)
    reg  [7:0]  py = 8'd48, ay = 8'd48;
    reg  [3:0]  ps = 4'd0, as_ = 4'd0;
    reg         over_r = 1'b0;
    reg  [3:0]  rally = 4'd0;
    // Ball: top left corner and speed (two's complement)
    reg  signed [9:0] bx = 10'sd78, by = 10'sd58;
    reg  signed [4:0] vx = 5'sd3, vy = 5'sd1;

    // Busy except when idle; the pause pulse is not used
    assign busy   = (state != S_IDLE);
    assign over   = over_r;
    assign hold_p = 1'b0;

    // State bytes: your paddle y, AI paddle y, ball x, ball y, ball vx, ball vy (sign extended), your score, AI score, over
    assign state_o = {7'd0, over_r, 4'd0, as_, 4'd0, ps, {3{vy[4]}}, vy, {3{vx[4]}}, vx, by[7:0], bx[7:0], ay, py};

    // AI paddle: centre of the ball against the middle of the paddle
    wire signed [10:0] centre = $signed({by[9], by}) + 11'sd2;
    wire signed [10:0] mid    = $signed({3'b000, ay}) + 11'sd12;

    // Next ball position and the bounce off the top and bottom
    wire signed [9:0] bxn = bx + {{5{vx[4]}}, vx};
    wire signed [9:0] byn = by + {{5{vy[4]}}, vy};

    // Hits: left paddle (the player) and right paddle (the AI), and the angle from where the ball hits
    wire hit_l = vx[4] && (bx <= 10'sd11) && (bx + 10'sd3 >= 10'sd8)
                 && (by + 10'sd3 >= $signed({2'b00, py})) && (by <= $signed({2'b00, py}) + 10'sd23);
    wire hit_r = !vx[4] && (vx != 5'sd0) && (bx + 10'sd3 >= 10'sd148) && (bx <= 10'sd151)
                 && (by + 10'sd3 >= $signed({2'b00, ay})) && (by <= $signed({2'b00, ay}) + 10'sd23);
    wire signed [10:0] dl = ($signed({by[9], by}) + 11'sd2 - ($signed({3'b000, py}) + 11'sd12)) >>> 2;
    wire signed [10:0] dr = ($signed({by[9], by}) + 11'sd2 - ($signed({3'b000, ay}) + 11'sd12)) >>> 2;
    wire signed [4:0] vy_l = (dl > 11'sd4) ? 5'sd4 : ((dl < -11'sd4) ? -5'sd4 : dl[4:0]);
    wire signed [4:0] vy_r = (dr > 11'sd4) ? 5'sd4 : ((dr < -11'sd4) ? -5'sd4 : dr[4:0]);
    // Rally after this hit, and the ball speed that goes with it: 3, 4, 5, 6 (one more speed step every four hits)
    wire [3:0] rally_n = (rally == 4'd15) ? 4'd15 : rally + 4'd1;
    wire [1:0] rs_n = (rally_n >= 4'd12) ? 2'd3 : rally_n[3:2];
    wire signed [4:0] speed_n = 5'sd3 + $signed({3'b000, rs_n});

    // New serve: random vertical speed from the generator
    wire signed [4:0] serve_vy = $signed({2'b00, lfsr[2:0]}) - 5'sd3;

    // This block is the game state machine
    // A reset or restart starts a new game; each tick event walks through the states one small step per clock
    always @(posedge clk) begin
        if (rst || restart) begin
            state <= S_START;              // new game
        end else begin
            case (state)
                // Everything back to the start of a game (the random generator keeps running)
                S_START: begin
                    py <= 8'd48; ay <= 8'd48; ps <= 4'd0; as_ <= 4'd0; over_r <= 1'b0; rally <= 4'd0;
                    bx <= 10'sd78; by <= 10'sd58; vx <= 5'sd3; vy <= 5'sd1;
                    state <= S_IDLE;
                end
                // Wait for a tick; ticks are ignored after game over
                S_IDLE: begin
                    if (ev_tick && !over_r) state <= S_CTRL;
                end
                // Random step, your paddle (both buttons cancel) and the AI paddle
                S_CTRL: begin
                    lfsr <= (lfsr >> 1) ^ (lfsr[0] ? 16'hB400 : 16'h0000);
                    if (a_in && !b_in) py <= (py < 8'd3) ? 8'd0 : py - 8'd3;
                    else if (b_in && !a_in) py <= (py > 8'd93) ? 8'd96 : py + 8'd3;
                    if (centre < mid - 11'sd3) ay <= (ay < 8'd2) ? 8'd0 : ay - 8'd2;
                    else if (centre > mid + 11'sd3) ay <= (ay > 8'd94) ? 8'd96 : ay + 8'd2;
                    state <= S_BALL;
                end
                // The ball moves and bounces off the top and bottom
                S_BALL: begin
                    bx <= bxn;
                    if (byn < 10'sd0) begin
                        by <= -byn;
                        vy <= -vy;
                    end else if (byn > 10'sd116) begin
                        by <= 10'sd232 - byn;
                        vy <= -vy;
                    end else begin
                        by <= byn;
                    end
                    state <= S_HIT;
                end
                // A paddle hit sends the ball back faster, at an angle that depends on where it hit
                S_HIT: begin
                    if (hit_l) begin
                        rally <= rally_n; bx <= 10'sd12; vx <= speed_n; vy <= vy_l;
                    end else if (hit_r) begin
                        rally <= rally_n; bx <= 10'sd144; vx <= -speed_n; vy <= vy_r;
                    end
                    state <= S_GOAL;
                end
                // Goals: the ball is served again towards the side that was scored on; first to 7 ends the game
                S_GOAL: begin
                    if (bx < 10'sd0) begin
                        as_ <= as_ + 4'd1;
                        bx <= 10'sd78; by <= 10'sd58; vx <= -5'sd3; vy <= serve_vy; rally <= 4'd0;
                        if (as_ == 4'd6) over_r <= 1'b1;
                    end else if (bx > 10'sd156) begin
                        ps <= ps + 4'd1;
                        bx <= 10'sd78; by <= 10'sd58; vx <= 5'sd3; vy <= serve_vy; rally <= 4'd0;
                        if (ps == 4'd6) over_r <= 1'b1;
                    end
                    state <= S_IDLE;
                end
                default: state <= S_START;
            endcase
        end
    end
endmodule

`default_nettype wire

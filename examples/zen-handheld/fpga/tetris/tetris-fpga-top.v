// tetris_fpga_top.v - board top for Zen Tetris (Zen 8, Trion T8F81): the whole game runs in the FPGA
// Controls: Left/Right move (hold = repeat), A rotate clockwise, B rotate counter-clockwise, Up hard drop, Down soft drop
// The RP2350 only reads the frame over the Zen Link (see tetris_regs.v) and forwards it to the PC display
// Same port list as zink_aes_top.v, so the zink_aes peri.xml and sdc work after renaming to the project name
// Fabric clock: 25 MHz (PLL x16 / 32), as in zink_aes.sdc

`default_nettype none

module tetris_fpga_top (
    input  wire       clk,          // 25 MHz fabric clock from the PLL
    input  wire       link_clk_in,  // Zen Link CLK from the RP2350
    input  wire       link_csn_in,  // Zen Link CS_N from the RP2350
    input  wire [7:0] link_d_in,    // Zen Link data pins, input side
    output wire [7:0] link_d_out,   // Zen Link data pins, output side
    output wire [7:0] link_d_oe,    // Zen Link data pins, output enable
    input  wire       btn1,         // Button B (onboard button 1), active low
    input  wire       btn2,         // Button A (onboard button 2), active low
    input  wire       btn_up,       // D-pad Up, active low
    input  wire       btn_down,     // D-pad Down, active low
    input  wire       btn_left,     // D-pad Left, active low
    input  wire       btn_right,    // D-pad Right, active low
    output wire       led1,         // LED 1, active low: lit while btn1 is pressed
    output wire       led2          // LED 2, active low: lit while btn2 is pressed
);
    // Debounced levels of the six buttons (1 = pressed): B = pressed1, A = pressed2, then the D-pad
    wire pressed1;
    wire pressed2;
    wire p_up, p_down, p_left, p_right;
    // Power-on reset: low for the first clocks, so the game starts from a known state
    reg [3:0] por = 4'd0;
    wire rst = ~por[3];
    // Millisecond tick
    wire tick;
    // Game events from the buttons
    wire ev_left, ev_right, ev_rot, ev_drop;
    // Soft drop level (Down held)
    wire softd;
    // Game outputs
    wire         busy, over;
    wire [199:0] board;
    wire [15:0]  mask;
    wire [4:0]   px, py;
    wire [23:0]  score;
    wire [15:0]  lines;
    wire [7:0]   level;
    // Counts finished events so the MCU can detect a frame that changed while it was reading
    reg  [6:0]   seq = 7'd0;
    reg          busy_q = 1'b0;
    // Zen Link control and status words (not used by this design)
    wire [31:0] ctrl_flat;
    wire [31:0] stat_flat = 32'd0;
    // User bus between the link and the register map
    wire [15:0] usr_addr;
    wire        usr_wr;
    wire [7:0]  usr_wdata;
    wire        usr_rd;
    wire [7:0]  usr_rdata;

    // LEDs are active low, so a low pin lights the LED while the button is pressed
    assign led1 = ~pressed1;
    assign led2 = ~pressed2;

    // This block releases the power-on reset after 8 clocks and counts finished game events
    always @(posedge clk) begin
        if (por[3] == 1'b0) por <= por + 4'd1;          // run the reset counter until it reaches 8
        busy_q <= busy;                                 // previous busy
        if (busy_q && !busy) seq <= seq + 7'd1;         // an event just finished
    end

    // Unused inputs of the user bus are tied off here so the linter stays quiet
    wire _unused = ^{usr_wr, usr_rd, usr_wdata, ctrl_flat};

    // This contains the instantiation for the six debounced buttons
    gb_buttons u_btns (
        .clk(clk),
        .b_n(btn1), .a_n(btn2), .up_n(btn_up), .down_n(btn_down), .left_n(btn_left), .right_n(btn_right),
        .b(pressed1), .a(pressed2), .up(p_up), .down(p_down), .left(p_left), .right(p_right)
    );

    // This contains the instantiation for the millisecond tick
    tetris_tick #(.DIV(25000)) u_tick (
        .clk(clk), .tick(tick)
    );

    // This contains the instantiation for the button pad (D-pad, A and B become game events)
    tetris_pad u_pad (
        .clk(clk), .tick(tick), .busy(busy),
        .left(p_left), .right(p_right), .up(p_up), .down(p_down), .a(pressed2), .b(pressed1),
        .ev_left(ev_left), .ev_right(ev_right), .ev_rot(ev_rot), .ev_drop(ev_drop), .softd(softd)
    );

    // This contains the instantiation for the game
    tetris_game u_game (
        .clk(clk), .rst(rst), .tick(tick),
        .ev_left(ev_left), .ev_right(ev_right), .ev_rot(ev_rot), .ev_drop(ev_drop), .softd(softd),
        .busy(busy), .over(over), .board(board), .mask(mask), .px(px), .py(py), .score(score), .lines(lines), .level(level)
    );

    // This contains the instantiation for the register map
    tetris_regs u_regs (
        .addr(usr_addr), .buttons({p_right, p_left, p_down, p_up, pressed2, pressed1}), .board(board), .mask(mask), .px(px), .py(py), .score(score),
        .lines(lines), .level(level), .over(over), .seq(seq), .busy(busy), .rdata(usr_rdata)
    );

    // This contains the instantiation for the Zen Link slave
    zen_link #(
        .NCTRL (4),
        .NSTAT (4)
    ) u_link (
        .clk         (clk),
        .rst_n       (1'b1),
        .link_clk_in (link_clk_in),
        .link_csn_in (link_csn_in),
        .link_d_in   (link_d_in),
        .link_d_out  (link_d_out),
        .link_d_oe   (link_d_oe),
        .ctrl_flat   (ctrl_flat),
        .stat_flat   (stat_flat),
        .usr_addr    (usr_addr),
        .usr_wr      (usr_wr),
        .usr_wdata   (usr_wdata),
        .usr_rd      (usr_rd),
        .usr_rdata   (usr_rdata)
    );

endmodule

`default_nettype wire

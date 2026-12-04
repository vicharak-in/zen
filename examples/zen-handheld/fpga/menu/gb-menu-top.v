// gb_menu_top.v - the menu bitstream of the Zen handheld (Zen 8, Trion T8F81): only the six buttons and the Zen Link
// The RP2350 shows the game menu and reads the buttons from register 0x140 (bit0 = B, bit1 = A, bit2 = Up, bit3 = Down, bit4 = Left, bit5 = Right, 1 = pressed); register 0x141 is the bitstream ID (1 = menu)
// Same port list as the games, so the same peri.xml pattern and sdc work after renaming to the project name
// Fabric clock: 25 MHz (PLL x16 / 32)

`default_nettype none

module gb_menu_top (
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
    output wire       led1,         // LED 1, active low: lit while B is pressed
    output wire       led2          // LED 2, active low: lit while A is pressed
);
    // Debounced levels of the six buttons (1 = pressed): B = pressed1, A = pressed2, then the D-pad
    wire pressed1;
    wire pressed2;
    wire p_up, p_down, p_left, p_right;
    // Zen Link control and status words (not used by this design)
    wire [31:0] ctrl_flat;
    wire [31:0] stat_flat = 32'd0;
    // User bus between the link and the register map
    wire [15:0] usr_addr;
    wire        usr_wr;
    wire [7:0]  usr_wdata;
    wire        usr_rd;
    reg  [7:0]  usr_rdata;

    // LEDs are active low, so a low pin lights the LED while the button is pressed
    assign led1 = ~pressed1;
    assign led2 = ~pressed2;

    // This block is the register map: 0x140 gives the buttons, 0x141 the bitstream ID (1 = menu), every other address reads zero
    always @* begin
        usr_rdata = 8'd0;                                  // Default: unmapped address reads zero
        if (usr_addr == 16'h0140) usr_rdata = {2'd0, p_right, p_left, p_down, p_up, pressed2, pressed1};   // Buttons
        if (usr_addr == 16'h0141) usr_rdata = 8'd1;        // Menu ID
    end

    // Unused inputs of the user bus are tied off here so the linter stays quiet
    wire _unused = ^{usr_wr, usr_rd, usr_wdata, ctrl_flat};

    // This contains the instantiation for the six debounced buttons
    gb_buttons u_btns (
        .clk(clk),
        .b_n(btn1), .a_n(btn2), .up_n(btn_up), .down_n(btn_down), .left_n(btn_left), .right_n(btn_right),
        .b(pressed1), .a(pressed2), .up(p_up), .down(p_down), .left(p_left), .right(p_right)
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

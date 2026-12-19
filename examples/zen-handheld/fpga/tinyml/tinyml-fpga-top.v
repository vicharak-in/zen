// tinyml_fpga_top.v - board top of the TinyML app of the Zen handheld (Zen 8 / Trion T8F81): the int8 neural-network engine of
// tinyml-fpga (tml_zink) behind the Zen Link, plus the handheld's button register so the menu's A + B exit works like in every game.
// The RP2350 reads the GY-91, computes the features, loads the model and starts each run over the link (see mcu/tinyml_app.py).
// Same port list as the game tops, so tools/gen_efinity.py makes its pin file. Fabric clock: 25 MHz (PLL x16 / 32).
// User bus: 0x0140 buttons (R), 0x0141 bitstream ID = 0xF2 (R), everything else goes to the engine (0x0100.. registers, 0x0200 table,
// 0x0600 input, 0x0700 output, 0x2000 weights, 0x4000 biases; see tml-zink.v). STAT0 mirrors the engine status.

`default_nettype none

module tinyml_fpga_top (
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
    output wire       led1,         // LED 1, active low: lit while a run is in progress
    output wire       led2          // LED 2, active low: lit after an engine error
);
    // Bitstream ID the launcher checks after loading
    localparam [7:0] APP_ID = 8'hF2;

    // Debounced buttons (1 = pressed)
    wire pressed1, pressed2, p_up, p_down, p_left, p_right;
    // Zen Link control registers (not used by this design)
    wire [31:0] ctrl_flat;
    // Zen Link status registers: STAT0 = engine status
    wire [31:0] stat_flat;
    // User bus between the link and the engine
    wire [15:0] usr_addr;
    wire        usr_wr;
    wire [7:0]  usr_wdata;
    wire        usr_rd;
    wire [7:0]  usr_rdata;
    // Read data of the engine
    wire [7:0]  tml_rdata;
    // Engine status byte
    wire [7:0]  status;
    // Power-on reset counter: holds the engine in reset for 255 clocks after configuration
    reg  [7:0]  por = 8'd0;
    // Engine reset while the power-on counter runs
    wire        rst = (por != 8'hFF);

    // This block runs the power-on counter
    always @(posedge clk) begin
        if (por != 8'hFF) por <= por + 8'd1;                         // count to the end value, then stay
    end

    // STAT0 carries the status byte, the other status registers read 0
    assign stat_flat = {24'd0, status};
    // LEDs sink current: low pin = on
    assign led1 = ~status[0];
    assign led2 = ~status[2];
    // Unused control words, tied off so the linter stays quiet
    wire _unused = ^{ctrl_flat};
    // Read mux: buttons and ID at 0x0140 / 0x0141, the engine everywhere else
    assign usr_rdata = (usr_addr == 16'h0140) ? {2'd0, p_right, p_left, p_down, p_up, pressed2, pressed1} :
                       (usr_addr == 16'h0141) ? APP_ID : tml_rdata;

    // This contains the instantiation for the six debounced buttons
    gb_buttons u_btns (
        .clk(clk),
        .b_n(btn1), .a_n(btn2), .up_n(btn_up), .down_n(btn_down), .left_n(btn_left), .right_n(btn_right),
        .b(pressed1), .a(pressed2), .up(p_up), .down(p_down), .left(p_left), .right(p_right)
    );

    // This contains the instantiation for the TinyML engine
    tml_zink #(.W_AW(12), .B_AW(10)) u_tml (
        .clk(clk), .rst(rst),
        .usr_addr(usr_addr), .usr_wr(usr_wr), .usr_wdata(usr_wdata), .usr_rd(usr_rd), .usr_rdata(tml_rdata),
        .status_o(status)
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

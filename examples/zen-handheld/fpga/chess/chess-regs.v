// chess_regs.v - register map the RP2350 uses over the Zen Link (user bus)
// Read:
//   0x140                      buttons        bit0 = B, bit1 = A, bit2 = Up, bit3 = Down, bit4 = Left, bit5 = Right (1 = pressed)
//   0x141                      game ID        10 = Chess (the launcher checks it after loading)
//   0x150..0x1527     game state     40 bytes, laid out like pack() of model/chess_game.py
//   0x150+40           {seq[6:0], busy}  changes after every tick: read it before and after a block read to detect a torn frame
//   0x164                      bit7 = the computer waits for a book answer
//   0x165                      game ply (half-moves played), the tag the book answer must carry
// Write (opening book answer, written by mcu/chess_view.py; write 0x163 last):
//   0x160 from square    0x161 {promo[1:0], to[5:0]}    0x162 bit0 = 1 book move, 0 no book move    0x163 tag = the game ply
// One read_block(0x150, 41 bytes) returns the whole state in one transfer; the MCU turns it into a picture

`default_nettype none

module chess_regs (
    input  wire         clk,       // fabric clock
    input  wire [15:0]  addr,      // user bus address
    input  wire         wr,        // user bus write strobe
    input  wire [7:0]   wdata,     // user bus write data
    input  wire [5:0]   buttons,   // {right, left, down, up, A, B} pressed
    input  wire [40*8-1:0] state,  // game state bytes
    input  wire [6:0]   seq,       // tick counter
    input  wire         busy,      // core busy
    input  wire         bk_req,    // the computer waits for a book answer
    input  wire [7:0]   ply,       // game ply
    output reg  [7:0]   bk_tag = 8'hFF,   // book answer: tag
    output reg          bk_ok = 1'b0,     // book answer: a move is given
    output wire [13:0]  bk_mv,     // book answer: {from, to, promo}
    output reg  [7:0]   rdata      // read data, combinational from addr
);
    // Book answer registers: from square, {promo, to}
    reg [5:0] bk_f = 6'd0;
    reg [7:0] bk_t = 8'd0;
    // Byte index of the address inside the state
    wire [15:0] off = addr - 16'h0150;
    assign bk_mv = {bk_f, bk_t[5:0], bk_t[7:6]};

    // This block stores the book answer the RP2350 writes
    always @(posedge clk) begin
        if (wr) begin
            if (addr == 16'h0160) bk_f <= wdata[5:0];                    // from
            if (addr == 16'h0161) bk_t <= wdata;                         // {promo, to}
            if (addr == 16'h0162) bk_ok <= wdata[0];                     // book move or none
            if (addr == 16'h0163) bk_tag <= wdata;                       // the ply it is for (written last)
        end
    end

    // This block selects the byte for the address; unmapped addresses read zero
    always @* begin
        rdata = 8'd0;                                                    // default
        if (addr == 16'h0140) rdata = {2'd0, buttons};                   // buttons
        if (addr == 16'h0141) rdata = 8'd10;                             // game ID
        if (addr >= 16'h0150 && addr < 16'h0150 + 40) rdata = state[8*off[7:0] +: 8];   // game state
        if (addr == 16'h0150 + 40) rdata = {seq, busy};                  // consistency check
        if (addr == 16'h0164) rdata = {bk_req, 7'd0};                    // book request
        if (addr == 16'h0165) rdata = ply;                               // game ply
    end
endmodule

`default_nettype wire

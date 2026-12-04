// pong_regs.v - register map the RP2350 reads over the Zen Link (user bus, read only)
//   0x140                      buttons        bit0 = B, bit1 = A, bit2 = Up, bit3 = Down, bit4 = Left, bit5 = Right (1 = pressed)
//   0x141                      game ID        6 = Chip Pong (the launcher checks it after loading)
//   0x150..0x158     game state     9 bytes, laid out like pack() of model/pong_game.py
//   0x150+9           {seq[6:0], busy}  changes after every tick: read it before and after a block read to detect a torn frame
// One read_block(0x150, 10 bytes) returns everything in one transfer; the MCU turns it into a line for the display

`default_nettype none

module pong_regs (
    input  wire [15:0]  addr,      // user bus address
    input  wire [5:0]   buttons,   // {right, left, down, up, A, B} pressed
    input  wire [9*8-1:0] state,    // game state bytes
    input  wire [6:0]   seq,       // tick counter
    input  wire         busy,      // core busy
    output reg  [7:0]   rdata      // read data, combinational from addr
);
    // Byte index of the address inside the state
    wire [15:0] off = addr - 16'h0150;

    // This block selects the byte for the address; unmapped addresses read zero
    always @* begin
        rdata = 8'd0;                                                    // default
        if (addr == 16'h0140) rdata = {2'd0, buttons};                   // buttons
        if (addr == 16'h0141) rdata = 8'd6;                         // game ID
        if (addr >= 16'h0150 && addr < 16'h0150 + 9) rdata = state[8*off[7:0] +: 8];   // game state
        if (addr == 16'h0150 + 9) rdata = {seq, busy};          // consistency check
    end
endmodule

`default_nettype wire

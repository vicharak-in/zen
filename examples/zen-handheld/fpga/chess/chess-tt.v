// chess_tt.v - transposition table of engine v3: 512 entries of {check[14:0], move[13:0], score[15:0], depth[3:0], bound[1:0]}
// One write port and one registered read port (simple dual port), so Efinity maps it into block RAM (512 x 10 mode, 6 blocks).
// Bound 0 means an empty entry: the core clears the whole table at the start of every computer move.
`default_nettype none

module chess_tt (
    input  wire          clk,         // fabric clock
    input  wire          we,          // write enable
    input  wire [8:0]    waddr,       // entry written
    input  wire [50:0]   wdata,       // entry data
    input  wire [8:0]    raddr,       // entry read (the low hash bits)
    output reg  [50:0]   rdata        // entry read, one clock after raddr
);
    // The table memory
    reg [50:0] mem [0:511];
    // This block writes an entry and reads the entry of the current position
    always @(posedge clk) begin
        if (we) mem[waddr] <= wdata;  // store
        rdata <= mem[raddr];          // registered read
    end
endmodule

`default_nettype wire

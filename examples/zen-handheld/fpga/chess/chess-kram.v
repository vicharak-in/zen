// chess_kram.v - killer moves of engine v3: two moves {from, to, promo} per ply, 16 plies
// One write port and one registered read port, so Efinity maps it into block RAM instead of 448 flip-flops.
`default_nettype none

module chess_kram (
    input  wire          clk,         // fabric clock
    input  wire          we,          // write enable
    input  wire [3:0]    waddr,       // ply written
    input  wire [27:0]   wdata,       // {killer 1, killer 2}
    input  wire [3:0]    raddr,       // ply read (the current ply)
    output reg  [27:0]   rdata        // killers of that ply, one clock after raddr
);
    // The killer memory
    reg [27:0] mem [0:15];
    // This block writes the killers of a ply and reads the killers of the current ply
    always @(posedge clk) begin
        if (we) mem[waddr] <= wdata;  // new killers
        rdata <= mem[raddr];          // registered read
    end
endmodule

`default_nettype wire

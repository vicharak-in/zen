// chess_stack.v - the search stack of the engine: one word per ply (generator, undo information, position extras, alpha, beta, best)
// 16 plies deep, one write port and one synchronous read port, so Efinity maps it into block RAM instead of flip-flops.
`default_nettype none

module chess_stack #(
    parameter W = 137                 // word width
) (
    input  wire          clk,         // fabric clock
    input  wire          we,          // write enable
    input  wire [3:0]    waddr,       // ply written
    input  wire [W-1:0]  wdata,       // word written
    input  wire [3:0]    raddr,       // ply read
    output reg  [W-1:0]  rdata        // word read, one clock after raddr
);
    // The stack memory
    reg [W-1:0] mem [0:15];
    // This block writes a pushed ply and reads the ply to pop
    always @(posedge clk) begin
        if (we) mem[waddr] <= wdata;  // push
        rdata <= mem[raddr];          // registered read
    end
endmodule

`default_nettype wire

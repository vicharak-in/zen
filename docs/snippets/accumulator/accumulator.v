module accumulator (
    input  wire        clk,
    input  wire [15:0] addr,
    input  wire        wr,
    input  wire [7:0]  wdata,
    output reg  [7:0]  rdata
);
    localparam [15:0] REG_ID    = 16'h0100;
    localparam [15:0] REG_VALUE = 16'h0101;
    localparam [15:0] REG_ADD   = 16'h0102;
    reg [7:0] value;

    // Software initializes VALUE before the first ADD or VALUE read.
    always @(posedge clk) begin
        if (wr && addr == REG_VALUE) value <= wdata;
        if (wr && addr == REG_ADD)   value <= value + wdata;
    end

    always @* begin
        case (addr)
            REG_ID:    rdata = 8'hAC;
            REG_VALUE: rdata = value;
            default:   rdata = 8'h00;
        endcase
    end
endmodule

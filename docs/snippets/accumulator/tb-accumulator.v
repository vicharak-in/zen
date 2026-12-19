`timescale 1ns/1ps
module tb_accumulator;
    reg clk = 0;
    always #10 clk = ~clk;  // 50 MHz fabric clock
    `include "zink-host-model.vh"

    top dut (.clk(clk), .link_clk_in(m_clk), .link_csn_in(m_csn),
             .link_d_in(d_bus), .link_d_out(f_out), .link_d_oe(f_oe),
             .btn1(1'b1), .btn2(1'b1), .led1(), .led2());

    initial begin
        #500;
        rdn(16'h0000, 2);
        check8(rb[0], 8'h5A, "link ID");
        check8(rb[1], 8'hA5, "link ID inverse");
        wr1(16'h0100, 8'h00);  // a write must not change the application ID
        rdn(16'h0100, 1);
        check8(rb[0], 8'hAC, "application ID");

        wr1(16'h0101, 8'd250);
        wr1(16'h0102, 8'd10);
        wr1(16'h0201, 8'd99);  // same low byte as VALUE, different address
        rdn(16'h0101, 2);
        check8(rb[0], 8'd4, "wrap and no address alias");
        check8(rb[1], 8'd0, "ADD reads as zero");

        wb[0] = 8'd40; wb[1] = 8'd2;
        wrn(16'h0101, 2);      // one frame: SET, then ADD
        rdn(16'h0101, 1);
        check8(rb[0], 8'd42, "two-byte burst");
        if (errs != 0) $fatal(1, "%0d checks failed", errs);
        $display("PASS: Zen Link accumulator");
        $finish;
    end
endmodule

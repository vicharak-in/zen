// tb-ui.v - plays e2-e4 with the D-pad and A, checks the board, lets the computer answer from the book (e7-e5), tries an illegal move and B
`timescale 1ns/1ps
module tb_ui;
    // Clock
    reg clk = 1'b0;
    always #5 clk = ~clk;
    // Core inputs
    reg rst = 1'b1, tick = 1'b0;
    reg ka = 0, kb = 0, ku = 0, kd = 0, kl = 0, kr = 0;
    // Core outputs
    wire busy, over, hold_p;
    wire [319:0] st;
    // Book answer given to the core (tag 255 = none yet)
    reg [7:0] btag = 8'hFF;
    reg       bok = 1'b0;
    reg [13:0] bmv = 14'd0;
    wire       breq;
    wire [7:0] ply;
    // This contains the instantiation for chess_core (small budget and a short book wait so the test is quick)
    chess_core #(.BUDGET(300000), .BOOK_WAIT(50)) dut (.clk(clk), .rst(rst), .restart(1'b0), .ev_tick(tick), .k_a(ka), .k_b(kb), .k_u(ku), .k_d(kd),
                                       .k_l(kl), .k_r(kr), .bk_tag(btag), .bk_ok(bok), .bk_mv(bmv), .bk_req(breq), .ply_o(ply),
                                       .busy(busy), .over(over), .hold_p(hold_p), .state_o(st));
    // Errors found
    integer errs = 0;
    // One tick with the given buttons held, then one tick with nothing held (so the next press counts), waiting while busy
    task press(input a, input b, input u, input d, input l, input r);
        begin
            {ka, kb, ku, kd, kl, kr} = {a, b, u, d, l, r};
            @(negedge clk); tick = 1; @(negedge clk); tick = 0;
            @(negedge clk); while (busy) @(negedge clk);
            {ka, kb, ku, kd, kl, kr} = 6'd0;
            @(negedge clk); tick = 1; @(negedge clk); tick = 0;
            @(negedge clk); while (busy) @(negedge clk);
        end
    endtask
    // Piece on square s of the game board
    function [3:0] sqp(input [5:0] s); sqp = st[4*s +: 4]; endfunction
    // Check helper
    task expect(input [255:0] what, input ok);
        begin if (!ok) begin errs = errs + 1; $display("FAIL: %0s", what); end else $display("ok:   %0s", what); end
    endtask
    initial begin
        repeat (3) @(negedge clk); rst = 0; repeat (3) @(negedge clk);
        press(0,0,0,1,0,0);  expect("mode toggles with D-pad", dut.mode == 1);
        press(0,1,0,0,0,0);  expect("mode toggles with B", dut.mode == 0);
        press(1,0,0,0,0,0);  expect("A starts: piece phase", dut.phase == 0);
        expect("cursor starts on e2", st[272 +: 8] == 8'd12);
        press(0,0,0,0,1,0);  expect("left: d2", dut.csq == 11);
        press(0,0,0,0,0,1);  expect("right: e2", dut.csq == 12);
        press(1,0,0,0,0,0);  expect("A picks up e2", dut.phase == 1 && dut.sel_from == 12);
        expect("cursor on the first target e3", dut.csq == 20);
        press(0,0,1,0,0,0);  expect("up: the next legal square e4", dut.csq == 28);
        press(0,0,1,0,0,0);  expect("up again: no legal square further, stays on e4", dut.csq == 28 && dut.phase == 1);
        // The book answer for ply 1 (e7-e5) is ready before the computer's turn
        bmv = {6'd52, 6'd36, 2'd0}; bok = 1'b1; btag = 8'd1;
        press(1,0,0,0,0,0);  expect("e2-e4 played", sqp(28) == 1 && sqp(12) == 0);
        expect("two plies played", ply == 8'd2);
        expect("computer moved (white to move again)", dut.side0 == 0);
        expect("the book move e7-e5 was played", dut.last_f == 52 && dut.last_t == 36 && sqp(36) == 9);
        $display("computer played %0d -> %0d", dut.last_f, dut.last_t);
        // Pick up the g1 knight and put it back with B
        repeat (2) press(0,0,0,0,0,1); repeat (3) press(0,0,0,1,0,0);
        expect("cursor g1", dut.csq == 6);
        press(1,0,0,0,0,0);  expect("A picks up g1", dut.phase == 1);
        press(0,1,0,0,0,0);  expect("B puts it back", dut.phase == 0 && dut.csq == 6);
        press(1,0,0,0,0,0); press(0,0,1,0,0,0); press(0,0,1,0,0,0); press(0,0,0,0,0,1);
        expect("cursor h3", dut.csq == 23);
        press(1,0,0,0,0,0);  expect("Ng1-h3 played", sqp(23) == 2 && sqp(6) == 0);
        $display("%0d errors", errs);
        $finish;
    end
endmodule

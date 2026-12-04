// gb_buttons.v - the six buttons of the handheld: debounces every raw pin (low = pressed) and gives the levels (1 = pressed)

`default_nettype none

module gb_buttons (
    input  wire clk,       // fabric clock
    input  wire b_n,       // raw button B pin (onboard button 1), low = pressed
    input  wire a_n,       // raw button A pin (onboard button 2), low = pressed
    input  wire up_n,      // raw D-pad Up pin, low = pressed
    input  wire down_n,    // raw D-pad Down pin, low = pressed
    input  wire left_n,    // raw D-pad Left pin, low = pressed
    input  wire right_n,   // raw D-pad Right pin, low = pressed
    output wire b,         // button B, debounced, 1 = pressed
    output wire a,         // button A, debounced, 1 = pressed
    output wire up,        // D-pad Up, debounced, 1 = pressed
    output wire down,      // D-pad Down, debounced, 1 = pressed
    output wire left,      // D-pad Left, debounced, 1 = pressed
    output wire right      // D-pad Right, debounced, 1 = pressed
);
    // This contains the instantiation for the debouncer of button B
    btn_debounce u_b (.clk(clk), .btn_raw_n(b_n), .pressed(b));

    // This contains the instantiation for the debouncer of button A
    btn_debounce u_a (.clk(clk), .btn_raw_n(a_n), .pressed(a));

    // This contains the instantiation for the debouncer of D-pad Up
    btn_debounce u_up (.clk(clk), .btn_raw_n(up_n), .pressed(up));

    // This contains the instantiation for the debouncer of D-pad Down
    btn_debounce u_dn (.clk(clk), .btn_raw_n(down_n), .pressed(down));

    // This contains the instantiation for the debouncer of D-pad Left
    btn_debounce u_lf (.clk(clk), .btn_raw_n(left_n), .pressed(left));

    // This contains the instantiation for the debouncer of D-pad Right
    btn_debounce u_rt (.clk(clk), .btn_raw_n(right_n), .pressed(right));
endmodule

`default_nettype wire

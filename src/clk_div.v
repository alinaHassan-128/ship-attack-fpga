`timescale 1ns / 1ps

// Clock divider: makes the 25 MHz game clock from the 100 MHz board clock.
module clk_div(clk, clk_d);

parameter div_value = 1;    // 100 MHz / (2 x (1 + 1)) = 25 MHz

input clk;                  // 100 MHz board clock
output clk_d;               // divided clock (25 MHz)

reg clk_d;
reg [3:0] count;

initial
begin
    clk_d = 0;
    count = 0;
end

// count 0 .. div_value, then start again
always @(posedge clk)
begin
    if (count == div_value)
        count <= 0;
    else
        count <= count + 1;
end

// toggle the output clock every time the count reaches div_value
always @(posedge clk)
begin
    if (count == div_value)
        clk_d <= ~clk_d;
end

endmodule

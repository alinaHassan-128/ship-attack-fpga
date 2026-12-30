`timescale 1ns / 1ps

// Random number generator (16-bit LFSR) used for ship lanes, directions and the bonus ship.
module lfsr(clk, rnd);

parameter seed = 16'hACE1;      // any non-zero value

input clk;                      // 25 MHz system clock
output [15:0] rnd;              // current random value

reg [15:0] rnd;

wire feedback = rnd[15] ^ rnd[13] ^ rnd[12] ^ rnd[10];

initial rnd = seed;

always @(posedge clk)
begin
    rnd <= {rnd[14:0], feedback};
end

endmodule

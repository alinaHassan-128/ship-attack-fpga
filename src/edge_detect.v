`timescale 1ns / 1ps

// Edge detector: turns a held button into a one-cycle pulse.
module edge_detect(clk, level_in, pulse_out);

input clk;                  // 25 MHz system clock
input level_in;             // clean signal from debounce
output pulse_out;           // one-cycle pulse on a 0 -> 1 change

reg level_prev;             // value of level_in one clock cycle ago

initial level_prev = 0;

// remember the previous value every clock edge
always @(posedge clk)
begin
    level_prev <= level_in;
end

// "it is 1 now AND it was 0 one cycle ago"
assign pulse_out = level_in & ~level_prev;

endmodule

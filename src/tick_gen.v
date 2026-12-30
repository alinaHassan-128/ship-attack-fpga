`timescale 1ns / 1ps

// Tick generator: gives a one-cycle enable pulse every (tick_max + 1) clock cycles.
module tick_gen(clk, tick);

parameter tick_max = 99999;     // count 0 to 99,999 = 100,000 cycles = 4 ms at 25 MHz

input clk;                      // 25 MHz system clock
output tick;                    // 1 for one clock cycle every (tick_max + 1) cycles

reg [18:0] tick_count;          // 19 bits: enough for 99,999 (and 399,999 at 100 MHz)

initial tick_count = 0;

// counter that wraps around, same idea as h_counter
always @(posedge clk)
begin
    if (tick_count == tick_max)
        tick_count <= 0;
    else
        tick_count <= tick_count + 1;
end

// tick is high only on the last count
assign tick = (tick_count == tick_max);

endmodule

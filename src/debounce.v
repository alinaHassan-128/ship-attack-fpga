`timescale 1ns / 1ps

// Debouncer: cleans one IR sensor or button signal so a flicker is not read as a change.
module debounce(clk, noisy_in, clean_out);

parameter debounce_max = 250000;    // 10 ms x 25 MHz = 250,000 cycles
parameter init_value   = 1'b0;      // value at power-up (1 for IR sensors, idle = 1)

input clk;                          // 25 MHz system clock
input noisy_in;                     // raw signal from the pin
output clean_out;                   // stable, synchronized signal

reg clean_out;
reg sync_1;                         // synchronizer flip-flop 1
reg sync_2;                         // synchronizer flip-flop 2
reg [19:0] stable_count;            // 20 bits: enough for 250,000 (and 1,000,000 at 100 MHz)

initial
begin
    sync_1 = init_value;
    sync_2 = init_value;
    clean_out = init_value;
    stable_count = 0;
end

// Part A: two flip-flops in a chain (synchronizer)
always @(posedge clk)
begin
    sync_1 <= noisy_in;
    sync_2 <= sync_1;
end

// Part B: count how long the new value has stayed steady
always @(posedge clk)
begin
    if (sync_2 == clean_out)                // no change: nothing to do
        stable_count <= 0;
    else if (stable_count == debounce_max)  // changed and held long enough: accept it
    begin
        clean_out <= sync_2;
        stable_count <= 0;
    end
    else                                    // changed, but not long enough yet
        stable_count <= stable_count + 1;
end

endmodule

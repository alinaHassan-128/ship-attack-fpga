`timescale 1ns / 1ps

// Input stage: turns the 4 IR sensors and 2 buttons into the crosshair position and one-cycle Fire and Start pulses.
module input_interface(clk, ir_right, ir_left, ir_up, ir_down, btn_fire, btn_start,
                       cross_x, cross_y, fire_pulse, start_pulse,
                       hand_right, hand_left, hand_up, hand_down);

parameter debounce_max = 250000;    // 10 ms at 25 MHz (made small in the testbench)
parameter tick_max     = 24999;     // 1 ms  at 25 MHz: base tick for the crosshair acceleration

input clk;                          // 25 MHz system clock
input ir_right;                     // IR sensor, Pmod JA1, active-low
input ir_left;                      // IR sensor, Pmod JA7, active-low
input ir_up;                        // IR sensor, Pmod JB1, active-low
input ir_down;                      // IR sensor, Pmod JB7, active-low
input btn_fire;                     // arcade button on JC1, active-high
input btn_start;                    // arcade button on JC7, active-high

output [9:0] cross_x;               // crosshair X, 0 to 639
output [9:0] cross_y;               // crosshair Y, 0 to 479
output fire_pulse;                  // 1 for one cycle per Fire press
output start_pulse;                 // 1 for one cycle per Start press
output hand_right;                  // 1 = hand over this sensor (for LEDs)
output hand_left;
output hand_up;
output hand_down;

wire right_clean, left_clean, up_clean, down_clean;    // debounced sensor pins
wire fire_clean, start_clean;                          // debounced buttons
wire tick;                                             // movement enable

// 1. Clean all 6 inputs (IR sensors idle at 1, so they start at 1)
debounce #(.debounce_max(debounce_max), .init_value(1'b1)) d1(.clk(clk), .noisy_in(ir_right),  .clean_out(right_clean));
debounce #(.debounce_max(debounce_max), .init_value(1'b1)) d2(.clk(clk), .noisy_in(ir_left),   .clean_out(left_clean));
debounce #(.debounce_max(debounce_max), .init_value(1'b1)) d3(.clk(clk), .noisy_in(ir_up),     .clean_out(up_clean));
debounce #(.debounce_max(debounce_max), .init_value(1'b1)) d4(.clk(clk), .noisy_in(ir_down),   .clean_out(down_clean));
debounce #(.debounce_max(debounce_max), .init_value(1'b0)) d5(.clk(clk), .noisy_in(btn_fire),  .clean_out(fire_clean));
debounce #(.debounce_max(debounce_max), .init_value(1'b0)) d6(.clk(clk), .noisy_in(btn_start), .clean_out(start_clean));

// 2. Invert the active-low sensors: from here on, 1 = hand present
assign hand_right = ~right_clean;
assign hand_left  = ~left_clean;
assign hand_up    = ~up_clean;
assign hand_down  = ~down_clean;

// 3. One pulse per button press
edge_detect e1(.clk(clk), .level_in(fire_clean),  .pulse_out(fire_pulse));
edge_detect e2(.clk(clk), .level_in(start_clean), .pulse_out(start_pulse));

// 4. Movement speed (shared by both axes)
tick_gen #(.tick_max(tick_max)) t1(.clk(clk), .tick(tick));

// 5. Crosshair position (Y = 0 is the TOP of the screen, so Down increases Y)
crosshair_axis #(.max_pos(639), .start_pos(320)) ax(.clk(clk), .tick(tick), .move_inc(hand_right), .move_dec(hand_left), .position(cross_x));
crosshair_axis #(.max_pos(479), .start_pos(240)) ay(.clk(clk), .tick(tick), .move_inc(hand_down),  .move_dec(hand_up),   .position(cross_y));

endmodule

`timescale 1ns / 1ps

// Sensor test top module: shows the IR sensors and buttons on the LEDs.
module top_input_demo(CLK100MHZ, ir_right, ir_left, ir_up, ir_down, btn_fire, btn_start, sw, LED);

input CLK100MHZ;            // 100 MHz board clock (W5)
input ir_right;             // Pmod JA1, active-low
input ir_left;              // Pmod JA7, active-low
input ir_up;                // Pmod JB1, active-low
input ir_down;              // Pmod JB7, active-low
input btn_fire;             // Pmod JC1, arcade button, active-high
input btn_start;            // Pmod JC7, arcade button, active-high
input [0:0] sw;             // SW0: chooses X or Y for the LED display
output [15:0] LED;          // the 16 LEDs above the switches

wire [9:0] cross_x, cross_y;
wire fire_pulse, start_pulse;
wire hand_right, hand_left, hand_up, hand_down;

reg fire_toggle;            // flips on each fire pulse, so one press = one visible change
reg start_toggle;           // flips on each start pulse

initial
begin
    fire_toggle = 0;
    start_toggle = 0;
end

// the whole input stage (10 ms debounce and 4 ms tick at 100 MHz)
input_interface #(.debounce_max(1000000), .tick_max(99999)) i1(
    .clk(CLK100MHZ),
    .ir_right(ir_right), .ir_left(ir_left), .ir_up(ir_up), .ir_down(ir_down),
    .btn_fire(btn_fire), .btn_start(btn_start),
    .cross_x(cross_x), .cross_y(cross_y),
    .fire_pulse(fire_pulse), .start_pulse(start_pulse),
    .hand_right(hand_right), .hand_left(hand_left), .hand_up(hand_up), .hand_down(hand_down));

// a 10 ns pulse is too short to see, so toggle an LED on each pulse instead
always @(posedge CLK100MHZ)
begin
    if (fire_pulse == 1)
        fire_toggle <= ~fire_toggle;
    if (start_pulse == 1)
        start_toggle <= ~start_toggle;
end

// connect signals to LEDs
assign LED[0] = hand_right;
assign LED[1] = hand_left;
assign LED[2] = hand_up;
assign LED[3] = hand_down;
assign LED[4] = fire_toggle;
assign LED[5] = start_toggle;
assign LED[15:6] = (sw[0] == 1) ? cross_y : cross_x;   // 2:1 mux chooses X or Y

endmodule

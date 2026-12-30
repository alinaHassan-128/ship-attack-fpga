`timescale 1ns / 1ps

// VGA timing: makes h_count, v_count, Hsync, Vsync and video_on for 640 x 480.
module vga_controller(clk, h_count, v_count, hsync, vsync, video_on);

input clk;                  // 25 MHz pixel clock
output [9:0] h_count;       // pixel column, 0 to 799
output [9:0] v_count;       // line, 0 to 524
output hsync;               // horizontal sync (active-low)
output vsync;               // vertical sync (active-low)
output video_on;            // 1 = inside the visible screen area

wire trig_v;

h_counter h1(.clk(clk), .h_count(h_count), .trig_v(trig_v));
v_counter v1(.clk(clk), .enable_v(trig_v), .v_count(v_count));

// comparators for the sync pulses and the visible area
assign hsync    = ~((h_count >= 656) && (h_count < 752));
assign vsync    = ~((v_count >= 490) && (v_count < 492));
assign video_on = (h_count < 640) && (v_count < 480);

endmodule

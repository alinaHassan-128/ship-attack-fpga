`timescale 1ns / 1ps

// Moves one crosshair coordinate (X or Y) while a sensor is covered; starts slow and speeds up the longer the hand is held.
module crosshair_axis(clk, tick, move_inc, move_dec, position);

parameter max_pos   = 639;      // last pixel on this axis (639 for X, 479 for Y)
parameter start_pos = 320;      // power-up position (screen centre)
parameter slow_div  = 15;       // ticks per pixel at first (15 is the most: 4-bit counter)
parameter mid_div   = 10;       // ticks per pixel after slow_time
parameter fast_div  = 7;        // ticks per pixel after mid_time
parameter slow_time = 300;      // ticks (300 ms) of slow movement
parameter mid_time  = 900;      // ticks (900 ms) before full speed

input clk;                      // 25 MHz system clock
input tick;                     // 1 ms enable from tick_gen
input move_inc;                 // 1 = hand on the "increase" sensor
input move_dec;                 // 1 = hand on the "decrease" sensor
output [9:0] position;          // 10 bits, since 2^10 = 1024 > 639

reg [9:0] position;
reg [9:0] hold_count;           // ticks held in this direction (stops at 1023)
reg [3:0] step_count;           // ticks since the last 1-pixel move
reg last_dir;                   // direction of the last move (1 = inc)

wire go_inc = move_inc && !move_dec;
wire go_dec = move_dec && !move_inc;
wire moving = go_inc || go_dec;

// how many ticks per pixel right now
wire [3:0] step_needed = (hold_count < slow_time) ? slow_div :
                         (hold_count < mid_time)  ? mid_div  : fast_div;

initial
begin
    position = start_pos;
    hold_count = 0;
    step_count = 0;
    last_dir = 0;
end

always @(posedge clk)
begin
    if (tick == 1)
    begin
        if (moving == 0 || (hold_count != 0 && go_inc != last_dir))
        begin                               // no hand, or direction changed: start slow again
            hold_count <= 0;
            step_count <= 0;
        end
        else
        begin
            last_dir <= go_inc;
            if (hold_count != 10'd1023)
                hold_count <= hold_count + 1;

            if (hold_count == 0 || step_count >= step_needed - 1)
            begin                           // time to move 1 pixel
                step_count <= 0;
                if (go_inc == 1 && position < max_pos)
                    position <= position + 1;       // move right / down
                else if (go_dec == 1 && position > 0)
                    position <= position - 1;       // move left / up
            end
            else
                step_count <= step_count + 1;
        end
    end
end

endmodule

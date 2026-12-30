`timescale 1ns / 1ps

// Hit detection: checks if the crosshair is on a ship when Fire is pressed.
module hit_detect(cross_x, cross_y, fire_pulse, playing,
                  ship_x_all, ship_y_all, ship_active,
                  hit, hit_any, miss);

// ship sizes in pixels (must match the sprites in vga_display)
parameter w0 = 40;  parameter h0 = 16;    // slot 0: small
parameter w1 = 64;  parameter h1 = 20;    // slot 1: medium
parameter w2 = 40;  parameter h2 = 16;    // slot 2: small
parameter w3 = 96;  parameter h3 = 24;    // slot 3: battleship
parameter w4 = 48;  parameter h4 = 16;    // slot 4: bonus ship

input [9:0] cross_x, cross_y;           // crosshair position
input fire_pulse;                       // one-cycle Fire pulse
input playing;                          // only count shots while playing (and armed)
input [49:0] ship_x_all;                // 5 ships x 10 bits
input [49:0] ship_y_all;
input [4:0] ship_active;                // 1 = that ship is on screen
output [4:0] hit;                       // one-hot: which ship was hit
output hit_any;                         // 1 if any ship was hit
output miss;                            // 1 if Fire hit nothing

wire [10:0] cx = {1'b0, cross_x};       // 11 bits so x + width cannot overflow
wire [10:0] cy = {1'b0, cross_y};
wire [9:0] x0 = ship_x_all[9:0],   y0 = ship_y_all[9:0];
wire [9:0] x1 = ship_x_all[19:10], y1 = ship_y_all[19:10];
wire [9:0] x2 = ship_x_all[29:20], y2 = ship_y_all[29:20];
wire [9:0] x3 = ship_x_all[39:30], y3 = ship_y_all[39:30];
wire [9:0] x4 = ship_x_all[49:40], y4 = ship_y_all[49:40];
wire [4:0] over;                        // crosshair is over ship i

assign over[0] = ship_active[0] && (cx >= x0) && (cx < x0 + w0) && (cy >= y0) && (cy < y0 + h0);
assign over[1] = ship_active[1] && (cx >= x1) && (cx < x1 + w1) && (cy >= y1) && (cy < y1 + h1);
assign over[2] = ship_active[2] && (cx >= x2) && (cx < x2 + w2) && (cy >= y2) && (cy < y2 + h2);
assign over[3] = ship_active[3] && (cx >= x3) && (cx < x3 + w3) && (cy >= y3) && (cy < y3 + h3);
assign over[4] = ship_active[4] && (cx >= x4) && (cx < x4 + w4) && (cy >= y4) && (cy < y4 + h4);

wire shot = fire_pulse && playing;

// priority: only one ship can be hit per shot (the bonus ship first)
assign hit[4] = shot && over[4];
assign hit[0] = shot && over[0] && !over[4];
assign hit[1] = shot && over[1] && !over[4] && !over[0];
assign hit[2] = shot && over[2] && !over[4] && !over[0] && !over[1];
assign hit[3] = shot && over[3] && !over[4] && !over[0] && !over[1] && !over[2];

assign hit_any = (hit != 5'b00000);
assign miss    = shot && (over == 5'b00000);

endmodule

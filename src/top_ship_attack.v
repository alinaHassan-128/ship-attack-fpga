`timescale 1ns / 1ps

// Top module of the Ship Attack game for the Basys 3 board.
module top_ship_attack(CLK100MHZ, ir_right, ir_left, ir_up, ir_down, btn_fire, btn_start, sw,
                       LED, seg, an, dp, vgaRed, vgaGreen, vgaBlue, Hsync, Vsync);

input CLK100MHZ;            // 100 MHz board clock (W5)
input ir_right;             // Pmod JA1, active-low
input ir_left;              // Pmod JA7, active-low
input ir_up;                // Pmod JB1, active-low
input ir_down;              // Pmod JB7, active-low
input btn_fire;             // Pmod JC1, arcade button, active-high (pull-down in the .xdc)
input btn_start;            // Pmod JC7, arcade button, active-high (pull-down in the .xdc)
input [0:0] sw;             // SW0: 7-segment shows score (down) or high score (up)
output [15:0] LED;
output [6:0] seg;           // 7-segment segments (active-low)
output [3:0] an;            // 7-segment digit enables (active-low)
output dp;                  // decimal point (kept off)
output [3:0] vgaRed, vgaGreen, vgaBlue;
output Hsync, Vsync;

// ---------------- internal signals ----------------
wire clk25;                                     // 25 MHz system clock
wire [9:0] cross_x, cross_y;
wire fire_pulse, start_pulse;
wire hand_right, hand_left, hand_up, hand_down;
wire [2:0] state;
wire [1:0] countdown_value;
wire [3:0] time_tens, time_ones;
wire [3:0] level;
wire [7:0] target, ammo;
wire ended_by_ammo;
wire [49:0] ship_x_all, ship_y_all;             // 5 ships x 10 bits
wire [4:0] ship_dir, ship_active, boom;
wire [9:0] health_all;
wire [14:0] boom_age_all;
wire [15:0] score, high_score;
wire [7:0] ships_destroyed;
wire target_achieved;
wire [2:0] last_event;
wire blink;
wire [9:0] h_count, v_count;
wire hsync_next, vsync_next, video_on;
wire [3:0] red_next, green_next, blue_next;

// ---------------- 1. clock: 100 MHz -> 25 MHz ----------------
clk_div #(.div_value(1)) c1(.clk(CLK100MHZ), .clk_d(clk25));

// ---------------- 2. inputs ----------------
input_interface i1(
    .clk(clk25),
    .ir_right(ir_right), .ir_left(ir_left), .ir_up(ir_up), .ir_down(ir_down),
    .btn_fire(btn_fire), .btn_start(btn_start),
    .cross_x(cross_x), .cross_y(cross_y),
    .fire_pulse(fire_pulse), .start_pulse(start_pulse),
    .hand_right(hand_right), .hand_left(hand_left), .hand_up(hand_up), .hand_down(hand_down));

// ---------------- 3. game logic ----------------
game_core g1(
    .clk(clk25), .start_pulse(start_pulse), .fire_pulse(fire_pulse),
    .cross_x(cross_x), .cross_y(cross_y),
    .state(state), .countdown_value(countdown_value), .time_tens(time_tens), .time_ones(time_ones),
    .level(level), .target(target), .ammo(ammo), .ended_by_ammo(ended_by_ammo),
    .ship_x_all(ship_x_all), .ship_y_all(ship_y_all), .ship_dir(ship_dir), .ship_active(ship_active),
    .health_all(health_all), .boom(boom), .boom_age_all(boom_age_all),
    .score(score), .high_score(high_score), .ships_destroyed(ships_destroyed),
    .target_achieved(target_achieved), .last_event(last_event), .blink(blink));

// ---------------- 4. VGA timing ----------------
vga_controller v1(
    .clk(clk25), .h_count(h_count), .v_count(v_count),
    .hsync(hsync_next), .vsync(vsync_next), .video_on(video_on));

// ---------------- 5. what colour is each pixel ----------------
vga_display d1(
    .h_count(h_count), .v_count(v_count), .video_on(video_on),
    .cross_x(cross_x), .cross_y(cross_y),
    .state(state), .countdown_value(countdown_value), .time_tens(time_tens), .time_ones(time_ones),
    .level(level), .target(target), .ammo(ammo), .ended_by_ammo(ended_by_ammo),
    .ship_x_all(ship_x_all), .ship_y_all(ship_y_all), .ship_dir(ship_dir), .ship_active(ship_active),
    .health_all(health_all), .boom(boom), .boom_age_all(boom_age_all),
    .score(score), .high_score(high_score), .ships_destroyed(ships_destroyed),
    .target_achieved(target_achieved), .last_event(last_event), .blink(blink),
    .red(red_next), .green(green_next), .blue(blue_next));

// ---------------- 6. VGA output registers ----------------
reg [3:0] vgaRed, vgaGreen, vgaBlue;
reg Hsync, Vsync;

initial
begin
    vgaRed = 0; vgaGreen = 0; vgaBlue = 0;
    Hsync = 1; Vsync = 1;
end

always @(posedge clk25)
begin
    vgaRed   <= red_next;
    vgaGreen <= green_next;
    vgaBlue  <= blue_next;
    Hsync    <= hsync_next;
    Vsync    <= vsync_next;
end

// ---------------- 7. 7-segment: score or high score ----------------
wire [15:0] seg_value = (sw[0] == 1) ? high_score : score;

seven_seg_display s1(.clk(clk25), .value(seg_value), .seg(seg), .an(an));

assign dp = 1'b1;                               // decimal point off

// ---------------- 8. LEDs ----------------
assign LED[0]  = hand_right;
assign LED[1]  = hand_left;
assign LED[2]  = hand_up;
assign LED[3]  = hand_down;
assign LED[7:4] = ship_active[3:0];
assign LED[8]  = target_achieved;
assign LED[9]  = ship_active[4];                // bonus ship on screen
assign LED[10] = (state == 3'd5);               // WIN (all 5 levels)
assign LED[11] = (state == 3'd0);               // START
assign LED[12] = (state == 3'd1);               // COUNTDOWN
assign LED[13] = (state == 3'd2);               // PLAYING
assign LED[14] = (state == 3'd3);               // SUCCESS
assign LED[15] = (state == 3'd4);               // GAME OVER

endmodule

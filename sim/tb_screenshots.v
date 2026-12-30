`timescale 1ns / 1ps

// Draws game screens from vga_display into .ppm image files (no pass/fail checks).
module tb_screenshots();

reg [9:0] h_count, v_count;
reg [9:0] cross_x, cross_y;
reg [2:0] state;
reg [1:0] countdown_value;
reg [3:0] time_tens, time_ones, level;
reg [7:0] target, ammo, ships_destroyed;
reg ended_by_ammo, target_achieved, blink;
reg [9:0] x0, x1, x2, x3, x4, y0, y1, y2, y3, y4;
reg [4:0] ship_dir, ship_active, boom;
reg [9:0] health_all;
reg [14:0] boom_age_all;
reg [15:0] score, high_score;
reg [2:0] last_event;
wire [3:0] red, green, blue;

integer f, hh, vv;

vga_display d1(
    .h_count(h_count), .v_count(v_count), .video_on(1'b1),
    .cross_x(cross_x), .cross_y(cross_y),
    .state(state), .countdown_value(countdown_value), .time_tens(time_tens), .time_ones(time_ones),
    .level(level), .target(target), .ammo(ammo), .ended_by_ammo(ended_by_ammo),
    .ship_x_all({x4, x3, x2, x1, x0}), .ship_y_all({y4, y3, y2, y1, y0}),
    .ship_dir(ship_dir), .ship_active(ship_active),
    .health_all(health_all), .boom(boom), .boom_age_all(boom_age_all),
    .score(score), .high_score(high_score), .ships_destroyed(ships_destroyed),
    .target_achieved(target_achieved), .last_event(last_event), .blink(blink),
    .red(red), .green(green), .blue(blue));

// write the whole screen to a .ppm file (plain text image format)
task shoot;
    input [8*32:1] name;
    begin
        f = $fopen(name, "w");
        $fwrite(f, "P3\n640 480\n15\n");
        for (vv = 0; vv < 480; vv = vv + 1)
            for (hh = 0; hh < 640; hh = hh + 1)
            begin
                h_count = hh; v_count = vv;
                #1;
                $fwrite(f, "%0d %0d %0d\n", red, green, blue);
            end
        $fclose(f);
        $display("wrote %0s", name);
    end
endtask

initial
begin
    // defaults: level 1 at the start of a round
    cross_x = 320; cross_y = 240; state = 0; countdown_value = 3;
    time_tens = 6; time_ones = 0; level = 1; target = 8'h08; ammo = 8'h40;
    ships_destroyed = 0; ended_by_ammo = 0; target_achieved = 0; blink = 0;
    x0 = 60; y0 = 140; x1 = 420; y1 = 200; x2 = 250; y2 = 260; x3 = 120; y3 = 380; x4 = 0; y4 = 80;
    ship_dir = 5'b00101; ship_active = 5'b01111; boom = 0; boom_age_all = 0;
    health_all = {2'd1, 2'd3, 2'd1, 2'd2, 2'd1};
    score = 0; high_score = 16'h0155; last_event = 0;

    shoot("shot_1_start.ppm");

    state = 1; countdown_value = 2;
    shoot("shot_2_countdown.ppm");

    // playing: battleship damaged twice (red), medium hit once (orange),
    // small ship 2 exploding, bonus ship crossing, a lane hop half done
    state = 2; time_tens = 3; time_ones = 7; level = 2; target = 8'h10; ammo = 8'h17;
    ships_destroyed = 8'h06; score = 16'h0485; high_score = 16'h0715; last_event = 3'd2;
    x0 = 470; y0 = 300;                                 // small ship sliding between lanes
    health_all = {2'd1, 2'd1, 2'd1, 2'd1, 2'd1};       // medium 1 of 2 left (red), battleship 1 of 3 (red)
    x3 = 300; y3 = 380;
    ship_active = 5'b11011; boom = 5'b00100; boom_age_all = {3'd0, 3'd0, 3'd3, 3'd0, 3'd0};
    x4 = 180; y4 = 80; ship_dir = 5'b10101;
    cross_x = 280; cross_y = 270;
    shoot("shot_3_playing.ppm");

    // playing: battleship hit once (orange), bonus destroyed message
    health_all = {2'd1, 2'd2, 2'd1, 2'd2, 2'd1};
    ship_active = 5'b01111; boom = 5'b10000; boom_age_all = {3'd5, 3'd0, 3'd0, 3'd0, 3'd0};
    x2 = 520; y2 = 140; y0 = 320; last_event = 3'd4; score = 16'h0585; ships_destroyed = 8'h10;
    target_achieved = 1; ammo = 8'h04; cross_x = 205; cross_y = 88; blink = 1;
    shoot("shot_4_bonus.ppm");

    state = 3; score = 16'h0640; high_score = 16'h0640; ships_destroyed = 8'h11;
    shoot("shot_5_level_complete.ppm");

    state = 4; ended_by_ammo = 1; level = 3; score = 16'h0715; high_score = 16'h0715;
    ships_destroyed = 8'h09;
    shoot("shot_6_game_over.ppm");

    state = 5; level = 5; score = 16'h1240; high_score = 16'h1240; blink = 1;
    shoot("shot_7_win.ppm");

    $finish;
end

endmodule

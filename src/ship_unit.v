`timescale 1ns / 1ps

// One ship: movement, lane and lane changes, health, explosion and respawn (used 5 times).
module ship_unit(clk, new_game, playing, move_period, hit,
                 call, grant, grant_lane, grant_dir, hop, hop_lane,
                 ship_x, ship_y, ship_dir, lane, lane_mask, active, health,
                 destroyed, boom, boom_age, want_spawn, sliding);

parameter ship_width    = 40;       // pixels
parameter max_health    = 1;        // hits needed: small 1, medium 2, battleship 3
parameter respawn_delay = 37500000; // 1.5 s at 25 MHz
parameter start_x       = 60;       // x position at the start of a round
parameter start_dir     = 1;        // 1 = moving right, 0 = moving left
parameter start_lane    = 0;        // lane at the start of a round (0-5)
parameter start_active  = 1;        // 0 for the bonus ship (it waits for a call)
parameter escape        = 0;        // 1 = leave the screen at the edge (bonus ship)
parameter boom_step     = 1250000;  // 50 ms per explosion step (8 steps = 0.4 s)
parameter slide_period  = 100000;   // 4 ms per pixel when changing lanes

input clk;                  // 25 MHz system clock
input new_game;             // pulse: new game OR new level, back to the start
input playing;              // 1 = game running
input [19:0] move_period;   // cycles per pixel (smaller = faster)
input hit;                  // pulse from hit_detect: this ship was hit
input call;                 // pulse: bonus ship asks to appear (escape ships only)
input grant;                // pulse from game_core: appear now
input [2:0] grant_lane;     // ... in this free lane
input grant_dir;            // ... moving this way (1 = right, from the left edge)
input hop;                  // pulse from game_core: change lane
input [2:0] hop_lane;       // ... to this free lane
output [9:0] ship_x;        // left edge of the ship
output [9:0] ship_y;        // top edge of the ship
output ship_dir;            // 1 = right, 0 = left
output [2:0] lane;          // lane the ship is in (or going to)
output [5:0] lane_mask;     // lanes this ship is using right now
output active;              // 1 = ship is on screen and can be hit
output [1:0] health;        // hits left (the display uses it for damage colours)
output destroyed;           // one-cycle pulse when health reaches 0
output boom;                // 1 while the explosion is shown
output [2:0] boom_age;      // explosion step 0-7 (grows bigger)
output want_spawn;          // 1 = ready to appear, waiting for a grant
output sliding;             // 1 = moving to another lane

reg [9:0] ship_x;
reg [9:0] ship_y;
reg ship_dir;
reg [2:0] lane;
reg [2:0] prev_lane;        // lane we are sliding away from
reg active;
reg [1:0] health;
reg destroyed;
reg boom;
reg [2:0] boom_age;
reg want_spawn;
reg sliding;
reg [19:0] move_count;      // 20 bits, since 2^20 = 1,048,576 > 400,000
reg [25:0] respawn_count;   // 26 bits, since 2^26 = 67,108,864 > 37,500,000
reg [20:0] boom_count;      // 21 bits, since 2^21 = 2,097,152 > 1,250,000
reg [16:0] slide_count;     // 17 bits, since 2^17 = 131,072 > 100,000

// top edge (y) of each lane: 80 + 60 x lane
function [9:0] lane_y;
    input [2:0] l;
    begin
        case (l)
            3'd0: lane_y = 10'd80;
            3'd1: lane_y = 10'd140;
            3'd2: lane_y = 10'd200;
            3'd3: lane_y = 10'd260;
            3'd4: lane_y = 10'd320;
            default: lane_y = 10'd380;
        endcase
    end
endfunction

// lane number -> one-hot bit
function [5:0] lane_bit;
    input [2:0] l;
    begin
        lane_bit = 6'b000001 << l;
    end
endfunction

wire [9:0] target_y = lane_y(lane);

assign lane_mask = (active || boom) ? (lane_bit(lane) | (sliding ? lane_bit(prev_lane) : 6'b000000))
                                    : 6'b000000;

initial
begin
    ship_x = start_x;
    ship_y = lane_y(start_lane);
    ship_dir = start_dir;
    lane = start_lane;
    prev_lane = start_lane;
    active = start_active;
    health = max_health;
    destroyed = 0;
    boom = 0;
    boom_age = 0;
    want_spawn = 0;
    sliding = 0;
    move_count = 0;
    respawn_count = 0;
    boom_count = 0;
    slide_count = 0;
end

always @(posedge clk)
begin
    destroyed <= 0;                             // a pulse: 0 unless set below

    if (new_game == 1)
    begin                                       // back to the start of a round
        ship_x <= start_x;
        ship_y <= lane_y(start_lane);
        ship_dir <= start_dir;
        lane <= start_lane;
        prev_lane <= start_lane;
        active <= start_active;
        health <= max_health;
        boom <= 0;
        boom_age <= 0;
        want_spawn <= 0;
        sliding <= 0;
        move_count <= 0;
        respawn_count <= 0;
        boom_count <= 0;
        slide_count <= 0;
    end
    else if (playing == 1)
    begin
        if (active == 1)
        begin
            // ----- health (decrement logic) -----
            if (hit == 1)
            begin
                if (health == 1)
                begin                           // last hit: destroyed
                    health <= 0;
                    active <= 0;
                    destroyed <= 1;
                    boom <= 1;                  // start the explosion
                    boom_age <= 0;
                    boom_count <= 0;
                    respawn_count <= 0;
                end
                else
                    health <= health - 1;       // still alive, keeps moving
            end

            // ----- movement: 1 pixel every move_period cycles -----
            if (move_count >= move_period - 1)
            begin
                move_count <= 0;
                if (ship_dir == 1)
                begin
                    if (ship_x >= 639 - ship_width)
                    begin
                        if (escape == 1 && hit == 0)
                            active <= 0;        // bonus ship got away
                        else
                            ship_dir <= 0;      // reached right edge: turn
                    end
                    else
                        ship_x <= ship_x + 1;
                end
                else
                begin
                    if (ship_x == 0)
                    begin
                        if (escape == 1 && hit == 0)
                            active <= 0;
                        else
                            ship_dir <= 1;      // reached left edge: turn
                    end
                    else
                        ship_x <= ship_x - 1;
                end
            end
            else
                move_count <= move_count + 1;

            // ----- lane change -----
            if (hop == 1 && sliding == 0)
            begin
                prev_lane <= lane;
                lane <= hop_lane;
                sliding <= 1;
                slide_count <= 0;
            end
            else if (sliding == 1)
            begin
                if (slide_count == slide_period - 1)
                begin
                    slide_count <= 0;
                    if (ship_y < target_y)
                        ship_y <= ship_y + 1;
                    else if (ship_y > target_y)
                        ship_y <= ship_y - 1;
                    else
                        sliding <= 0;           // arrived in the new lane
                end
                else
                    slide_count <= slide_count + 1;
            end
        end
        else
        begin
            // ----- explosion: 8 steps -----
            if (boom == 1)
            begin
                if (boom_count == boom_step - 1)
                begin
                    boom_count <= 0;
                    if (boom_age == 7)
                    begin
                        boom <= 0;              // explosion finished
                        sliding <= 0;
                    end
                    else
                        boom_age <= boom_age + 1;
                end
                else
                    boom_count <= boom_count + 1;
            end
            else
                sliding <= 0;

            // ----- waiting to appear again -----
            if (grant == 1 && want_spawn == 1)
            begin                               // appear in the lane we were given
                want_spawn <= 0;
                active <= 1;
                health <= max_health;
                lane <= grant_lane;
                prev_lane <= grant_lane;
                ship_y <= lane_y(grant_lane);
                ship_dir <= grant_dir;
                ship_x <= grant_dir ? 10'd0 : (10'd639 - ship_width);
                move_count <= 0;
                respawn_count <= 0;
            end
            else if (escape == 1)
            begin
                if (call == 1 && boom == 0)
                    want_spawn <= 1;            // bonus ship asked to appear
            end
            else if (boom == 0 && want_spawn == 0)
            begin
                if (respawn_count == respawn_delay - 1)
                begin
                    respawn_count <= 0;
                    want_spawn <= 1;            // ready: ask game_core for a lane
                end
                else
                    respawn_count <= respawn_count + 1;
            end
        end
    end
end

endmodule

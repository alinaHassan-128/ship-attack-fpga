`timescale 1ns / 1ps

// Game logic: connects the FSM, ships, hit detection and score, and handles levels, random lanes, lane hops, the bonus ship, ammo and anti-camping.
module game_core(clk, start_pulse, fire_pulse, cross_x, cross_y,
                 state, countdown_value, time_tens, time_ones, level, target, ammo, ended_by_ammo,
                 ship_x_all, ship_y_all, ship_dir, ship_active, health_all, boom, boom_age_all,
                 score, high_score, ships_destroyed, target_achieved, last_event, blink);

parameter one_second    = 25000000;     // 1 s at 25 MHz
parameter respawn_delay = 37500000;     // 1.5 s
parameter event_time    = 12500000;     // 0.5 s: how long HIT / MISS stays on screen
parameter speed_small   = 400000;       // cycles per pixel on level 1: 62.5 px/s
parameter speed_medium  = 250000;       //                              100 px/s
parameter speed_battle  = 166667;       //                              150 px/s
parameter speed_bonus   = 100000;       //                              250 px/s (every level)
parameter hop_period    = 50000000;     // a lane hop is tried every 2 s (1 s from level 4)
parameter bonus_check   = 25000000;     // every 1 s: 1 in 8 chance of calling the bonus ship
parameter ammo_start    = 8'h40;        // shots per level (BCD)
parameter boom_step     = 1250000;      // explosion step (50 ms)
parameter slide_period  = 100000;       // lane slide speed (4 ms per pixel)
parameter camp_time     = 50000000;     // crosshair still this long = camping (2 s)
parameter dodge_period  = 6250000;      // while camping, a dodge is tried every 0.25 s

input clk;                      // 25 MHz system clock
input start_pulse, fire_pulse;  // from input_interface
input [9:0] cross_x, cross_y;   // from input_interface
output [2:0] state;
output [1:0] countdown_value;
output [3:0] time_tens, time_ones;
output [3:0] level;             // 1 - 5
output [7:0] target;            // ships needed this level (BCD)
output [7:0] ammo;              // shots left (BCD)
output ended_by_ammo;
output [49:0] ship_x_all, ship_y_all;
output [4:0] ship_dir, ship_active, boom;
output [9:0] health_all;
output [14:0] boom_age_all;
output [15:0] score, high_score;
output [7:0] ships_destroyed;
output target_achieved;
output [2:0] last_event;        // 0 none, 1 HIT, 2 DESTROYED, 3 MISS, 4 BONUS DESTROYED, 5 BONUS SHIP
output blink;                   // slow 0/1 (about 3 times a second) for flashing

wire playing, new_game, new_level, out_of_ammo;
wire round_reset;               // new game OR new level
wire [15:0] rnd;                // random number, changes every clock
wire [4:0] hit;                 // which ship was hit (one-hot)
wire [4:0] destroyed;           // which ship was destroyed (one-hot pulse)
wire hit_any, miss;
wire armed;                     // playing and at least one shot left

// ------------------------------------------------------------------
// 1. game FSM, timer and level
// ------------------------------------------------------------------
game_controller #(.one_second(one_second)) g1(
    .clk(clk), .start_pulse(start_pulse), .target_achieved(target_achieved), .out_of_ammo(out_of_ammo),
    .state(state), .playing(playing), .new_game(new_game), .new_level(new_level),
    .level(level), .ended_by_ammo(ended_by_ammo),
    .countdown_value(countdown_value), .time_tens(time_tens), .time_ones(time_ones));

assign round_reset = new_game | new_level;

// ------------------------------------------------------------------
// 2. random numbers
// ------------------------------------------------------------------
lfsr r1(.clk(clk), .rnd(rnd));

// ------------------------------------------------------------------
// 3. level tables (5 levels)
// ------------------------------------------------------------------
wire [2:0] diff = level[2:0];

// ship speed: each level takes 1/8 off the time per pixel (level 5 = twice as fast)
function [19:0] level_period;
    input [19:0] base;
    input [2:0] d;
    begin
        case (d)
            3'd1:    level_period = base;
            3'd2:    level_period = base - (base >> 3);                  // 87.5 %
            3'd3:    level_period = base - (base >> 2);                  // 75 %
            3'd4:    level_period = base - (base >> 2) - (base >> 3);    // 62.5 %
            default: level_period = base >> 1;                           // 50 %
        endcase
    end
endfunction

wire [19:0] period_small  = level_period(speed_small,  diff);
wire [19:0] period_medium = level_period(speed_medium, diff);
wire [19:0] period_battle = level_period(speed_battle, diff);
wire [19:0] period_bonus  = speed_bonus;

// target: 8 ships on level 1, then 2 more each level (BCD)
assign target = (diff == 1) ? 8'h08 :
                (diff == 2) ? 8'h10 :
                (diff == 3) ? 8'h12 :
                (diff == 4) ? 8'h14 : 8'h16;

// ------------------------------------------------------------------
// 4. the five ship slots
// ------------------------------------------------------------------
wire [9:0] s0_x, s1_x, s2_x, s3_x, s4_x;
wire [9:0] s0_y, s1_y, s2_y, s3_y, s4_y;
wire [2:0] s0_lane, s1_lane, s2_lane, s3_lane, s4_lane;
wire [5:0] s0_mask, s1_mask, s2_mask, s3_mask, s4_mask;
wire [1:0] s0_health, s1_health, s2_health, s3_health, s4_health;
wire [2:0] s0_age, s1_age, s2_age, s3_age, s4_age;
wire [4:0] want, sliding;
wire [4:0] grant;               // one-hot: which ship may appear now
wire [3:0] hop;                 // one-hot: which ship changes lane now (bonus never hops)
wire [2:0] free_lane;           // random free lane for a new ship
wire [2:0] hop_lane;            // free lane next to the ship that hops
wire bonus_call;

ship_unit #(.ship_width(40), .max_health(1), .respawn_delay(respawn_delay), .start_x(60),  .start_dir(1), .start_lane(1),
            .boom_step(boom_step), .slide_period(slide_period)) s0(
    .clk(clk), .new_game(round_reset), .playing(playing), .move_period(period_small), .hit(hit[0]),
    .call(1'b0), .grant(grant[0]), .grant_lane(free_lane), .grant_dir(rnd[11]), .hop(hop[0]), .hop_lane(hop_lane),
    .ship_x(s0_x), .ship_y(s0_y), .ship_dir(ship_dir[0]), .lane(s0_lane), .lane_mask(s0_mask), .active(ship_active[0]),
    .health(s0_health), .destroyed(destroyed[0]), .boom(boom[0]), .boom_age(s0_age), .want_spawn(want[0]), .sliding(sliding[0]));

ship_unit #(.ship_width(64), .max_health(2), .respawn_delay(respawn_delay), .start_x(420), .start_dir(0), .start_lane(2),
            .boom_step(boom_step), .slide_period(slide_period)) s1(
    .clk(clk), .new_game(round_reset), .playing(playing), .move_period(period_medium), .hit(hit[1]),
    .call(1'b0), .grant(grant[1]), .grant_lane(free_lane), .grant_dir(rnd[11]), .hop(hop[1]), .hop_lane(hop_lane),
    .ship_x(s1_x), .ship_y(s1_y), .ship_dir(ship_dir[1]), .lane(s1_lane), .lane_mask(s1_mask), .active(ship_active[1]),
    .health(s1_health), .destroyed(destroyed[1]), .boom(boom[1]), .boom_age(s1_age), .want_spawn(want[1]), .sliding(sliding[1]));

ship_unit #(.ship_width(40), .max_health(1), .respawn_delay(respawn_delay), .start_x(250), .start_dir(1), .start_lane(3),
            .boom_step(boom_step), .slide_period(slide_period)) s2(
    .clk(clk), .new_game(round_reset), .playing(playing), .move_period(period_small), .hit(hit[2]),
    .call(1'b0), .grant(grant[2]), .grant_lane(free_lane), .grant_dir(rnd[11]), .hop(hop[2]), .hop_lane(hop_lane),
    .ship_x(s2_x), .ship_y(s2_y), .ship_dir(ship_dir[2]), .lane(s2_lane), .lane_mask(s2_mask), .active(ship_active[2]),
    .health(s2_health), .destroyed(destroyed[2]), .boom(boom[2]), .boom_age(s2_age), .want_spawn(want[2]), .sliding(sliding[2]));

ship_unit #(.ship_width(96), .max_health(3), .respawn_delay(respawn_delay), .start_x(120), .start_dir(0), .start_lane(5),
            .boom_step(boom_step), .slide_period(slide_period)) s3(
    .clk(clk), .new_game(round_reset), .playing(playing), .move_period(period_battle), .hit(hit[3]),
    .call(1'b0), .grant(grant[3]), .grant_lane(free_lane), .grant_dir(rnd[11]), .hop(hop[3]), .hop_lane(hop_lane),
    .ship_x(s3_x), .ship_y(s3_y), .ship_dir(ship_dir[3]), .lane(s3_lane), .lane_mask(s3_mask), .active(ship_active[3]),
    .health(s3_health), .destroyed(destroyed[3]), .boom(boom[3]), .boom_age(s3_age), .want_spawn(want[3]), .sliding(sliding[3]));

// bonus ship: starts hidden, appears only when called, leaves at the far edge
ship_unit #(.ship_width(48), .max_health(1), .respawn_delay(respawn_delay), .start_x(0), .start_dir(1), .start_lane(0),
            .start_active(0), .escape(1), .boom_step(boom_step), .slide_period(slide_period)) s4(
    .clk(clk), .new_game(round_reset), .playing(playing), .move_period(period_bonus), .hit(hit[4]),
    .call(bonus_call), .grant(grant[4]), .grant_lane(free_lane), .grant_dir(rnd[11]), .hop(1'b0), .hop_lane(hop_lane),
    .ship_x(s4_x), .ship_y(s4_y), .ship_dir(ship_dir[4]), .lane(s4_lane), .lane_mask(s4_mask), .active(ship_active[4]),
    .health(s4_health), .destroyed(destroyed[4]), .boom(boom[4]), .boom_age(s4_age), .want_spawn(want[4]), .sliding(sliding[4]));

assign ship_x_all   = {s4_x, s3_x, s2_x, s1_x, s0_x};
assign ship_y_all   = {s4_y, s3_y, s2_y, s1_y, s0_y};
assign health_all   = {s4_health, s3_health, s2_health, s1_health, s0_health};
assign boom_age_all = {s4_age, s3_age, s2_age, s1_age, s0_age};

// ------------------------------------------------------------------
// 5. lanes: which are used, and a random free one
// ------------------------------------------------------------------
wire [5:0] used = s0_mask | s1_mask | s2_mask | s3_mask | s4_mask;

// start at a random lane (0-5) and take the first free lane from there
function [3:0] pick_free;           // {found, lane}
    input [5:0] used_lanes;
    input [2:0] r;
    integer k;
    reg [2:0] idx;
    reg found;
    begin
        found = 0;
        pick_free = 4'b0000;
        idx = (r >= 6) ? (r - 3'd6) : r;
        for (k = 0; k < 6; k = k + 1)
        begin
            if (found == 0 && used_lanes[idx] == 0)
            begin
                found = 1;
                pick_free = {1'b1, idx};
            end
            idx = (idx == 5) ? 3'd0 : idx + 3'd1;
        end
    end
endfunction

// lane the crosshair is in (the border between two lanes is half way between them)
wire [2:0] cross_lane = (cross_y < 122) ? 3'd0 :
                        (cross_y < 182) ? 3'd1 :
                        (cross_y < 242) ? 3'd2 :
                        (cross_y < 302) ? 3'd3 :
                        (cross_y < 362) ? 3'd4 : 3'd5;
wire [5:0] cross_bit = 6'b000001 << cross_lane;

// a new ship never appears in the crosshair's lane (unless no other lane is free)
wire [3:0] pick_avoid = pick_free(used | cross_bit, rnd[10:8]);
wire [3:0] pick_any   = pick_free(used, rnd[10:8]);
wire [3:0] free_pick  = pick_avoid[3] ? pick_avoid : pick_any;
assign free_lane = free_pick[2:0];

// grant ONE waiting ship per clock (lowest number first), so two ships can
// never be given the same lane in the same cycle
wire can_grant = playing && free_pick[3];
assign grant[0] = can_grant && want[0];
assign grant[1] = can_grant && want[1] && !want[0];
assign grant[2] = can_grant && want[2] && !want[0] && !want[1];
assign grant[3] = can_grant && want[3] && !want[0] && !want[1] && !want[2];
assign grant[4] = can_grant && want[4] && !want[0] && !want[1] && !want[2] && !want[3];
wire any_grant = (grant != 5'b00000);

// ------------------------------------------------------------------
// 6. lane hops (level 2 and up)
// ------------------------------------------------------------------
reg [26:0] hop_count;           // 27 bits, since 2^27 = 134,217,728 > 50,000,000
reg hop_try;                    // one-cycle pulse: try a hop now
wire [26:0] hop_limit = (level >= 4) ? (hop_period >> 1) : hop_period;

initial
begin
    hop_count = 0;
    hop_try = 0;
end

always @(posedge clk)
begin
    hop_try <= 0;
    if (round_reset == 1 || playing == 0 || level < 2)
        hop_count <= 0;
    else if (hop_count >= hop_limit - 1)
    begin
        hop_count <= 0;
        hop_try <= 1;
    end
    else
        hop_count <= hop_count + 1;
end

// the ship that may hop: chosen at random from the 4 normal ships
wire [1:0] hk = rnd[5:4];
reg [2:0] hk_lane;
reg hk_ready;                   // that ship is on screen and not already sliding
always @(*)
begin
    case (hk)
        2'd0: begin hk_lane = s0_lane; hk_ready = ship_active[0] && !sliding[0]; end
        2'd1: begin hk_lane = s1_lane; hk_ready = ship_active[1] && !sliding[1]; end
        2'd2: begin hk_lane = s2_lane; hk_ready = ship_active[2] && !sliding[2]; end
        default: begin hk_lane = s3_lane; hk_ready = ship_active[3] && !sliding[3]; end
    endcase
end

wire up_ok   = (hk_lane != 0) && (used[hk_lane - 3'd1] == 0);     // lane above is free
wire down_ok = (hk_lane != 5) && (used[hk_lane + 3'd1] == 0);     // lane below is free
wire go_up   = up_ok && (rnd[7] || !down_ok);
wire [2:0] rand_hop_lane = go_up ? (hk_lane - 3'd1) : (hk_lane + 3'd1);
wire rand_hop = hop_try && hk_ready && (up_ok || down_ok) && !any_grant;

// ------------------------------------------------------------------
// 6b. anti-camping: ships dodge a crosshair that has not moved for 2 s
// ------------------------------------------------------------------
reg [9:0] last_cx, last_cy;     // crosshair position one clock ago
reg [25:0] still_count;         // 26 bits, since 2^26 = 67,108,864 > 50,000,000
reg [22:0] dodge_count;         // 23 bits, since 2^23 = 8,388,608 > 6,250,000
reg dodge_try;                  // one-cycle pulse: try a dodge now
wire camping = (still_count >= camp_time - 1);

initial
begin
    last_cx = 0;
    last_cy = 0;
    still_count = 0;
    dodge_count = 0;
    dodge_try = 0;
end

always @(posedge clk)
begin
    last_cx <= cross_x;
    last_cy <= cross_y;
    dodge_try <= 0;

    // how long has the crosshair been still?
    if (cross_x != last_cx || cross_y != last_cy || playing == 0)
        still_count <= 0;
    else if (camping == 0)
        still_count <= still_count + 1;

    // while camping, try a dodge every dodge_period cycles
    if (camping == 0 || playing == 0)
        dodge_count <= 0;
    else if (dodge_count == dodge_period - 1)
    begin
        dodge_count <= 0;
        dodge_try <= 1;
    end
    else
        dodge_count <= dodge_count + 1;
end

// a ship must dodge if it is in the crosshair's lane and moving TOWARDS it
// (centre of ship = x + width / 2: widths 40, 64, 40, 96)
wire [10:0] cx11 = {1'b0, cross_x};
wire [3:0] threat;
assign threat[0] = ship_active[0] && !sliding[0] && (s0_lane == cross_lane) &&
                   (ship_dir[0] ? ({1'b0, s0_x} + 20 < cx11) : ({1'b0, s0_x} + 20 > cx11));
assign threat[1] = ship_active[1] && !sliding[1] && (s1_lane == cross_lane) &&
                   (ship_dir[1] ? ({1'b0, s1_x} + 32 < cx11) : ({1'b0, s1_x} + 32 > cx11));
assign threat[2] = ship_active[2] && !sliding[2] && (s2_lane == cross_lane) &&
                   (ship_dir[2] ? ({1'b0, s2_x} + 20 < cx11) : ({1'b0, s2_x} + 20 > cx11));
assign threat[3] = ship_active[3] && !sliding[3] && (s3_lane == cross_lane) &&
                   (ship_dir[3] ? ({1'b0, s3_x} + 48 < cx11) : ({1'b0, s3_x} + 48 > cx11));

// every ship in that lane is in cross_lane, so the lanes next to it are the same for all
wire d_up_ok   = (cross_lane != 0) && (used[cross_lane - 3'd1] == 0);
wire d_down_ok = (cross_lane != 5) && (used[cross_lane + 3'd1] == 0);
wire d_go_up   = d_up_ok && (rnd[7] || !d_down_ok);
wire [2:0] dodge_lane = d_go_up ? (cross_lane - 3'd1) : (cross_lane + 3'd1);
wire do_dodge  = dodge_try && (threat != 4'b0000) && (d_up_ok || d_down_ok) && !any_grant;

// lowest-numbered ship that must dodge (one per try)
wire [3:0] dodge_vec = threat[0] ? 4'b0001 :
                       threat[1] ? 4'b0010 :
                       threat[2] ? 4'b0100 : 4'b1000;

// a dodge wins over a random hop in the same clock
assign hop      = do_dodge ? dodge_vec  : (rand_hop ? (4'b0001 << hk) : 4'b0000);
assign hop_lane = do_dodge ? dodge_lane : rand_hop_lane;

// ------------------------------------------------------------------
// 7. bonus ship: every bonus_check cycles, a 1 in 8 chance to call it
// ------------------------------------------------------------------
reg [24:0] bonus_count;         // 25 bits, since 2^25 > 25,000,000
reg bonus_call_r;
assign bonus_call = bonus_call_r;

initial
begin
    bonus_count = 0;
    bonus_call_r = 0;
end

always @(posedge clk)
begin
    bonus_call_r <= 0;
    if (round_reset == 1 || playing == 0)
        bonus_count <= 0;
    else if (bonus_count == bonus_check - 1)
    begin
        bonus_count <= 0;
        if (rnd[2:0] == 3'b101)
            bonus_call_r <= 1;
    end
    else
        bonus_count <= bonus_count + 1;
end

// ------------------------------------------------------------------
// 8. ammo: BCD down-counter, 40 shots per level
// ------------------------------------------------------------------
reg [7:0] ammo;
reg out_of_ammo_r;
reg [23:0] empty_count;         // waits 0.5 s after the last shot so it can still score
assign out_of_ammo = out_of_ammo_r;
assign armed = playing && (ammo != 8'h00);

initial
begin
    ammo = ammo_start;
    out_of_ammo_r = 0;
    empty_count = 0;
end

always @(posedge clk)
begin
    if (round_reset == 1)
    begin
        ammo <= ammo_start;
        out_of_ammo_r <= 0;
        empty_count <= 0;
    end
    else
    begin
        if (fire_pulse == 1 && armed == 1)
        begin                                   // one shot used
            if (ammo[3:0] == 0)
                ammo <= {ammo[7:4] - 4'd1, 4'd9};
            else
                ammo <= ammo - 1;
        end

        if (playing == 1 && ammo == 8'h00 && out_of_ammo_r == 0)
        begin
            if (empty_count == event_time - 1)
                out_of_ammo_r <= 1;             // tell the FSM: round over
            else
                empty_count <= empty_count + 1;
        end
    end
end

// ------------------------------------------------------------------
// 9. hit detection (combinational comparators)
// ------------------------------------------------------------------
hit_detect h1(
    .cross_x(cross_x), .cross_y(cross_y), .fire_pulse(fire_pulse), .playing(armed),
    .ship_x_all(ship_x_all), .ship_y_all(ship_y_all), .ship_active(ship_active),
    .hit(hit), .hit_any(hit_any), .miss(miss));

// ------------------------------------------------------------------
// 10. score, ships destroyed, high score
// ------------------------------------------------------------------
score_keeper k1(
    .clk(clk), .new_game(new_game), .new_level(new_level), .destroyed(destroyed), .target(target),
    .score(score), .high_score(high_score), .ships_destroyed(ships_destroyed),
    .target_achieved(target_achieved));

// ------------------------------------------------------------------
// 11. last shot result for 0.5 s (for the on-screen message)
// ------------------------------------------------------------------
reg [2:0] last_event;
reg [23:0] event_count;         // 24 bits, since 2^24 = 16,777,216 > 12,500,000

initial
begin
    last_event = 0;
    event_count = 0;
end

always @(posedge clk)
begin
    if (round_reset == 1)
    begin
        last_event <= 0;
        event_count <= 0;
    end
    else if (destroyed[4] == 1)
    begin
        last_event <= 4;                // BONUS DESTROYED
        event_count <= 0;
    end
    else if (destroyed != 5'b00000)
    begin
        last_event <= 2;                // DESTROYED (one cycle after the hit)
        event_count <= 0;
    end
    else if (hit_any == 1)
    begin
        last_event <= 1;                // HIT (ship still has health left)
        event_count <= 0;
    end
    else if (miss == 1)
    begin
        last_event <= 3;                // MISS
        event_count <= 0;
    end
    else if (grant[4] == 1)
    begin
        last_event <= 5;                // BONUS SHIP has appeared
        event_count <= 0;
    end
    else if (last_event != 0)
    begin
        if (event_count == event_time - 1)
            last_event <= 0;            // message time is over
        else
            event_count <= event_count + 1;
    end
end

// ------------------------------------------------------------------
// 12. blink signal (for flashing text and the bonus ship)
// ------------------------------------------------------------------
reg [22:0] blink_count;
initial blink_count = 0;
always @(posedge clk)
    blink_count <= blink_count + 1;
assign blink = blink_count[22];         // 2^23 cycles = 0.34 s per half


endmodule

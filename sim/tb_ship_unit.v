`timescale 1ns / 1ps

// Testbench for ship_unit: movement, health, explosion, respawn, lane changes and the bonus ship.
module tb_ship_unit();

reg clk;
reg new_game, playing, hit;
reg grant, grant_dir, hop, call_c, grant_c;
reg [2:0] grant_lane, hop_lane;
wire [9:0] ship_x, ship_y, ship_x_b, ship_y_b, ship_x_c, ship_y_c;
wire ship_dir, ship_dir_b, ship_dir_c;
wire [2:0] lane, lane_b, lane_c;
wire [5:0] lane_mask, lane_mask_b, lane_mask_c;
wire active, active_b, active_c;
wire [1:0] health, health_b, health_c;
wire destroyed, destroyed_b, destroyed_c;
wire boom, boom_b, boom_c;
wire [2:0] boom_age, boom_age_b, boom_age_c;
wire want_spawn, want_b, want_c;
wire sliding, sliding_b, sliding_c;

integer errors;
integer destroyed_count;
integer max_age;            // biggest explosion step seen
reg b_reached_zero;         // ship B touched the left edge
reg mask_had_both;          // lane_mask covered old and new lane while sliding

// ship A: starts near the right edge (639 - 40 = 599 is the last position)
ship_unit #(.ship_width(40), .max_health(3), .respawn_delay(20), .start_x(590), .start_dir(1), .start_lane(1),
            .boom_step(3), .slide_period(2)) sa(
    .clk(clk), .new_game(new_game), .playing(playing), .move_period(20'd2), .hit(hit),
    .call(1'b0), .grant(grant), .grant_lane(grant_lane), .grant_dir(grant_dir), .hop(hop), .hop_lane(hop_lane),
    .ship_x(ship_x), .ship_y(ship_y), .ship_dir(ship_dir), .lane(lane), .lane_mask(lane_mask), .active(active),
    .health(health), .destroyed(destroyed), .boom(boom), .boom_age(boom_age), .want_spawn(want_spawn), .sliding(sliding));

// ship B: starts near the left edge, moving left
ship_unit #(.ship_width(40), .max_health(1), .respawn_delay(20), .start_x(5), .start_dir(0), .start_lane(2),
            .boom_step(3), .slide_period(2)) sb(
    .clk(clk), .new_game(new_game), .playing(playing), .move_period(20'd2), .hit(1'b0),
    .call(1'b0), .grant(1'b0), .grant_lane(3'd0), .grant_dir(1'b0), .hop(1'b0), .hop_lane(3'd0),
    .ship_x(ship_x_b), .ship_y(ship_y_b), .ship_dir(ship_dir_b), .lane(lane_b), .lane_mask(lane_mask_b), .active(active_b),
    .health(health_b), .destroyed(destroyed_b), .boom(boom_b), .boom_age(boom_age_b), .want_spawn(want_b), .sliding(sliding_b));

// ship C: bonus ship (hidden at the start, escapes at the edge)
ship_unit #(.ship_width(48), .max_health(1), .respawn_delay(20), .start_x(0), .start_dir(1), .start_lane(0),
            .start_active(0), .escape(1), .boom_step(3), .slide_period(2)) sc(
    .clk(clk), .new_game(new_game), .playing(playing), .move_period(20'd1), .hit(1'b0),
    .call(call_c), .grant(grant_c), .grant_lane(3'd0), .grant_dir(1'b1), .hop(1'b0), .hop_lane(3'd0),
    .ship_x(ship_x_c), .ship_y(ship_y_c), .ship_dir(ship_dir_c), .lane(lane_c), .lane_mask(lane_mask_c), .active(active_c),
    .health(health_c), .destroyed(destroyed_c), .boom(boom_c), .boom_age(boom_age_c), .want_spawn(want_c), .sliding(sliding_c));

initial
clk = 1'b0;
always
#5 clk = ~clk;

initial
begin
    destroyed_count = 0;
    max_age = 0;
    b_reached_zero = 0;
    mask_had_both = 0;
end
always @(posedge clk)
begin
    if (destroyed == 1 || destroyed_c == 1)
        destroyed_count = destroyed_count + 1;
    if (ship_x_b == 0)
        b_reached_zero = 1;
    if (boom == 1 && boom_age > max_age)
        max_age = boom_age;
    if (sliding == 1 && lane_mask == 6'b011000)
        mask_had_both = 1;
end

task check;
    input condition;
    input [8*56:1] message;
    begin
        if (condition)
            $display("PASS: %0s", message);
        else
        begin
            $display("FAIL: %0s   (x = %0d, y = %0d, dir = %b, active = %b, health = %0d, lane = %0d)",
                     message, ship_x, ship_y, ship_dir, active, health, lane);
            errors = errors + 1;
        end
    end
endtask

task one_hit;
    begin
        @(negedge clk) hit = 1'b1;
        @(negedge clk) hit = 1'b0;
    end
endtask

initial
begin
    $dumpfile("dump.vcd");
    $dumpvars(0, tb_ship_unit);
    errors = 0;
    new_game = 1'b0; playing = 1'b0; hit = 1'b0;
    grant = 1'b0; grant_dir = 1'b0; grant_lane = 3'd0; hop = 1'b0; hop_lane = 3'd0;
    call_c = 1'b0; grant_c = 1'b0;

    #100;
    check(ship_x == 590 && active == 1 && health == 3, "1. starts at x = 590, health 3");
    check(ship_y == 140 && lane == 1, "1. starts in lane 1 (y = 140)");
    check(ship_x == 590, "1. does not move when not playing");

    playing = 1'b1;
    #100;                                         // 10 cycles = 5 pixels
    check(ship_x == 595 && ship_dir == 1, "2. moves right 1 pixel every 2 cycles");
    #200;
    check(ship_x <= 599 && ship_dir == 0, "3. turns around at the right edge");
    #100;
    check(ship_x < 599, "3. now moving left");
    check(b_reached_zero == 1 && ship_dir_b == 1 && ship_x_b > 0, "4. ship B turns around at the left edge");

    one_hit;
    check(health == 2 && active == 1, "5. first hit: health 3 -> 2, still active");
    one_hit;
    check(health == 1 && active == 1, "5. second hit: health 2 -> 1, still active");
    one_hit;
    #1;
    check(active == 0 && health == 0, "6. third hit: destroyed (active = 0)");
    check(boom == 1, "6. explosion starts");
    #20;
    check(destroyed_count == 1, "6. exactly one destroyed pulse");

    one_hit;                                       // hitting an inactive ship
    check(destroyed_count == 1, "7. hitting a destroyed ship does nothing");

    // explosion: 8 steps x 3 cycles = 24 cycles, then 20 cycles respawn delay
    #600;
    check(boom == 0 && max_age == 7, "8. explosion grew to step 7 and ended");
    check(want_spawn == 1 && active == 0, "8. asks for a lane and WAITS (no grant yet)");
    check(lane_mask == 6'b000000, "8. a waiting ship uses no lane");

    @(negedge clk) begin grant = 1'b1; grant_lane = 3'd4; grant_dir = 1'b0; end
    @(negedge clk) grant = 1'b0;
    check(active == 1 && health == 3 && want_spawn == 0, "9. granted: appears with full health");
    check(lane == 4 && ship_y == 320, "9. in the granted lane 4 (y = 320)");
    check(ship_x == 599 && ship_dir == 0, "9. direction 0: starts at the right edge");
    check(lane_mask == 6'b010000, "9. lane_mask shows lane 4");

    // lane hop: lane 4 -> lane 3 (y 320 -> 260, 60 pixels x 2 cycles)
    @(negedge clk) begin hop = 1'b1; hop_lane = 3'd3; end
    @(negedge clk) hop = 1'b0;
    check(sliding == 1 && lane == 3, "10. hop: lane is 3, sliding");
    #300;
    check(ship_y < 320 && ship_y > 260, "10. slides 1 pixel at a time");
    check(mask_had_both == 1, "10. while sliding, both lanes are kept busy");
    #1000;
    check(sliding == 0 && ship_y == 260 && lane_mask == 6'b001000, "10. arrived: y = 260, only lane 3 busy");

    @(negedge clk) new_game = 1'b1;
    @(negedge clk) new_game = 1'b0;
    check(ship_x == 590 && ship_dir == 1 && health == 3 && lane == 1 && ship_y == 140,
          "11. new_game puts ship back to start");

    // ---------- bonus ship ----------
    check(active_c == 0 && want_c == 0, "12. bonus ship hidden at the start");
    #500;
    check(active_c == 0 && want_c == 0, "12. it does not appear on its own");
    @(negedge clk) call_c = 1'b1;
    @(negedge clk) call_c = 1'b0;
    check(want_c == 1, "13. call -> asks for a lane");
    @(negedge clk) grant_c = 1'b1;
    @(negedge clk) grant_c = 1'b0;
    check(active_c == 1 && ship_x_c == 0 && ship_dir_c == 1, "13. appears at the left edge going right");
    #6500;                                         // 591 pixels x 1 cycle + margin
    check(active_c == 0 && boom_c == 0 && destroyed_count == 1, "14. leaves at the right edge (no points)");
    #500;
    check(want_c == 0, "14. does not come back until called again");

    if (errors == 0)
        $display("ALL TESTS PASSED");
    else
        $display("%0d TEST(S) FAILED", errors);
    #50 $finish;
end

endmodule

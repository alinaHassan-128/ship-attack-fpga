`timescale 1ns / 1ps

// System test: plays the whole game on top_ship_attack.
module tb_ship_attack();

reg CLK100MHZ;
reg ir_right, ir_left, ir_up, ir_down;
reg btn_fire, btn_start;
reg [0:0] sw;
wire [15:0] LED;
wire [6:0] seg;
wire [3:0] an;
wire dp;
wire [3:0] vgaRed, vgaGreen, vgaBlue;
wire Hsync, Vsync;

integer errors;
integer hsync_pulses;
integer lane_clashes;
integer hops_seen;
integer i;
reg [9:0] tx, ty;           // where to aim
reg [15:0] score_before;
reg [19:0] period_level1;
reg [2:0] lane_before;

top_ship_attack t1(.CLK100MHZ(CLK100MHZ), .ir_right(ir_right), .ir_left(ir_left),
                   .ir_up(ir_up), .ir_down(ir_down), .btn_fire(btn_fire), .btn_start(btn_start),
                   .sw(sw), .LED(LED), .seg(seg), .an(an), .dp(dp),
                   .vgaRed(vgaRed), .vgaGreen(vgaGreen), .vgaBlue(vgaBlue),
                   .Hsync(Hsync), .Vsync(Vsync));

// ----- make everything fast for simulation -----
defparam t1.i1.debounce_max  = 4;
defparam t1.i1.tick_max      = 1;
defparam t1.g1.one_second    = 2000;
defparam t1.g1.respawn_delay = 500;
defparam t1.g1.event_time    = 100;
defparam t1.g1.boom_step     = 20;
defparam t1.g1.slide_period  = 4;
defparam t1.g1.hop_period    = 3000;        // hops are only used from level 2
defparam t1.g1.bonus_check   = 30000000;    // never on its own: the test calls it
defparam t1.g1.speed_small   = 1000000;     // ships almost still, so we can aim
defparam t1.g1.speed_medium  = 1000000;
defparam t1.g1.speed_battle  = 1000000;
defparam t1.g1.speed_bonus   = 1000000;
defparam t1.g1.camp_time     = 4000;        // 2 s of the 2000-cycle simulated second
defparam t1.g1.dodge_period  = 500;

// 100 MHz board clock
initial
CLK100MHZ = 1'b0;
always
#5 CLK100MHZ = ~CLK100MHZ;

// count horizontal sync pulses to prove VGA is running
initial hsync_pulses = 0;
always @(negedge Hsync)
    hsync_pulses = hsync_pulses + 1;

// watch the lanes on every clock: no two ships may use the same lane
initial
begin
    lane_clashes = 0;
    hops_seen = 0;
end
always @(posedge t1.clk25)
begin
    if ((t1.g1.s0_mask & (t1.g1.s1_mask | t1.g1.s2_mask | t1.g1.s3_mask | t1.g1.s4_mask)) != 0 ||
        (t1.g1.s1_mask & (t1.g1.s2_mask | t1.g1.s3_mask | t1.g1.s4_mask)) != 0 ||
        (t1.g1.s2_mask & (t1.g1.s3_mask | t1.g1.s4_mask)) != 0 ||
        (t1.g1.s3_mask & t1.g1.s4_mask) != 0)
        lane_clashes = lane_clashes + 1;
    if (t1.g1.hop != 4'b0000)
        hops_seen = hops_seen + 1;
end

task check;
    input condition;
    input [8*60:1] message;
    begin
        if (condition)
            $display("PASS: %0s", message);
        else
        begin
            $display("FAIL: %0s   (state = %0d, score = %h, ships = %h, ammo = %h, cross = (%0d, %0d))",
                     message, t1.state, t1.score, t1.ships_destroyed, t1.ammo, t1.cross_x, t1.cross_y);
            errors = errors + 1;
        end
    end
endtask

// press and release a button (held 2 us, longer than the debounce time)
task press_fire;
    begin
        btn_fire = 1'b1; #2000 btn_fire = 1'b0; #2000;
    end
endtask
task press_start;
    begin
        btn_start = 1'b1; #2000 btn_start = 1'b0; #2000;
    end
endtask

// hold IR sensors (active-low) until the crosshair reaches (x, y)
task move_to;
    input [9:0] x, y;
    begin
        if (t1.cross_y < y)      begin ir_down  = 1'b0; wait (t1.cross_y >= y); ir_down  = 1'b1; end
        else if (t1.cross_y > y) begin ir_up    = 1'b0; wait (t1.cross_y <= y); ir_up    = 1'b1; end
        #1000;
        if (t1.cross_x < x)      begin ir_right = 1'b0; wait (t1.cross_x >= x); ir_right = 1'b1; end
        else if (t1.cross_x > x) begin ir_left  = 1'b0; wait (t1.cross_x <= x); ir_left  = 1'b1; end
        #1000;
    end
endtask

// aim at the middle of ship k, wherever it is now
task aim_at_ship;
    input [2:0] k;
    begin
        case (k)
            3'd0: begin tx = t1.g1.s0_x + 20; ty = t1.g1.s0_y + 8;  end
            3'd1: begin tx = t1.g1.s1_x + 32; ty = t1.g1.s1_y + 10; end
            3'd2: begin tx = t1.g1.s2_x + 20; ty = t1.g1.s2_y + 8;  end
            3'd3: begin tx = t1.g1.s3_x + 48; ty = t1.g1.s3_y + 12; end
            default: begin tx = t1.g1.s4_x + 24; ty = t1.g1.s4_y + 8; end
        endcase
        move_to(tx, ty);
    end
endtask

initial
begin
    $dumpfile("dump.vcd");
    $dumpvars(1, tb_ship_attack);
    errors = 0;
    ir_right = 1'b1; ir_left = 1'b1; ir_up = 1'b1; ir_down = 1'b1;     // no hands
    btn_fire = 1'b0; btn_start = 1'b0;
    sw[0] = 1'b0;

    // ---------- 1. power-up ----------
    #60000;
    check(LED[11] == 1 && t1.state == 0, "1. powers up in START (LED11)");
    check(hsync_pulses >= 1, "1. VGA Hsync is running (1 line = 32 us)");
    check(t1.cross_x == 320 && t1.cross_y == 240, "1. crosshair at the centre");

    // ---------- 2. start the game ----------
    press_start;
    check(LED[12] == 1 && t1.state == 1, "2. Start -> COUNTDOWN (LED12)");
    check(t1.countdown_value == 3, "2. countdown shows 3");
    #250000;
    check(LED[13] == 1 && t1.state == 2, "2. after 3 s -> PLAYING (LED13)");
    check(t1.level == 1 && t1.ammo == 8'h40 && t1.target == 8'h08, "2. level 1, 40 shots, goal 08");
    check(t1.ship_active == 5'b01111, "2. 4 ships on screen, no bonus ship yet");

    // ---------- 3. destroy small ship 2 ----------
    aim_at_ship(2);
    press_fire;
    check(t1.ship_active[2] == 0 && LED[6] == 0, "3. small ship destroyed (LED6 off)");
    check(t1.boom[2] == 1, "3. its explosion is showing");
    check(t1.score == 16'h0005 && t1.ships_destroyed == 8'h01, "3. score 0005, 1 ship");
    check(t1.ammo == 8'h39, "3. one shot used: 39 left");

    // ---------- 4. respawn in a free lane ----------
    #30000;
    check(t1.boom[2] == 0 && t1.ship_active[2] == 1, "4. explosion over, small ship is back");
    check(t1.g1.s2_lane != t1.g1.s0_lane && t1.g1.s2_lane != t1.g1.s1_lane && t1.g1.s2_lane != t1.g1.s3_lane,
          "4. it came back in a lane no other ship uses");

    // ---------- 5. battleship needs 3 hits ----------
    aim_at_ship(3);
    press_fire;
    check(t1.ship_active[3] == 1 && t1.score == 16'h0005, "5. 1st hit: battleship still alive, no points");
    check(t1.last_event == 1 && t1.health_all[7:6] == 2, "5. HIT message, health 2 (drawn orange)");
    press_fire;
    check(t1.ship_active[3] == 1 && t1.health_all[7:6] == 1, "5. 2nd hit: health 1 (drawn red)");
    press_fire;
    check(t1.ship_active[3] == 0, "5. 3rd hit: battleship destroyed");
    check(t1.score == 16'h0055 && t1.ships_destroyed == 8'h02, "5. score 0055, 2 ships");
    check(t1.last_event == 2 && t1.ammo == 8'h36, "5. DESTROYED message, 36 shots left");

    // ---------- 6. miss ----------
    move_to(320, 70);                   // above the top lane: always empty sea
    press_fire;
    check(t1.last_event == 3 && t1.score == 16'h0055, "6. shot at empty sea = MISS, no points");
    check(t1.ammo == 8'h35, "6. a miss still uses a shot");

    // ---------- 7. bonus ship ----------
    @(negedge t1.clk25) t1.g1.bonus_call_r = 1'b1;     // the 1 in 8 chance "came up"
    #2000;
    check(t1.ship_active[4] == 1 && LED[9] == 1, "7. bonus ship appeared (LED9)");
    check(t1.g1.s4_lane != t1.g1.s0_lane && t1.g1.s4_lane != t1.g1.s1_lane && t1.g1.s4_lane != t1.g1.s2_lane,
          "7. in a free lane");
    aim_at_ship(4);
    press_fire;
    check(t1.ship_active[4] == 0 && t1.score == 16'h0155, "7. bonus ship destroyed: +100 -> 0155");
    check(t1.last_event == 4 && t1.ammo == 8'h34, "7. message shows BONUS +100, 34 shots left");

    // ---------- 7b. anti-camping ----------
    aim_at_ship(0);                     // crosshair parked in ship 0's lane
    press_fire;
    check(t1.ship_active[0] == 0, "7b. ship 0 destroyed, crosshair stays in its lane");
    #30000;
    check(t1.ship_active[0] == 1 && t1.g1.s0_lane != t1.g1.cross_lane,
          "7b. ship 0 came back in a DIFFERENT lane than the crosshair");

    // ship 1 (medium) moves LEFT: park behind it (to its right) -> no dodge
    lane_before = t1.g1.s1_lane;
    move_to(t1.g1.s1_x + 120, t1.g1.s1_y + 10);
    #250000;                            // 3 s of game time, still
    check(t1.g1.s1_lane == lane_before && t1.ship_active[1] == 1, "7b. ship moving away does not dodge");
    // park in front of it (to its left) -> it must slide away
    move_to(t1.g1.s1_x - 60, t1.g1.s1_y + 10);
    #250000;
    check(t1.g1.s1_lane != lane_before, "7b. ship heading for a still crosshair changes lane");
    check(t1.g1.cross_lane != t1.g1.s1_lane, "7b. ... and leaves the crosshair's lane");
    #250000;                            // let the slide finish

    // ---------- 8. use every shot ----------
    move_to(320, 70);
    for (i = 0; i < 33; i = i + 1)
        press_fire;
    check(t1.ammo == 8'h00 && t1.state == 2, "8. 0 shots left, round still on for a moment");
    press_fire;
    check(t1.ammo == 8'h00 && t1.score == 16'h0160, "8. Fire with no ammo does nothing");
    #20000;
    check(LED[15] == 1 && t1.state == 4, "8. out of ammo, goal not reached -> GAME OVER");
    check(t1.ended_by_ammo == 1, "8. ended_by_ammo = 1 (screen says OUT OF AMMO)");
    check(t1.high_score == 16'h0160, "8. high score = 0160");
    sw[0] = 1'b1;
    #100;
    check(t1.seg_value == 16'h0160, "8. SW0 up: 7-segment shows the high score");
    sw[0] = 1'b0;

    // ---------- 9. play again ----------
    press_start;
    check(t1.state == 1 && t1.level == 1, "9. Start again -> COUNTDOWN, level 1");
    check(t1.score == 0 && t1.ships_destroyed == 0, "9. score and ships cleared");
    check(t1.high_score == 16'h0160, "9. high score kept");
    check(t1.ammo == 8'h40 && t1.ship_active == 5'b01111, "9. ammo refilled, 4 ships back");
    period_level1 = t1.g1.period_small;

    // ---------- 10. reach the goal and go to level 2 ----------
    #250000;
    aim_at_ship(0);
    press_fire;                         // +5
    @(negedge t1.clk25) t1.g1.k1.ships_destroyed = 8'h08;   // pretend 7 more were sunk
    #1000;
    check(t1.target_achieved == 1 && LED[8] == 1, "10. goal reached (LED8)");
    wait (t1.state != 2);
    #10000;
    check(LED[14] == 1 && t1.state == 3, "10. time up with the goal -> LEVEL COMPLETE");
    score_before = t1.score;
    press_start;
    check(t1.state == 1 && t1.level == 2, "10. Start -> level 2");
    check(t1.score == score_before && t1.score != 0, "10. score kept into level 2");
    check(t1.ships_destroyed == 0 && t1.target == 8'h10, "10. ship counter cleared, goal now 10");
    check(t1.g1.period_small < period_level1, "10. ships are faster on level 2");
    hops_seen = 0;
    #1500000;
    check(hops_seen >= 2, "10. on level 2 ships hop between lanes");
    check(lane_clashes == 0, "4. two ships never shared a lane (whole test)");

    if (errors == 0)
        $display("ALL TESTS PASSED");
    else
        $display("%0d TEST(S) FAILED", errors);
    #1000 $finish;
end

endmodule

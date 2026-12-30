`timescale 1ns / 1ps

// Testbench for game_controller: states, countdown, timer, levels and out-of-ammo.
module tb_game_controller();

reg clk;
reg start_pulse;
reg target_achieved;
reg out_of_ammo;
wire [2:0] state;
wire playing, new_game, new_level;
wire [3:0] level;
wire ended_by_ammo;
wire [1:0] countdown_value;
wire [3:0] time_tens, time_ones;

integer errors;
integer new_game_count;
integer new_level_count;

game_controller #(.one_second(10)) g1(
    .clk(clk), .start_pulse(start_pulse), .target_achieved(target_achieved), .out_of_ammo(out_of_ammo),
    .state(state), .playing(playing), .new_game(new_game), .new_level(new_level),
    .level(level), .ended_by_ammo(ended_by_ammo),
    .countdown_value(countdown_value), .time_tens(time_tens), .time_ones(time_ones));

initial
clk = 1'b0;
always
#5 clk = ~clk;

initial
begin
    new_game_count = 0;
    new_level_count = 0;
end
always @(posedge clk)
begin
    if (new_game == 1)
        new_game_count = new_game_count + 1;
    if (new_level == 1)
        new_level_count = new_level_count + 1;
end

task check;
    input condition;
    input [8*50:1] message;
    begin
        if (condition)
            $display("PASS: %0s", message);
        else
        begin
            $display("FAIL: %0s   (state = %0d, time = %0d%0d, countdown = %0d, level = %0d)",
                     message, state, time_tens, time_ones, countdown_value, level);
            errors = errors + 1;
        end
    end
endtask

// one clean Start pulse (one clock cycle long)
task press_start;
    begin
        @(negedge clk) start_pulse = 1'b1;
        @(negedge clk) start_pulse = 1'b0;
    end
endtask

initial
begin
    $dumpfile("dump.vcd");
    $dumpvars(0, tb_game_controller);
    $monitor("Time = %0t  state = %0d  countdown = %0d  timer = %0d%0d  new_game = %b",
             $time, state, countdown_value, time_tens, time_ones, new_game);
    errors = 0;
    start_pulse = 1'b0;
    target_achieved = 1'b0;
    out_of_ammo = 1'b0;

    #100;
    check(state == 0 && playing == 0, "1. powers up in START, not playing");
    check(time_tens == 6 && time_ones == 0, "1. timer shows 60");
    check(level == 1, "1. level 1 at power-up");

    press_start;
    #10;                                         // one clock: let the pulse be counted
    check(state == 1 && countdown_value == 3, "2. Start -> COUNTDOWN at 3");
    check(new_game_count == 1, "2. new_game pulse on Start");
    #90 check(countdown_value == 2, "2. countdown 3 -> 2 after 1 second");
    #100 check(countdown_value == 1, "2. countdown 2 -> 1");
    #100 check(state == 2 && playing == 1, "3. countdown done -> PLAYING");
    check(time_tens == 6 && time_ones == 0, "3. timer starts at 60");
    #100 check(time_tens == 5 && time_ones == 9, "4. timer 60 -> 59 (BCD borrow)");
    #900 check(time_tens == 5 && time_ones == 0, "4. timer reaches 50");
    #100 check(time_tens == 4 && time_ones == 9, "4. timer 50 -> 49");

    press_start;
    #1;
    check(state == 2 && new_game_count == 1, "5. Start ignored while PLAYING");

    #4900;                                       // to the end of the game
    check(state == 4 && time_tens == 0 && time_ones == 0, "6. time up, < 8 ships -> GAME OVER");
    check(playing == 0, "6. not playing after the game");

    press_start;
    #10;
    check(state == 1 && new_game_count == 2, "7. Start again -> new game");
    #300;
    target_achieved = 1'b1;                      // pretend 8 ships were destroyed
    #6000;
    check(state == 3, "8. time up, >= 8 ships -> SUCCESS");

    press_start;
    #10;                                         // one clock: let the pulse be counted
    check(state == 1, "9. Start from SUCCESS -> COUNTDOWN");
    check(level == 2, "9. level goes up to 2");
    check(new_level_count == 1 && new_game_count == 2, "9. new_level pulse (score kept), no new_game");

    // ---------- 10. ammo runs out: round ends at once ----------
    target_achieved = 1'b0;
    #400;                                        // countdown done, now PLAYING
    check(state == 2, "10. level 2 is PLAYING");
    #50 out_of_ammo = 1'b1;
    #20;
    check(state == 4 && ended_by_ammo == 1, "10. out of ammo, no target -> GAME OVER");
    check(time_tens != 0 || time_ones != 0, "10. ended before the timer reached 0");

    // ---------- 11. GAME OVER -> new game starts again at level 1 ----------
    out_of_ammo = 1'b0;
    press_start;
    #10;
    check(level == 1 && new_game_count == 3, "11. new game goes back to level 1");

    // ---------- 12. out of ammo WITH the target -> SUCCESS ----------
    target_achieved = 1'b1;
    #400 out_of_ammo = 1'b1;
    #20;
    check(state == 3 && ended_by_ammo == 1, "12. out of ammo, target reached -> SUCCESS");
    out_of_ammo = 1'b0;

    // ---------- 13. time-up end clears the ammo flag ----------
    press_start;                                 // level 2
    #6400;
    check(state == 3 && ended_by_ammo == 0 && level == 2, "13. time up -> SUCCESS, ended_by_ammo = 0");

    // ---------- 14. play through to the last level ----------
    press_start; #6400;                          // level 3
    press_start; #6400;                          // level 4
    check(state == 3 && level == 4, "14. level 4 complete -> SUCCESS");
    press_start; #6400;                          // level 5 (the last one)
    check(level == 5 && state == 5, "14. level 5 complete -> WIN (game finished)");
    press_start;
    #10;
    check(state == 1 && level == 1 && new_game_count == 4, "15. Start after WIN -> new game, level 1");

    if (errors == 0)
        $display("ALL TESTS PASSED");
    else
        $display("%0d TEST(S) FAILED", errors);
    #50 $finish;
end

endmodule

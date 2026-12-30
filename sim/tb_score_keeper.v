`timescale 1ns / 1ps

// Testbench for score_keeper: points, BCD carries, goal and high score.
module tb_score_keeper();

reg clk;
reg new_game, new_level;
reg [4:0] destroyed;
reg [7:0] target;
wire [15:0] score, high_score;
wire [7:0] ships_destroyed;
wire target_achieved;

integer errors;
integer i;

score_keeper k1(.clk(clk), .new_game(new_game), .new_level(new_level), .destroyed(destroyed), .target(target),
                .score(score), .high_score(high_score), .ships_destroyed(ships_destroyed),
                .target_achieved(target_achieved));

initial
clk = 1'b0;
always
#5 clk = ~clk;

task check;
    input condition;
    input [8*50:1] message;
    begin
        if (condition)
            $display("PASS: %0s", message);
        else
        begin
            $display("FAIL: %0s   (score = %h, high = %h, ships = %h)",
                     message, score, high_score, ships_destroyed);
            errors = errors + 1;
        end
    end
endtask

// one destroyed pulse from slot s (0 small, 1 medium, 2 small, 3 battleship, 4 bonus)
task destroy;
    input [2:0] s;
    begin
        @(negedge clk) destroyed = 5'b00001 << s;
        @(negedge clk) destroyed = 5'b00000;
        @(negedge clk);                 // let the high score update
    end
endtask

initial
begin
    $dumpfile("dump.vcd");
    $dumpvars(0, tb_score_keeper);
    $monitor("Time = %0t  score = %h  high = %h  ships = %h  target = %b",
             $time, score, high_score, ships_destroyed, target_achieved);
    errors = 0;
    new_game = 1'b0;
    new_level = 1'b0;
    target = 8'h08;                     // level 1 goal
    destroyed = 5'b00000;
    #20;

    destroy(0); check(score == 16'h0005 && ships_destroyed == 8'h01, "1. small ship: score 0005, ships 01");
    destroy(2); check(score == 16'h0010, "2. 0005 + 5 = 0010 (BCD carry)");
    destroy(1); check(score == 16'h0030, "3. medium ship: 0010 + 20 = 0030");
    destroy(3); check(score == 16'h0080, "4. battleship: 0030 + 50 = 0080");
    destroy(3); check(score == 16'h0130, "5. 0080 + 50 = 0130 (carry to hundreds)");
    check(ships_destroyed == 8'h05 && target_achieved == 0, "6. 5 ships, target not yet");
    check(high_score == 16'h0130, "7. high score follows score");

    destroy(0); destroy(0);
    check(ships_destroyed == 8'h07 && target_achieved == 0, "8. 7 ships, target not yet");
    destroy(0);
    check(ships_destroyed == 8'h08 && target_achieved == 1, "8. 8 ships -> target achieved");
    destroy(0);
    destroy(0);
    check(ships_destroyed == 8'h10, "9. ships counter 09 -> 10 (BCD)");
    check(score == 16'h0155, "9. score is 0155");

    @(negedge clk) new_game = 1'b1;
    @(negedge clk) new_game = 1'b0;
    #20;
    check(score == 0 && ships_destroyed == 0 && target_achieved == 0, "10. new game clears score and ships");
    check(high_score == 16'h0155, "10. high score is kept");

    destroy(3);
    check(score == 16'h0050 && high_score == 16'h0155, "11. lower score does not change high score");
    for (i = 0; i < 3; i = i + 1)
        destroy(3);
    check(score == 16'h0200 && high_score == 16'h0200, "11. new record updates high score");

    // ---------- upgrades: bonus ship, levels ----------
    destroy(4);
    check(score == 16'h0300 && ships_destroyed == 8'h05, "12. bonus ship: +100 and counts as a ship");
    destroy(0); destroy(4);
    check(score == 16'h0405, "12. 0300 + 5 + 100 = 0405");

    @(negedge clk) new_level = 1'b1;
    @(negedge clk) new_level = 1'b0;
    target = 8'h10;                     // level 2 goal
    #20;
    check(score == 16'h0405 && ships_destroyed == 0, "13. new level keeps score, clears ships");
    for (i = 0; i < 9; i = i + 1)
        destroy(0);
    check(ships_destroyed == 8'h09 && target_achieved == 0, "14. 9 of 10 ships: not yet");
    destroy(0);
    check(ships_destroyed == 8'h10 && target_achieved == 1, "14. 10 of 10 ships: target (BCD compare)");

    if (errors == 0)
        $display("ALL TESTS PASSED");
    else
        $display("%0d TEST(S) FAILED", errors);
    #50 $finish;
end

endmodule

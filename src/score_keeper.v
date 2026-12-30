`timescale 1ns / 1ps

// Keeps the score, ships destroyed and high score (in BCD) and checks the level goal.
module score_keeper(clk, new_game, new_level, destroyed, target,
                    score, high_score, ships_destroyed, target_achieved);

input clk;                      // 25 MHz system clock
input new_game;                 // pulse: clear score and counter
input new_level;                // pulse: clear the counter only
input [4:0] destroyed;          // destroyed pulses from the 5 ships
                                // slot 0 small, 1 medium, 2 small, 3 battleship, 4 bonus
input [7:0] target;             // ships needed this level (2 BCD digits)
output [15:0] score;            // {thousands, hundreds, tens, ones}
output [15:0] high_score;       // same format
output [7:0] ships_destroyed;   // {tens, ones}
output target_achieved;

reg [15:0] score;
reg [15:0] high_score;
reg [7:0] ships_destroyed;

initial
begin
    score = 0;
    high_score = 0;
    ships_destroyed = 0;
end

// ----- points for the ship that was destroyed (as BCD digits) -----
// (only one ship can be destroyed per clock cycle, one shot = one ship)
wire any_destroyed = (destroyed != 5'b00000);
wire [3:0] add_ones = (destroyed[0] || destroyed[2]) ? 4'd5 : 4'd0;            // small: 005
wire [3:0] add_tens = destroyed[1] ? 4'd2 : (destroyed[3] ? 4'd5 : 4'd0);    // 020 or 050
wire [3:0] add_hund = destroyed[4] ? 4'd1 : 4'd0;                            // bonus: 100

// ----- BCD adder: score + points -----
wire [4:0] sum0 = score[3:0] + add_ones;                     // ones digit
wire c0 = (sum0 > 9);
wire [3:0] d0 = c0 ? (sum0 - 10) : sum0[3:0];

wire [4:0] sum1 = score[7:4] + add_tens + c0;                // tens digit
wire c1 = (sum1 > 9);
wire [3:0] d1 = c1 ? (sum1 - 10) : sum1[3:0];

wire [4:0] sum2 = score[11:8] + add_hund + c1;               // hundreds digit
wire c2 = (sum2 > 9);
wire [3:0] d2 = c2 ? (sum2 - 10) : sum2[3:0];

wire [4:0] sum3 = score[15:12] + c2;                         // thousands digit
wire c3 = (sum3 > 9);                                        // above 9999

// ----- BCD counter: ships_destroyed + 1 -----
wire ones_full = (ships_destroyed[3:0] == 9);

always @(posedge clk)
begin
    if (new_game == 1)
    begin
        score <= 0;
        ships_destroyed <= 0;
    end
    else if (new_level == 1)
        ships_destroyed <= 0;                   // new level: count again from 0
    else if (any_destroyed == 1)
    begin
        // add points (stop at 9999)
        if (c3 == 1)
            score <= 16'h9999;
        else
            score <= {sum3[3:0], d2, d1, d0};

        // count the ship (stop at 99)
        if (ships_destroyed != 8'h99)
        begin
            if (ones_full == 1)
                ships_destroyed <= {ships_destroyed[7:4] + 4'd1, 4'd0};
            else
                ships_destroyed <= ships_destroyed + 1;
        end
    end

    // high score: keep the biggest score seen since power-up
    if (score > high_score)
        high_score <= score;
end

assign target_achieved = (ships_destroyed >= target);

endmodule

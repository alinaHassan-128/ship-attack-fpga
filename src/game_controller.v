`timescale 1ns / 1ps

// Main game FSM: START, COUNTDOWN, PLAYING, LEVEL COMPLETE, WIN and GAME OVER, plus the 60 s timer and level counter.
module game_controller(clk, start_pulse, target_achieved, out_of_ammo,
                       state, playing, new_game, new_level, level, ended_by_ammo,
                       countdown_value, time_tens, time_ones);

parameter one_second = 25000000;    // 1 s at 25 MHz (made small in the testbench)

// state codes
localparam S_START     = 3'd0;
localparam S_COUNTDOWN = 3'd1;
localparam S_PLAYING   = 3'd2;
localparam S_SUCCESS   = 3'd3;
localparam S_GAME_OVER = 3'd4;
localparam S_WIN       = 3'd5;

parameter last_level = 4'd5;        // number of levels

input clk;                  // 25 MHz system clock
input start_pulse;          // one-cycle pulse from the Start button
input target_achieved;      // 1 when this level's target has been reached
input out_of_ammo;          // 1 when every shot has been used
output [2:0] state;         // current FSM state
output playing;             // 1 only in PLAYING (ships move, Fire works)
output new_game;            // one-cycle pulse: new game from level 1
output new_level;           // one-cycle pulse: next level, keep the score
output [3:0] level;         // level 1 - 5
output ended_by_ammo;       // 1 = last round ended because the ammo ran out
output [1:0] countdown_value;   // 3, 2, 1 during COUNTDOWN
output [3:0] time_tens;     // timer tens digit (BCD)
output [3:0] time_ones;     // timer ones digit (BCD)

reg [2:0] state;
reg new_game;
reg new_level;
reg [3:0] level;
reg ended_by_ammo;
reg [1:0] countdown_value;
reg [3:0] time_tens;
reg [3:0] time_ones;
reg [24:0] second_count;    // 25 bits, since 2^25 = 33,554,432 > 25,000,000

initial
begin
    state = S_START;
    new_game = 0;
    new_level = 0;
    level = 1;
    ended_by_ammo = 0;
    countdown_value = 3;
    time_tens = 6;
    time_ones = 0;
    second_count = 0;
end

assign playing = (state == S_PLAYING);

always @(posedge clk)
begin
    new_game <= 0;                              // pulses: 0 unless set below
    new_level <= 0;

    case (state)
        // ---------- waiting for Start ----------
        S_START, S_SUCCESS, S_GAME_OVER, S_WIN:
        begin
            if (start_pulse == 1)
            begin
                state <= S_COUNTDOWN;
                if (state == S_SUCCESS)
                begin                           // level done: go up one level
                    new_level <= 1;
                    level <= level + 1;
                end
                else
                begin                           // new game from level 1
                    new_game <= 1;
                    level <= 1;
                end
                countdown_value <= 3;
                time_tens <= 6;                 // timer shows 60
                time_ones <= 0;
                second_count <= 0;
            end
        end

        // ---------- 3, 2, 1 ----------
        S_COUNTDOWN:
        begin
            if (second_count == one_second - 1)
            begin
                second_count <= 0;
                if (countdown_value == 1)
                    state <= S_PLAYING;         // countdown finished
                else
                    countdown_value <= countdown_value - 1;
            end
            else
                second_count <= second_count + 1;
        end

        // ---------- 60 second round ----------
        S_PLAYING:
        begin
            if (out_of_ammo == 1)
            begin                               // no shots left: round over now
                ended_by_ammo <= 1;
                if (target_achieved == 1)
                    state <= (level == last_level) ? S_WIN : S_SUCCESS;
                else
                    state <= S_GAME_OVER;
            end
            else if (second_count == one_second - 1)
            begin
                second_count <= 0;
                if (time_tens == 0 && time_ones == 1)
                begin                           // last second: time is up
                    time_ones <= 0;
                    ended_by_ammo <= 0;
                    if (target_achieved == 1)
                        state <= (level == last_level) ? S_WIN : S_SUCCESS;
                    else
                        state <= S_GAME_OVER;
                end
                else if (time_ones == 0)
                begin                           // e.g. 50 -> 49
                    time_ones <= 9;
                    time_tens <= time_tens - 1;
                end
                else
                    time_ones <= time_ones - 1;
            end
            else
                second_count <= second_count + 1;
        end

        default:
            state <= S_START;
    endcase
end

endmodule

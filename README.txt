SHIP ATTACK - DLD Spring 2026, Group 5 (T3)
Complete game for the Basys 3: 4 IR sensors + arcade buttons in, VGA game out.
=========================================================================

VERSION 2 - UPGRADES
  - 5 LEVELS: after LEVEL COMPLETE, Start goes to the next level (score kept).
      level 1: goal  8, normal speed,  no lane hops
      level 2: goal 10, 1/8 faster,    hops every 2 s
      level 3: goal 12, 1/4 faster,    hops every 2 s
      level 4: goal 14, 3/8 faster,    hops every 1 s
      level 5: goal 16, twice as fast, hops every 1 s
    Clearing level 5 shows YOU WIN! (state WIN, LED10); Start = new game.
  - AMMO: 40 shots per level. When they run out the round ends at once
    (GAME OVER "OUT OF AMMO", or LEVEL COMPLETE if the goal was reached).
  - RANDOM LANES: 6 lanes. A ship that comes back gets a random FREE lane
    (LFSR random numbers). Ships are given lanes one at a time, so two
    ships can never share a lane (checked on every clock in tb_ship_attack).
  - LANE HOPS (level 2+): every 2 s (1 s from level 4) a random ship may
    slide to a free lane next to it.
  - BONUS SHIP: each second there is a 1 in 8 chance a fast gold ship
    appears. It crosses the screen once and is worth 100 points.
  - SPRITES: ships are small bitmap pictures (sprite_rom, like font_rom),
    mirrored when a ship moves left.
  - DAMAGE: hurt ships turn ORANGE, and RED when one hit is left.
  - EXPLOSIONS: a destroyed ship becomes a white flash, a yellow fireball,
    an expanding shockwave ring with 8 sparks, then grey smoke (0.4 s).
  - ANTI-CAMPING (every level), so parking the crosshair in one spot and
    pressing Fire does not work:
      * a ship never comes back in the lane the crosshair is in
        (unless no other lane is free)
      * if the crosshair has not moved for 2 s, any ship heading towards it
        slides into a free lane next to it (one ship every 0.25 s)
      * ships moving AWAY from the crosshair are left alone
  - CROSSHAIR ACCELERATION: starts slow for fine aiming (67 px/s), speeds up
    after 0.3 s (100 px/s) and 0.9 s (143 px/s) of holding. A tap = 1 pixel.
    Change slow_div / mid_div / fast_div in crosshair_axis.v to tune it.
  - Fire and Start are big arcade buttons on Pmod JC1 / JC7.

FOLDERS
  src/          21 design files (Verilog)
  sim/           8 testbenches (all pass: 185 checks) + tb_screenshots.v
  constraints/   2 .xdc files (made from the lab Basys3 template)
  screenshots/   screens rendered from the simulated VGA output (for the report)
  tools/         make_sprite_rom.py: draws the ships as text and makes sprite_rom.v

WHOLE SYSTEM RUNS ON ONE 25 MHz CLOCK (made by clk_div from 100 MHz).
Only exception: top_input_demo (sensor test) runs straight from 100 MHz.

-------------------------------------------------------------------------
DESIGN FILES (src/)
-------------------------------------------------------------------------
TOP
  top_ship_attack.v    TOP of the full game. Connects everything to the board pins.
  top_input_demo.v     Second top for testing ONLY the sensors on LEDs (Monday).

CLOCK
  clk_div.v            100 MHz -> 25 MHz (same as Lab 10).

INPUT STAGE (proposal Modules 1 and 2)
  input_interface.v    Joins the 5 input parts below.
  debounce.v     x6    2-flip-flop synchronizer + 10 ms debouncer.
  edge_detect.v  x2    One pulse per button press (Fire, Start).
  tick_gen.v           "Move now" enable every 4 ms (250 pixels per second).
  crosshair_axis.v x2  Crosshair X or Y register, stops at screen edges.

GAME LOGIC
  game_core.v          Joins the game parts below. Also: level tables (speed, goal),
                       free-lane picker, one-at-a-time lane grants, lane hops,
                       bonus ship calls, 40-shot BCD ammo counter, HIT/MISS message
                       timer, blink signal.
  game_controller.v    Main FSM: START -> COUNTDOWN -> PLAYING -> SUCCESS / WIN / GAME OVER,
                       60 s timer in BCD, LEVEL counter, ends early when out of ammo
                       (proposal Module 8).
  lfsr.v               16-bit random number generator (shift register + XOR).
  ship_unit.v    x5    One ship: movement + bounce (or escape, bonus ship), lane and
                       y position, lane hop slide, health, destroyed, explosion,
                       waits for a free lane to respawn (proposal Modules 3, 4, 6).
  hit_detect.v         Comparators: is the crosshair on an active ship when Fire is
                       pressed? Uses each ship's real y (proposal Module 5).
  score_keeper.v       Score (+5/+20/+50/+100), ships this level, high score,
                       goal check. All in BCD (proposal Module 7).

VGA OUTPUT (proposal Modules 9 and 10)
  vga_controller.v     640x480 @ 60 Hz timing: hsync, vsync, video_on.
  h_counter.v          Pixel counter 0-799 (same as Lab 10).
  v_counter.v          Line counter 0-524 (same as Lab 10).
  vga_display.v        Colour of every pixel: crosshair, text, countdown, explosions,
                       ship sprites (with damage colours), sea.
  font_rom.v           8x8 character patterns for the on-screen text.
  sprite_rom.v         Ship pictures, 2 bits per pixel (made by tools/make_sprite_rom.py).

BOARD OUTPUT
  seven_seg_display.v  Score on the 7-segment display (SW0 up = high score).

-------------------------------------------------------------------------
TESTBENCHES (sim/)  - every one prints PASS/FAIL and "ALL TESTS PASSED"
-------------------------------------------------------------------------
  tb_input_interface.v   20 checks  sensors, edges, debounce, one pulse per press,
                                    acceleration (slow then fast), 1-pixel tap
  tb_top_input_demo.v    12 checks  sensor-test top through the LEDs
  tb_game_controller.v   29 checks  FSM, countdown, BCD timer, SUCCESS/GAME OVER,
                                    levels, new_level vs new_game, out of ammo,
                                    level 5 cleared -> WIN -> new game
  tb_ship_unit.v         31 checks  movement, edges, health 3-2-1, explosion steps,
                                    waits for a lane, granted lane/direction,
                                    lane hop slide, bonus ship call + escape
  tb_hit_detect.v        18 checks  hits, ship edges, misses, inactive ships,
                                    ships in other lanes, bonus ship priority
  tb_score_keeper.v      20 checks  points, BCD carries, goal, high score,
                                    bonus +100, new level keeps the score
  tb_vga_controller.v     6 checks  800 x 525 timing, sync widths, 640 x 480 visible
  tb_ship_attack.v       49 checks  FULL GAME on the top module: shots, explosion,
                                    free-lane respawn, damage, miss, bonus ship,
                                    anti-camping (respawn avoids the crosshair's
                                    lane, ships dodge a still crosshair),
                                    out of ammo, level 2 (faster, lane hops), and
                                    "two ships never share a lane" on every clock
  tb_screenshots.v        (no checks) renders 7 screens to .ppm image files

-------------------------------------------------------------------------
CONSTRAINTS (constraints/)
-------------------------------------------------------------------------
  basys3_ship_attack.xdc   for top_ship_attack (full game)
  basys3_input_demo.xdc    for top_input_demo (sensor test only)
  Use ONE at a time: the one that matches the top module you build.

PINS
  Right sensor OUT -> JA1   Left  -> JA7   Up -> JB1   Down -> JB7
  Each sensor: VCC to that row's 3.3 V pin, GND to that row's GND pin.
  Fire  = arcade button on JC1   Start = arcade button on JC7
         (each button: one leg to the JC pin, other leg to that JC row's 3.3 V pin;
          the .xdc turns on PULLDOWN, so the pin reads 0 until pressed)
  SW0 = 7-seg score / high score
  LED0-3 hands, LED4-7 ships alive, LED8 level goal reached, LED9 bonus ship, LED10 WIN,
  LED11 START, LED12 COUNTDOWN, LED13 PLAYING, LED14 SUCCESS, LED15 GAME OVER

-------------------------------------------------------------------------
VIVADO STEPS
-------------------------------------------------------------------------
 1. Unzip to a short path without spaces, e.g. C:\shipattack\
 2. Create Project -> RTL Project -> Add Files: all 21 files in src/
    (tick "Copy sources into project").
 3. Add Constraints: constraints/basys3_ship_attack.xdc
 4. Part: Basys3 board, or part xc7a35tcpg236-1.
 5. Add Sources -> simulation sources -> all 9 files in sim/.
 6. Design Sources: top_ship_attack must be bold (Set as Top).
 7. Simulation: in sim_1 right-click a testbench -> Set as Top ->
    Run Behavioral Simulation -> click RUN ALL (default 1 us is too short).
    Read PASS lines / ALL TESTS PASSED in the Tcl Console.
    (tb_screenshots takes a few minutes and writes .ppm pictures instead.)
 8. Generate Bitstream (runs synthesis + implementation). 0 errors expected.
 9. Open Hardware Manager -> Open Target -> Auto Connect -> Program Device.

SENSOR-ONLY TEST (before the full game)
  Set top_input_demo as top, right-click basys3_ship_attack.xdc -> Disable File,
  add/enable basys3_input_demo.xdc, Generate Bitstream, program.
  Then switch back (top_ship_attack + basys3_ship_attack.xdc).

IF VIVADO SHOWS a critical warning about "c1/clk_d_reg/Q" (create_generated_clock),
  delete that one line from basys3_ship_attack.xdc. The game still works; it is
  only the timing check of the 25 MHz clock.

CHANGING THE SHIP PICTURES
  Edit the ASCII art in tools/make_sprite_rom.py ('.' see-through, 1 hull,
  2 superstructure, 3 detail), then run:
      python tools/make_sprite_rom.py src/sprite_rom.v
  Keep each ship the same size, or also change the widths in hit_detect.v,
  ship_unit (ship_width in game_core.v) and vga_display.v.

TUNING (parameters at the top of game_core.v)
  ammo_start 8'h40 (BCD) shots per level, hop_period, bonus_check,
  camp_time (2 s still = camping), dodge_period,
  speed_small / speed_medium / speed_battle / speed_bonus, respawn_delay.

`timescale 1ns / 1ps

// Testbench for input_interface: sensors, debounce, button pulses and crosshair acceleration.
module tb_input_interface();

// inputs to the design (driven by the testbench)
reg clk;
reg ir_right, ir_left, ir_up, ir_down;
reg btn_fire, btn_start;

// outputs from the design (watched by the testbench)
wire [9:0] cross_x, cross_y;
wire fire_pulse, start_pulse;
wire hand_right, hand_left, hand_up, hand_down;

// helpers for checking results
integer fire_count;             // how many fire pulses have happened
integer start_count;            // how many start pulses have happened
integer errors;
integer accel_a, accel_b;                 // how many checks failed
reg [9:0] saved_x, saved_y;     // positions remembered before a test

// design under test, with small parameters for fast simulation
input_interface #(.debounce_max(4), .tick_max(9)) i1(
    .clk(clk),
    .ir_right(ir_right), .ir_left(ir_left), .ir_up(ir_up), .ir_down(ir_down),
    .btn_fire(btn_fire), .btn_start(btn_start),
    .cross_x(cross_x), .cross_y(cross_y),
    .fire_pulse(fire_pulse), .start_pulse(start_pulse),
    .hand_right(hand_right), .hand_left(hand_left), .hand_up(hand_up), .hand_down(hand_down));

// 100 MHz clock: period 10 ns
initial
clk = 1'b0;
always
#5 clk = ~clk;

// count the one-cycle pulses
initial
begin
    fire_count = 0;
    start_count = 0;
end
always @(posedge clk)
begin
    if (fire_pulse == 1)
        fire_count = fire_count + 1;
    if (start_pulse == 1)
        start_count = start_count + 1;
end

// prints PASS or FAIL for one check
task check;
    input condition;
    input [8*48:1] message;
    begin
        if (condition)
            $display("PASS: %0s", message);
        else
        begin
            $display("FAIL: %0s   (x = %0d, y = %0d)", message, cross_x, cross_y);
            errors = errors + 1;
        end
    end
endtask

initial
begin
    $dumpfile("dump.vcd");
    $dumpvars(0, tb_input_interface);
    $monitor("Time = %0t  hands R L U D = %b %b %b %b  fire_pulse = %b  start_pulse = %b",
             $time, hand_right, hand_left, hand_up, hand_down, fire_pulse, start_pulse);

    // ---------- Test 1: power-up, nothing pressed ----------
    errors = 0;
    ir_right = 1'b1; ir_left = 1'b1; ir_up = 1'b1; ir_down = 1'b1;    // no hands
    btn_fire = 1'b0; btn_start = 1'b0;                                 // no buttons
    #200;
    check(cross_x == 320 && cross_y == 240, "1. starts at centre (320, 240)");
    check(hand_right == 0 && hand_left == 0 && hand_up == 0 && hand_down == 0, "1. no hands detected");

    // ---------- Test 2: each sensor moves the crosshair ----------
    saved_x = cross_x;
    ir_right = 1'b0;            // hand over Right sensor
    #2000 ir_right = 1'b1;      // hold 2 us, then remove
    #200;
    check(cross_x > saved_x, "2. Right sensor moves X right");

    saved_x = cross_x;
    #1000;
    check(cross_x == saved_x, "2. X stays still with no hand");

    saved_x = cross_x;
    ir_left = 1'b0;
    #2000 ir_left = 1'b1;
    #200;
    check(cross_x < saved_x, "2. Left sensor moves X left");

    saved_y = cross_y;
    ir_up = 1'b0;
    #2000 ir_up = 1'b1;
    #200;
    check(cross_y < saved_y, "2. Up sensor moves Y up (Y gets smaller)");

    saved_y = cross_y;
    ir_down = 1'b0;
    #2000 ir_down = 1'b1;
    #200;
    check(cross_y > saved_y, "2. Down sensor moves Y down (Y gets bigger)");

    // ---------- Test 3: two hands = diagonal ----------
    saved_x = cross_x; saved_y = cross_y;
    ir_right = 1'b0; ir_up = 1'b0;
    #2000 ir_right = 1'b1; ir_up = 1'b1;
    #200;
    check(cross_x > saved_x && cross_y < saved_y, "3. Right + Up moves diagonally");

    // ---------- Test 4: Left + Right cancel ----------
    ir_right = 1'b0; ir_left = 1'b0;
    #200 saved_x = cross_x;     // wait until both are debounced
    #2000;
    check(cross_x == saved_x, "4. Left + Right together: X does not move");
    ir_right = 1'b1; ir_left = 1'b1;
    #200;

    // ---------- Test 5: screen edges ----------
    // (the crosshair starts slow and speeds up, so allow ~6000 ticks)
    ir_left = 1'b0;  #600000 ir_left = 1'b1;   #200;   // long enough to reach 0
    check(cross_x == 0,   "5. X stops at left edge (0)");
    ir_right = 1'b0; #600000 ir_right = 1'b1;  #200;   // long enough to reach 639
    check(cross_x == 639, "5. X stops at right edge (639)");
    ir_up = 1'b0;    #600000 ir_up = 1'b1;     #200;   // long enough to reach 0
    check(cross_y == 0,   "5. Y stops at top edge (0)");
    ir_down = 1'b0;  #600000 ir_down = 1'b1;   #200;   // long enough to reach 479
    check(cross_y == 479, "5. Y stops at bottom edge (479)");

    // ---------- Test 5b: acceleration (slow at first, faster when held) ----------
    // 1 tick = 10 cycles = 100 ns here. First 300 ticks: 1 px / 15 ticks.
    ir_up = 1'b0;                                   // start from the bottom, move up
    #100 saved_y = cross_y;                         // (debounce done)
    #20000;                                         // 200 ticks held
    accel_a = saved_y - cross_y;                    // pixels moved early on
    #80000;                                         // now held 1000 ticks: full speed
    saved_y = cross_y;
    #20000;                                         // another 200 ticks
    accel_b = saved_y - cross_y;                    // pixels moved at full speed
    ir_up = 1'b1; #200;
    check(accel_a >= 12 && accel_a <= 15, "5b. held 200 ticks: slow, 1 px / 15 ticks");
    check(accel_b >= 27 && accel_b <= 30, "5b. held 1000 ticks: fast, 1 px / 7 ticks");
    saved_y = cross_y;
    ir_up = 1'b0; #300 ir_up = 1'b1; #300;          // a quick tap
    check(saved_y - cross_y == 1, "5b. a quick tap moves exactly 1 pixel");

    // ---------- Test 6: sensor glitch shorter than debounce time ----------
    ir_left = 1'b1; #500;
    saved_x = cross_x;
    ir_left = 1'b0; #30 ir_left = 1'b1;       // 30 ns flicker
    #1000;
    check(cross_x == saved_x && hand_left == 0, "6. short sensor glitch is ignored");

    // ---------- Test 7: Fire held down = one pulse ----------
    fire_count = 0;
    btn_fire = 1'b1;            // press and hold
    #3000 btn_fire = 1'b0;      // release after 3 us
    #300;
    check(fire_count == 1, "7. Fire held down gives exactly 1 pulse");

    // ---------- Test 8: bouncing Fire button = one pulse ----------
    fire_count = 0;
    btn_fire = 1'b1; #10 btn_fire = 1'b0; #10 btn_fire = 1'b1; #20 btn_fire = 1'b0;
    #10 btn_fire = 1'b1;        // bounces for 50 ns, then stays pressed
    #1000 btn_fire = 1'b0;
    #10 btn_fire = 1'b1; #10 btn_fire = 1'b0;   // bounce on release too
    #300;
    check(fire_count == 1, "8. bouncing Fire gives exactly 1 pulse");

    // ---------- Test 9: Start button ----------
    start_count = 0;
    btn_start = 1'b1;
    #1000 btn_start = 1'b0;
    #300;
    check(start_count == 1, "9. Start gives exactly 1 pulse");

    // ---------- Summary ----------
    if (errors == 0)
        $display("ALL TESTS PASSED");
    else
        $display("%0d TEST(S) FAILED", errors);
    #100 $finish;
end

endmodule

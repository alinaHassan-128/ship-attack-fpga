`timescale 1ns / 1ps

// Testbench for top_input_demo: sensors and buttons through the LEDs.
module tb_top_input_demo();

reg CLK100MHZ;
reg ir_right, ir_left, ir_up, ir_down;
reg btn_fire, btn_start;
reg [0:0] sw;
wire [15:0] LED;

integer errors;
reg [9:0] saved_pos;
reg saved_led;

top_input_demo t1(.CLK100MHZ(CLK100MHZ), .ir_right(ir_right), .ir_left(ir_left),
                  .ir_up(ir_up), .ir_down(ir_down), .btn_fire(btn_fire),
                  .btn_start(btn_start), .sw(sw), .LED(LED));

// shrink the timings inside the input stage (simulation only)
defparam t1.i1.debounce_max = 4;    // instead of 10 ms
defparam t1.i1.tick_max = 9;        // instead of 4 ms

// 100 MHz clock
initial
CLK100MHZ = 1'b0;
always
#5 CLK100MHZ = ~CLK100MHZ;

task check;
    input condition;
    input [8*48:1] message;
    begin
        if (condition)
            $display("PASS: %0s", message);
        else
        begin
            $display("FAIL: %0s   (LED = %b)", message, LED);
            errors = errors + 1;
        end
    end
endtask

initial
begin
    $dumpfile("dump.vcd");
    $dumpvars(0, tb_top_input_demo);
    $monitor("Time = %0t  SW0 = %b  LED[15:6] = %0d  LED[5:0] = %b", $time, sw[0], LED[15:6], LED[5:0]);

    errors = 0;
    ir_right = 1'b1; ir_left = 1'b1; ir_up = 1'b1; ir_down = 1'b1;     // no hands
    btn_fire = 1'b0; btn_start = 1'b0;
    sw[0] = 1'b0;                                                       // show X
    #200;

    // power-up
    check(LED[3:0] == 4'b0000, "LED0-3 off with no hands");
    check(LED[15:6] == 320,    "SW0 = 0: LEDs show X = 320");
    sw[0] = 1'b1; #20;
    check(LED[15:6] == 240,    "SW0 = 1: LEDs show Y = 240");
    sw[0] = 1'b0; #20;

    // each sensor lights its own LED
    ir_right = 1'b0; #200; check(LED[3:0] == 4'b0001, "Right hand lights LED0 only"); ir_right = 1'b1; #200;
    ir_left  = 1'b0; #200; check(LED[3:0] == 4'b0010, "Left hand lights LED1 only");  ir_left  = 1'b1; #200;
    ir_up    = 1'b0; #200; check(LED[3:0] == 4'b0100, "Up hand lights LED2 only");    ir_up    = 1'b1; #200;
    ir_down  = 1'b0; #200; check(LED[3:0] == 4'b1000, "Down hand lights LED3 only");  ir_down  = 1'b1; #200;

    // position LEDs change while a hand is held
    saved_pos = LED[15:6];
    ir_right = 1'b0; #2000 ir_right = 1'b1; #200;
    check(LED[15:6] > saved_pos, "Right hand: X on LEDs goes up");

    sw[0] = 1'b1; #20;
    saved_pos = LED[15:6];
    ir_up = 1'b0; #2000 ir_up = 1'b1; #200;
    check(LED[15:6] < saved_pos, "Up hand: Y on LEDs goes down");
    sw[0] = 1'b0; #20;

    // Fire: one press = LED4 changes exactly once
    saved_led = LED[4];
    btn_fire = 1'b1; #3000 btn_fire = 1'b0; #300;
    check(LED[4] == ~saved_led, "Fire press toggles LED4 once");
    btn_fire = 1'b1; #3000 btn_fire = 1'b0; #300;
    check(LED[4] == saved_led,  "second Fire press toggles LED4 back");

    // Start: one press = LED5 changes exactly once
    saved_led = LED[5];
    btn_start = 1'b1; #3000 btn_start = 1'b0; #300;
    check(LED[5] == ~saved_led, "Start press toggles LED5 once");

    if (errors == 0)
        $display("ALL TESTS PASSED");
    else
        $display("%0d TEST(S) FAILED", errors);
    #100 $finish;
end

endmodule

`timescale 1ns / 1ps

// Testbench for hit_detect: hits, misses, ship edges and the bonus ship.
module tb_hit_detect();

reg [9:0] cross_x, cross_y;
reg fire_pulse, playing;
reg [9:0] ship0_x, ship1_x, ship2_x, ship3_x, ship4_x;
reg [9:0] ship0_y, ship1_y, ship2_y, ship3_y, ship4_y;
reg [4:0] ship_active;
wire [4:0] hit;
wire hit_any, miss;

integer errors;

hit_detect h1(.cross_x(cross_x), .cross_y(cross_y), .fire_pulse(fire_pulse), .playing(playing),
              .ship_x_all({ship4_x, ship3_x, ship2_x, ship1_x, ship0_x}),
              .ship_y_all({ship4_y, ship3_y, ship2_y, ship1_y, ship0_y}),
              .ship_active(ship_active), .hit(hit), .hit_any(hit_any), .miss(miss));

task check;
    input condition;
    input [8*50:1] message;
    begin
        if (condition)
            $display("PASS: %0s", message);
        else
        begin
            $display("FAIL: %0s   (x = %0d, y = %0d, hit = %b, miss = %b)",
                     message, cross_x, cross_y, hit, miss);
            errors = errors + 1;
        end
    end
endtask

// aim at (x, y) and look at the result
task aim;
    input [9:0] x, y;
    begin
        cross_x = x; cross_y = y;
        #10;
    end
endtask

initial
begin
    $dumpfile("dump.vcd");
    $dumpvars(0, tb_hit_detect);
    $monitor("Time = %0t  cross = (%0d, %0d)  fire = %b  hit = %b  miss = %b",
             $time, cross_x, cross_y, fire_pulse, hit, miss);
    errors = 0;
    ship0_x = 100; ship1_x = 300; ship2_x = 200; ship3_x = 400; ship4_x = 0;
    ship0_y = 110; ship1_y = 190; ship2_y = 270; ship3_y = 350; ship4_y = 80;
    ship_active = 5'b01111;                 // bonus ship not on screen yet
    playing = 1'b1;
    fire_pulse = 1'b1;

    aim(120, 118); check(hit == 5'b00001 && hit_any == 1 && miss == 0, "1. middle of small ship 0 -> hit 0001");
    aim(330, 200); check(hit == 5'b00010, "1. middle of medium ship 1 -> hit 0010");
    aim(220, 278); check(hit == 5'b00100, "1. middle of small ship 2 -> hit 0100");
    aim(450, 360); check(hit == 5'b01000, "1. middle of battleship 3 -> hit 1000");

    aim(100, 110); check(hit == 5'b00001, "2. top-left corner of ship 0 is a hit");
    aim(139, 125); check(hit == 5'b00001, "2. bottom-right corner of ship 0 is a hit");
    aim(140, 118); check(hit == 5'b00000 && miss == 1, "2. one pixel right of ship 0 -> miss");
    aim(120, 126); check(hit == 5'b00000 && miss == 1, "2. one pixel below ship 0 -> miss");
    aim(99, 118);  check(miss == 1, "2. one pixel left of ship 0 -> miss");

    aim(320, 150); check(hit == 5'b00000 && miss == 1, "3. between lanes -> miss");

    ship_active = 5'b01101;
    aim(330, 200); check(hit == 5'b00000 && miss == 1, "4. inactive (destroyed) ship cannot be hit");
    ship_active = 5'b01111;

    playing = 1'b0;
    aim(120, 118); check(hit == 5'b00000 && miss == 0, "5. not playing -> no hit, no miss");
    playing = 1'b1;

    fire_pulse = 1'b0;
    aim(120, 118); check(hit == 5'b00000 && miss == 0, "6. no Fire -> no hit, no miss");
    fire_pulse = 1'b1;

    // ---------- upgrades: ships in any lane, bonus ship ----------
    ship0_y = 200;                          // ship 0 moved to another lane
    aim(120, 118); check(miss == 1, "7. old lane is empty after the ship moved");
    aim(120, 208); check(hit == 5'b00001, "7. ship 0 is hit in its new lane");

    ship_active = 5'b11111; ship4_x = 500;  // bonus ship (48 x 16) at (500, 80)
    aim(520, 88);  check(hit == 5'b10000, "8. bonus ship hit -> 10000");
    aim(548, 88);  check(miss == 1, "8. one pixel right of the bonus ship -> miss");
    ship4_x = 100; ship4_y = 200;           // bonus ship sliding over ship 0
    aim(120, 208); check(hit == 5'b10000, "9. overlap: only the bonus ship is hit");

    if (errors == 0)
        $display("ALL TESTS PASSED");
    else
        $display("%0d TEST(S) FAILED", errors);
    #10 $finish;
end

endmodule

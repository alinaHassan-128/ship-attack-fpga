`timescale 1ns / 1ps

// Testbench for vga_controller: 640 x 480 timing and sync pulses.
module tb_vga_controller();

reg clk;
wire [9:0] h_count, v_count;
wire hsync, vsync, video_on;

integer errors;
integer clocks_per_line, hsync_low, visible_pixels;
integer lines_per_frame, vsync_low_lines, visible_lines;
integer line_has_video;

vga_controller v1(.clk(clk), .h_count(h_count), .v_count(v_count),
                  .hsync(hsync), .vsync(vsync), .video_on(video_on));

initial
clk = 1'b0;
always
#20 clk = ~clk;                  // 25 MHz

task check;
    input condition;
    input [8*50:1] message;
    begin
        if (condition)
            $display("PASS: %0s", message);
        else
        begin
            $display("FAIL: %0s", message);
            errors = errors + 1;
        end
    end
endtask

initial
begin
    $dumpfile("dump.vcd");
    $dumpvars(0, tb_vga_controller);
    errors = 0;

    // ---------- one line (line 0) ----------
    @(negedge clk);
    while (!(h_count == 0 && v_count == 0))
        @(negedge clk);
    clocks_per_line = 0; hsync_low = 0; visible_pixels = 0;
    repeat (800)
    begin
        clocks_per_line = clocks_per_line + 1;
        if (hsync == 0) hsync_low = hsync_low + 1;
        if (video_on == 1) visible_pixels = visible_pixels + 1;
        @(negedge clk);
    end
    $display("one line: %0d clocks, hsync low %0d, visible %0d", clocks_per_line, hsync_low, visible_pixels);
    check(clocks_per_line == 800 && h_count == 0, "1. a line is 800 clocks");
    check(hsync_low == 96, "2. hsync is low for 96 clocks");
    check(visible_pixels == 640, "3. 640 visible pixels per line");

    // ---------- one whole frame ----------
    while (!(h_count == 0 && v_count == 0))
        @(negedge clk);
    lines_per_frame = 0; vsync_low_lines = 0; visible_lines = 0;
    repeat (525)
    begin
        lines_per_frame = lines_per_frame + 1;
        if (vsync == 0) vsync_low_lines = vsync_low_lines + 1;
        line_has_video = 0;
        repeat (800)
        begin
            if (video_on == 1) line_has_video = 1;
            @(negedge clk);
        end
        if (line_has_video == 1) visible_lines = visible_lines + 1;
    end
    $display("one frame: %0d lines, vsync low %0d lines, visible %0d lines", lines_per_frame, vsync_low_lines, visible_lines);
    check(lines_per_frame == 525 && v_count == 0 && h_count == 0, "4. a frame is 525 lines (60 Hz)");
    check(vsync_low_lines == 2, "5. vsync is low for 2 lines");
    check(visible_lines == 480, "6. 480 visible lines");

    if (errors == 0)
        $display("ALL TESTS PASSED");
    else
        $display("%0d TEST(S) FAILED", errors);
    $finish;
end

endmodule

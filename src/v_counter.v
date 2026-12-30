`timescale 1ns / 1ps

// Vertical line counter for 640 x 480 VGA.
module v_counter(clk, enable_v, v_count);

input clk;                  // 25 MHz pixel clock
input enable_v;             // trig_v from h_counter
output [9:0] v_count;       // current line, 0 to 524

reg [9:0] v_count;

initial v_count = 0;

always @(posedge clk)
begin
    if (enable_v == 1)
    begin
        if (v_count == 524)
            v_count <= 0;
        else
            v_count <= v_count + 1;
    end
end

endmodule

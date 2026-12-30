`timescale 1ns / 1ps

// Horizontal pixel counter for 640 x 480 VGA.
module h_counter(clk, h_count, trig_v);

input clk;                  // 25 MHz pixel clock
output [9:0] h_count;       // current pixel column, 0 to 799
output trig_v;              // 1 on the last pixel of every line

reg [9:0] h_count;

initial h_count = 0;

always @(posedge clk)
begin
    if (h_count == 799)
        h_count <= 0;
    else
        h_count <= h_count + 1;
end

assign trig_v = (h_count == 799);

endmodule

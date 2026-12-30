`timescale 1ns / 1ps

// Shows a 4-digit BCD number on the 7-segment display.
module seven_seg_display(clk, value, seg, an);

input clk;                  // 25 MHz system clock
input [15:0] value;         // 4 BCD digits {thousands, hundreds, tens, ones}
output [6:0] seg;           // seg[0] = a ... seg[6] = g (0 = segment on)
output [3:0] an;            // digit enables, an[0] = rightmost (0 = digit on)

reg [6:0] seg;
reg [3:0] an;
reg [17:0] refresh_count;   // top 2 bits choose the digit
reg [3:0] digit;            // BCD value of the digit being shown

initial refresh_count = 0;

// refresh counter: each digit is shown for 2^16 cycles (about 2.6 ms)
always @(posedge clk)
begin
    refresh_count <= refresh_count + 1;
end

// choose which digit is on and its value (4:1 mux)
always @(*)
begin
    case (refresh_count[17:16])
        2'b00: begin an = 4'b1110; digit = value[3:0];   end   // ones
        2'b01: begin an = 4'b1101; digit = value[7:4];   end   // tens
        2'b10: begin an = 4'b1011; digit = value[11:8];  end   // hundreds
        default: begin an = 4'b0111; digit = value[15:12]; end // thousands
    endcase
end

// BCD to seven-segment decoder (active-low: 0 lights the segment)
//                 gfedcba
always @(*)
begin
    case (digit)
        4'd0: seg = 7'b1000000;
        4'd1: seg = 7'b1111001;
        4'd2: seg = 7'b0100100;
        4'd3: seg = 7'b0110000;
        4'd4: seg = 7'b0011001;
        4'd5: seg = 7'b0010010;
        4'd6: seg = 7'b0000010;
        4'd7: seg = 7'b1111000;
        4'd8: seg = 7'b0000000;
        4'd9: seg = 7'b0010000;
        default: seg = 7'b1111111;      // blank
    endcase
end

endmodule

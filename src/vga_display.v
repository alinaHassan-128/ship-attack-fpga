`timescale 1ns / 1ps

// VGA display: picks the colour of each pixel (crosshair, text, ships, explosions, sea).
module vga_display(h_count, v_count, video_on, cross_x, cross_y,
                   state, countdown_value, time_tens, time_ones, level, target, ammo, ended_by_ammo,
                   ship_x_all, ship_y_all, ship_dir, ship_active, health_all, boom, boom_age_all,
                   score, high_score, ships_destroyed, target_achieved, last_event, blink,
                   red, green, blue);

// state codes (same as game_controller)
localparam S_START     = 3'd0;
localparam S_COUNTDOWN = 3'd1;
localparam S_PLAYING   = 3'd2;
localparam S_SUCCESS   = 3'd3;
localparam S_GAME_OVER = 3'd4;
localparam S_WIN       = 3'd5;

input [9:0] h_count, v_count;           // current pixel from vga_controller
input video_on;                         // 1 = visible area
input [9:0] cross_x, cross_y;           // crosshair
input [2:0] state;
input [1:0] countdown_value;
input [3:0] time_tens, time_ones;       // BCD timer
input [3:0] level;                      // level 1-5
input [7:0] target;                     // BCD ships needed this level
input [7:0] ammo;                       // BCD shots left
input ended_by_ammo;                    // the last round ended with no ammo
input [49:0] ship_x_all, ship_y_all;    // 5 ships x 10 bits
input [4:0] ship_dir, ship_active, boom;
input [9:0] health_all;                 // 5 ships x 2 bits
input [14:0] boom_age_all;              // 5 ships x 3 bits
input [15:0] score, high_score;         // BCD
input [7:0] ships_destroyed;            // BCD
input target_achieved;
input [2:0] last_event;                 // 0 none, 1 HIT, 2 DESTROYED, 3 MISS, 4 BONUS +100, 5 BONUS SHIP
input blink;                            // slow 0/1 for flashing
output [3:0] red, green, blue;          // 4 bits per colour on the Basys 3

reg [3:0] red, green, blue;

// ------------------------------------------------------------------
// helper functions
// ------------------------------------------------------------------
// BCD digit -> ASCII character ('0' is 8'h30)
function [7:0] dig;
    input [3:0] d;
    begin
        dig = 8'h30 + {4'b0000, d};
    end
endfunction

// ASCII character -> font_rom character code
function [5:0] ascii_code;
    input [7:0] a;
    begin
        if (a >= "0" && a <= "9")
            ascii_code = a - "0";
        else if (a >= "A" && a <= "Z")
            ascii_code = a - "A" + 10;
        else if (a == "/")
            ascii_code = 37;
        else if (a == ":")
            ascii_code = 38;
        else if (a == "-")
            ascii_code = 39;
        else if (a == "!")
            ascii_code = 40;
        else if (a == "+")
            ascii_code = 41;
        else
            ascii_code = 36;            // space
    end
endfunction

// ship palette: sprite type, colour number, damage (0 ok, 1 hurt, 2 last hit left)
function [11:0] palette;
    input [1:0] t;
    input [1:0] p;
    input [1:0] dmg;
    input bl;
    begin
        if (dmg == 2)                                   // one hit left: red
            palette = (p == 1) ? 12'hE22 : (p == 2) ? 12'hFAA : 12'h600;
        else if (dmg == 1)                              // damaged: orange
            palette = (p == 1) ? 12'hF70 : (p == 2) ? 12'hFC8 : 12'h730;
        else
            case (t)
                2'd0:    palette = (p == 1) ? 12'h3CA : (p == 2) ? 12'hDFF : 12'h155;   // small: teal
                2'd1:    palette = (p == 1) ? 12'h8D4 : (p == 2) ? 12'hEFD : 12'h352;   // medium: green
                2'd2:    palette = (p == 1) ? 12'h99C : (p == 2) ? 12'hEEF : 12'h446;   // battleship: steel
                default: palette = (p == 1) ? (bl ? 12'hFD2 : 12'hFA0)                 // bonus: flashing gold
                                 : (p == 2) ? (bl ? 12'hFFF : 12'hFF8) : 12'h840;
            endcase
    end
endfunction

// ------------------------------------------------------------------
// 11-bit copies so additions cannot overflow
// ------------------------------------------------------------------
wire [10:0] h  = {1'b0, h_count};
wire [10:0] v  = {1'b0, v_count};
wire [10:0] cx = {1'b0, cross_x};
wire [10:0] cy = {1'b0, cross_y};

// ------------------------------------------------------------------
// 1. crosshair: 4 arms (2 pixels thick) with a gap, plus a small square
// ------------------------------------------------------------------
wire arm_h = (v >= cy) && (v <= cy + 1) &&
             (((h + 12 >= cx) && (h + 4 <= cx)) || ((h >= cx + 4) && (h <= cx + 12)));
wire arm_v = (h >= cx) && (h <= cx + 1) &&
             (((v + 12 >= cy) && (v + 4 <= cy)) || ((v >= cy + 4) && (v <= cy + 12)));
wire box   = ((h + 7 == cx || h == cx + 8) && (v + 7 >= cy) && (v <= cy + 8)) ||
             ((v + 7 == cy || v == cy + 8) && (h + 7 >= cx) && (h <= cx + 8));
wire cross_on = arm_h || arm_v || box;

// ------------------------------------------------------------------
// 2. text
// ------------------------------------------------------------------
wire [5:0] col = h_count[9:4];          // 0 - 39  (16 pixels per column)
wire [4:0] row = v_count[8:4];          // 0 - 29  (16 pixels per row)
wire [2:0] font_x = h_count[3:1];       // pixel inside the character
wire [2:0] font_y = v_count[3:1];
wire [3:0] next_level = level + 4'd1;
wire ammo_low = (ammo[7:4] == 0) && (ammo[3:0] <= 5);

reg [319:0] line;                       // the 40 characters of this row
always @(*)
begin
    if (row == 1)
        line = {" LEVEL ", dig(level), "  TIME ", dig(time_tens), dig(time_ones),
                "  SCORE ", dig(score[15:12]), dig(score[11:8]), dig(score[7:4]), dig(score[3:0]),
                "  HI ", dig(high_score[15:12]), dig(high_score[11:8]), dig(high_score[7:4]), dig(high_score[3:0]), "  "};
    else if (row == 2 && (state == S_PLAYING || state == S_COUNTDOWN))
    begin
        case (last_event)
            3'd1:    line[319:224] = "  HIT!      ";
            3'd2:    line[319:224] = "  DESTROYED!";
            3'd3:    line[319:224] = "  MISS      ";
            3'd4:    line[319:224] = " BONUS +100!";
            3'd5:    line[319:224] = "BONUS SHIP! ";
            default: line[319:224] = "            ";
        endcase
        line[223:0] = {" SHIPS ", dig(ships_destroyed[7:4]), dig(ships_destroyed[3:0]), "/", dig(target[7:4]), dig(target[3:0]),
                       "  AMMO ", dig(ammo[7:4]), dig(ammo[3:0]), "       "};
    end
    else
    begin
        case (state)
            S_START:
                case (row)
                    5'd8:  line = "              SHIP ATTACK               ";
                    5'd11: line = "          PRESS START TO PLAY           ";
                    5'd13: line = "   60 SECONDS AND 40 SHOTS PER LEVEL    ";
                    5'd15: line = " SMALL 5 MEDIUM 20 BATTLE 50 BONUS 100  ";
                    5'd17: line = "   HURT SHIPS TURN ORANGE THEN RED      ";
                    5'd19: line = "  5 LEVELS - GOAL 8 10 12 14 16 SHIPS   ";
                    5'd21: line = "  AIM: HANDS OVER SENSORS   FIRE: RED   ";
                    default: line = "                                        ";
                endcase
            S_COUNTDOWN:
                case (row)
                    5'd9:  line = {"          LEVEL ", dig(level), " - GET READY           "};
                    5'd11: line = {"        GOAL ", dig(target[7:4]), dig(target[3:0]), " SHIPS   AMMO ", dig(ammo[7:4]), dig(ammo[3:0]), "         "};
                    default: line = "                                        ";
                endcase
            S_SUCCESS:
                case (row)
                    5'd8:  line = {"           LEVEL ", dig(level), " COMPLETE!            "};
                    5'd11: line = {"            TOTAL SCORE ", dig(score[15:12]), dig(score[11:8]), dig(score[7:4]), dig(score[3:0]), "            "};
                    5'd13: line = {"           SHIPS DESTROYED ", dig(ships_destroyed[7:4]), dig(ships_destroyed[3:0]), "           "};
                    5'd15: line = {"            HIGH SCORE ", dig(high_score[15:12]), dig(high_score[11:8]), dig(high_score[7:4]), dig(high_score[3:0]), "             "};
                    5'd18: line = {"      PRESS START FOR LEVEL ", dig(next_level), "           "};
                    default: line = "                                        ";
                endcase
            S_WIN:
                case (row)
                    5'd8:  line = "               YOU WIN!                 ";
                    5'd9:  line = "         ALL 5 LEVELS CLEARED           ";
                    5'd11: line = {"            FINAL SCORE ", dig(score[15:12]), dig(score[11:8]), dig(score[7:4]), dig(score[3:0]), "            "};
                    5'd15: line = {"            HIGH SCORE ", dig(high_score[15:12]), dig(high_score[11:8]), dig(high_score[7:4]), dig(high_score[3:0]), "             "};
                    5'd18: line = "       PRESS START TO PLAY AGAIN        ";
                    default: line = "                                        ";
                endcase
            S_GAME_OVER:
                case (row)
                    5'd8:  line = "               GAME OVER                ";
                    5'd9:  line = ended_by_ammo ? "              OUT OF AMMO               "
                                                : "                TIME UP                 ";
                    5'd11: line = {"            FINAL SCORE ", dig(score[15:12]), dig(score[11:8]), dig(score[7:4]), dig(score[3:0]), "            "};
                    5'd13: line = {"            REACHED LEVEL ", dig(level), "             "};
                    5'd15: line = {"            HIGH SCORE ", dig(high_score[15:12]), dig(high_score[11:8]), dig(high_score[7:4]), dig(high_score[3:0]), "             "};
                    5'd18: line = "       PRESS START TO PLAY AGAIN        ";
                    default: line = "                                        ";
                endcase
            default:
                line = "                                        ";
        endcase
    end
end

wire [7:0] char_ascii = line[8 * (39 - col) +: 8];      // character under this pixel
wire [5:0] char_code  = ascii_code(char_ascii);
wire [7:0] font_row;

font_rom f1(.char_code(char_code), .row(font_y), .pixels(font_row));

wire text_on = (row <= 29) && (char_code != 36) && font_row[7 - font_x];

// text colour depends on where it is
reg [11:0] text_color;
always @(*)
begin
    if (row == 1 && col < 8)
        text_color = 12'hFD4;                   // LEVEL: yellow
    else if (row == 2 && col < 12)
    begin
        case (last_event)
            3'd2:    text_color = 12'h6F6;      // DESTROYED: green
            3'd3:    text_color = 12'hF55;      // MISS: red
            3'd4:    text_color = blink ? 12'hFFF : 12'hFD2;   // BONUS +100: flashing
            3'd5:    text_color = 12'hFD2;      // BONUS SHIP: gold
            default: text_color = 12'hFD4;      // HIT: yellow
        endcase
    end
    else if (row == 2 && col < 24)
        text_color = target_achieved ? 12'h6F6 : 12'hFFF;   // ship count: green when done
    else if (row == 2)
        text_color = ammo_low ? 12'hF55 : 12'hFFF;          // ammo: red when 5 or less
    else if (row == 8 && state == S_START)
        text_color = 12'hFD4;                   // title: yellow
    else if (row == 8 && state == S_SUCCESS)
        text_color = 12'h6F6;                   // LEVEL COMPLETE: green
    else if ((row == 8 || row == 9) && state == S_WIN)
        text_color = blink ? 12'hFD4 : 12'h6F6;     // YOU WIN: flashing
    else if (row == 8 && state == S_GAME_OVER)
        text_color = 12'hF55;                   // GAME OVER: red
    else if (row == 9 && state == S_GAME_OVER)
        text_color = 12'hF92;                   // reason: orange
    else if (row == 17 && state == S_START)
        text_color = 12'hF92;                   // damage hint: orange
    else
        text_color = 12'hFFF;                   // everything else: white
end

// ------------------------------------------------------------------
// 3. big countdown digit: 64 x 64 pixels (each font pixel = 8 x 8)
// ------------------------------------------------------------------
wire in_big = (h >= 288) && (h < 352) && (v >= 208) && (v < 272);
wire [9:0] big_dx = h_count - 10'd288;
wire [9:0] big_dy = v_count - 10'd208;
wire [7:0] big_row;

font_rom f2(.char_code({4'b0000, countdown_value}), .row(big_dy[5:3]), .pixels(big_row));

wire big_on = (state == S_COUNTDOWN) && in_big && big_row[7 - big_dx[5:3]];

// ------------------------------------------------------------------
// 4 + 5. ships (sprites) and explosions, one block per ship slot
// ------------------------------------------------------------------
wire ships_visible = (state == S_COUNTDOWN) || (state == S_PLAYING);
wire [4:0] ship_on, boom_on;
wire [59:0] ship_color_all, boom_color_all;     // 5 x 12-bit colours

genvar i;
generate
    for (i = 0; i < 5; i = i + 1)
    begin : slot
        // slot 0 small, 1 medium, 2 small, 3 battleship, 4 bonus
        localparam [1:0] T    = (i == 1) ? 2'd1 : (i == 3) ? 2'd2 : (i == 4) ? 2'd3 : 2'd0;
        localparam [6:0] SW   = (T == 0) ? 7'd20 : (T == 1) ? 7'd32 : (T == 2) ? 7'd48 : 7'd24;  // sprite width
        localparam [4:0] SH   = (T == 0) ? 5'd8  : (T == 1) ? 5'd10 : (T == 2) ? 5'd12 : 5'd8;   // sprite height
        localparam [1:0] MAXH = (T == 1) ? 2'd2 : (T == 2) ? 2'd3 : 2'd1;                        // full health

        wire [10:0] x = {1'b0, ship_x_all[10*i +: 10]};
        wire [10:0] y = {1'b0, ship_y_all[10*i +: 10]};

        // ----- sprite -----
        wire in_box = ship_active[i] && (h >= x) && (h < x + 2 * SW) && (v >= y) && (v < y + 2 * SH);
        wire [10:0] dx = h - x;
        wire [10:0] dy = v - y;
        wire [5:0] scol = dx[6:1];                                  // 2 x 2 screen pixels per sprite pixel
        wire [5:0] spr_col = ship_dir[i] ? scol : (SW - 1 - scol);  // mirror when going left
        wire [3:0] spr_row = dy[4:1];
        wire [1:0] pix;

        sprite_rom rom(.sprite_type(T), .row(spr_row), .col(spr_col), .pixel(pix));

        wire [1:0] hp  = health_all[2*i +: 2];
        wire [1:0] dmg = (hp == MAXH) ? 2'd0 : (hp == 1) ? 2'd2 : 2'd1;
        assign ship_on[i] = in_box && (pix != 2'b00);
        assign ship_color_all[12*i +: 12] = palette(T, pix, dmg, blink);

        // ----- explosion: round fireball + shockwave ring + 8 sparks -----
        // (circle test: dx*dx + dy*dy < r*r, using small multipliers)
        wire [10:0] ex  = x + SW;                                   // centre x (width = 2 SW)
        wire [10:0] ey  = y + SH;                                   // centre y
        wire [10:0] adx = (h >= ex) ? (h - ex) : (ex - h);          // |dx|
        wire [10:0] ady = (v >= ey) ? (v - ey) : (ey - v);          // |dy|
        wire near = (adx < 64) && (ady < 64);                       // only look close to the ship
        wire [12:0] d2 = adx[5:0] * adx[5:0] + ady[5:0] * ady[5:0];
        wire [2:0] age = boom_age_all[3*i +: 3];
        wire [5:0] r      = 6'd8 + {1'b0, age, 2'b00};              // ring radius 8, 12 ... 36
        wire [5:0] r_in   = r - 6'd5;                               // inside edge of the ring
        wire [5:0] r_core = (age <= 3) ? (r - 6'd6) : (age <= 5) ? {1'b0, r[5:1]} - 6'd6 : 6'd0;
        wire in_ring  = (d2 < r * r) && (d2 >= r_in * r_in);
        wire in_ball  = (d2 < r_in * r_in) && (age <= 3);           // solid fireball while young
        wire in_core  = (d2 < r_core * r_core);
        // sparks: small squares at distance r + 6, every 45 degrees (0.7 = 181/256)
        wire [6:0] sd = {1'b0, r} + 7'd6;
        wire [15:0] sk_full = {9'd0, sd} * 16'd181;                 // 16 bits: no overflow
        wire [6:0] sk = sk_full[14:8];                              // = sd x 181 / 256
        wire spark = (age >= 2) &&
                     ((((adx + 2 >= sd) && (adx <= sd + 1)) && (ady <= 1)) ||      // left / right
                      (((ady + 2 >= sd) && (ady <= sd + 1)) && (adx <= 1)) ||      // up / down
                      (((adx + 2 >= sk) && (adx <= sk + 1)) && ((ady + 2 >= sk) && (ady <= sk + 1))));  // diagonals
        assign boom_on[i] = boom[i] && near && (in_ring || in_ball || in_core || spark);
        assign boom_color_all[12*i +: 12] =
              in_core ? ((age <= 1) ? 12'hFFF : (age <= 3) ? 12'hFF6 : 12'hFB3)   // white -> yellow -> amber
            : in_ball ? 12'hF92                                                   // orange fireball
            : spark   ? ((age <= 5) ? 12'hFE5 : 12'hA86)                          // bright sparks, then dim
            : (age <= 3) ? 12'hF50 : (age <= 5) ? 12'hC30 : 12'h666;             // ring: orange, red, grey smoke
    end
endgenerate

// first ship (lowest number) that covers this pixel
reg any_ship, any_boom;
reg [11:0] ship_color, boom_color;
integer k;
always @(*)
begin
    any_ship = 0;
    any_boom = 0;
    ship_color = 12'h000;
    boom_color = 12'h000;
    for (k = 4; k >= 0; k = k - 1)
    begin
        if (ship_on[k])
        begin
            any_ship = 1;
            ship_color = ship_color_all[12*k +: 12];
        end
        if (boom_on[k])
        begin
            any_boom = 1;
            boom_color = boom_color_all[12*k +: 12];
        end
    end
end

// ------------------------------------------------------------------
// 6. choose the colour (priority = layer order)
// ------------------------------------------------------------------
reg [11:0] color;
always @(*)
begin
    if (video_on == 0)
        color = 12'h000;                        // must be black outside the screen
    else if (cross_on)
        color = 12'hF43;                        // crosshair: red-orange
    else if (text_on)
        color = text_color;
    else if (big_on)
        color = 12'hFD4;                        // countdown digit: yellow
    else if (ships_visible && any_boom)
        color = boom_color;                     // explosion
    else if (ships_visible && any_ship)
        color = ship_color;                     // ship sprite
    else if (v_count < 48)
        color = 12'h013;                        // status bar: very dark blue
    else if (v_count >= 80 && v_count[4:0] == 5'd0)
        color = 12'h047;                        // faint wave lines
    else
        color = 12'h036;                        // sea: dark blue
end

always @(*)
begin
    red   = color[11:8];
    green = color[7:4];
    blue  = color[3:0];
end

endmodule

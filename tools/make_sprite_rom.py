"""Generate src/sprite_rom.v from the ASCII art below (ships face RIGHT).
   '.' = transparent (0), '1' = hull, '2' = superstructure, '3' = detail."""
import sys

SPRITES = {
 0: ("small", [  # 20 x 8  -> drawn 40 x 16
  "....................",
  "...........3........",
  "...........3........",
  "........22223.......",
  ".......2232322......",
  "11111111111111111111",
  ".13131311111111111..",
  "..111111111111111...",
 ]),
 1: ("medium", [  # 32 x 10 -> drawn 64 x 20
  "................................",
  "...............3................",
  "..............333...............",
  ".............22222..............",
  "......2.....2232322....2........",
  ".....333...222222222..3333333...",
  "11111111111111111111111111111111",
  ".131313131313131313131311111111.",
  "..111111111111111111111111111...",
  "...1111111111111111111111111....",
 ]),
 2: ("battleship", [  # 48 x 12 -> drawn 96 x 24
  "................................................",
  "......................3.........................",
  "......................3.........................",
  ".....................222........................",
  "....................22322.......................",
  "...........3.......2223222.........3............",
  "..3333333.222....222222222222...2223333333333...",
  "........22222..2223232323232222.22222...........",
  "111111111111111111111111111111111111111111111111",
  ".1313131313131313131313131313131313131311111111.",
  "..1111111111111111111111111111111111111111111...",
  "...11111111111111111111111111111111111111111....",
 ]),
 3: ("bonus", [  # 24 x 8 -> drawn 48 x 16
  "........................",
  "...........3............",
  "..........333...........",
  ".........2223333........",
  "..2.....22222222222.....",
  "111111111111111111111111",
  ".3333333333333333311111.",
  "...11111111111111111....",
 ]),
}

ROWW = 48   # every row is stored 48 pixels wide (2 bits each = 96 bits)

def check():
    for t, (name, rows) in SPRITES.items():
        w = len(rows[0])
        for r in rows:
            assert len(r) == w, (name, r, len(r))

def rowbits(row):
    s = row.ljust(ROWW, '.')
    bits = ''
    for ch in s:
        bits += {'.': '00', '1': '01', '2': '10', '3': '11'}[ch]
    return bits

def verilog():
    out = []
    out.append("""`timescale 1ns / 1ps

// Ship pictures (2 bits per pixel) for the small, medium, battleship and bonus ship.
module sprite_rom(sprite_type, row, col, pixel);

input [1:0] sprite_type;    // which ship picture
input [3:0] row;            // sprite row (0 = top)
input [5:0] col;            // sprite column (0 = left)
output [1:0] pixel;         // colour number of that pixel

reg [95:0] bits;            // the whole row

always @(*)
begin
    case ({sprite_type, row})""")
    for t, (name, rows) in SPRITES.items():
        for i, r in enumerate(rows):
            out.append(f"        {{2'd{t}, 4'd{i}}}: bits = 96'b{rowbits(r)};    // {name} {r}")
    out.append("""        default: bits = 96'd0;
    endcase
end

assign pixel = (col < 48) ? bits[95 - 2 * col -: 2] : 2'b00;

endmodule
""")
    return "\n".join(out)

def preview(path):
    from PIL import Image
    pal = {'.': (0, 51, 102), '1': (60, 200, 170), '2': (220, 240, 240), '3': (20, 80, 70)}
    S = 8
    H = sum(len(r) + 2 for _, r in SPRITES.values())
    img = Image.new('RGB', (ROWW * S, H * S), (0, 51, 102))
    y = 0
    for t, (name, rows) in SPRITES.items():
        for r in rows:
            for x, ch in enumerate(r):
                for dy in range(S):
                    for dx in range(S):
                        img.putpixel((x * S + dx, y * S + dy), pal[ch])
            y += 1
        y += 2
    img.save(path)

if __name__ == '__main__':
    check()
    open(sys.argv[1], 'w').write(verilog())
    if len(sys.argv) > 2:
        preview(sys.argv[2])

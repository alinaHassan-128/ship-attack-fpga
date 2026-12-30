# 🚢 SHIP ATTACK
### A Touch-Free FPGA Shooting Game

**Digital Logic Design Project | Fall 2026**  
**Habib University — Dhanani School of Science and Engineering**

SHIP ATTACK is a complete five-level shooting game developed using **Verilog HDL** and implemented on the **Digilent Basys 3 FPGA board**.

The game uses four IR sensors for touch-free crosshair movement and arcade buttons for firing and starting the game. It features real-time VGA graphics, ship movement, collision detection, scoring, bonus ships, and multiple levels of increasing difficulty.

---

## 🎮 Gameplay Screenshots

### Start Screen
![Start Screen](screenshots/shot_1_start.png)

### Gameplay
![Gameplay](screenshots/shot_3_playing.png)

### Bonus Ship
![Bonus Ship](screenshots/shot_4_bonus.png)

### Level Complete
![Level Complete](screenshots/shot_5_level_complete.png)

### Game Over
![Game Over](screenshots/shot_6_game_over.png)

### Victory — All Five Levels Cleared
![Victory Screen](screenshots/shot_7_win.png)

---

## ✨ Key Features

### Five-Level Gameplay
- Five progressively challenging levels.
- Increasing ship speeds and ship-destruction goals.
- Level progression while retaining the score.
- Victory screen after clearing all five levels.

### Touch-Free Controls
- Four IR sensors control the crosshair using hand movements.
- Arcade buttons control Fire and Start.
- Crosshair acceleration supports both precise aiming and faster movement.

### Ship Mechanics
- Six available lanes.
- Random lane assignment using an LFSR.
- Lane hopping in higher levels.
- Three-stage ship damage system.
- Explosion animations with flashes, fireballs, shockwaves, sparks, and smoke.

### Bonus System
- Random bonus ship appearances.
- Fast-moving gold bonus ships.
- 100 additional points for destroying a bonus ship.

### Anti-Camping Mechanism
- Prevents players from remaining in one position and repeatedly firing.
- Ships avoid respawning in the crosshair's lane whenever another lane is available.
- Ships heading towards a stationary crosshair can move to an adjacent free lane.

### Display and Scoring
- 640 × 480 VGA graphics.
- Real-time score and ammunition tracking.
- Seven-segment display output.
- High-score tracking.

---

## 🛠️ Hardware and Software

| Component | Details |
|---|---|
| FPGA Board | Digilent Basys 3 |
| HDL | Verilog |
| Development Environment | Xilinx Vivado |
| Clock | 25 MHz game clock |
| VGA Resolution | 640 × 480 |
| Input Devices | 4 IR sensors and 2 arcade buttons |
| Output Devices | VGA display, seven-segment display and LEDs |
| Random Number Generation | 16-bit LFSR |

---

## 🧠 System Architecture

The project is divided into the following functional sections:

### 1. Input Stage
- `input_interface.v`
- `debounce.v`
- `edge_detect.v`
- `tick_gen.v`
- `crosshair_axis.v`

Processes sensor and button inputs, handles debouncing, detects button presses, and controls crosshair movement.

### 2. Game Logic
- `game_core.v`
- `game_controller.v`
- `ship_unit.v`
- `hit_detect.v`
- `score_keeper.v`
- `lfsr.v`

Controls the game states, ship movement, collision detection, random lane selection, bonus ships, scoring, ammunition, and level progression.

### 3. VGA Output
- `vga_controller.v`
- `h_counter.v`
- `v_counter.v`
- `vga_display.v`
- `font_rom.v`
- `sprite_rom.v`

Generates VGA timing signals and renders the ships, crosshair, text, explosions, countdown, and background.

### 4. Board Output
- `seven_seg_display.v`

Displays the score and high score using the Basys 3 seven-segment display.

---

## 📁 Repository Structure

```text
ship-attack-fpga/
│
├── src/
│   └── Verilog design files
│
├── sim/
│   └── Simulation testbenches
│
├── constraints/
│   └── Basys 3 XDC files
│
├── screenshots/
│   └── Gameplay screenshots
│
├── tools/
│   └── make_sprite_rom.py
│
├── docs/
│   └── SHIP_ATTACK_Final_Project_Report.pdf
│
├── README.md
└── .gitignore
```

---

## 🧪 Testing and Verification

The project includes eight functional simulation testbenches and one VGA screenshot-rendering testbench.

The functional testbenches cover:

| Testbench | Checks |
|---|---:|
| `tb_input_interface.v` | 20 |
| `tb_top_input_demo.v` | 12 |
| `tb_game_controller.v` | 29 |
| `tb_ship_unit.v` | 31 |
| `tb_hit_detect.v` | 18 |
| `tb_score_keeper.v` | 20 |
| `tb_vga_controller.v` | 6 |
| `tb_ship_attack.v` | 49 |
| **Total** | **185** |

The tests cover input processing, FSM transitions, ship movement, collision detection, scoring, VGA timing, bonus ships, anti-camping, ammunition, and level progression.

The screenshot-rendering testbench generates seven screenshots from the simulated VGA output.

---

## ▶️ Running the Project

### Requirements
- Xilinx Vivado
- Digilent Basys 3 FPGA board
- Four IR sensors
- Two arcade buttons
- VGA-compatible display

### Vivado Setup

1. Download or clone this repository.
2. Open Xilinx Vivado and create an RTL project.
3. Add all Verilog files from the `src/` folder.
4. Add `constraints/basys3_ship_attack.xdc`.
5. Select the Basys 3 board or device `xc7a35tcpg236-1`.
6. Add all simulation files from the `sim/` folder.
7. Set `top_ship_attack` as the top module.
8. Run behavioral simulation using the required testbench.
9. Run synthesis and implementation.
10. Generate the bitstream and program the FPGA board.

### Hardware Connections

| Input / Output | Basys 3 Connection |
|---|---|
| Right IR Sensor | JA1 |
| Left IR Sensor | JA7 |
| Up IR Sensor | JB1 |
| Down IR Sensor | JB7 |
| Fire Button | JC1 |
| Start Button | JC7 |
| Score / High Score Selection | SW0 |

Use the appropriate 3.3 V and GND connections for the sensors and buttons as described in the project report.

---

## 🐍 Sprite Generation Tool

The project includes a Python utility:

`tools/make_sprite_rom.py`

This script generates the ship sprite ROM (`sprite_rom.v`) from ASCII ship designs.

To regenerate the sprite ROM:

```bash
python tools/make_sprite_rom.py src/sprite_rom.v
```

---

## 📄 Project Report

The complete project report contains the detailed design, implementation, hardware connections, and project documentation.

[**View Final Project Report (PDF)**](docs/SHIP_ATTACK_Final_Project_Report.pdf)

---

## 🏆 Exhibition Recognition

SHIP ATTACK was presented at the **DPEC DLD Project Exhibition & Competition — Fall 2026**, organized by the Dhanani School of Science and Engineering, Habib University.

The project received a **Certificate of Participation** recognizing active participation and contribution to the exhibition.

---

## 👥 Project Team

**Habib University | Fall 2026**

_Add confirmed team member names here._

---

**Developed using Verilog HDL | Digilent Basys 3 | Xilinx Vivado**

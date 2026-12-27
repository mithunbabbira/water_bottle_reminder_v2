# Bottle base, COMPACT single board (48 x 43 mm)

Same circuit as `../single_bottle_direct_buzzer/` (bottle_single): same 14 parts, same values, same footprints, same 39 nets and pin members (proof: `outputs/CONNECTIVITY.md`). Only the placement and routing are new. That folder and `../panel_100_bottle_direct_buzzer/` were not modified.

**Board: 48.0 x 43.0 mm, one Edge.Cuts rectangle (100,100)-(148,143). Diagonal 64.4 mm.** No mounting holes, no slots, no V-cut. 2 layers, 1.6 mm, GND pour on the bottom.

**Assembled size is set by the DevKit (51.5 mm long):** it overhangs the top edge by about 5.7 mm (antenna end) and the bottom edge by about 2.8 mm (USB end), so the finished part is about **48 x 51.5 mm, diagonal about 70.4 mm** (plus the USB plug if one is plugged in). That fits the 110 mm bottle bore with a lot of room. The board itself cannot be shorter than the DevKit and still keep the DevKit fully supported, and having the antenna stick out past the edge is good for RF.

## Layout
| Part | Where | Side |
|---|---|---|
| ESP32 DevKit V1 30-pin (J101/J102, rows 25.4 mm apart) | Left side. Pin 1 (EN / GPIO23) 2.4 mm from the top edge. **Antenna overhangs the top edge**; the USB end is at the bottom edge | Top |
| **HX711 module (J103 GND DT SCK VCC, J104 E+ E- A- A+ B- B+)** | **In the middle, under the DevKit, between its two pin rows**, rotated 90 deg. J103 row near the top, J104 row near the bottom | **Back** (module upside down, its parts facing away from the board) |
| RGB LED D101 (common anode) | Top-right corner | Top |
| White LED D102 | Top edge, left of the RGB | Top |
| R104 100 W, R101 470 R, R102 100 G, R103 100 B, R105 10k DNP | Row of 5 under the LEDs, standing in a row at 3.2 mm pitch (same axial footprint, rotated 90 deg; the resistors still lie flat) | Top |
| Buzzer BZ101 (+ = square pad, GPIO26; - = GND) | Right side, middle | Top |
| Spare header J106 (5V GND 3V3 13 4 16) | Right side, below the buzzer, horizontal | Top |
| Load-cell JST-XH J105 (E+ E- A- A+) | **Bottom-right edge** (was in the middle of the board) | Top |

Copper to board edge: 1.5 mm everywhere (DRC rule). Antenna keep-out: no tracks, vias or pour in the top 3.6 mm under the DevKit. The DevKit pin-1/2 pads there are unused.

## Assembly order (important)
1. **HX711 first.** Fit its 4-pin and 6-pin headers so the long pins point up out of the module's plain side. Mount the module on the BACK of this board, parts facing away from the board, push the pins through, and solder them on the TOP side. **Trim those pins flush (about 1 mm or less).** They sit under the DevKit, which is only about 2.5 mm above the board on its own header plastic. Check the module's printed pin names against the back silkscreen (GND DT SCK VCC / E+ E- A- A+ B- B+).
2. Resistors, LEDs (RGB long common-anode lead = pad 2), buzzer (+ to the square pad), J106, JST.
3. DevKit last: solder it on the top, antenna end at the top edge. Its pin joints are on the back, outside the HX711 module, so they stay reachable.
- The HX711 adds about 6 to 8 mm of height under the board (header plastic + module + parts).
- J105 is the same vertical B4B JST as before, so the plug goes in from above and the wires go up, then outward. A side-entry S4B-XH-A would point the wires straight out but needs about 5 mm more board. It was not used.

## Files
- `bottle_compact_gerbers.zip`: F/B Cu, F/B Mask, F/B Silkscreen, Edge.Cuts, PTH and NPTH drill, job file
- `bottle_compact.kicad_pcb / .kicad_sch / .kicad_pro` (schematic = bottle_single's, project name and notes changed only)
- `render_top_compact.png`, `render_bottom_compact.png`, `render_3d_compact.png` (the white LED shows red because KiCad's generic 5 mm LED 3D model is red)
- `outputs/drc.rpt`, `outputs/erc.rpt`, `outputs/CONNECTIVITY.md`, `outputs/bottle_compact.net`
- `scripts/`, `route/` (Freerouting input/output), `run_all.sh` to rebuild

## 4 on 100 x 100
2 x 2 boards take 96 x 86 mm, so 4 fit. But a 4-up file is a customer panel, which Robu said they do not accept. Order this single board as is.

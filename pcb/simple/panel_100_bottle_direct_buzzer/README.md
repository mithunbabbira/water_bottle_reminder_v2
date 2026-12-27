# Bottle base, 2-up, DIRECT BUZZER variant (no buzzer driver)

This is a copy of `pcb/simple/panel_100_bottle/` with the buzzer driver removed so the board matches the soldered prototype. On both copies A and B the NPN (Q101/Q201), 1k base resistor (R106/R206), 10k base pull-down (R107/R207) and 1N4148 flyback diode (D103/D203) are gone, with their footprints, symbols and silkscreen labels. The active buzzer is wired straight: **GPIO26 -> BZ101/BZ201 pad 1 (+, square pad), pad 2 (-) -> GND**. HIGH = on, as in the firmware. Nothing else was changed (RGB stays common anode on 3V3 with 470/100/100, white LED + 100 R, 10k DNP on GPIO12). Copy A was re-autorouted because the driver's space and nets are gone, then copied +50 mm to B. The buzzer's 5 V pin is no longer used by the buzzer; 5 V still goes to the spare header J*06. Note: a 5 V active buzzer on a 3.3 V GPIO may be quieter than rated, and the GPIO sources the buzzer current directly (keep it to a small active buzzer, about 10-20 mA or less).

Files for this variant: `outputs/bottle_2up_gerbers.zip` (order file; also `bottle_2up_gerbers_direct_buzzer.zip` and `render_top_direct_buzzer.png` at the top level), checks in `outputs/erc.rpt`, `outputs/drc.rpt`. The sections below are from the original README and still mention the driver in places; this paragraph wins.

# Bottle base, 2-up on one 100 x 100 mm board (ESP32 DevKit soldered in)

This is a new board. The other designs are unchanged: the first full board is `pcb/bottle_base.*`, the D-shaped carrier is `pcb/simple/`, and the plain two-up carrier is `pcb/simple/panel_100/`.

The board is one plain **100 x 100 mm** rectangle with **two identical copies** side by side: copy **A** on the left and copy **B** on the right, each 50 x 100 mm. Both copies face the same way (not mirrored), so after cutting they are interchangeable. Each copy has the bottle parts from the first PCB:

| Part | Where on each copy | Ref (A / B) |
|---|---|---|
| ESP32 DevKit V1, 30-pin (ESP32-WROOM-32), **soldered straight into two 1x15 rows of plated holes** (no sockets) | Left side, along the length. Antenna end at the top edge, USB end facing down | J101+J102 / J201+J202 |
| **RGB LED**, 5 mm, common anode | **Top-right corner** (antenna end, side away from the DevKit). Same corner on both copies | D101 / D201 |
| **White LED**, 5 mm | Right side, just below the RGB LED | D102 / D202 |
| LED resistors 470 (R), 100 (G), 100 (B), 100 (white) | Right side, below the white LED; values printed beside them | R101-R104 / R201-R204 |
| GPIO12 pull-down, 10k, **DNP (do not fit)** | Below the LED resistors | R105 / R205 |
| **Active buzzer**, 12 mm, 5 V | Right side, middle | BZ101 / BZ201 |
| Buzzer driver: NPN + 1k base + 10k base pull-down + 1N4148 flyback | Right side, below the buzzer | Q101 R106 R107 D103 / Q201 R206 R207 D203 |
| **HX711 load-cell amplifier module** (common green board), on two pin rows | Bottom of the copy. The outline shows where the module sits | J103 (ESP side) + J104 (load-cell side) |
| Load cell connector, JST-XH 4-pin | Left side, below the DevKit's USB end | J105 / J205 |
| Spare header for a future addressable RGB strip | Bottom-right | J106 / J206 |

There are no V-cuts, routed slots, mouse bites or mounting holes, so the NPTH drill file is empty. There is only one Edge.Cuts rectangle, which keeps the board in the cheap 100 x 100 mm prototype price band. The two copies share no copper. Nets end in `_A` or `_B`, and nothing crosses the cut.

## Firmware pins (unchanged)
| Function | GPIO | Active level |
|---|---|---|
| HX711 DT (DOUT) | 32 | - |
| HX711 SCK | 33 | - |
| White LED | 25 | HIGH = on |
| Buzzer (through the NPN) | 26 | HIGH = on (10k pull-down keeps it off while the pin floats at boot) |
| RGB red | 27 | LOW = lit (common anode on 3V3) |
| RGB green | 14 | LOW = lit |
| RGB blue | 12 | LOW = lit. GPIO12 is a boot strap pin, so there is no pull-up. The 10k pull-down R105 is optional and not fitted, as on the first board |

Power: **5 V = DevKit VIN pin** (from its USB) and **3.3 V = DevKit 3V3 pin** (its own regulator). GND is common. The buzzer runs from 5 V. The RGB anode and the HX711 VCC run from 3.3 V.

## DevKit solder pads (pin 1 at the antenna end)
| # | Left row (J*01) | Used for | Right row (J*02) | Used for |
|---|---|---|---|---|
| 1 | EN | - | GPIO23 | - |
| 2 | VP / GPIO36 | - | GPIO22 | - |
| 3 | VN / GPIO39 | - | TX0 / GPIO1 | - |
| 4 | GPIO34 | - | RX0 / GPIO3 | - |
| 5 | GPIO35 | - | GPIO21 | - |
| 6 | GPIO32 | HX711 DT | GPIO19 | - |
| 7 | GPIO33 | HX711 SCK | GPIO18 | - |
| 8 | GPIO25 | white LED | GPIO5 | - |
| 9 | GPIO26 | buzzer | GPIO17 | - |
| 10 | GPIO27 | RGB R | GPIO16 | spare |
| 11 | GPIO14 | RGB G | GPIO4 | spare |
| 12 | GPIO12 | RGB B | GPIO2 | - |
| 13 | GPIO13 | spare | GPIO15 | - |
| 14 | GND | GND | GND | GND |
| 15 | VIN = 5V | 5V | 3V3 | 3V3 |

**Assumption:** the board expects a 30-pin DOIT-style ESP32 DevKit V1, about 51.5 x 28 mm, with its rows 25.4 mm apart. Some clones have a different row spacing or pin order. **Before soldering, check the labels printed on your DevKit against the pin names on this PCB.** Solder the DevKit with its own male header pins pushed through the holes, with the antenna end at the top edge of the board.

The antenna area is a copper keep-out on both layers: no tracks, vias or GND pour under the antenna. The text "USB PLUG KEEP CLEAR" marks a part-free area in front of the micro-USB connector so the plug fits.

## Other headers (pin 1 at the top)
| Header | Pins, top to bottom |
|---|---|
| J*03 HX711 module, ESP side | GND, DT (GPIO32), SCK (GPIO33), VCC (3V3) |
| J*04 HX711 module, load-cell side | E+, E-, A-, A+, B- (unused), B+ (unused) |
| J*05 load cell, JST-XH 4 | E+, E-, A-, A+ (wired to J*04) |
| J*06 spare | 5V, GND, 3V3, GPIO13, GPIO4, GPIO16 (for a WS2812 strip use 5V, GND and one data pin) |

**HX711 module:** the pin order follows the common green HX711 breakout (E+ E- A- A+ B- B+ on one end, GND DT SCK VCC on the other). These modules come in different sizes, roughly 24 x 16 mm to 34 x 20 mm. The two rows on this PCB are **30.48 mm apart**, sized for the 34 x 20 mm module. If your module's rows don't line up, or its pins are named in a different order, don't force it. Solder short wires from each module pin to the PCB pad with the same name. Pads are labelled by signal name, not wire colour. The load cell wire colours vary; a typical cell is red E+, black E-, and white/green on A-/A+.

## Parts for both copies
| Qty | Part | Notes |
|---|---|---|
| 2 | ESP32 DevKit V1, 30-pin (ESP32-WROOM-32) | Soldered in, no sockets |
| 2 | 5 mm RGB LED, common anode, 4 legs | Pads left to right: R, anode (longest leg), G, B |
| 2 | 5 mm white LED | Square pad = cathode (short leg) |
| 2 | Active buzzer 12 mm, 5 V, 7.6 mm pin spacing | "+" to the left pad |
| 2 | 2N3904 or S8050 NPN, TO-92 | E-B-C left to right, flat side facing down (toward the HX711) |
| 2 | 1N4148 diode | Band toward the "K" mark (left) |
| 2 | Resistor 470 ohm 1/4 W axial | RGB red |
| 6 | Resistor 100 ohm 1/4 W axial | RGB green, RGB blue, white |
| 2 | Resistor 1k 1/4 W axial | NPN base |
| 2 | Resistor 10k 1/4 W axial | NPN base pull-down |
| (2) | Resistor 10k | R105/R205, **do not fit** (optional GPIO12 pull-down) |
| 2 | HX711 module (green) | Usually comes with its header pins |
| 2 | JST-XH 4-pin vertical header (B4B-XH-A) + matching plug | Load cell |
| 2 | 1x6 male header 2.54 mm | Spare header (optional) |

The LED resistor values copy the first board. The current they give depends on your LED's forward voltage, so swap them if a colour is too bright or too dim. In the 3D render the LED colours are only KiCad's default models.

## Cutting the panel
1. Solder both copies first, or cut first. Either works, because the copies share no copper.
2. Score along the silkscreen **CUT** line (x = 150 mm) on both sides with a sharp knife and a ruler, several passes, then snap. Or saw along the line.
3. File or sand the edge. Copper stays at least 1.5 mm from the cut and the outer edge, so filing to the line is safe.

**Size note:** after cutting, each piece is **50 x 100 mm**. That is bigger than the old 41 x 66 mm D-shaped cavity, so it won't drop into that cavity. The bottle base would need a bigger pocket.

## Files
- `bottle_2up.kicad_pro / .kicad_sch / .kicad_pcb`: the KiCad project
- `outputs/bottle_2up_gerbers.zip`: the file to order from (Gerbers + PTH/NPTH drill)
- `outputs/render_top.png`, `outputs/render_bottom.png`, `outputs/bottle_2up_schematic.pdf`, `outputs/bottle_2up_pcb.pdf/`, `outputs/bottle_2up_bom.csv`
- `outputs/drc.rpt`, `outputs/erc.rpt`, `outputs/panel_check.txt`: checks
- `fab/`: the loose Gerber and drill files
- `scripts/`: generators (`design.py` is the single source for parts, pins and positions), `run_all.sh` rebuilds everything

Rebuild with `./run_all.sh`. Copy A is autorouted with Freerouting 2.1.0, then copied +50 mm to make copy B. `./run_all.sh noroute` reuses the saved route. The Freerouting jar path defaults to `/tmp/fr/freerouting-2.1.0.jar`; download it from https://github.com/freerouting/freerouting/releases if it's missing and set `FREEROUTING_JAR`.

Board: 2 layers, 1.6 mm, all parts on top, GND pour on the bottom of each half. Tracks are 0.4 mm for signals and 0.6 mm for 5V/3V3/GND.

# Bottle-base PCB (KiCad 10.0.5)

Everything in `pcb/` is new and was generated from the existing repo docs and firmware.
Nothing outside `pcb/` was changed. Nothing has been committed.

## Sources used (read-only)

- `docs/PCB_BRIEF.md`: block diagram and parts list (ESP32-WROOM-32E, HX711, AMS1117-3.3, CH340C/CP2102N, USB-C, ESD, buttons, service header).
- `docs/HARDWARE_WIRING.md`: pin map, buzzer driver (NPN + 1k + flyback), LED wiring.
- `bottle/Config.h`, `bottle/Outputs.h`: firmware pin numbers and polarities.
  - HX711 DT=GPIO32, SCK=GPIO33
  - White LED GPIO25 (HIGH=on)
  - Buzzer GPIO26 (HIGH=on)
  - Common-anode RGB R=27, G=14, B=12, LOW=lit (PWM)
- `cad/main_bottle_case.stl`, `cad/bottom_base.stl`, `cad/top_base.stl`: board outline.

## Power scheme

1. USB-C VBUS (+5V) feeds the AMS1117-3.3 (U3), which supplies +3V3 to the ESP32, the CH340C (VCC=V3=3V3) and the HX711 VSUP/DVDD.
2. The HX711 AVDD (~3.08 V) comes from the datasheet regulator: Q4 MMBT3906 with R9 12k / R10 8.2k.
3. The buzzer rail is selected with a 0-ohm link: R17 → 5V (fitted) or R18 → 3V3 (DNP).
4. ESD protection on D+/D− is U4 (USBLC6-2SC6, suggested). CC1/CC2 each have a 5.1k pull-down (sink).

## Files

| What | Path |
|---|---|
| KiCad project | `bottle_base.kicad_pro`, `bottle_base.kicad_sch`, `bottle_base.kicad_pcb` |
| Schematic PDF | `outputs/bottle_base_schematic.pdf` |
| PCB plots | `outputs/bottle_base_pcb.pdf`, `outputs/layer_F.svg`, `outputs/layer_B.svg` (mirrored), `outputs/both.svg` |
| 3D renders | `outputs/render_top.png`, `outputs/render_bottom.png`, `outputs/render_iso.png`, `outputs/bottle_base.step` |
| BOM | `outputs/bottle_base_bom.csv` (MPN is "unspecified" wherever the docs don't name a part) |
| ERC / DRC | `outputs/erc.rpt`, `outputs/drc.rpt`, `outputs/drc.json` |
| Fab | `fab/` (Gerbers, `bottle_base.drl`, `bottle_base-pos.csv`). Not reviewed for a specific fab house. |
| Generators | `scripts/` (`design.py` is the single source of truth) |
| Routing | `route/` (Freerouting 2.1.0 DSN/SES) |

### Build order

1. `cd scripts && python gen_sch.py` (KiCad's bundled Python)
2. kicad-cli netlist
3. `gen_pcb.py` (uses `place.py`)
4. Freerouting
5. `ImportSpecctraSES`
6. `stitch.py`, `fix_islands.py`, `patch_connect.py`, `fix_last.py`, `fix_5v2.py`, `fix_5v3.py`, `fix_island_last.py`, `fix_q3b.py`, `fix_q3b_tidy.py`

The `fix_*` scripts are one-off patches written for this board state. `gnd_graph.py` checks that all GND copper is connected.

## Case fit (measured from the STLs; units are mm)

### main_bottle_case.stl

- Outside: Ø126 × 147 tall. Solid floor from z 0 to 12.1. Bore Ø110 (R55) from z 12.1 up.
- Internal ledge ring, ~Ø89.8 inner, at z 54–57.
- Floor channel 47 × 21 × 1.3 deep on the west side. It opens into a west wall slot ~20.7 wide, at z ~12.5–18 on the inside face.
- East wall holes:
  - ~Ø12 at z ≈ 19 (buzzer-sized)
  - ~Ø5.5 at z ≈ 30.7 (5 mm LED-sized)
- No bosses, standoffs, screw holes or card slots.

### bottom_base.stl and top_base.stl

- Each is a Ø100 × 8 disc with a 14 × 25 load-cell block (6 tall on the bottom, 7.25 on the top).
- Load-cell holes: Ø4 at 22/32 from centre.

### Inferred stack (not documented)

Floor 12.1 + plate 8 + block 6 + 12.7 load cell + block 7.25 + plate 8 = z ≈ 54, which is exactly at the ledge.

### Electronics bay

The bay is the space between the plates: z 20.1–46, so about 25.9 tall, inside the Ø110 bore, beside the 12.7-wide load-cell bar.

This bay is not explicitly defined in the CAD. It is the only free volume.

### Board

- D-shaped, ~41 × 66 mm:
  - straight edge 8 mm from the plate centre
  - flat edges at ±33 mm
  - arc R49 about the plate centre
- It lies loose on the bottom plate, east half, with no holes and no fasteners (by request).
- Clearances:
  - 1.65 mm to the load-cell bar side face, and ~1 mm to the 14-wide bottom block
  - arc 1 mm inside the plate edge (R50)
  - 6 mm to the case bore (R55)
- Height: tallest parts are the buzzer (9.5) and the JST-XH, plus a 1.6 mm board, so about 12 mm. That is well under the 25.9 mm gap.

## Open decisions / known issues

- **GPIO12 (blue LED)**: kept on GPIO12, as the firmware requires.
  - GPIO12 is the VDD_SDIO strap and must read LOW at reset. With a common-anode LED and 100 Ω to 3V3, the pin may be pulled toward HIGH, which selects 1.8 V flash and causes a boot failure.
  - Options:
    - (a) validate a cold boot
    - (b) fit R8 (10k pull-down, DNP)
    - (c) burn the flash-voltage eFuse with `espefuse.py set_flash_voltage 3.3V`. This is irreversible.
    - (d) remap blue to a non-strap pin in firmware later
- **Buzzer hole** (z ≈ 19) is below the plate top (20.1), so a board-mounted buzzer can't line up with it. Sound will come through the gap, or the buzzer needs to be moved or wired off-board.
- **LED hole** (z ≈ 30.7) is ~9 mm above the board top surface. The LED needs long or bent leads, or a light pipe.
  - The case has ONE LED hole, but the design has two LEDs (RGB D2 + white D3).
- **USB-C** (J1) is on the board's south edge. No case opening lines up with it; the only floor-level slot is on the west side. The case or the board orientation needs a decision.
- **Antenna**: the ESP32 antenna faces the north flat edge. It sits between the metal load cell/plates and the water bottle, so expect reduced range. Test BLE range in the case.
- **Load-cell height** (12.7) and plate orientation are inferred from the geometry.
- **LED resistors** (R3 / R11–R14) depend on the LED forward voltage. The LED part is unspecified.
- **VBUS pad A9/B4**: joined to +5V with a 0.3 mm neck because of space. That is fine for this load (<500 mA).
- **Vias in pads**: 8 vias touch SMD pads:
  - HX_BASE at Q4.1 and U2.2
  - GND at U2.15, R8.2, U1.1, C6.2, C11.2, R10.2

  Ask the fab for tented/plugged vias, or watch for solder wicking.
- **DRC**: 0 errors and 0 unconnected; 46 silkscreen warnings only.
- **ERC**: 1 expected error (CH340C V3 power-out tied to the LDO output by design).

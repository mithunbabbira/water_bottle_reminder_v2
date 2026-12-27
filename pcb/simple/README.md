# Simple ESP32 DevKit carrier (hand-solder)

**To order, use `panel_100/`.** It is one 100 × 100 mm board with two identical copies of this carrier. See `panel_100/README.md`.

This folder has the single D-shaped carrier: the same circuit, cut to the old bottle-base outline. It is kept for reference. Nothing in `../` (the complex board) was changed.

## What it is

The board is a carrier for a plug-in **30-pin ESP32 DevKit V1** (DOIT style, ESP32-WROOM-32). It is not for a bare WROOM module.

- You solder two **female 1×15 sockets** (J1, J2) and two **male pin headers** (J3, J4). The DevKit plugs into the sockets.
- Every part is through-hole, top side only, 2.54 mm pitch. The board is 2 layers, 1.6 mm thick.
- There are no SMD parts and no mounting holes.
- Rails: the DevKit **VIN pin is the 5 V rail**, which comes from its USB. Its **3V3 pin is 3.3 V** from its on-board regulator. Both DevKit GND pins are tied together.

## DevKit assumption: check yours

- The rows are **25.4 mm apart** (centre to centre), 15 pins each.
- The body is taken as about **51.5 × 28 mm**, with the headers centred along its length.
- The antenna end faces the spare header (north). The USB end faces south.
- Clones differ. Some have narrower rows (22.86 mm) or a different pin order. **Compare the printed labels on your DevKit with the tables below before you plug it in.**

## Pin tables (antenna end = pin 1)

| Pin | J1 (left socket) | J2 (right socket) |
|---|---|---|
| 1 | EN | GPIO23 |
| 2 | VP / GPIO36 | GPIO22 |
| 3 | VN / GPIO39 | TX0 / GPIO1 |
| 4 | GPIO34 | RX0 / GPIO3 |
| 5 | GPIO35 | GPIO21 |
| 6 | GPIO32: HX711 DT → J3.7 | GPIO19 |
| 7 | GPIO33: HX711 SCK → J3.8 | GPIO18 |
| 8 | GPIO25: white LED → J3.9 | GPIO5 (strap) |
| 9 | GPIO26: buzzer → J3.10 | GPIO17 |
| 10 | GPIO27: RGB R → J3.11 | GPIO16: spare → J4.6 |
| 11 | GPIO14: RGB G → J3.12 | GPIO4: spare → J4.5 |
| 12 | GPIO12: RGB B (strap) → J3.13 | GPIO2 (strap, onboard LED) |
| 13 | GPIO13: spare → J4.4 | GPIO15 (strap) |
| 14 | GND | GND |
| 15 | **VIN = 5V** | **3V3** |

**J3 (bottle wiring + power, east side, pin 1 north):**

| Pin | Signal |
|---|---|
| 1, 2 | 5V |
| 3, 4 | 3V3 |
| 5, 6 | GND |
| 7 | GPIO32 HX711 DT |
| 8 | GPIO33 HX711 SCK |
| 9 | GPIO25 white LED |
| 10 | GPIO26 buzzer |
| 11 | GPIO27 RGB R |
| 12 | GPIO14 RGB G |
| 13 | GPIO12 RGB B |

**J4 (spare, antenna end, left to right):** 5V, GND, 3V3, GPIO13, GPIO4, GPIO16.

## Using 5V / 3V3 and the spare header

- **5V** is the DevKit's USB 5 V, as it comes in. Use it for the buzzer and LED strips.
- **3V3** is the DevKit regulator output. Keep the load small, roughly ≤ 200–300 mA in total including the ESP32. Use it for the HX711.
- **Addressable RGB (WS2812 / NeoPixel):** wire it to J4.
  - 5V → strip 5V
  - GND → strip GND
  - one of **GPIO13, GPIO4 or GPIO16** → strip DIN. A 330 Ω series resistor at the strip end is good practice.
  - Many WS2812s accept a 3.3 V data level at 5 V supply. If yours does not, add a level shifter.
- **GPIO12** is a boot strap pin. It must be LOW at reset, so the RGB-blue wiring must not pull it high.

## Board facts

- **Size:** 41.0 × 66.0 mm, using the same D outline as `../bottle_base.kicad_pcb`. No mounting holes.
- **Clearances to the outline:**
  - J1 pads: 0.56 mm from the straight edge
  - J3 pads: ≥ 1.31 mm
  - tracks: ≥ 1.0 mm
  - assumed DevKit body: 0.11 mm inside the straight edge and 0.75 mm inside the arc at the USB corner
  - J1 courtyard: crosses the straight edge by 0.40 mm (the socket plastic is 2.5 mm wide)
- **Antenna:** no copper pour and no tracks under the DevKit antenna (keep-out rule area). The bottom GND pour starts south of the antenna end.
- **Routing:** 0.6–0.8 mm power traces and 0.4 mm signal traces. No vias.
- **Checks:** DRC 0 violations, 0 unconnected, 0 schematic-parity issues. ERC 0.

## Files

- `esp32_carrier.kicad_pro`, `esp32_carrier.kicad_sch`, `esp32_carrier.kicad_pcb`
- `outputs/`: schematic PDF, PCB PDF, `plot_top/bottom.png` and `.svg`, `render_top/bottom/iso.png`, STEP, `drc.rpt`, `erc.rpt`, `fit_report.txt`
- `fab/`: Gerbers and drill files for this single D board
- `scripts/`:
  - `design.py` is the pin map
  - `gen_sch.py` → kicad-cli netlist → `gen_pcb.py`
  - `check_fit.py` reports the clearances

  Run them with KiCad's bundled Python.

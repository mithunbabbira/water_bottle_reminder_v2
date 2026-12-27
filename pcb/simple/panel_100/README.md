# ESP32 DevKit carrier: 2-up on one 100 × 100 mm board

The board holds **two identical, electrically separate copies** of the simple carrier (`../README.md` has the pin tables and usage). Copy **A** is the left half and copy **B** is the right half. Each half is **50 × 100 mm**.

The D shape is dropped. Each copy sits centred in its rectangular half, with the same placement and routing as the D carrier.

## Why there is no V-cut: cut it yourself

- The Edge.Cuts layer is **one plain 100 × 100 mm rectangle**. There are no V-cuts, no routed slots, no mouse bites and no mounting holes.
  - The NPTH drill file is empty.
  - The Edge.Cuts gerber has only the 4 outline lines.
- JLCPCB counts V-cut or routed panels as panelized. A panelized order loses the ≤100 × 100 prototype price and can add an engineering fee. A single plain outline stays a normal small board.
- A silkscreen **CUT** line at x = 50 mm (the middle) is printed on **both sides**.
- To separate the copies, use a hacksaw, or score both sides deeply with a knife and snap. Then file or sand the edge.
- No copper is within 1.5 mm of the line, so a saw kerf won't hit anything.

## Each copy

| | Copy A | Copy B |
|---|---|---|
| DevKit sockets (1×15 female) | J101 (left), J102 (right) | J201, J202 |
| Bottle header J*03 (1×13) | J103 | J203 |
| Spare header J*04 (1×6) | J104 | J204 |
| Net suffix | `_A` | `_B` |

- Sockets are 25.4 mm apart. The spare header sits at the antenna (north) end.
- J*03, pin 1 north: 5V, 5V, 3V3, 3V3, GND, GND, GPIO32 DT, GPIO33 SCK, GPIO25 WHT, GPIO26 BUZ, GPIO27 R, GPIO14 G, GPIO12 B.
- J*04, left to right: 5V, GND, 3V3, GPIO13, GPIO4, GPIO16. For an addressable RGB strip (WS2812), use 5V, GND and one data pin (GPIO13, GPIO4 or GPIO16).
- The two copies share no copper and no nets. The schematic has both circuits, with the `_A` and `_B` net names.

## Clearances (from `outputs/fit_report.txt`)

| Item | To the CUT line | To the outer edge |
|---|---|---|
| Pads | ≥ 7.35 mm | ≥ 7.35 mm |
| Tracks | ≥ 7.8 mm | ≥ 7.8 mm |
| Silkscreen (not counting the CUT line itself) | ≥ 3.17 mm | ≥ 3.17 mm |
| GND pour | 1.6 mm | 1.6 mm |

- A rule area 1.5 mm each side of the cut forbids copper, pads and footprints.
- Board copper-to-edge clearance is set to 1.5 mm.

**Fit:** the assumed 28 × 51.5 mm DevKit sits well inside its half, with about 11 mm to the cut line or edge on each side.

**Cavity:** after cutting, each half is 50 × 100 mm. This is bigger than the old 41 × 66 mm D, so it no longer drops into the D-shaped cavity unless you trim it. The copper lies within about 37 × 62 mm per copy.

## Checks

- DRC: **0 violations, 0 unconnected, 0 schematic-parity issues** (`outputs/drc.rpt`, `outputs/drc.json`)
- ERC: 0 (`outputs/erc.rpt`)

## Files

- `esp32_carrier_2up.kicad_pro`, `.kicad_sch`, `.kicad_pcb`
- `outputs/`:
  - `esp32_carrier_2up_schematic.pdf`, `esp32_carrier_2up_pcb.pdf`
  - `plot_top.png/.svg`, `plot_bottom.svg`
  - `render_top.png`, `render_bottom.png`, `render_iso.png`
  - `esp32_carrier_2up.step`
  - `esp32_carrier_2up_gerbers.zip`: upload this one
- `fab/`: Gerbers (F/B Cu, Mask, Silkscreen, Edge.Cuts), `-PTH.drl`, `-NPTH.drl` (empty), drill maps
- `scripts/`: `gen_sch.py` → kicad-cli netlist → `gen_panel.py`; `check_panel.py` reports the clearances

## Bill of parts (for 2 carriers)

- 4 × female header 1×15, 2.54 mm
- 2 × male header 1×13, 2.54 mm
- 2 × male header 1×6, 2.54 mm

Snap the male headers from 1×40 strips.

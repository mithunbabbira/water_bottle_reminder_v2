# Independent trace / copper check
KiCad 10.0.5. Zones refilled in memory only. No board file was saved or edited.
Copper islands were built from geometry: track/via/pad/zone shapes colliding (clearance 0), not from net names. Net names were then compared with those islands and with the schematic netlist.

## 1. compact_single — copper geometry vs schematic
Pads 68, tracks+vias 116, zones 1. Shape API ok: True. Collisions found: pad-track 63, track-track 95, pad-zone 7, track-zone 9. Copper islands 39. Floating tracks (not touching any pad/zone island): 0.
**PASS — no shorts, no opens, no unconnected pin mixed into a named net.** Every named schematic net is one copper island, and no island mixes two named nets.
Pad net labels match the schematic netlist on every pad.
Every track’s net label matches a pad in its copper island.
### Header geometry (compact)
J101 pad1 (102.4, 102.4) pad15 (102.4, 137.96)  dy(15-1)=35.560 mm (should be +14*2.54=+35.56 if pad1 at antenna/top)
J102 pad1 (127.8, 102.4) pad15 (127.8, 137.96)  dy(15-1)=35.560 mm
Row spacing (J102.1.x - J101.1.x)=25.400 mm (DevKit rows are 25.4 mm)
Outline x=100.000..148.000 y=100.000..143.000  (48.000 x 43.000 mm)
J101 pad1 is 2.400 mm from top edge (ymin), 40.600 mm from bottom (ymax)
Pad1 is at the TOP (smaller y, antenna end): True
### HX711 headers (compact)  flipped=True layer=B.Cu / B.Cu
J103 (ESP side) pads 1-4: 1@(118.91, 109.76) net=/GND_A, 2@(116.37, 109.76) net=/IO32_HX_DT_A, 3@(113.83, 109.76) net=/IO33_HX_SCK_A, 4@(111.29, 109.76) net=/3V3_A
J104 (cell side) pads 1-6: 1@(121.45, 140.24) net=/LC_EP_A, 2@(118.91, 140.24) net=/LC_EN_A, 3@(116.37, 140.24) net=/LC_AN_A, 4@(113.83, 140.24) net=/LC_AP_A, 5@(111.29, 140.24) net=unconnected-(J104-Pin_5-Pad5), 6@(108.75, 140.24) net=unconnected-(J104-Pin_6-Pad6)
J103 left→right in TOP view (looking at front of PCB): VCC → SCK → DT → GND
J103 left→right in BOTTOM view (board flipped over Y, as you look at the underside): GND → DT → SCK → VCC
J104 left→right in TOP view: B+ → B- → A+ → A- → E- → E+
J104 left→right in BOTTOM view: E+ → E- → A- → A+ → B- → B+
Standard module parts-side 4-pin L→R is GND → DT → SCK → VCC. Bottom-view PCB matches: True
Standard module parts-side 6-pin L→R is E+ → E- → A- → A+ → B- → B+. Bottom-view PCB matches: True
J103 pitch ≈ 2.540 mm, y=[109.76]; J104 pitch ≈ 2.540 mm, y=[140.24]; row spacing=30.480 mm
### LED and buzzer pads (compact)
D101 pin 1 at (138.95, 103.3) net=/RGB_RK_A
D101 pin 2 at (141.109, 103.3) net=/3V3_A
D101 pin 3 at (143.268, 103.3) net=/RGB_GK_A
D101 pin 4 at (145.427, 103.3) net=/RGB_BK_A
D102 pin 1 at (133.3, 103.3) net=/GND_A  (KiCad LED: 1=K, 2=A)
D102 pin 2 at (135.84, 103.3) net=/LED_W_A_A  (KiCad LED: 1=K, 2=A)
BZ101 pin 1 at (135.0, 123.9) net=/IO26_BUZ_A  (KiCad buzzer: 1=+, 2=-)
BZ101 pin 2 at (142.6, 123.9) net=/GND_A  (KiCad buzzer: 1=+, 2=-)
J105 pads: pin1@(134.5, 137.5) net=/LC_EP_A, pin2@(137.0, 137.5) net=/LC_EN_A, pin3@(139.5, 137.5) net=/LC_AN_A, pin4@(142.0, 137.5) net=/LC_AP_A
J106 pads: pin1@(131.6, 132.0) net=/5V_A, pin2@(134.14, 132.0) net=/GND_A, pin3@(136.68, 132.0) net=/3V3_A, pin4@(139.22, 132.0) net=/IO13_SPARE_A, pin5@(141.76, 132.0) net=/IO4_SPARE_A, pin6@(144.3, 132.0) net=/IO16_SPARE_A
### Functional copper chains (compact_single)
| Function | Expected path | Copper |
|---|---|---|
| HX711 DT | GPIO32 (J101.6) | PASS (one copper island) |
| HX711 SCK | GPIO33 (J101.7) | PASS (one copper island) |
| HX711 VCC | 3V3 (J102.15) | PASS (one copper island) |
| HX711 GND | GND (J101.14 / J102.14) | PASS (one copper island) |
| White LED | GPIO25 (J101.8) → R104 → D102 anode; D102 cathode → GND | PASS (one copper island) |
| White LED anode net | R104.2 — D102.2 (A) | PASS (one copper island) |
| Buzzer + | GPIO26 (J101.9) → BZ101.1 (+) | PASS (one copper island) |
| RGB red | GPIO27 (J101.10) → R101 → D101.1 (RK); anode D101.2 → 3V3 | PASS (one copper island) |
| RGB red cathode net | R101.2 — D101.1 | PASS (one copper island) |
| RGB green | GPIO14 (J101.11) → R102 → D101.3 (GK) | PASS (one copper island) |
| RGB green cathode net | R102.2 — D101.3 | PASS (one copper island) |
| RGB blue | GPIO12 (J101.12) → R103 → D101.4 (BK), and R105.1 (10k DNP to GND) | PASS (one copper island) |
| RGB blue cathode net | R103.2 — D101.4 | PASS (one copper island) |
| Load cell E+ | J105.1 — J104.1 (E+) | PASS (one copper island) |
| Load cell E- | J105.2 — J104.2 (E-) | PASS (one copper island) |
| Load cell A- | J105.3 — J104.3 (A-) | PASS (one copper island) |
| Load cell A+ | J105.4 — J104.4 (A+) | PASS (one copper island) |
| Spare 5V | J106.1 — J101.15 (VIN) | PASS (one copper island) |
| Spare GND | J106.2 — GND | PASS (one copper island) |
| Spare 3V3 | J106.3 — J102.15 | PASS (one copper island) |
| Spare 13 | J106.4 — J101.13 (GPIO13) | PASS (one copper island) |
| Spare 4 | J106.5 — J102.11 (GPIO4) | PASS (one copper island) |
| Spare 16 | J106.6 — J102.10 (GPIO16) | PASS (one copper island) |

## 2. panel 4-up — copper geometry per copy vs the same schematic
### Copy A
Pads on whole panel 272, islands 156, issues 0, inter-copy short islands 0, floating tracks 0.
**PASS** for copy A: schematic nets are intact and this copy is not copper-shorted to another.
### Copy B
Pads on whole panel 272, islands 156, issues 0, inter-copy short islands 0, floating tracks 0.
**PASS** for copy B: schematic nets are intact and this copy is not copper-shorted to another.
### Copy C
Pads on whole panel 272, islands 156, issues 0, inter-copy short islands 0, floating tracks 0.
**PASS** for copy C: schematic nets are intact and this copy is not copper-shorted to another.
### Copy D
Pads on whole panel 272, islands 156, issues 0, inter-copy short islands 0, floating tracks 0.
**PASS** for copy D: schematic nets are intact and this copy is not copper-shorted to another.

## 3. Schematic-parity DRC (compact_single)

`kicad-cli pcb drc --severity-all --schematic-parity` on `bottle_compact.kicad_pcb` against `bottle_compact.kicad_sch`:

- 0 DRC violations
- 0 unconnected pads
- 0 schematic parity issues
- 0 footprint errors

Report: `compact_parity_drc.rpt`. The 4-up has no schematic, so parity DRC does not apply to it. Each copy’s copper islands were compared with this same netlist (refs 1xx / 2xx / 3xx / 4xx mapped back). 156 islands on the panel = 39 nets × 4 copies, and no island contains pads from two copies (the four GND pours do not touch).

## 4. HX711 upside-down mount

J103/J104 are on the back and flipped. The unique parts-out, 4-pin-to-J103, 6-pin-to-J104 insertion matches the usual opposite-edge module order (GND DT SCK VCC and E+ E− A− A+ B− B+) whether you flip the board left-to-right or over the USB edge. The silkscreen at each hole is the thing to follow. This is **not** a trace error.

GND pour is on B.Cu only (zone name “GND bottom”). Antenna keep-out is a rule area on F.Cu and B.Cu, no copper.

## 5. Verdict

**The traces are correct.** No open, no short, no net-label lie, no DevKit pad/GPIO mismatch, no HX711 pin-order error for a standard module mounted as the README says, no LED/buzzer polarity error against the schematic and firmware. I did not change any design file.

Assembly only (not copper bugs): use a common-anode RGB with the KiCad R–A–G–B pin order (longest lead = pad 2); leave R105 unfitted; match HX711 pin *names* to the back silk; the buzzer is driven directly from GPIO26 on this variant (no transistor).

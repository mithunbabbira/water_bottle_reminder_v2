# Direct-buzzer board vs previous KiCad bottle two-up (pcb/simple/panel_100_bottle/)

Validation run 2026-12-04, KiCad CLI 10.0.5. Board files were not modified by any check (all checks ran read-only; "strict" runs used a /tmp copy).

## Checks (new board)
- ERC: 0 violations. DRC + schematic parity (+ all track errors): 0 violations, 0 unconnected items, 0 parity issues, 0 footprint errors.
- Strict re-run in /tmp with every normally-ignored DRC check turned on (missing courtyard, via centering, footprint type/filter mismatch, ...): still 0 / 0 / 0. (ERC's 4 ignored checks are KiCad defaults and cannot be switched on from the project file.)
- Previous board: same results (0/0/0).
- kicad-mcp-pro 4.26.2, profile review, read-only, on a /tmp copy: validate_design PASS (DRC 0 + 0 unconnected, ERC 0), run_erc PASS, run_drc PASS (0 courtyard issues), validate_footprints_vs_schematic PASS (28 = 28 refs, none missing either way), sch_get_connectivity_graph matches the KiCad netlist. export_netlist / pcb_get_nets are not in the read-only surface (not run; KiCad CLI netlist used instead).

## Same
- All 28 remaining footprints are at identical positions/rotations/footprints (0 moved). Same silkscreen text. Same 100 x 100 mm outline (4 Edge.Cuts lines), centre CUT line at x=150, no mounting holes, no NPTH, same 5 zones (GND pour A/B, antenna keep-outs, cut keep-out).
- 72 of 82 nets are identical pin for pin on both copies: HX711 DT/SCK, load cell E+/E-/A-/A+, white LED (GPIO25 -> R104 -> D102), RGB (GPIO27/14/12 -> 470/100/100 -> cathodes, anode on 3V3), 3V3, spare header nets, DNP R105 on GPIO12 -> GND, and all unused-pin nets.

## Different
- Parts removed (both copies): Q101/Q201 NPN, R106/R206 1k, R107/R207 10k, D103/D203 1N4148. 36 -> 28 parts. No parts added, no values changed.
- Nets: 82 -> 78. Gone: BUZ_N_A/B, Q_B_A/B. Changed:
  - IO26_BUZ_A/B: was J101/J201 pin 9 -> R106/R206; now J101/J201 pin 9 -> BZ101/BZ201 pin 1 (+).
  - GND_A/B: lost Q101/Q201 emitter and R107/R207, gained BZ101/BZ201 pin 2 (-).
  - 5V_A/B: lost BZ pin 1 and D103/D203; now only DevKit VIN and spare header pin 1.
- Copper: NOT preserved. The generator re-ran Freerouting on copy A (then copied +50 mm to B), so almost every trace differs from the previous board, not only around the buzzer driver. 4 of 46 routed nets have identical copper (IO25_LED_W and RGB_RK, A and B). The rest were re-routed with the same connectivity. Totals (A+B): 284 -> 278 track segments, 10 -> 4 vias, ~2230 -> ~2132 mm of copper. DRC, parity, no-unconnected and the panel check (copper >= 1.5 mm from cut/edge, none in antenna keep-out, B identical to A) all pass on the new routing.

## Firmware (bottle/Config.h, Outputs.h) vs new netlist, both copies: all OK
GPIO32 -> HX711 DT, GPIO33 -> SCK, GPIO25 -> R -> white LED anode (cathode GND; HIGH = on), GPIO26 -> BZ + directly, BZ - -> GND (HIGH = on), GPIO27/14/12 -> 470/100/100 -> RGB R/G/B cathodes, RGB common anode (pin 2) on 3V3 (LOW = lit), HX711 VCC on 3V3, GND common, spare header 5V/GND/3V3/13/4/16.
Doc note: docs/HARDWARE_WIRING.md section 7.1 allows this direct hookup for a small buzzer; section 7.2 recommends a transistor/MOSFET for replicas. A 5 V rated buzzer on 3.3 V GPIO is quieter.

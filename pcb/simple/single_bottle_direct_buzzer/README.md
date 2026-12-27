# Bottle base, SINGLE board, direct buzzer (for Robu.in)

This is **one 50 x 100 mm bottle board**, not a panel. Robu cancelled order 3846997 because the uploaded Gerber was the 2-up (two copies in a 100 x 100 mm outline) and they do not accept customer panels. Upload `bottle_single_gerbers_direct_buzzer.zip` instead.

Derived from `../panel_100_bottle_direct_buzzer/` (the direct-buzzer two-up) by keeping **copy A, the left half**, and deleting everything else. The two-up folder was not modified (sha1 of all 73 files identical before and after). Nothing was committed, pushed or ordered.

## What is in the board
- Edge.Cuts: one rectangle (100,100)-(150,200) = **50 x 100 mm**. No V-cut, no mouse bites, no slots, no mounting holes. NPTH drill file is empty.
- Parts: BZ101, D101 (RGB, common anode on 3V3), D102 (white), J101-J106, R101 470 R / R102 100 G / R103 100 B / R104 100 W, R105 10k DNP (GPIO12 to GND). No NPN, no flyback diode.
- Direct buzzer: GPIO26 to BZ101 pad 1 (+), pad 2 (-) to GND.
- GND pour on the bottom (outline x 101.6-148.4) and the DevKit antenna keep-out, as on copy A of the two-up.
- Removed: all copy B parts, tracks, vias, zones, silkscreen; the CUT line and "CUT" text; the cut-line keep-out zone; the big "A"; the Cmts.User panel note; "COPY A" in the silk title (now "BOTTLE BASE v1").
- Net names still end in `_A` (for example `/GND_A`). They are only labels inside the files and do not appear on the board.

## Files
- `bottle_single_gerbers_direct_buzzer.zip` - order file: F/B Cu, F/B Mask, F/B Silkscreen, Edge.Cuts, PTH and NPTH drill, job file
- `fab/` - the same files unzipped, plus drill map PDFs
- `bottle_single.kicad_pcb / .kicad_sch / .kicad_pro` - KiCad 10 project (schematic contains copy A only)
- `render_top_single_direct_buzzer.png`, `render_bottom_single_direct_buzzer.png`
- `outputs/drc.rpt`, `outputs/erc.rpt`, `outputs/validation.txt`, `outputs/bottle_single.net`
- `scripts/make_single.py` (rebuilds the PCB/SCH/PRO from the two-up, read only), `scripts/validate_single.py`

## Checks (KiCad 10.0.5 CLI)
- DRC with schematic parity and all severities: 0 violations, 0 unconnected, 0 footprint errors, 0 parity issues. Copper-to-edge is checked at 1.5 mm; the copper nearest the right edge is 1.6 mm away (GND pour at x=148.4, edge at x=150).
- ERC: 0 errors, 0 warnings.
- Copper: 139 segments and 2 vias, identical to copy A of the two-up; GND bottom A fill identical (1 polygon, 2929 points).

Rebuild: `python3 scripts/make_single.py` then export with kicad-cli (see the commands in the final report / `outputs/`).

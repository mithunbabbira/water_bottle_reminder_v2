# Bottle base, compact board, 2 x 2 (4-up) panel

Four copies (A, B, C, D) of `../compact_single/` on one board. Nothing in `compact_single/` or any other folder was changed (sha1 of all 45 compact_single files before and after: identical, `outputs/compact_single_sha1_before.txt`).

**Panel: 99.0 x 94.0 mm, one Edge.Cuts rectangle (100,100)-(199,194).** 2 layers, 1.6 mm, GND pour on the bottom of each copy. No mounting holes, no slots, no routed tabs, no V-score.

## Layout
```
 +------------------+---+------------------+
 | A  antenna up    |   | B  antenna up    |   each board 48 x 43 mm
 |   (48 x 43)      | 3 |   (48 x 43)      |   vertical gap 8 mm (row 1 / row 2)
 +--- CUT ON LINE --+mm +--- CUT ON LINE --+   horizontal gap 3 mm (column 1 / column 2)
 | USB ends face this 8 mm gap              |
 +------------------+---+------------------+
 | C  rotated 180   |   | D  rotated 180   |
 |  antenna down    |   |  antenna down    |
 +------------------+---+------------------+
```
- A and B are the compact board as is. C and D are the same board rotated 180 degrees about its own centre.
- **DevKit overhang:** 5.7 mm at the antenna end and 2.8 mm at the USB end. With C/D rotated, the **antenna ends point out of the panel** (top for A/B, bottom for C/D) and the two **USB ends face the 8 mm gap**, so they use 2.8 + 2.8 = 5.6 mm of it and leave **2.4 mm clear** even if the panel is assembled before cutting. The 3 mm column gap needs nothing (the DevKit sits inside the 48 mm width).
- Copper is at least 1.5 mm from every board edge, so the cut line has 1.5 mm + the gap strip on each side.
- Silkscreen on both sides: CUT lines (0.2 mm) down the centre of the column gap and across the centre of the row gap, "CUT ON LINE" / "USB ENDS FACE THIS GAP" / panel size text, and a big letter A, B, C or D next to each buzzer (rotated with the board).

## Cutting
Cut on the two silk lines with a fine saw, a flush cutter plus file, or a small shear: one cut down the 3 mm column gap, one across the 8 mm row gap. The gap strips are scrap. Cutting through the middle of the 3 mm strip leaves 1.5 mm of bare FR4 on each board's edge; file it flush. Do not cut inside the 1.5 mm copper margin.

V-score is possible only for the column line (a 3 mm gap with a V-score at each of its two edges, or at its centre; the fab decides). The row line has the 8 mm gap for the DevKit ends, so it would need two V-scores or a routed slot. Not built: V-score lines would have to go on Edge.Cuts or a mechanical layer, and many fabs treat that as a "customer panel" with extra fees. The main version is the plain outline with silkscreen cut lines.

## Ordering notes
- **Robu.in rejected a customer panel (order 3846997 was cancelled, refunded).** This file would be rejected by them too. Do not send it to Robu.
- Tell the fab it is **5 pcs, single design, 99 x 94 mm, "Single PCB" / one design repeated 4 times, cut by customer with silkscreen lines**. Fabs that price by area (Lion Circuits, TNTPCB, PCBPower) give no saving over four times the single board. Flat-price fabs (CircuitForge, WHYPCB, JLCPCB-based) do, if they accept it. See `/workspace/bottle-pcb/panel_4up/quotes/QUOTES.md` on the box for the numbers.

## Verification (outputs/)
- `outputs/drc.rpt`: **0 violations, 0 unconnected, 0 footprint errors** (KiCad 10.0.5, all severities). DRC was run without schematic parity because the panel has no schematic; the single-board schematic is `../compact_single/bottle_compact.kicad_sch` and the netlist comparison below replaces parity.
- `outputs/verify.txt` (`scripts/verify_panel.py`): each copy against `../compact_single/bottle_compact.kicad_pcb`: 39 nets each (same net names except the _A suffix becoming _B/_C/_D, and refs 1xx becoming 2xx/3xx/4xx), the same pad-to-net grouping (68 of 68 pads on a net), all 116 tracks and vias identical in position, width, layer and net, and every footprint (value, footprint, side, every pad position) identical. 56 footprints, 464 tracks and vias, 8 zones in total.
- Ref designators: A = 1xx (unchanged), B = 2xx, C = 3xx, D = 4xx. The 10k R105 (DNP) is R105 / R205 / R305 / R405.

## Files
- `bottle_4up_gerbers.zip`: F/B Cu, F/B Mask, F/B Silkscreen, Edge.Cuts, PTH and NPTH drill, job file (the `fab/` folder is the unzipped copy)
- `bottle_4up.kicad_pcb / .kicad_pro`
- `render_top_4up.png`, `render_bottom_4up.png`, `render_3d_4up.png`
- `scripts/gen_panel.py` (builds the panel from `scripts/source_compact.kicad_pcb`, a copy of the compact board), `scripts/verify_panel.py`

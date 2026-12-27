# Bottle base 2-up, HeyPCB version (100 x 100 mm)

HeyPCB project: https://heypcb.ai/p/78bf4c450a9c (bottle_2up_heypcb)

Built by hand with HeyPCB's free design tools to match `../panel_100_bottle/` (the KiCad version), then autorouted by HeyPCB.
Same parts, same positions (KiCad coordinates minus 100 mm), same firmware pins. Copy A left, copy B right (+50 mm, not mirrored).
Silkscreen CUT line at x = 50 mm. No V-cut, slots, mouse bites or holes (NPTH drill file is empty).

## Files
- `bottle_2up_heypcb_gerbers.zip` – Gerbers + drill (+ BOM/CPL that HeyPCB adds) – the file to order from
- `bottle_2up_heypcb_kicad.zip` / `kicad/` – the KiCad project HeyPCB exported (open in KiCad 10)
- `outputs/bottle_2up_heypcb_schematic.pdf` – schematic
- `outputs/heypcb_top.png` – HeyPCB top view; `outputs/render_top.png`, `render_bottom.png` – KiCad 3D renders
- `outputs/drc.rpt`, `outputs/erc.rpt` – KiCad DRC/ERC on the exported board

## Checks
- HeyPCB DRC: 0 errors, 0 unconnected, 44 warnings (silk only).
- KiCad 10 DRC on the export: 0 errors, 0 unconnected, 53 warnings – all silkscreen:
  28 text smaller than 1.0 mm (0.8-0.9 mm pin labels), 21 silk touching keep-out outlines / J105 outline touching the DevKit outline, 4 silk clipped in the antenna keep-out.
- ERC: 0 errors, 0 warnings.

## Differences from the KiCad version
- DevKit is HeyPCB's curated DOIT DevKit V1 footprint (2x15, 25.4 mm rows). Its pad 1 is VIN (USB end); the net mapping is identical.
- Tracks are HeyPCB's autoroute, 0.6 mm power / 0.4 mm signal, 0.2 mm clearance, 0.8/0.4 mm vias. The two copies are routed separately (same nets, not a copy-paste).
- GND pour on the bottom of each half; copper kept 1.5 mm off the cut line and the outer edge; antenna area copper-free.
- No per-pin DevKit labels on the silkscreen (the KiCad version labels the DevKit pads).
- Header labels: J*06 "POWER": VIN 5V, GND, 3V3, IO13, IO4, IO16. J*03: GND DT SCK VCC. J*04: E+ E- A- A+ B- B+.
- HeyPCB's DevKit outline ends ~1.8 mm lower at the USB end than the KiCad version assumed, so the JST load-cell
  connector (J*05) touches the DevKit outline. Check your DevKit length before fitting J*05.

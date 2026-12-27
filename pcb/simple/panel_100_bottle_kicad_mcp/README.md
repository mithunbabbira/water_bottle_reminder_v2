# Bottle two-up — checked with kicad-mcp-pro

This folder is a copy of `../panel_100_bottle/` (the recommended KiCad bottle two-up),
checked with the KiCad MCP server from the JLCPCB guide
"KiCad MCP: how to design a PCB with Claude Code": **kicad-mcp-pro 4.26.2**
(`uvx kicad-mcp-pro serve --transport stdio`), driven by a small local stdio MCP client
(`mcp_check/mcp_client.py`). KiCad CLI 10.0.5. No MCP server was added to any app account.

**Result: nothing needed fixing. The board, schematic, netlist and gerbers here are
byte-identical to `../panel_100_bottle/`.** The original README is kept as
`README_original_bottle_2up.md` (same text as the original folder's README.md).

## What the MCP server checked
Profiles: `review` + `readonly` (25 tools), then `full` + `readonly` (129 tools) for exports.
KiCad IPC (live GUI) was not running, so the server used its file-backed parser plus kicad-cli.
Tools called: kicad_get_project_info, kicad_get_version, kicad_get_server_info,
pcb_get_board_summary, pcb_get_nets, pcb_get_stackup, pcb_visual_qa, sch_get_symbols,
sch_get_connectivity_graph, sch_visual_qa, run_erc, run_drc, validate_design,
validate_footprints_vs_schematic, lib_verify_component_contract (D101, D102, D103, BZ101, Q101,
J101, J102, J103, D201, BZ201, Q201), dfm_run_manufacturer_check, project_quality_gate,
export_netlist, export_3d_render (top and bottom).

| Check | Result |
|---|---|
| ERC (MCP run_erc, and kicad-cli) | 0 violations |
| DRC (MCP run_drc, and kicad-cli with schematic parity) | 0 violations, 0 unconnected, 0 parity issues |
| Footprints vs schematic | PASS, 36/36 |
| Symbol pin ↔ footprint pad contract (RGB, LED, 1N4148, buzzer, NPN, headers) | PASS for all checked |
| Netlist exported by MCP vs `outputs/bottle_2up.net` | identical (only date/tool/source path differ), 82 nets |
| Netlist vs firmware `bottle/Config.h` intent, both copies | 40/40 checks match (`mcp_check/netlist_comparison.txt`) |

Firmware pins confirmed on both copies: HX711 DT GPIO32 / SCK GPIO33; white LED GPIO25 → 100 Ω →
LED, cathode to GND (HIGH = on); buzzer GPIO26 → 1k → NPN base, 10k base pull-down, NPN emitter
to GND, collector to buzzer −, buzzer + on 5 V (VIN), 1N4148 across the buzzer; RGB is
**common anode**, pin 2 on 3V3, R GPIO27 (470 Ω), G GPIO14 (100 Ω), B GPIO12 (100 Ω),
LOW = lit; R105/R205 10k on GPIO12 is DNP; spare header has 5 V, GND, 3V3, IO13, IO4, IO16.
The DevKit pin order assumes a 30-pin DOIT ESP32 DevKit V1 (check your module's labels).

## Warnings from the MCP server, and why nothing was changed
- `pcb_visual_qa`: J101/J102/J201/J202/J105 "extend outside the board outline", and the
  DevKit headers "overlap" the resistors. These are false positives from its body estimate:
  courtyard, fab and silk of all those parts stay inside the 100 × 100 mm outline (closest
  is J105 silk at x = 101.99 mm vs edge at 100), and KiCad DRC courtyard checks are clean.
- `project_quality_gate`: FAIL only on its "connector should sit near a board edge" rule
  (J103, J106, J203, J204 at 10.7 mm; J205 at 37.8 mm, because it sits beside the centre cut).
  That's a layout preference, not an error. Schematic gate PASS.
- `sch_visual_qa`: 6 cosmetic label overlaps in the schematic (R105/R205 value text, D101/D201
  fields). Cosmetic only.
- `dfm_run_manufacturer_check`: could not read copper/track data without a live KiCad session.
  (The KiCad DRC rules in this project were already set for JLCPCB.)

## Files
- `render_top_kicad_mcp.png`, `render_bottom_kicad_mcp.png`: rendered by MCP export_3d_render.
- `mcp_check/out/`: MCP outputs (netlist.net, erc_report.json, drc_report.json, gate JSONs, 3d/).
- `mcp_check/erc_kicadcli.rpt`, `mcp_check/drc_kicadcli.rpt`: text reports from kicad-cli.
- `mcp_check/review_*.txt`, `mcp_check/full_*.txt`: raw output of each MCP tool call.
- `mcp_check/tools_*.txt`: tool lists per profile. `mcp_check/compare_netlist.py`: the pin check.
- `outputs/bottle_2up_gerbers.zip`: same gerbers as the original folder (checksum identical);
  use either one.

Re-run: `uv run --no-project --with mcp python mcp_check/mcp_client.py review readonly call run_drc '{}'`

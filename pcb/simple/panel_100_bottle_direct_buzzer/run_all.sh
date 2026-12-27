#!/bin/bash
# Rebuild everything: schematic -> netlist -> copy-A route (Freerouting) -> 2-up board -> checks -> outputs
set -e
cd "$(dirname "$0")"
KPY=/Applications/KiCad/KiCad.app/Contents/Frameworks/Python.framework/Versions/3.9/bin/python3
KC=/Applications/KiCad/KiCad.app/Contents/MacOS/kicad-cli
FR=${FREEROUTING_JAR:-/tmp/fr/freerouting-2.1.0.jar}
$KPY scripts/gen_sch.py >/dev/null
$KC sch erc --severity-all -o outputs/erc.rpt bottle_2up.kicad_sch 2>/dev/null | grep -i violations
$KC sch export netlist -o outputs/bottle_2up.net bottle_2up.kicad_sch 2>/dev/null
if [ "$1" != "noroute" ]; then
  $KPY scripts/gen_board.py route 2>&1 | grep -v -i "fontconfig\|assert"
  (cd route && java -Djava.awt.headless=true -jar "$FR" -de copyA.dsn -do copyA.ses -mp 40 --gui.enabled=false > freerouting.log 2>&1; grep "Auto-router pass" freerouting.log | tail -1)
  $KPY scripts/import_ses.py 2>&1 | grep -v -i "fontconfig\|assert"
fi
$KPY scripts/gen_board.py final 2>&1 | grep -v -i "fontconfig\|assert"
$KC pcb drc --severity-all --schematic-parity -o outputs/drc.rpt bottle_2up.kicad_pcb 2>/dev/null | grep -i "found"
$KPY scripts/check_panel.py 2>&1 | grep -v assert > outputs/panel_check.txt; cat outputs/panel_check.txt
rm -rf fab && mkdir -p fab
$KC pcb export gerbers --layers F.Cu,B.Cu,F.Mask,B.Mask,F.Silkscreen,B.Silkscreen,Edge.Cuts --subtract-soldermask -o fab/ bottle_2up.kicad_pcb 2>/dev/null | tail -1
$KC pcb export drill --format excellon --excellon-separate-th --generate-map --map-format pdf -o fab/ bottle_2up.kicad_pcb 2>/dev/null | tail -1
(cd fab && rm -f ../outputs/bottle_2up_gerbers.zip && zip -q ../outputs/bottle_2up_gerbers.zip *.g* *.drl)
$KC pcb export pdf --layers F.Cu,B.Cu,F.Silkscreen,Edge.Cuts,F.Fab --mode-separate -o outputs/bottle_2up_pcb.pdf bottle_2up.kicad_pcb 2>/dev/null | tail -1 || true
$KC sch export pdf -o outputs/bottle_2up_schematic.pdf bottle_2up.kicad_sch 2>/dev/null | tail -1
$KC sch export bom --fields 'Reference,Value,Footprint,${QUANTITY},${DNP}' --group-by Value,Footprint -o outputs/bottle_2up_bom.csv bottle_2up.kicad_sch 2>/dev/null | tail -1
$KC pcb render --side top --width 2400 --height 2400 --quality high -o outputs/render_top.png bottle_2up.kicad_pcb 2>/dev/null | tail -1
$KC pcb render --side bottom --width 1600 --height 1600 -o outputs/render_bottom.png bottle_2up.kicad_pcb 2>/dev/null | tail -1

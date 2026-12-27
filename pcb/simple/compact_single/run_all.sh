#!/bin/bash
# Rebuild: strip bottle_single to footprints -> place -> Freerouting -> import -> final board -> checks -> outputs
set -e; cd "$(dirname "$0")"
KPY=/Applications/KiCad/KiCad.app/Contents/Frameworks/Python.framework/Versions/3.9/bin/python3
KC=/Applications/KiCad/KiCad.app/Contents/MacOS/kicad-cli
FR=${FREEROUTING_JAR:-/tmp/fr/freerouting-2.1.0.jar}
python3 scripts/strip_base.py
$KPY scripts/gen_compact.py place 2>&1 | grep -v -i "fontconfig\|assert\|swig\|Debug"
if [ "$1" != "noroute" ]; then
  (cd route && rm -f compact_route.ses && java -Djava.awt.headless=true -jar "$FR" -de compact_route.dsn -do compact_route.ses -mp 100 --gui.enabled=false > freerouting.log 2>&1; grep "Auto-router pass" freerouting.log | tail -1)
fi
$KPY scripts/import_ses.py 2>&1 | grep -v -i "fontconfig\|assert\|swig\|Debug"
$KPY scripts/gen_compact.py final 2>&1 | grep -v -i "fontconfig\|assert\|swig\|Debug"
$KC sch erc --severity-all -o outputs/erc.rpt bottle_compact.kicad_sch 2>/dev/null | grep -i violations
$KC pcb drc --severity-all --schematic-parity -o outputs/drc.rpt bottle_compact.kicad_pcb 2>/dev/null | grep -i found
$KC sch export netlist -o outputs/bottle_compact.net bottle_compact.kicad_sch 2>/dev/null
$KC sch export netlist -o /tmp/bottle_single_ref.net ../single_bottle_direct_buzzer/bottle_single.kicad_sch 2>/dev/null
python3 scripts/compare_connectivity.py /tmp/bottle_single_ref.net outputs/bottle_compact.net > outputs/CONNECTIVITY.md; head -8 outputs/CONNECTIVITY.md
rm -rf fab && mkdir fab
$KC pcb export gerbers --layers F.Cu,B.Cu,F.Mask,B.Mask,F.Silkscreen,B.Silkscreen,Edge.Cuts --subtract-soldermask -o fab/ bottle_compact.kicad_pcb 2>/dev/null | tail -1
$KC pcb export drill --format excellon --excellon-separate-th --generate-map --map-format pdf -o fab/ bottle_compact.kicad_pcb 2>/dev/null | tail -1
(cd fab && rm -f ../bottle_compact_gerbers.zip && zip -q ../bottle_compact_gerbers.zip *.g* *.drl)
$KC pcb render --side top --width 1800 --height 1650 --quality high -o render_top_compact.png bottle_compact.kicad_pcb 2>/dev/null | tail -1
$KC pcb render --side bottom --width 1800 --height 1650 --quality high -o render_bottom_compact.png bottle_compact.kicad_pcb 2>/dev/null | tail -1
$KC pcb render --side top --perspective --rotate "-40,0,25" --zoom 0.9 --width 1800 --height 1400 --quality high -o render_3d_compact.png bottle_compact.kicad_pcb 2>/dev/null | tail -1

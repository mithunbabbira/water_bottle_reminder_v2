"""route/base.kicad_pcb = bottle_single.kicad_pcb with only the footprints kept (no tracks, vias, zones, board graphics)."""
import os,sys
HERE=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,HERE); import sexp
SRC=os.path.join(HERE,'..','..','single_bottle_direct_buzzer','bottle_single.kicad_pcb')
t=sexp.parse(open(SRC).read())[0]
assert '\\' not in open(SRC).read()
keep=[e for e in t if not (isinstance(e,list) and e[0] in('segment','via','zone','gr_line','gr_text','gr_rect','gr_poly','gr_arc','gr_circle'))]
open(os.path.join(HERE,'..','route','base.kicad_pcb'),'w').write(sexp.dump(keep)+'\n')
print('removed',len(t)-len(keep))

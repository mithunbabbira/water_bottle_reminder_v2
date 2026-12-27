"""Derive the single 50 x 100 mm bottle board (copy A only) from the direct-buzzer two-up.
Reads ../../panel_100_bottle_direct_buzzer/bottle_2up.* (read only), writes bottle_single.* here."""
import sys, os, json
HERE=os.path.dirname(os.path.abspath(__file__))
SRC=os.path.normpath(os.path.join(HERE,'..','..','panel_100_bottle_direct_buzzer'))
OUT=os.path.normpath(os.path.join(HERE,'..'))
sys.path.insert(0,HERE)
import sexp
from sexp import Sym, find, find1

def num(x): return float(x)
def ref_of(fp):
    return [p for p in fp if isinstance(p,list) and p[0]=='property' and p[1]=='Reference'][0][2]
def lay(e): return find1(e,'layer')[1]

# ---------------- PCB ----------------
B_REFS={'BZ201','D201','D202','J201','J202','J203','J204','J205','J206','R201','R202','R203','R204','R205'}
t=sexp.parse(open(os.path.join(SRC,'bottle_2up.kicad_pcb')).read())[0]
new=[]; log={'removed':{}}
def rm(k): log['removed'][k]=log['removed'].get(k,0)+1
for e in t:
    if not isinstance(e,list): new.append(e); continue
    k=e[0]
    if k=='footprint':
        r=ref_of(e)
        if r in B_REFS: rm('footprint '+r); continue
    elif k in('segment','via'):
        n=find1(e,'net')
        nn=n[1] if n else ''
        if nn.endswith('_B'): rm(k+' B'); continue
        x=[num(find1(e,'start')[1]),num(find1(e,'end')[1])] if k=='segment' else [num(find1(e,'at')[1])]
        assert max(x)<150, (k,x)
    elif k=='zone':
        nm=find1(e,'name')[1]
        if nm.endswith(' B') or nm.startswith('cut line'): rm('zone '+nm); continue
    elif k=='gr_line':
        s=find1(e,'start'); en=find1(e,'end')
        xs=[num(s[1]),num(en[1])]; l=lay(e)
        if l=='Edge.Cuts':
            # (100,100)-(200,100) ; (100,200)-(100,100) ; (200,100)-(200,200) ; (200,200)-(100,200)  -> right edge at x=150
            for p in (s,en):
                if num(p[1])==200: p[1]=Sym('150')
            new.append(e); continue
        if min(xs)>=150 or max(xs)==150 and min(xs)==150:
            rm('gr_line '+l); continue
    elif k=='gr_text':
        at=find1(e,'at'); x=num(at[1]); l=lay(e); txt=e[1]
        if l=='Cmts.User': rm('gr_text Cmts.User'); continue
        if txt=='CUT': rm('gr_text CUT '+l); continue
        if x>150: rm('gr_text B '+txt); continue
        if txt=='A' and l=='F.SilkS': rm('gr_text big A'); continue
        if txt=='BOTTLE BASE v1   COPY A': e[1]='BOTTLE BASE v1'; log['renamed']='BOTTLE BASE v1   COPY A -> BOTTLE BASE v1'
    new.append(e)
open(os.path.join(OUT,'bottle_single.kicad_pcb'),'w').write(sexp.dump(new)+'\n')
json.dump(log,open(os.path.join(OUT,'scripts','make_single.log.json'),'w'),indent=1,sort_keys=True)
print(json.dumps(log,indent=1,sort_keys=True))

# ---------------- project ----------------
p=json.load(open(os.path.join(SRC,'bottle_2up.kicad_pro')))
p['meta']['filename']='bottle_single.kicad_pro'
p['net_settings']['netclass_patterns']=[q for q in p['net_settings']['netclass_patterns'] if not q['pattern'].endswith('_B')]
json.dump(p,open(os.path.join(OUT,'bottle_single.kicad_pro'),'w'),indent=2); open(os.path.join(OUT,'bottle_single.kicad_pro'),'a').write('\n')

# ---------------- schematic ----------------
txt=open(os.path.join(SRC,'bottle_2up.kicad_sch')).read().replace('(project "bottle_2up"','(project "bottle_single"')
s=sexp.parse(txt)[0]
def ys(e):
    if e[0]=='wire':
        return [float(q[2]) for q in find(find1(e,'pts'),'xy')]
    return [float(find1(e,'at')[2])]
keep=[]; rem={}
for e in s:
    if isinstance(e,list) and e[0] in('wire','label','text','no_connect','symbol'):
        if max(ys(e))>200: rem[e[0]]=rem.get(e[0],0)+1; continue
        if e[0]=='text' and e[1].startswith('COPY A'):
            e[1]='Bottle base single board, 50 x 100 mm (one copy only).'
        elif e[0]=='text' and e[1].startswith('Bottle base, 2-up'):
            e[1]=('Bottle base, single 50 x 100 mm board. 30-pin ESP32 DevKit V1 (ESP32-WROOM-32) soldered into J101/J102 (rows 25.4 mm apart),\n'
                  'RGB LED (common anode, LOW = lit) GPIO27/14/12, white LED GPIO25 (HIGH = on), active buzzer direct from GPIO26 to GND (HIGH = on, no driver),\n'
                  'HX711 module on J103 (GND DT SCK VCC) + J104 (E+ E- A- A+ B- B+), load cell on J105, spare header J106.  5 V = DevKit VIN, 3V3 = DevKit 3V3 regulator.\n'
                  'R105 (10k GPIO12 pull-down) is DNP: GPIO12 is a boot strap, do not fit a pull-up.')
    keep.append(e)
for e in keep:
    if isinstance(e,list) and e[0]=='title_block':
        find1(e,'title')[1]='Smart bottle base - ESP32 DevKit + RGB/white LED, buzzer, HX711 - single 50 x 100 mm board'
print('schematic removed',rem)
out=sexp.dump(keep)
# sexp.dump escapes backslash in the multi-line text; restore real \n escapes
out=out.replace('\\\\n','\\n')
open(os.path.join(OUT,'bottle_single.kicad_sch'),'w').write(out+'\n')

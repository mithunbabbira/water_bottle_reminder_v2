"""Prove bottle_compact has the same circuit as bottle_single: schematic netlists and PCB pad->net maps."""
import sys,os,subprocess
HERE=os.path.dirname(os.path.abspath(__file__)); ROOT=os.path.join(HERE,'..'); sys.path.insert(0,HERE); import sexp
from sexp import find,find1
SINGLE=os.path.join(ROOT,'..','single_bottle_direct_buzzer')
def netlist(p):
    t=sexp.parse(open(p).read())[0]
    nets={find1(n,'name')[1]:sorted((find1(nd,'ref')[1],find1(nd,'pin')[1]) for nd in find(n,'node')) for n in find(find1(t,'nets'),'net')}
    comps={find1(c,'ref')[1]:(find1(c,'value')[1],find1(c,'footprint')[1]) for c in find(find1(t,'components'),'comp')}
    return nets,comps
def padnets(p):
    t=sexp.parse(open(p).read())[0]; out={}
    for fp in find(t,'footprint'):
        ref=[q for q in fp if isinstance(q,list) and q[0]=='property' and q[1]=='Reference'][0][2]
        for pd in find(fp,'pad'):
            n=find1(pd,'net'); out[(ref,pd[1])]=(n[1] if n else None)
        out[(ref,'_fp')]=fp[1]
    return out
a_n,a_c=netlist(sys.argv[1]); b_n,b_c=netlist(sys.argv[2])
lines=['# Connectivity: bottle_compact vs bottle_single','']
lines.append('## Schematic netlist (kicad-cli sch export netlist)')
lines.append(f'- nets: single {len(a_n)}, compact {len(b_n)}; identical net names and pin members: **{a_n==b_n}**')
lines.append(f'- components: single {len(a_c)}, compact {len(b_c)}; identical refs, values, footprints: **{a_c==b_c}**')
for k in sorted(set(a_n)|set(b_n)):
    if a_n.get(k)!=b_n.get(k): lines.append(f'  - DIFF {k}: {a_n.get(k)} vs {b_n.get(k)}')
pa=padnets(os.path.join(SINGLE,'bottle_single.kicad_pcb')); pb=padnets(os.path.join(ROOT,'bottle_compact.kicad_pcb'))
lines.append('');lines.append('## PCB pad -> net map (every pad of every footprint)')
lines.append(f'- pads+footprint ids: single {len(pa)}, compact {len(pb)}; identical: **{pa==pb}**')
for k in sorted(set(pa)|set(pb)):
    if pa.get(k)!=pb.get(k): lines.append(f'  - DIFF {k}: {pa.get(k)} vs {pb.get(k)}')
lines.append('');lines.append('## Nets (compact)')
for k in sorted(b_n):
    if not k.startswith('unconnected'): lines.append(f'- `{k}`: '+', '.join(f'{r}.{p}' for r,p in b_n[k]))
lines.append(f'- plus {sum(1 for k in b_n if k.startswith("unconnected"))} single-pin "unconnected-" nets (unused DevKit/HX711 pins), same as bottle_single')
print('\n'.join(lines))

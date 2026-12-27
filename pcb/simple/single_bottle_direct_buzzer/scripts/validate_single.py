import sys,os,re,glob,zipfile
HERE=os.path.dirname(os.path.abspath(__file__)); OUT=os.path.normpath(os.path.join(HERE,'..'))
SRC=os.path.normpath(os.path.join(OUT,'..','panel_100_bottle_direct_buzzer'))
sys.path.insert(0,HERE); import sexp
from sexp import find,find1
def load(p): return sexp.parse(open(p).read())[0]
a=load(os.path.join(SRC,'bottle_2up.kicad_pcb')); b=load(os.path.join(OUT,'bottle_single.kicad_pcb'))
def ref(fp): return [p for p in fp if isinstance(p,list) and p[0]=='property' and p[1]=='Reference'][0][2]
print('footprints:',sorted(ref(e) for e in b if isinstance(e,list) and e[0]=='footprint'))
def items(t,k): return [e for e in t if isinstance(e,list) and e[0]==k]
def sig(e):
    d={'start':find1(e,'start')[1:],'end':find1(e,'end')[1:],'layer':find1(e,'layer')[1],'width':find1(e,'width')[1],'net':find1(e,'net')[1]} if e[0]=='segment' else {'at':find1(e,'at')[1:],'size':find1(e,'size')[1],'drill':find1(e,'drill')[1],'layers':find1(e,'layers')[1:],'net':find1(e,'net')[1]}
    return repr(sorted((k,tuple(map(str,v)) if isinstance(v,list) else str(v)) for k,v in d.items()))
for k in('segment','via'):
    srcA=[e for e in items(a,k) if find1(e,'net')[1].endswith('_A')]
    srcB=[e for e in items(a,k) if find1(e,'net')[1].endswith('_B')]
    new=items(b,k)
    sa={sig(e) for e in srcA}; sn={sig(e) for e in new}
    print(f'{k}: two-up total {len(items(a,k))} (A {len(srcA)}, B {len(srcB)}); single {len(new)}; identical geometry to A: {sa==sn}; B nets left: {sum(find1(e,"net")[1].endswith("_B") for e in new)}')
zs=lambda t:[(find1(z,'name')[1],find1(z,'net')[1] if find1(z,'net') else None,[ (p[1],p[2]) for p in find1(find1(z,'polygon'),'pts')[1:]]) for z in items(t,'zone')]
print('zones two-up:',[z[0] for z in zs(a)]); print('zones single:',zs(b))
def fillstats(t,name):
    z=[z for z in items(t,'zone') if find1(z,'name')[1]==name][0]
    fp=find(z,'filled_polygon'); return len(fp), sum(len(find1(f,'pts')[1:]) for f in fp)
print('GND bottom A fill (polys, pts): two-up',fillstats(a,'GND bottom A'),'single',fillstats(b,'GND bottom A'))
print('Edge.Cuts:',[(find1(e,'start')[1:],find1(e,'end')[1:]) for e in items(b,'gr_line') if find1(e,'layer')[1]=='Edge.Cuts'])
print('other edge items (arcs/rects/polys):',[e[0] for e in b if isinstance(e,list) and e[0] in('gr_rect','gr_arc','gr_poly','gr_circle')])
print('layers with CUT/COPY/2-up text in pcb:',[ (find1(e,'layer')[1],e[1]) for e in items(b,'gr_text') if re.search('CUT|COPY|2-up|panel',e[1],re.I)])
print('fp text w/ COPY/CUT:',[ref(e) for e in items(b,'footprint') if re.search('COPY|CUT',sexp.dump(e))])
# gerbers
z=zipfile.ZipFile(os.path.join(OUT,'bottle_single_gerbers_direct_buzzer.zip'))
for n in z.namelist():
    s=z.read(n).decode('latin1')
    if n.endswith('.drl'):
        xs=[float(m) for m in re.findall(r'X(-?[\d.]+)',s)]; ys=[float(m) for m in re.findall(r'Y(-?[\d.]+)',s)]
    elif n.endswith('.gbrjob'): continue
    else:
        xs=[int(m)/1e6 for m in re.findall(r'^X(-?\d+)',s,re.M)]+[int(m)/1e6 for m in re.findall(r'(?<=[DG0-9\*])X(-?\d+)Y',s)]
        xs=[int(m)/1e6 for m in re.findall(r'X(-?\d+)Y-?\d+D0',s)]; ys=[-int(m)/1e6 for m in re.findall(r'X-?\d+Y(-?\d+)D0',s)]
    refs=set(re.findall(r'%TO\.C,([A-Z]+\d+)\*?%',s)); nets=set(re.findall(r'%TO\.N,([^*%]+)',s))
    badref=[r for r in refs if re.match(r'(BZ|D|J|R)2\d\d',r)]; badnet=[n_ for n_ in nets if n_.endswith('_B')]
    print(f'{n}: X {min(xs):.3f}..{max(xs):.3f} Y {min(ys):.3f}..{max(ys):.3f}' if xs else n+': no coords', '| refs',sorted(refs)[:40] if 'Silk' not in n else len(refs),'| copy-B refs',badref,'| _B nets',badnet,'| "CUT" strings', len(re.findall('CUT',s)))

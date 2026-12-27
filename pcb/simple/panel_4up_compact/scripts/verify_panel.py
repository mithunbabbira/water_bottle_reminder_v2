"""Compare each copy of bottle_4up.kicad_pcb with ../compact_single/bottle_compact.kicad_pcb: pad->net partition, net names, tracks/vias geometry."""
import os,re,sys,pcbnew
HERE=os.path.dirname(os.path.abspath(__file__)); OUT=os.path.abspath(os.path.join(HERE,'..'))
T=pcbnew.ToMM
M=pcbnew.FromMM
BW,BH=48.0,43.0; GX,GY=3.0,8.0; X0,Y0=100.0,100.0
COPIES={'A':(0,0,0),'B':(1,0,0),'C':(0,1,180),'D':(1,1,180)}
ref=pcbnew.LoadBoard(os.path.join(OUT,'..','compact_single','bottle_compact.kicad_pcb'))
pan=pcbnew.LoadBoard(os.path.join(OUT,'bottle_4up.kicad_pcb'))
dig={'A':'1','B':'2','C':'3','D':'4'}
def oref(r,c): return re.sub(r'^([A-Z]+)'+dig[c]+r'(\d\d)$',lambda m:m.group(1)+'1'+m.group(2),r)
def part(board,c=None,filt=None):
    nets={}
    for f in board.GetFootprints():
        r=f.GetReference()
        if c is not None:
            if not re.match(r'^[A-Z]+'+dig[c]+r'\d\d$',r): continue
            r=oref(r,c)
        for p in f.Pads():
            nets.setdefault(p.GetNetname(),set()).add((r,p.GetNumber()))
    return nets
def canon(nets,c):
    out={}
    for n,s in nets.items():
        if c:
            if n.startswith('/') and n.endswith('_'+c): n=n[:-1]+'A'
            m=re.match(r'^unconnected-\(([A-Z]+)'+dig[c]+r'(\d\d)-(.*)\)$',n)
            if m: n='unconnected-(%s1%s-%s)'%(m.group(1),m.group(2),m.group(3))
        out[n]=frozenset(s)
    return out
R=canon(part(ref),None)
ok=True
print('source: %d nets (named+unconnected, excluding empty), pads on nets %d'%(len([n for n in R if n]),sum(len(s) for n,s in R.items() if n)))
def ptkey(x,y,c,col,row,rot):
    # map panel coord back to source coords
    x-=M(col*(BW+GX)); y-=M(row*(BH+GY))
    if rot: x=M(2*X0+BW)-x; y=M(2*Y0+BH)-y
    return (x,y)
def geo(board,c=None):
    s=set()
    for t in board.GetTracks():
        a=(t.GetStart().x,t.GetStart().y); b=(t.GetEnd().x,t.GetEnd().y)
        if c: 
            col,row,rot=COPIES[c]
            a=ptkey(*a,c,col,row,rot); b=ptkey(*b,c,col,row,rot)
            # skip tracks belonging to other copies
        n=t.GetNetname()
        s.add((t.GetClass(),tuple(sorted([a,b])),t.GetLayerName(),t.GetWidth(),canon({n:set()},c).popitem()[0] if True else n))
    return s
def in_copy(t,c):
    col,row,rot=COPIES[c]; x=T(t.GetStart().x); y=T(t.GetStart().y)
    return X0+col*(BW+GX)-0.01<=x<=X0+col*(BW+GX)+BW+0.01 and Y0+row*(BH+GY)-0.01<=y<=Y0+row*(BH+GY)+BH+0.01
G0=geo(ref)
for c in 'ABCD':
    P=canon(part(pan,c),None if c=='A' else c)
    names_ok=(set(P)==set(R)); part_ok=(P==R)
    # geometry
    col,row,rot=COPIES[c]
    s=set()
    nt=0
    for t in pan.GetTracks():
        if not in_copy(t,c): continue
        nt+=1
        a=(t.GetStart().x,t.GetStart().y); b=(t.GetEnd().x,t.GetEnd().y)
        a=ptkey(*a,c,col,row,rot); b=ptkey(*b,c,col,row,rot)
        n=t.GetNetname()
        if c!='A':
            if n.endswith('_'+c): n=n[:-1]+'A'
        s.add((t.GetClass(),tuple(sorted([a,b])),t.GetLayerName(),t.GetWidth(),n))
    geo_ok=(s==G0)
    if not geo_ok: print(" only src:",sorted(G0-s)[:3]," only panel:",sorted(s-G0)[:3])
    nn=len([n for n in P if n]); pads=sum(len(v) for n,v in P.items() if n)
    print(c,'nets',nn,'padsOnNets',pads,'net names match',names_ok,'pad partition identical',part_ok,'tracks+vias',nt,'geometry identical',geo_ok)
    ok&=names_ok and part_ok and geo_ok
# nets shared between copies? (none expected)
owner={}
for n,s in {nm:1 for nm in pan.GetNetsByName().keys()}.items(): pass
cnt=0
for nm in pan.GetNetsByName().keys():
    cnt+=1
print('total nets in panel (incl. empty net):',cnt)
print('ALL OK' if ok else 'MISMATCH')
# footprint placement / pad positions / value / footprint id per copy
M=pcbnew.FromMM
okf=True
rf={f.GetReference():f for f in ref.GetFootprints()}
for c,(col,row,rot) in COPIES.items():
    for f in pan.GetFootprints():
        r=f.GetReference()
        if not re.match(r'^[A-Z]+'+dig[c]+r'\d\d$',r): continue
        o=rf[oref(r,c)]
        same=(f.GetValue()==o.GetValue() and f.GetFPIDAsString()==o.GetFPIDAsString() and f.GetLayer()==o.GetLayer())
        for po in o.Pads():
            pp=[p for p in f.Pads() if p.GetNumber()==po.GetNumber()][0]
            x,y=ptkey(pp.GetPosition().x,pp.GetPosition().y,c,col,row,rot)
            same&=(x,y)==(po.GetPosition().x,po.GetPosition().y)
        okf&=same
        if not same: print('footprint mismatch',r)
print('footprints (value, footprint, side, every pad position) identical in all copies:',okf)

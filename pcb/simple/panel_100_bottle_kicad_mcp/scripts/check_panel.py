"""Panel checks: copper distance to the cut line (x=150) and outer edge, nets never cross the cut,
copy B == copy A shifted +50 mm, nothing in the antenna keep-out, no NPTH / slots."""
import os, sys, pcbnew
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__))); import design as D
T=pcbnew.ToMM
b=pcbnew.LoadBoard(os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','bottle_2up.kicad_pcb'))
CUT=150.0; worst={}
def upd(cat,bb,what):
    x0,y0,x1,y1=T(bb.GetLeft()),T(bb.GetTop()),T(bb.GetRight()),T(bb.GetBottom())
    cut=-1 if x0<CUT<x1 else min(abs(x0-CUT),abs(x1-CUT)); edge=min(x0-100,200-x1,y0-100,200-y1)
    for k,v in (('to cut',cut),('to outer edge',edge)):
        if (cat,k) not in worst or v<worst[(cat,k)][0]: worst[(cat,k)]=(round(v,2),what)
bad=[]
for t in b.GetTracks():
    upd('track/via',t.GetBoundingBox(),t.GetNetname())
    side='A' if T(t.GetBoundingBox().GetRight())<CUT else 'B'
    if not t.GetNetname().endswith('_'+side): bad.append(t.GetNetname())
for fp in b.GetFootprints():
    for p in fp.Pads():
        upd('pad',p.GetBoundingBox(),fp.GetReference()+'.'+p.GetNumber())
        side='A' if T(p.GetPosition().x)<CUT else 'B'
        if p.GetNetname() and not p.GetNetname().startswith('unconnected') and not p.GetNetname().endswith('_'+side): bad.append(fp.GetReference())
        if p.GetAttribute()==pcbnew.PAD_ATTRIB_NPTH: bad.append('NPTH '+fp.GetReference())
for z in b.Zones():
    if not z.GetIsRuleArea(): upd('zone fill',z.GetFilledPolysList(pcbnew.B_Cu).BBox(),z.GetZoneName())
for k in sorted(worst): print('%-10s %-14s %6.2f mm (%s)'%(k[0],k[1],worst[k][0],worst[k][1]))
print('cross-cut / wrong-side items:',len(bad),bad[:5])
# identical copies
def sig(cp,dx):
    s=set()
    for t in b.GetTracks():
        n=t.GetNetname()
        if n.endswith('_'+cp): s.add((n[:-2],t.GetLayer(),round(T(t.GetStart().x)-dx,2),round(T(t.GetStart().y),2),round(T(t.GetEnd().x)-dx,2),round(T(t.GetEnd().y),2)))
    for fp in b.GetFootprints():
        r=fp.GetReference(); num=int(''.join(c for c in r if c.isdigit()))
        if (num>=200)==(cp=='B'): s.add((''.join(c for c in r if not c.isdigit()),num%100,round(T(fp.GetPosition().x)-dx,3),round(T(fp.GetPosition().y),3),fp.GetOrientationDegrees()))
    return s
print('copy B identical to copy A (shift +50 mm, not mirrored):',sig('A',0)==sig('B',50))
a=D.ANT; n=0
for t in b.GetTracks():
    bb=t.GetBoundingBox()
    for dx in (0,50):
        if T(bb.GetRight())>a[0]+dx and T(bb.GetLeft())<a[2]+dx and T(bb.GetBottom())>a[1] and T(bb.GetTop())<a[3]: n+=1
print('tracks/vias inside antenna keep-out:',n)
print('nets:',len([x for x in b.GetNetsByName().keys() if str(x)]))
dA,dB=sig('A',0),sig('B',50)
if dA!=dB: print('only A:',sorted(dA-dB)[:6]); print('only B:',sorted(dB-dA)[:6])

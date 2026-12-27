"""Report copper/courtyard/DevKit clearances to the D outline (chord x=158, flats y=97/163, arc R49 about (150,130))."""
import sys, os, math
import pcbnew
T=pcbnew.ToMM
b=pcbnew.LoadBoard(os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','esp32_carrier.kicad_pcb'))
def dist(x,y): return min(x-158, y-97, 163-y, 49-math.hypot(x-150,y-130))
res={}
def upd(key,d,where):
    if key not in res or d<res[key][0]: res[key]=(d,where)
for t in b.GetTracks():
    a,c=t.GetStart(),t.GetEnd(); w=T(t.GetWidth())/2
    for i in range(51):
        x=T(a.x)+(T(c.x)-T(a.x))*i/50; y=T(a.y)+(T(c.y)-T(a.y))*i/50
        upd('track copper',dist(x,y)-w,(round(x,2),round(y,2),t.GetNetname()))
for fp in b.GetFootprints():
    for p in fp.Pads():
        x,y=T(p.GetPosition().x),T(p.GetPosition().y); h=T(p.GetSize(pcbnew.F_Cu).x)/2
        for dx,dy in [(-h,-h),(h,-h),(-h,h),(h,h),(0,-h),(0,h),(-h,0),(h,0)]:
            upd('pad copper '+fp.GetReference(),dist(x+dx,y+dy),(p.GetNumber(),round(x,2),round(y,2)))
    bb=fp.GetCourtyard(pcbnew.F_CrtYd).BBox()
    for x in (T(bb.GetLeft()),T(bb.GetRight())):
        for y in (T(bb.GetTop()),T(bb.GetBottom())):
            upd('courtyard '+fp.GetReference(),dist(x,y),(round(x,2),round(y,2)))
for x in (158.11077,186.11077):
    for y in (110.5,162.0): upd('DevKit body corner (28 x 51.5 assumed)',dist(x,y),(x,y))
for k,(d,w) in sorted(res.items()): print('%-40s %+.2f mm  at %s'%(k,d,w))

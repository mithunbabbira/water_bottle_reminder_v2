"""Import Freerouting's SES into the compact routing board, drop duplicate / dangling stubs, and write
route/tracks.json (net base name, layer, coordinates in mm) for gen_board.py final."""
import sys,os,json,pcbnew
R=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','route')
b=pcbnew.LoadBoard(os.path.join(R,'compact_route.kicad_pcb'))
print('import',pcbnew.ImportSpecctraSES(b,os.path.join(R,'compact_route.ses')))
pcbnew.SaveBoard(os.path.join(R,'compact_routed.kicad_pcb'),b)
T=lambda v: round(pcbnew.ToMM(v),4)
segs=[];vias=[];seen=set()
for t in b.GetTracks():
    n=t.GetNetname().lstrip('/')
    if t.GetClass()=='PCB_VIA': vias.append(dict(net=n,x=T(t.GetPosition().x),y=T(t.GetPosition().y))); continue
    a=(T(t.GetStart().x),T(t.GetStart().y)); e=(T(t.GetEnd().x),T(t.GetEnd().y)); L=b.GetLayerName(t.GetLayer())
    k=(L,n)+tuple(sorted([a,e]))
    if a==e or k in seen: continue
    seen.add(k); segs.append(dict(net=n,layer=L,a=a,b=e,w=T(t.GetWidth())))
pads=[(p.GetNetname().lstrip('/'),p) for p in b.GetPads()]
def onpad(n,pt):
    v=pcbnew.VECTOR2I(pcbnew.FromMM(pt[0]),pcbnew.FromMM(pt[1]))
    return any(pn==n and p.HitTest(v) for pn,p in pads)
near=lambda p,q: abs(p[0]-q[0])<0.001 and abs(p[1]-q[1])<0.001
while True:
    def ok(s,pt):
        if onpad(s['net'],pt): return True
        if any(v['net']==s['net'] and near((v['x'],v['y']),pt) for v in vias): return True
        return any(o is not s and o['net']==s['net'] and o['layer']==s['layer'] and (near(o['a'],pt) or near(o['b'],pt)) for o in segs)
    dead=[s for s in segs if not (ok(s,s['a']) and ok(s,s['b']))]
    dv=[v for v in vias if sum(1 for s in segs if s['net']==v['net'] and (near(s['a'],(v['x'],v['y'])) or near(s['b'],(v['x'],v['y']))))<2]
    if not dead and not dv: break
    segs=[s for s in segs if s not in dead]; vias=[v for v in vias if v not in dv]
    print('dropped',len(dead),'stubs',len(dv),'vias')
json.dump(dict(segs=segs,vias=vias),open(os.path.join(R,'tracks.json'),'w'),indent=0)
print('kept',len(segs),'segments',len(vias),'vias')

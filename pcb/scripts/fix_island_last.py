"""Stitch the last isolated F.Cu GND fragment (J1/U4 area) to the B.Cu GND pour."""
import pcbnew, patch_connect as pc
b=pc.b; mm=pcbnew.ToMM
gnd=b.FindNet('GND').GetNetCode()
zF=[z for z in b.Zones() if z.GetNetname()=='GND' and z.GetLayer()==pcbnew.F_Cu][0]
zB=[z for z in b.Zones() if z.GetNetname()=='GND' and z.GetLayer()==pcbnew.B_Cu][0]
pF=zF.GetFilledPolysList(pcbnew.F_Cu); pB=zB.GetFilledPolysList(pcbnew.B_Cu)
def inside(poly,x,y,r=0.35):
    return all(poly.Contains(pc.V(x+dx,y+dy)) for dx,dy in ((0,0),(r,0),(-r,0),(0,r),(0,-r)))
target=None
for i in range(pF.OutlineCount()):
    if pF.Outline(i).PointInside(pc.V(174.27,154.95)): target=i
o=pF.Outline(target); bb=o.BBox()
cands=[]
x=mm(bb.GetX())
while x<mm(bb.GetRight()):
    y=mm(bb.GetY())
    while y<mm(bb.GetBottom()):
        if o.PointInside(pc.V(x,y)) and inside(pF,x,y) and inside(pB,x,y) and pc.via_ok((x,y),gnd): cands.append((x,y))
        y+=0.1
    x+=0.1
print(len(cands), cands[:5])
pads=[p for p in b.GetPads() if p.IsOnLayer(pcbnew.F_Cu)]
def pad_gap(c):
    sh=pcbnew.SHAPE_CIRCLE(pc.V(*c),pcbnew.FromMM(0.3))
    return min(mm(p.GetEffectiveShape(pcbnew.F_Cu).GetClearance(sh)) if hasattr(p.GetEffectiveShape(pcbnew.F_Cu),'GetClearance') else 9 for p in pads)
cands=[c for c in cands if not any(p.GetEffectiveShape(pcbnew.F_Cu).Collide(pcbnew.SHAPE_CIRCLE(pc.V(*c),pcbnew.FromMM(0.3)),pcbnew.FromMM(0.15)) for p in pads)]
print('after pad filter',len(cands),cands[:3])
if cands:
    pc.add_via(cands[len(cands)//2],gnd); cands=[cands[len(cands)//2]]
    pcbnew.ZONE_FILLER(b).Fill(b.Zones()); pcbnew.SaveBoard('../bottle_base.kicad_pcb',b); print('via at',cands[0])

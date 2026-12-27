"""Add GND stitching vias at free spots, refill zones. Run after importing the Freerouting session."""
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import pcbnew
from place import O, CHORD_X, Y0, Y1, R_ARC
MM=pcbnew.FromMM; T=pcbnew.ToMM
path=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','bottle_base.kicad_pcb')
b=pcbnew.LoadBoard(path)
gnd=b.FindNet('GND')
VIA_D,VIA_H,CLR=0.6,0.3,0.25
ox,oy=O
items=[]
for t in b.GetTracks():
    items.append(t)
for fp in b.GetFootprints():
    for p in fp.Pads(): items.append(p)
def free(x,y):
    c=pcbnew.VECTOR2I(MM(x),MM(y))
    for it in items:
        if it.GetNetCode()==gnd.GetNetCode() and it.Type()!=pcbnew.PCB_PAD_T: 
            r=VIA_D/2+0.2
        else:
            r=VIA_D/2+CLR+0.05
        for layer in (pcbnew.F_Cu,pcbnew.B_Cu):
            if not it.IsOnLayer(layer): continue
            sh=it.GetEffectiveShape(layer)
            if sh.Collide(pcbnew.SHAPE_CIRCLE(c,MM(r)),0): return False
        if it.Type()==pcbnew.PCB_PAD_T and it.HasHole():
            pass
    # holes (NPTH/PTH) clearance
    for fp in b.GetFootprints():
        for p in fp.Pads():
            if p.HasHole():
                d=math.hypot(T(p.GetPosition().x)-x,T(p.GetPosition().y)-y)
                if d < T(max(p.GetDrillSize().x,p.GetDrillSize().y))/2+VIA_H/2+0.35: return False
    return True
added=0
step=3.0
y=Y0+1.5
while y<Y1-1.0:
    x=CHORD_X+1.4
    while x<ox+R_ARC:
        inside = (x>CHORD_X+1.2) and (y>Y0+1.2) and (y<Y1-1.2) and math.hypot(x-ox,y-oy)<R_ARC-1.4
        antenna = y<103.5
        if inside and not antenna and free(x,y):
            v=pcbnew.PCB_VIA(b); v.SetPosition(pcbnew.VECTOR2I(MM(x),MM(y))); v.SetWidth(MM(VIA_D)); v.SetDrill(MM(VIA_H)); v.SetNet(gnd)
            b.Add(v); items.append(v); added+=1
        x+=step
    y+=step
pcbnew.ZONE_FILLER(b).Fill(b.Zones())
pcbnew.SaveBoard(path,b)
print('stitching vias added',added)

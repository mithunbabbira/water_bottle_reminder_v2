"""Nudge the J1 VBUS stub clear of the CC2 pad; stitch the last F.Cu GND fragment near (158.3,162.7)."""
import pcbnew
B='../bottle_base.kicad_pcb'
b=pcbnew.LoadBoard(B)
P=lambda x,y: pcbnew.VECTOR2I(pcbnew.FromMM(x),pcbnew.FromMM(y))
mm=pcbnew.ToMM
for t in list(b.GetTracks()):
    if t.GetNetname()=='+5V' and type(t).__name__=='PCB_TRACK' and t.GetLayer()==pcbnew.F_Cu:
        s=t.GetStart(); e=t.GetEnd()
        if abs(mm(s.x)-171.95)<.02 and abs(mm(s.y)-156.3)<.02: t.SetStart(P(171.95,156.6)); t.SetEnd(P(171.7,156.95))
        if abs(mm(s.x)-171.7)<.02 and abs(mm(s.y)-156.75)<.02: t.SetStart(P(171.7,156.95))
# GND fragment: list the zone fill polys of F.Cu GND containing the point
z=[z for z in b.Zones() if z.GetNetname()=='GND' and z.GetLayer()==pcbnew.F_Cu][0]
f=pcbnew.ZONE_FILLER(b); f.Fill(b.Zones())
poly=z.GetFilledPolysList(pcbnew.F_Cu)
for i in range(poly.OutlineCount()):
    o=poly.Outline(i); bb=o.BBox()
    a=o.Area()/1e12
    if a<20: print(i,round(a,2),mm(bb.GetX()),mm(bb.GetY()),mm(bb.GetRight()),mm(bb.GetBottom()))
pcbnew.SaveBoard(B,b)

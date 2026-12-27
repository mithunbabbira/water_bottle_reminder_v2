"""Stitch isolated GND zone fragments to the other layer with vias, then patch +5V near J1."""
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import pcbnew
import patch_connect as pc
b=pc.b; T=pcbnew.ToMM; MM=pcbnew.FromMM
g=b.FindNet('GND').GetNetCode()
pcbnew.ZONE_FILLER(b).Fill(b.Zones())
added=0
for z in b.Zones():
    if z.GetIsRuleArea() or z.GetNetCode()!=g: continue
    layer=z.GetLayer()
    polys=z.GetFilledPolysList(layer)
    n=polys.OutlineCount()
    areas=[(abs(polys.Outline(i).Area()),i) for i in range(n)]
    areas.sort(reverse=True)
    for area,i in areas[1:]:
        ol=polys.Outline(i); bb=ol.BBox()
        x0,y0,x1,y1=T(bb.GetLeft()),T(bb.GetTop()),T(bb.GetRight()),T(bb.GetBottom())
        done=False
        y=y0+0.3
        while y<y1 and not done:
            x=x0+0.3
            while x<x1 and not done:
                if ol.PointInside(pcbnew.VECTOR2I(MM(x),MM(y))) and pc.via_ok((x,y),g):
                    # via must be fully inside this fragment
                    inside=all(ol.PointInside(pcbnew.VECTOR2I(MM(x+dx),MM(y+dy))) for dx,dy in ((0.35,0),(-0.35,0),(0,0.35),(0,-0.35)))
                    if inside:
                        pc.add_via((x,y),g); added+=1; done=True
                x+=0.2
            y+=0.2
        print('layer',layer,'island area %.2f mm2'%(area/1e12),'bbox',round(x0,1),round(y0,1),'->','via' if done else 'NO SPOT')
# +5V: via at the dangling B track end, F stub to J1 A9
n5=b.FindNet('+5V').GetNetCode()
end=(171.592,158.43); pad=(171.95,155.955)
for t in b.GetTracks():
    if t.GetNetCode()==n5 and t.Type()==pcbnew.PCB_TRACE_T and t.GetLayer()==pcbnew.B_Cu:
        for e in (t.GetStart(),t.GetEnd()):
            if abs(T(e.x)-171.592)<0.05 and abs(T(e.y)-158.43)<0.05: end=(T(e.x),T(e.y))
ok_v=pc.via_ok(end,n5); ok_s=pc.seg_ok(pad,end,pcbnew.F_Cu,0.4,n5)
print('+5V via ok',ok_v,'F seg ok',ok_s)
if ok_v and ok_s:
    pc.add_via(end,n5); pc.add_track(pad,end,pcbnew.F_Cu,0.4,n5); print('+5V patched')
pcbnew.ZONE_FILLER(b).Fill(b.Zones())
pcbnew.SaveBoard(pc.path,b)
print('island vias',added)

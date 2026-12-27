import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import pcbnew
import patch_connect as pc
b=pc.b; T=pcbnew.ToMM; MM=pcbnew.FromMM
g=b.FindNet('GND').GetNetCode(); n5=b.FindNet('+5V').GetNetCode()
# 1) remove duplicate / dangling GND vias
vias=[t for t in b.GetTracks() if t.Type()==pcbnew.PCB_VIA_T and t.GetNetCode()==g]
def P(t): return (T(t.GetPosition().x),T(t.GetPosition().y))
rm=[]
for i,a in enumerate(vias):
    for c in vias[i+1:]:
        if math.dist(P(a),P(c))<0.9 and not any(c is r for r in rm): rm.append(c)
for v in vias:
    if abs(P(v)[0]-162.4)<0.01 and abs(P(v)[1]-137.5)<0.01: rm.append(v)
for v in rm: b.Remove(v)
print('removed vias',[P(v) for v in rm])
# 2) +5V: pad A9 -> via -> B.Cu to nearest +5V point
pts=[]
for t in b.GetTracks():
    if t.GetNetCode()==n5:
        if t.Type()==pcbnew.PCB_VIA_T: pts.append(P(t))
        elif t.GetLayer()==pcbnew.B_Cu: pts+= [(T(t.GetStart().x),T(t.GetStart().y)),(T(t.GetEnd().x),T(t.GetEnd().y))]
pad=(171.95,155.955); done=False
cands=sorted([(pad[0]+dx*0.25,pad[1]+dy*0.25) for dx in range(-12,13) for dy in range(-16,5)],key=lambda q:math.dist(q,pad))
for va in cands:
    if math.dist(va,pad)<0.3: continue
    if not (pc.via_ok(va,n5) and pc.seg_ok(pad,va,pcbnew.F_Cu,0.4,n5)): continue
    for q in sorted(pts,key=lambda q:math.dist(q,va)):
        if pc.seg_ok(va,q,pcbnew.B_Cu,0.4,n5):
            pc.add_track(pad,va,pcbnew.F_Cu,0.4,n5); pc.add_via(va,n5); pc.add_track(va,q,pcbnew.B_Cu,0.4,n5)
            print('+5V patched via',va,'->',q); done=True; break
    if done: break
if not done: print('+5V FAILED')
# 3) J3 pin 2 GND: short F or B track to any GND via/pad within 6 mm
j3=(190.0,105.87); done=False
gp=[P(t) for t in b.GetTracks() if t.Type()==pcbnew.PCB_VIA_T and t.GetNetCode()==g]
for fp in b.GetFootprints():
    for p in fp.Pads():
        if p.GetNetCode()==g and fp.GetReference()!='J3': gp.append((T(p.GetPosition().x),T(p.GetPosition().y)))
for q in sorted(gp,key=lambda q:math.dist(q,j3)):
    if math.dist(q,j3)>8: break
    for L in (pcbnew.B_Cu,pcbnew.F_Cu):
        if pc.seg_ok(j3,q,L,0.3,g):
            pc.add_track(j3,q,L,0.3,g); print('J3.2 ->',q,L); done=True; break
    if done: break
if not done:
    # try a new via next to J3 inside the main B plane region
    for dx in [x*0.25 for x in range(-12,13)]:
        for dy in [y*0.25 for y in range(-12,13)]:
            va=(j3[0]+dx,j3[1]+dy)
            if math.dist(va,j3)<1.3 or done: continue
            if pc.via_ok(va,g) and pc.seg_ok(j3,va,pcbnew.F_Cu,0.3,g):
                pc.add_via(va,g); pc.add_track(j3,va,pcbnew.F_Cu,0.3,g); print('J3.2 new via',va); done=True
if not done: print('J3.2 FAILED')
pcbnew.ZONE_FILLER(b).Fill(b.Zones())
pcbnew.SaveBoard(pc.path,b)

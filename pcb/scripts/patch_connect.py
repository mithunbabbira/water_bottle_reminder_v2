"""Tiny collision-checked patcher for the few connections Freerouting left open."""
import sys, os, math, itertools
import pcbnew
MM=pcbnew.FromMM; T=pcbnew.ToMM
path=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','bottle_base.kicad_pcb')
b=pcbnew.LoadBoard(path)
CLR=0.22
def V(x,y): return pcbnew.VECTOR2I(MM(x),MM(y))
def others(net):
    out=[]
    for t in b.GetTracks():
        if t.GetNetCode()!=net: out.append(t)
    for fp in b.GetFootprints():
        for p in fp.Pads():
            if p.GetNetCode()!=net or net==0: out.append(p)
    return out
def edge_ok(x,y):
    return x>158.7 and 97.7<y<162.3 and math.hypot(x-150,y-130)<48.3 and y>103.2
def seg_ok(a,bb,layer,w,net):
    if not (edge_ok(*a) and edge_ok(*bb)): return False
    sh=pcbnew.SHAPE_SEGMENT(V(*a),V(*bb),MM(w))
    for it in others(net):
        if not it.IsOnLayer(layer): continue
        if it.GetEffectiveShape(layer).Collide(sh,MM(CLR)): return False
    # holes
    for fp in b.GetFootprints():
        for p in fp.Pads():
            if p.HasHole() and p.GetNetCode()!=net:
                if p.GetEffectiveHoleShape().Collide(sh,MM(CLR)): return False
    return True
def via_ok(c,net,d=0.6):
    if not edge_ok(*c): return False
    sh=pcbnew.SHAPE_CIRCLE(V(*c),MM(d/2))
    for it in others(net):
        for layer in (pcbnew.F_Cu,pcbnew.B_Cu):
            if it.IsOnLayer(layer) and it.GetEffectiveShape(layer).Collide(sh,MM(CLR)): return False
    for fp in b.GetFootprints():
        for p in fp.Pads():
            if p.HasHole() and p.GetEffectiveHoleShape().Collide(sh,MM(0.3)): return False
    return True
def add_track(a,bb,layer,w,net):
    t=pcbnew.PCB_TRACK(b); t.SetStart(V(*a)); t.SetEnd(V(*bb)); t.SetLayer(layer); t.SetWidth(MM(w)); t.SetNetCode(net); b.Add(t)
def add_via(c,net):
    v=pcbnew.PCB_VIA(b); v.SetPosition(V(*c)); v.SetWidth(MM(0.6)); v.SetDrill(MM(0.3)); v.SetNetCode(net); b.Add(v)
offs=[(dx*0.5,dy*0.5) for dx in range(-6,7) for dy in range(-6,7)]
offs.sort(key=lambda o:math.hypot(*o))
def connect(a,la,bb,lb,netname,w=0.25):
    net=b.FindNet(netname).GetNetCode()
    F,B=pcbnew.F_Cu,pcbnew.B_Cu
    for L in (F,B):
        if la in (L,'TH') and lb in (L,'TH') and seg_ok(a,bb,L,w,net):
            add_track(a,bb,L,w,net); return 'direct %s'%('F' if L==F else 'B')
    # via near a (if a is F-only) / via near b, connect vias on B with straight segment
    for oa in offs:
        va=a if la in ('TH',B) else (a[0]+oa[0],a[1]+oa[1])
        if la==F and not (seg_ok(a,va,F,w,net) and via_ok(va,net)): continue
        for ob in offs:
            vb=bb if lb in ('TH',B) else (bb[0]+ob[0],bb[1]+ob[1])
            if lb==F and not (seg_ok(bb,vb,F,w,net) and via_ok(vb,net)): continue
            if seg_ok(va,vb,B,w,net):
                if la==F: add_track(a,va,F,w,net); add_via(va,net)
                if lb==F: add_track(bb,vb,F,w,net); add_via(vb,net)
                add_track(va,vb,B,w,net); return 'via route %s %s'%(va,vb)
            if lb!=F: break
        if la!=F: break
    return 'FAILED'
def nearest_gnd(pt,maxd=8):
    g=b.FindNet('GND').GetNetCode(); best=[]
    for t in b.GetTracks():
        if t.GetNetCode()==g and t.Type()==pcbnew.PCB_VIA_T:
            q=(T(t.GetPosition().x),T(t.GetPosition().y)); d=math.hypot(q[0]-pt[0],q[1]-pt[1])
            if 0.5<d<maxd: best.append((d,q))
    return [q for d,q in sorted(best)]
if __name__=='__main__':
    res={}
    res['HX_BASE']=connect((159.5625,138.05),pcbnew.F_Cu,(160.025,127.825),pcbnew.F_Cu,'/HX_BASE')
    res['+5V']=connect((171.95,155.955),pcbnew.F_Cu,(171.592,158.43),pcbnew.B_Cu,'+5V',0.4)
    for nm,pt in [('J3.2',(190.0,105.87)),('J1.SH',(173.82,161.05))]:
        r='FAILED'
        for q in nearest_gnd(pt):
            for L in (pcbnew.B_Cu,pcbnew.F_Cu):
                net=b.FindNet('GND').GetNetCode()
                if seg_ok(pt,q,L,0.3,net): add_track(pt,q,L,0.3,net); r='to via %s on %s'%(q,'B' if L==pcbnew.B_Cu else 'F'); break
            if r!='FAILED': break
        res[nm]=r
    pcbnew.ZONE_FILLER(b).Fill(b.Zones())
    pcbnew.SaveBoard(path,b)
    for k,v in res.items(): print(k,v)

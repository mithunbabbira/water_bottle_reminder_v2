"""Clearances of copper / pads / silkscreen to the outer edge (100..200) and the cut line x=150, per copy."""
import os, pcbnew
T=pcbnew.ToMM
b=pcbnew.LoadBoard(os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','esp32_carrier_2up.kicad_pcb'))
CUT=150.0
def bb_of(item,layer=None):
    bb=item.GetBoundingBox(); return T(bb.GetLeft()),T(bb.GetTop()),T(bb.GetRight()),T(bb.GetBottom())
res={}
def upd(cat,box,what):
    x0,y0,x1,y1=box
    cut=min(abs(x0-CUT),abs(x1-CUT)) if not (x0<CUT<x1) else -1
    edge=min(x0-100,200-x1,y0-100,200-y1)
    for k,v in (('to cut',cut),('to outer edge',edge)):
        key=(cat,k)
        if key not in res or v<res[key][0]: res[key]=(round(v,2),what)
for t in b.GetTracks(): upd('track copper',bb_of(t),t.GetNetname())
for z in b.Zones():
    if not z.GetIsRuleArea():
        for l in (pcbnew.B_Cu,):
            p=z.GetFilledPolysList(l); bb=p.BBox(); upd('zone fill',(T(bb.GetLeft()),T(bb.GetTop()),T(bb.GetRight()),T(bb.GetBottom())),z.GetZoneName())
for fp in b.GetFootprints():
    for p in fp.Pads(): upd('pad copper',bb_of(p),fp.GetReference()+'.'+p.GetNumber())
    for g in fp.GraphicalItems():
        if g.GetLayer()==pcbnew.F_SilkS: upd('silkscreen',bb_of(g),fp.GetReference()+' outline')
for d in b.GetDrawings():
    if d.GetLayer() in (pcbnew.F_SilkS,pcbnew.B_SilkS):
        txt=d.GetText() if hasattr(d,'GetText') else ''
        if txt=='CUT' or (d.GetClass()=='PCB_SHAPE' and abs(T(d.GetStart().x)-CUT)<0.01): continue
        upd('silkscreen',bb_of(d),txt)
for k in sorted(res): print('%-14s %-14s %6.2f mm  (%s)'%(k[0],k[1],res[k][0],res[k][1]))
nets=set(n for n in b.GetNetsByName().keys())
print('nets:',len(nets)); 
for z in b.Zones():
    if not z.GetIsRuleArea(): print(z.GetZoneName(), z.GetNetname(), round(z.GetFilledPolysList(pcbnew.B_Cu).Area()/1e12,1),'mm2')

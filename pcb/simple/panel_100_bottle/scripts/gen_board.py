"""PCB for the bottle-base 2-up panel.
  gen_board.py route  -> route/copyA.kicad_pcb + route/copyA.dsn (copy A only, outline inset 1.5 mm, for Freerouting)
  gen_board.py final  -> bottle_2up.kicad_pcb: both copies; copy A's routed tracks (route/copyA_routed.kicad_pcb)
                          are replayed on copy B shifted +50 mm, so both halves are identical (same orientation)."""
import sys, os
HERE=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,HERE)
import pcbnew
from sexp import parse, find, find1
import design as D
FPDIR='/Applications/KiCad/KiCad.app/Contents/SharedSupport/footprints'
ROOT=os.path.abspath(os.path.join(HERE,'..'))
MM=pcbnew.FromMM
X0,Y0,W,H=100.0,100.0,100.0,100.0
CUT=X0+W/2; KEEP=1.5
MODE=sys.argv[1] if len(sys.argv)>1 else 'final'
COPIES=[('A',100,0.0)] if MODE=='route' else [('A',100,0.0),('B',200,50.0)]

net=parse(open(os.path.join(ROOT,'outputs/bottle_2up.net')).read())[0]
comps=find1(net,'components'); nets=find1(net,'nets')
board=pcbnew.BOARD()
ds=board.GetDesignSettings(); ds.SetCopperLayerCount(2); ds.SetBoardThickness(MM(1.6))
ds.m_CopperEdgeClearance=MM(KEEP if MODE=='final' else 0.3); ds.m_MinClearance=MM(0.2); ds.m_TrackMinWidth=MM(0.2); ds.m_HoleClearance=MM(0.25)
ns=ds.m_NetSettings
d=ns.GetDefaultNetclass(); d.SetTrackWidth(MM(0.4)); d.SetClearance(MM(0.2)); d.SetViaDiameter(MM(0.8)); d.SetViaDrill(MM(0.4))
pw=pcbnew.NETCLASS('Power'); pw.SetTrackWidth(MM(0.6)); pw.SetClearance(MM(0.2)); pw.SetViaDiameter(MM(0.8)); pw.SetViaDrill(MM(0.4)); ns.SetNetclass('Power',pw)
for cp,_,_ in COPIES:
    for n in ('5V','3V3','GND'): ns.SetNetclassPatternAssignment('/%s_%s'%(n,cp),'Power')
want={cp for cp,_,_ in COPIES}
fps={}
for c in find(comps,'comp'):
    ref=find1(c,'ref')[1]
    cp='A' if ref.rstrip('0123456789')!=ref and int(''.join(ch for ch in ref if ch.isdigit()))<200 else 'B'
    if cp not in want: continue
    val=find1(c,'value')[1]; lib,name=find1(c,'footprint')[1].split(':')
    fp=pcbnew.FootprintLoad(os.path.join(FPDIR,lib+'.pretty'),name)
    fp.SetFPID(pcbnew.LIB_ID(lib,name)); fp.SetReference(ref); fp.SetValue(val)
    fp.SetPath(pcbnew.KIID_PATH('/'+find1(c,'tstamps')[1]))
    for f in (fp.Reference(),fp.Value()): f.SetLayer(pcbnew.F_Fab)
    if find1(c,'property') is not None:
        for pr in find(c,'property'):
            if pr[1]=='dnp': fp.SetDNP(True); fp.SetExcludedFromBOM(True)
    board.Add(fp); fps[ref]=fp
NET={}
for n in find(nets,'net'):
    name=find1(n,'name')[1]; nodes=find(n,'node')
    if not any(find1(nd,'ref')[1] in fps for nd in nodes): continue
    ni=pcbnew.NETINFO_ITEM(board,name); board.Add(ni); NET[name.lstrip('/')]=ni
    for node in nodes:
        r=find1(node,'ref')[1]; pin=find1(node,'pin')[1]
        if r not in fps: continue
        for pad in fps[r].Pads():
            if pad.GetNumber()==pin: pad.SetNet(ni)

def shape(a,b,layer,w):
    s=pcbnew.PCB_SHAPE(board); s.SetShape(pcbnew.SHAPE_T_SEGMENT); s.SetLayer(layer); s.SetWidth(MM(w))
    s.SetStart(pcbnew.VECTOR2I(MM(a[0]),MM(a[1]))); s.SetEnd(pcbnew.VECTOR2I(MM(b[0]),MM(b[1]))); board.Add(s)
def rect(x0,y0,x1,y1,layer,w=0.1):
    for a,b in [((x0,y0),(x1,y0)),((x1,y0),(x1,y1)),((x1,y1),(x0,y1)),((x0,y1),(x0,y0))]: shape(a,b,layer,w)
def setpoly(z,pts):
    o=z.Outline(); o.NewOutline()
    for p in pts: o.Append(MM(p[0]),MM(p[1]))
def ruleArea(name,pts,pads=False):
    ko=pcbnew.ZONE(board); ko.SetIsRuleArea(True); ls=pcbnew.LSET(); ls.AddLayer(pcbnew.F_Cu); ls.AddLayer(pcbnew.B_Cu); ko.SetLayerSet(ls)
    ko.SetDoNotAllowTracks(True); ko.SetDoNotAllowVias(True); ko.SetDoNotAllowZoneFills(True)
    ko.SetDoNotAllowPads(pads); ko.SetDoNotAllowFootprints(pads); ko.SetZoneName(name); setpoly(ko,pts); board.Add(ko)
L,R,C=pcbnew.GR_TEXT_H_ALIGN_LEFT,pcbnew.GR_TEXT_H_ALIGN_RIGHT,pcbnew.GR_TEXT_H_ALIGN_CENTER
def text(t,x,y,just=C,size=0.9,th=0.15,rot=0,layer=pcbnew.F_SilkS):
    tx=pcbnew.PCB_TEXT(board); tx.SetText(t); tx.SetPosition(pcbnew.VECTOR2I(MM(x),MM(y))); tx.SetLayer(layer)
    tx.SetTextSize(pcbnew.VECTOR2I(MM(size),MM(size))); tx.SetTextThickness(MM(th)); tx.SetHorizJustify(just)
    tx.SetVertJustify(pcbnew.GR_TEXT_V_ALIGN_CENTER); tx.SetTextAngleDegrees(rot)
    if layer==pcbnew.B_SilkS: tx.SetMirrored(True)
    board.Add(tx)

if MODE=='route':
    rect(X0+KEEP,Y0+KEEP,CUT-KEEP,Y0+H-KEEP,pcbnew.Edge_Cuts,0.1)   # router sees the copper-allowed area of copy A
else:
    rect(X0,Y0,X0+W,Y0+H,pcbnew.Edge_Cuts,0.1)                      # the ONLY Edge.Cuts: one plain 100 x 100 rectangle
    ruleArea('cut line keep-out (no copper within 1.5 mm)',[(CUT-KEEP,Y0),(CUT+KEEP,Y0),(CUT+KEEP,Y0+H),(CUT-KEEP,Y0+H)],pads=True)

def copy(cp,base,dx):
    T=lambda t,x,y,*a,**k: text(t,x+dx,y,*a,**k)
    for ref,lid,val,fpn,pmap,(x,y,rot),_s,dnp in D.PARTS:
        pre=ref.rstrip('0123456789'); r='%s%d'%(pre,base+int(ref[len(pre):]))
        fp=fps[r]; fp.SetOrientationDegrees(rot); fp.SetPosition(pcbnew.VECTOR2I(MM(x+dx),MM(y)))
        if dnp: fp.SetDNP(True); fp.SetExcludedFromBOM(True)
    for r in ('J1','J2'):                      # DevKit GND pins: solid to the pour (they also have tracks)
        for p in fps['%s%d'%(r[0],base+int(r[1:]))].Pads():
            if p.GetNumber()=='14': p.SetLocalZoneConnection(pcbnew.ZONE_CONNECTION_FULL)
    b=D.DEVKIT_BODY; rect(b[0]+dx,b[1],b[2]+dx,b[3],pcbnew.F_Fab)
    if MODE=='final':
        rect(b[0]-0.45+dx,b[1],b[2]+0.45+dx,b[3],pcbnew.F_SilkS,0.15)       # DevKit outline: shows where the module sits
    a=D.ANT
    ruleArea('DevKit antenna keep-out '+cp,[(a[0]+dx,a[1]),(a[2]+dx,a[1]),(a[2]+dx,a[3]),(a[0]+dx,a[3])])
    u=D.USBZ; rect(u[0]+dx,u[1],u[2]+dx,u[3],pcbnew.Dwgs_User)
    if MODE!='final': return
    hx0=X0+dx; hx1=hx0+W/2
    for layer in (pcbnew.B_Cu,):
        z=pcbnew.ZONE(board); z.SetLayer(layer); z.SetNet(NET['GND_'+cp])
        setpoly(z,[(hx0+KEEP+0.1,Y0+KEEP+0.1),(hx1-KEEP-0.1,Y0+KEEP+0.1),(hx1-KEEP-0.1,Y0+H-KEEP-0.1),(hx0+KEEP+0.1,Y0+H-KEEP-0.1)])
        z.SetLocalClearance(MM(0.3)); z.SetMinThickness(MM(0.25)); z.SetPadConnection(pcbnew.ZONE_CONNECTION_THT_THERMAL)
        z.SetThermalReliefGap(MM(0.4)); z.SetThermalReliefSpokeWidth(MM(0.5)); z.SetZoneName('GND bottom '+cp); z.SetAssignedPriority(0); board.Add(z)
    # ---- silkscreen ----
    XL,XR=D.XL,D.XR
    for k in range(1,16):
        T(D.J1[k-1][0],XL+1.9,D.yk(k),L,0.8,0.13); T(D.J2[k-1][0],XR-1.9,D.yk(k),R,0.8,0.13)
    xc=(XL+XR)/2
    T('ANTENNA END',xc,D.Y1-4.5,C,1.0); T('NO COPPER UNDER ANTENNA',xc,D.Y1-2.6,C,0.8,0.13)
    T('ESP32 DEVKIT V1 30-PIN - SOLDER IN',xc-1.2,131.0,C,1.0,0.16,90); T('BOTTLE BASE v1   COPY '+cp,xc+1.2,131.0,C,0.9,0.15,90)
    T('USB END',xc,D.DEVKIT_BODY[3]-2.2,C,1.0)
    T('USB PLUG',xc,157.2,C,0.8,0.13); T('KEEP CLEAR',xc,158.6,C,0.8,0.13)
    T(cp,xc,165.0,C,3.5,0.45)
    T('RGB',139.2,105.0,R,1.2,0.2); T('WHITE',141.2,112.5,R,1.0,0.16)
    for ref,lab in (('R1','470 R'),('R2','100 G'),('R3','100 B'),('R4','100 W'),('R5','10k DNP'),('R6','1k'),('R7','10k')):
        x,y=next(p[5] for p in D.PARTS if p[0]==ref)[:2]; T(lab,x+9.2,y,L,0.8,0.13)
    T('BUZZER (+ left)',140.3,136.4,C,0.8,0.13)
    T('1N4148',141.9,153.0,L,0.8,0.13)
    T('NPN',131.7,160.5,R,0.8,0.13); T('E  B  C',136.54,156.6,C,0.8,0.13)
    # HX711 module: outline + pin names (common green module: E+ E- A- A+ B- B+ / GND DT SCK VCC)
    rect(D.HX_X0-1.7+dx,D.HX_YC-10,D.HX_X1+1.7+dx,D.HX_YC+10,pcbnew.F_SilkS,0.12)
    T('HX711 MODULE',(D.HX_X0+D.HX_X1)/2,D.HX_YC-2.0,C,1.2,0.2); T('load-cell amplifier',(D.HX_X0+D.HX_X1)/2,D.HX_YC,C,0.8,0.13)
    T('check your module pin names match',(D.HX_X0+D.HX_X1)/2,D.HX_YC+2.0,C,0.8,0.13)
    for i,(nm,_) in enumerate(D.HXL): T(nm,D.HX_X0+1.8,D.HX_YC-6.35+i*2.54,L,0.8,0.13)
    for i,(nm,_) in enumerate(D.HXE): T(nm,D.HX_X1-1.8,D.HX_YC-3.81+i*2.54,R,0.8,0.13)
    for i,(nm,_) in enumerate(D.CELL): T(nm,108.6,158.5+i*2.5,L,0.8,0.13)
    T('LOAD CELL',105.5,171.0,C,0.8,0.13)
    for i,(nm,_) in enumerate(D.SPARE): T(nm,143.8,D.HX_YC-6.35+i*2.54,R,0.8,0.13)
    T('SPARE',145.6,D.HX_YC-8.6,C,0.8,0.13)

for c in COPIES: copy(*c)

if MODE=='route':
    out=os.path.join(ROOT,'route','copyA.kicad_pcb'); pcbnew.SaveBoard(out,board)
    b2=pcbnew.LoadBoard(out); ok=pcbnew.ExportSpecctraDSN(b2,os.path.join(ROOT,'route','copyA.dsn')); print('dsn',ok); sys.exit(0)

# replay copy A's routed tracks on both halves
import json
RT=json.load(open(os.path.join(ROOT,'route','copyA_tracks.json')))
LY={'F.Cu':pcbnew.F_Cu,'B.Cu':pcbnew.B_Cu}
nt=0
for cp,_,dx in COPIES:
    P=lambda q: pcbnew.VECTOR2I(MM(q[0]+dx),MM(q[1]))
    for sg in RT['segs']:
        base=sg['net']; assert base.endswith('_A'),base
        n=pcbnew.PCB_TRACK(board); n.SetStart(P(sg['a'])); n.SetEnd(P(sg['b'])); n.SetWidth(MM(sg['w'])); n.SetLayer(LY[sg['layer']])
        n.SetNet(NET[base[:-2]+'_'+cp]); board.Add(n); nt+=1
    for vv in RT['vias']:
        v=pcbnew.PCB_VIA(board); v.SetPosition(P((vv['x'],vv['y']))); v.SetWidth(MM(0.8)); v.SetDrill(MM(0.4))
        v.SetLayerPair(pcbnew.F_Cu,pcbnew.B_Cu); v.SetNet(NET[vv['net'][:-2]+'_'+cp]); board.Add(v); nt+=1
for layer in (pcbnew.F_SilkS,pcbnew.B_SilkS):
    for ya,yb in [(Y0+1.0,Y0+8.0),(Y0+12.0,Y0+H-12.0),(Y0+H-8.0,Y0+H-1.0)]: shape((CUT,ya),(CUT,yb),layer,0.2)
    for yy in (Y0+10.0,Y0+H-10.0): text('CUT',CUT,yy,C,1.2,0.2,90,layer)
text('2-up panel, one 100 x 100 mm outline. NO V-cut, NO slots, NO mouse bites, NO mounting holes. Saw/score along the silkscreen CUT line at x=150 and file the edge.',X0,Y0+H+4,L,1.2,0.15,0,pcbnew.Cmts_User)
out=os.path.join(ROOT,'bottle_2up.kicad_pcb')
pcbnew.SaveBoard(out,board)
b2=pcbnew.LoadBoard(out); b2.BuildConnectivity(); pcbnew.ZONE_FILLER(b2).Fill(b2.Zones()); pcbnew.SaveBoard(out,b2)
print('saved',out,'track items',nt)

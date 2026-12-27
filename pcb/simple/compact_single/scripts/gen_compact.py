"""Compact single bottle board (same netlist as ../single_bottle_direct_buzzer/bottle_single).
  gen_compact.py place  -> route/compact_route.kicad_pcb (+ .dsn) : parts placed, router outline inset 1.5 mm
  gen_compact.py final  -> bottle_compact.kicad_pcb : replays route/tracks.json, adds outline, GND pour, silk
Coordinates: board top-left = (X0,Y0); all layout numbers below are relative to it (mm)."""
import sys, os, json
import pcbnew
HERE=os.path.dirname(os.path.abspath(__file__)); ROOT=os.path.abspath(os.path.join(HERE,'..'))
SRC=os.path.join(ROOT,'route','base.kicad_pcb')   # bottle_single footprints only (scripts/strip_base.py)
MODE=sys.argv[1] if len(sys.argv)>1 else 'final'
MM=pcbnew.FromMM; T=pcbnew.ToMM
X0,Y0=100.0,100.0
W,H=48.0,43.0
KEEP=1.5
def V(x,y): return pcbnew.VECTOR2I(MM(X0+x),MM(Y0+y))

# ---- layout (relative mm) ----
XL,XR,Y1=2.4,27.8,2.4            # DevKit header rows, pin 1 at the antenna (top) edge; antenna overhangs the top edge
def yk(k): return Y1+(k-1)*2.54
DEV=(XL-1.75,Y1-8.1,XR+1.75,Y1+35.56+7.84)   # DevKit V1 body ~28.9 x 51.5 (overhangs top and bottom edges)
HXC=((XL+XR)/2,25.0)             # HX711 module centre (module on the BACK, between the DevKit rows)
RY2,RY1=8.6,16.22                # resistor pads (vertical): pad 2 (LED side) top, pad 1 (GPIO side) bottom
PLACE={ # ref: (x,y,rot) of pad 1, top side
 'J101':(XL,Y1,0),'J102':(XR,Y1,0),
 'D102':(33.3,3.3,0),            # white LED, top edge
 'D101':(38.95,3.3,0),           # RGB LED, top-right corner
 'R104':(31.4,RY1,90),'R101':(34.6,RY1,90),'R102':(37.8,RY1,90),'R103':(41.0,RY1,90),'R105':(44.2,RY1,90),
 'BZ101':(35.0,23.9,0),          # buzzer centre (38.8,23.9)
 'J106':(31.6,32.0,90),          # spare header, horizontal row (check direction below)
 'J105':(34.5,37.5,0),           # load-cell JST, bottom edge
}
cx,cy=HXC
HXPADS={'J103':[(cx+3.81-2.54*k,cy-15.24) for k in range(4)],      # GND DT SCK VCC  (module seen from below = normal top view)
        'J104':[(cx+6.35-2.54*k,cy+15.24) for k in range(6)]}      # E+ E- A- A+ B- B+
LBL={'R101':'470 R','R102':'100 G','R103':'100 B','R104':'100 W','R105':'10k DNP'}
J1=['EN','VP/36','VN/39','34','35','32 DT','33 SCK','25 WHT','26 BUZ','27 R','14 G','12 B','13','GND','VIN 5V']
J2=['23','22','TX0','RX0','21','19','18','5','17','16','4','2','15','GND','3V3']

board=pcbnew.LoadBoard(SRC)
assert len(board.GetTracks())==0 and len(board.Zones())==0
fps={f.GetReference():f for f in board.GetFootprints()}
assert sorted(fps)==sorted(['BZ101','D101','D102','J101','J102','J103','J104','J105','J106','R101','R102','R103','R104','R105'])
ds=board.GetDesignSettings(); ds.m_CopperEdgeClearance=MM(KEEP if MODE=='final' else 0.3)
ds.m_MinClearance=MM(0.2); ds.m_TrackMinWidth=MM(0.2); ds.m_HoleClearance=MM(0.25)
ns=ds.m_NetSettings
d=ns.GetDefaultNetclass(); d.SetTrackWidth(MM(0.4)); d.SetClearance(MM(0.2)); d.SetViaDiameter(MM(0.8)); d.SetViaDrill(MM(0.4))
pw=pcbnew.NETCLASS('Power'); pw.SetTrackWidth(MM(0.6)); pw.SetClearance(MM(0.2)); pw.SetViaDiameter(MM(0.8)); pw.SetViaDrill(MM(0.4)); ns.SetNetclass('Power',pw)
for n in ('5V','3V3','GND'): ns.SetNetclassPatternAssignment('/%s_A'%n,'Power')
for r,(x,y,rot) in PLACE.items():
    f=fps[r]; f.SetOrientationDegrees(rot); f.SetPosition(V(x,y))
# J106: make pins run +x from pad 1
f=fps['J106']
if T(f.Pads()[1].GetPosition().x)<T(f.GetPosition().x): f.SetOrientationDegrees(-90); f.SetPosition(V(*PLACE['J106'][:2]))
# HX711 headers on the back, pads at the computed targets
def padpos(f): return {p.GetNumber():(round(T(p.GetPosition().x)-X0,3),round(T(p.GetPosition().y)-Y0,3)) for p in f.Pads()}
for r,tg in HXPADS.items():
    f=fps[r]; f.SetOrientationDegrees(0); f.SetPosition(V(*tg[0]))
    if not f.IsFlipped(): f.Flip(f.GetPosition(),pcbnew.FLIP_DIRECTION_LEFT_RIGHT)
    ok=False
    for rot in (0,90,180,270):
        f.SetOrientationDegrees(rot); f.SetPosition(V(*tg[0])); pp=padpos(f)
        if all(abs(pp[str(i+1)][0]-tg[i][0])<1e-3 and abs(pp[str(i+1)][1]-tg[i][1])<1e-3 for i in range(len(tg))): ok=True; break
    assert ok,(r,pp,tg)
    assert f.GetLayer()==pcbnew.B_Cu
for r in ('J101','J102'):
    for p in fps[r].Pads():
        if p.GetNumber()=='14': p.SetLocalZoneConnection(pcbnew.ZONE_CONNECTION_FULL)
for f in fps.values():
    f.Reference().SetVisible(False)

def shape(a,b,layer,w):
    s=pcbnew.PCB_SHAPE(board); s.SetShape(pcbnew.SHAPE_T_SEGMENT); s.SetLayer(layer); s.SetWidth(MM(w))
    s.SetStart(V(*a)); s.SetEnd(V(*b)); board.Add(s)
def rect(x0,y0,x1,y1,layer,w=0.1):
    for a,b in [((x0,y0),(x1,y0)),((x1,y0),(x1,y1)),((x1,y1),(x0,y1)),((x0,y1),(x0,y0))]: shape(a,b,layer,w)
def setpoly(z,pts):
    o=z.Outline(); o.NewOutline()
    for p in pts: o.Append(MM(X0+p[0]),MM(Y0+p[1]))
def ruleArea(name,pts):
    ko=pcbnew.ZONE(board); ko.SetIsRuleArea(True); ls=pcbnew.LSET(); ls.AddLayer(pcbnew.F_Cu); ls.AddLayer(pcbnew.B_Cu); ko.SetLayerSet(ls)
    ko.SetDoNotAllowTracks(True); ko.SetDoNotAllowVias(True); ko.SetDoNotAllowZoneFills(True)
    ko.SetDoNotAllowPads(False); ko.SetDoNotAllowFootprints(False); ko.SetZoneName(name); setpoly(ko,pts); board.Add(ko)
L,R,C=pcbnew.GR_TEXT_H_ALIGN_LEFT,pcbnew.GR_TEXT_H_ALIGN_RIGHT,pcbnew.GR_TEXT_H_ALIGN_CENTER
def text(t,x,y,just=C,size=0.8,th=0.13,rot=0,layer=pcbnew.F_SilkS):
    tx=pcbnew.PCB_TEXT(board); tx.SetText(t); tx.SetPosition(V(x,y)); tx.SetLayer(layer)
    tx.SetTextSize(pcbnew.VECTOR2I(MM(size),MM(size))); tx.SetTextThickness(MM(th)); tx.SetHorizJustify(just)
    tx.SetVertJustify(pcbnew.GR_TEXT_V_ALIGN_CENTER); tx.SetTextAngleDegrees(rot)
    if layer==pcbnew.B_SilkS: tx.SetMirrored(True)
    board.Add(tx)

# antenna keep-out: no tracks/vias/pour in the top strip under the DevKit (antenna itself overhangs the top edge)
ruleArea('DevKit antenna keep-out',[(0,0),(DEV[2]+0.5,0),(DEV[2]+0.5,3.6),(0,3.6)])
rect(DEV[0],max(DEV[1],0),DEV[2],min(DEV[3],H),pcbnew.F_Fab)

if MODE=='place':
    rect(KEEP-0.3,KEEP-0.3,W-KEEP+0.3,H-KEEP+0.3,pcbnew.Edge_Cuts,0.1)   # router outline + 0.3 mm router edge clearance = 1.5 mm from the real edge
    out=os.path.join(ROOT,'route','compact_route.kicad_pcb'); pcbnew.SaveBoard(out,board)
    b2=pcbnew.LoadBoard(out); print('dsn',pcbnew.ExportSpecctraDSN(b2,os.path.join(ROOT,'route','compact_route.dsn')))
    # placement report: pad extents and footprint courtyard overlaps
    for r,f in sorted(fps.items()):
        pp=padpos(f); xs=[p[0] for p in pp.values()]; ys=[p[1] for p in pp.values()]
        print(r,'layer',f.GetLayerName(),'rot',f.GetOrientationDegrees(),'pads x %.2f..%.2f y %.2f..%.2f'%(min(xs),max(xs),min(ys),max(ys)))
    sys.exit(0)

rect(0,0,W,H,pcbnew.Edge_Cuts,0.1)
RT=json.load(open(os.path.join(ROOT,'route','tracks.json')))
NET={n.GetNetname():n for n in board.GetNetInfo().NetsByName().values()} if False else None
nets=board.GetNetsByName()
LY={'F.Cu':pcbnew.F_Cu,'B.Cu':pcbnew.B_Cu}
for sg in RT['segs']:
    n=pcbnew.PCB_TRACK(board); n.SetStart(pcbnew.VECTOR2I(MM(sg['a'][0]),MM(sg['a'][1]))); n.SetEnd(pcbnew.VECTOR2I(MM(sg['b'][0]),MM(sg['b'][1])))
    n.SetWidth(MM(sg['w'])); n.SetLayer(LY[sg['layer']]); n.SetNet(nets['/'+sg['net']]); board.Add(n)
for vv in RT['vias']:
    v=pcbnew.PCB_VIA(board); v.SetPosition(pcbnew.VECTOR2I(MM(vv['x']),MM(vv['y']))); v.SetWidth(MM(0.8)); v.SetDrill(MM(0.4))
    v.SetLayerPair(pcbnew.F_Cu,pcbnew.B_Cu); v.SetNet(nets['/'+vv['net']]); board.Add(v)
z=pcbnew.ZONE(board); z.SetLayer(pcbnew.B_Cu); z.SetNet(nets['/GND_A'])
setpoly(z,[(KEEP+0.1,KEEP+0.1),(W-KEEP-0.1,KEEP+0.1),(W-KEEP-0.1,H-KEEP-0.1),(KEEP+0.1,H-KEEP-0.1)])
z.SetLocalClearance(MM(0.3)); z.SetMinThickness(MM(0.25)); z.SetPadConnection(pcbnew.ZONE_CONNECTION_THT_THERMAL)
z.SetThermalReliefGap(MM(0.4)); z.SetThermalReliefSpokeWidth(MM(0.5)); z.SetZoneName('GND bottom'); z.SetAssignedPriority(0); board.Add(z)

# ---- silkscreen (top); all text >= 0.8 mm ----
rect(DEV[0],0.4,DEV[2],H-0.4,pcbnew.F_SilkS,0.12)      # DevKit sits here (its body continues past the top and bottom edges)
for k in range(1,16):
    text(J1[k-1],XL+1.9,yk(k),L); text(J2[k-1],XR-1.9,yk(k),R)
text('ANTENNA OVERHANGS THIS EDGE',(XL+XR)/2,1.1,C)
text('USB END',4.9,41.5,C)
text('ESP32 DEVKIT V1 30-PIN - SOLDER IN',(XL+XR)/2-2.0,cy,C,0.9,0.15,90)
text('BOTTLE BASE v2 COMPACT',(XL+XR)/2,cy,C,0.9,0.15,90)
text('HX711 ON BACK: FIT FIRST, TRIM PINS FLUSH',(XL+XR)/2+2.0,cy,C,0.8,0.13,90)
for r,lab in LBL.items():
    f=fps[r]; x=T(f.GetPosition().x)-X0; text(lab,x,(RY1+RY2)/2,C,0.8,0.12,90)
text('BUZZER',38.8,27.6,C)
text('LOAD CELL',46.85,38.6,C,0.8,0.12,90)
text('SPARE',46.3,31.6,C,0.8,0.12,90)
# ---- silkscreen (bottom, mirrored) ----
rect(cx-10,cy-16.95,cx+10,min(cy+16.95,H-0.4),pcbnew.B_SilkS,0.12)
text('HX711 MODULE',cx,cy-3.0,C,0.9,0.15,0,pcbnew.B_SilkS)
text('parts facing out',cx,cy-1.5,C,0.8,0.12,0,pcbnew.B_SilkS)
text('check pin names',cx,cy,C,0.8,0.12,0,pcbnew.B_SilkS)
for i,nm in enumerate(['GND','DT','SCK','VCC']):
    x,y=HXPADS['J103'][i]; text(nm,x,y+2.3,C,0.8,0.12,0,pcbnew.B_SilkS)
for i,nm in enumerate(['E+','E-','A-','A+','B-','B+']):
    x,y=HXPADS['J104'][i]; text(nm,x,y-2.3,C,0.8,0.12,0,pcbnew.B_SilkS)
pp=padpos(fps['J106'])
for i,nm in enumerate(['5V','GND','3V3','13','4','16']):
    x,y=pp[str(i+1)]; text(nm,x,y-1.9,C,0.8,0.12,0,pcbnew.B_SilkS)
pp=padpos(fps['J105'])
for i,nm in enumerate(['E+','E-','A-','A+']):
    x,y=pp[str(i+1)]; text(nm,x,y+1.9,C,0.8,0.12,0,pcbnew.B_SilkS)
text('RGB',42.2,7.0,C,0.8,0.12,0,pcbnew.B_SilkS); text('WHITE',34.6,7.0,C,0.8,0.12,0,pcbnew.B_SilkS)
text('BOTTLE BASE v2',39.0,12.4,C,0.8,0.12,0,pcbnew.B_SilkS)
out=os.path.join(ROOT,'bottle_compact.kicad_pcb')
pcbnew.SaveBoard(out,board)
b2=pcbnew.LoadBoard(out); b2.BuildConnectivity(); pcbnew.ZONE_FILLER(b2).Fill(b2.Zones()); pcbnew.SaveBoard(out,b2)
print('saved',out,len(RT['segs']),'segments',len(RT['vias']),'vias')

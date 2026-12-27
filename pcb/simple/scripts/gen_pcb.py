"""Build esp32_carrier.kicad_pcb from outputs/esp32_carrier.net with hand-placed parts and hand routing (pcbnew API, KiCad 10)."""
import sys, os, math
HERE=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,HERE)
import pcbnew
from sexp import parse, find, find1
from design import J1, J2, J3, J4
FPDIR='/Applications/KiCad/KiCad.app/Contents/SharedSupport/footprints'
ROOT=os.path.abspath(os.path.join(HERE,'..'))
MM=pcbnew.FromMM
def V(x,y): return pcbnew.VECTOR2I(MM(x),MM(y))

# ---------------- geometry ----------------
XL,XR=159.41077,184.81077          # socket rows, 25.4 mm apart, centred on the end flats (158 .. 186.22154)
Y1=118.7                            # socket pin 1 (antenna end)
def yk(k): return Y1+(k-1)*2.54     # socket pin k
X3,Y3=193.0,117.43                  # east header J3 (pin 1 north)
def y3(i): return Y3+(i-1)*2.54
Y4=102.5                            # spare header J4, pins run along +X
def x4(p): return 172.11077+(p-3.5)*2.54
PLACE={'J1':(XL,Y1,0),'J2':(XR,Y1,0),'J3':(X3,Y3,0),'J4':(x4(1),Y4,90)}
DEVKIT=(172.11077-14.0,110.5,172.11077+14.0,162.0)   # assumed 28 x 51.5 mm DevKit body
ANT=(163.2,108.5,181.0,120.5)                          # antenna keep-out (module is ~18 mm wide, centred)

net=parse(open(os.path.join(ROOT,'outputs/esp32_carrier.net')).read())[0]
comps=find1(net,'components'); nets=find1(net,'nets')
out=os.path.join(ROOT,'esp32_carrier.kicad_pcb')
board=pcbnew.BOARD()
ds=board.GetDesignSettings()
ds.SetCopperLayerCount(2)
ds.SetBoardThickness(MM(1.6))
ds.m_CopperEdgeClearance=MM(0.5)
ds.m_MinClearance=MM(0.2)
ds.m_TrackMinWidth=MM(0.2)
ds.m_HoleClearance=MM(0.25)
ns=ds.m_NetSettings
d=ns.GetDefaultNetclass(); d.SetTrackWidth(MM(0.4)); d.SetClearance(MM(0.2)); d.SetViaDiameter(MM(0.8)); d.SetViaDrill(MM(0.4))
pw=pcbnew.NETCLASS('Power'); pw.SetTrackWidth(MM(0.6)); pw.SetClearance(MM(0.2)); pw.SetViaDiameter(MM(0.8)); pw.SetViaDrill(MM(0.4))
ns.SetNetclass('Power',pw)
for n in ['+5V','+3V3','GND']: ns.SetNetclassPatternAssignment(n,'Power')

fps={}
for c in find(comps,'comp'):
    ref=find1(c,'ref')[1]; val=find1(c,'value')[1]; lib,name=find1(c,'footprint')[1].split(':')
    fp=pcbnew.FootprintLoad(os.path.join(FPDIR,lib+'.pretty'),name)
    fp.SetFPID(pcbnew.LIB_ID(lib,name)); fp.SetReference(ref); fp.SetValue(val)
    fp.SetPath(pcbnew.KIID_PATH('/'+find1(c,'tstamps')[1]))
    board.Add(fp)
    x,y,rot=PLACE[ref]; fp.SetPosition(V(x,y)); fp.SetOrientationDegrees(rot)
    for f in (fp.Reference(),fp.Value()):
        f.SetLayer(pcbnew.F_Fab)
    fps[ref]=fp
NET={}
for n in find(nets,'net'):
    name=find1(n,'name')[1]; ni=pcbnew.NETINFO_ITEM(board,name); board.Add(ni); NET[name]=ni; NET[name.lstrip("/")]=ni
    for node in find(n,'node'):
        r=find1(node,'ref')[1]; pin=find1(node,'pin')[1]
        for pad in fps[r].Pads():
            if pad.GetNumber()==pin: pad.SetNet(ni)

# ---------------- outline (copied from ../bottle_base.kicad_pcb) ----------------
def shape(kind,pts,layer,w):
    s=pcbnew.PCB_SHAPE(board); s.SetShape(kind); s.SetLayer(layer); s.SetWidth(MM(w))
    if kind==pcbnew.SHAPE_T_ARC: s.SetArcGeometry(*[V(*p) for p in pts])
    else: s.SetStart(V(*pts[0])); s.SetEnd(V(*pts[1]))
    board.Add(s)
SEG=pcbnew.SHAPE_T_SEGMENT
shape(SEG,[(158,97),(186.22154,97)],pcbnew.Edge_Cuts,0.1)
shape(SEG,[(158,163),(158,97)],pcbnew.Edge_Cuts,0.1)
shape(pcbnew.SHAPE_T_ARC,[(186.22154,97),(199,130),(186.22154,163)],pcbnew.Edge_Cuts,0.1)
shape(SEG,[(186.22154,163),(158,163)],pcbnew.Edge_Cuts,0.1)
def rect(r,layer,w=0.1):
    x0,y0,x1,y1=r
    for a,b in [((x0,y0),(x1,y0)),((x1,y0),(x1,y1)),((x1,y1),(x0,y1)),((x0,y1),(x0,y0))]: shape(SEG,[a,b],layer,w)
rect(DEVKIT,pcbnew.F_Fab); rect(DEVKIT,pcbnew.Dwgs_User); rect(ANT,pcbnew.Dwgs_User)

# ---------------- routing ----------------
F,B=pcbnew.F_Cu,pcbnew.B_Cu
def track(layer,w,netname,pts):
    for a,b in zip(pts,pts[1:]):
        t=pcbnew.PCB_TRACK(board); t.SetStart(V(*a)); t.SetEnd(V(*b)); t.SetWidth(MM(w)); t.SetLayer(layer); t.SetNet(NET[netname]); board.Add(t)
SIG,PWR=0.4,0.6
# bottle signals: J1 pin k -> J3 pin k+1, straight across on top copper (between J2 pads)
for k in range(6,13):
    track(F,SIG,J1[k-1][1],[(XL,yk(k)),(XL+1.27,yk(k)+1.27),(X3,yk(k)+1.27)])
# GND: tie both DevKit GND pins (top), J2 GND -> J3 GND (bottom)
track(F,0.8,'GND',[(XL,yk(14)),(XR,yk(14))])
track(B,PWR,'GND',[(XR,yk(14)),(188.3,yk(14)),(188.3,y3(6)),(X3,y3(6)),(X3,y3(5))])
# west feeders on bottom, hugging J1 (outside the antenna footprint), up to the spare header
track(B,SIG,'IO13_SPARE',[(XL,yk(13)),(161.0,yk(13)),(161.0,99.6),(x4(4),99.6),(x4(4),Y4)])
track(B,PWR,'GND',[(XL,yk(14)),(161.85,yk(14)),(161.85,100.8),(x4(2),100.8),(x4(2),Y4)])
track(B,PWR,'+5V',[(XL,yk(15)),(162.7,yk(15)),(162.7,Y4),(x4(1),Y4)])
# east feeders on bottom, hugging J2
track(B,SIG,'IO16_SPARE',[(XR,yk(10)),(183.3,yk(10)),(183.3,Y4),(x4(6),Y4)])
track(B,SIG,'IO4_SPARE',[(XR,yk(11)),(182.55,yk(11)),(182.55,104.0),(x4(5),104.0),(x4(5),Y4)])
track(B,PWR,'+3V3',[(XR,yk(15)),(181.7,yk(15)),(181.7,105.0),(x4(3),105.0),(x4(3),Y4)])
# 5V and 3V3 from the spare header round the north-east corner to J3 (top copper)
track(F,PWR,'+5V',[(x4(1),Y4),(x4(1),99.0),(186.1,99.0),(188.5,102.0),(191.1,106.0),(193.0,110.0),(X3,y3(1)),(X3,y3(2))])
track(F,PWR,'+3V3',[(x4(3),Y4),(x4(3),100.3),(185.9,100.3),(188.7,104.0),(190.6,108.0),(190.6,y3(3)),(X3,y3(3)),(X3,y3(4))])

# ---------------- zones ----------------
def setpoly(z,pts):
    o=z.Outline(); o.NewOutline()
    for p in pts: o.Append(MM(p[0]),MM(p[1]))
z=pcbnew.ZONE(board); z.SetLayer(B); z.SetNet(NET['GND'])
setpoly(z,[(157,ANT[3]),(201,ANT[3]),(201,164),(157,164)])    # whole board south of the antenna band; fill is clipped to the outline
z.SetLocalClearance(MM(0.3)); z.SetMinThickness(MM(0.25)); z.SetPadConnection(pcbnew.ZONE_CONNECTION_THT_THERMAL)
z.SetThermalReliefGap(MM(0.4)); z.SetThermalReliefSpokeWidth(MM(0.5)); z.SetZoneName('GND bottom'); board.Add(z)
ko=pcbnew.ZONE(board); ko.SetIsRuleArea(True); ls=pcbnew.LSET(); ls.AddLayer(F); ls.AddLayer(B); ko.SetLayerSet(ls)
ko.SetDoNotAllowTracks(True); ko.SetDoNotAllowVias(True); ko.SetDoNotAllowZoneFills(True); ko.SetDoNotAllowPads(False); ko.SetDoNotAllowFootprints(False)
ko.SetZoneName('DevKit antenna keep-out'); setpoly(ko,[(ANT[0],ANT[1]),(ANT[2],ANT[1]),(ANT[2],ANT[3]),(ANT[0],ANT[3])]); board.Add(ko)

# ---------------- silkscreen ----------------
L,R,C=pcbnew.GR_TEXT_H_ALIGN_LEFT,pcbnew.GR_TEXT_H_ALIGN_RIGHT,pcbnew.GR_TEXT_H_ALIGN_CENTER
def text(t,x,y,just=C,size=0.9,th=0.15,rot=0,layer=pcbnew.F_SilkS):
    tx=pcbnew.PCB_TEXT(board); tx.SetText(t); tx.SetPosition(V(x,y)); tx.SetLayer(layer)
    tx.SetTextSize(V(size,size)); tx.SetTextThickness(MM(th)); tx.SetHorizJustify(just)
    tx.SetVertJustify(pcbnew.GR_TEXT_V_ALIGN_CENTER); tx.SetTextAngleDegrees(rot); board.Add(tx)
SL=['EN','VP','VN','34','35','32 DT','33 SCK','25 WHT','26 BUZ','27 R','14 G','12 B','13','GND','5V VIN']
SR=['23','22','TX0','RX0','21','19','18','5','17','16','4','2','15','GND','3V3']
for k in range(1,16):
    text(SL[k-1],XL+1.9,yk(k),L,0.85)
    text(SR[k-1],XR-1.9,yk(k),R,0.85)
S3=['5V','5V','3V3','3V3','GND','GND','32 DT','33 SCK','25 WHT','26 BUZ','27 R','14 G','12 B']
for i in range(1,14): text(S3[i-1],X3-1.75,y3(i),R,0.8,0.13)
for p,t in enumerate(['5V','GND','3V3','13','4','16'],1): text(t,x4(p),Y4+2.2,C,0.8,0.12)
text('SPARE',x4(1)-1.9,Y4,R,0.85)
text('ANTENNA END',172.11,122.3,C,1.0)
text('USB END',172.11,159.6,C,1.0)
text('ESP32 DEVKIT V1  30-PIN',172.11,138.0,C,1.1,0.17,90)
text('5V = DevKit VIN',172.11,154.6,C,0.8,0.13)
text('BOTTLE CARRIER v1',172.11,156.9,C,0.8,0.13)
text('J1',XL,Y1-2.3,C,0.8,0.13); text('J2',XR,Y1-2.3,C,0.8,0.13); text('J3',X3+1.9,Y3-2.2,L,0.8,0.13); text('J4',x4(6)+2.2,Y4,L,0.8,0.13)
text('No mounting holes by design. Hand-solder: female 1x15 sockets J1/J2 (DevKit plugs in), male headers J3/J4. All THT, top side.',150,168,L,1.0,0.15,0,pcbnew.Cmts_User)

pcbnew.SaveBoard(out,board)
# refill on a freshly loaded board so connectivity/outline are built
b2=pcbnew.LoadBoard(out); b2.BuildConnectivity()
pcbnew.ZONE_FILLER(b2).Fill(b2.Zones()); pcbnew.SaveBoard(out,b2)
print('saved',out)

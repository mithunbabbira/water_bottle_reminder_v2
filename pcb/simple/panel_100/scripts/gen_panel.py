"""100 x 100 mm board with two identical, electrically separate ESP32 DevKit carriers (A left, B right).
Same placement + routing as ../esp32_carrier.kicad_pcb, translated into each 50 mm half. No V-cut, no slots,
no mouse bites: one rectangular outline and a silkscreen CUT line at x=150."""
import sys, os
HERE=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,HERE)
import pcbnew
from sexp import parse, find, find1
from design import J1
FPDIR='/Applications/KiCad/KiCad.app/Contents/SharedSupport/footprints'
ROOT=os.path.abspath(os.path.join(HERE,'..'))
MM=pcbnew.FromMM
X0,Y0,W,H=100.0,100.0,100.0,100.0
CUT=X0+W/2
KEEP=1.5                                  # copper/pads/silk distance from the cut line and outer edge
COPIES=[('A',100,-51.2,20.5),('B',200,-1.2,20.5)]   # copy, ref base, dx, dy (from the D-carrier coordinates)

net=parse(open(os.path.join(ROOT,'outputs/esp32_carrier_2up.net')).read())[0]
comps=find1(net,'components'); nets=find1(net,'nets')
out=os.path.join(ROOT,'esp32_carrier_2up.kicad_pcb')
board=pcbnew.BOARD()
ds=board.GetDesignSettings(); ds.SetCopperLayerCount(2); ds.SetBoardThickness(MM(1.6))
ds.m_CopperEdgeClearance=MM(KEEP); ds.m_MinClearance=MM(0.2); ds.m_TrackMinWidth=MM(0.2); ds.m_HoleClearance=MM(0.25)
ns=ds.m_NetSettings
d=ns.GetDefaultNetclass(); d.SetTrackWidth(MM(0.4)); d.SetClearance(MM(0.2)); d.SetViaDiameter(MM(0.8)); d.SetViaDrill(MM(0.4))
pw=pcbnew.NETCLASS('Power'); pw.SetTrackWidth(MM(0.6)); pw.SetClearance(MM(0.2)); ns.SetNetclass('Power',pw)
for cp,_,_,_ in COPIES:
    for n in ('5V','3V3','GND'): ns.SetNetclassPatternAssignment('/%s_%s'%(n,cp),'Power')

fps={}
for c in find(comps,'comp'):
    ref=find1(c,'ref')[1]; val=find1(c,'value')[1]; lib,name=find1(c,'footprint')[1].split(':')
    fp=pcbnew.FootprintLoad(os.path.join(FPDIR,lib+'.pretty'),name)
    fp.SetFPID(pcbnew.LIB_ID(lib,name)); fp.SetReference(ref); fp.SetValue(val)
    fp.SetPath(pcbnew.KIID_PATH('/'+find1(c,'tstamps')[1]))
    for f in (fp.Reference(),fp.Value()): f.SetLayer(pcbnew.F_Fab)
    board.Add(fp); fps[ref]=fp
NET={}
for n in find(nets,'net'):
    name=find1(n,'name')[1]; ni=pcbnew.NETINFO_ITEM(board,name); board.Add(ni); NET[name.lstrip('/')]=ni
    for node in find(n,'node'):
        r=find1(node,'ref')[1]; pin=find1(node,'pin')[1]
        for pad in fps[r].Pads():
            if pad.GetNumber()==pin: pad.SetNet(ni)

SEG=pcbnew.SHAPE_T_SEGMENT
def shape(a,b,layer,w):
    s=pcbnew.PCB_SHAPE(board); s.SetShape(SEG); s.SetLayer(layer); s.SetWidth(MM(w))
    s.SetStart(pcbnew.VECTOR2I(MM(a[0]),MM(a[1]))); s.SetEnd(pcbnew.VECTOR2I(MM(b[0]),MM(b[1]))); board.Add(s)
def rect(x0,y0,x1,y1,layer,w=0.1):
    for a,b in [((x0,y0),(x1,y0)),((x1,y0),(x1,y1)),((x1,y1),(x0,y1)),((x0,y1),(x0,y0))]: shape(a,b,layer,w)
rect(X0,Y0,X0+W,Y0+H,pcbnew.Edge_Cuts,0.1)            # the ONLY Edge.Cuts: one plain 100 x 100 rectangle
def setpoly(z,pts):
    o=z.Outline(); o.NewOutline()
    for p in pts: o.Append(MM(p[0]),MM(p[1]))
def ruleArea(name,pts,pads=False):
    ko=pcbnew.ZONE(board); ko.SetIsRuleArea(True); ls=pcbnew.LSET(); ls.AddLayer(pcbnew.F_Cu); ls.AddLayer(pcbnew.B_Cu); ko.SetLayerSet(ls)
    ko.SetDoNotAllowTracks(True); ko.SetDoNotAllowVias(True); ko.SetDoNotAllowZoneFills(True)
    ko.SetDoNotAllowPads(pads); ko.SetDoNotAllowFootprints(pads); ko.SetZoneName(name); setpoly(ko,pts); board.Add(ko)
ruleArea('cut line keep-out (no copper within 1.5 mm)',[(CUT-KEEP,Y0),(CUT+KEEP,Y0),(CUT+KEEP,Y0+H),(CUT-KEEP,Y0+H)],pads=True)

L,R,C=pcbnew.GR_TEXT_H_ALIGN_LEFT,pcbnew.GR_TEXT_H_ALIGN_RIGHT,pcbnew.GR_TEXT_H_ALIGN_CENTER
def text(t,x,y,just=C,size=0.9,th=0.15,rot=0,layer=pcbnew.F_SilkS):
    tx=pcbnew.PCB_TEXT(board); tx.SetText(t); tx.SetPosition(pcbnew.VECTOR2I(MM(x),MM(y))); tx.SetLayer(layer)
    tx.SetTextSize(pcbnew.VECTOR2I(MM(size),MM(size))); tx.SetTextThickness(MM(th)); tx.SetHorizJustify(just)
    tx.SetVertJustify(pcbnew.GR_TEXT_V_ALIGN_CENTER); tx.SetTextAngleDegrees(rot)
    if layer==pcbnew.B_SilkS: tx.SetMirrored(True)
    board.Add(tx)

def carrier(cp,base,dx,dy):
    def P(x,y): return pcbnew.VECTOR2I(MM(x+dx),MM(y+dy))
    XL,XR,Y1=159.41077,184.81077,118.7
    yk=lambda k: Y1+(k-1)*2.54
    X3,Y3=193.0,117.43; y3=lambda i: Y3+(i-1)*2.54
    Y4=102.5; x4=lambda p: 172.11077+(p-3.5)*2.54
    ANT=(163.2,108.5,181.0,120.5)
    ref=lambda n: 'J%d'%(base+n)
    for n,(x,y,rot) in {1:(XL,Y1,0),2:(XR,Y1,0),3:(X3,Y3,0),4:(x4(1),Y4,90)}.items():
        fp=fps[ref(n)]; fp.SetPosition(P(x,y)); fp.SetOrientationDegrees(rot)
    dk=(158.11077,110.5,186.11077,162.0)
    rect(dk[0]+dx,dk[1]+dy,dk[2]+dx,dk[3]+dy,pcbnew.F_Fab)
    rect(ANT[0]+dx,ANT[1]+dy,ANT[2]+dx,ANT[3]+dy,pcbnew.Dwgs_User)
    def track(layer,w,n,pts):
        ni=NET[n+'_'+cp]
        for a,b in zip(pts,pts[1:]):
            t=pcbnew.PCB_TRACK(board); t.SetStart(P(*a)); t.SetEnd(P(*b)); t.SetWidth(MM(w)); t.SetLayer(layer); t.SetNet(ni); board.Add(t)
    F,B=pcbnew.F_Cu,pcbnew.B_Cu; SIG,PWR=0.4,0.6
    for k in range(6,13): track(F,SIG,J1[k-1][1],[(XL,yk(k)),(XL+1.27,yk(k)+1.27),(X3,yk(k)+1.27)])
    track(F,0.8,'GND',[(XL,yk(14)),(XR,yk(14))])
    track(B,PWR,'GND',[(XR,yk(14)),(188.3,yk(14)),(188.3,y3(6)),(X3,y3(6)),(X3,y3(5))])
    track(B,SIG,'IO13_SPARE',[(XL,yk(13)),(161.0,yk(13)),(161.0,99.6),(x4(4),99.6),(x4(4),Y4)])
    track(B,PWR,'GND',[(XL,yk(14)),(161.85,yk(14)),(161.85,100.8),(x4(2),100.8),(x4(2),Y4)])
    track(B,PWR,'5V',[(XL,yk(15)),(162.7,yk(15)),(162.7,Y4),(x4(1),Y4)])
    track(B,SIG,'IO16_SPARE',[(XR,yk(10)),(183.3,yk(10)),(183.3,Y4),(x4(6),Y4)])
    track(B,SIG,'IO4_SPARE',[(XR,yk(11)),(182.55,yk(11)),(182.55,104.0),(x4(5),104.0),(x4(5),Y4)])
    track(B,PWR,'3V3',[(XR,yk(15)),(181.7,yk(15)),(181.7,105.0),(x4(3),105.0),(x4(3),Y4)])
    track(F,PWR,'5V',[(x4(1),Y4),(x4(1),99.0),(186.1,99.0),(188.5,102.0),(191.1,106.0),(193.0,110.0),(X3,y3(1)),(X3,y3(2))])
    track(F,PWR,'3V3',[(x4(3),Y4),(x4(3),100.3),(185.9,100.3),(188.7,104.0),(190.6,108.0),(190.6,y3(3)),(X3,y3(3)),(X3,y3(4))])
    # GND pour on the bottom of this half only, south of the antenna band, inset from edge and cut
    hx0=X0 if cp=='A' else CUT; hx1=CUT if cp=='A' else X0+W
    z=pcbnew.ZONE(board); z.SetLayer(B); z.SetNet(NET['GND_'+cp])
    setpoly(z,[(hx0+KEEP+0.1,ANT[3]+dy),(hx1-KEEP-0.1,ANT[3]+dy),(hx1-KEEP-0.1,Y0+H-KEEP-0.1),(hx0+KEEP+0.1,Y0+H-KEEP-0.1)])
    z.SetLocalClearance(MM(0.3)); z.SetMinThickness(MM(0.25)); z.SetPadConnection(pcbnew.ZONE_CONNECTION_THT_THERMAL)
    z.SetThermalReliefGap(MM(0.4)); z.SetThermalReliefSpokeWidth(MM(0.5)); z.SetZoneName('GND bottom '+cp); board.Add(z)
    ruleArea('DevKit antenna keep-out '+cp,[(ANT[0]+dx,ANT[1]+dy),(ANT[2]+dx,ANT[1]+dy),(ANT[2]+dx,ANT[3]+dy),(ANT[0]+dx,ANT[3]+dy)])
    T=lambda t,x,y,*a,**k: text(t,x+dx,y+dy,*a,**k)
    SL=['EN','VP','VN','34','35','32 DT','33 SCK','25 WHT','26 BUZ','27 R','14 G','12 B','13','GND','5V VIN']
    SR=['23','22','TX0','RX0','21','19','18','5','17','16','4','2','15','GND','3V3']
    for k in range(1,16): T(SL[k-1],XL+1.9,yk(k),L,0.85); T(SR[k-1],XR-1.9,yk(k),R,0.85)
    S3=['5V','5V','3V3','3V3','GND','GND','32 DT','33 SCK','25 WHT','26 BUZ','27 R','14 G','12 B']
    for i in range(1,14): T(S3[i-1],X3-1.75,y3(i),R,0.8,0.13)
    for p,t in enumerate(['5V','GND','3V3','13','4','16'],1): T(t,x4(p),Y4+2.2,C,0.8,0.12)
    T('SPARE',x4(1)-1.9,Y4,R,0.85)
    T('ANTENNA END',172.11,122.3,C,1.0); T('USB END',172.11,159.6,C,1.0)
    T('ESP32 DEVKIT V1  30-PIN',172.11,138.0,C,1.1,0.17,90)
    T('5V = DevKit VIN',172.11,154.6,C,0.8,0.13); T('BOTTLE CARRIER v1  COPY '+cp,172.11,156.9,C,0.8,0.13)
    T(ref(1),XL,Y1-2.3,C,0.8,0.13); T(ref(2),XR,Y1-2.3,C,0.8,0.13); T(ref(3),X3+1.9,Y3-2.2,L,0.8,0.13); T(ref(4),x4(6)+2.2,Y4,L,0.8,0.13)
    text(cp,(hx0+hx1)/2,Y0+6,C,3.0,0.4)

for c in COPIES: carrier(*c)
# hand-cut guide: silkscreen line on both sides, broken where the CUT labels sit
for layer in (pcbnew.F_SilkS,pcbnew.B_SilkS):
    for ya,yb in [(Y0+1.0,Y0+8.0),(Y0+12.0,Y0+H-12.0),(Y0+H-8.0,Y0+H-1.0)]: shape((CUT,ya),(CUT,yb),layer,0.2)
    for yy in (Y0+10.0,Y0+H-10.0): text('CUT',CUT,yy,C,1.2,0.2,90,layer)
text('2-up panel, one 100 x 100 mm outline. NO V-cut, NO slots, NO mouse bites (keeps the <=100x100 prototype price). Saw/score along the silkscreen CUT line at x=150 and file the edge.',X0,Y0+H+4,L,1.2,0.15,0,pcbnew.Cmts_User)

pcbnew.SaveBoard(out,board)
b2=pcbnew.LoadBoard(out); b2.BuildConnectivity(); pcbnew.ZONE_FILLER(b2).Fill(b2.Zones()); pcbnew.SaveBoard(out,b2)
print('saved',out)

"""Build bottle_base.kicad_pcb from outputs/bottle_base.net + place.py (pcbnew API, KiCad 10)."""
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import pcbnew
from sexp import parse, find, find1
from place import P, O, CHORD_X, Y0, Y1, R_ARC
FPDIR='/Applications/KiCad/KiCad.app/Contents/SharedSupport/footprints'
ROOT=os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)),'..'))
MM=pcbnew.FromMM
def V(x,y): return pcbnew.VECTOR2I(MM(x),MM(y))

net=parse(open(os.path.join(ROOT,'outputs/bottle_base.net')).read())[0]
comps=find1(net,'components'); nets=find1(net,'nets')
out=os.path.join(ROOT,'bottle_base.kicad_pcb')
board=pcbnew.BOARD()
ds=board.GetDesignSettings()
ds.SetCopperLayerCount(2)
ds.m_MinThroughDrill=MM(0.2)
ds.m_HoleClearance=MM(0.2)
ns=ds.m_NetSettings
dflt=ns.GetDefaultNetclass()
dflt.SetTrackWidth(MM(0.25)); dflt.SetClearance(MM(0.2)); dflt.SetViaDiameter(MM(0.6)); dflt.SetViaDrill(MM(0.3))
pw=pcbnew.NETCLASS('Power'); pw.SetTrackWidth(MM(0.5)); pw.SetClearance(MM(0.2)); pw.SetViaDiameter(MM(0.8)); pw.SetViaDrill(MM(0.4))
ns.SetNetclass('Power', pw)
for n in ['+5V','+3V3','BUZ_V','BUZ_N','AVDD']:
    ns.SetNetclassPatternAssignment(n,'Power')

fps={}
for c in find(comps,'comp'):
    ref=find1(c,'ref')[1]; val=find1(c,'value')[1]; fpid=find1(c,'footprint')[1]
    ts=find1(c,'tstamps')[1]
    lib,name=fpid.split(':')
    fp=pcbnew.FootprintLoad(os.path.join(FPDIR,lib+'.pretty'),name)
    if fp is None: sys.exit('missing fp '+fpid)
    fp.SetFPID(pcbnew.LIB_ID(lib,name))
    fp.SetReference(ref); fp.SetValue(val)
    fp.SetPath(pcbnew.KIID_PATH('/'+ts))
    flds=find1(c,'fields')
    if flds:
        for fl in find(flds,'field'):
            nm=find1(fl,'name')[1]; v=fl[2] if len(fl)>2 and isinstance(fl[2],str) else ''
            if nm in ('Footprint',): continue
            fp.SetField(nm, v)
            f=fp.GetField(nm)
            if f: f.SetVisible(False); f.SetLayer(pcbnew.F_Fab)
    for pr in find(c,'property'):
        nmx=find1(pr,'name')
        if nmx and nmx[1]=='dnp': fp.SetDNP(True)
    board.Add(fp)
    x,y,rot,side=P[ref]
    fp.SetPosition(V(x,y)); fp.SetOrientationDegrees(rot)
    if side=='B': fp.Flip(fp.GetPosition(), False)
    fps[ref]=fp
missing=set(P)-set(fps)
if missing: print('placement entries without component', missing)
for n in find(nets,'net'):
    name=find1(n,'name')[1]
    ni=pcbnew.NETINFO_ITEM(board,name); board.Add(ni)
    for node in find(n,'node'):
        r=find1(node,'ref')[1]; pin=find1(node,'pin')[1]
        hit=False
        for pad in fps[r].Pads():
            if pad.GetNumber()==pin: pad.SetNet(ni); hit=True
        if not hit: print('WARN no pad',r,pin)

ox,oy=O
xa=ox+math.sqrt(R_ARC**2-(Y0-oy)**2); xb=ox+math.sqrt(R_ARC**2-(Y1-oy)**2)
def seg(a,b,layer=pcbnew.Edge_Cuts,w=0.1):
    s_=pcbnew.PCB_SHAPE(board); s_.SetShape(pcbnew.SHAPE_T_SEGMENT); s_.SetStart(V(*a)); s_.SetEnd(V(*b)); s_.SetLayer(layer); s_.SetWidth(MM(w)); board.Add(s_)
def arc(a,m,b,layer=pcbnew.Edge_Cuts,w=0.1):
    s_=pcbnew.PCB_SHAPE(board); s_.SetShape(pcbnew.SHAPE_T_ARC); s_.SetArcGeometry(V(*a),V(*m),V(*b)); s_.SetLayer(layer); s_.SetWidth(MM(w)); board.Add(s_)
def circ(c,r,layer=pcbnew.Dwgs_User,w=0.15):
    s_=pcbnew.PCB_SHAPE(board); s_.SetShape(pcbnew.SHAPE_T_CIRCLE); s_.SetCenter(V(*c)); s_.SetEnd(V(c[0]+r,c[1])); s_.SetLayer(layer); s_.SetWidth(MM(w)); board.Add(s_)
seg((CHORD_X,Y1),(CHORD_X,Y0)); seg((CHORD_X,Y0),(xa,Y0)); arc((xa,Y0),(ox+R_ARC,oy),(xb,Y1)); seg((xb,Y1),(CHORD_X,Y1))
# measured case / plate geometry for reference (User.Drawings)
circ(O,50.0); circ(O,55.0); circ(O,63.0); circ(O,10.0); circ((ox+20,oy),2.0); circ((ox-20,oy),2.0)
for yy in (-32,-22,22,32): circ((ox,oy+yy),2.0)
L=pcbnew.Dwgs_User
seg((ox-6.35,oy-40),(ox+6.35,oy-40),L,0.15); seg((ox+6.35,oy-40),(ox+6.35,oy+40),L,0.15)
seg((ox+6.35,oy+40),(ox-6.35,oy+40),L,0.15); seg((ox-6.35,oy+40),(ox-6.35,oy-40),L,0.15)
circ((ox+55,oy),2.75); circ((ox+55,oy-1.5),5.85)

def setpoly(z,pts):
    o=z.Outline(); o.NewOutline()
    for p in pts: o.Append(MM(p[0]),MM(p[1]))
gnd=board.FindNet('GND')
r=R_ARC-0.3
t0=math.asin((Y0+0.3-oy)/r); t1=math.asin((Y1-0.3-oy)/r)
zpts=[(CHORD_X+0.3,Y1-0.3),(CHORD_X+0.3,Y0+0.3)]+[(ox+r*math.cos(t0+(t1-t0)*i/40),oy+r*math.sin(t0+(t1-t0)*i/40)) for i in range(41)]
for layer in (pcbnew.F_Cu,pcbnew.B_Cu):
    z=pcbnew.ZONE(board); z.SetLayer(layer); z.SetNet(gnd); setpoly(z,zpts)
    z.SetLocalClearance(MM(0.3)); z.SetMinThickness(MM(0.25)); z.SetPadConnection(pcbnew.ZONE_CONNECTION_THT_THERMAL)
    z.SetThermalReliefGap(MM(0.3)); z.SetThermalReliefSpokeWidth(MM(0.4))
    board.Add(z)
# edge keep-out band (no tracks/vias within 0.6 mm of the outline) so the autorouter respects edge clearance.
# Built from hole-free polygons because Specctra export drops polygon holes.
def band(pts,name):
    ko=pcbnew.ZONE(board); ko.SetIsRuleArea(True)
    kls=pcbnew.LSET(); kls.AddLayer(pcbnew.F_Cu); kls.AddLayer(pcbnew.B_Cu); ko.SetLayerSet(kls)
    ko.SetDoNotAllowTracks(True); ko.SetDoNotAllowVias(True); ko.SetDoNotAllowZoneFills(False); ko.SetDoNotAllowPads(False); ko.SetDoNotAllowFootprints(False)
    ko.SetZoneName(name); setpoly(ko,pts); board.Add(ko)
E=0.6
band([(CHORD_X-2,Y0-2),(CHORD_X+E,Y0-2),(CHORD_X+E,Y1+2),(CHORD_X-2,Y1+2)],'edge band chord')
band([(CHORD_X-2,Y0-2),(xa+2,Y0-2),(xa+2,Y0+E),(CHORD_X-2,Y0+E)],'edge band top')
band([(CHORD_X-2,Y1-E),(xb+2,Y1-E),(xb+2,Y1+2),(CHORD_X-2,Y1+2)],'edge band bottom')
ra,rb=R_ARC+2,R_ARC-E
ta=math.asin((Y0-2-oy)/ra); tb=math.asin((Y1+2-oy)/ra); ua=math.asin((Y0-oy)/rb); ub=math.asin((Y1-oy)/rb)
outer=[(ox+ra*math.cos(ta+(tb-ta)*i/40),oy+ra*math.sin(ta+(tb-ta)*i/40)) for i in range(41)]
inner=[(ox+rb*math.cos(ub+(ua-ub)*i/40),oy+rb*math.sin(ub+(ua-ub)*i/40)) for i in range(41)]
band(outer+inner,'edge band arc')
def text(t,x,y,layer,size=1.0,th=0.15):
    tx=pcbnew.PCB_TEXT(board); tx.SetText(t); tx.SetPosition(V(x,y)); tx.SetLayer(layer)
    tx.SetTextSize(V(size,size)); tx.SetTextThickness(MM(th)); tx.SetHorizJustify(pcbnew.GR_TEXT_H_ALIGN_LEFT); board.Add(tx)
text('Outline fitted to cad/bottom_base.stl + main_bottle_case.stl (Dwgs.User: plate R50, case inner R55 / outer R63, load-cell strip, plate holes).',ox-55,Y1+6,pcbnew.Cmts_User)
text('No mounting holes by design: case has no bosses; board rests on bottom_base beside the load cell (6 mm to case wall, 1.65 mm to load-cell edge).',ox-55,Y1+8,pcbnew.Cmts_User)
text('LOAD CELL E+ E- A- A+',158.6,124.6,pcbnew.F_SilkS,0.8,0.15)
text('BOTTLE BASE v0.1',166,152.0,pcbnew.F_SilkS,0.8,0.12) if False else None
pcbnew.SaveBoard(out, board)
print('saved', out, len(fps),'footprints')

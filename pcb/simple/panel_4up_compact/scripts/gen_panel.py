"""Build the 2x2 panel of the compact bottle board (pcb/simple/compact_single) -> ../bottle_4up.kicad_pcb
Copy A = compact board as is (refs 1xx, nets *_A). Copies B,C,D = duplicates with refs 2xx/3xx/4xx and nets *_B/_C/_D.
Row 2 (C,D) is rotated 180 deg so the DevKit antenna ends point OUT of the panel and the USB ends face the gap between rows."""
import os, re, sys
import pcbnew
HERE=os.path.dirname(os.path.abspath(__file__)); OUT=os.path.abspath(os.path.join(HERE,'..'))
SRC=os.path.join(HERE,'source_compact.kicad_pcb')
MM=pcbnew.FromMM; T=pcbnew.ToMM
BW,BH=48.0,43.0; GX,GY=3.0,8.0; X0,Y0=100.0,100.0
PW,PH=2*BW+GX,2*BH+GY
def V(x,y): return pcbnew.VECTOR2I(MM(x),MM(y))
COPIES=[('A',0,0,0),('B',1,0,0),('C',0,1,180),('D',1,1,180)]   # name, col, row, rot

dst=pcbnew.LoadBoard(SRC)          # copy A, in place
# take out the single-board outline (one outer outline is added below)
# also remove the old title? keep it (it says BOTTLE BASE v2 COMPACT)
digit_of={'A':'1','B':'2','C':'3','D':'4'}
def newref(ref,c): return re.sub(r'^([A-Z]+)1(\d\d)$',lambda m:m.group(1)+digit_of[c]+m.group(2),ref)
def newnet(name,c):
    if name=='' : return ''
    if name.startswith('/') and name.endswith('_A'): return name[:-1]+c
    m=re.match(r'^unconnected-\(([A-Z]+)1(\d\d)-(.*)\)$',name)
    if m: return 'unconnected-(%s%s%s-%s)'%(m.group(1),digit_of[c],m.group(2),m.group(3))
    raise SystemExit('unexpected net '+name)

def get_net(board,name):
    n=board.FindNet(name)
    if n is None:
        n=pcbnew.NETINFO_ITEM(board,name); board.Add(n)
    return n
def xform(item,c,col,row,rot):
    cx0,cy0=X0,Y0                     # source board top-left
    if rot: item.Rotate(V(cx0+BW/2,cy0+BH/2),pcbnew.EDA_ANGLE(rot,pcbnew.DEGREES_T))
    item.Move(V(col*(BW+GX),row*(BH+GY)))

src_items=[]
SRCB={c:pcbnew.LoadBoard(SRC) for c in 'BCD'}
for c,col,row,rot in COPIES:
    if c=='A': continue
    s=SRCB[c]
    items=[]
    for f in s.GetFootprints(): items.append(f)
    for t in s.GetTracks(): items.append(t)
    for z in s.Zones(): items.append(z)
    for d in s.GetDrawings():
        if d.GetLayer()!=pcbnew.Edge_Cuts: items.append(d)
    if c=='A':
        # transform in place on dst
        continue
    for it in items:
        s.Remove(it)                  # detach from the source board, then re-home on dst
        if it.GetClass()=='FOOTPRINT':
            it.SetReference(newref(it.GetReference(),c))
            for p in it.Pads():
                p.SetNet(get_net(dst,newnet(p.GetNetname(),c)))
        elif it.GetClass() in ('PCB_TRACK','PCB_VIA','PCB_ARC'):
            it.SetNet(get_net(dst,newnet(it.GetNetname(),c)))
        elif it.GetClass()=='ZONE':
            if not it.GetIsRuleArea(): it.SetNet(get_net(dst,newnet(it.GetNetname(),c)))
        xform(it,c,col,row,rot)
        dst.Add(it)

# copy A and nets of A left as they are.
for d in list(dst.GetDrawings()):
    if d.GetLayer()==pcbnew.Edge_Cuts: dst.Remove(d)
# Panel outline (one rectangle)
def seg(a,b,layer,w):
    s=pcbnew.PCB_SHAPE(dst); s.SetShape(pcbnew.SHAPE_T_SEGMENT); s.SetLayer(layer); s.SetWidth(MM(w)); s.SetStart(V(*a)); s.SetEnd(V(*b)); dst.Add(s)
x0,y0,x1,y1=X0,Y0,X0+PW,Y0+PH
for a,b in [((x0,y0),(x1,y0)),((x1,y0),(x1,y1)),((x1,y1),(x0,y1)),((x0,y1),(x0,y0))]: seg(a,b,pcbnew.Edge_Cuts,0.1)
# silkscreen cut lines (both sides), centred in the gaps
cxl=X0+BW+GX/2; cyl=Y0+BH+GY/2
for L in (pcbnew.F_SilkS,pcbnew.B_SilkS):
    seg((cxl,y0+0.6),(cxl,y1-0.6),L,0.2); seg((x0+0.6,cyl),(x1-0.6,cyl),L,0.2)
def text(s,x,y,h,layer,rot=0,th=None,mirror=False):
    t=pcbnew.PCB_TEXT(dst); t.SetText(s); t.SetLayer(layer); t.SetPosition(V(x,y)); t.SetTextSize(pcbnew.VECTOR2I(MM(h),MM(h)))
    t.SetTextThickness(MM(th or max(0.15,h*0.15))); t.SetTextAngleDegrees(rot); t.SetMirrored(layer==pcbnew.B_SilkS or mirror); dst.Add(t)
# CUT labels: vertical line between columns (text beside the line), horizontal line between rows
for yy in (Y0+BH/2, Y0+BH+GY+BH/2):
    text('CUT',cxl-0.95,yy,1.0,pcbnew.F_SilkS,rot=90)
for xx in (X0+BW/2, X0+BW+GX+BW/2):
    text('CUT ON LINE',xx,cyl-1.8,1.2,pcbnew.F_SilkS)
    text('USB ENDS FACE THIS GAP',xx,cyl+1.6,0.9,pcbnew.F_SilkS)
    text('PANEL %.0f x %.0f - A-D IDENTICAL - NO MOUNT HOLES'%(PW,PH),xx,cyl+2.8,0.8,pcbnew.F_SilkS)
# big A/B/C/D letter per board in a free silk spot (rel 46.6,24 on the board, rotated with the board)
for c,col,row,rot in COPIES:
    rx,ry=X0+46.6-0.0,Y0+24.0
    if rot:
        rx=2*X0+BW-rx; ry=2*Y0+BH-ry
    rx+=col*(BW+GX); ry+=row*(BH+GY)
    text(c,rx,ry,2.4,pcbnew.F_SilkS,rot=rot,th=0.4)
    text(c,rx,ry,2.4,pcbnew.B_SilkS,rot=rot,th=0.4)

# netclass patterns for copies
ns=dst.GetDesignSettings().m_NetSettings
for c in 'BCD':
    for n in ('5V','3V3','GND'): ns.SetNetclassPatternAssignment('/%s_%s'%(n,c),'Power')
pcbnew.ZONE_FILLER(dst).Fill(dst.Zones())
dst.GetTitleBlock().SetTitle('Bottle base compact 4-up panel')
dst.Save(os.path.join(OUT,'bottle_4up.kicad_pcb'))
print('saved',PW,PH, 'footprints',len(dst.GetFootprints()),'tracks',len(dst.GetTracks()),'zones',len(dst.Zones()))

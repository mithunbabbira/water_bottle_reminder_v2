"""Join J1 VBUS pad A9/B4 to the +5V B.Cu track by rerouting USB_DN south of a new via."""
import pcbnew
B='../bottle_base.kicad_pcb'
b=pcbnew.LoadBoard(B)
P=lambda x,y: pcbnew.VECTOR2I(pcbnew.FromMM(x),pcbnew.FromMM(y))
def net(n): return b.FindNet(n)
def close(a,x,y): return abs(pcbnew.ToMM(a.x)-x)<0.02 and abs(pcbnew.ToMM(a.y)-y)<0.02
# remove old USB_DN diagonal under the A9 pad
for t in list(b.GetTracks()):
    if t.GetNetname()=='/USB_DN' and type(t).__name__=='PCB_TRACK':
        if close(t.GetStart(),169.75,156.76) and close(t.GetEnd(),172.91,159.92) or close(t.GetEnd(),169.75,156.76) and close(t.GetStart(),172.91,159.92):
            b.Remove(t); print('removed DN diag')
def trk(pts,n,w,layer=pcbnew.F_Cu):
    for a,c in zip(pts,pts[1:]):
        t=pcbnew.PCB_TRACK(b); t.SetStart(P(*a)); t.SetEnd(P(*c)); t.SetWidth(pcbnew.FromMM(w)); t.SetLayer(layer); t.SetNet(net(n)); b.Add(t)
trk([(169.75,156.76),(169.75,158.6),(170.6,159.45),(172.44,159.45),(172.91,159.92)],'/USB_DN',0.25)
trk([(171.95,156.3),(171.7,156.75),(171.7,158.2)],'+5V',0.3)
v=pcbnew.PCB_VIA(b); v.SetPosition(P(171.7,158.2)); v.SetDrill(pcbnew.FromMM(0.3)); v.SetWidth(pcbnew.FromMM(0.6)); v.SetNet(net('+5V')); b.Add(v)
trk([(171.7,158.2),(171.7,158.43)],'+5V',0.5,pcbnew.B_Cu)
f=pcbnew.ZONE_FILLER(b); f.Fill(b.Zones())
pcbnew.SaveBoard(B,b); print('saved')

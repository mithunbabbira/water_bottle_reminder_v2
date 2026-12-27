"""Remove the dangling old Q3_B F.Cu segment left by fix_q3b.py."""
import pcbnew, patch_connect as pc
b=pc.b; mm=pcbnew.ToMM
for t in list(b.GetTracks()):
    if t.GetNetname()=='/Q3_B' and type(t).__name__=='PCB_TRACK' and abs(mm(t.GetStart().x)-179.31)<.02 and abs(mm(t.GetStart().y)-158.3)<.02:
        b.Remove(t); print('removed')
pcbnew.ZONE_FILLER(b).Fill(b.Zones()); pcbnew.SaveBoard(pc.path,b)

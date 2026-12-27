"""Move the Q3_B via/diagonal NE so the B.Cu GND pocket under J1 opens into the main pour."""
import pcbnew, patch_connect as pc
b=pc.b; mm=pcbnew.ToMM; net=b.FindNet('/Q3_B').GetNetCode()
old=[t for t in b.GetTracks() if t.GetNetCode()==net and (
     (type(t).__name__=='PCB_VIA' and abs(mm(t.GetPosition().x)-178.73)<.02) or
     (type(t).__name__=='PCB_TRACK' and any(abs(mm(q.x)-178.73)<.02 and abs(mm(q.y)-158.3)<.02 for q in (t.GetStart(),t.GetEnd()))))]
print('removing',len(old))
for t in old: b.Remove(t)
for vx,vy in ((179.4,157.6),(179.6,157.4),(179.2,157.8),(179.8,157.2)):
    d=vx-173.86-(vy-153.43)  # diagonal joins y=153.43 at x=vx-(vy-153.43)
    jx=vx-(vy-153.43)
    F,B=pcbnew.F_Cu,pcbnew.B_Cu
    path_f=[(vx,vy),(180.56,vy+ (180.56-vx)),(180.56,159.55)] if vy+(180.56-vx)<159.55 else [(vx,vy),(180.56,159.55)]
    okv=pc.via_ok((vx,vy),net)
    okb=pc.seg_ok((vx,vy),(jx,153.43),B,0.25,net) and pc.seg_ok((jx,153.43),(173.86,153.43),B,0.25,net)
    okf=all(pc.seg_ok(a,c,F,0.25,net) for a,c in zip(path_f,path_f[1:]))
    print(vx,vy,okv,okb,okf)
    if okv and okb and okf:
        pc.add_via((vx,vy),net); pc.add_track((vx,vy),(jx,153.43),B,0.25,net); pc.add_track((jx,153.43),(173.86,153.43),B,0.25,net)
        for a,c in zip(path_f,path_f[1:]): pc.add_track(a,c,F,0.25,net)
        pcbnew.ZONE_FILLER(b).Fill(b.Zones()); pcbnew.SaveBoard(pc.path,b); print('saved'); break

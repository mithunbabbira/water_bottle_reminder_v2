"""Independent geometric connectivity + functional pin check.
Writes a report under this folder. Does not modify any board file (loads a copy in memory, refills zones in memory only).
"""
import os, sys, re, json, math, collections
import pcbnew
HERE=os.path.dirname(os.path.abspath(__file__))
ROOT=os.path.abspath(os.path.join(HERE,'..','..'))  # panel_4up_compact
COMPACT=os.path.abspath(os.path.join(ROOT,'..','compact_single','bottle_compact.kicad_pcb'))
PANEL=os.path.join(ROOT,'bottle_4up.kicad_pcb')
NET=os.path.join(HERE,'bottle_compact.net')
OUT=os.path.join(HERE,'TRACE_CHECK.md')
MM=pcbnew.FromMM; T=pcbnew.ToMM

# ----- schematic nets -----
def parse_sch_nets(path):
    t=open(path).read(); parts=t.split('(nets',1)[1]
    nets=[]; name=None; nodes=[]; code=None; ref=None
    for line in parts.splitlines():
        s=line.strip()
        if s=='(net':
            if name: nets.append((name,nodes))
            name=None; nodes=[]; code=None
        elif s.startswith('(name'):
            name=s.split('"')[1]
        elif s.startswith('(ref'):
            ref=s.split('"')[1]
        elif s.startswith('(pin ') and name:
            nodes.append((ref,s.split('"')[1]))
    if name: nets.append((name,nodes))
    d={}
    for n,nodes in nets:
        d[n]=frozenset(nodes)
    return d

SCH=parse_sch_nets(NET)

# DOIT ESP32 DevKit V1 30-pin, component side, USB at bottom, antenna at top.
# Left header top->bottom = J101 pads 1..15; right header top->bottom = J102 pads 1..15.
DEVKIT_LEFT = {1:'EN',2:'VP/36',3:'VN/39',4:'34',5:'35',6:'32',7:'33',8:'25',9:'26',10:'27',11:'14',12:'12',13:'13',14:'GND',15:'VIN'}
DEVKIT_RIGHT= {1:'23',2:'22',3:'TX0',4:'RX0',5:'21',6:'19',7:'18',8:'5',9:'17',10:'16',11:'4',12:'2',13:'15',14:'GND',15:'3V3'}
# Functional expectations vs firmware Config.h / HARDWARE_WIRING.md
# (schematic net name without _A, mapped from function)
EXPECT_FUNC = [
    # (desc, list of (ref,pin) that must be in ONE copper cluster, and that cluster must include these)
]

def union_find():
    p={}; r={}
    def find(a):
        p.setdefault(a,a); r.setdefault(a,0)
        while p[a]!=a:
            p[a]=p[p[a]]; a=p[a]
        return a
    def uni(a,b):
        a,b=find(a),find(b)
        if a==b: return
        if r[a]<r[b]: a,b=b,a
        p[b]=a
        if r[a]==r[b]: r[a]+=1
    return find,uni

def collide_items(a,b,layer,clearance=0):
    try:
        sa=a.GetEffectiveShape(layer); sb=b.GetEffectiveShape(layer)
        if sa is None or sb is None: return False
        return sa.Collide(sb, clearance)
    except Exception:
        return None  # API failed

def zone_polys(z, layer):
    # filled polygons
    try:
        return z.GetFilledPolysList(layer)
    except TypeError:
        return z.GetFilledPolysList()

def item_hits_zone(item, z, layer, clearance=0):
    polys=zone_polys(z, layer)
    if polys is None: return False
    try:
        sh=item.GetEffectiveShape(layer)
        if sh is None: return False
        return sh.Collide(polys, clearance)
    except Exception:
        # fallback: test item position / endpoints
        return False

def layers_of_pad(pad):
    ls=pad.GetLayerSet(); out=[]
    for L in (pcbnew.F_Cu, pcbnew.B_Cu):
        if ls.Contains(L): out.append(L)
    return out

def is_via(t):
    return t.GetClass()=='PCB_VIA' or (hasattr(t,'IsVia') and t.IsVia())

def check_board(board, copy=None, sch_nets=SCH, remap=None):
    """remap: function (ref,pin)->(ref,pin) from this board to schematic refs (1xx).
    copy: letter used only for reporting."""
    # refill zones in memory
    filler=pcbnew.ZONE_FILLER(board)
    filler.Fill(board.Zones())
    # collect pads and tracks
    pads=[]  # (key, pad)
    for f in board.GetFootprints():
        for p in f.Pads():
            key=(f.GetReference(), p.GetNumber())
            pads.append((key,p))
    tracks=list(board.GetTracks())
    zones=[z for z in board.Zones() if not z.GetIsRuleArea()]
    find,uni=union_find()
    # ids
    def pid(i): return ('pad',i)
    def tid(i): return ('trk',i)
    def zid(i): return ('zone',i)
    collisions_api_ok=True
    # connect tracks to pads / tracks / zones
    CU=(pcbnew.F_Cu, pcbnew.B_Cu)
    # precompute track layers
    def trk_layers(t):
        if is_via(t):
            return [L for L in CU]  # 2-layer board, vias go through
        return [t.GetLayer()]
    # pad-track
    n_pt=0; n_tt=0; n_pz=0; n_tz=0; failed=0
    for i,t in enumerate(tracks):
        for L in trk_layers(t):
            for j,(k,p) in enumerate(pads):
                if L not in layers_of_pad(p): continue
                c=collide_items(t,p,L,0)
                if c is None:
                    collisions_api_ok=False; failed+=1
                elif c:
                    uni(tid(i), pid(j)); n_pt+=1
            for z_i,z in enumerate(zones):
                if not z.IsOnLayer(L): continue
                if item_hits_zone(t,z,L,0):
                    uni(tid(i), zid(z_i)); n_tz+=1
    for i,t in enumerate(tracks):
        for L in trk_layers(t):
            for j,u in enumerate(tracks):
                if j<=i: continue
                if L not in trk_layers(u): continue
                c=collide_items(t,u,L,0)
                if c is None:
                    collisions_api_ok=False
                elif c:
                    uni(tid(i), tid(j)); n_tt+=1
    for j,(k,p) in enumerate(pads):
        for L in layers_of_pad(p):
            for z_i,z in enumerate(zones):
                if not z.IsOnLayer(L): continue
                if item_hits_zone(p,z,L,0):
                    uni(pid(j), zid(z_i)); n_pz+=1
    # THT: already both layers via GetEffectiveShape on each layer, connected through the pad id itself.

    # clusters of pads
    clusters=collections.defaultdict(set)
    for j,(k,p) in enumerate(pads):
        clusters[find(pid(j))].add(k)
    # also note floating tracks
    floating_tracks=0
    for i,t in enumerate(tracks):
        # if this track's component is not unioned with any pad
        root=find(tid(i))
        if not any(find(pid(j))==root for j in range(len(pads))):
            floating_tracks+=1

    # map keys to schematic keys
    def sk(key):
        if remap: return remap(key)
        return key

    # labeled net on pad
    pad_label={}
    for j,(k,p) in enumerate(pads):
        pad_label[k]=p.GetNetname()

    # Build geometric cluster -> set of schematic nets (non-empty labels)
    issues=[]
    # expected: invert sch nets to pad->net
    sch_of={}
    for net,nodes in sch_nets.items():
        for n in nodes:
            sch_of[n]=net

    # For each geometric cluster, which schematic nets (mapped) appear?
    report_clusters=[]
    for root, mem in clusters.items():
        mapped=set(sk(k) for k in mem)
        sch_nets_here=set()
        unlabeled=[]
        for k in mem:
            mk=sk(k)
            if mk in sch_of:
                sch_nets_here.add(sch_of[mk])
            else:
                unlabeled.append(k)
        # ignore purely empty? all pads have nets (including unconnected-...)
        named=set(n for n in sch_nets_here if n and not n.startswith('unconnected-'))
        unconn=set(n for n in sch_nets_here if n.startswith('unconnected-'))
        # A short: two different named schematic nets in one cluster
        # (unconnected pins should stay alone or only with other unconnected of same name)
        if len(named)>1:
            issues.append(('SHORT', sorted(named), sorted(mem)))
        # unconnected pin in a named cluster
        if named and unconn:
            issues.append(('UNCONN_PIN_SHORTED', sorted(named|unconn), sorted(mem)))
        if len(mem)>0:
            report_clusters.append((sorted(named or sch_nets_here), sorted(mem), len(mem)))

    # Opens: for each named schematic net, all its pads must be in one cluster
    # Build cluster id for each schematic pad
    cluster_of_mapped={}
    for root, mem in clusters.items():
        for k in mem:
            cluster_of_mapped[sk(k)]=root
    for net,nodes in sch_nets.items():
        if net.startswith('unconnected-'):
            continue
        roots=set()
        missing=[]
        for n in nodes:
            # n is (ref,pin) in schematic (1xx)
            # find if present
            if n in cluster_of_mapped:
                roots.add(cluster_of_mapped[n])
            else:
                missing.append(n)
        if missing:
            issues.append(('MISSING_PAD', net, missing))
        if len(roots)>1:
            # split net — open
            parts=[]
            for root,mem in clusters.items():
                if root in roots:
                    parts.append(sorted(m for m in mem if sk(m) in nodes))
            issues.append(('OPEN', net, parts))

    # Track net-label honesty: a track that physically touches pads of a net should not be labeled another net
    label_lies=[]
    for i,t in enumerate(tracks):
        tname=t.GetNetname()
        touched=set()
        root=find(tid(i))
        for j,(k,p) in enumerate(pads):
            if find(pid(j))==root:
                touched.add(p.GetNetname())
        # If the track is in a cluster with pads, its label should be one of those pad labels
        # (zone may connect more)
        if touched and tname and tname not in touched:
            # could be a zone-connected equivalent? still the pads in the cluster should include this net if labels are consistent
            label_lies.append((tname, sorted(touched), T(t.GetStart().x), T(t.GetStart().y)))

    # Pad label vs schematic
    pad_label_mismatch=[]
    for j,(k,p) in enumerate(pads):
        mk=sk(k)
        sch=sch_of.get(mk)
        lab=p.GetNetname()
        if sch is None:
            continue
        if remap:
            # panel nets have _B/_C/_D and refs 2xx...; compare canonically later
            pass
        if lab!=sch and not (remap and _canon_net(lab)==_canon_net(sch)):
            # for compact, must match exactly
            if remap is None:
                pad_label_mismatch.append((k,lab,sch))

    stats=dict(n_pads=len(pads), n_tracks=len(tracks), n_zones=len(zones),
               n_pt=n_pt, n_tt=n_tt, n_pz=n_pz, n_tz=n_tz,
               collisions_api_ok=collisions_api_ok, failed_collide_calls=failed,
               n_clusters=len(clusters), floating_tracks=floating_tracks,
               n_issues=len(issues), n_label_lies=len(label_lies),
               n_pad_label_mismatch=len(pad_label_mismatch))
    return dict(stats=stats, issues=issues, label_lies=label_lies,
                pad_label_mismatch=pad_label_mismatch,
                clusters=report_clusters, pads=pads, board=board,
                pad_label=pad_label, cluster_of={k:find(pid(j)) for j,(k,p) in enumerate(pads)},
                clusters_raw=clusters)

def _canon_net(n):
    if not n: return n
    if n.startswith('/') and n[-1] in 'ABCD' and n[-2]=='_':
        return n[:-1]+'A'
    m=re.match(r'^unconnected-\(([A-Z]+)(\d)(\d\d)-(.*)\)$', n)
    if m and m.group(2) in '1234':
        return 'unconnected-(%s1%s-%s)'%(m.group(1),m.group(3),m.group(4))
    return n

def remap_copy(c):
    dig={'A':'1','B':'2','C':'3','D':'4'}
    def fn(key):
        r,p=key
        m=re.match(r'^([A-Z]+)'+dig[c]+r'(\d\d)$', r)
        if m: r=m.group(1)+'1'+m.group(2)
        return (r,p)
    return fn

# ---------- inspect one compact board in detail ----------
def inspect_geometry(board, tag, out_lines):
    fps={f.GetReference():f for f in board.GetFootprints()}
    def xy(p):
        return (round(T(p.x),3), round(T(p.y),3))
    def padxy(f,n):
        for p in f.Pads():
            if p.GetNumber()==str(n):
                return xy(p.GetPosition())
        return None
    # J101/J102 orientation
    j101=fps.get('J101') or fps.get(tag+'J101')
    # we'll call with 1xx refs
    J101=fps['J101']; J102=fps['J102']
    p1=padxy(J101,1); p15=padxy(J101,15)
    q1=padxy(J102,1); q15=padxy(J102,15)
    out_lines.append('### Header geometry (%s)'%tag)
    out_lines.append('J101 pad1 %s pad15 %s  dy(15-1)=%.3f mm (should be +14*2.54=+35.56 if pad1 at antenna/top)'%(p1,p15,p15[1]-p1[1]))
    out_lines.append('J102 pad1 %s pad15 %s  dy(15-1)=%.3f mm'%(q1,q15,q15[1]-q1[1]))
    out_lines.append('Row spacing (J102.1.x - J101.1.x)=%.3f mm (DevKit rows are 25.4 mm)'%(q1[0]-p1[0]))
    # Which end is antenna? silk or Y
    # board outline
    xs=[]; ys=[]
    for d in board.GetDrawings():
        if d.GetLayer()==pcbnew.Edge_Cuts and d.GetShape()==pcbnew.SHAPE_T_SEGMENT:
            xs += [T(d.GetStart().x), T(d.GetEnd().x)]
            ys += [T(d.GetStart().y), T(d.GetEnd().y)]
    xmin,xmax,ymin,ymax=min(xs),max(xs),min(ys),max(ys)
    out_lines.append('Outline x=%.3f..%.3f y=%.3f..%.3f  (%.3f x %.3f mm)'%(xmin,xmax,ymin,ymax,xmax-xmin,ymax-ymin))
    out_lines.append('J101 pad1 is %.3f mm from top edge (ymin), %.3f mm from bottom (ymax)'%(p1[1]-ymin, ymax-p1[1]))
    antenna_at_pad1 = (p1[1]-ymin) < (ymax-p15[1])  # pad1 closer to top than pad15 is to bottom? 
    # actually pad1 should be near top (smaller y)
    out_lines.append('Pad1 is at the TOP (smaller y, antenna end): %s'%(p1[1]<p15[1]))

    # HX711
    J103=fps['J103']; J104=fps['J104']
    out_lines.append('### HX711 headers (%s)  flipped=%s layer=%s / %s'%(tag, J103.IsFlipped(), J103.GetLayerName(), J104.GetLayerName()))
    hx4=[(n,padxy(J103,n), next(p.GetNetname() for p in J103.Pads() if p.GetNumber()==str(n))) for n in range(1,5)]
    hx6=[(n,padxy(J104,n), next(p.GetNetname() for p in J104.Pads() if p.GetNumber()==str(n))) for n in range(1,7)]
    out_lines.append('J103 (ESP side) pads 1-4: '+', '.join('%s@%s net=%s'%t for t in hx4))
    out_lines.append('J104 (cell side) pads 1-6: '+', '.join('%s@%s net=%s'%t for t in hx6))
    # order by +x in TOP view and in BOTTOM view (x mirrored about board midline)
    mid=(xmin+xmax)/2
    def bottom_x(x): return round(2*mid-x,3)
    def row_lr(pads_xyz, view):
        # pads_xyz: (n, (x,y), net)
        if view=='top':
            s=sorted(pads_xyz, key=lambda t: t[1][0])
            return '  '.join('pin%s(%.2f)'%(t[0],t[1][0]) for t in s)
        s=sorted(pads_xyz, key=lambda t: bottom_x(t[1][0]))
        return '  '.join('pin%s(bx=%.2f)'%(t[0],bottom_x(t[1][0])) for t in s)
    # names we expect
    n4={1:'GND',2:'DT',3:'SCK',4:'VCC'}
    n6={1:'E+',2:'E-',3:'A-',4:'A+',5:'B-',6:'B+'}
    def names(row, view, namemap):
        if view=='top':
            s=sorted(row, key=lambda t: t[1][0])
        else:
            s=sorted(row, key=lambda t: bottom_x(t[1][0]))
        return ' → '.join(namemap[t[0]] for t in s)
    out_lines.append('J103 left→right in TOP view (looking at front of PCB): '+names(hx4,'top',n4))
    out_lines.append('J103 left→right in BOTTOM view (board flipped over Y, as you look at the underside): '+names(hx4,'bottom',n4))
    out_lines.append('J104 left→right in TOP view: '+names(hx6,'top',n6))
    out_lines.append('J104 left→right in BOTTOM view: '+names(hx6,'bottom',n6))
    # Standard HX711 module, parts side, 4-pin at the 'VCC/DT' end, left→right: GND DT SCK VCC
    # 6-pin: E+ E- A- A+ B- B+
    std4=['GND','DT','SCK','VCC']; std6=['E+','E-','A-','A+','B-','B+']
    got4=names(hx4,'bottom',n4).split(' → '); got6=names(hx6,'bottom',n6).split(' → ')
    out_lines.append('Standard module parts-side 4-pin L→R is GND → DT → SCK → VCC. Bottom-view PCB matches: %s'% (got4==std4))
    out_lines.append('Standard module parts-side 6-pin L→R is E+ → E- → A- → A+ → B- → B+. Bottom-view PCB matches: %s'% (got6==std6))
    if got4!=std4:
        out_lines.append('**HX711 4-PIN ORDER MISMATCH vs standard module (as seen from the bottom / parts-out assembly).** PCB shows: '+' → '.join(got4))
    if got6!=std6:
        out_lines.append('**HX711 6-PIN ORDER MISMATCH vs standard module (as seen from the bottom / parts-out assembly).** PCB shows: '+' → '.join(got6))
    # pitch and row distance
    xs4=sorted(t[1][0] for t in hx4); ys4=sorted(set(round(t[1][1],3) for t in hx4))
    xs6=sorted(t[1][0] for t in hx6); ys6=sorted(set(round(t[1][1],3) for t in hx6))
    out_lines.append('J103 pitch ≈ %.3f mm, y=%s; J104 pitch ≈ %.3f mm, y=%s; row spacing=%.3f mm'%
                     (xs4[1]-xs4[0], ys4, xs6[1]-xs6[0], ys6, abs((ys6[0] if ys6 else 0)-(ys4[0] if ys4 else 0))))

    # LED / buzzer pads
    D101=fps['D101']; D102=fps['D102']; BZ=fps['BZ101']
    out_lines.append('### LED and buzzer pads (%s)'%tag)
    for n in range(1,5):
        p=next(p for p in D101.Pads() if p.GetNumber()==str(n))
        out_lines.append('D101 pin %s at %s net=%s'%(n, xy(p.GetPosition()), p.GetNetname()))
    for n in range(1,3):
        p=next(p for p in D102.Pads() if p.GetNumber()==str(n))
        out_lines.append('D102 pin %s at %s net=%s  (KiCad LED: 1=K, 2=A)'%(n, xy(p.GetPosition()), p.GetNetname()))
    for n in range(1,3):
        p=next(p for p in BZ.Pads() if p.GetNumber()==str(n))
        out_lines.append('BZ101 pin %s at %s net=%s  (KiCad buzzer: 1=+, 2=-)'%(n, xy(p.GetPosition()), p.GetNetname()))
    # J105
    J105=fps['J105']; J106=fps['J106']
    out_lines.append('J105 pads: '+', '.join('pin%s@%s net=%s'%(n,padxy(J105,n), next(p.GetNetname() for p in J105.Pads() if p.GetNumber()==str(n))) for n in range(1,5)))
    out_lines.append('J106 pads: '+', '.join('pin%s@%s net=%s'%(n,padxy(J106,n), next(p.GetNetname() for p in J106.Pads() if p.GetNumber()==str(n))) for n in range(1,7)))
    return dict(j101_p1=p1,j101_p15=p15,j102_p1=q1,j102_p15=q15,hx4=hx4,hx6=hx6,got4=got4,got6=got6,ymin=ymin,ymax=ymax,xmin=xmin,xmax=xmax)

def functional_table(res, out_lines, title):
    """From schematic + confirmed geometry, write the pin table. Uses compact refs."""
    # We already know schematic. Confirm copper clusters match those groups.
    # Build pad->cluster and check each functional chain.
    def cluster_of(pairs):
        # pairs list of (ref,pin)
        cof=res['cluster_of']
        roots=set(cof[k] for k in pairs if k in cof)
        return roots
    rows=[
        ('HX711 DT', 'GPIO32 (J101.6)', [('J101','6'),('J103','2')], 'J103.2 is DT on a standard module (pin 2 of GND-DT-SCK-VCC)'),
        ('HX711 SCK', 'GPIO33 (J101.7)', [('J101','7'),('J103','3')], 'J103.3 is SCK'),
        ('HX711 VCC', '3V3 (J102.15)', [('J102','15'),('J103','4'),('D101','2'),('J106','3')], 'HX711 VCC and RGB anode on 3V3, not 5V'),
        ('HX711 GND', 'GND (J101.14 / J102.14)', [('J101','14'),('J102','14'),('J103','1'),('BZ101','2'),('D102','1'),('J106','2'),('R105','2')], ''),
        ('White LED', 'GPIO25 (J101.8) → R104 → D102 anode; D102 cathode → GND', [('J101','8'),('R104','1')], 'resistor GPIO side'),
        ('White LED anode net', 'R104.2 — D102.2 (A)', [('R104','2'),('D102','2')], ''),
        ('Buzzer +', 'GPIO26 (J101.9) → BZ101.1 (+)', [('J101','9'),('BZ101','1')], 'direct, no transistor (by design)'),
        ('RGB red', 'GPIO27 (J101.10) → R101 → D101.1 (RK); anode D101.2 → 3V3', [('J101','10'),('R101','1')], ''),
        ('RGB red cathode net', 'R101.2 — D101.1', [('R101','2'),('D101','1')], ''),
        ('RGB green', 'GPIO14 (J101.11) → R102 → D101.3 (GK)', [('J101','11'),('R102','1')], ''),
        ('RGB green cathode net', 'R102.2 — D101.3', [('R102','2'),('D101','3')], ''),
        ('RGB blue', 'GPIO12 (J101.12) → R103 → D101.4 (BK), and R105.1 (10k DNP to GND)', [('J101','12'),('R103','1'),('R105','1')], 'GPIO12 boot-strap; R105 is DNP so it must NOT be fitted or it holds GPIO12 low at boot'),
        ('RGB blue cathode net', 'R103.2 — D101.4', [('R103','2'),('D101','4')], ''),
        ('Load cell E+', 'J105.1 — J104.1 (E+)', [('J105','1'),('J104','1')], ''),
        ('Load cell E-', 'J105.2 — J104.2 (E-)', [('J105','2'),('J104','2')], ''),
        ('Load cell A-', 'J105.3 — J104.3 (A-)', [('J105','3'),('J104','3')], ''),
        ('Load cell A+', 'J105.4 — J104.4 (A+)', [('J105','4'),('J104','4')], ''),
        ('Spare 5V', 'J106.1 — J101.15 (VIN)', [('J106','1'),('J101','15')], ''),
        ('Spare GND', 'J106.2 — GND', [('J106','2'),('J101','14')], ''),
        ('Spare 3V3', 'J106.3 — J102.15', [('J106','3'),('J102','15')], ''),
        ('Spare 13', 'J106.4 — J101.13 (GPIO13)', [('J106','4'),('J101','13')], ''),
        ('Spare 4', 'J106.5 — J102.11 (GPIO4)', [('J106','5'),('J102','11')], ''),
        ('Spare 16', 'J106.6 — J102.10 (GPIO16)', [('J106','6'),('J102','10')], ''),
    ]
    out_lines.append('### Functional copper chains (%s)'%title)
    out_lines.append('| Function | Expected path | Copper |')
    out_lines.append('|---|---|---|')
    all_ok=True
    for name,path,pairs,note in rows:
        roots=set()
        missing=[]
        for r,p in pairs:
            k=(r,p)
            if k not in res['cluster_of']:
                missing.append(k)
            else:
                roots.add(res['cluster_of'][k])
        if missing:
            st='FAIL missing %s'%missing; all_ok=False
        elif len(roots)==1:
            st='PASS (one copper island)'
        else:
            st='FAIL OPEN — pads are not copper-connected'; all_ok=False
        out_lines.append('| %s | %s | %s |'%(name, path, st))
    return all_ok

def main():
    lines=[]
    lines.append('# Independent trace / copper check')
    lines.append('KiCad %s. Zones refilled in memory only. No board file was saved or edited.'%pcbnew.Version())
    lines.append('Copper islands were built from geometry: track/via/pad/zone shapes colliding (clearance 0), not from net names. Net names were then compared with those islands and with the schematic netlist.')
    lines.append('')

    # ---- compact board ----
    lines.append('## 1. compact_single — copper geometry vs schematic')
    b=pcbnew.LoadBoard(COMPACT)
    res=check_board(b, copy='A')
    st=res['stats']
    lines.append('Pads %d, tracks+vias %d, zones %d. Shape API ok: %s. Collisions found: pad-track %d, track-track %d, pad-zone %d, track-zone %d. Copper islands %d. Floating tracks (not touching any pad/zone island): %d.'%
                 (st['n_pads'],st['n_tracks'],st['n_zones'],st['collisions_api_ok'],st['n_pt'],st['n_tt'],st['n_pz'],st['n_tz'],st['n_clusters'],st['floating_tracks']))
    if res['issues']:
        lines.append('**FAIL — %d copper/schematic issues:**'%len(res['issues']))
        for it in res['issues']:
            lines.append('- `%s`' % json.dumps(it, default=str))
    else:
        lines.append('**PASS — no shorts, no opens, no unconnected pin mixed into a named net.** Every named schematic net is one copper island, and no island mixes two named nets.')
    if res['pad_label_mismatch']:
        lines.append('Pad net-label vs schematic mismatches: %s'%res['pad_label_mismatch'])
    else:
        lines.append('Pad net labels match the schematic netlist on every pad.')
    if res['label_lies']:
        lines.append('Tracks whose net label is not any pad in their copper island (first 10): %s'%res['label_lies'][:10])
    else:
        lines.append('Every track’s net label matches a pad in its copper island.')
    inspect_geometry(b,'compact',lines)
    ok_func=functional_table(res, lines, 'compact_single')

    # ---- panel, each copy ----
    lines.append('')
    lines.append('## 2. panel 4-up — copper geometry per copy vs the same schematic')
    p=pcbnew.LoadBoard(PANEL)
    panel_ok=True
    for c in 'ABCD':
        res_c=check_board(p if c=='A' else pcbnew.LoadBoard(PANEL), copy=c, remap=remap_copy(c))
        # wait, I was reloading for BCD because check_board refills - can reuse same loaded board if I don't save.
        st=res_c['stats']
        # Filter pads to this copy only? Currently check_board uses ALL pads on the panel, so clusters are whole-panel.
        # That's actually what we want for shorts-between-copies too!
        # But opens would be wrong if we pass full SCH for all pads - pads of other copies remap to same sch keys?? 
        # remap only remaps refs of THIS copy if we used remap_copy(c) on ALL pads - pads of other copies won't match the regex and stay as 2xx etc, not in sch_of, treated as unlabeled.
        # SHORT detection: named nets come only from remapped pads of this copy. Other copies' pads have different net names (_B etc) and remap fails so they're unlabeled... 
        # WAIT. For copy A, remap maps 1xx -> 1xx. Pads of B (2xx) don't match remap (digit 2), stay 2xx, not in sch_of. Their labels are _B. They could be in the same geometric cluster as A if there's a copper short between copies (e.g. the GND pours touching!).
        # I need to also detect inter-copy shorts: any cluster containing pads from more than one copy.
        copies_in={}
        for root,mem in res_c['clusters_raw'].items():
            cs=set()
            for ref,pin in mem:
                m=re.match(r'^[A-Z]+([1-4])\d\d$', ref)
                if m: cs.add('ABCD'[int(m.group(1))-1])
            if len(cs)>1:
                copies_in[root]=cs
        inter=len(copies_in)
        fail=res_c['issues'] or inter
        if fail: panel_ok=False
        lines.append('### Copy %s'%c)
        lines.append('Pads on whole panel %d, islands %d, issues %d, inter-copy short islands %d, floating tracks %d.'%
                     (st['n_pads'],st['n_clusters'],len(res_c['issues']),inter,st['floating_tracks']))
        if res_c['issues']:
            for it in res_c['issues'][:20]:
                lines.append('- `%s`'%json.dumps(it, default=str))
        if inter:
            lines.append('**FAIL — copper connects more than one copy in %d island(s).** example copies %s'%(inter, list(copies_in.values())[:3]))
        if not res_c['issues'] and not inter:
            lines.append('**PASS** for copy %s: schematic nets are intact and this copy is not copper-shorted to another.'%c)
        # only need one full-panel pass for inter-copy, but per-copy remap is needed for open/short vs schematic
        # After first pass we already have full panel islands; subsequent LoadBoard is wasteful but ok.

    # Actually I made a bug: check_board for copy A with remap_copy('A') is fine; for B I reload and remap B. Inter-copy is checked each time. Good.
    # But I called check_board(p if c=='A' else LoadBoard) - after A, zones of p are already filled, that's fine.

    lines.append('')
    lines.append('## 3. Verdict')
    lines.append('See DRC report written next to this file for compact_single schematic-parity DRC.')
    text='\n'.join(lines)+'\n'
    open(OUT,'w').write(text)
    print('WROTE',OUT)
    print('ISSUES compact', res['issues'])
    print('STATS compact', res['stats'])
    print('FUNC', ok_func)
    print('PANEL_OK', panel_ok)

if __name__=='__main__':
    main()

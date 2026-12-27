import pcbnew
b=pcbnew.LoadBoard('../bottle_base.kicad_pcb'); mm=pcbnew.ToMM
par={}
def f(a):
  par.setdefault(a,a)
  while par[a]!=a: par[a]=par[par[a]]; a=par[a]
  return a
def u(a,c): par[f(a)]=f(c)
frags=[]
for z in b.Zones():
  if z.GetNetname()!='GND': continue
  L=z.GetLayer(); poly=z.GetFilledPolysList(L)
  for i in range(poly.OutlineCount()): frags.append((z.GetLayerName()+str(i),L,poly.Outline(i))); f(frags[-1][0])
items=[]
for v in b.GetTracks():
  if v.GetNetname()!='GND': continue
  if type(v).__name__=='PCB_VIA': items.append(('via%d,%d'%(mm(v.GetPosition().x)*100,mm(v.GetPosition().y)*100),[v.GetPosition()],None))
  else: items.append(('trk',[v.GetStart(),v.GetEnd()],v.GetLayer()))
for p in b.GetPads():
  if p.GetNetname()=='GND': items.append((p.GetParentFootprint().GetReference()+'.'+p.GetNumber(),[p.GetPosition()],None if p.GetAttribute()==pcbnew.PAD_ATTRIB_PTH else pcbnew.F_Cu if p.IsOnLayer(pcbnew.F_Cu) else pcbnew.B_Cu))
for k,(n,pts,L) in enumerate(items):
  key=n+'#%d'%k
  for name,FL,o in frags:
    if (L is None or L==FL) and any(o.PointInside(q) for q in pts): u(key,name)
  for k2,(n2,pts2,L2) in enumerate(items[:k]):
    if (L is None or L2 is None or L==L2) and any(abs(a.x-c.x)<20000 and abs(a.y-c.y)<20000 for a in pts for c in pts2): u(key,n2+'#%d'%k2)
groups={}
for a in list(par): groups.setdefault(f(a),[]).append(a)
for g in sorted(groups.values(),key=len): print(len(g),[x for x in g if not x.startswith('trk')][:15])

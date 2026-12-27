"""Schematic: two identical, electrically separate bottle-base circuits (nets suffixed _A / _B)."""
import uuid, sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sexp import dump, Sym as S
import symlib
from design import PARTS, PINNAMES
PROJECT='bottle_2up'
NS=uuid.UUID('7a2c1e2a-1d3b-4c55-9a77-b0771e0000d3')
def U(*k): return str(uuid.uuid5(NS,'/'.join(map(str,k))))
ROOT=U('root')
def at(x,y,r=0): return [S('at'),round(x,4),round(y,4),r]
def eff(size=1.27,hide=False,justify=None):
    e=[S('effects'),[S('font'),[S('size'),size,size]]]
    if justify: e.append([S('justify')]+[S(j) for j in justify])
    if hide: e.append([S('hide'),S('yes')])
    return e
libsyms={}; items=[]
def need(lid):
    if lid not in libsyms:
        l,s=lid.split(':'); libsyms[lid]=symlib.flat(l,s)
    return libsyms[lid]
def place(lid,ref,value,x,y,fp,dnp):
    f=need(lid)
    s=[S('symbol'),[S('lib_id'),lid],at(x,y,0),[S('unit'),1],[S('exclude_from_sim'),S('no')],
       [S('in_bom'),S('no') if dnp else S('yes')],[S('on_board'),S('yes')],[S('dnp'),S('yes') if dnp else S('no')],[S('uuid'),U('sym',ref)]]
    ys=[-p['y'] for p in symlib.pins(f)]
    s.append([S('property'),'Reference',ref,at(x+3.0,min(ys)+y-2.5),eff(justify=['left'])])
    s.append([S('property'),'Value',value,at(x+3.0,max(ys)+y+2.5),eff(justify=['left'])])
    s.append([S('property'),'Footprint',fp,at(x,y),eff(hide=True)])
    s.append([S('property'),'Datasheet','~',at(x,y),eff(hide=True)])
    s.append([S('instances'),[S('project'),PROJECT,[S('path'),'/'+ROOT,[S('reference'),ref],[S('unit'),1]]]])
    items.append(s); return symlib.pins(f)
def wire(x1,y1,x2,y2):
    items.append([S('wire'),[S('pts'),[S('xy'),round(x1,4),round(y1,4)],[S('xy'),round(x2,4),round(y2,4)]],
                  [S('stroke'),[S('width'),0],[S('type'),S('default')]],[S('uuid'),U('w',x1,y1,x2,y2)]])
def label(name,x,y,rot,just):
    items.append([S('label'),name,at(x,y,rot),[S('fields_autoplaced'),S('yes')],eff(justify=[just,'bottom']),[S('uuid'),U('l',name,x,y)]])
def noconn(x,y): items.append([S('no_connect'),[S('at'),round(x,4),round(y,4)],[S('uuid'),U('nc',x,y)]])
def text(t,x,y,size=1.27,just=('left','bottom')):
    items.append([S('text'),t,[S('exclude_from_sim'),S('no')],at(x,y,0),eff(size=size,justify=list(just)),[S('uuid'),U('t',t[:40],x,y)]])
nets={}
for cp,base,dy in (('A',100,0.0),('B',200,190.5)):
    text('COPY %s  (%s half of the 100 x 100 mm PCB). Nets end in _%s; nothing connects to the other copy.'%(cp,'left' if cp=='A' else 'right',cp),25.4,40.64+dy,1.8)
    for ref,lid,val,fp,pmap,_pcb,(x,y),dnp in PARTS:
        pre=ref.rstrip('0123456789'); r='%s%d'%(pre,base+int(ref[len(pre):]))
        y=y+dy
        for p in place(lid,r,val,x,y,fp,dnp):
            px=x+p['x']; py=y-p['y']; a=int(p['ang'])
            net=pmap.get(p['num'])
            if ref in PINNAMES:
                nm=PINNAMES[ref][int(p['num'])-1]; text(nm,x+2.54,py+0.6,1.0)
            if net is None: noconn(px,py); continue
            n=net+'_'+cp
            if a==0:   ex,ey,rot,j=px-5.08,py,0,'right'; lr=180
            elif a==180: ex,ey,rot,j=px+5.08,py,0,'left'; lr=0
            elif a==90: ex,ey,rot,j=px,py+5.08,270,'right'; lr=270
            else:       ex,ey,rot,j=px,py-5.08,90,'left'; lr=90
            wire(px,py,ex,ey)
            if a==0: label(n,ex,ey,180,'right')
            elif a==180: label(n,ex,ey,0,'left')
            elif a==90: label(n,ex,ey,270,'right')
            else: label(n,ex,ey,90,'left')
            nets.setdefault(n,[]).append(r+'.'+p['num'])
text('Bottle base, 2-up on one 100 x 100 mm board. Per copy: 30-pin ESP32 DevKit V1 (ESP32-WROOM-32) soldered into J*01/J*02 (rows 25.4 mm apart),\n'
     'RGB LED (common anode, LOW = lit) GPIO27/14/12, white LED GPIO25 (HIGH = on), active buzzer direct from GPIO26 to GND (HIGH = on, no driver),\n'
     'HX711 module on J*03 (GND DT SCK VCC) + J*04 (E+ E- A- A+ B- B+), load cell on J*05, spare header J*06.  5 V = DevKit VIN, 3V3 = DevKit 3V3 regulator.\n'
     'R*05 (10k GPIO12 pull-down) is DNP: GPIO12 is a boot strap, do not fit a pull-up.',25.4,22.86,1.6)
lib=[S('lib_symbols')]+[libsyms[k] for k in sorted(libsyms)]
sch=[S('kicad_sch'),[S('version'),20250114],[S('generator'),'eeschema'],[S('generator_version'),'9.0'],
     [S('uuid'),ROOT],[S('paper'),'A2'],
     [S('title_block'),[S('title'),'Smart bottle base - ESP32 DevKit + RGB/white LED, buzzer, HX711 - 2-up 100 x 100 panel'],[S('date'),'2026-12-03'],[S('rev'),'1'],[S('company'),'smart_waterbottle_v2']],
     lib]+items+[[S('sheet_instances'),[S('path'),'/',[S('page'),'1']]],[S('embedded_fonts'),S('no')]]
open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'..',PROJECT+'.kicad_sch'),'w').write(dump(sch)+'\n')
for n in sorted(nets): print(n,nets[n])

import math, uuid, sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sexp import dump, Sym as S
import symlib
from design import PARTS, POWER_SYMS
PROJECT='esp32_carrier'
NS=uuid.UUID('6f1c1e2a-1d3b-4c55-9a77-b0771e0000c1')
def U(*k): return str(uuid.uuid5(NS,'/'.join(map(str,k))))
ROOT=U('root')
def at(x,y,r=0): return [S('at'),round(x,4),round(y,4),r]
def eff(size=1.27,hide=False,justify=None):
    e=[S('effects'),[S('font'),[S('size'),size,size]]]
    if justify: e.append([S('justify')]+[S(j) for j in justify])
    if hide: e.append([S('hide'),S('yes')])
    return e
libsyms={}; items=[]; pwr=[0]
def need(lid):
    if lid not in libsyms:
        l,s=lid.split(':'); libsyms[lid]=symlib.flat(l,s)
    return libsyms[lid]
def place(lid,ref,value,x,y,rot=0,fp='',is_power=False,refpos=None,valpos=None,hide_val=False):
    f=need(lid)
    s=[S('symbol'),[S('lib_id'),lid],at(x,y,rot),[S('unit'),1],[S('exclude_from_sim'),S('no')],
       [S('in_bom'),S('no') if is_power else S('yes')],[S('on_board'),S('no') if is_power else S('yes')],
       [S('dnp'),S('no')],[S('uuid'),U('sym',ref)]]
    rp=refpos or (x,y-3); vp=valpos or (x,y+3)
    s.append([S('property'),'Reference',ref,at(*rp),eff(hide=is_power)])
    s.append([S('property'),'Value',value,at(*vp),eff(hide=hide_val)])
    s.append([S('property'),'Footprint',fp,at(x,y),eff(hide=True)])
    s.append([S('property'),'Datasheet','~',at(x,y),eff(hide=True)])
    s.append([S('instances'),[S('project'),PROJECT,[S('path'),'/'+ROOT,[S('reference'),ref],[S('unit'),1]]]])
    items.append(s); return symlib.pins(f)
def wire(x1,y1,x2,y2):
    items.append([S('wire'),[S('pts'),[S('xy'),round(x1,4),round(y1,4)],[S('xy'),round(x2,4),round(y2,4)]],
                  [S('stroke'),[S('width'),0],[S('type'),S('default')]],[S('uuid'),U('w',x1,y1,x2,y2)]])
def label(name,x,y,dx):
    ang=0 if dx>0 else 180
    items.append([S('label'),name,at(x,y,ang),[S('fields_autoplaced'),S('yes')],eff(justify=['left' if dx>0 else 'right','bottom']),[S('uuid'),U('l',name,x,y)]])
def noconn(x,y): items.append([S('no_connect'),[S('at'),round(x,4),round(y,4)],[S('uuid'),U('nc',x,y)]])
def text(t,x,y,size=1.27,just=('left','bottom')):
    items.append([S('text'),t,[S('exclude_from_sim'),S('no')],at(x,y,0),eff(size=size,justify=list(just)),[S('uuid'),U('t',t[:40],x,y)]])
def power(net,x,y,dx):
    pwr[0]+=1; lid=POWER_SYMS[net]
    if net=='GND': rot=90 if dx>0 else 270
    else: rot=270 if dx>0 else 90
    place(lid,'#PWR%02d'%pwr[0],net,x,y,rot,is_power=True,valpos=(x+(5 if dx>0 else -5),y))
STUB=5.08
nets={}
for ref,lid,val,fp,pins,x,y in PARTS:
    plist=place(lid,ref,val,x,y,0,fp,refpos=(x,y-len(pins)*1.27-3.81),valpos=(x,y+len(pins)*1.27+3.81))
    for p in plist:
        n=int(p['num']); name,net=pins[n-1]
        px=x+p['x']; py=y-p['y']
        dx=-1 if p['ang']==0 else 1
        # pin name text on the body side
        text(name,(x+2.54) if dx<0 else (x-2.54),py+0.6,1.0,('left','bottom') if dx<0 else ('right','bottom'))
        if net is None: noconn(px,py); continue
        ex=px+dx*STUB; wire(px,py,ex,py)
        nets.setdefault(net,[]).append(ref+'.'+p['num'])
        if net in POWER_SYMS: power(net,ex,py,dx)
        else: label(net,ex,py,dx)
# PWR_FLAGs: rails come from the plug-in DevKit (its USB + regulator), so tell ERC they are driven.
for i,(net,x,y) in enumerate([('+5V',96.52,165.1),('+3V3',114.3,165.1),('GND',132.08,165.1)]):
    place('power:PWR_FLAG','#FLG%02d'%i,'PWR_FLAG',x,y,0,is_power=True,valpos=(x,y-3.5),hide_val=True)
    wire(x,y,x,y+2.54)
    pwr[0]+=1
    if net=='GND': place('power:GND','#PWR%02d'%pwr[0],'GND',x,y+2.54,0,is_power=True,valpos=(x,y+6.5))
    else:
        wire(x,y+2.54,x,y+5.08); place(POWER_SYMS[net],'#PWR%02d'%pwr[0],net,x,y+5.08,180,is_power=True,valpos=(x,y+9))
text('ESP32 DevKit V1 (30-pin, DOIT style, ESP32-WROOM-32) plugs into J1 + J2 (female 1x15 sockets, rows 25.4 mm apart).\n'
     'The DevKit supplies the rails: VIN pin = 5 V (USB 5 V), 3V3 pin = its on-board 3.3 V regulator output.\n'
     'J3 = bottle wiring + power (big pins), J4 = spare header for e.g. WS2812 (5V, GND, one data pin).\n'
     'Clones differ: check the silkscreen pin labels on your DevKit match J1/J2 before plugging in.',25.4,30.48,1.5)
text('Firmware pins (bottle/Config.h): HX711 DT=32 SCK=33, white LED=25, buzzer=26, RGB R=27 G=14 B=12.\n'
     'GPIO12 is a boot strap: it must be LOW at reset (keep the RGB blue wiring from pulling it high).',25.4,190.5,1.5)
lib=[S('lib_symbols')]+[libsyms[k] for k in sorted(libsyms)]
sch=[S('kicad_sch'),[S('version'),20250114],[S('generator'),'eeschema'],[S('generator_version'),'9.0'],
     [S('uuid'),ROOT],[S('paper'),'A4'],
     [S('title_block'),[S('title'),'Simple ESP32 DevKit carrier - bottle base'],[S('date'),'2026-12-03'],[S('rev'),'1'],
      [S('company'),'smart_waterbottle_v2']],
     lib]+items+[[S('sheet_instances'),[S('path'),'/',[S('page'),'1']]],[S('embedded_fonts'),S('no')]]
out=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..',PROJECT+'.kicad_sch')
open(out,'w').write(dump(sch)+'\n')
for n in sorted(nets): print(n,nets[n])

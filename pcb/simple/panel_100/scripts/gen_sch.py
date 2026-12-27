"""Schematic for the 2-up panel: two identical, electrically separate carrier circuits (nets suffixed _A / _B)."""
import uuid, sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sexp import dump, Sym as S
import symlib
from design import PARTS
PROJECT='esp32_carrier_2up'
NS=uuid.UUID('6f1c1e2a-1d3b-4c55-9a77-b0771e0000c2')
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
def place(lid,ref,value,x,y,fp,refpos,valpos):
    f=need(lid)
    s=[S('symbol'),[S('lib_id'),lid],at(x,y,0),[S('unit'),1],[S('exclude_from_sim'),S('no')],
       [S('in_bom'),S('yes')],[S('on_board'),S('yes')],[S('dnp'),S('no')],[S('uuid'),U('sym',ref)]]
    s.append([S('property'),'Reference',ref,at(*refpos),eff()])
    s.append([S('property'),'Value',value,at(*valpos),eff()])
    s.append([S('property'),'Footprint',fp,at(x,y),eff(hide=True)])
    s.append([S('property'),'Datasheet','~',at(x,y),eff(hide=True)])
    s.append([S('instances'),[S('project'),PROJECT,[S('path'),'/'+ROOT,[S('reference'),ref],[S('unit'),1]]]])
    items.append(s); return symlib.pins(f)
def wire(x1,y1,x2,y2):
    items.append([S('wire'),[S('pts'),[S('xy'),round(x1,4),round(y1,4)],[S('xy'),round(x2,4),round(y2,4)]],
                  [S('stroke'),[S('width'),0],[S('type'),S('default')]],[S('uuid'),U('w',x1,y1,x2,y2)]])
def label(name,x,y,dx):
    items.append([S('label'),name,at(x,y,0 if dx>0 else 180),[S('fields_autoplaced'),S('yes')],eff(justify=['left' if dx>0 else 'right','bottom']),[S('uuid'),U('l',name,x,y)]])
def noconn(x,y): items.append([S('no_connect'),[S('at'),round(x,4),round(y,4)],[S('uuid'),U('nc',x,y)]])
def text(t,x,y,size=1.27,just=('left','bottom')):
    items.append([S('text'),t,[S('exclude_from_sim'),S('no')],at(x,y,0),eff(size=size,justify=list(just)),[S('uuid'),U('t',t[:40],x,y)]])
RENAME={'+5V':'5V','+3V3':'3V3','GND':'GND'}
nets={}
for cp,refbase,dy in (('A',100,0.0),('B',200,121.92)):
    text('COPY %s  (left half = A, right half = B on the PCB). Nets end in _%s; nothing connects to the other copy.'%(cp,cp),25.4,50.8+dy,1.8)
    for ref,lid,val,fp,pins,x,y in PARTS:
        y=y-25.4+dy; r='J%d'%(refbase+int(ref[1:]))
        plist=place(lid,r,val+' '+cp,x,y,fp,(x,y-len(pins)*1.27-3.81),(x,y+len(pins)*1.27+3.81))
        for p in plist:
            name,net=pins[int(p['num'])-1]
            px=x+p['x']; py=y-p['y']; dx=-1 if p['ang']==0 else 1
            text(name,(x+2.54) if dx<0 else (x-2.54),py+0.6,1.0,('left','bottom') if dx<0 else ('right','bottom'))
            if net is None: noconn(px,py); continue
            n=RENAME.get(net,net)+'_'+cp
            ex=px+dx*5.08; wire(px,py,ex,py); label(n,ex,py,dx)
            nets.setdefault(n,[]).append(r+'.'+p['num'])
text('Two identical ESP32 DevKit V1 (30-pin) carriers on one 100 x 100 mm board, cut apart by hand along the silkscreen CUT line.\n'
     'Per copy: J*01/J*02 = female 1x15 sockets (rows 25.4 mm apart), J*03 = bottle wiring + power, J*04 = spare (WS2812: 5V, GND, one data pin).\n'
     'The DevKit supplies the rails: VIN pin = 5 V, 3V3 pin = its on-board 3.3 V regulator.  Firmware: HX711 DT=32 SCK=33, LED=25, buzzer=26, RGB 27/14/12.',25.4,25.4,1.6)
lib=[S('lib_symbols')]+[libsyms[k] for k in sorted(libsyms)]
sch=[S('kicad_sch'),[S('version'),20250114],[S('generator'),'eeschema'],[S('generator_version'),'9.0'],
     [S('uuid'),ROOT],[S('paper'),'A3'],
     [S('title_block'),[S('title'),'ESP32 DevKit carrier - 2-up 100 x 100 panel'],[S('date'),'2026-12-03'],[S('rev'),'1'],[S('company'),'smart_waterbottle_v2']],
     lib]+items+[[S('sheet_instances'),[S('path'),'/',[S('page'),'1']]],[S('embedded_fonts'),S('no')]]
open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'..',PROJECT+'.kicad_sch'),'w').write(dump(sch)+'\n')
for n in sorted(nets): print(n,nets[n])

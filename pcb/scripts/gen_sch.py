import math, uuid, sys
from sexp import dump, Sym, find, find1
import symlib
from design import C, POWER_SYMS, g

PROJECT='bottle_base'
NS=uuid.UUID('6f1c1e2a-1d3b-4c55-9a77-b0771e000001')
def U(*k): return str(uuid.uuid5(NS, '/'.join(map(str,k))))
ROOT=U('root')
S=Sym
def at(x,y,r=0): return [S('at'),round(x,4),round(y,4),r]
def eff(size=1.27, hide=False, justify=None):
    e=[S('effects'),[S('font'),[S('size'),size,size]]]
    if justify: e.append([S('justify')]+[S(j) for j in justify])
    if hide: e.append([S('hide'),S('yes')])
    return e

def xf(px,py,rot,ox,oy):
    x,y=px,-py
    t=math.radians(rot)
    xr=x*math.cos(t)+y*math.sin(t); yr=-x*math.sin(t)+y*math.cos(t)
    return ox+round(xr,4), oy+round(yr,4)
def dirv(ang,rot):
    a=math.radians(ang)
    dx,dy=math.cos(a),-math.sin(a)
    t=math.radians(rot)
    return round(dx*math.cos(t)+dy*math.sin(t)), round(-dx*math.sin(t)+dy*math.cos(t))

libsyms={}
def need(lid):
    if lid not in libsyms:
        l,s=lid.split(':'); libsyms[lid]=symlib.flat(l,s)
    return libsyms[lid]

items=[]
pwr_count=[0]
def place_symbol(lid, ref, value, x, y, rot, fp='', dnp=False, extra_props=(), is_power=False, uid=None):
    f=need(lid)
    uid=uid or U('sym',ref)
    pins=symlib.pins(f)
    ys=[xf(p['x'],p['y'],rot,x,y)[1] for p in pins] or [y]
    xs=[xf(p['x'],p['y'],rot,x,y)[0] for p in pins] or [x]
    top=min(ys); bot=max(ys)
    s=[S('symbol'),[S('lib_id'),lid],at(x,y,rot),[S('unit'),1],
       [S('exclude_from_sim'),S('no')],[S('in_bom'),S('no') if (is_power or ref.startswith('H')) else S('yes')],[S('on_board'),S('no') if is_power else S('yes')],
       [S('dnp'),S('yes') if dnp else S('no')],[S('uuid'),uid]]
    fa = rot if rot in (90,270) else 0
    vis=[p for p in pins if not p['hidden']]
    def F(name,val,fx,fy,hide=False,just=None):
        s.append([S('property'),name,val,at(fx,fy,fa),eff(hide=hide,justify=just)])
    vtxt=value+(' (DNP)' if dnp else '')
    if is_power:
        F('Reference',ref,x,y,hide=True)
        if rot in (90,270):
            F('Value',value,x+(4.5 if (rot==90)==('GND' in lid) else -4.5),y,hide='FLAG' in lid)
        else:
            vy = y+(3.8 if rot==0 else -3.8) if 'GND' in lid else y+(-3.8 if rot==0 else 3.8)
            F('Value',value,x,vy,hide='FLAG' in lid)
    elif ref.startswith('Q'):
        F('Reference',ref,x+6.5,y-1.27,just=['left']); F('Value',vtxt,x+6.5,y+1.27,just=['left'])
    elif len(vis)==2:
        (ax,ay),(bx,by)=[xf(p['x'],p['y'],rot,x,y) for p in vis]
        if abs(ay-by)<0.01:
            o=4.5 if ref.startswith('SW') else (3.3 if ref.startswith('C') else 2.54)
            F('Reference',ref,x,y-o); F('Value',vtxt,x,y+o)
        else:
            F('Reference',ref,x+2.54,y-1.27,just=['left']); F('Value',vtxt,x+2.54,y+1.27,just=['left'])
    else:
        up=[xf(p['x'],p['y'],rot,x,y)[1] for p in vis if dirv(p['ang'],rot)==(0,1)]
        dn=[xf(p['x'],p['y'],rot,x,y)[1] for p in vis if dirv(p['ang'],rot)==(0,-1)]
        F('Reference',ref,x,(min(up)-9) if up else top-4.5)
        F('Value',vtxt,x,(max(dn)+9) if dn else bot+4.5)
    s.append([S('property'),'Footprint',fp,at(x,y,0),eff(hide=True)])
    s.append([S('property'),'Datasheet',symlib.prop(f,'Datasheet') or '~',at(x,y,0),eff(hide=True)])
    for k,v in extra_props:
        s.append([S('property'),k,v,at(x,y,0),eff(hide=True)])
    s.append([S('instances'),[S('project'),PROJECT,[S('path'),'/'+ROOT,[S('reference'),ref],[S('unit'),1]]]])
    items.append(s)
    return f,pins

def wire(x1,y1,x2,y2):
    items.append([S('wire'),[S('pts'),[S('xy'),round(x1,4),round(y1,4)],[S('xy'),round(x2,4),round(y2,4)]],
                  [S('stroke'),[S('width'),0],[S('type'),S('default')]],[S('uuid'),U('w',x1,y1,x2,y2)]])
def label(name,x,y,dx,dy):
    ang={(1,0):0,(-1,0):180,(0,-1):90,(0,1):270}[(dx,dy)]
    just=['left','bottom'] if ang in (0,90) else ['right','bottom']
    items.append([S('label'),name,at(x,y,ang),[S('fields_autoplaced'),S('yes')],eff(justify=just),[S('uuid'),U('l',name,x,y)]])
def noconn(x,y):
    items.append([S('no_connect'),[S('at'),round(x,4),round(y,4)],[S('uuid'),U('nc',x,y)]])
def power(net,x,y,dx,dy):
    lid=POWER_SYMS[net]
    if net=='GND': rot={(0,1):0,(0,-1):180,(1,0):90,(-1,0):270}[(dx,dy)]
    else: rot={(0,-1):0,(0,1):180,(1,0):270,(-1,0):90}[(dx,dy)]
    pwr_count[0]+=1
    place_symbol(lid,'#PWR%03d'%pwr_count[0],net,x,y,rot,is_power=True)

STUB=2.54
nets_seen={}
for c in C:
    props=[('MPN',c['mpn'])]
    if c['note']: props.append(('Notes',c['note']))
    f,pins=place_symbol(c['sym'],c['ref'],c['value'],c['x'],c['y'],c['rot'],fp=c['fp'],dnp=c['dnp'],extra_props=props)
    used=set()
    for p in pins:
        if p['hidden']: continue
        if p['num'] in used: continue
        used.add(p['num'])
        px,py=xf(p['x'],p['y'],c['rot'],c['x'],c['y'])
        dx,dy=dirv(p['ang'],c['rot']); ox,oy=-dx,-dy
        if p['num'] not in c['nets']:
            sys.exit('pin %s.%s (%s) not in design'%(c['ref'],p['num'],p['name']))
        net=c['nets'][p['num']]
        if net is None:
            noconn(px,py); continue
        ex,ey=px+ox*STUB,py+oy*STUB
        wire(px,py,ex,ey)
        nets_seen.setdefault(net,[]).append(c['ref']+'.'+p['num'])
        if net in POWER_SYMS: power(net,ex,ey,ox,oy)
        else: label(net,ex,ey,ox,oy)
    extra=set(c['nets'])-used
    if extra: sys.exit('design pins not on symbol %s: %s'%(c['ref'],extra))

# PWR_FLAGs: +5V (from USB) and GND
for i,(net,x,y) in enumerate([('+5V',g(8),g(10)),('GND',g(12),g(8))]):
    d=(0,-1) if net!='GND' else (0,1)
    wire(x,y,x,y+(-d[1])*0)  # no-op keep simple
    power(net,x,y+2.54*d[1]*-1,*d) if False else None
    # flag and power symbol share the same point
    pwr_count[0]+=1
    place_symbol('power:PWR_FLAG','#FLG%02d'%i,'PWR_FLAG',x,y,0 if net!='GND' else 0,is_power=True)
    power(net,x,y,*( (0,-1) if net!='GND' else (0,1)))

# PWR_FLAG on AVDD (driven by Q4 pass transistor, which ERC cannot see)
pwr_count[0]+=1
place_symbol('power:PWR_FLAG','#FLG02','PWR_FLAG',g(118),g(10),0,is_power=True)
wire(g(118),g(10),g(118),g(12)); label('AVDD',g(118),g(12),0,1)
# Notes
def text(t,x,y,size=1.6):
    items.append([S('text'),t,[S('exclude_from_sim'),S('no')],at(x,y,0),eff(size=size,justify=['left','top']),[S('uuid'),U('t',t[:30])]])
text('SMART WATER BOTTLE BASE - ESP32-WROOM (classic dual-mode BT + Wi-Fi).\nFirmware-locked pin map (bottle/Config.h):\n'
     'HX711 DT=GPIO32, SCK=GPIO33 | White LED GPIO25 HIGH=on | Active buzzer GPIO26 HIGH=on (via Q3)\n'
     'RGB common-anode: R=GPIO27, G=GPIO14, B=GPIO12, LOW=lit',
     g(6),g(70),1.4)
text('GPIO12 (RGB blue) is the ESP32 VDD_SDIO strap: it MUST read LOW at reset for 3.3V flash.\n'
     'Kept on GPIO12 per PCB_BRIEF (do not remap).\nPath: 3V3 -> blue LED -> R13 -> GPIO12 (internal pull-down at reset).\n'
     'R8 (10k to GND) is a DNP fallback. Alternative: burn VDD_SDIO eFuse to 3.3V\n(espefuse set_flash_voltage 3.3V - irreversible).\n'
     'Validate cold boot on USB and external 5V before sealing (RELEASE_CHECKLIST).',
     g(6),g(80),1.4)
text('BOARD OUTLINE / MOUNTING HOLES / LED + BUZZER POSITIONS: PENDING CASE CAD (not provided yet).',g(6),g(96),1.6)

lib=[S('lib_symbols')]+[libsyms[k] for k in sorted(libsyms)]
sch=[S('kicad_sch'),[S('version'),20250114],[S('generator'),'eeschema'],[S('generator_version'),'9.0'],
     [S('uuid'),ROOT],[S('paper'),'A3'],
     [S('title_block'),[S('title'),'Smart Water Bottle Base - main board'],[S('date'),'2026-12-03'],[S('rev'),'0.1 (draft)'],
      [S('company'),'smart_waterbottle_v2'],[S('comment'),1,'Generated from docs/PCB_BRIEF.md, docs/HARDWARE_WIRING.md, bottle/Config.h'],
      [S('comment'),2,'Draft: outline/mounting/indicator placement wait on case CAD']],
     lib]+items+[[S('sheet_instances'),[S('path'),'/',[S('page'),'1']]],[S('embedded_fonts'),S('no')]]
open('../%s.kicad_sch'%PROJECT,'w').write(dump(sch)+'\n')
for n in sorted(nets_seen): print(n, len(nets_seen[n]), ' '.join(nets_seen[n]) if len(nets_seen[n])<2 else '')

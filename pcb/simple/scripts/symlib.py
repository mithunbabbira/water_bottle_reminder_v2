import copy, os
from sexp import parse, find, find1, Sym
SYMDIR='/Applications/KiCad/KiCad.app/Contents/SharedSupport/symbols'
_cache={}
def lib(name):
    if name not in _cache:
        _cache[name]=parse(open(os.path.join(SYMDIR,name+'.kicad_sym')).read())[0]
    return _cache[name]
def raw(libname, symname):
    L=lib(libname)
    for s in find(L,'symbol'):
        if s[1]==symname: return s
    raise KeyError(libname+':'+symname)
def flat(libname, symname):
    """Return flattened symbol s-expr named 'lib:sym' (for lib_symbols)."""
    s=copy.deepcopy(raw(libname,symname))
    ext=find1(s,'extends')
    if ext:
        parent=flat(libname, ext[1])
        base=parent[1].split(':',1)[1]
        rest=parent[2:]
        pprops=[e for e in rest if isinstance(e,list) and e[0]=='property']
        cprops=find(s,'property')
        cnames={p[1] for p in cprops}
        props=[p for p in pprops if p[1] not in cnames]
        order=[p[1] for p in pprops]
        merged=[]
        for p in pprops:
            merged.append(next((c for c in cprops if c[1]==p[1]), p))
        merged+=[c for c in cprops if c[1] not in order]
        hdr=[e for e in rest if isinstance(e,list) and e[0] not in ('property','symbol','embedded_fonts')]
        subs=[e for e in rest if isinstance(e,list) and e[0]=='symbol']
        tail=[e for e in rest if isinstance(e,list) and e[0]=='embedded_fonts']
        for sub in subs:
            sub[1]=sub[1].replace(base, symname,1)
        return [parent[0],libname+':'+symname]+hdr+merged+subs+tail
    s[1]=libname+':'+symname
    return s
def pins(flatsym):
    out=[]
    for sub in find(flatsym,'symbol'):
        unit=int(sub[1].rsplit('_',2)[-2])
        for p in find(sub,'pin'):
            at=find1(p,'at'); num=find1(p,'number')[1]; nm=find1(p,'name')[1]
            ln=find1(p,'length'); ln=float(ln[1]) if ln else 0
            out.append(dict(unit=unit,num=num,name=nm,x=float(at[1]),y=float(at[2]),ang=float(at[3]) if len(at)>3 else 0,etype=str(p[1]),length=ln,hidden=any(e=='hide' for e in p) or bool(find1(p,'hide'))))
    return out
def prop(flatsym,name):
    for p in find(flatsym,'property'):
        if p[1]==name: return p[2]
if __name__=='__main__':
    import sys
    for a in sys.argv[1:]:
        l,s=a.split(':')
        f=flat(l,s)
        print('==',a,'FP=',prop(f,'Footprint'))
        for p in sorted(pins(f),key=lambda p:(p['unit'],p['num'])):
            print('  u%d %s %-10s %s (%g,%g) a%g%s'%(p['unit'],p['num'],p['name'],p['etype'],p['x'],p['y'],p['ang'],' H' if p['hidden'] else ''))

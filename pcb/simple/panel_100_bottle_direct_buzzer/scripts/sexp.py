import re
TOK = re.compile(r'\s*(\(|\)|"(?:[^"\\]|\\.)*"|[^\s()"]+)')
class Sym(str):
    pass
def parse(text):
    stack=[[]]; pos=0; n=len(text)
    for m in TOK.finditer(text):
        t=m.group(1)
        if t=='(':
            stack.append([])
        elif t==')':
            x=stack.pop(); stack[-1].append(x)
        elif t.startswith('"'):
            stack[-1].append(t[1:-1].replace('\\"','"').replace('\\\\','\\'))
        else:
            stack[-1].append(Sym(t))
    return stack[0]
def dump(x, ind=0):
    if isinstance(x, list):
        if not x: return '()'
        simple = all(not isinstance(e, list) for e in x)
        if simple:
            return '(' + ' '.join(dump(e) for e in x) + ')'
        s='('+dump(x[0])
        for e in x[1:]:
            if isinstance(e, list):
                s+='\n'+'\t'*(ind+1)+dump(e, ind+1)
            else:
                s+=' '+dump(e)
        return s+'\n'+'\t'*ind+')'
    if isinstance(x, Sym): return str(x)
    if isinstance(x,(int,float)): return fmt(x)
    return '"'+str(x).replace('\\','\\\\').replace('"','\\"').replace('\n','\\n')+'"'
def fmt(v):
    if isinstance(v,int): return str(v)
    s=('%.4f'%v).rstrip('0').rstrip('.')
    return '0' if s in ('-0','') else s
def find(x, key):
    return [e for e in x if isinstance(e,list) and e and e[0]==key]
def find1(x,key):
    r=find(x,key); return r[0] if r else None

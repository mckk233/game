"""把 GDScript 单行复合语句展开为规范多行。用法: python3 tools/fmt.py 文件..."""
import re, sys
KW=re.compile(r'(static\s+func|func|if|elif|else|for|while|match|class)\b')
def scan(s, d=0):
    """产出 (下标, 字符, 深度)，跳过字符串/注释"""
    i=0; q=None
    while i<len(s):
        c=s[i]
        if q:
            if c=='\\': i+=2; continue
            if c==q: q=None
        elif c in '"\'': q=c
        elif c=='#': yield i,'#',d; return
        else:
            if c in ')]}': d-=1
            yield i,c,d
            if c in '([{': d+=1
        i+=1
def depth(s,d=0):
    e=d
    for i,c,dd in scan(s,d):
        if c in '([{': e+=1
        if c in ')]}': e-=1
    return e
def split_first(s,ch):
    for i,c,d in scan(s):
        if c=='#': return None
        if d==0 and c==ch and not (ch==':' and s[i+1:i+2]=='='): return i
    return None
def has_lambda(s):
    for m in re.finditer(r'\bfunc\s*\(',s):
        if m.start()==0: continue
        for i,c,d in scan(s):
            if i==m.start(): return d==0
    return False
def emit(ind,s,out,ismatch=False):
    s=s.strip()
    if not s: return
    if s.startswith('#'): out.append('\t'*ind+s); return
    if s.startswith('@rpc') or s.startswith('@'):
        k=s.index(')')+1 if '(' in s.split()[0] else len(s.split()[0]); out.append('\t'*ind+s[:k]); emit(ind,s[k:],out); return
    if KW.match(s) or ismatch:
        i=split_first(s,':')
        if i is not None:
            rest=s[i+1:].strip(); out.append('\t'*ind+s[:i+1]+('  '+rest if rest.startswith('#') else ''))
            if rest and not rest.startswith('#'): emit(ind+1,rest,out,s.startswith('match'))
            return
    if has_lambda(s) and (split_first(s,';') is None or s[:split_first(s,';')].find('func')>=0): out.append('\t'*ind+s); return
    i=split_first(s,';')
    if i is None: out.append('\t'*ind+s); return
    out.append('\t'*ind+s[:i].strip()); emit(ind,s[i+1:],out)
def run(src):
    out=[]; L=src.split('\n'); k=0; stack=[]
    while k<len(L):
        ln=L[k]; k+=1
        if not ln.strip(): out.append(''); continue
        buf=ln; tri=False
        while depth(buf)>0 and k<len(L) : buf+='\n'+L[k]; k+=1
        ind=len(ln)-len(ln.lstrip('\t')); body=buf.strip('\t') if '\n' not in buf else buf.lstrip('\t')
        while stack and stack[-1][0]>=ind: stack.pop()
        pm=bool(stack and stack[-1][1] and stack[-1][0]==ind-1); n=len(out)
        emit(ind,body,out,pm)
        for o in out[n:]:
            oi=len(o)-len(o.lstrip('\t')); 
            while stack and stack[-1][0]>=oi: stack.pop()
            stack.append((oi,o.strip().startswith('match ')))
    return '\n'.join(out)
for f in sys.argv[1:]:
    s=open(f).read()
    if f.endswith(('levelbuild.gd','meshkit.gd')):  # 含多行着色器字符串：保护
        parts=re.split(r'("shader_type.*?")',s,flags=re.S); keep=[p for p in parts if p.startswith('"shader_type')]
        s=re.sub(r'"shader_type.*?"',lambda m:'"@@SH@@"',s,flags=re.S); s=run(s)
        for p in keep: s=s.replace('"@@SH@@"',p,1)
    else: s=run(s)
    open(f,'w').write(s)

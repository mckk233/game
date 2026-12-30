#!/usr/bin/env python3
# 生成全部贴图：材质（含法线）、特效贴片、远景剪影、图标。素材全部原创，由代码画出
import numpy as np, os, math, random
from PIL import Image, ImageDraw, ImageFilter
A=os.path.join(os.path.dirname(__file__),"..","assets")
rng=np.random.default_rng(7)
def noise(n,oct=5,base=4,seed=0):
    r=np.random.default_rng(seed); out=np.zeros((n,n)); amp=1;tot=0
    for o in range(oct):
        f=base*2**o
        if f>n: break
        g=r.random((f,f)); g=np.vstack([g,g[:1]]); g=np.hstack([g,g[:,:1]])
        t=np.arange(n)*f/n; i=t.astype(int); u=t-i; u=u*u*(3-2*u)
        a=g[np.ix_(i,i)]; b=g[np.ix_(i,i+1)]; c=g[np.ix_(i+1,i)]; d=g[np.ix_(i+1,i+1)]
        ux=u[None,:]; uy=u[:,None]
        out+=amp*((a*(1-ux)+b*ux)*(1-uy)+(c*(1-ux)+d*ux)*uy); tot+=amp; amp*=.5
    return out/tot
def save_h(name,h,col,strength=2.0):
    # h 高度 0..1, col HxWx3 0..1
    dx=(np.roll(h,-1,1)-np.roll(h,1,1))*strength*6; dy=(np.roll(h,-1,0)-np.roll(h,1,0))*strength*6
    nz=np.ones_like(h); l=np.sqrt(dx*dx+dy*dy+1)
    nm=np.stack([-dx/l,dy/l,nz/l],-1)*.5+.5
    Image.fromarray((np.clip(col,0,1)*255).astype(np.uint8)).save(f"{A}/tex/{name}.png",optimize=True)
    Image.fromarray((nm*255).astype(np.uint8)).save(f"{A}/tex/{name}_n.png",optimize=True)
N=256
def blocks(rows,cols,off,gap,seed,round_=6):
    im=Image.new("L",(N*2,N*2),0); d=ImageDraw.Draw(im); r=random.Random(seed); ids=np.zeros((N*2,N*2))
    H=N*2//rows; W=N*2//cols; val=Image.new("L",(N*2,N*2),0); dv=ImageDraw.Draw(val)
    for j in range(rows):
        o=(W//2 if j%2 else 0) if off else 0
        for i in range(-1,cols+1):
            x=i*W+o; v=r.randint(60,255)
            for xx in (x,x-N*2) if x+W>N*2 else (x,):
                d.rounded_rectangle([xx+gap,j*H+gap,xx+W-gap,(j+1)*H-gap],round_,fill=255)
                dv.rectangle([xx,j*H,xx+W,(j+1)*H],fill=v if x+W<=N*2 or xx==x-0 else v)
    h=np.asarray(im.filter(ImageFilter.GaussianBlur(4)).resize((N,N),Image.LANCZOS))/255.
    v=np.asarray(val.resize((N,N),Image.NEAREST))/255.
    return h,v
def grey(x): return np.repeat(x[:,:,None],3,2)
# 砖石（大块）
h,v=blocks(4,2,True,7,3,14); n=noise(N,5,8,1); n2=noise(N,3,3,2)
hh=h*(.75+.25*n); c=grey(.28+.42*h*(.65+.35*v)+.28*(n-.5)+.1*(n2-.5)); save_h("block",hh,c,1.6)
# 小砖
h,v=blocks(8,4,True,5,5,6); n=noise(N,5,8,11)
hh=h*(.8+.2*n); c=grey(.26+.44*h*(.6+.4*v)+.25*(n-.5)); save_h("brick",hh,c,1.4)
# 泥土夹石
n=noise(N,6,4,21); vor=np.full((N,N),9.); r=np.random.default_rng(4); pts=r.random((26,2)); y,x=np.mgrid[0:N,0:N]/N
d1=np.full((N,N),9.);d2=np.full((N,N),9.)
for p in pts:
    dx=np.abs(x-p[0]);dx=np.minimum(dx,1-dx);dy=np.abs(y-p[1]);dy=np.minimum(dy,1-dy);dd=np.sqrt(dx*dx+dy*dy)
    d2=np.where(dd<d1,d1,np.minimum(d2,dd)); d1=np.minimum(d1,dd)
edge=np.clip((d2-d1)*14,0,1); rock=edge**.6*(.7+.3*n)
c=grey(.25+.4*rock+.3*(n-.5)); save_h("rock",rock,c,1.8)
n=noise(N,6,6,31);n3=noise(N,4,16,33); hh=n*.7+n3*.3; c=grey(.5+.55*(hh-.5)); save_h("earth",hh,c,1.5)
# 木纹
yy=np.arange(N)/N; w=noise(N,4,4,41); st=noise(N,5,4,42); st=np.asarray(Image.fromarray((st*255).astype(np.uint8)).resize((N,16)).resize((N,N),Image.BICUBIC))/255.
pl=np.minimum(np.abs(((y*4)%1)-0),1-((y*4)%1)); pl=np.clip(pl*14,0,1)
hh=pl*(.7+.3*st); c=grey(.3+.35*pl+.35*(st-.5)); save_h("wood",hh,c,1.3)
# 冰
n=noise(N,5,3,51); cr=np.abs(noise(N,4,4,52)-.5)*2; cr=np.clip(cr*9,0,1); hh=.6*n+.4*cr
c=np.stack([.62+.3*(n-.5)+.12*(1-cr),.74+.28*(n-.5)+.12*(1-cr),.86+.2*(n-.5)+.12*(1-cr)],-1); save_h("ice",hh,c,.8)
# 特效
def rad(n): 
    yy,xx=np.mgrid[0:n,0:n]; return np.sqrt((xx-n/2+.5)**2+(yy-n/2+.5)**2)/(n/2)
def rgba(name,a,rgb=(255,255,255)):
    n=a.shape[0]; im=np.zeros((a.shape[0],a.shape[1],4),np.uint8); im[...,:3]=rgb; im[...,3]=(np.clip(a,0,1)*255).astype(np.uint8); Image.fromarray(im).save(f"{A}/fx/{name}.png",optimize=True)
r=rad(128); rgba("glow",np.clip(1-r,0,1)**2.2); r2=rad(128); rgba("ring",np.exp(-((r2-.8)/.06)**2)); rgba("dot",np.clip((1-r)*3,0,1))
sm=np.clip(1-rad(128)*1.05,0,1)**1.1*(noise(128,4,4,61)*1.4); rgba("smoke",sm)
b=np.zeros((64,16)); b[:]=np.exp(-((np.arange(16)-7.5)/3.2)**2); rgba("beam",b)
xx=(np.arange(128)-63.5)/64; star=np.maximum(np.exp(-(np.abs(xx)[None,:]*14))*np.clip(1-np.abs(xx)[:,None],0,1)**2,np.exp(-(np.abs(xx)[:,None]*14))*np.clip(1-np.abs(xx)[None,:],0,1)**2); rgba("star",star)
# 远景剪影：白色 + alpha，由着色器上色；底部逐渐淡出进雾里
W,H=1024,512
def layer(name,draw,blur=0.6):
    im=Image.new("L",(W*2,H*2),0); draw(ImageDraw.Draw(im),im); im=im.resize((W,H),Image.LANCZOS)
    if blur: im=im.filter(ImageFilter.GaussianBlur(blur))
    a=np.asarray(im)/255.; out=np.zeros((H,W,4),np.uint8); g=np.linspace(1,.55,H)[:,None]
    out[...,:3]=(255*np.repeat(g[...,None],3,2)*np.ones((H,W,1))).astype(np.uint8); out[...,3]=(a*255).astype(np.uint8); Image.fromarray(out).save(f"{A}/bg/{name}.png",optimize=True)
def ridge(d,base,amp,seed,step=4,jag=1.0):
    r=np.random.default_rng(seed); ph=r.random(6)*6.28; pts=[(0,H*2)]
    for x in range(0,W*2+1,step):
        t=x/(W*2)*2*math.pi; yv=sum(math.sin(t*k+ph[k%6])*amp/(k**.9) for k in (1,2,3,5,8,13))*jag; pts.append((x,base-yv))
    pts.append((W*2,H*2)); d.polygon(pts,fill=255)
def pagoda(d,x,y,w,n):
    for i in range(n):
        ww=w*(1-.13*i); hh=w*.36
        d.rectangle([x-ww*.36,y-hh,x+ww*.36,y],fill=255)
        d.polygon([(x-ww*.72,y-hh-2),(x-ww*.62,y-hh-w*.03),(x-ww*.3,y-hh-w*.2),(x+ww*.3,y-hh-w*.2),(x+ww*.62,y-hh-w*.03),(x+ww*.72,y-hh-2),(x+ww*.6,y-hh+w*.03),(x-ww*.6,y-hh+w*.03)],fill=255); y-=hh+w*.16
    d.polygon([(x-w*.05,y),(x+w*.05,y),(x,y-w*.4)],fill=255)
def house(d,x,y,w,h):
    d.rectangle([x-w/2,y-h,x+w/2,y+400],fill=255); d.polygon([(x-w*.66,y-h+6),(x-w*.6,y-h-6),(x-w*.38,y-h-h*.42),(x+w*.38,y-h-h*.42),(x+w*.6,y-h-6),(x+w*.66,y-h+6)],fill=255)
def town(sd,cnt,sc):
    def f(d,im):
        r=random.Random(sd)
        for i in range(cnt):
            x=(i+.5)*W*2/cnt+r.randint(-30,30)
            if r.random()<.28: pagoda(d,x,H*1.55,r.randint(90,150)*sc,r.randint(3,5))
            else: house(d,x,H*1.55+r.randint(-20,40),r.randint(130,220)*sc,r.randint(90,200)*sc)
        d.rectangle([0,H*1.6,W*2,H*2],fill=255)
    return f
def bamboo(sd,cnt,wd):
    def f(d,im):
        r=random.Random(sd)
        for i in range(cnt):
            x=r.randint(20,W*2-20); lean=r.randint(-60,60); ww=r.randint(wd,wd*2); 
            for s in range(14):
                y0=H*2-s*H*2/13; y1=y0-H*2/13+5; xa=x+lean*(s/13)**2; xb=x+lean*((s+1)/13)**2
                d.line([(xa,y0),(xb,y1)],fill=255,width=ww)
                if s>5 and r.random()<.75:
                    for q in range(5):
                        a=r.uniform(-.5,1.1); L=r.randint(40,90)*(1 if r.random()<.5 else -1); d.polygon([(xb,y1),(xb+L*.5,y1+abs(L)*.5*a-7),(xb+L,y1+abs(L)*a),(xb+L*.5,y1+abs(L)*.5*a+7)],fill=255)
    return f
def cave(sd,amp):
    def f(d,im):
        r=random.Random(sd); ridge(d,H*1.5,50,sd)
        for i in range(26):
            x=r.randint(0,W*2); w=r.randint(18,70); h=r.randint(100,430)*amp; d.polygon([(x-w,0),(x+w,0),(x+w*.2,h*.7),(x,h)],fill=255)
            x=r.randint(0,W*2); h=r.randint(60,300)*amp; d.polygon([(x-w,H*2),(x+w,H*2),(x+w*.25,H*1.6-h*.5),(x,H*1.6-h)],fill=255)
        d.rectangle([0,0,W*2,30],fill=255)
    return f
def pillars(sd):
    def f(d,im):
        r=random.Random(sd)
        for i in range(8):
            x=(i+.5)*W/4; w=46; d.rectangle([x-w,0,x+w,H*2],fill=255); d.rectangle([x-w*1.6,H*1.65,x+w*1.6,H*2],fill=255); d.rectangle([x-w*1.5,90,x+w*1.5,150],fill=255)
            d.rectangle([x,100,x+W/4,140],fill=255)
            xx=x+W/8; s=r.uniform(.8,1.1); d.ellipse([xx-34*s,H*1.2-90*s,xx+34*s,H*1.2-10*s],fill=255); d.polygon([(xx-80*s,H*2),(xx+80*s,H*2),(xx+58*s,H*1.2),(xx-58*s,H*1.2)],fill=255)
        d.rectangle([0,H*1.8,W*2,H*2],fill=255)
    return f
def pines(sd,cnt,sc):
    def f(d,im):
        r=random.Random(sd); ridge(d,H*1.6,30,sd)
        for i in range(cnt):
            x=r.randint(0,W*2); h=r.randint(180,420)*sc; y=H*1.72; w=h*.3
            for k in range(5): yy=y-h*k*.18; ww=w*(1-k*.17); d.polygon([(x-ww,yy),(x+ww,yy),(x,yy-h*.34)],fill=255)
    return f
def clouds(sd,cnt):
    def f(d,im):
        r=random.Random(sd)
        for i in range(cnt):
            x=r.randint(0,W*2); y=r.randint(int(H*.9),int(H*1.8)); s=r.randint(50,130)
            for k in range(6):
                a=x+(k-2.5)*s*.9; q=s*(1-.22*abs(k-2.5))
                for o in (-W*2,0,W*2): d.ellipse([a-q+o,y-q*.62,a+q+o,y+q*.62],fill=255)
        d.rectangle([0,H*1.75,W*2,H*2],fill=255)
    return f
mt=lambda sd,b,a,j=1.0:(lambda d,im:ridge(d,b,a,sd,3,j))
layer("t0a",town(1,15,.7)); layer("t0b",town(5,9,1.25)); layer("t1a",bamboo(2,46,6)); layer("t1b",bamboo(6,20,15)); layer("t2a",pillars(3)); layer("t2b",cave(8,.8))
layer("t3a",mt(4,H*1.25,110)); layer("t3b",cave(12,.7)); layer("t4a",mt(9,H*1.05,190,1.2)); layer("t4b",pines(10,30,1.0)); layer("t5a",cave(14,1.0)); layer("t5b",pillars(15)); layer("t6a",clouds(16,16)); layer("t6b",lambda d,im:[pagoda(d,x,H*1.75,130,5) for x in (260,800,1300,1800)]+[d.rectangle([0,H*1.72,W*2,H*2],fill=255)])
# 图标：夜空、同心灯、三道身影
S=512*2; im=Image.new("RGB",(S,S)); px=np.zeros((S,S,3)); yy,xx=np.mgrid[0:S,0:S]/S
top=np.array([18,22,58]);bot=np.array([92,40,72]); px[:]=top+(bot-top)*yy[...,None]
dd=np.sqrt((xx-.5)**2+(yy-.45)**2); px+=np.exp(-(dd/.26)**2)[...,None]*np.array([235,140,50]); im=Image.fromarray(np.clip(px,0,255).astype(np.uint8)); d=ImageDraw.Draw(im)
def P(*a): return [(x*S,y*S) for x,y in a]
d.ellipse([.30*S,.20*S,.70*S,.66*S],fill=(236,84,44)); d.ellipse([.35*S,.205*S,.65*S,.655*S],fill=(250,130,58)); d.ellipse([.41*S,.21*S,.59*S,.65*S],fill=(255,190,96))
d.ellipse([.455*S,.215*S,.545*S,.645*S],fill=(255,232,170)); d.rounded_rectangle([.40*S,.155*S,.60*S,.215*S],20,fill=(150,48,34)); d.rounded_rectangle([.40*S,.645*S,.60*S,.70*S],20,fill=(150,48,34)); d.line(P((.5,.16),(.5,.0)),fill=(120,60,40),width=14)
for x in (.44,.5,.56): d.line(P((x,.70),(x,.80)),fill=(255,190,90),width=10)
for x,col,s in ((.22,(111,214,255),1.0),(.5,(255,111,125),.92),(.78,(255,197,90),1.12)):
    c=(16,14,34); y=.99; d.polygon(P((x-.13*s,1.0),(x-.07*s,.80),(x+.07*s,.80),(x+.13*s,1.0)),fill=c); d.ellipse([(x-.078*s)*S,(.665)*S,(x+.078*s)*S,(.665+.156*s)*S],fill=c); d.arc([(x-.078*s)*S,.665*S,(x+.078*s)*S,(.665+.156*s)*S],190,350,fill=col,width=12)
d.line(P((.30,.95),(.36,.62)),fill=(16,14,34),width=12); d.polygon(P((.345,.64),(.375,.64),(.372,.56)),fill=(111,214,255))
d.arc([.60*S,.72*S,.70*S,.96*S],-80,80,fill=(255,111,125),width=10); d.ellipse([.84*S,.80*S,.96*S,.93*S],fill=(150,100,40),outline=(255,197,90),width=10)
im=im.resize((512,512),Image.LANCZOS); im.save(f"{A}/icon.png",optimize=True); im.resize((192,192),Image.LANCZOS).save(f"{A}/icon192.png",optimize=True)
q=np.pad(np.asarray(im.resize((330,330),Image.LANCZOS)),((51,51),(51,51),(0,0)),mode="edge"); Image.fromarray(q).convert("RGBA").save(f"{A}/icon432.png",optimize=True)   # 自适应图标：四边延展，任何形状的遮罩都不露边

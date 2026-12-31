"""生成《雾港夜捞》的全部贴图与音效（全部程序合成，无外部素材）。用法: python3 tools/gen_assets.py"""
import numpy as np, os, wave, subprocess, sys
from PIL import Image, ImageDraw, ImageFilter
R=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','assets'); T=R+'/tex/'; S=R+'/sfx/'
rng=np.random.default_rng(7); N=128
# ---------- 贴图：灰度，运行时由主题着色 ----------
def noise(n=N,oct=5,p=.55,base=4):
    out=np.zeros((n,n)); a=1; tot=0
    for o in range(oct):
        f=min(base*2**o,n); g=rng.random((f,f)); g=np.vstack([g,g[:1]]); g=np.hstack([g,g[:,:1]])
        t=np.linspace(0,f,n,endpoint=False); i=t.astype(int); u=t-i; u=u*u*(3-2*u)
        v=(g[i][:,i]*(1-u)+g[i][:,i+1]*u)*(1-u[:,None])+(g[i+1][:,i]*(1-u)+g[i+1][:,i+1]*u)*u[:,None]
        out+=v*a; tot+=a; a*=p
    return out/tot
def save(name,a): Image.fromarray((np.clip(a,0,1)*255).astype('uint8')).save(T+name+'.png')
X,Y=np.meshgrid(np.arange(N),np.arange(N))
def planks(w,vert=False,gap=2):
    x,y=(Y,X) if vert else (X,Y)
    row=y//w; off=(row*47)%N; tone=rng.random(64)[row]*.22
    a=.62+tone+noise(base=8)*.18-.09
    grain=np.sin((x*.06+noise(base=3)*9+row*3))*.05; a=a+grain
    a[(y%w)<gap]*=.45; a[((x+off)%N)<2]*=.5
    return a
save('wood',planks(16)); save('wood_v',planks(21,True)); save('beam',planks(32,gap=5)*.8)
def bricks(w,h,g=2,var=.25,off=True):
    r=Y//h; xx=(X+(r%2)*(w//2 if off else 0))%N; c=xx//w; t=rng.random((64,64))[r,c]*var
    a=.6+t+(noise()-.5)*.35; m=((Y%h)<g)|((xx%w)<g); a[m]=.32+noise()[m]*.1; return a
save('brick',bricks(32,16)); save('stone',bricks(64,32,3,.18)); save('tile',bricks(32,32,1,.1,False)+.08)
ch=((X//32+Y//32)%2)*.35+.45; save('check',ch+(noise()-.5)*.2)
save('plaster',.68+(noise(p=.65)-.5)*.5)
m=.6+(noise(base=16)-.5)*.12+(noise(base=2)-.5)*.35; m[(X%64)<2]*=.5; m[(Y%64)<2]*=.5
for cx in (8,56,72,120):
    for cy in (8,56,72,120): m[(X-cx)**2+(Y-cy)**2<7]=.95
save('metal',m)
d=.55+.12*np.sign(np.sin(X*np.pi/16)*np.sin(Y*np.pi/16)); r=np.hypot((X%32)-16,(Y%32)-16); d+=np.where(abs(r-9)<1.6,.2,0)+(noise()-.5)*.2
save('paper',d)
ice=.75+(noise(p=.6)-.5)*.3; c=abs(noise(base=3)-.5); ice[c<.012]=1; save('ice',ice)
save('earth',.5+(noise(base=8,p=.8)-.5)*.8)
g=Image.new('L',(64,64)); px=np.hypot(*np.meshgrid(np.linspace(-1,1,64),np.linspace(-1,1,64)))
al=(np.clip(1-px,0,1)**2*255).astype('uint8'); Image.merge('RGBA',[Image.new('L',(64,64),255)]*3+[Image.fromarray(al)]).save(T+'glow.png')
# ---------- 图标：灯笼 ----------
def icon(sz,bg=True,fg=True):
    s=4; I=Image.new('RGBA',(sz*s,sz*s),(0,0,0,0)); q=sz*s; D=ImageDraw.Draw(I); u=q/108
    if bg:
        for i in range(q):
            t=i/q; D.line([(0,i),(q,i)],fill=(int(14+18*t),int(30+38*t),int(44+36*t),255))
    if fg:
        gl=Image.new('RGBA',(q,q),(0,0,0,0)); G=ImageDraw.Draw(gl); G.ellipse([24*u,22*u,84*u,82*u],fill=(255,170,60,170)); I.alpha_composite(gl.filter(ImageFilter.GaussianBlur(9*u))); D=ImageDraw.Draw(I)
        D.polygon([(36*u,90*u),(72*u,90*u),(64*u,70*u),(44*u,70*u)],fill=(38,92,96,255))
        D.ellipse([33*u,34*u,75*u,72*u],fill=(240,120,46,255)); D.ellipse([41*u,34*u,67*u,72*u],fill=(255,176,72,255)); D.ellipse([49*u,34*u,59*u,72*u],fill=(255,214,120,255))
        for x in (45,63): D.rounded_rectangle([(x-3)*u,47*u,(x+3)*u,59*u],3*u,fill=(40,20,16,255))
        for y in (32,70): D.rounded_rectangle([44*u,y*u,64*u,(y+5)*u],2*u,fill=(60,34,28,255))
        D.line([(54*u,32*u),(54*u,24*u)],fill=(60,34,28,255),width=int(2*u))
    return I.resize((sz,sz),Image.LANCZOS)
icon(192).save(R+'/icon.png'); icon(432,True,False).save(R+'/icon_bg.png'); icon(432,False,True).save(R+'/icon_fg.png')
# ---------- 音效 ----------
SR=22050
def t_(d): return np.arange(int(SR*d))/SR
def nz(d): return rng.uniform(-1,1,int(SR*d))
def lp(x,fc):
    f=np.fft.rfft(x); q=np.fft.rfftfreq(len(x),1/SR); return np.fft.irfft(f/(1+(q/fc)**4),len(x))
def hp(x,fc):
    f=np.fft.rfft(x); q=np.fft.rfftfreq(len(x),1/SR); return np.fft.irfft(f*(q/fc)**4/(1+(q/fc)**4),len(x))
def bp(x,a,b): return lp(hp(x,a),b)
def ex(d,k): return np.exp(-t_(d)*k)
def tone(f,d,k=0,ph=0):
    f=np.broadcast_to(f,(int(SR*d),)); return np.sin(2*np.pi*np.cumsum(f)/SR+ph)*np.exp(-t_(d)*k)
def sweep(a,b,d,c=1): return a+(b-a)*(t_(d)/d)**c
def pad(x,d): y=np.zeros(int(SR*d)); y[:min(len(x),len(y))]=x[:len(y)]; return y
def mix(*xs): 
    n=max(map(len,xs)); y=np.zeros(n)
    for x in xs: y[:len(x)]+=x
    return y
def at(x,s): return np.concatenate([np.zeros(int(SR*s)),x])
def rev(x,d=.8,w=.3):
    ir=nz(d)*ex(d,5/d); ir=lp(ir,3500); n=len(x)+len(ir); y=np.fft.irfft(np.fft.rfft(x,n)*np.fft.rfft(ir,n),n); y/=max(1e-6,abs(y).max()); return np.concatenate([x,np.zeros(n-len(x))])*(1-w)+y*w*abs(x).max()
def loopify(x,f=.5):
    n=int(SR*f); k=np.linspace(0,1,n); y=x[:-n].copy(); y[:n]=x[:n]*k+x[-n:]*(1-k); return y
def bell(f,d,k): return sum(tone(f*r,d,k*q)*a for r,a,q in [(1,1,1),(2.02,.6,1.4),(2.74,.45,2),(4.1,.3,3),(5.4,.2,4),(.5,.5,.7)])
def out(name,x,v=.8,ogg=False):
    x=x/max(1e-6,abs(x).max())*v; n=min(60,len(x)//4)
    if not ogg: x[-n:]*=np.linspace(1,0,n)
    w=wave.open(S+name+'.wav','wb'); w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x*32767).astype('<i2').tobytes()); w.close()
    if ogg: subprocess.run(['ffmpeg','-y','-loglevel','error','-i',S+name+'.wav','-c:a','libvorbis','-q:a','3',S+name+'.ogg'],check=True); os.remove(S+name+'.wav')
out('step_wood',mix(lp(nz(.12),500)*ex(.12,40),tone(110,.12,45)),.5); out('step_stone',bp(nz(.1),300,2500)*ex(.1,55),.45)
out('step_water',bp(nz(.3),500,3000)*ex(.3,14)*(1+.6*np.sin(t_(.3)*90)),.5)
out('jump',bp(nz(.18),200,1200)*np.sin(np.pi*t_(.18)/.18),.4); out('land',mix(lp(nz(.2),260)*ex(.2,22),tone(70,.2,20)),.7)
out('grab',mix(tone(sweep(300,900,.16),.16,8),tone(sweep(450,1350,.16),.16,12)*.4),.4); out('release',tone(sweep(800,260,.14),.14,10),.35)
out('throw',bp(nz(.3),300,2500)*np.sin(np.pi*t_(.3)/.3)**2,.6); out('swing',bp(nz(.24),500,3500)*np.sin(np.pi*t_(.24)/.24)**3,.6)
out('hit_soft',mix(lp(nz(.15),400)*ex(.15,30),tone(130,.15,30)*.6),.6); out('hit_hard',mix(lp(nz(.2),1500)*ex(.2,30),tone(180,.2,26),tone(95,.2,18)),.8)
out('hit_metal',mix(bell(520,.6,9),hp(nz(.05),2000)*ex(.05,60)),.6)
cr=mix(*[at(hp(nz(.03),1500)*ex(.03,130)*rng.uniform(.3,1),rng.uniform(0,.12)) for _ in range(9)]); out('crack',cr,.6)
out('shatter',mix(hp(nz(.5),2500)*ex(.5,13),*[at(tone(rng.uniform(1800,6000),.3,18)*rng.uniform(.2,.5),rng.uniform(0,.35)) for _ in range(22)],lp(nz(.2),600)*ex(.2,25)),.85)
out('coin',mix(tone(1760,.4,9),at(tone(2349,.5,8),.07),at(tone(3520,.4,14)*.4,.07)),.5); out('bell',rev(bell(440,1.8,2.5),1.2,.25),.7)
out('bell_big',rev(mix(bell(98,3,1.2),lp(nz(.2),500)*ex(.2,20)),2,.35),.9)
h=t_(2.2); env=np.minimum(1,h*6)*np.minimum(1,(2.2-h)*2.5); out('horn',rev(lp(sum(np.sign(tone(f,2.2))*.4 for f in (87,110,130.8)),650)*env,1.5,.3),.85)
cre=sum(tone(sweep(a,b,.7,.6)*(1+.05*np.sin(t_(.7)*70)),.7,3) for a,b in((240,520),(370,800),(610,950))); out('door',mix(cre*.5*(.5+.5*np.sign(np.sin(t_(.7)*160))),lp(nz(.12),400)*ex(.12,30)),.5)
out('click',bp(nz(.03),1500,5000)*ex(.03,120),.5); out('ui',mix(tone(660,.09,30),at(tone(880,.1,30),.03)),.35); out('deny',mix(tone(200,.12,8),at(tone(150,.18,8),.12)),.5)
out('hurt',mix(lp(nz(.25),900)*ex(.25,16),tone(sweep(330,120,.25),.25,9)),.8); out('death',rev(mix(tone(sweep(420,60,1.1,.5),1.1,2),hp(nz(1),3000)*ex(1,6)*.4,bell(180,1.1,4)*.4),1,.35),.8)
out('revive',rev(mix(*[at(tone(f,.7,5),i*.09) for i,f in enumerate((392,440,587,659,880))]),.8,.3),.6); out('heal',mix(tone(sweep(400,800,.35),.35,5),tone(sweep(600,1200,.35),.35,7)*.5),.4)
out('buy',mix(*[at(tone(f,.4,10),i*.06) for i,f in enumerate((1046,1318,1568))],hp(nz(.05),3000)*ex(.05,70)*.5),.5); out('ping',mix(tone(1174,.35,10),at(tone(1568,.4,9),.1)),.5)
out('gun',rev(mix(nz(.35)*ex(.35,18),tone(sweep(160,40,.35),.35,10)*1.3),.8,.2),.9); out('boom',rev(mix(lp(nz(1.2),700)*ex(1.2,4.5)*1.4,tone(sweep(90,28,1.2,.4),1.2,3)*1.4,nz(.1)*ex(.1,40)),1.4,.25),.98)
out('stun',mix(*[tone(f*(1+.03*np.sin(t_(.5)*60)),.5,6) for f in (900,1340,2100)]),.5); out('charge',mix(tone(sweep(200,1200,.6),.6,1),bp(nz(.6),1000,4000)*.2),.4)
v=sweep(500,1500,1.6,.3)*(1+.09*np.sin(t_(1.6)*75)); out('shriek',rev(np.tanh(mix(tone(v,1.6),tone(v*1.51,1.6)*.6,bp(nz(1.6),1500,5000)*.4)*2)*np.minimum(1,(1.6-t_(1.6))*3),1,.25),.85)
out('gong',rev(mix(bell(150,2.6,1.3),tone(153,2.6,1.2)*.7,bp(nz(.5),300,3000)*ex(.5,9)*.4),1.5,.3),.85); out('clack',mix(tone(900,.09,60),bp(nz(.05),600,3000)*ex(.05,70)),.6)
sq=mix(*[at(tone(sweep(rng.uniform(1800,2600),rng.uniform(2600,3600),.09),.09,14),i*.13) for i in range(4)]); out('rat',sq,.4)
out('rustle',hp(nz(.5),2200)*(np.abs(np.sin(t_(.5)*31))**3)*ex(.5,3),.5); fl=lp(nz(1.2),900)*(np.sin(2*np.pi*22*t_(1.2))*.5+.5)**2; out('flutter',loopify(fl,.2),.5,True)
def growl(f,d,s): 
    q=f*(1+.12*np.sin(t_(d)*s)+.05*lp(nz(d),12)*20); x=np.tanh(sum(tone(q*k,d)/k for k in (1,2,3,4,5))*2.5+lp(nz(d),700)*.8); return lp(x,1100)*np.sin(np.pi*t_(d)/d)**.6
out('growl',rev(growl(62,1.3,27),.8,.25),.75); out('roar',rev(growl(sweep(130,55,1.5),1.5,45),1.2,.3),.95); out('gurgle',mix(lp(growl(80,1.2,38),500),*[at(tone(sweep(200,rng.uniform(400,700),.08),.08,8)*.4,rng.uniform(0,1.1)) for _ in range(14)]),.7)
out('scrape',bp(nz(.6),250,1600)*(.5+.5*np.sign(np.sin(t_(.6)*120)))*np.sin(np.pi*t_(.6)/.6),.6); out('strings',mix(*[at(tone(f,.8,5)*(1+.4*np.sin(t_(.8)*50)),i*.03) for i,f in enumerate((233,247,262,277,370))]),.55)
out('jingle',mix(*[at(tone(rng.uniform(2500,5200),.25,18),i*.07) for i in range(8)]),.4); out('sting',rev(mix(*[tone(f*(1+.01*np.sin(t_(1.4)*40)),1.4,2.2) for f in (116,123,174,185,466)],lp(nz(.3),300)*ex(.3,12)*1.5),1.2,.35),.8)
pent=[0,2,4,7,9]
fx=np.zeros(int(SR*6)); 
for i,(n_,st,du) in enumerate([(7,0,1),(9,1,.5),(12,1.5,1.5),(9,3,.5),(7,3.5,.5),(4,4,2)]):
    f=440*2**(n_/12); y=tone(f*(1+.008*np.sin(t_(du)*32)),du)*np.sin(np.pi*t_(du)/du)**.5+bp(nz(du),f*.8,f*2)*.25; fx=mix(fx,at(y,st))
out('flute',rev(fx[:SR*6],.8,.3)[:SR*6],.6,True)
# 环境与音乐
def slow(d,f,lo=.3): return lo+(1-lo)*(np.sin(2*np.pi*f*t_(d))*.5+.5)
D_=20.5; out('amb_wind',loopify(lp(nz(D_),380)*slow(D_,.1)+bp(nz(D_),500,900)*slow(D_,.05,0)*.35+tone(55,D_)*.03,.5),.55,True)
dr=mix(np.zeros(int(SR*D_)),lp(nz(D_),160)*.12,*[at(rev(tone(sweep(900*q,1500*q,.05),.05,30),.9,.5)*rng.uniform(.3,1),rng.uniform(0,18.5)) for q in rng.uniform(.6,1.4,14)]); out('amb_drip',loopify(pad(dr,D_),.5),.5,True)
out('amb_sea',loopify(lp(nz(D_),900)*slow(D_,.15,.15)+lp(nz(D_),200)*.4+mix(np.zeros(int(SR*D_)),at(bell(330,3,1.6)*.05,6),at(bell(330,3,1.6)*.04,14))[:int(SR*D_)],.5),.5,True)
fc=lp(nz(D_),220)*.6+sum(tone(f,D_)*slow(D_,.1*k,.2)*.05 for k,f in ((1,58.3),(2,61.7))); fc=fc+mix(np.zeros(int(SR*D_)),*[at(bell(220*rng.choice([.5,.75,1]),1.5,5)*.12,s) for s in np.arange(1,18.5,2.5)])[:int(SR*D_)]; out('amb_gear',loopify(fc,.5),.5,True)
def pluck(f,d=1.6):
    n=int(SR/f); b=rng.uniform(-1,1,n); o=np.empty(int(SR*d)); 
    for i in range(0,len(o),n):
        k=min(n,len(o)-i); o[i:i+k]=b[:k]; b=.5*(b+np.roll(b,1))*.996
    return o
def music(name,root,bpm,bars,dens,scale=pent,low=True,seed=1):
    r=np.random.default_rng(seed); b=60/bpm; L=bars*4*b; y=np.zeros(int(SR*(L+4))); deg=5
    for i in range(bars*8):
        if r.random()<dens or i%8==0:
            deg=int(np.clip(deg+r.integers(-2,3),0,12)); f=root*2**((scale[deg%len(scale)]+12*(deg//len(scale)))/12); p=pluck(f)*r.uniform(.5,1); s=int(i*b/2*SR); y[s:s+len(p)]+=p
    if low:
        for j in range(bars):
            f=root/2*2**(scale[[0,3,4,2][j%4]%len(scale)]/12); d=4*b+.4; z=(tone(f,d)+tone(f*1.5,d)*.5+tone(f*2.003,d)*.3)*np.sin(np.pi*t_(d)/d)**.7*.35; s=int(j*4*b*SR); y[s:s+len(z)]+=z[:len(y)-s]
    n=int(SR*L); y2=rev(y,1.6,.3); w=y2[:n].copy(); tail=y2[n:2*n]; w[:len(tail)]+=tail; out(name,w,.6,True)
music('music_hub',220,84,16,.55,seed=3); music('music_menu',164.8,60,12,.42,[0,2,3,7,8],seed=9)
b=.36; L=int(SR*b*32); y=np.zeros(L+SR*2)
for i in range(32):
    s=int(i*b*SR); k=mix(tone(sweep(110,45,.3),.3,9),lp(nz(.1),500)*ex(.1,30)*.6)*(1 if i%4==0 else .55); y[s:s+len(k)]+=k
    if i%2: k=hp(nz(.06),3000)*ex(.06,60)*.25; y[s:s+len(k)]+=k
    if i%4==0: k=np.tanh(tone(55*2**([0,1,0,-2,0,1,3,1][i//4]/12),b*4,1)*3)*.4; y[s:s+len(k)]+=k
y[:SR*2]+=y[L:L+SR*2]; out('music_chase',y[:L],.7,True)
print(len(os.listdir(S)),'sounds',len(os.listdir(T)),'tex')

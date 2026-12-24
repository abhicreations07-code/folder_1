# Original tunes for ProCut, played by small software instruments. The only old melody is the birthday song ("Good Morning to All", 1893, public domain).
import numpy as np, re, subprocess, os, sys, json
from scipy.signal import lfilter, butter, fftconvolve
SR=44100; rng=np.random.default_rng(7)
SEMI=dict(zip("SrRgGmMPdDnN",range(12)))
def parse(s):
    out=[]
    for t in s.replace('|',' ').split():
        m=re.fullmatch(r"([SrRgGmMPdDnN-])(['.]*)([\d.]*)",t); n,o,d=m.groups()
        out.append((None if n=='-' else SEMI[n]+12*o.count("'")-12*o.count("."), float(d or 1)))
    return out
hz=lambda n:440*2**((n-69)/12)
def bp(x,lo,hi): return lfilter(*butter(2,[lo/(SR/2),min(hi,20000)/(SR/2)],'band'),x)
def lp(x,f): return lfilter(*butter(2,f/(SR/2)),x)
def hp(x,f): return lfilter(*butter(2,f/(SR/2),'high'),x)
class Mix:
    def __init__(s,sec): s.d=np.zeros((2,int(SR*sec))); s.w=np.zeros((2,int(SR*sec)))
    def add(s,x,t,g=1,pan=0,wet=.25):
        i=int(t*SR); 
        if i>=s.d.shape[1] or i<0: return
        x=x[:s.d.shape[1]-i]; l,r=np.cos((pan+1)*np.pi/4),np.sin((pan+1)*np.pi/4)
        for c,k in((0,l),(1,r)): s.d[c,i:i+len(x)]+=x*g*k*1.2; s.w[c,i:i+len(x)]+=x*g*k*1.2*wet
    def out(s,room=1.8,fade=2.5):
        n=int(SR*room*1.6); t=np.arange(n)/SR; o=[]
        for c in(0,1):
            ir=rng.normal(size=n)*np.exp(-t*6.9/room); ir=lp(hp(ir,250),5200); ir[:int(.012*SR)]*=.2; ir/=np.sqrt(np.sum(ir**2))
            o.append(s.d[c]+fftconvolve(s.w[c],ir)[:len(s.d[c])]*.85)
        y=np.array(o); y=np.array([hp(v,35) for v in y]); y/=np.percentile(np.abs(y),99.7)*1.12; y=np.tanh(y*.95)/np.tanh(1.05)*.92
        f=int(fade*SR); y[:,-f:]*=np.cos(np.linspace(0,np.pi/2,f))**1.5; y[:,:200]*=np.linspace(0,1,200); return y
def pluck(f,sec,bright=.5,buzz=0.,decay=.9965):
    n=int(sec*SR); N=SR/f-.5; k=int(N); fr=N-k; x=np.zeros(n); b=rng.uniform(-1,1,k+1); b=lp(b,1500+7000*bright); b-=b.mean(); p=max(2,int(k*.18)); e=b.copy(); e[p:]-=b[:-p]*.8; x[:k+1]=e
    r=decay**(f/220)*1.0; r=min(.9995,.985+.0145*r) if decay>.99 else r
    a=np.zeros(k+3); a[0]=1; a[k]-=r*.5*(1-fr); a[k+1]-=r*.5; a[k+2]-=r*.5*fr
    y=lfilter([1],a,x)
    if buzz: 
        z=y/(np.abs(y).max()+1e-9); y=y+buzz*np.abs(y).max()*hp(np.tanh(z*5+1.2)-np.tanh(1.2),900)*np.exp(-np.arange(n)/SR*1.6)
    y*=np.minimum(1,np.arange(n)/60)*np.minimum(1,np.arange(n)[::-1]/800); return y/(np.abs(y).max()+1e-9)*.8
def line(notes,beat,root,kind,glide=.07,vib=.18):
    """One breath instrument: the pitch slides from note to note as Indian players do."""
    tot=sum(d for _,d in notes)*beat+.6; n=int(tot*SR); p=np.zeros(n); a=np.zeros(n); t=0; last=None
    for v,d in notes:
        i,j=int(t*SR),int((t+d*beat)*SR); t+=d*beat
        if v is None: last=None; continue
        tgt=root+v; L=j-i; c=np.full(n-i,float(tgt))
        if last is not None: g=min(int(glide*SR*(1.6 if abs(last-tgt)>4 else 1)),max(1,L//2)); c[:g]=last+(tgt-last)*(.5-.5*np.cos(np.linspace(0,np.pi,g)))
        elif kind!='bell': g=int(.05*SR); c[:g]=tgt-.7*np.linspace(1,0,g)**2
        p[i:]=c; q=np.arange(L)/SR; dv=np.clip((q-.22)/.35,0,1); p[i:j]+=vib*dv*np.sin(2*np.pi*(5.1+.3*np.sin(t))*q)
        env=np.minimum(1,q/(.045 if last is None else .02))*(.86+.14*np.exp(-q*5)); rel=min(int(.07*SR),L//3); env[-rel:]*=np.linspace(1,.55 if d*beat>.3 else .7,rel); a[i:j]=env; tail=int(.12*SR); a[j:j+tail]=np.linspace(env[-1],0,len(a[j:j+tail])); last=tgt
    w=int(.008*SR); a=np.convolve(a,np.ones(w)/w,'same'); f=hz(p); f[p==0]=100; ph=2*np.pi*np.cumsum(f)/SR; nz=rng.normal(size=n)
    if kind=='flute':
        y=np.sin(ph)+.42*np.sin(2*ph+.3)+.16*np.sin(3*ph)+.05*np.sin(4*ph); y=y*(1+.05*np.sin(2*np.pi*4.7*np.arange(n)/SR))+bp(nz,1500,7000)*.16; return y*a*.5
    h=sum(np.sin(k*ph+k*k*.13)*(k**-.55)*(f*k<9000) for k in range(1,15))
    if kind=='shehnai': y=bp(h,900,1700)*1.1+bp(h,2300,3900)*.95+h*.18+bp(nz,2500,8000)*.03
    elif kind=='violin': y=bp(h,250,700)*.9+bp(h,900,1500)*.7+bp(h,2200,4200)*.45+h*.12
    else: y=bp(h,350,900)+bp(h,1100,2200)*.6+h*.2     # harmonium
    return np.tanh(y*.5)*a*.62
T=lambda s:np.arange(int(s*SR))/SR
def modal(fr,am,dc,s): t=T(s); return sum(a*np.sin(2*np.pi*f*t+i)*np.exp(-t*d) for i,(f,a,d) in enumerate(zip(fr,am,dc)))
def drum(k):
    if k=='na': y=modal([330,660,990,1320],[.5,1,.55,.25],[14,11,16,22],.4)+hp(rng.normal(size=int(.4*SR)),2500)*np.exp(-T(.4)*160)*.5
    elif k=='tin': y=modal([330,662,1000],[1,.6,.2],[6,8,14],.7)
    elif k=='te': t=T(.12); y=bp(rng.normal(size=len(t)),700,3200)*np.exp(-t*60)*1.6
    elif k=='ge': t=T(.7); f=78+52*np.minimum(1,t/.16)*np.exp(-t*2.2); y=np.sin(2*np.pi*np.cumsum(f)/SR)*np.exp(-t*5.5)*1.5+lp(rng.normal(size=len(t)),500)*np.exp(-t*70)*1.2
    elif k=='dhum': t=T(.6); f=62+55*np.exp(-t*28); y=np.sin(2*np.pi*np.cumsum(f)/SR)*np.exp(-t*7)*1.7+bp(rng.normal(size=len(t)),200,1400)*np.exp(-t*60)
    elif k=='tak': t=T(.3); y=modal([410,790,1230],[.7,.6,.4],[24,28,34],.3)+bp(rng.normal(size=len(t)),1200,6500)*np.exp(-t*48)*1.5
    elif k=='dap': t=T(.35); f=165+60*np.exp(-t*40); y=np.sin(2*np.pi*np.cumsum(f)/SR)*np.exp(-t*15)+bp(rng.normal(size=len(t)),350,3800)*np.exp(-t*26)*1.3
    elif k=='kick': t=T(.45); f=48+90*np.exp(-t*32); y=np.sin(2*np.pi*np.cumsum(f)/SR)*np.exp(-t*8)*1.8
    elif k=='clap': t=T(.3); e=sum((t>=d)*np.exp(-np.maximum(0,t-d)*q) for d,q in((0,160),(.011,160),(.023,26))); y=bp(rng.normal(size=len(t)),900,4200)*e*1.3
    elif k=='man': y=modal([3150,4890,6270,8120],[.8,.6,.5,.3],[7,9,12,15],.6)*.5
    elif k=='shk': t=T(.13); y=hp(rng.normal(size=len(t)),6000)*np.minimum(1,t/.02)*np.exp(-t*32)*.6
    elif k=='gun': t=T(.25); y=bp(rng.normal(size=len(t)),4500,9500)*np.exp(-t*20)*(.5+.5*np.sin(2*np.pi*43*t))*.9
    elif k=='gong': y=modal([196,392.8,523,664,880,1310,1720],[.8,1,.5,.6,.45,.3,.2],[.7,.8,1.1,1.4,1.7,2.4,3.2],5)
    return y/np.abs(y).max()*.8
D={k:drum(k) for k in 'na tin te ge dhum tak dap kick clap man shk gun gong'.split()}
def beatbox(m,pats,beat,t0,bars,per,sw=0,hum=.006):
    for name,(pat,g,pan,wet) in pats.items():
        for b in range(bars):
            for i,c in enumerate(pat.replace(' ','')):
                if c=='.': continue
                t=t0+(b*len(pat.replace(' ',''))+i)*beat/per+(sw*beat/per if i%2 else 0)+rng.normal()*hum
                m.add(D[name],max(0,t),g*(1.0 if c=='X' else .62)*rng.uniform(.9,1.05),pan,wet)
def chords(m,seq,beat,root,t0,g,kind='pad'):
    t=t0
    for c,d in seq:
        L=d*beat
        for i,s in enumerate(c):
            n=int((L+.5)*SR); q=np.arange(n)/SR; f=hz(root+s)
            y=sum(((q*f*(1+e))%1)*2-1 for e in(-.0035,.0011,.0043)); y=lp(y,900 if kind=='pad' else 1700)*np.minimum(1,q/.35)*np.minimum(1,q[::-1]/.5)
            m.add(y,t,g*.17,(-.6,.0,.6,.3)[i%4],.5)
        q=T(L+.05); f=hz(root+c[0]-12); f=f if f>50 else f*2; m.add((np.sin(2*np.pi*f*q)+.3*np.sin(4*np.pi*f*q))*np.minimum(1,q/.01)*np.exp(-q*1.1)*np.minimum(1,q[::-1]/.04),t,g*.42,0,.05)
        t+=L
def tanpura(m,root,sec,g=.2):
    k=0
    for t in np.arange(0,sec,.72): m.add(pluck(hz(root+[-5,0,0,-12][k%4]),4.2,.55,.55),t,g*(.9 if k%4 else .75),[-.4,.25,-.15,.35][k%4],.35); k+=1
def plucks(m,notes,beat,root,t0,g,pan=.2,bright=.6,buzz=.5,orn=True):
    t=t0
    for v,d in notes:
        if v is not None:
            L=min(3.2,d*beat+1.2)
            if orn and d>=1.5 and rng.random()<.6: m.add(pluck(hz(root+v+2),.5,bright,buzz),t-.085,g*.45,pan,.3)
            m.add(pluck(hz(root+v),L,bright,buzz),t,g,pan,.3)
            m.add(pluck(hz(root+v-12),L,.3,.1),t,g*.35,pan,.3)
        t+=d*beat
def bells(m,notes,beat,root,t0,g,pan=0):
    t=t0
    for v,d in notes:
        if v is not None: f=hz(root+v); m.add(modal([f,2.01*f,3.0*f,5.4*f],[1,.35,.18,.12],[3.2,4.5,7,12],1.8),t,g*.55,pan,.4)
        t+=d*beat
def L(m,notes,beat,root,t0,g,kind,pan=0,wet=.35,**k): m.add(line(notes,beat,root,kind,**k),t0,g,pan,wet)
blen=lambda n:sum(d for _,d in n)
R={}
def track(id,name,cat):
    def w(f): R[id]=(name,cat,f); return f
    return w
@track('pandaga','Pandaga','Festival')
def _():
    b=60/132; m=Mix(48); A=parse("S1 R1 G1 P1 D1 P1 G2 | S'1 D1 P1 G1 R1 G1 P2 | D1 S'1 R'1 S'1 D1 P1 G2 | P1 G1 R1 G1 R1 S1 S2"); B=parse("S'2 S'1 R'1 G'2 R'1 S'1 | D1 S'1 D1 P1 G1 P1 D2 | S'2 R'1 S'1 D2 P1 G1 | R1 G1 P1 D1 S'1 - S'2")
    bar=8*b; pat=dict(dhum=("X..x..X.X..x..X.",1.0,-.1,.15),tak=("..X.xx.x..X.xxXx",.6,.25,.2),clap=("....X.......X...",.45,0,.3),man=("X...x...X...x...",.16,.5,.3),shk=("x.x.x.x.x.x.x.x.",.18,-.5,.1))
    beatbox(m,pat,b,0,11,4); s=2*b*4
    for i,(q,k) in enumerate([(A,'shehnai'),(A,'shehnai'),(B,'shehnai'),(A,'shehnai')]):
        t=s+i*32*b/2*1.0; L(m,q,b/2,62,t,.62,k,-.1)
        if i: plucks(m,q,b/2,62,t,.35,.45)
    C=[((0,4,7),4),((9,12,16),4),((5,9,12),4),((7,11,14),4)]
    chords(m,C*6,b,50,s,.55); return m,b,s+64*b+2
@track('deepavali','Deepavali','Festival')
def _():
    b=60/112; m=Mix(46); A=parse("G1 P1 N1 S'1 N1 P1 G2 | R1 G1 P1 N1 P2 G2 | S'1 N1 P1 G1 P1 G1 R2 | G1 R1 S1 N.1 S4"); B=parse("P1 N1 S'1 R'1 S'2 N1 P1 | G1 P1 N1 S'1 P4 | R'1 S'1 N1 P1 N1 P1 G1 R1 | G1 P1 R1 G1 S4")
    s=4*b; tanpura(m,50,44,.13); beatbox(m,dict(ge=("X..x..X.x.X...x.",.8,-.2,.15),na=("X.x.X.xxX.x.X.x.",.5,.2,.2),te=("..x...x...x..xx.",.35,.35,.2),man=("X.......X.......",.2,.5,.4),gun=("....x.......x...",.2,-.5,.2)),b,s,9,4)
    for i,q in enumerate([A,A,B,A]):
        t=s+i*16*b; plucks(m,q,b/2,62,t,.6,.1)
        if i>=1: bells(m,q,b/2,74,t,.22,-.4)
        if i>=2: L(m,q,b/2,62,t,.32,'flute',-.3)
    chords(m,[((0,4,7),4),((7,11,14),4),((4,7,11),4),((0,4,7),4)]*4,b,50,s,.4); m.add(D['gong'],0,.35,0,.5); return m,b,s+64*b+2.5
@track('birthday','Birthday song','Birthday')
def _():
    b=60/126; m=Mix(44)
    H=[(-5,1.5),(-5,.5),(-3,2),(-5,2),(0,2),(-1,4),(-5,1.5),(-5,.5),(-3,2),(-5,2),(2,2),(0,4),(-5,1.5),(-5,.5),(7,2),(4,2),(0,2),(-1,2),(-3,4),(5,1.5),(5,.5),(4,2),(0,2),(2,2),(0,4)]
    C=[((0,4,7),3),((7,11,14),3),((7,11,14),3),((0,4,7),3),((0,4,7),3),((5,9,12),3),((0,4,7),1.5),((7,11,14),1.5),((0,4,7),3)]
    s=3*b; beatbox(m,dict(dhum=("X.....x.....",.8,-.1,.1),tak=("....X...X.x.",.5,.2,.2),clap=("....X...X...",.4,0,.3),shk=("x.x.x.x.x.x.",.2,-.4,.1),man=("X...........",.2,.5,.3)),b,0,28,4)
    for r in range(3):
        t=s+r*24*b-b; bells(m,H,b/2,72,t,.5,-.2)
        if r!=0: L(m,H,b/2,72,t,.42,'flute',.25)
        if r!=1: plucks(m,H,b/2,60,t,.35,.4,buzz=.25,orn=False)
        chords(m,C,b,48,t+b,.55)
    return m,b,s+72*b+1.5
@track('party','Birthday party','Birthday')
def _():
    b=60/128; m=Mix(46); A=parse("S1 S1 G1 G1 P1 P1 G2 | D1 D1 S'1 D1 P4 | m1 m1 D1 D1 S'1 D1 P2 | G1 P1 R1 G1 S4"); B=parse("S'1 - S'1 R'1 S'1 D1 P2 | D1 - D1 S'1 D1 P1 G2 | P1 - P1 D1 P1 m1 G2 | R1 G1 m1 P1 S'2 -2")
    s=8*b; beatbox(m,dict(kick=("X...X...X...X...",.9,0,.05),clap=("....X.......X...",.6,0,.25),dhum=("..x..xX...x..xXx",.45,-.3,.15),tak=("x.xxx.xxx.xxx.xx",.28,.35,.15),shk=("..x...x...x...x.",.35,.4,.05)),b,0,11,4)
    C=[((0,4,7),4),((9,12,16),4),((5,9,12),4),((7,11,14),4)]; chords(m,C*6,b,48,0,.6,'br')
    for i,q in enumerate([A,A,B,A]):
        t=s+i*16*b; bells(m,q,b/2,72,t,.42,-.25); L(m,q,b/2,72,t,.4 if i else .0,'violin',.2)
        if i==2: L(m,q,b/2,60,t,.4,'shehnai',-.2)
    return m,b,s+64*b+1.5
@track('prema','Prema','Love')
def _():
    b=60/72; m=Mix(62); A=parse("G3 R1 S2 N.2 | D.2 N.2 S4 | G2 m1 P1 D3 P1 | m2 G2 R4"); B=parse("P2 D1 N1 S'4 | N1 D1 P2 D2 P2 | m2 P1 m1 G2 R2 | N.2 R2 S4")
    s=4*b; C=[((0,4,7),4),((9,12,16),4),((5,9,12),4),((7,11,14),4)]; chords(m,C*5,b,50,0,.75)
    beatbox(m,dict(ge=("X.....x.X...x...",.6,-.15,.2),na=("....X.x.....X.xx",.32,.2,.25),shk=("x.x.x.x.x.x.x.x.",.1,-.5,.1)),b,s+16*b,8,4)
    for i,q in enumerate([A,B,A,B]): L(m,q,b/2,74 if i<2 else 74,s+i*16*b,.62,'flute',-.1,.5,glide=.11,vib=.25)
    arp=parse("S1 P1 S'1 P1 G'1 P1 S'1 P1"); t=0
    for k,(c,d) in enumerate(C*4):
        for i in range(8): m.add(pluck(hz(62+[c[0],c[2],c[0]+12,c[1]+12][[0,1,2,3,2,1,2,1][i]]),2.2,.35,.12),s+k*4*b+i*b/2,.26,.4,.4)
    return m,b,s+64*b+3
@track('manasu','Manasu','Love')
def _():
    b=60/84; m=Mix(56); A=parse("S1 g1 m1 P2 m1 g2 | R1 g1 R1 S1 N.2 S2 | P1 d1 P1 m1 g2 m2 | g1 R1 S1 N.1 S4"); B=parse("P1 d1 N1 S'3 N1 d1 | P2 m1 P1 d2 P2 | m1 P1 m1 g1 R2 g1 m1 | R2 N.2 S4")
    s=4*b; C=[((0,3,7),4),((8,12,15),4),((5,8,12),4),((7,11,14),4)]; tanpura(m,49,52,.1); chords(m,C*4,b,49,s,.7)
    beatbox(m,dict(ge=("X..x....X.x.....",.6,-.15,.2),na=("....X..x....X.x.",.36,.2,.25)),b,s+16*b,9,4)
    for i,q in enumerate([A,A,B,A]):
        t=s+i*16*b; plucks(m,q,b/2,61,t,.62,.05,.5,.35)
        if i>=1: L(m,q,b/2,61,t,.4,'violin',-.35,.5,glide=.1,vib=.22)
    return m,b,s+64*b+3
@track('gudi','Gudi gantalu','Devotional')
def _():
    b=60/76; m=Mix(60); A=parse("S2 R1 G1 P2 G2 | R1 G1 R1 S1 D.2 S2 | G2 P1 D1 S'3 D1 | P1 G1 R1 G1 S4"); B=parse("P2 D1 S'1 R'2 S'2 | D1 S'1 D1 P1 G4 | P1 D1 P1 G1 R2 G2 | R1 S1 D.1 R1 S4")
    s=6*b; tanpura(m,50,58,.2)
    for t in np.arange(0,56,8*b): m.add(D['gong'],t,.42,rng.uniform(-.4,.4),.6)
    beatbox(m,dict(man=("X...x...",.22,.45,.4),ge=("X.....x.",.45,-.2,.25),na=("..x.X..x",.26,.2,.25)),b,s+16*b,18,2)
    for i,q in enumerate([A,B,A,B]): L(m,q,b/2,74,s+i*16*b,.6,'flute',0,.6,glide=.12,vib=.22); 
    for i,q in enumerate([A,B]): plucks(m,q,b/2,62,s+(i+2)*16*b,.34,.4)
    chords(m,[((0,7,12),8),((0,4,7),8)]*4,b,50,s,.45); return m,b,s+64*b+3.5
@track('udayam','Udayam','Devotional')
def _():
    b=60/88; m=Mix(56); A=parse("S1 R1 G1 M1 P2 D1 P1 | M1 G1 R2 G2 S2 | N.1 R1 G1 M1 D2 N1 D1 | P1 M1 G1 R1 S4"); B=parse("G1 M1 D1 N1 S'2 N1 D1 | N1 D1 P1 M1 P4 | G1 M1 P1 D1 P1 M1 G2 | R1 G1 N.1 R1 S4")
    s=4*b; tanpura(m,48,54,.2); beatbox(m,dict(ge=("X...x.X...x.X...",.55,-.2,.2),na=("..X.x.x.X.x.x.xx",.34,.2,.25),man=("X.......x.......",.2,.5,.4)),b,s+16*b,9,4)
    for i,q in enumerate([A,A,B,A]): plucks(m,q,b/2,60,s+i*16*b,.68,.05,.55,.45); 
    L(m,B,b/2,72,s+32*b,.36,'flute',-.35,.5); chords(m,[((0,4,7),8),((2,6,9),4),((0,4,7),4)]*4,b,48,s,.35); return m,b,s+64*b+3
@track('pelli','Pelli sannai','Wedding')
def _():
    b=60/104; m=Mix(50); A=parse("S1 R1 G1 m1 P2 P2 | D1 P1 m1 G1 m1 P1 D2 | S'2 N1 D1 P1 D1 P1 m1 | G1 m1 G1 R1 S4"); B=parse("S'1 R'1 G'1 R'1 S'2 N1 S'1 | D1 N1 S'1 N1 D1 P1 D2 | P1 D1 P1 m1 G1 m1 P2 | m1 G1 R1 N.1 S4")
    s=4*b; tanpura(m,51,48,.14); beatbox(m,dict(dhum=("X..xX..xX.x.X.xx",.75,-.2,.15),tak=("x.xx.xx.xXx.xxXx",.45,.25,.18),man=("X...X...X...X...",.24,.5,.35)),b,0,10,4)
    for i,q in enumerate([A,A,B,A]):
        t=s+i*16*b; L(m,q,b/2,63,t,.7,'shehnai',-.12,.35,glide=.08)
        if i>1: L(m,[(None if v is None else v-12,d) for v,d in q],b/2,63,t+.02,.25,'shehnai',.35,.35)
    return m,b,s+64*b+2.5
@track('muhurtham','Muhurtham','Wedding')
def _():
    b=60/132; m=Mix(48); A=parse("S'1 S'1 R'1 S'1 N1 D1 P2 | m1 P1 D1 N1 S'4 | G'1 R'1 S'1 N1 S'1 N1 D1 P1 | m1 G1 R1 G1 S4"); B=parse("P1 D1 N1 S'1 R'2 G'1 R'1 | S'1 N1 D1 N1 S'4 | D1 N1 S'1 D1 P1 m1 G1 m1 | P1 m1 G1 R1 S4")
    s=4*b; tanpura(m,50,46,.12); beatbox(m,dict(dhum=("X.xX.xX.X.xX.xXx",.95,-.15,.15),tak=("xxXxxXxxXxxXxXXX",.55,.2,.18),man=("X.x.X.x.X.x.X.x.",.26,.5,.35)),b,0,11,4)
    for i,q in enumerate([A,A,B,A]):
        t=s+i*16*b; L(m,q,b/2,62,t,.66,'shehnai',-.18,.35,glide=.06)
        if i%2: L(m,q,b/2,62,t+.018,.45,'shehnai',.3,.35,glide=.075)
    m.add(D['gong'],0,.4,0,.5); return m,b,s+64*b+2
@track('kalyanam','Veena kalyanam','Wedding')
def _():
    b=60/92; m=Mix(56); A=parse("S1 G1 R1 G1 m1 P1 m1 G1 | R1 G1 m1 G1 R2 S2 | P1 m1 P1 D1 N1 S'1 N1 D1 | P1 m1 G1 R1 S4"); B=parse("S'2 N1 S'1 R'1 S'1 N1 D1 | P1 D1 N1 D1 P4 | G1 m1 P1 D1 P1 m1 G1 R1 | G1 R1 N.1 R1 S4")
    s=4*b; tanpura(m,48,54,.2); beatbox(m,dict(ge=("X..x..X.X..xX.x.",.7,-.2,.2),na=("..xX.xx.X.xX.xXx",.42,.2,.22),man=("X.......X.......",.24,.5,.4)),b,s,9,4)
    for i,q in enumerate([A,A,B,A]):
        t=s+i*16*b; plucks(m,q,b/2,60,t,.68,.1,.5,.45)
        if i>1: L(m,q,b/2,72,t,.34,'flute',-.35,.5)
    chords(m,[((0,4,7),4),((7,11,14),4),((5,9,12),4),((0,4,7),4)]*4,b,48,s,.4); return m,b,s+64*b+3
@track('talambralu','Talambralu','Wedding')
def _():
    b=60/96; m=Mix(54); A=parse("G2 P1 D1 S'2 D1 P1 | G1 P1 D1 P1 G2 R2 | S1 R1 G1 P1 D2 S'1 D1 | P1 G1 R1 G1 S4"); B=parse("S'2 R'1 G'1 R'2 S'1 D1 | P1 D1 S'1 D1 P4 | G1 P1 D1 S'1 R'1 S'1 D1 P1 | G1 R1 G1 P1 S'4")
    s=4*b; C=[((0,4,7),4),((9,12,16),4),((5,9,12),4),((7,11,14),4)]; chords(m,C*5,b,50,0,.8); beatbox(m,dict(ge=("X..x..X...x.X...",.6,-.15,.2),na=("..x.X.x...x.X.xx",.36,.2,.25),man=("X...x...X...x...",.16,.5,.4),shk=("x.x.x.x.x.x.x.x.",.12,-.5,.1)),b,s,9,4)
    for i,q in enumerate([A,A,B,A]):
        t=s+i*16*b; L(m,q,b/2,74 if i!=2 else 62,t,.55,'flute' if i!=2 else 'violin',-.12,.45,glide=.09)
        if i: L(m,[(None if v is None else v-12,d) for v,d in q],b/2,74,t,.3,'violin',.35,.5)
    for k,(c,d) in enumerate(C*4):
        for i in range(8): bells(m,[(c[[0,1,2,1,0,2,1,2][i]]+(12 if i%4==3 else 0),1)],b/2,74,s+k*4*b+i*b/2,.17,.45)
    return m,b,s+64*b+3
@track('sangeet','Sangeet','Wedding')
def _():
    b=60/122; m=Mix(48); A=parse("S1 S1 R1 G1 P2 G1 R1 | G1 P1 D1 P1 G2 R2 | S1 R1 G1 P1 D1 S'1 D1 P1 | G1 R1 G1 R1 S4"); B=parse("P1 P1 D1 S'1 R'2 S'1 D1 | S'1 R'1 S'1 D1 P4 | D1 S'1 D1 P1 G1 P1 G1 R1 | S1 G1 R1 G1 S4")
    s=8*b; beatbox(m,dict(kick=("X...X...X...X...",.75,0,.05),dhum=("X..xX.x.X..xX.xx",.7,-.2,.12),tak=("..Xx..Xx..Xx..XX",.5,.25,.18),clap=("....X.......X...",.55,0,.28),gun=("x.x.x.x.x.x.x.x.",.24,-.5,.1)),b,0,11,4)
    chords(m,[((0,4,7),4),((5,9,12),4),((9,12,16),4),((7,11,14),4)]*6,b,50,0,.5,'br')
    for i,q in enumerate([A,A,B,A]):
        t=s+i*16*b; L(m,q,b/2,62,t,.6,'shehnai' if i%2 else 'harm',-.1,.3,glide=.05); plucks(m,q,b/2,74,t,.3,.4,.8,.3,False)
    return m,b,s+64*b+1.5
@track('santosham','Santosham','Happy')
def _():
    b=60/118; m=Mix(48); A=parse("P1 S'1 S'1 D1 P2 G1 P1 | D1 P1 G1 R1 G4 | P1 S'1 S'1 R'1 S'2 D1 P1 | G1 P1 R1 G1 S4"); B=parse("G1 G1 P1 G1 D2 P2 | S'1 D1 P1 D1 G4 | R1 R1 G1 R1 P2 G2 | D1 P1 G1 R1 S4")
    s=8*b; beatbox(m,dict(kick=("X.....X.X.......",.7,0,.05),dhum=("...x..X....x..Xx",.45,-.25,.15),tak=("....X..x....X.x.",.5,.25,.2),clap=("....X.......X...",.4,0,.25),shk=("x.x.x.x.x.x.x.x.",.24,-.45,.08)),b,0,11,4)
    C=[((0,4,7),4),((7,11,14),4),((9,12,16),4),((5,9,12),4)]; chords(m,C*6,b,48,0,.45)
    for k in range(18*2):
        c=C[(k//2)%4][0]
        for i in range(4): m.add(pluck(hz(60+c[[0,2,1,2][i]]),.9,.6,.1),k*2*b+i*b/2,.3,-.4,.2)
    for i,q in enumerate([A,A,B,A]):
        t=s+i*16*b; L(m,q,b/2,72,t,.55,'flute',.05,.3); 
        if i>1: bells(m,q,b/2,72,t,.28,.4)
    return m,b,s+64*b+1.5
@track('gnapakam','Gnapakam','Emotional')
def _():
    b=60/62; m=Mix(66); A=parse("S2 g2 R2 S1 n.1 | S4 -1 g1 m1 P1 | d3 P1 m2 g2 | R4 S4"); B=parse("P2 n2 d2 P2 | m1 P1 m1 g1 R4 | g2 m1 g1 R2 n.2 | R2 g1 R1 S4")
    s=4*b; C=[((0,3,7),4),((8,12,15),4),((3,7,10),4),((10,14,17),4)]; chords(m,C*5,b,49,0,.95)
    for i,q in enumerate([A,B,A]): L(m,q,b/2,61 if i!=1 else 73,s+i*16*b,.7,'violin' if i!=1 else 'flute',-.1,.6,glide=.13,vib=.27)
    for k,(c,d) in enumerate(C*4):
        for i in range(4): m.add(pluck(hz(61+c[[0,1,2,1][i]]),2.6,.3,.05),s+k*4*b+i*b,.3,.35,.5)
    return m,b,s+48*b+4
@track('palle','Palle pata','Folk')
def _():
    b=60/126; m=Mix(46); A=parse("S1 R1 m1 P1 n1 P1 m2 | P1 m1 R1 m1 R1 S1 S2 | S1 R1 m1 P1 S'1 n1 P2 | m1 P1 m1 R1 S4"); B=parse("S'1 S'1 n1 S'1 R'1 S'1 n2 | P1 n1 P1 m1 P4 | n1 P1 m1 R1 m1 P1 m2 | R1 m1 R1 n.1 S4")
    s=8*b; beatbox(m,dict(dap=("X.xX.xX.X.xX.xxx",.8,-.1,.15),dhum=("X.....X.X.....X.",.6,.1,.1),tak=("..x..x..x..x..xx",.3,.4,.15),gun=("x.x.x.x.x.x.x.x.",.25,-.5,.12),clap=("........X.......",.35,0,.3)),b,0,11,4)
    for i,q in enumerate([A,A,B,A]): 
        t=s+i*16*b; L(m,q,b/2,74,t,.6,'flute',-.05,.3,glide=.05)
        if i%2: L(m,q,b/2,62,t,.3,'harm',.35,.25)
    chords(m,[((0,7,12),8)]*9,b,50,0,.35); return m,b,s+64*b+1.5
if __name__=='__main__':
    O='assets/music/'; os.makedirs(O,exist_ok=True); rows=[]
    for id,(name,cat,f) in R.items():
        if len(sys.argv)>1 and id not in sys.argv[1:]: continue
        m,b,end=f(); n=int(end*SR); m.d=m.d[:,:n]; m.w=m.w[:,:n]; y=m.out(2.6 if cat in('Love','Devotional','Emotional') else 1.5)
        (y.T*32767).astype('<i2').tofile('/tmp/m.raw')
        subprocess.run(['ffmpeg','-hide_banner','-loglevel','error','-y','-f','s16le','-ar','44100','-ac','2','-i','/tmp/m.raw','-af','loudnorm=I=-15:TP=-1.2:LRA=9','-ar','44100','-c:a','aac','-b:a','128k','-movflags','+faststart',O+id+'.m4a'],check=True)
        rows.append((id,name,cat,int(y.shape[1]/SR*1000),b)); print(id,round(y.shape[1]/SR,1),'peak',round(float(np.abs(y).max()),2),os.path.getsize(O+id+'.m4a')//1024,'KB')
    if len(sys.argv)<2:
        open('lib/tunes.dart','w').write("// Made by tools/make_music.py: original tunes, free to use in any video.\n\nclass Tune {\n  final String id, name, group;\n  final int ms;\n  const Tune(this.id, this.name, this.group, this.ms);\n}\n\nconst tunes = <Tune>[\n"+''.join(f"  Tune('{a}', '{b}', '{c}', {d}),\n" for a,b,c,d,_ in rows)+"];\n")

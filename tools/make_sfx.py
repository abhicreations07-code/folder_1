# Original sound effects, made with noise and sine waves.
import numpy as np, subprocess, os, sys
sys.path.insert(0,'tools')
from make_music import *
def sweep(x,f0,f1,q=1.4,blocks=220):
    n=len(x); o=np.zeros(n+4096); st=n//blocks; w=np.hanning(2*st)
    for i in range(blocks-1):
        t=i/(blocks-1); f=f0*(f1/f0)**t; s=x[i*st:i*st+2*st]; s=bp(s,f/q,f*q)*w[:len(s)]; o[i*st:i*st+len(s)]+=s
    return o[:n]
N=lambda s:rng.normal(size=int(s*SR))
def st(x,pan=0): l,r=np.cos((pan+1)*np.pi/4),np.sin((pan+1)*np.pi/4); return np.stack([x*l,x*r])*1.3
def move(x): t=np.linspace(-.85,.85,len(x)); return np.stack([x*np.cos((t+1)*np.pi/4),x*np.sin((t+1)*np.pi/4)])*1.3
def whoosh(d,f0,f1,pk=.55):
    q=T(d)/d; e=np.where(q<pk,(q/pk)**2.2,((1-q)/(1-pk))**1.6); return move(sweep(N(d),f0,f1)*e*3+lp(N(d),180)*e*1.2)
def boom(d=2.6,f=42):
    t=T(d); return st(np.sin(2*np.pi*np.cumsum(f+70*np.exp(-t*16))/SR)*np.exp(-t*2.1)*1.4+lp(N(d),700)*np.exp(-t*9)*2.2+bp(N(d),900,5000)*np.exp(-t*45)*.8)
def riser(d=2.2):
    t=T(d); q=t/d; f=180*2**(q*2.6); y=sweep(N(d),350,7000)*q**2.4*2.4+sum(np.sin(2*np.pi*np.cumsum(f*k*(1+.004*j))/SR) for j,k in((-1,1),(1,1),(0,1.5)))*.16*q**1.7; return st(y*np.minimum(1,(d-t)/.03))
def sparkle(d=1.8):
    y=np.zeros((2,int(d*SR)))
    for i in range(22):
        t0=.02+i*.045+rng.uniform(0,.02); f=hz(84+[0,4,7,11,12,16,19][int(rng.integers(0,7))]+12*(rng.random()<.35)); s=modal([f,2.76*f],[1,.25],[7,12],.9)*(.35+.4*rng.random())*np.exp(-i*.05); i0=int(t0*SR); s=st(s,rng.uniform(-.8,.8))[:,:y.shape[1]-i0]; y[:,i0:i0+s.shape[1]]+=s
    return y
def shutter():
    y=np.zeros(int(.4*SR))
    for t0,g in((0,1),(.075,.75),(.10,.5)): n=int(.05*SR); s=bp(rng.normal(size=n),1800,8500)*np.exp(-np.arange(n)/SR*130)*g; i=int(t0*SR); y[i:i+n]+=s*2
    return st(y)
def pop(): t=T(.18); return st(np.sin(2*np.pi*np.cumsum(420+900*t/.18)/SR)*np.exp(-t*26))
def glitch():
    y=np.zeros(int(.55*SR)); t=0
    while t<.5: n=int(rng.uniform(.012,.06)*SR); k=int(rng.integers(3)); q=np.arange(n)/SR; s=[np.sign(np.sin(2*np.pi*rng.uniform(150,2400)*q))*.4,rng.normal(size=n)*.5,np.zeros(n)][k]; i=int(t*SR); s=s[:len(y)-i]; y[i:i+len(s)]=s; t+=n/SR
    return st(np.round(y*7)/7)
def page(): d=.55; t=T(d); e=np.exp(-((t-.12)/.05)**2)+.8*np.exp(-((t-.3)/.09)**2); return move(bp(N(d),1300,7500)*e*(.6+.4*np.sin(2*np.pi*38*t+3*np.sin(20*t)))*1.8)
def bellhit(): return st(modal([196,392.8,523,664,880,1310,1720],[.8,1,.5,.6,.45,.3,.2],[.9,1,1.3,1.6,2,2.6,3.4],3.6))
def shimmer(): d=1.5; t=T(d); q=t/d; return move(hp(N(d),5000)*np.sin(np.pi*q)**1.5*(.6+.4*np.sin(2*np.pi*17*t))*.8)+sparkle(1.5)*.7
S=[('whoosh1','Whoosh',lambda:whoosh(.75,260,2600)),('whoosh2','Fast whoosh',lambda:whoosh(.45,500,5200,.5)),('whoosh3','Deep whoosh',lambda:whoosh(1.1,120,1100,.6)),('boom','Cinematic boom',boom),('riser','Riser',riser),('hit','Impact',lambda:np.concatenate([whoosh(.5,300,3800,.92),np.zeros((2,1))],1)),
('sparkle','Sparkle',sparkle),('shimmer','Shimmer',shimmer),('shutter','Camera',shutter),('pop','Pop',pop),('glitch','Glitch',glitch),('page','Page turn',page),('bell','Temple bell',bellhit)]
rows=[];O='assets/sfx/';os.makedirs(O,exist_ok=True)
for id,name,f in S:
    y=f()
    if id=='hit': b=boom(1.8,50); k=int(.46*SR); z=np.zeros((2,k+b.shape[1])); z[:,:y.shape[1]]+=y[:,:z.shape[1]]; z[:,k:]+=b*1.2; y=z
    n=int(SR*1.0); t=np.arange(n)/SR; ir=lp(rng.normal(size=n)*np.exp(-t*7),5000); ir/=np.sqrt((ir**2).sum()); y=np.pad(y,((0,0),(0,int(.35*SR)))); y=np.array([v+fftconvolve(v,ir)[:len(v)]*.28 for v in y]); y=y/np.abs(y).max()*.86; y[:,-800:]*=np.linspace(1,0,800)
    (y.T*32767).astype('<i2').tofile('/tmp/x.raw'); subprocess.run(['ffmpeg','-hide_banner','-loglevel','error','-y','-f','s16le','-ar','44100','-ac','2','-i','/tmp/x.raw','-c:a','aac','-b:a','112k',O+id+'.m4a'],check=True); rows.append((id,name,int(y.shape[1]/SR*1000)))
open('lib/sfx.dart','w').write("// Made by tools/make_sfx.py\nimport 'tunes.dart';\n\nconst sfx = <Tune>[\n"+''.join(f"  Tune('{a}', '{b}', 'Sound effects', {c}),\n" for a,b,c in rows)+"];\n")

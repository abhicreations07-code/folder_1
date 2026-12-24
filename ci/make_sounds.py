"""Nature and cinema sounds, all computed here: nothing is a recording, so nothing has to be licensed. Writes app/a/sfx/*.m4a and prints the list."""
import numpy as np,subprocess,json,sys
from scipy.signal import butter,sosfilt,fftconvolve
R=48000;rng=np.random.default_rng(7)
T=lambda s:np.arange(int(round(s*R)))/R
def noise(s,ch=2):return rng.standard_normal((ch,int(round(s*R))))
def filt(x,kind,f,o=2):return sosfilt(butter(o,np.array(f)/(R/2),kind,output='sos'),x)
def brown(s,ch=2):x=filt(np.cumsum(noise(s,ch)*.02,1),'high',18);return x/np.abs(x).max()
def slow(s,rate,lo=0,hi=1,ch=1):  # smooth random curve
    n=int(s*rate)+4;p=rng.random((ch,n));t=np.arange(int(round(s*R)))/R*rate;i=t.astype(int);f=t-i;f=f*f*(3-2*f);return lo+(hi-lo)*(p[:,i]*(1-f)+p[:,i+1]*f)
def hall(x,sec=2.5,wet=.35,dark=4500):
    n=int(sec*R);ir=rng.standard_normal((2,n))*np.exp(-np.arange(n)/R*6.9/sec);ir=filt(ir,'low',dark);ir/=np.sqrt((ir**2).sum(1,keepdims=True));w=np.stack([fftconvolve(x[c],ir[c])[:x.shape[1]] for c in(0,1)]);return x*(1-wet)+w*wet
def env(n,a,d,p=1):t=np.arange(n)/R;return np.minimum(1,t/max(a,1e-4))*np.exp(-np.maximum(0,t-a)/d)**p
def fit(x,pk=.9,fi=.005,fo=.4):
    x=x-x.mean(1,keepdims=True);x=np.tanh(x/np.abs(x).max()*1.25);x=x/np.abs(x).max()*pk;n=x.shape[1];a,b=int(fi*R),int(fo*R)
    if a:x[:,:a]*=np.linspace(0,1,a)
    if b:x[:,-b:]*=np.linspace(1,0,b)**1.5
    return x
def thunder(s,near=1.,seed=0):
    n=int(s*R);t=np.arange(n)/R;x=np.zeros((2,n))
    if near>.3:  # the crack: many short tears
        for k in range(int(26*near)):
            at=int((.02+rng.random()**2*.55)*R);m=int((.02+.09*rng.random())*R)
            if at+m<n:x[:,at:at+m]+=filt(noise(m/R),'band',[500+900*rng.random(),5200])[:,:m]*np.exp(-np.arange(m)/m*4)*(.5+.8*rng.random())*near
    r=filt(brown(s),'low',150+130*near);roll=np.zeros(n)
    for k in range(11):at=.05+s*.62*rng.random()**1.5;roll+=np.where(t>at,np.minimum(1,(t-at)/.09)*np.exp(-(t-at)/(.35+.7*rng.random())),0)*(.5+rng.random())
    x=x*.55+r*roll*1.7*np.exp(-t/(s*.45));return hall(x,3.2,.40,2600)
def rain(s,heavy=.5):
    x=filt(noise(s),'high',900)*.13*(1+heavy)+filt(noise(s),'band',[250,1400])*.10*heavy;n=x.shape[1]
    d=np.zeros((2,n))
    for k in range(int(s*(130+420*heavy))):
        at=rng.integers(0,n-900);m=rng.integers(120,700);f=1400+5200*rng.random();p=rng.random();g=np.sin(2*np.pi*f*np.arange(m)/R)*np.exp(-np.arange(m)/m*6)*.16*rng.random();d[0,at:at+m]+=g*p;d[1,at:at+m]+=g*(1-p)
    return (x+d)*(slow(s,.7,.85,1.1))
def wind(s,low=250,high=900):
    x=np.zeros((2,int(s*R)));g=noise(s)
    for c in(0,1):
        a=slow(s,.55,0,1)[0]
        for i,f in enumerate(np.geomspace(low,high,5)):x[c]+=filt(g[c],'band',[f*.86,f*1.16])*np.clip(1-abs(a*4-i),0,1)
    return x*slow(s,.4,.45,1.1)+filt(g,'low',180)*.35
def tone(f,s):return np.sin(2*np.pi*np.cumsum(np.broadcast_to(f,(int(round(s*R)),)))/R)
S={}
S['thunder1']=('Thunder close','Storm and nature',fit(thunder(6.5,1.)))
S['thunder2']=('Thunder rolling','Storm and nature',fit(thunder(8,.35),fo=1.5))
S['thunder3']=('Thunder far away','Storm and nature',fit(thunder(7,.0),.6,.3,1.5))
S['rain']=('Rain','Storm and nature',fit(rain(12,.25),.8,.6,.8));S['rain2']=('Heavy rain','Storm and nature',fit(rain(12,1.),.85,.6,.8))
S['wind']=('Wind','Storm and nature',fit(wind(12),.6,.8,1.));S['wind2']=('Storm wind','Storm and nature',fit(wind(12,300,1500)+brown(12)*.25,.75,.8,1.))
st=rain(12,.9)*.75+wind(12,260,1200)*.55
for at,ne in((2.45,1.),(6.95,.45),(10.45,.8)):
    q=thunder(5,ne);q=q/np.abs(q).max()*(2.1 if ne>.5 else 1.5);a=int(at*R);m=min(q.shape[1],st.shape[1]-a);st[:,a:a+m]+=q[:,:m]*np.linspace(1,.6,m)
S['storm']=('Storm','Storm and nature',fit(st,.92,.4,.5))
x=np.zeros((2,12*R))+filt(brown(12),'low',400)*.35
for k in range(430):
    at=rng.integers(0,12*R-3000);m=rng.integers(60,1500);x[:,at:at+m]+=filt(noise(m/R),'high',1200)[:,:m]*np.exp(-np.arange(m)/m*7)*rng.random()**3*1.3*np.array([[rng.random()],[rng.random()]])
S['fire']=('Fire','Storm and nature',fit(x,.7,.4,.6))
w=noise(12);b=slow(12,.28,0,1)[0]**2;S['sea']=('Sea waves','Storm and nature',fit(filt(w,'low',900)*(.25+b)+filt(w,'high',1800)*b*.35,.85,.8,1.))
x=filt(noise(12),'high',3000)*.01
for ph,f in((0,4300),(.37,4650),(.7,3900)):t=T(12);x=x+tone(f,12)*(np.sin(2*np.pi*28*t)>0)*(((t+ph)%1.05)<.42)*.05*np.array([[1-ph],[.3+ph]])
S['night']=('Night insects','Storm and nature',fit(filt(x,'low',9000),.35,.5,.6))
C='Cinema'
def boom(s,f0=70,f1=28,d=1.1):t=T(s);f=f1+(f0-f1)*np.exp(-t*7);x=tone(f,s)*np.exp(-t/d);return np.stack([x,x])
b=boom(4);c=filt(noise(4),'low',2200)*np.exp(-T(4)/.10)*.6;S['drum']=('Cinema drum',C,fit(hall(b+c,3,.35)))
x=np.zeros((2,5*R))
for i,at in enumerate((0,.42,.84,1.26)):q=boom(3.,95,42,.35)+filt(noise(3.),'low',2600)*np.exp(-T(3.)/.05)*.5;a=int(at*R);m=min(q.shape[1],5*R-a);x[:,a:a+m]+=q[:,:m]*(1+.18*i)
S['drums4']=('Four drums',C,fit(hall(x,2.6,.33)))
t=T(4.5);x=sum(np.sign(np.sin(2*np.pi*55*k*(1+dt)*t))*a for k,a in((1,1),(1.5,.5),(2,.55),(.5,.9)) for dt in(-.004,.0,.005));cut=np.minimum(1,t/.12)*np.exp(-t/1.5);x=np.stack([x,np.roll(x,200)]);lo=filt(x,'low',300);hi=filt(x,'low',1900);S['braam']=('Trailer horn',C,fit(hall((lo+(hi-lo)*np.exp(-t/.8))*cut,3,.35)))
s=noise(5.5);d=brown(5.5);t=T(5.5);x=s*np.exp(-t/.07)*1.1+filt(s,'low',1200)*np.exp(-t/.7)+filt(d,'low',160)*np.exp(-t/1.5)*3;S['blast']=('Explosion',C,fit(hall(x,3,.3),fo=1.2))
x=np.zeros((2,6*R))
for k in range(6):
    for dt,a in((0,1),(.26,.7)):q=boom(.5,62,40,.075)*a;i=int((k*1.0+dt)*R);m=min(q.shape[1],6*R-i);x[:,i:i+m]+=q[:,:m]
S['heart']=('Heartbeat',C,fit(filt(x,'low',240),.9))
x=np.zeros((2,8*R))
for k in range(8):m=1100;q=(filt(noise(.03),'band',[2200,5200])[:,:m]*np.exp(-np.arange(m)/110));x[:,k*R:k*R+m]+=q*(1 if k%2==0 else .72)
S['clock']=('Clock',C,fit(hall(x,.7,.15,7000),.5))
t=T(9);x=sum(tone(f*(1+.004*np.sin(2*np.pi*.13*t+i)),9)*a for i,(f,a) in enumerate(((41,1),(43.6,.7),(61.7,.5),(82.6,.3),(87.1,.25))));S['dark']=('Dark tension',C,fit(hall(np.stack([x,np.roll(x,900)])*slow(9,.5,.6,1)+filt(noise(9),'band',[700,1100])*.05*slow(9,.7),4,.4,1800),.7,1.5,2.))
t=T(3.2);x=filt(noise(3.2),'band',[300,7000])*(t/3.2)**4+np.stack([tone(200+900*(t/3.2)**2,3.2)]*2)*(t/3.2)**5*.3;x[:,-int(.02*R):]*=np.linspace(1,0,int(.02*R));S['swell']=('Swell before a cut',C,fit(x,.85,.01,.0))
t=T(3.5);x=tone(130*np.exp(-t*1.25)+22,3.5)*np.exp(-t/1.6);S['subdrop']=('Deep drop',C,fit(np.stack([x,x]),.95,.004,.6))
x=np.zeros((2,int(3.5*R)))
for i in range(26):f=1100*2**(rng.integers(0,24)/12);a=int(i*.055*R);m=int(1.1*R);q=np.sin(2*np.pi*f*np.arange(m)/R)*np.exp(-np.arange(m)/R/.28)*.3;m=min(m,x.shape[1]-a);p=rng.random();x[:,a:a+m]+=q[:m]*np.array([[p],[1-p]])
S['magic']=('Magic',C,fit(hall(x,2.8,.4,9000),.6,.002,.8))
t=T(1.1);x=filt(noise(1.1),'band',[1800,9000])*np.exp(-((t-.16)/.07)**2)+np.stack([tone(3100+500*np.exp(-t*20),1.1)+.6*tone(4720,1.1)]*2)*np.where(t>.16,np.exp(-(t-.16)/.22),0)*.30;S['sword']=('Sword',C,fit(hall(x,1.2,.2,9000),.7,.002,.2))
# ---- real recordings, every one CC0 (free for every use), from the list of the ESC-50 collection; folder in sys.argv[1]. Instruments: FluidR3 GM, folder in sys.argv[2].
import glob,soundfile as sf
from scipy.signal import resample_poly,stft,istft
def rec(id,clean=.7):
    x,sr=sf.read(glob.glob(f'{sys.argv[1]}/{id}-*.wav')[0]);x=x if x.ndim==1 else x.mean(1);on=np.nonzero(np.abs(x)>2e-4)[0];x=x[on[0]:on[-1]+1];x=resample_poly(x,160,147)
    if clean:  # take the steady hiss away
        f,t,Z=stft(x,R,nperseg=2048);m=np.abs(Z);n=np.percentile(m,12,1,keepdims=True)*1.6;g=np.clip(1-clean*(n/np.maximum(m,1e-9))**1.2,1-clean,1);x=istft(Z*g,R,nperseg=2048)[1]
    return x/np.abs(x).max()
def wide(x,amt=.5):  # one microphone becomes two sides
    y=np.stack([x,x]).astype(float);d=[int(.011*R),int(.017*R)];y[0,d[0]:]+=amt*filt(x,'high',300)[:-d[0]];y[1,d[1]:]+=amt*filt(x,'high',300)[:-d[1]];return y
def pitch(x,semi):r=2**(semi/12);return np.interp(np.arange(0,len(x)-1,r),np.arange(len(x)),x)
def join(l,s,over=.7):  # pieces after one another, softly joined, repeated until s seconds are full
    o=int(over*R);n=int(s*R);y=np.zeros(n+20*R);p=0;i=0
    while p<n:
        q=l[i%len(l)].copy();q=q/np.sqrt((q**2).mean())*.12;q[:o]*=np.sin(np.linspace(0,np.pi/2,o));q[-o:]*=np.cos(np.linspace(0,np.pi/2,o));y[p:p+len(q)]+=q;p+=len(q)-o;i+=1
    return y[:n]
def pad(x,s):n=int(s*R);y=np.zeros((2,n));m=min(n,x.shape[1]);y[:,:m]=x[:,:m];return y
def punch(x,k=2.):x=x/np.abs(x).max();return np.tanh(x*k)/np.tanh(k)
def crack(id,s,sub=1.):  # a real thunder, deeper and longer than the microphone heard it
    x=rec(id,.5);w=wide(x);e=np.convolve(np.abs(x),np.ones(2400)/2400,'same');at=max(0,int(np.argmax(e>e.max()*.6))-int(.12*R));w=w[:,at:];w[:,:400]*=np.linspace(0,1,400);y=pad(punch(w,2.2),s)
    y*=np.minimum(1,np.exp(-(np.arange(y.shape[1])/R-s*.45)/(s*.18)));y+=pad(boom(min(4,s),62,24,1.3),s)*.8*sub;r=filt(brown(s),'low',110);r=r/np.abs(r).max()*np.exp(-T(s)/(s*.35))*np.minimum(1,T(s)/.25);return hall(y+r*.7*sub,3.6,.36,3000)
N='Storm and nature';P='People'
S['thunder1']=('Thunder close',N,fit(crack('5-156999-A',6.5),.97,.004,1.2));S['thunder2']=('Thunder rolling',N,fit(crack('4-156993-A',8),.95,.01,1.8));S['thunder3']=('Thunder far away',N,fit(filt(crack('4-161519-A',7,.5),'low',900),.75,.2,1.6))
r1=wide(join([rec('1-21189-A',0),rec('1-54958-A',0)],12));r2=wide(join([rec('1-54958-A',0),rec('1-63871-A',0)],12))+rain(12,1.)*.35
S['rain']=('Rain',N,fit(r1,.7,.5,.8));S['rain2']=('Heavy rain',N,fit(r2,.85,.5,.8))
S['wind']=('Wind',N,fit(wide(join([rec('5-179496-A',0),rec('5-179496-B',0)],12)),.75,.7,1.));S['wind2']=('Storm wind',N,fit(wide(join([rec('5-117773-A',0)],12))+wind(12,300,1500)*.18,.9,.7,1.))
st=r2/np.abs(r2).max()*.42+wind(12,260,1200)*.10
for at,id,g,q in((2.35,'5-156999-A',1.,6.5),(6.95,'4-156993-A',.6,5.),(10.25,'4-161519-A',.8,1.75)):
    y=crack(id,q,g);y=y/np.abs(y).max()*g;a=int(at*R);m=min(y.shape[1],st.shape[1]-a);st[:,a:a+m]+=y[:,:m]
S['storm']=('Storm',N,fit(st,.95,.3,.5))
S['sea']=('Sea waves',N,fit(wide(join([rec('4-182613-A',0),rec('4-182613-B',0)],12)),.85,.7,1.));S['fire']=('Fire',N,fit(wide(join([rec('4-164661-A',0),rec('5-213802-A',0)],12))+filt(brown(12),'low',200)*.05,.8,.4,.8))
S['night']=('Night insects',N,fit(wide(join([rec('5-210540-A',.4)],12)),.45,.6,.8));S['birds']=('Birds',N,fit(hall(wide(join([rec('2-122616-A'),rec('4-187769-B')],11)),1.6,.2,8000),.6,.4,.8))
S['rooster']=('Rooster',N,fit(hall(wide(rec('3-116135-A')),1.4,.15),.8,.02,.4));S['cow']=('Cow',N,fit(hall(wide(rec('1-202111-A')),1.4,.15),.8,.05,.5));S['train']=('Train',N,fit(wide(join([rec('4-165606-A',0),rec('4-165845-B',0)],9))+filt(brown(9),'low',120)*.05,.9,.4,1.))
S['bells']=('Church bells',N,fit(hall(wide(rec('4-150364-A',.3)),3,.3),.85,.03,1.));S['fworks']=('Fireworks',N,fit(hall(wide(join([rec('2-117615-'+c,.4) for c in 'ABCDE'],12,.4))*1.,2.4,.22),.95,.1,1.))
kid=rec('4-164243-A');S['kid']=('Child laughing',P,fit(hall(wide(kid,.3),1.1,.10,8000),.9,.01,.15));S['kid2']=('Small child laughing',P,fit(hall(wide(pitch(kid,3.5),.3),1.1,.10,9000),.9,.01,.15))
L=[rec(i) for i in('1-33658-A','1-73123-A','3-118487-A','4-181599-A','5-244526-A','5-263775-B')];y=np.zeros((2,int(5.5*R)))
for i,q in enumerate(L+[pitch(q,s) for q,s in zip(L[:4],(1.5,-2,-1,2))]):a=int(.12*i*R);m=min(len(q),y.shape[1]-a);p=.2+.6*rng.random();y[:,a:a+m]+=q[:m]*np.array([[p],[1-p]])
S['laughs']=('People laughing',P,fit(hall(y,1.3,.18,7000),.9,.03,.7));S['evil']=('Villain laugh',P,fit(hall(wide(punch(pitch(rec('4-167571-A'),-3),1.6)),3.2,.38,3500),.95,.01,.6))
S['cry']=('Baby crying',P,fit(hall(wide(rec('3-152007-D'),.3),1.,.10,8000),.85,.03,.3));S['claps']=('Clapping',P,fit(wide(join([rec('3-181278-A',.3)],8,.9)),.9,.15,1.2))
c1,c2=rec('5-221567-A',.2),rec('5-221568-A',.2);S['cheer']=('Crowd cheering',P,fit(hall(wide(join([c1,c2],8,.9)),1.6,.2,7000),.95,.12,1.4))
y=np.zeros((2,int(9*R)))
for i in range(9):q=join([pitch([c1,c2][i%2],-1.5+.45*i)],9,.9);q=np.roll(q,int(rng.random()*2*R));p=.15+.7*rng.random();y+=q*np.array([[p],[1-p]])
S['stadium']=('Stadium roar',P,fit(hall(y*np.minimum(1,.25+T(9)/2.),3.4,.42,5000),.97,.2,1.8))
# many throats: a buzzing source through the shapes of the vowels
def shout(f0,vow,s,sharp=1.):
    n=int(s*R);t=np.arange(n)/R;f=f0*(1+.10*np.minimum(1,t/.12)-.22*np.maximum(0,t-s*.55)/s)*(1+.006*np.cumsum(rng.standard_normal(n))/np.sqrt(np.arange(1,n+1)));ph=np.cumsum(f)/R;x=((ph%1)<.32)*1.-.32+rng.standard_normal(n)*.10;y=np.zeros(n);k=np.clip(t/(s*.5),0,1)
    for(a,b,bw,g)in vow:
        for z,w in((a,1-k),(b,k)):y+=filt(x,'band',[max(80,z-bw),z+bw],1)*w*g
    return y*np.minimum(1,t/.02)*np.minimum(1,(s-t)/(s*.35))
HEY=((620,430,90,1.),(1750,2150,140,.7),(2550,2800,200,.5),(3500,3600,300,.25));OY=((560,380,90,1.),(950,2000,130,.7),(2500,2700,200,.35),(3400,3500,300,.2))
def crowd(v,s,n=42):
    y=np.zeros((2,int((s+.25)*R)))
    for i in range(n):q=shout((105+85*rng.random())*(1.75 if i%4==3 else 1),v,s*(.85+.3*rng.random()));a=int(abs(rng.normal(0,.022))*R);m=min(len(q),y.shape[1]-a);p=rng.random();y[:,a:a+m]+=q[:m]*np.array([[p],[1-p]])
    return y/np.abs(y).max()
S['hey']=('Crowd: Hey!',P,fit(pad(hall(pad(punch(crowd(HEY,.42)),2.2)+pad(boom(2,85,45,.18),2.2)*.35,1.7,.28,5000),2.2),.97,.003,.6))
y=np.zeros((2,int(5*R)))
for i in range(4):q=punch(crowd(HEY if i%2==0 else OY,.36));a=int((.05+i*.96)*R);y[:,a:a+q.shape[1]]+=q;b=boom(1.2,95,48,.16)*.7;y[:,a:a+b.shape[1]]+=b
S['heys']=('Crowd: Hey Hoy Hey',P,fit(hall(y,1.7,.26,5000),.97,.003,.6))
# whistles
def whistle(f,amp,breath=.10):
    n=len(f);p=np.cumsum(f)/R*2*np.pi;x=np.sin(p)+.05*np.sin(2*p)+.02*np.sin(3*p);b=filt(rng.standard_normal(n),'band',[1100,5200])*breath;return (x*(1+.05*filt(rng.standard_normal(n),'low',30)*6)+b)*amp
def curve(pts,s):t=T(s);k=np.array(pts);return np.exp(np.interp(t,k[:,0],np.log(k[:,1])))
def amp(pts,s):k=np.array(pts);return np.interp(T(s),k[:,0],k[:,1])
def loudw(pts,am,s):
    f=curve(pts,s)*(1+.004*np.sin(2*np.pi*31*T(s)));x=whistle(f,amp(am,s),.16)+.7*whistle(f*1.012,amp(am,s),.1);return punch(x,1.9)
V=loudw([(0,1500),(.10,2350),(.55,2500),(.72,3150),(1.25,3250),(1.5,1900)],[(0,0),(.04,1),(.56,1),(.60,.55),(.66,1),(1.3,1),(1.5,0)],1.55);S['whistle']=('Loud whistle',P,fit(pad(hall(pad(wide(V,.3),3),2.4,.25,9000),3),.92,.002,.9))
y=np.zeros((2,int(6.*R)))
for i in range(15):s=.45+.8*rng.random();b=1900+1100*rng.random();q=loudw([(0,b*.72),(.08,b),(s*.6,b*1.06),(s,b*(.72 if i%2 else 1.25))],[(0,0),(.04,1),(s*.8,1),(s,0)],s);a=int((.05+rng.random()*4.2)*R);p=rng.random();y[:,a:a+len(q)]+=q*(.35+.65*rng.random())*np.array([[p],[1-p]])
S['whistles']=('Theatre whistles',P,fit(hall(y+pad(S['cheer'][2]*.55,6),2.2,.3,8000),.95,.05,1.))
notes=[(74,.42),(76,.21),(77,.63),(81,.42),(79,.42),(77,.21),(76,.63),(74,.42),(72,.42),(74,1.5)];s=sum(d for _,d in notes)+.3;f=np.zeros(int(round(s*R)));am=np.zeros(len(f));a=0
for m,d in notes:n=int(d*R);f[a:a+n]=m+12;am[a:a+n]=np.minimum(1,np.minimum(np.arange(n)/900,np.arange(n)[::-1]/2600))*.9+.1;a+=n
f[a:]=f[a-1];am[a:]=0;k=np.hanning(2600);k/=k.sum();f=np.convolve(np.pad(f,1300,'edge'),k,'same')[1300:-1300];t=T(s);f=440*2**((f-69)/12)*(1+.008*np.sin(2*np.pi*5.4*t)*np.minimum(1,t));S['whistle2']=('Whistling a tune',P,fit(pad(hall(pad(wide(whistle(f,am,.14),.2),s+1),1.9,.2,8000),s+1),.7,.01,.8))
# chorus out of the recorded choir
def note(inst,m):
    n=['C','Db','D','Eb','E','F','Gb','G','Ab','A','Bb','B'][m%12]+str(m//12-1);p=subprocess.run(['ffmpeg','-v','error','-i',f'{sys.argv[2]}/{inst}-mp3/{n}.mp3','-ac','2','-ar','48000','-f','f32le','-'],capture_output=True).stdout;return np.frombuffer(p,'f4').reshape(-1,2).T.astype(float)
def choir(ch,s,swell=.5):
    y=np.zeros((2,int(s*R)))
    for m in ch:
        for inst,g in(('choir_aahs',1.),('voice_oohs',.4)):
            q=note(inst,m);w=int(.45*R);body=q[:,int(.3*R):int(1.9*R)];p=0;z=np.zeros((2,int(s*R)+3*R));first=q[:,:int(1.9*R)].copy();first[:,-w:]*=np.cos(np.linspace(0,np.pi/2,w));z[:,:first.shape[1]]+=first;p=first.shape[1]-w;b=body.copy();b[:,:w]*=np.sin(np.linspace(0,np.pi/2,w));b[:,-w:]*=np.cos(np.linspace(0,np.pi/2,w))
            while p<int(s*R):z[:,p:p+b.shape[1]]+=b;p+=b.shape[1]-w
            y+=z[:,:y.shape[1]]*g
    return y*amp([(0,.15),(swell,1),(s-1.2,.9),(s,0)],s)
S['chorus']=('Chorus Aa',P,fit(hall(choir((50,57,62,65,69,74),6,.8),3.6,.36,6000),.92,.05,1.2));y=np.concatenate([choir((50,57,62,65,69),2.6,.4),choir((46,58,62,65,70),2.6,.4),choir((48,55,64,67,72),2.6,.4),choir((50,57,66,69,74,78),4.4,.5)],1)
S['chorus2']=('Chorus rising',P,fit(hall(y+pad(boom(3,60,30,1),12.2)*1.5,3.6,.38,6000),.95,.05,1.6));S['chorus3']=('Children chorus',P,fit(hall(choir((74,78,81,86),5.5,.6),2.8,.3,9000),.85,.05,1.2))
# impacts
b=pad(boom(5,90,24,1.5),5)*1.6;h=pad(crack('5-156999-A',5,0),5);h=filt(h,'high',90)/np.abs(h).max();S['impact']=('Cinema impact',C,fit(hall(punch(b+h*.8+filt(noise(5),'low',3000)*np.exp(-T(5)/.05)*.7,1.6),3.8,.36,3800),.98,.002,1.4))
m=sum(np.sin(2*np.pi*f*T(5)*(1+.0004*i))*np.exp(-T(5)/d) for i,(f,d) in enumerate(((183,1.6),(311,1.4),(467,1.1),(743,.9),(1130,.6),(1789,.4),(2650,.25))));S['metal']=('Metal impact',C,fit(hall(np.stack([m,np.roll(m,170)])*.35+b*.9+filt(noise(5),'high',1500)*np.exp(-T(5)/.03)*.6,4,.42,6000),.97,.002,1.4))
z=S['impact'][2];rv=z[:,:int(2.4*R)][:,::-1]*np.linspace(0,1,int(2.4*R))**2.2;S['revhit']=('Pull back and impact',C,fit(np.concatenate([rv*.8,z],1),.98,.01,1.4))
sw=S['swell'][2];S['risehit']=('Rise and impact',C,fit(np.concatenate([sw*.8,z],1),.98,.01,1.4))
t=T(6);x=filt(brown(6),'low',140);x=x/np.abs(x).max()*np.exp(-((t-1.2)/1.1)**2)+np.stack([tone(np.exp(np.interp(t,[0,1.2,6],np.log([34,58,24]))),6)]*2)*np.exp(-((t-1.4)/1.5)**2);S['slowmo']=('Slow motion boom',C,fit(hall(x,3.6,.3,1800),.97,.05,1.4))
out=[]
for k,(n,g,x) in S.items():
    ms=round(x.shape[1]/R*1000);p=subprocess.Popen(['ffmpeg','-y','-v','error','-f','f32le','-ar','48000','-ac','2','-i','-','-c:a','aac','-b:a','144k',f'app/a/sfx/{k}.m4a'],stdin=subprocess.PIPE);p.communicate(x.T.astype('f4').tobytes());out.append({'id':k,'name':n,'group':g,'ms':ms-20})
json.dump(out,open('/tmp/sfx.json','w'));print(len(out),[o['name'] for o in out])

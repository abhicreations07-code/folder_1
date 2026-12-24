"""Background music in the manner of Indian films, 90 seconds each. The tunes are composed here by rule, from ragas and rhythms; the instruments are single notes of FluidR3 GM (Frank Wen, CC BY 3.0 / MIT), the tabla, dhol and cymbals are computed.
python3 make_bgm.py <FluidR3 folder> <out folder> [part of n, n]"""
import numpy as np,subprocess,sys,json,os,re
from functools import lru_cache
from scipy.signal import butter,sosfilt,fftconvolve
R=44100;LEN=90
def filt(x,k,f,o=2):return sosfilt(butter(o,np.array(f)/(R/2),k,output='sos'),x)
NN=['C','Db','D','Eb','E','F','Gb','G','Ab','A','Bb','B']
SUS={'shanai','flute','pan_flute','recorder','violin','cello','contrabass','string_ensemble_1','string_ensemble_2','tremolo_strings','french_horn','trombone','choir_aahs','voice_oohs','oboe','pad_2_warm'}
@lru_cache(None)
def smp(inst,m):
    p=subprocess.run(['ffmpeg','-v','error','-i',f'{sys.argv[1]}/{inst}-mp3/{NN[m%12]}{m//12-1}.mp3','-ac','1','-ar',str(R),'-f','f32le','-'],capture_output=True).stdout;x=np.frombuffer(p,'f4').astype(float).copy()
    on=np.nonzero(np.abs(x)>.004*np.abs(x).max())[0];x=x[on[0]:]
    if inst in SUS:  # the held part goes round, so that long notes stay alive
        w=int(.35*R);a=int(.35*R);b=min(len(x),int(1.75*R));f=x[:b].copy();f[-w:]*=np.cos(np.linspace(0,np.pi/2,w));body=x[a:b].copy();body[:w]*=np.sin(np.linspace(0,np.pi/2,w));body[-w:]*=np.cos(np.linspace(0,np.pi/2,w));n=int(8.5*R);y=np.zeros(n+len(body));y[:len(f)]=f;p=len(f)-w
        while p<n:y[p:p+len(body)]+=body;p+=len(body)-w
        x=y[:n];r=np.sqrt((x[:int(1.4*R)]**2).mean())
    else:r=np.sqrt((x[:int(.4*R)]**2).mean())*1.3
    return x/r*.1
def tone(inst,m,sec,vel=1.,frm=None,vib=0.,rel=.12,att=.004,grace=None):
    lo,hi=(24,100);k=int(np.clip(round(m),lo,hi));x=smp(inst,k);n=int((sec+rel)*R);t=np.arange(n)/R;semi=np.full(n,m-k,float)
    if frm is not None and abs(frm-m)<8:semi+=(frm-m)*np.exp(-t/.030)
    if grace:semi+=grace*(1/(1+np.exp((t-.075)/.010)))
    if vib:semi+=vib*np.sin(2*np.pi*5.3*t)*np.clip((t-.22)/.35,0,1)
    if np.any(semi):pos=np.cumsum(2**(semi/12));y=np.interp(pos,np.arange(len(x)),x,right=0)
    else:y=np.zeros(n);q=min(n,len(x));y[:q]=x[:q]
    e=np.minimum(1,t/att)*np.clip((sec+rel-t)/rel,0,1);return y*e*vel
rs=np.random.default_rng(3)
def modes(f,rat,am,dec,s):t=np.arange(int(s*R))/R;return sum(a*np.sin(2*np.pi*f*r*t)*np.exp(-t/d) for r,a,d in zip(rat,am,dec))
def nz(s,k,f,d):t=np.arange(int(s*R))/R;return filt(rs.standard_normal(len(t)),k,f)*np.exp(-t/d)
def low(s,f0,f1,g,d):t=np.arange(int(s*R))/R;return np.sin(2*np.pi*np.cumsum(f1+(f0-f1)*np.exp(-t/g))/R)*np.exp(-t/d)
def mix(*l):n=max(map(len,l));y=np.zeros(n);[y.__setitem__(slice(0,len(q)),y[:len(q)]+q) for q in l];return y
@lru_cache(None)
def kit(tonic):
    f=440*2**((tonic+12-69)/12)
    while f<250:f*=2
    while f>420:f/=2
    K={'na':mix(modes(f,(1,2,3,4.02,5.05),(.35,1,.5,.25,.12),(.10,.22,.14,.08,.05),.7)*.5,nz(.1,'high',2500,.006)*.5),'tin':mix(modes(f,(1,2,3,4),(.9,.6,.15,.08),(.28,.2,.1,.06),.8)*.55,nz(.1,'high',2500,.004)*.25),'tu':modes(f*.98,(1,2),(1,.2),(.35,.12),.9)*.6,
     'ge':mix(low(.8,68,98,.16,.30),nz(.08,'low',900,.012)*.5),'ke':nz(.12,'band',(300,2500),.018)*.8,'te':nz(.1,'band',(900,5000),.012)*.6}
    K['dha']=mix(K['ge'],K['na']*.8);K['dhi']=mix(K['ge']*.9,K['tin']*.9)
    K['D']=mix(low(.7,105,72,.05,.20)*1.3,nz(.1,'low',1500,.014)*.9);K['k']=mix(modes(390,(1,1.62,2.4),(1,.6,.4),(.05,.04,.03),.25)*.5,nz(.12,'band',(1200,6000),.022)*.9)
    K['B']=mix(low(1.8,82,44,.10,.62)*1.5,nz(.25,'low',1200,.035)*1.2);K['b']=mix(low(1.0,120,74,.07,.30),nz(.1,'low',1800,.018)*.6)
    K['mj']=modes(2850,(1,1.52,2.31,2.9),(1,.8,.5,.3),(.55,.42,.25,.15),1.3)*.22;K['mc']=mix(modes(2850,(1,1.52,2.31),(1,.8,.5),(.05,.04,.03),.2)*.25,nz(.1,'high',5000,.01)*.2)
    K['gh']=np.concatenate([np.zeros(1)]+[nz(.035,'high',6000,.010)*.4*rs.uniform(.5,1) for _ in range(4)]);K['sh']=nz(.12,'high',6500,.028)*.32;K['cl']=mix(*[np.concatenate([np.zeros(int(d*R)),nz(.18,'band',(900,3800),.022)]) for d in(0,.009,.017,.024)])*.8
    c=rs.standard_normal(int(4*R));t=np.arange(len(c))/R;K['cy']=filt(c,'high',3500)*np.exp(-t/1.1)*.45;K['tk']=mix(modes(160,(1,1.5,2.1),(1,.4,.2),(.10,.07,.05),.4),nz(.08,'low',2500,.012)*.7);K['hb']=mix(low(.5,60,42,.05,.10)*1.4,np.concatenate([np.zeros(int(.26*R)),low(.5,58,40,.05,.09)]))
    return K
def pat(s):  # "0dha 2ge ..." -> list
    return[(float(a),b) for a,b in re.findall(r'([\d.]+)([A-Za-z]+)',s)]
P16={'keherwa':['0dha 2ge 4na 6tin 8na 10ke 12dhi 14na','0dha 2ge 3te 4na 6tin 7te 8na 10ke 11te 12dhi 13ge 14na'],'keherwa2':['0dha 3na 4ge 6na 8tin 10na 12ge 14dhi 15te','0dha 3na 4ge 6na 7te 8tin 9te 10na 12ge 13ge 14dhi 15te'],
 'bhangra':['0D 0k 3k 4k 6D 7k 8D 10k 11k 12k 14D 15k','0D 0k 2k 3k 4k 6D 7k 8D 9k 10k 11k 12k 13k 14D 15k'],'dappu':['0D 0k 3k 4D 6k 8D 8k 10k 11k 12D 14k','0D 0k 2k 3k 4D 6k 7k 8D 8k 10k 11k 12D 13k 14k 15k'],
 'thavil':['0D 1k 2k 3D 4k 6D 7k 8D 9k 10k 11D 12k 13k 14D 15k','0D 0.67k 1.33k 2k 3D 4k 5k 6D 7k 8D 8.67k 9.33k 10k 11D 12k 13k 14D 15k'],'epic':['0B 6b 8b 12B 14b','0B 3b 6b 8B 10b 11b 12B 14b 15b'],'epic2':['0B 4tk 6tk 8b 10tk 12B 15tk','0B 2tk 4tk 6tk 7tk 8B 10tk 12B 13tk 14b 15b'],
 'soft':['0dhi 6tin 8na 14ge','0dhi 4te 6tin 8na 10te 14ge'],'pulse':['0hb','0hb 8tk 14tk'],'bhajan':['0dhi 3na 4dhi 6na 8tin 11na 12dhi 14na','0dhi 2te 3na 4dhi 6na 8tin 10te 11na 12dhi 14na 15te']}
P12={'dadra':['0dha 2dhi 4na 6dha 8tu 10na','0dha 1te 2dhi 4na 5te 6dha 7te 8tu 10na 11te'],'folk6':['0D 0k 3k 4k 6D 8k 9k 10k','0D 0k 2k 3k 4k 6D 6k 7k 8k 9k 10k 11k']}
S={'major':(0,2,4,5,7,9,11),'mohana':(0,2,4,7,9),'hamsa':(0,2,4,7,11),'kalyani':(0,2,4,6,7,9,11),'kham':(0,2,4,5,7,9,10),'minor':(0,2,3,5,7,8,10),'kafi':(0,2,3,5,7,9,10),'shiva':(0,2,3,7,9),'hindolam':(0,3,5,8,10),'bhairavi':(0,1,3,5,7,8,10),'mayamala':(0,1,4,5,7,8,11),'madhya':(0,2,5,7,10),'kirwani':(0,2,3,5,7,8,11),'abheri':(0,3,5,7,10)}
M,m_=(0,4,7),(0,3,7)
CH={'maj':[[(0,M),(7,M),(9,m_),(5,M)],[(0,M),(5,M),(7,M),(0,M)],[(9,m_),(5,M),(0,M),(7,M)],[(0,M),(9,m_),(5,M),(7,M)]],'min':[[(0,m_),(8,M),(3,M),(10,M)],[(0,m_),(5,m_),(8,M),(10,M)],[(0,m_),(10,M),(8,M),(10,M)],[(0,m_),(3,M),(10,M),(5,m_)]],'dor':[[(0,m_),(10,M),(5,M),(0,m_)],[(0,m_),(5,M),(10,M),(0,m_)]],'mix':[[(0,M),(10,M),(5,M),(0,M)]],'lyd':[[(0,M),(2,M),(9,m_),(7,M)],[(0,M),(2,M),(0,M),(7,M)]],'maya':[[(0,M),(1,M),(0,M),(5,m_)]],'phr':[[(0,m_),(1,M),(0,m_),(10,m_)],[(0,m_),(8,M),(1,M),(0,m_)]],'kir':[[(0,m_),(5,m_),(7,M),(0,m_)],[(0,m_),(8,M),(7,M),(0,m_)]],'drone':[[(0,(0,7)),(0,(0,7)),(0,(0,7)),(0,(0,7))]]}
HAR={'major':'maj','mohana':'maj','hamsa':'maj','kalyani':'lyd','kham':'mix','minor':'min','kafi':'dor','shiva':'dor','hindolam':'min','bhairavi':'phr','mayamala':'maya','madhya':'dor','kirwani':'kir','abheri':'min'}
CELL={'slow':[(8,8),(12,4),(6,2,8),(4,4,8),(4,12),(6,6,4)],'mid':[(4,4,4,4),(6,2,4,4),(3,3,2,8),(4,2,2,8),(2,2,4,8),(6,2,6,2)],'fast':[(2,2,4,2,2,4),(4,2,2,4,4),(3,3,2,4,4),(2,2,2,2,4,4),(3,1,4,3,1,4),(2,2,2,2,2,2,4)]}
CELL12={'slow':[(12,),(6,6),(8,4)],'mid':[(6,6),(4,2,6),(4,2,4,2)],'fast':[(4,2,4,2),(2,2,2,6),(2,2,2,4,2),(4,2,2,2,2)]}
VIB={'shanai':.35,'flute':.22,'pan_flute':.2,'recorder':.2,'violin':.3,'oboe':.2,'cello':.25};LG={'shanai':.62,'flute':1.05,'pan_flute':1.,'recorder':.9,'violin':.85,'sitar':1.25,'koto':1.2,'dulcimer':.95,'acoustic_grand_piano':1.25,'oboe':.8,'cello':1.,'voice_oohs':.9,'orchestral_harp':1.2}
class Song:
    def __init__(s,o,seed):
        s.o=o;s.g=np.random.default_rng(seed);s.six=o['beat'] in P12;s.st=12 if s.six else 16;s.q=60/o['bpm']/4*(4/3 if s.six else 1) if not s.six else 60/o['bpm']/6;s.bar=s.q*s.st;s.n=int(LEN/s.bar);s.L={k:np.zeros((2,int((LEN+9)*R)),'f4') for k in('lead','two','str','bass','perc','kit','pad')};s.sc=S[o['raga']];s.tn=o['key'];h=CH[HAR[o['raga']]];s.ch=h[int(s.g.integers(len(h)))]
    def put(s,l,at,x,pan=.5):
        a=int(at*R);a=max(0,a);y=s.L[l];m=min(len(x),y.shape[1]-a)
        if m>0:y[0,a:a+m]+=x[:m]*np.cos(pan*np.pi/2)*1.41;y[1,a:a+m]+=x[:m]*np.sin(pan*np.pi/2)*1.41
    def deg(s,d):n=len(s.sc);return s.sc[d%n]+12*(d//n)
    def snap(s,d,ch):  # nearest step of the raga that belongs to the chord
        ok={(ch[0]+k)%12 for k in ch[1]}
        for x in(0,1,-1,2,-2):
            if s.deg(d+x)%12 in ok:return d+x
        return d
    def phrase(s,sp,start):
        g=s.g;C=(CELL12 if s.six else CELL)[sp];n=len(s.sc)
        def bar(d,cell):
            out=[]
            for i,l in enumerate(cell):out.append([d,l]);d+=int(g.choice([-2,-1,-1,1,1,2,0],p=[.08,.24,.16,.24,.14,.08,.06]));d=int(np.clip(d,-2,n+4))
            return out,d
        c1,c2=C[int(g.integers(len(C)))],C[int(g.integers(len(C)))];a,e=bar(start,c1);b,e2=bar(e,c2);up=int(g.choice([1,2,-1]));a2=[[x+up,l] for x,l in a];end=[[x,l] for x,l in b[:1]];rest=s.st-end[0][1] if end else s.st
        c=a2,;fin=[[int(g.choice([1,2])),s.st//4],[0,s.st-s.st//4]];turn=[[int(g.choice([2,3,4])),s.st//4],[int(np.argmin([abs(x-7) for x in s.sc])),s.st-s.st//4]]
        return[a,b,a2,turn],[a,b,a2 if g.random()<.5 else b,fin]
    def melody(s,layer,inst,bar0,phr,octv,vel,pan,sp):
        prev=None;lg=LG.get(inst,1.)
        for i,b in enumerate(phr):
            if bar0+i>=s.n:break
            ch=s.ch[(bar0+i)%4];p=0
            for d,l in b:
                if p%(s.st//2)==0:d=s.snap(d,ch)
                m=s.tn+octv+s.deg(d);at=(bar0+i)*s.bar+p*s.q+s.g.normal(0,.006);sec=l*s.q*(.97 if inst in SUS else 1.6);gr=None
                if inst in VIB and l>=3 and s.g.random()<.35:gr=(s.deg(d+1)-s.deg(d))*(1 if s.g.random()<.7 else -1)
                if inst in SUS:s.put(layer,at,tone(inst,m,sec,vel*lg*s.g.uniform(.88,1.06),prev if s.g.random()<.6 else None,VIB.get(inst,0),.10,.018,gr),pan)
                else:
                    s.put(layer,at,tone(inst,m,sec,vel*lg*s.g.uniform(.85,1.08),grace=gr if inst=='sitar' else None,rel=.25),pan)
                    if l>=8 and inst in('dulcimer','sitar','koto') and s.g.random()<.6:
                        for r in range(2,l,2):s.put(layer,at+r*s.q,tone(inst,m,s.q*2,vel*lg*.45,rel=.2),pan)
                prev=m;p+=l
    def chord(s,i,e,style):
        r,q=s.ch[i%4];at=i*s.bar;base=s.tn%12+48;root=base+r;root-=12*(root>57)
        v=[root+k for k in q]+([root+12] if e>.6 else []);v2=[x+12 for x in v[:3]]
        if e>.2:
            for j,x in enumerate(v):s.put('pad',at,tone('string_ensemble_1' if style!='choir' else 'choir_aahs',x,s.bar,.30+.35*e,rel=.5,att=.25),.3+.12*j)
        if e>.75:
            for j,x in enumerate(v2):s.put('str',at,tone('string_ensemble_2',x,s.bar,.34*e,rel=.4,att=.12),.65-.12*j);s.put('pad',at,tone('choir_aahs',x,s.bar,.34*e,rel=.5,att=.2),.35+.12*j)
        b=root-12;b-=12*(b>43)
        if e>.35:
            if s.o['beat'] in('epic','epic2') or e<.6:s.put('bass',at,tone('contrabass',b,s.bar,.8*e,rel=.3,att=.04))
            else:
                for p,l in(((0,6),(6,6)) if s.six else ((0,6),(6,4),(10,2),(12,4))):s.put('bass',at+p*s.q,tone('contrabass',b+(12 if p==10 else 0),l*s.q*.8,.75*e,rel=.08,att=.01))
        if e>.55 and s.o.get('ost'):
            pt=[0,2,1,2] if len(q)>2 else [0,1,0,1]
            for p in range(0,s.st,2 if s.o['bpm']>84 else 2):x=root+12+q[pt[(p//2)%4]%len(q)]+(12 if p%8==6 else 0);s.put('str',at+p*s.q,tone(s.o['ost'],x,s.q*1.25,(.55 if p%4==0 else .38)*e,rel=.07,att=.006),.3 if p%4 else .68)
        if e>.85 and s.o.get('brass'):
            for x in(root-0,root+7):s.put('str',at,tone('french_horn',x,s.bar*.95,.42,rel=.3,att=.05),.42)
            s.put('bass',at,tone('trombone',root-12,s.bar*.9,.36,rel=.3,att=.04),.55)
    def beat(s,i,e,fill):
        o=s.o;T=P12 if s.six else P16;k=kit(s.tn);a,b=T[o['beat']];l=pat(b if e>.8 else a);at=i*s.bar;big=o['beat'] in('bhangra','dappu','thavil','folk6','epic','epic2');sw=o.get('swing',0)
        for p,n in l:s.put('perc',at+(p+(sw if p%2==1 else 0))*s.q+s.g.normal(0,.003),k[n]*(.9 if p%4==0 else .62)*s.g.uniform(.88,1.05)*(.55+.45*e),.5 if n in('D','B','b','ge','dha','hb') else .5+.12*np.sin(p))
        if fill:
            for j in range(8):s.put('perc',at+s.bar*(1-(8-j)/16),k['tk' if 'epic' in o['beat'] else 'k' if big else 'na']*(.35+.09*j),.3+.05*j)
        if o.get('mj'):
            for p in range(0,s.st,4 if not s.six else 6):s.put('kit',at+p*s.q,k['mj' if (p//4)%2==0 else 'mc']*.55*e,.7)
        if e>.65 and o.get('sh',1):
            for p in range(0,s.st,2):s.put('kit',at+p*s.q,k['gh' if o.get('gh') else 'sh']*(.55 if p%4 else .35)*e,.28)
        if e>.8 and o.get('clap'):
            for p in((4,12) if not s.six else (6,)):s.put('kit',at+p*s.q,k['cl']*.55,.6)
        if e>.9 and big and 'epic' not in o['beat']:s.put('perc',at,k['B']*.55)
    def play(s):
        o=s.o;g=s.g;n=s.n-1;sp=o['sp'];lead,two=o['lead'],o['two'];oc=o.get('oct',12);A=s.phrase(sp,int(g.choice([0,2,4])));B=s.phrase(sp,int(g.choice([4,5,6])));I=s.phrase('slow',int(g.choice([2,4])))
        # how strong the film is at each point: a quiet start, two waves, a peak, and an end on the first note
        cur=[(0,.22),(.10,.30),(.13,.55),(.34,.68),(.36,.86),(.52,.92),(.54,.42),(.64,.55),(.66,1.),(.90,1.),(.93,.35),(1,.2)];pk=o.get('peak',1.);E=[max(.2,float(np.interp((i+.5)/n,[a for a,_ in cur],[b for _,b in cur]))*(pk if pk<1 else 1)) for i in range(n)]
        k=kit(s.tn);sec=[(0,I,0)];i=0;blk=0
        for i in range(n):
            e=E[i];s.chord(i,e,o.get('pad','str'))
            if o.get('tan') and i*s.bar<LEN-6:
                for j,x in enumerate((7,12,12,0)):s.put('two' if False else 'pad',i*s.bar+j*s.bar/4,tone('sitar',s.tn-12+x+(12 if s.tn<50 else 0),s.bar*.8,.16,rel=.6),.35+.1*j)
            if e>.45 and not(o.get('late') and i<n*.33):s.beat(i,e,i%8==7 and e>.6)
            if o.get('bell') and i%o['bell']==0:s.put('kit',i*s.bar,tone('tubular_bells',s.tn%12+60,3,.7,rel=1.),.5)
            if i and E[i]-E[i-1]>.12 and e>.6:s.put('kit',i*s.bar,k['cy']*(.5+.5*e));s.put('perc',i*s.bar,k['B']*.9*e)
        for b in range(0,n,4):
            f=(b+2)/n;e=E[min(n-1,b+1)];w=(b//4)%2
            if f<.11:s.melody('lead',lead if g.random()<.7 else two,b,I[w],oc,.75,.5,sp)
            elif f<.36:s.melody('lead',lead,b,A[w],oc,.95,.46,sp);(w and s.melody('two',two,b,[[[d-2,l] for d,l in q] if j%2 else [] for j,q in enumerate(A[w])],oc,.40,.68,sp))
            elif f<.54:s.melody('lead',lead,b,B[w],oc,1.,.5,sp);s.melody('two','violin' if two in('acoustic_grand_piano','orchestral_harp') else two,b,B[w],oc-(12 if lead!='cello' else 0),.42,.7,sp)
            elif f<.66:s.melody('lead',two,b,A[w],oc if two!='cello' else 0,.9,.55,sp)
            elif f<.92:q=(A if (b//8)%2==0 else B)[w];s.melody('lead',lead,b,q,oc,1.08,.46,sp);s.melody('two','string_ensemble_1',b,q,oc,.50,.62,sp);s.melody('two',two,b,q,oc-(12 if oc>=12 else 0),.36,.36,sp)
            else:s.melody('lead',lead,b,I[1],oc,.7,.5,sp)
        end=n*s.bar;r=s.tn%12+48
        for x in(r-12,r,r+7,r+12)+((r+16,) if 4 in s.sc else (r+15,) if 3 in s.sc else ()):s.put('pad',end,tone('string_ensemble_1',x,2.6,.5,rel=2.2,att=.1),.5)
        s.put('lead',end,tone(lead,s.tn+oc,2.2,.7,vib=VIB.get(lead,0),rel=1.6,att=.02));s.put('perc',end,k['B']*.7);s.put('kit',end,tone('tubular_bells',s.tn%12+60,2.6,.35,rel=1.2))
        return s.mix()
    def mix(s):
        o=s.o;G={'lead':1.12,'two':.8,'str':.85,'bass':1.15,'perc':.62,'kit':.42,'pad':.72};G.update(o.get('g',{}));W={'lead':.34,'two':.38,'str':.34,'bass':.06,'perc':.13,'kit':.25,'pad':.45};dry=np.zeros_like(s.L['pad']);wet=np.zeros_like(dry)
        for k,y in s.L.items():
            y=y*G[k]
            if k in('pad','str','two'):y=filt(y,'high',140)
            if k=='lead' and o['lead']=='shanai':y=filt(y,'low',5200)
            dry+=y;wet+=y*W[k]
        sec=o.get('hall',2.8);m=int(sec*R);ir=rs.standard_normal((2,m))*np.exp(-np.arange(m)/R*6.9/sec);ir[:,:int(.022*R)]=0;ir=filt(filt(ir,'low',4200),'high',220);ir/=np.sqrt((ir**2).sum(1,keepdims=True));w=np.stack([fftconvolve(wet[c],ir[c])[:dry.shape[1]] for c in(0,1)]);x=filt(dry+w*1.15,'high',32)[:,:LEN*R]
        e=np.sqrt(fftconvolve((x**2).mean(0),np.ones(8820)/8820,'same').clip(0));t=np.percentile(e,75);x=x*(np.maximum(e,1e-6)/t).clip(1)**-.35;x=x/np.sqrt((x**2).mean())*.155;x=np.tanh(x*1.05)*.93;f=int(3.2*R);x[:,-f:]*=np.cos(np.linspace(0,np.pi/2,f))**1.2;x[:,:200]*=np.linspace(0,1,200);return x
def C(group,names,base,var):return[(group,n,{**base,**var[i%len(var)],**x}) for i,(n,x) in enumerate(names)]
def nm(s,keys,bpms):l=[x.strip() for x in s.split(',')];return[(n,{'key':keys[i%len(keys)],'bpm':bpms[i%len(bpms)]}) for i,n in enumerate(l)]
v=lambda**k:k
ALL=[]
ALL+=C('Wedding',nm('Mangala vadyam, Muhurtham, Talambralu, Baraat, Pelli pandiri, Appagintalu, Pelli koduku, Pelli kuturu, Mangalyam, Saptapadi, Sannai melam, Gowri puja, Pelli sandadi, Aasirvadam',(50,52,48,53,50,51,49),(92,84,104,118,98,62,108,80,88,76,112,72,122,82)),v(sp='mid',lead='shanai',two='flute',beat='thavil',mj=1,oct=12,g={'lead':.92}),
 [v(raga='mohana'),v(raga='major',beat='keherwa',two='violin'),v(raga='hamsa',two='dulcimer'),v(raga='kham',beat='bhangra',clap=1,swing=.25,sp='fast'),v(raga='kalyani',beat='keherwa2',two='sitar'),v(raga='shiva',beat='soft',two='violin',sp='slow',mj=0,peak=.85),v(raga='madhya',beat='thavil',sp='fast'),v(raga='kalyani',beat='dadra',two='orchestral_harp'),v(raga='mayamala',beat='thavil',bell=8),v(raga='mohana',beat='bhajan',two='violin')])
ALL+=C('Motivation',nm('Gelupu, Lakshyam, Parugu, Sankalpam, Edugudala, Vijayam, Nammakam, Kottha udayam, Shikharam, Munduku',(50,48,52,45,50,47,53,49,46,51),(96,88,120,80,104,92,84,76,100,128)),v(sp='mid',beat='epic',ost='string_ensemble_2',brass=1,lead='violin',two='flute',sh=0,hall=3.2),
 [v(raga='minor'),v(raga='mohana',lead='flute',two='sitar'),v(raga='abheri',beat='epic2',sp='fast'),v(raga='kafi',lead='cello',two='violin',oct=0),v(raga='major',lead='violin',two='acoustic_grand_piano',beat='epic2'),v(raga='madhya',lead='shanai',two='sitar',g={'lead':.85}),v(raga='major',lead='acoustic_grand_piano',two='flute')])
ALL+=C('Happy',nm('Navvulu, Chirunavvu, Santosham, Allari, Aanandam, Kotha roju, Gaalipatam, Selavulu, Snehitulu, Ullasam',(50,53,48,52,55,49,51),(112,124,104,132,118,108,126)),v(sp='fast',beat='keherwa',ost='pizzicato_strings',lead='flute',two='dulcimer',clap=1,gh=1,hall=2.),
 [v(raga='major'),v(raga='mohana',beat='keherwa2',two='sitar'),v(raga='kham',beat='bhangra',swing=.25,lead='dulcimer',two='flute'),v(raga='hamsa',beat='folk6'),v(raga='major',lead='violin',two='flute',beat='keherwa2'),v(raga='kalyani',lead='sitar',two='flute')])
ALL+=C('Festival',nm('Sankranti, Pandaga sandadi, Ugadi, Dasara, Deepala panduga, Ganesha, Bathukamma, Rangula Holi, Jathara, Muggulu',(50,52,53,48,51,49,55),(116,124,100,120,108,128,96,132)),v(sp='fast',beat='dappu',lead='shanai',two='flute',clap=1,mj=1,gh=1,hall=2.3,g={'perc':.72,'lead':.9}),
 [v(raga='mohana'),v(raga='kham',beat='bhangra',swing=.25,lead='flute',two='shanai'),v(raga='major',beat='keherwa',lead='flute',two='sitar',sp='mid'),v(raga='madhya',beat='thavil'),v(raga='hamsa',lead='dulcimer',two='flute',beat='keherwa2'),v(raga='mohana',beat='thavil',two='violin'),v(raga='kafi',beat='folk6',lead='flute',two='shanai')])
ALL+=C('Love',nm('Valapu, Tholi choopu, Vennela, Manasuna, Nee kosam, Priya, Sandhya, Pilupu, Jantaga',(52,50,47,53,48,51),(76,70,84,66,80,72)),v(sp='mid',beat='soft',lead='flute',two='violin',ost='orchestral_harp',hall=3.,peak=.92,sh=1,gh=1),
 [v(raga='kalyani'),v(raga='major',lead='violin',two='acoustic_grand_piano'),v(raga='hamsa',two='sitar',beat='keherwa2'),v(raga='kham',beat='dadra',two='sitar'),v(raga='mohana',lead='acoustic_grand_piano',two='flute')])
ALL+=C('Sad',nm('Kanneeru, Veedkolu, Ontari, Marichipoku, Viraham, Mounam, Baadha, Dooram, Chivari lekha',(50,48,52,45,51,47),(58,62,54,66,60)),v(sp='slow',beat='soft',lead='violin',two='flute',late=1,sh=0,peak=.8,hall=3.8,g={'perc':.42}),
 [v(raga='shiva',lead='flute',two='violin'),v(raga='kirwani'),v(raga='minor',lead='cello',two='acoustic_grand_piano',oct=0),v(raga='bhairavi',lead='flute',two='sitar'),v(raga='hindolam',lead='acoustic_grand_piano',two='violin')])
ALL+=C('Devotional',nm('Deepam, Suprabhatam, Govinda, Shiva, Harathi, Bhajana, Ammavaru, Gopuram',(48,50,52,47,49),(72,64,92,80,68,100)),v(sp='mid',beat='bhajan',lead='flute',two='sitar',mj=1,tan=1,bell=8,sh=0,hall=3.8,peak=.92),
 [v(raga='mohana'),v(raga='mayamala',beat='soft',sp='slow'),v(raga='kalyani',two='shanai'),v(raga='hindolam',lead='sitar',two='flute',beat='epic',brass=1),v(raga='bhairavi',lead='shanai',two='violin',g={'lead':.85}),v(raga='kham',lead='flute',two='dulcimer')])
ALL+=C('Folk',nm('Palle gaali, Polam gattu, Edla bandi, Yeru, Pairu, Mana ooru, Vaana chinuku',(52,50,55,48,53),(96,104,88,112,92)),v(sp='mid',beat='folk6',lead='flute',two='dulcimer',gh=1,hall=2.2),
 [v(raga='mohana'),v(raga='kafi',beat='dappu',two='shanai'),v(raga='madhya',beat='dadra',two='sitar'),v(raga='kham',sp='fast'),v(raga='abheri',beat='keherwa2',two='violin')])
ALL+=C('Mass',nm('Veerudu, Simham, Entry, Dharuvu, Rowdram, Yuddham, Raja',(45,47,50,48,46),(108,116,100,124,112)),v(sp='mid',beat='dappu',lead='shanai',two='trombone',brass=1,ost='string_ensemble_2',clap=1,hall=2.6,g={'perc':.85,'lead':.8}),
 [v(raga='minor'),v(raga='bhairavi',beat='epic2',lead='violin',two='shanai'),v(raga='abheri',beat='bhangra',lead='violin',two='shanai'),v(raga='kirwani',beat='thavil'),v(raga='madhya',beat='epic',lead='cello',two='shanai',oct=0)])
ALL+=C('Emotional',nm('Amma, Nanna, Gnapakalu, Aasa, Bandham, Prema payanam',(48,50,53,46,51),(66,72,60,78)),v(sp='slow',beat='soft',lead='violin',two='acoustic_grand_piano',ost='orchestral_harp',late=1,sh=0,peak=.9,hall=3.4),
 [v(raga='major'),v(raga='mohana',lead='flute',two='acoustic_grand_piano'),v(raga='kafi',lead='cello',two='flute',oct=0),v(raga='kalyani',lead='acoustic_grand_piano',two='violin')])
ALL+=C('Suspense',nm('Rahasyam, Cheekati, Needa, Vetaa, Anumanam',(45,47,44,48,46),(70,62,84,96,76)),v(sp='slow',beat='pulse',lead='cello',two='violin',ost='tremolo_strings',sh=0,oct=0,hall=4.,peak=.95),
 [v(raga='bhairavi'),v(raga='kirwani',lead='violin',two='cello',oct=0),v(raga='mayamala',lead='flute',two='cello',oct=0),v(raga='hindolam',beat='epic2',brass=1)])
ALL+=C('Peaceful',nm('Nishabdam, Tellavaru, Dhyanam, Kaluva, Neeli meghalu',(50,48,52,47,53),(60,66,56,70,62)),v(sp='slow',beat='soft',lead='flute',two='sitar',tan=1,late=1,sh=0,peak=.72,hall=4.,g={'perc':.35}),
 [v(raga='hamsa'),v(raga='mohana',two='orchestral_harp'),v(raga='kalyani',lead='sitar',two='flute'),v(raga='madhya'),v(raga='major',lead='flute',two='acoustic_grand_piano')])
if __name__=='__main__':
    out=sys.argv[2];part,of=(int(sys.argv[3]),int(sys.argv[4])) if len(sys.argv)>4 else (0,1);only=sys.argv[5].split(',') if len(sys.argv)>5 else None;os.makedirs(out,exist_ok=True)
    json.dump([{'id':'ic_'+re.sub(r'\W+','_',n.lower()),'name':n,'group':g,'ms':LEN*1000} for g,n,_ in ALL],open(out+'/list.json','w'))
    for i,(g,n,o) in enumerate(ALL):
        if i%of!=part or only and n not in only:continue
        f=f"{out}/ic_{re.sub(r'\W+','_',n.lower())}.m4a"
        if os.path.exists(f) and not only:continue
        x=Song(o,1000+i*17).play();p=subprocess.Popen(['ffmpeg','-y','-v','error','-f','f32le','-ar',str(R),'-ac','2','-i','-','-c:a','libopus','-b:a','72k','-ar','48000','-f','mp4','-movflags','+faststart',f+'.tmp'],stdin=subprocess.PIPE);p.communicate(x.T.astype('f4').tobytes());os.rename(f+'.tmp',f);print(i,g,n,o['raga'],o['bpm'],flush=True)

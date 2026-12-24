# Renders the little pictures in the app with the app's own shaders. Photos: gl-transitions preview images.
import sys,os,io,json,base64; sys.path.insert(0,'/home/claude/procut/tools')
exec(open('/tmp/gltest.py').read().split("ids=json")[0])
from make_looks import F,E_
ids=json.load(open('/tmp/tr.json')); O='/home/claude/procut/assets/th/'; os.makedirs(O,exist_ok=True)
N=[0]*53;F0=[1,1,0,0,0,0,1]+[0]*9;W=H=112
with sync_playwright() as p:
    b=p.chromium.launch(args=['--use-gl=swiftshader','--enable-webgl','--ignore-gpu-blocklist','--enable-unsafe-swiftshader']);g=b.new_page();g.goto('file:///tmp/gl.html')
    def crop(f,cx):
        im=Image.open(P+f).convert('RGB');s=min(im.size);x=int((im.width-s)*cx);im=im.crop((x,0,x+s,s)).resize((256,256),3);q=io.BytesIO();im.save(q,'JPEG',quality=95);return 'data:image/jpeg;base64,'+base64.b64encode(q.getvalue()).decode()
    for k,f,cx in(('a','water-lily.jpg',.5),('b','boat.jpg',.3),('l','lion.jpg',.7)): g.evaluate('([n,u])=>img(n,u)',[k,crop(f,cx)])
    go=lambda v,f,t,u:Image.open(io.BytesIO(base64.b64decode(g.evaluate('a=>run(...a)',[v,f,W,H,t,u]).split(',')[1]))).convert('RGB')
    def ani(name,fr): fr[0].save(O+name+'.webp',save_all=True,append_images=fr[1:],duration=80,loop=0,quality=62,method=4)
    for n in ids: ani('t_'+n,[go(R('vert.glsl'),R('tr_head.glsl')+R(f'tr/{n}.glsl')+R('tr_tail.glsl'),{'uFrom':'a','uTo':'b'},{'progress':max(0,min(1,(i-2)/11)),'ratio':1}) for i in range(17)])
    def cl(t,a=N,f=F0,fi=0,fx=0,T=1.07): return go(R('vert.glsl'),'#define FX %d\n#define HSL 0\n#define KEY 0\n#define LAYER 0\n'%fx+R('clip.glsl'),{'uTex':t,'uBg':t},dict(uOut=[W,H],uSrc=[256,256],uFlipY=0,uPx=W/256,uAng=0,uOff=[0,0],uMir=[1,1],uBgMode=0,uBgCol=[0,0,0],uAlpha=1,uA=a,uF=f,uFi=fi,uFx=fx,uFxI=.8,uT=T))
    for i,n,_ in E_:
        ani(f'e_{i}',[cl('l',fx=i,T=k*.08+.3) for k in range(12)]) if i in(2,3,4,5,6,7,13,16,18,19,20,21,22,23) or i>24 else cl('l',fx=i).save(O+f'e_{i}.webp',quality=75)
    for a,_,_,v in F: cl('l',f=v+[0],fi=1).save(O+f'f_{a}.webp',quality=75)
    cl('l').save(O+'none.webp',quality=75)
S=Image.new('RGB',(12*116,2*116))
for i,(a,*_) in enumerate(F): S.paste(Image.open(O+f'f_{a}.webp'),(i%12*116,i//12*116))
S.save('/tmp/filters.png')

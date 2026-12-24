"""All other free transitions of github.com/gl-transitions (MIT) that draw correctly are added with a small moving picture."""
import re,os,io,json,base64,glob,sys,time
import numpy as np
exec(open('/tmp/gltest.py').read().split("ids=json")[0])
SRC='/tmp/glt/transitions/';O='app/a/th/'
have=set(re.findall(r'\("(\w+)",',open('/home/claude/procut/tools/make_transitions.py').read()))|set(x.split(':')[0] for x in re.findall(r'\b[A-Z]\w+:\w+',open('/home/claude/procut/tools/make_transitions.py').read()))
RULE=[("Cinematic",r"film|cine|lens|bokeh|focus|dolly|anamorph|iris|shutter|letterbox|camera|zoom|blur|dolly|rack|pan|push|exposure|projector|reel|parallax"),("Light",r"light|glow|flash|burn|flare|sun|shine|neon|lumin|ray|bright|laser|spark|aurora|lantern|fire|flame|ember|electric|lightning"),("3D",r"cube|flip|fold|door|book|page|3d|rotate|cylinder|sphere|card|box|spin|swing|hinge|tilt|perspective"),("Liquid",r"water|liquid|ripple|wave|ink|melt|smoke|fluid|drip|ocean|rain|fog|mist|cloud|bubble|paint|flow"),("Glitch",r"glitch|pixel|digital|tv|vhs|static|scan|data|mosaic|noise|crt|ascii|bit"),("Festive",r"flower|petal|heart|star|confetti|snow|leaf|leaves|firework|butterfly|feather|curtain|kolam|blossom|mandala")]
grp=lambda n:next((g for g,r in RULE if re.search(r,n.lower())),"Shapes" if re.search(r"wipe|circle|square|grid|stripe|dot|hex|triang|blind|slice|diamond|polka|tile|bar|line|ring|checker",n.lower()) else "More")
def conv(s):
    def r(m):
        t,name,v=m.groups();v=re.sub(r"[;\s]*(//.*|/\*.*)?$","",v).strip()
        if t=="float" and re.fullmatch(r"-?\d+",v): v+=".0"
        if t.startswith(("vec","ivec")) and not v.startswith(t): v=t+"("+v+")"
        return f"const {t} {name} = {v};"
    return re.sub(r"^\s*uniform\s+(\w+)\s+(\w+)\s*(?:;\s*//\s*=|/\*\s*=)\s*(.*?)(?:\*/\s*;)?\s*$",r,s,flags=re.M)
RD=lambda n:open('/home/claude/procut/assets/shaders/'+n).read()
W=H=112;ok=[];bad=[]
part,parts=int(sys.argv[1]),int(sys.argv[2]);files=[f for f in sorted(glob.glob(SRC+'*.glsl')) if os.path.basename(f)[:-5] not in have][part::parts]
with sync_playwright() as p:
    b=p.chromium.launch(args=['--use-gl=swiftshader','--enable-webgl','--ignore-gpu-blocklist','--enable-unsafe-swiftshader']);g=b.new_page();g.goto('file:///tmp/gl.html')
    def crop(f,cx):
        im=Image.open(P+f).convert('RGB');s=min(im.size);x=int((im.width-s)*cx);im=im.crop((x,0,x+s,s)).resize((256,256),3);q=io.BytesIO();im.save(q,'JPEG',quality=95);return 'data:image/jpeg;base64,'+base64.b64encode(q.getvalue()).decode()
    for k,f,cx in(('a','water-lily.jpg',.5),('b','boat.jpg',.3)): g.evaluate('([n,u])=>img(n,u)',[k,crop(f,cx)])
    go=lambda f,pr:Image.open(io.BytesIO(base64.b64decode(g.evaluate('a=>run(...a)',[RD('vert.glsl'),RD('tr_head.glsl')+f+RD('tr_tail.glsl'),W,H,{'uFrom':'a','uTo':'b'},{'progress':pr,'ratio':1}]).split(',')[1]))).convert('RGB')
    A=B=None
    fade=conv(open(SRC+'Fade.glsl').read());A=np.asarray(go(fade,0.),float);B=np.asarray(go(fade,1.),float)
    for f in files:
        n=os.path.basename(f)[:-5];s0=open(f).read()
        if not re.search(r'license:?\s*mit',s0,re.I): bad.append((n,'licence'));continue
        s=conv(s0)
        if re.search(r"^\s*uniform",s,re.M): bad.append((n,'uniform'));continue
        try:
            t=time.time();fr=[go(s,max(0,min(1,(i-1)/10))) for i in range(13)];t=(time.time()-t)/13
            a0,b0=np.asarray(fr[0],float),np.asarray(fr[-1],float);m=np.asarray(fr[6],float)
            if abs(a0-A).mean()>7 or abs(b0-B).mean()>7: bad.append((n,'ends'));continue
            if t>.13 or m.mean()<14 or max(abs(m-A).mean(),0)<2: bad.append((n,'heavy or dark'));continue
        except Exception as e: bad.append((n,'error '+str(e)[-60:]));continue
        i='m'+n.lower();name=re.sub(r'(?<=[a-z0-9])(?=[A-Z])',' ',n).replace('_',' ');name=name[0].upper()+name[1:].lower();fr[0].save(O+f't_{i}.webp',save_all=True,append_images=fr[1:],duration=90,loop=0,quality=55,method=3)
        ok.append({'id':i,'name':name[:22],'group':grp(n),'src':s})
json.dump(ok,open(f'/tmp/more_{part}.json','w'));print(part,len(ok),'left out',len(bad));json.dump(bad,open(f'/tmp/bad_{part}.json','w'))

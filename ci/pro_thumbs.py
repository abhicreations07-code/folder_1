# Checks every professional transition and effect and makes its small picture. Needs app/ on port 8123 and two photos: pro_thumbs.py a.jpg b.jpg
import sys,json,base64,io
from PIL import Image
from playwright.sync_api import sync_playwright
im=[base64.b64encode(open(f,'rb').read()).decode() for f in sys.argv[1:3]]
JS="""async([a,b])=>{const D=(await import('/js/data.js')).default,X=await import('/js/pro.js'),W=224,H=150,out={tr:{},fx:{},bad:[]};const cv=document.createElement('canvas');cv.width=W;cv.height=H;const g=cv.getContext('webgl2',{preserveDrawingBuffer:true,alpha:false});
const buf=g.createBuffer();g.bindBuffer(g.ARRAY_BUFFER,buf);g.bufferData(g.ARRAY_BUFFER,new Float32Array([-1,-1,0,1,1,-1,0,1,-1,1,0,1,1,1,0,1]),g.STATIC_DRAW);g.enableVertexAttribArray(0);g.vertexAttribPointer(0,4,g.FLOAT,false,0,0);
const tex=[];for(const s of[a,b]){const i=new Image();i.src='data:image/jpeg;base64,'+s;await i.decode();const t=g.createTexture();g.bindTexture(g.TEXTURE_2D,t);g.pixelStorei(g.UNPACK_FLIP_Y_WEBGL,true);const c=document.createElement('canvas');c.width=W*2;c.height=H*2;const k=Math.max(c.width/i.width,c.height/i.height);c.getContext('2d').drawImage(i,(c.width-i.width*k)/2,(c.height-i.height*k)/2,i.width*k,i.height*k);g.texImage2D(g.TEXTURE_2D,0,g.RGBA,g.RGBA,g.UNSIGNED_BYTE,c);for(const[k,v]of[[g.TEXTURE_MIN_FILTER,g.LINEAR],[g.TEXTURE_WRAP_S,g.CLAMP_TO_EDGE],[g.TEXTURE_WRAP_T,g.CLAMP_TO_EDGE]])g.texParameteri(g.TEXTURE_2D,k,v);tex.push(t);}
const mk=(v,f)=>{const p=g.createProgram();for(const[t,s]of[[g.VERTEX_SHADER,v],[g.FRAGMENT_SHADER,f]]){const x=g.createShader(t);g.shaderSource(x,s);g.compileShader(x);g.attachShader(p,x);if(!g.getShaderParameter(x,g.COMPILE_STATUS))throw new Error(g.getShaderInfoLog(x));}g.bindAttribLocation(p,0,'aPos');g.linkProgram(p);return p;};
const S=D.shaders,px=()=>{const d=new Uint8Array(W*H*4);g.readPixels(0,0,W,H,g.RGBA,g.UNSIGNED_BYTE,d);return d;},bind=(p,l)=>{g.useProgram(p);l.forEach(([n,t],i)=>{g.activeTexture(g.TEXTURE0+i);g.bindTexture(g.TEXTURE_2D,t);g.uniform1i(g.getUniformLocation(p,n),i);});},draw=()=>g.drawArrays(g.TRIANGLE_STRIP,0,4),ref=[];
const copy=mk(S.vert,S.copy);for(const t of tex){bind(copy,[['uTex',t]]);draw();ref.push(px());}const err=(x,y)=>{let s=0;for(let i=0;i<x.length;i++)s+=Math.abs(x[i]-y[i]);return s/x.length;};
for(const t of X.PRO){let p;try{p=mk(S.vert,S.tr_head+t.src+S.tr_tail);}catch(e){out.bad.push(t.id+' '+e.message.slice(0,160));continue;}bind(p,[['uFrom',tex[0]],['uTo',tex[1]]]);g.uniform1f(g.getUniformLocation(p,'ratio'),W/H);const at=k=>{g.uniform1f(g.getUniformLocation(p,'progress'),k);draw();};at(0);const e0=err(px(),ref[0]);at(1);const e1=err(px(),ref[1]);at(.02);const e2=err(px(),ref[0]);at(.98);const e3=err(px(),ref[1]);if(e0>1.5||e1>1.5||e2>14||e3>14)out.bad.push(`${t.id} ends ${e0.toFixed(1)} ${e1.toFixed(1)} ${e2.toFixed(1)} ${e3.toFixed(1)}`);out.tr[t.id]=[.2,.4,.5,.62,.8].map(k=>{at(k);return cv.toDataURL('image/jpeg',.92);});}
for(const f of X.PROFX){let p;try{p=mk(S.vert,X.FXHEAD+f.src);}catch(e){out.bad.push('fx'+f.id+' '+e.message.slice(0,160));continue;}bind(p,[['uTex',tex[f.group==='Wedding'?0:1]]]);const u=n=>g.getUniformLocation(p,n);g.uniform2f(u('uR'),W,H);g.uniform1f(u('uI'),.7);out.fx[f.id]=[.9,2.02].map(t=>{g.uniform1f(u('uT'),t);draw();return cv.toDataURL('image/jpeg',.92);});}
return out;}"""
with sync_playwright() as p:
    b=p.chromium.launch(args=['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist']);g=b.new_page();g.goto('http://localhost:8123/js/luts.js');r=g.evaluate(JS,im);b.close()
print('bad',*r['bad'],sep='\n  ');J=lambda u:Image.open(io.BytesIO(base64.b64decode(u.split(',')[1]))).convert('RGB')
A=sys.argv[3] if len(sys.argv)>3 else 'app/a/th'
def sheet(l,n,cols,fn):
    w,h=J(l[0][0]).size;w//=2;h//=2;R=-(-len(l)//cols);m=Image.new('RGB',(w*n*cols,h*R))
    for i,x in enumerate(l):
        for k,u in enumerate(x):m.paste(J(u).resize((w,h)),((i%cols*n+k)*w,i//cols*h))
    m.save(fn)
sheet(list(r['tr'].values()),5,3,'/tmp/pro_tr.jpg');sheet(list(r['fx'].values()),2,5,'/tmp/pro_fx.jpg');print(len(r['tr']),len(r['fx']))
for k,v in r['tr'].items():J(v[1]).save(f'{A}/t_{k}.webp',quality=80)
for k,v in r['fx'].items():J(v[1]).save(f'{A}/e_{k}.webp',quality=80)

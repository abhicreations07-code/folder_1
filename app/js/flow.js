// Smooth slow motion: finds how every point moves between two pictures of a video and draws the pictures in between.
const V='precision highp float;varying vec2 vUv;uniform sampler2D uTex;uniform vec2 uPx;';
// light of the picture and how it changes sideways and upwards
const LUM=V+`float l(vec2 p){return dot(texture2D(uTex,p).rgb,vec3(.299,.587,.114));}
void main(){float s=0.;for(int y=0;y<4;y++)for(int x=0;x<4;x++)s+=l(vUv+(vec2(float(x),float(y))-1.5)*uPx*.25);gl_FragColor=vec4(s/16.,0.,0.,1.);}`;
const DOWN=V+`void main(){float s=texture2D(uTex,vUv).r*4.;vec2 d=uPx;s+=(texture2D(uTex,vUv+vec2(d.x,0.)).r+texture2D(uTex,vUv-vec2(d.x,0.)).r+texture2D(uTex,vUv+vec2(0.,d.y)).r+texture2D(uTex,vUv-vec2(0.,d.y)).r)*2.;s+=texture2D(uTex,vUv+d).r+texture2D(uTex,vUv-d).r+texture2D(uTex,vUv+vec2(d.x,-d.y)).r+texture2D(uTex,vUv+vec2(-d.x,d.y)).r;gl_FragColor=vec4(s/16.,0.,0.,1.);}`;
const GRAD=V+`float l(float x,float y){return texture2D(uTex,vUv+vec2(x,y)*uPx).r;}void main(){float gx=(l(1.,0.)-l(-1.,0.))*.25+(l(1.,1.)-l(-1.,1.)+l(1.,-1.)-l(-1.,-1.))*.125,gy=(l(0.,1.)-l(0.,-1.))*.25+(l(1.,1.)-l(1.,-1.)+l(-1.,1.)-l(-1.,-1.))*.125;gl_FragColor=vec4(l(0.,0.),gx,gy,1.);}`;
// one step of the search, both ways at once: xy from A to B, zw from B to A, in parts of the picture
const STEP=`precision highp float;varying vec2 vUv;uniform sampler2D uA,uB,uF;uniform vec2 uPx;uniform float uFirst;
void main(){vec4 f=uFirst>.5?vec4(0.):texture2D(uF,vUv);vec3 h=vec3(0.),H=vec3(0.);vec2 d=vec2(0.),E=vec2(0.);float w=0.;
for(int y=-3;y<=3;y++)for(int x=-3;x<=3;x++){vec2 o=vec2(float(x),float(y));float g=exp(-dot(o,o)*.11);vec2 p=vUv+o*uPx;vec3 a=texture2D(uA,p).rgb,b=texture2D(uB,p+f.xy).rgb,c=texture2D(uB,p).rgb,e=texture2D(uA,p+f.zw).rgb;
vec2 n=(a.yz+b.yz)*.5,m=(c.yz+e.yz)*.5;float t=b.x-a.x,u=e.x-c.x;float r=g/(1.+abs(t)*18.),s=g/(1.+abs(u)*18.);h+=r*vec3(n.x*n.x,n.x*n.y,n.y*n.y);d+=r*n*t;H+=s*vec3(m.x*m.x,m.x*m.y,m.y*m.y);E+=s*m*u;w+=g;}
h/=w;H/=w;d/=w;E/=w;const float z=.00012;h.x+=z;h.z+=z;H.x+=z;H.z+=z;float D=h.x*h.z-h.y*h.y,C=H.x*H.z-H.y*H.y;
vec2 u=-vec2(h.z*d.x-h.y*d.y,h.x*d.y-h.y*d.x)/D,v=-vec2(H.z*E.x-H.y*E.y,H.x*E.y-H.y*E.x)/C;u=clamp(u,-2.,2.);v=clamp(v,-2.,2.);gl_FragColor=f+vec4(u*uPx,v*uPx);}`;
// neighbours that look alike move alike
const CALM=`precision highp float;varying vec2 vUv;uniform sampler2D uA,uB,uF;uniform vec2 uPx;void main(){vec4 c=texture2D(uF,vUv);float a=texture2D(uA,vUv).r,b=texture2D(uB,vUv).r;vec4 s=vec4(0.),m=vec4(0.);float n=0.;vec4 w=vec4(1e-5);
for(int y=-2;y<=2;y++)for(int x=-2;x<=2;x++){vec2 o=vec2(float(x),float(y));vec2 p=vUv+o*uPx*1.5;vec4 f=texture2D(uF,p);float g=exp(-dot(o,o)*.16),i=texture2D(uA,p).r-a,j=texture2D(uB,p).r-b,I=abs(texture2D(uB,p+f.xy).r-texture2D(uA,p).r),J=abs(texture2D(uA,p+f.zw).r-texture2D(uB,p).r);vec4 k=g*vec4(vec2(exp(-i*i*140.)/(1.+I*30.)),vec2(exp(-j*j*140.)/(1.+J*30.)));s+=f*k;w+=k;}gl_FragColor=(s+c*1e-5)/w;}`;
// the picture in between
const MID=`precision highp float;varying vec2 vUv;uniform sampler2D uA,uB,uF;uniform float uK;
void main(){vec2 p=vUv;float t=uK;vec4 f=texture2D(uF,p);vec2 u=f.xy,v=f.zw;for(int i=0;i<4;i++){u=mix(u,texture2D(uF,p-t*u).xy,.8);v=mix(v,texture2D(uF,p-(1.-t)*v).zw,.8);}
vec2 a=p-t*u,b=p-(1.-t)*v;vec2 eu=u+texture2D(uF,a+u).zw,ev=v+texture2D(uF,b+v).xy;
vec3 A1=texture2D(uA,a).rgb,B1=texture2D(uB,a+u).rgb,B2=texture2D(uB,b).rgb,A2=texture2D(uA,b+v).rgb;
float ca=exp(-dot(eu,eu)*9000.)*exp(-dot(A1-B1,A1-B1)*9.)+.002,cb=exp(-dot(ev,ev)*9000.)*exp(-dot(A2-B2,A2-B2)*9.)+.002;
vec3 x=mix(A1,B1,t),y=mix(A2,B2,t);vec3 c=(x*ca+y*cb)/(ca+cb);float bad=1.-smoothstep(.004,.12,max(ca,cb));
vec3 near=mix(texture2D(uA,p).rgb,texture2D(uB,p).rgb,smoothstep(.25,.75,t));gl_FragColor=vec4(mix(c,near,bad*.85),1.);}`;
export const FLOWS=[LUM,DOWN,GRAD,STEP,CALM,MID];
export class Flow{
  constructor(r){this.r=r;const g=r.g;this.ok=!!g.getExtension('EXT_color_buffer_float')||!!g.getExtension('EXT_color_buffer_half_float');g.getExtension('OES_texture_float_linear');this.t=new Map();this.n=0;}
  tg(name,w,h){let t=this.t.get(name);const g=this.r.g;if(t&&t.w===w&&t.h===h)return t;if(t){g.deleteTexture(t.tex);g.deleteFramebuffer(t.fb);}const tex=this.r.newTex();g.texImage2D(g.TEXTURE_2D,0,g.RGBA16F,w,h,0,g.RGBA,g.HALF_FLOAT,null);const fb=g.createFramebuffer();g.bindFramebuffer(g.FRAMEBUFFER,fb);g.framebufferTexture2D(g.FRAMEBUFFER,g.COLOR_ATTACHMENT0,g.TEXTURE_2D,tex,0);if(g.checkFramebufferStatus(g.FRAMEBUFFER)!==g.FRAMEBUFFER_COMPLETE)this.ok=false;t={tex,fb,w,h};this.t.set(name,t);return t;}
  run(src,to,set){const r=this.r,q=r.prog(src);r.into(to);q.use();set(q);r.draw();}
  drop(id){for(const[k,t]of this.t)if(k.startsWith(id+'|')){this.r.g.deleteTexture(t.tex);this.r.g.deleteFramebuffer(t.fb);this.t.delete(k);}}
  /** a, b: two pictures {tex,w,h}; k from 0 to 1 between them. id names the video, key this pair. Gives null while the programs are being built. */
  mid(id,key,a,b,k){const r=this.r;if(!this.ok)return null;let busy=false;for(const f of FLOWS)if(!r.ask(f))busy=true;if(busy){r.late=true;return null;}
    r.g.disable(r.g.BLEND);let F=this.t.get(id+'|flow');this.used??=new Map();this.used.set(id,performance.now());for(const[q,n]of this.used)if(performance.now()-n>5000){this.drop(q);this.used.delete(q);}
    if(!F||F.key!==key){const s=Math.min(1,480/Math.max(a.w,a.h)),W=Math.max(16,Math.round(a.w*s)),H=Math.max(16,Math.round(a.h*s)),L=[];for(let w=W,h=H,i=0;i<6&&Math.min(w,h)>=12;i++,w=Math.round(w/2),h=Math.round(h/2))L.push([w,h]);
      const P=[a,b].map((x,n)=>{let up=null;return L.map(([w,h],i)=>{const l=this.tg(id+'|l'+n+i,w,h);if(!i)this.run(LUM,l,q=>{q.tex('uTex',x.tex,0);q.f2('uPx',1/w,1/h);});else this.run(DOWN,l,q=>{q.tex('uTex',up.tex,0);q.f2('uPx',1/up.w,1/up.h);});up=l;const d=this.tg(id+'|g'+n+i,w,h);this.run(GRAD,d,q=>{q.tex('uTex',l.tex,0);q.f2('uPx',1/w,1/h);});return d;});});
      let f=null;for(let i=L.length-1;i>=0;i--){const[w,h]=L[i],N=i?4:3;for(let j=0;j<N;j++){const o=this.tg(id+'|f'+i+(j%2),w,h);this.run(STEP,o,q=>{q.tex('uA',P[0][i].tex,0);q.tex('uB',P[1][i].tex,1);q.tex('uF',(f||P[0][i]).tex,2);q.f('uFirst',f?0:1);q.f2('uPx',1/w,1/h);});f=o;
          if(j===1||j===N-1){const c=this.tg(id+(i===0&&j===N-1?'|flow':'|c'+i+j),w,h);this.run(CALM,c,q=>{q.tex('uA',P[0][i].tex,0);q.tex('uB',P[1][i].tex,1);q.tex('uF',f.tex,2);q.f2('uPx',1/w,1/h);});f=c;}}}
      F=f;F.key=key;this.n++;}
    const o=r.target('mid'+id,a.w,a.h);this.run(MID,o,q=>{q.tex('uA',a.tex,0);q.tex('uB',b.tex,1);q.tex('uF',F.tex,2);q.f('uK',k);});return o;}
}

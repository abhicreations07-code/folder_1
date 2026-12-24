// The picture on the home page: a quiet lake at first light. A playhead goes over it and leaves each of the film looks of ProCut behind.
import LUTS from './luts.js';
const SHOW=['amber','film','p400','c800','portrait','v50'],V=`#version 300 es
in vec2 a;out vec2 u;void main(){u=a*.5+.5;gl_Position=vec4(a,0,1);}`,F=`#version 300 es
precision highp float;precision highp sampler3D;in vec2 u;out vec4 o;uniform vec2 R;uniform float T,X;uniform sampler3D A,B;uniform float K;
float h(vec2 p){vec3 q=fract(vec3(p.xyx)*.1031);q+=dot(q,q.yzx+33.33);return fract((q.x+q.y)*q.z);}
float n(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y);}
float fb(vec2 p){float s=0.,a=.5;for(int i=0;i<6;i++){s+=a*n(p);p=mat2(.8,.6,-.6,.8)*p*2.04+3.1;a*=.5;}return s;}
float rg(float x,float z){float s=0.,a=.5;float p=x;for(int i=0;i<7;i++){s+=a*(1.-abs(n(vec2(p,z*7.+float(i)))*2.-1.));p=p*2.07+z;a*=.46;}return s;}
vec3 sky(vec2 p,vec2 s){float d=length((p-s)*vec2(1.,1.25));vec3 c=mix(vec3(.96,.66,.42),vec3(.30,.44,.62),smoothstep(-.02,.42,p.y));c=mix(c,vec3(.13,.21,.38),smoothstep(.28,.75,p.y));
  float w=fb(vec2(p.x*1.3+T*.006,p.y*5.5+3.));float w2=fb(vec2(p.x*2.6-T*.004,p.y*11.+9.));float m=smoothstep(.46,.78,w*.7+w2*.35)*smoothstep(.04,.2,p.y);c=mix(c,mix(vec3(1.,.72,.52),vec3(.62,.60,.70),smoothstep(.05,.8,d)),m*.62);
  c+=vec3(1.,.72,.40)*exp(-d*4.2)*.62+vec3(1.,.86,.62)*exp(-d*26.)*.9;c=mix(c,vec3(1.,.95,.82),smoothstep(.034,.030,length(p-s)));return c;}
vec3 land(vec2 p,vec2 s){vec3 c=sky(p,s);for(int i=0;i<6;i++){float z=float(i),k=z/5.;float y=mix(.235,.012,pow(k,.85))+(rg(p.x*mix(1.1,2.6,k)+z*13.7+T*.0035*(z+1.),z+2.)-.62)*mix(.36,.13,k);if(z>3.5)y+=.016*n(vec2(p.x*160.,z))*n(vec2(p.x*37.,z+4.));
    float a=smoothstep(.0022,-.0022,p.y-y);float near=exp(-abs(p.x-s.x)*1.7);vec3 far=mix(vec3(.60,.56,.63),vec3(1.,.70,.46),near*.75),dk=vec3(.045,.062,.085);vec3 q=mix(far,dk,smoothstep(-.1,1.,k));q=mix(q,far,smoothstep(.0,.17,y-p.y)*(1.-k)*.55);q+=vec3(1.,.66,.36)*smoothstep(.016,.0,y-p.y)*near*(1.-k)*.32;
    float f=smoothstep(.09,.0,p.y)*(.5+.5*fb(vec2(p.x*3.+T*.02+z,p.y*14.)));q=mix(q,mix(vec3(.72,.64,.66),vec3(1.,.77,.55),near),f*(1.-k*.72)*.62);c=mix(c,q,a);}return c;}
void main(){vec2 p=vec2((u.x-.5)*R.x/R.y,u.y-.31);vec2 s=vec2(.34*R.x/R.y*.62,.225);vec3 c;if(p.y>0.)c=land(p,s);else{float d=-p.y;float r=(n(vec2(p.x*7.,d*110./(d+.09)+T*.55))-.5)*.030*smoothstep(0.,.12,d)+(n(vec2(p.x*22.,d*260./(d+.08)-T*.8))-.5)*.012;vec2 q=vec2(p.x+r,d*1.02+abs(r)*.5);c=land(q,s)*mix(vec3(.80,.82,.88),vec3(.34,.42,.55),smoothstep(0.,.31,d));
    float g=smoothstep(.72,1.,n(vec2(p.x*46.,d*300./(d+.1)+T*1.3)))*exp(-abs(p.x-s.x)*9.);c+=vec3(1.,.78,.48)*g*.75;}
  c=clamp(c,0.,1.);vec3 q=c*(32./33.)+.5/33.;vec3 a=mix(c,texture(A,q).rgb,K),b=mix(c,texture(B,q).rgb,K);c=u.x*R.x<X?b:a;
  c*=1.-.42*smoothstep(.45,1.1,length((u-.5)*vec2(1.25,1.)));c+=(h(u*R+fract(T)*91.)-.5)*.022;o=vec4(c,1.);}`;
let bin=null;
export async function scene(cv,label){const g=cv.getContext('webgl2',{antialias:false,powerPreference:'low-power'});if(!g)return;bin??=fetch(new URL('../a/luts.bin',import.meta.url)).then(r=>r.arrayBuffer()).then(b=>new Uint8Array(b));let data=null;try{data=await bin;}catch{}
  const P=g.createProgram();for(const[t,s]of[[g.VERTEX_SHADER,V],[g.FRAGMENT_SHADER,F]]){const x=g.createShader(t);g.shaderSource(x,s);g.compileShader(x);g.attachShader(P,x);}g.bindAttribLocation(P,0,'a');g.linkProgram(P);const par=g.getExtension('KHR_parallel_shader_compile');
  while(par&&!g.getProgramParameter(P,par.COMPLETION_STATUS_KHR)){await new Promise(r=>setTimeout(r,40));if(!cv.isConnected)return;}if(!g.getProgramParameter(P,g.LINK_STATUS))return console.warn('scene',g.getProgramInfoLog(P));
  g.useProgram(P);g.bindBuffer(g.ARRAY_BUFFER,g.createBuffer());g.bufferData(g.ARRAY_BUFFER,new Float32Array([-1,-1,1,-1,-1,1,1,1]),g.STATIC_DRAW);g.enableVertexAttribArray(0);g.vertexAttribPointer(0,2,g.FLOAT,false,0,0);const U=n=>g.getUniformLocation(P,n),L=[...'RTXABK'].reduce((o,n)=>(o[n]=U(n),o),{});
  const tx=data?SHOW.map(id=>{const i=LUTS.findIndex(l=>l[0]===id),t=g.createTexture();g.bindTexture(g.TEXTURE_3D,t);g.pixelStorei(g.UNPACK_ALIGNMENT,1);g.texImage3D(g.TEXTURE_3D,0,g.RGB8,33,33,33,0,g.RGB,g.UNSIGNED_BYTE,data.subarray(i*107811,(i+1)*107811));for(const k of[g.TEXTURE_WRAP_S,g.TEXTURE_WRAP_T,g.TEXTURE_WRAP_R])g.texParameteri(g.TEXTURE_3D,k,g.CLAMP_TO_EDGE);for(const k of[g.TEXTURE_MIN_FILTER,g.TEXTURE_MAG_FILTER])g.texParameteri(g.TEXTURE_3D,k,g.LINEAR);return t;}):[];
  const still=matchMedia('(prefers-reduced-motion:reduce)').matches,t0=performance.now()-2600,line=label?.parentNode?.querySelector('.hl');let last=0,cost=0,scale=1;const name=i=>LUTS.find(l=>l[0]===SHOW[i])[1];
  const f=now=>{if(!cv.isConnected){g.getExtension('WEBGL_lose_context')?.loseContext();return;}if(!still)requestAnimationFrame(f);if(document.hidden||now-last<30)return;
    // a slow computer gets a coarser picture, never a slow page
    cost=cost*.9+(last?now-last:33)*.1;if(cost>60&&scale>.4){scale*=.8;cost=33;}last=now;const w=Math.round(cv.clientWidth*scale),h=Math.round(cv.clientHeight*scale);if(!w)return;if(cv.width!==w||cv.height!==h){cv.width=w;cv.height=h;}
    const t=(now-t0)/1000,D=9,i=Math.floor(t/D),q=t/D-i,e=Math.min(1,Math.max(0,(q-.12)/.62)),k=e<.5?4*e**3:1-(-2*e+2)**3/2;g.viewport(0,0,w,h);g.uniform2f(L.R,w,h);g.uniform1f(L.T,t);g.uniform1f(L.X,k*w);g.uniform1f(L.K,tx.length?.8:0);if(tx.length)for(const[u,n]of[[0,i],[1,i+1]]){g.activeTexture(g.TEXTURE0+u);g.bindTexture(g.TEXTURE_3D,tx[n%tx.length]);}g.uniform1i(L.A,0);g.uniform1i(L.B,1);g.drawArrays(g.TRIANGLE_STRIP,0,4);
    if(line){line.style.transform=`translateX(${k*cv.clientWidth}px)`;line.style.opacity=k>0&&k<1?1:0;}if(label){const s=name((k>.5?i+1:i)%SHOW.length);if(label.textContent!==s)label.textContent=s;}};requestAnimationFrame(f);}

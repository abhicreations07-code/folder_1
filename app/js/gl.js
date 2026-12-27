// Draws one moment of the project. The same shaders as the phone app; the same code for the screen and for the saved video.
import D from './data.js';
import {FXHEAD} from './pro.js';
import {Flow} from './flow.js';
import {caOf,coOf} from './anims.js';
import {cubeOf} from './grade.js';
import {Stage,moment} from './studio.js';
import {TXM,setTx,way} from './trans.js';
const trSrc=id=>TXM.get(id)?.src||(D.tr[id]?S.tr_head+D.tr[id]+S.tr_tail:null);
import {dur,startOf,clipAt,FILTER,clamp,seen,atMoment,trAt,srcAt,srcOf} from './model.js';
import {pieces,pieceAt,wholeWidth} from './text.js';
const S=D.shaders, PI=Math.PI;
const JOIN=`precision highp float;varying vec2 vUv;uniform sampler2D uTex;uniform float uAlpha;uniform vec2 uE;void main(){vec4 c=texture2D(uTex,vec2(vUv.x,1.0-vUv.y));vec2 e=min(vUv,1.0-vUv)/max(uE,vec2(1e-5));float a=c.a*uAlpha*clamp(min(e.x,e.y),0.0,1.0);gl_FragColor=vec4(c.rgb*a,a);}`;
const WHEEL=`precision highp float;varying vec2 vUv;uniform sampler2D uTex;uniform vec3 uLift;uniform vec3 uGam;uniform vec3 uGain;uniform vec3 uAll;uniform float uHal;uniform vec2 uPx;
void main(){vec3 k=texture2D(uTex,vUv).rgb;k=k*(1.0+uAll*0.5);k=k*(1.0+uGain*0.6)+uLift*0.30*(1.0-k)*(1.0-k);k=pow(clamp(k,0.0,1.0),exp2(-uGam*0.9));
if(uHal>0.001){vec3 s=vec3(0.0);for(int i=0;i<20;i++){float f=float(i)+0.5;float r=sqrt(f/20.0);float a=float(i)*2.39996;vec3 c=texture2D(uTex,vUv+vec2(cos(a),sin(a))*r*uPx*26.0).rgb;s+=max(c-0.62,0.0);}s/=20.0;k+=s*vec3(1.6,0.55,0.22)*uHal*1.5;}
gl_FragColor=vec4(clamp(k,0.0,1.0),1.0);}`;

import LUTS from './luts.js';
const VERT3=`#version 300 es
in vec4 aPos;out vec2 vUv;void main(){vUv=aPos.xy*0.5+0.5;gl_Position=aPos;}`,LUT=`#version 300 es
precision highp float;precision highp sampler3D;in vec2 vUv;out vec4 o;uniform sampler2D uTex;uniform sampler3D uLut;uniform float uK;void main(){vec4 c=texture(uTex,vUv);o=vec4(mix(c.rgb,texture(uLut,clamp(c.rgb,0.0,1.0)*(32.0/33.0)+0.5/33.0).rgb,uK),c.a);}`;
let lutData=null;export const lutsReady=typeof fetch==='undefined'?null:fetch(new URL('../a/luts.bin',import.meta.url)).then(r=>r.arrayBuffer()).then(b=>{lutData=new Uint8Array(b);photoCb();}).catch(e=>console.warn('looks',e));
const RAW=`precision highp float;varying vec2 vUv;uniform sampler2D uTex;uniform vec2 uPx;uniform float uN,uC;uniform float uR[15];
vec3 bend(vec3 x,float c,vec3 a){vec3 t=clamp(1.-abs(x-c)*4.,0.,1.);return t*t*(3.-2.*t)*a;}
void main(){vec4 q=texture2D(uTex,vUv);vec3 k=q.rgb;
if(uN+uC>.001){float y0=dot(k,vec3(.299,.587,.114));vec3 s=vec3(0.),sc=vec3(0.);float w=0.,wc=0.;for(int i=0;i<24;i++){float a=float(i)*2.39996,r=sqrt((float(i)+.5)/24.);vec2 o=vec2(cos(a),sin(a))*r;vec3 c=texture2D(uTex,vUv+o*uPx*(1.5+uN*3.)).rgb;float y=dot(c,vec3(.299,.587,.114));float d=(y-y0)/(.012+.10*uN);float g=exp(-d*d)*(1.-.5*r);s+=c*g;w+=g;vec3 e=texture2D(uTex,vUv+o*uPx*(3.+uC*9.)).rgb;float ye=dot(e,vec3(.299,.587,.114));float h=exp(-abs(ye-y0)*9.);sc+=(e-ye)*h;wc+=h;}
vec3 l=mix(k,(s+k)/(w+1.),clamp(uN*1.6,0.,1.));float yl=dot(l,vec3(.299,.587,.114));k=yl+mix(l-yl,(sc+(k-y0))/(wc+1.),clamp(uC*1.4,0.,1.));}
k+=(bend(k,0.,vec3(uR[0],uR[5],uR[10]))+bend(k,.25,vec3(uR[1],uR[6],uR[11]))+bend(k,.5,vec3(uR[2],uR[7],uR[12]))+bend(k,.75,vec3(uR[3],uR[8],uR[13]))+bend(k,1.,vec3(uR[4],uR[9],uR[14])))*.25;
gl_FragColor=vec4(clamp(k,0.,1.),q.a);}`,rawOn=c=>c.nl>0||c.nc>0||!!c.rgb?.some(x=>x);
// the way a film print looks: bright light rolls off softly and glows a little, black is never dead, strong colours get deeper in place of louder, edges are soft and not cut out
const FILMC=`precision highp float;varying vec2 vUv;uniform sampler2D uTex;uniform float uA;uniform vec2 uPx;
float L(vec3 c){return dot(c,vec3(.2126,.7152,.0722));}
void main(){vec4 q=texture2D(uTex,vUv);vec3 k=q.rgb;vec2 px=uPx;
vec3 s=vec3(0.);for(int i=0;i<8;i++){float a=float(i)*.7854;s+=texture2D(uTex,vUv+vec2(cos(a),sin(a))*px*1.15).rgb;}k=mix(k,s*.125,.30*uA);
vec3 g=vec3(0.);float w=0.;float j=fract(sin(dot(gl_FragCoord.xy,vec2(12.9898,78.233)))*43758.5453);for(int i=0;i<30;i++){float f=(float(i)+j)/30.,a=float(i)*2.39996+j*6.283;vec3 c=texture2D(uTex,vUv+vec2(cos(a),sin(a))*sqrt(f)*px*46.).rgb;float e=1.-f*.7;g+=c*smoothstep(.55,1.,L(c))*e;w+=e;}g/=w;
k=1.-(1.-k)*(1.-g*vec3(1.,.80,.60)*.15*uA);
float hi=max(k.r,max(k.g,k.b)),lo=min(k.r,min(k.g,k.b)),sat=hi>.001?(hi-lo)/hi:0.,y=L(k);
float yel=smoothstep(.10,.55,min(k.r,k.g)-k.b)*smoothstep(-.25,.02,k.g-k.r*.72),red=smoothstep(.14,.60,k.r-max(k.g,k.b)),grn=smoothstep(.10,.50,k.g-max(k.r,k.b));
float skin=smoothstep(.02,.10,k.r-k.g)*smoothstep(0.,.08,k.g-k.b)*(1.-smoothstep(.45,.65,sat))*smoothstep(.18,.40,k.r);
float cut=(.05+.12*smoothstep(.45,1.,sat)+.10*red+.13*yel+.14*grn)*(1.-.8*skin)*uA;k=mix(k,vec3(y),cut);k*=1.-uA*.11*(hi-lo)*(1.-.7*skin);
// curve: a quiet S in the middle, a long shoulder, an open toe
k=mix(k,pow(max(k,0.),vec3(1.20)),uA);vec3 c=k*k*(3.-2.*k);k=mix(k,c,.16*uA);
vec3 sh=vec3(.58)+.36*(1.-exp(-(max(k,.58)-.58)/.36));k=mix(k,mix(k,sh,step(.58,k)),uA);
k=k*(1.-.030*uA)+.026*uA;
y=L(k);k+=uA*(vec3(-.010,.003,.009)*(1.-smoothstep(0.,.45,y))+vec3(.014,.003,-.016)*smoothstep(.45,.95,y));
k=mix(k,vec3(L(k)),uA*.35*smoothstep(.80,1.,hi)*(1.-.5*skin));
k+=(j-.5)*1.4/255.;gl_FragColor=vec4(clamp(k,0.,1.),q.a);}`;
// clear edges without halos: strong where the picture is calm, careful where it already has contrast; flat places stay as they are
const SHARP=`precision highp float;varying vec2 vUv;uniform sampler2D uTex;uniform vec2 uPx;uniform float uS;
float Y(vec3 c){return dot(c,vec3(.299,.587,.114));}
void main(){vec4 q=texture2D(uTex,vUv);vec3 e=q.rgb,a=texture2D(uTex,vUv+vec2(0.,-uPx.y)).rgb,b=texture2D(uTex,vUv+vec2(-uPx.x,0.)).rgb,c=texture2D(uTex,vUv+vec2(uPx.x,0.)).rgb,d=texture2D(uTex,vUv+vec2(0.,uPx.y)).rgb;
vec3 f=texture2D(uTex,vUv+uPx*vec2(-1.,-1.)).rgb,g=texture2D(uTex,vUv+uPx*vec2(1.,-1.)).rgb,h=texture2D(uTex,vUv+uPx*vec2(-1.,1.)).rgb,i=texture2D(uTex,vUv+uPx).rgb;
float ye=Y(e),mn=min(min(min(Y(a),Y(b)),min(Y(c),Y(d))),ye),mx=max(max(max(Y(a),Y(b)),max(Y(c),Y(d))),ye);
float room=sqrt(clamp(min(mn,1.-mx)/max(mx,.001),0.,1.)),edge=smoothstep(.012,.06,mx-mn);
vec3 low=(a+b+c+d)*.15+(f+g+h+i)*.10;vec3 k=e+(e-low)*uS*(.9+1.5*room)*edge;
float yk=clamp(Y(k),mn-.10*uS,mx+.10*uS);
vec3 far=vec3(0.);for(int n=0;n<8;n++){float t=float(n)*.7854;far+=texture2D(uTex,vUv+vec2(cos(t),sin(t))*uPx*7.).rgb;}float micro=(ye-Y(far)*.125)*uS*.22*(1.-abs(ye-.5)*1.4);
gl_FragColor=vec4(clamp(e+(yk-ye)+micro,0.,1.),q.a);}`;
// contrast around a chosen point, detail of the middle tones, balance of three tone ranges, and skin
const dot0=z=>Math.abs(z[0])+Math.abs(z[1])+Math.abs(z[2])>.02;
// a fast camera: everything is drawn out along the way; also soft focus and the light going out
const WHIP=`precision highp float;varying vec2 vUv;uniform sampler2D uTex;uniform vec2 uV;uniform float uZm,uSo,uDk,uAs,uCa;
float h(vec2 p){return fract(sin(dot(p,vec2(12.9898,78.233)))*43758.5453);}
void main(){vec2 d=uV+(vUv-.5)*uZm;float j=h(gl_FragCoord.xy)-.5;vec4 s=vec4(0.);float w=0.;for(int i=0;i<22;i++){float f=(float(i)+.5+j*.9)/22.-.5;float a=float(i)*2.39996+j*3.;vec2 o=vec2(cos(a),sin(a)*uAs)*sqrt((float(i)+.5)/22.)*uSo*.016;vec2 p=vUv+d*f+o;p=abs(p);p=1.-abs(1.-p);float g=1.-.5*abs(f);s+=texture2D(uTex,p)*g;w+=g;}s/=w;if(uCa>0.){vec2 e=(vUv-.5);float k=dot(e,e)*4.*uCa*2.;s.r=texture2D(uTex,vUv+e*k+d*j*.3).r*.7+s.r*.3;s.b=texture2D(uTex,vUv-e*k+d*j*.3).b*.7+s.b*.3;if(dot(abs(d),vec2(1.))>.01){}}gl_FragColor=vec4(s.rgb*(1.-uDk),s.a);}`;
const PRO=`precision highp float;varying vec2 vUv;uniform sampler2D uTex;uniform vec2 uPx,uPv;uniform float uDet,uSkP;uniform vec3 uBs,uBm,uBh;uniform float uSk[4],uCal[6],uGlo,uTx,uBv,uMi;uniform vec4 uShp;
float l(vec3 c){return dot(c,vec3(.2126,.7152,.0722));}
float hue(vec3 c){float a=max(c.r,max(c.g,c.b)),b=min(c.r,min(c.g,c.b)),d=a-b;if(d<.0001)return 0.;float h=a==c.r?(c.g-c.b)/d:a==c.g?(c.b-c.r)/d+2.:(c.r-c.g)/d+4.;h*=60.;return h>180.?h-360.:h;}
// how much a colour is skin, from fair to dark
float skin(vec3 c){float a=max(c.r,max(c.g,c.b)),b=min(c.r,min(c.g,c.b)),s=(a-b)/max(a,.001),h=hue(c);return smoothstep(-6.,8.,h)*(1.-smoothstep(33.,44.,h))*smoothstep(.10,.22,s)*(1.-smoothstep(.66,.84,s))*smoothstep(.10,.22,a);}
vec3 blr(float r){vec3 s=vec3(0.);float w=0.;for(int i=0;i<12;i++){float f=(float(i)+.5)/12.,a=float(i)*2.39996;float g=exp(-f*1.2);s+=texture2D(uTex,vUv+vec2(cos(a),sin(a))*sqrt(f)*uPx*r).rgb*g;w+=g;}return s/w;}
void main(){vec4 q=texture2D(uTex,vUv);vec3 k=q.rgb;
if(uShp.x>.001){vec3 b=blr(uShp.y);float d=l(k)-l(b);float e=abs(d);float ms=smoothstep(uShp.w*.055,uShp.w*.055+.02,e+.0005)*step(.0001,uShp.w)+step(uShp.w,.0001);float lim=.05+.16*uShp.z;d=clamp(d*(1.+uShp.z),-lim,lim);float sk=skin(k);k+=d*uShp.x*2.4*ms*(1.-.45*sk);}
if(abs(uMi)>.001){float y0=l(k);k+=(l(q.rgb)-l(blr(7.)))*uMi*1.1*smoothstep(.02,.2,y0)*(1.-smoothstep(.7,.97,y0));}
if(abs(uTx)>.001){float sk=skin(k);if(sk>.01){float hp=l(q.rgb)-l(blr(4.5));hp=uTx<0.?clamp(hp,-.09,.09)*.62:hp*1.5;k+=hp*uTx*sk;}}
if(uCal[0]!=0.||uCal[1]!=0.||uCal[2]!=0.||uCal[3]!=0.||uCal[4]!=0.||uCal[5]!=0.){float g=min(k.r,min(k.g,k.b));vec3 c=k-g;vec3 R=vec3(1.,max(uCal[0],0.)*.45,max(-uCal[0],0.)*.45),G=vec3(max(-uCal[2],0.)*.45,1.,max(uCal[2],0.)*.45),B=vec3(max(uCal[4],0.)*.45,max(-uCal[4],0.)*.45,1.);vec3 n=c.r*R*(1.+uCal[1]*.6)+c.g*G*(1.+uCal[3]*.6)+c.b*B*(1.+uCal[5]*.6);float y0=l(k);n+=g;k=n+(y0-l(n));}
if(abs(uDet)>.001){float s=0.,w=0.,y=l(k);for(int i=0;i<24;i++){float f=(float(i)+.5)/24.,a=float(i)*2.39996;float v=l(texture2D(uTex,vUv+vec2(cos(a),sin(a))*sqrt(f)*uPx*22.).rgb);float g=exp(-abs(v-y)*5.);s+=v*g;w+=g;}float m=smoothstep(.04,.30,y)*(1.-smoothstep(.62,.95,y));k+=(y-s/w)*uDet*1.3*m;}
if(abs(uPv.x)>.0001)k=(k-uPv.y)*(1.+uPv.x*(uPv.x>0.?.9:.7))+uPv.y;
k=clamp(k,0.,1.);float y=l(k);vec3 b=uBs*pow(1.-y,2.)+uBm*4.*y*(1.-y)*.6+uBh*y*y;if(dot(abs(b),vec3(1.))>.0001){k=clamp(k+b*.22,0.,1.);k+=(y-l(k))*.75;}
float m=skin(clamp(k,0.,1.));
if(uSkP>.001&&m>.001){y=l(k);vec3 c=k-y;float n=length(c);vec3 d=normalize(vec3(1.,.40,.06)-l(vec3(1.,.40,.06)));float cap=.10+.30*y;float t=min(n,mix(n,cap,step(cap,n)*.7));vec3 z=y+d*t;k=mix(k,z,m*uSkP*.55);k*=1.+m*uSkP*.10*(1.-smoothstep(.18,.55,y));}
if(abs(uSk[0])+abs(uSk[1])+abs(uSk[2])+abs(uSk[3])>.001){k+=m*(vec3(.11,.02,-.11)*uSk[0]+vec3(.07,-.075,.05)*uSk[1]);k*=1.+m*uSk[2]*.45*mix(.35,1.,smoothstep(.10,.42,l(k)));float v=l(k);k=mix(k,v+(k-v)*(1.+uSk[3]*(uSk[3]>0.?.9:.85)),m);}
if(abs(uBv)>.001){float v=l(k),mx=max(k.r,max(k.g,k.b)),sa=(mx-min(k.r,min(k.g,k.b)))/max(mx,.01);k=mix(k,v+(k-v)*(1.+uBv*(uBv>0.?.85*(1.-smoothstep(.55,.95,sa))*smoothstep(.04,.2,sa):.9)),1.-m);}
if(uGlo>.001){vec3 s=vec3(0.);for(int i=0;i<20;i++){float f=(float(i)+.5)/20.,a=float(i)*2.39996;vec3 c=texture2D(uTex,vUv+vec2(cos(a),sin(a))*sqrt(f)*uPx*46.).rgb;s+=max(c-.30,0.)*(1.2-f);}s/=14.;k=1.-(1.-clamp(k,0.,1.))*(1.-s*uGlo*.55);}
gl_FragColor=vec4(clamp(k,0.,1.),q.a);}`,proOn=c=>{const x=c.cg;return !!x&&(!!x.det||!!x.glow||!!x.tx||!!x.bgv||!!x.mic||!!x.shp?.[0]||!!x.cal?.some(v=>v)||!!x.skP||!!x.sk?.some(v=>v)||!!x.bal?.some(v=>v)||(x.pv??.5)!==.5&&!!c.adj[1]);};
const UNP=`precision highp float;varying vec2 vUv;uniform sampler2D uTex;void main(){vec4 c=texture2D(uTex,vec2(vUv.x,1.-vUv.y));float a=max(c.a,max(c.r,max(c.g,c.b)));gl_FragColor=vec4(a>.003?c.rgb/a:vec3(0.),a);}`;
const DARK=`precision highp float;uniform float uAlpha;void main(){gl_FragColor=vec4(0.0,0.0,0.0,uAlpha);}`;
const CALM=`precision highp float;varying vec2 vUv;uniform sampler2D uTex;uniform vec2 uPx;void main(){vec3 a=vec3(0.);float w=0.;for(int i=0;i<81;i++){vec2 d=vec2(mod(float(i),9.)-4.,floor(float(i)/9.)-4.);float g=exp(-dot(d,d)/9.);a+=texture2D(uTex,vUv+d*uPx).rgb*g;w+=g;}gl_FragColor=vec4(a/w,1.);}`;
const CROSS=`precision highp float;varying vec2 vUv;uniform sampler2D uFrom;uniform sampler2D uTo;uniform float progress;void main(){gl_FragColor=mix(texture2D(uFrom,vUv),texture2D(uTo,vUv),progress);}`;
// a part of the picture only; upside down; a shape; colours of two pictures together
const CROPS=`precision highp float;varying vec2 vUv;uniform sampler2D uTex;uniform vec4 uC;void main(){gl_FragColor=texture2D(uTex,uC.xy+vUv*uC.zw);}`,FLIP=`precision highp float;varying vec2 vUv;uniform sampler2D uTex;void main(){gl_FragColor=vec4(texture2D(uTex,vec2(vUv.x,1.-vUv.y)).rgb,1.);}`;
const STEADY=`precision highp float;varying vec2 vUv;uniform sampler2D uTex;uniform vec4 uS;uniform float uAs;void main(){vec2 c=(vUv-.5)*vec2(uAs,1.)/uS.w;float a=cos(uS.z),b=sin(uS.z);c=vec2(a*c.x-b*c.y,b*c.x+a*c.y);vec2 p=c/vec2(uAs,1.)+.5+uS.xy;p=1.-abs(1.-abs(p));gl_FragColor=texture2D(uTex,p);}`;
const TILT=`precision highp float;varying vec2 vUv;uniform sampler2D uTex;uniform vec2 uV;uniform float uL;void main(){vec2 c=vUv-.5;float w=1.+c.x*uV.x+c.y*uV.y;vec2 p=c/max(w,.05)+.5;vec2 e=smoothstep(vec2(0.),vec2(.0016),p)*smoothstep(vec2(0.),vec2(.0016),1.-p);vec4 k=texture2D(uTex,clamp(p,0.,1.));float m=e.x*e.y;gl_FragColor=uL>.5?vec4(k.rgb,k.a*m):vec4(k.rgb*m,1.);}`;
const MASK=`precision highp float;varying vec2 vUv;uniform sampler2D uTex;uniform vec4 uB;uniform float uT,uA,uF,uI,uAs,uL,uR;
float seg(vec2 p,float n,float m){float an=3.14159265/n,en=3.14159265/m;vec2 ac=vec2(cos(an),sin(an)),ec=vec2(cos(en),sin(en));float b=mod(atan(p.x,p.y),2.*an)-an;p=length(p)*vec2(cos(b),abs(sin(b)));p-=ac;p+=ec*clamp(-dot(p,ec),0.,ac.y/ec.y);return length(p)*sign(p.x);}
float heart(vec2 p){p.x=abs(p.x);p.y+=.55;p*=.95;if(p.y+p.x>1.)return sqrt(dot(p-vec2(.25,.75),p-vec2(.25,.75)))-.35355;return sqrt(min(dot(p-vec2(0.,1.),p-vec2(0.,1.)),dot(p-.5*max(p.x+p.y,0.),p-.5*max(p.x+p.y,0.))))*sign(p.x-p.y);}
void main(){vec4 k=texture2D(uTex,vUv);vec2 c=(vUv-vec2(uB.x,1.-uB.y))*vec2(uAs,1.);float a=cos(uA),b=sin(uA);c=vec2(a*c.x-b*c.y,b*c.x+a*c.y);vec2 h=max(uB.zw*vec2(uAs,1.)*.5,vec2(.002));float s=min(h.x,h.y),d;
if(uT<1.5)d=(length(c/h)-1.)*s;else if(uT<2.5){float r=uR*s;vec2 q=abs(c)-h+r;d=length(max(q,0.))+min(max(q.x,q.y),0.)-r;}else if(uT<3.5)d=-c.y;else if(uT<4.5)d=abs(c.y)-h.y;else if(uT<5.5)d=heart(c/h*.62)*s/.62;else d=seg(c/h,5.,3.2)*s;
float f=max(uF*.45,.0016);float m=smoothstep(f*.5,-f*.5,d);if(uI>.5)m=1.-m;gl_FragColor=uL>.5?vec4(k.rgb,k.a*m):vec4(k.rgb*m,1.);}`;
export const MASKS=['None','Circle','Box','Line','Band','Heart','Star'];
export const BLENDS=['Normal','Screen','Multiply','Overlay','Soft light','Hard light','Add','Lighten','Darken','Colour dodge','Colour burn','Difference','Exclusion'];
const JOINB=`precision highp float;varying vec2 vUv;uniform sampler2D uTex,uBase;uniform float uAlpha,uMode;uniform vec2 uE,uRes;
float sl(float b,float s){return s<.5?b-(1.-2.*s)*b*(1.-b):b+(2.*s-1.)*((b<.25?((16.*b-12.)*b+4.)*b:sqrt(b))-b);}
void main(){vec4 c=texture2D(uTex,vec2(vUv.x,1.0-vUv.y));vec2 e=min(vUv,1.0-vUv)/max(uE,vec2(1e-5));float a=c.a*uAlpha*clamp(min(e.x,e.y),0.0,1.0);vec3 s=c.rgb,b=texture2D(uBase,gl_FragCoord.xy/uRes).rgb,r=s;
if(uMode<1.5)r=1.-(1.-b)*(1.-s);else if(uMode<2.5)r=b*s;else if(uMode<3.5)r=mix(2.*b*s,1.-2.*(1.-b)*(1.-s),step(.5,b));else if(uMode<4.5)r=vec3(sl(b.r,s.r),sl(b.g,s.g),sl(b.b,s.b));else if(uMode<5.5)r=mix(2.*b*s,1.-2.*(1.-b)*(1.-s),step(.5,s));else if(uMode<6.5)r=b+s;else if(uMode<7.5)r=max(b,s);else if(uMode<8.5)r=min(b,s);else if(uMode<9.5)r=b/max(1.-s,.004);else if(uMode<10.5)r=1.-(1.-b)/max(s,.004);else if(uMode<11.5)r=abs(b-s);else r=b+s-2.*b*s;
r=clamp(r,0.,1.);gl_FragColor=vec4(r*a,a);}`;
const clipSrc=(fx,hsl,key,layer)=>`#define FX ${fx>100?0:fx|0}\n#define HSL ${hsl?1:0}\n#define KEY ${key?1:0}\n#define LAYER ${layer?1:0}\n`+S.clip,hslOn=c=>c.adj.slice(18,42).some(x=>x);
export function pose(c,t,still){
  const p={a:1,s:1,x:0,y:0,r:0},d=dur(c)/1000;
  if(c.move>0){const k=clamp(t/d,-.25,1.25),q=k-.5;[,()=>p.s*=1.02+.16*k,()=>p.s*=1.18-.16*k,()=>{p.s*=1.16;p.x-=.13*q;},()=>{p.s*=1.16;p.x+=.13*q;},()=>{p.s*=1.16;p.y-=.13*q;},()=>{p.s*=1.1+.12*k;p.r+=.05*q;}][c.move]?.();}
  const go=(id,k)=>{k=clamp(k,0,1);const e=1-(1-k)**3,q=1-e;switch(id){
    case 1:p.a*=k;break;case 2:p.s*=1+.6*q;p.a*=Math.min(1,k*2);break;case 3:p.s*=Math.max(.05,e);p.a*=Math.min(1,k*2);break;
    case 4:p.x-=q;break;case 5:p.x+=q;break;case 6:p.y-=q;break;case 7:p.y+=q;break;case 8:p.r+=q*1.6;p.s*=1+.8*q;p.a*=Math.min(1,k*2);break;
    case 9:p.s*=k>=1?1:1+.18*Math.sin(k*3*PI)*(1-k)-.35*q;break;}};
  if(c.ain>0&&t<c.aind)go(c.ain,t/c.aind);
  if(!still&&c.aout>0&&t>d-c.aoutd)go(c.aout,(d-t)/c.aoutd);
  return p;}

export class Renderer{
  constructor(canvas,keep,live){this.c=canvas;this.live=live;const g=this.g=canvas.getContext('webgl2',{alpha:false,antialias:false,preserveDrawingBuffer:!!keep,powerPreference:'high-performance'});
    if(!g)throw new Error('This computer has no WebGL 2. Update the graphics driver.');
    this.progs=new Map();this.making=new Map();this.luts=new Map();this.par=g.getExtension('KHR_parallel_shader_compile');this.tex=new Map();this.targets=new Map();this.txt=new Map();
    const b=g.createBuffer();g.bindBuffer(g.ARRAY_BUFFER,b);g.bufferData(g.ARRAY_BUFFER,new Float32Array([-1,-1,0,1,1,-1,0,1,-1,1,0,1,1,1,0,1]),g.STATIC_DRAW);g.enableVertexAttribArray(0);g.vertexAttribPointer(0,4,g.FLOAT,false,0,0);}
  /** On the screen nothing waits for the graphics driver: a program that is still being built gives null, and something simpler is drawn meanwhile. */
  ask(frag){let p=this.progs.get(frag);if(p)return p;if(!this.live||!this.par)return this.prog(frag);const g=this.g;let w=this.making.get(frag);if(!w){this.making.set(frag,w=this.link(frag));return null;}
    if(!g.getProgramParameter(w.id,this.par.COMPLETION_STATUS_KHR))return null;this.making.delete(frag);return this.wrap(frag,w);}
  /** Builds beforehand what this project will need. */
  warm(p){if(!this.live)return false;let busy=false;const a=f=>{if(!this.ask(f))busy=true;};for(const[l,y]of[[p.clips,0],[p.layers,1]])for(const c of l){a(clipSrc(c.fx,hslOn(c),c.key,y));if(!y&&c.tr&&trSrc(c.tr))a(trSrc(c.tr));if(c.wheel)a(WHEEL);if(c.lut)a(LUT);if(rawOn(c))a(RAW);if(c.film>0)a(FILMC);if(proOn(c))a(PRO);if(c.cube)a(LUT);if(c.sh>0)a(SHARP);if(c.fx>100&&D.fxsrc[c.fx])a(FXHEAD+D.fxsrc[c.fx]);if(c.fxs)for(const x of c.fxs)a(x.id>100?FXHEAD+(D.fxsrc[x.id]||D.fxsrc[101]):clipSrc(x.id,false,false,y));if(c.mask?.t)a(MASK);if(c.stab?.on)a(STEADY);if(c.tilt)a(TILT);for(const x of[caOf(c.ain),caOf(c.aout),coOf(c.combo)])if(x)a(x.src);}return busy;}
  prog(frag,vert=S.vert){return this.progs.get(frag)||this.wrap(frag,this.link(frag,vert));}
  link(frag,vert=S.vert){if(frag===LUT)vert=VERT3;const g=this.g,mk=(t,s)=>{const x=g.createShader(t);g.shaderSource(x,s);g.compileShader(x);return x;};
    const id=g.createProgram(),v=mk(g.VERTEX_SHADER,vert),f=mk(g.FRAGMENT_SHADER,frag);g.attachShader(id,v);g.attachShader(id,f);g.bindAttribLocation(id,0,'aPos');g.linkProgram(id);return{id,f};}
  wrap(frag,{id,f}){const g=this.g;let p;
    if(!g.getProgramParameter(id,g.LINK_STATUS))throw new Error('shader: '+(g.getShaderInfoLog(f)||g.getProgramInfoLog(id)));
    const loc=new Map(),l=n=>{if(!loc.has(n))loc.set(n,g.getUniformLocation(id,n));return loc.get(n);};
    p={use:()=>g.useProgram(id),i:(n,x)=>g.uniform1i(l(n),x),f:(n,x)=>g.uniform1f(l(n),x),f2:(n,a,b)=>g.uniform2f(l(n),a,b),f3:(n,a)=>g.uniform3f(l(n),a[0],a[1],a[2]),fv:(n,a)=>g.uniform1fv(l(n),a),m4:(n,a)=>g.uniformMatrix4fv(l(n),false,a),
      tex:(n,t,u)=>{g.activeTexture(g.TEXTURE0+u);g.bindTexture(g.TEXTURE_2D,t);g.uniform1i(l(n),u);}};
    this.progs.set(frag,p);return p;}
  draw(){this.g.drawArrays(this.g.TRIANGLE_STRIP,0,4);}
  flat(col){const k='flat'+col,g=this.g;let t=this.flats?.get(k);if(t)return t;t=this.newTex();const v=[1,3,5].map(i=>parseInt(col.slice(i,i+2),16));g.pixelStorei(g.UNPACK_PREMULTIPLY_ALPHA_WEBGL,false);g.texImage2D(g.TEXTURE_2D,0,g.RGBA,1,1,0,g.RGBA,g.UNSIGNED_BYTE,new Uint8Array([...v,255]));(this.flats??=new Map()).set(k,t);return t;}
  soft(){let t=this.flats?.get('soft');if(t)return t;const g=this.g,N=64,d=new Uint8Array(N*N*4),e=x=>{const q=Math.min(1,Math.min(x,1-x)/.20);return q*q*(3-2*q);};for(let y=0;y<N;y++)for(let x=0;x<N;x++)d[(y*N+x)*4+3]=255*e((x+.5)/N)*e((y+.5)/N);t=this.newTex();g.pixelStorei(g.UNPACK_PREMULTIPLY_ALPHA_WEBGL,false);g.texImage2D(g.TEXTURE_2D,0,g.RGBA,N,N,0,g.RGBA,g.UNSIGNED_BYTE,d);(this.flats??=new Map()).set('soft',t);return t;}
  newTex(){const g=this.g,t=g.createTexture();g.bindTexture(g.TEXTURE_2D,t);for(const[k,v]of[[g.TEXTURE_MIN_FILTER,g.LINEAR],[g.TEXTURE_MAG_FILTER,g.LINEAR],[g.TEXTURE_WRAP_S,g.CLAMP_TO_EDGE],[g.TEXTURE_WRAP_T,g.CLAMP_TO_EDGE]])g.texParameteri(g.TEXTURE_2D,k,v);return t;}
  target(name,w,h){let t=this.targets.get(name);const g=this.g;if(t&&t.w===w&&t.h===h)return t;if(t){g.deleteTexture(t.tex);g.deleteFramebuffer(t.fb);}
    const tex=this.newTex();g.texImage2D(g.TEXTURE_2D,0,g.RGBA,w,h,0,g.RGBA,g.UNSIGNED_BYTE,null);const fb=g.createFramebuffer();g.bindFramebuffer(g.FRAMEBUFFER,fb);g.framebufferTexture2D(g.FRAMEBUFFER,g.COLOR_ATTACHMENT0,g.TEXTURE_2D,tex,0);
    t={tex,fb,w,h};this.targets.set(name,t);return t;}
  /** Another size of the screen picture: the old picture stays to be seen until a new one is drawn. */
  resize(w,h){const g=this.g,W=this.c.width,H=this.c.height,t=this.newTex();g.bindFramebuffer(g.FRAMEBUFFER,null);g.activeTexture(g.TEXTURE0);g.bindTexture(g.TEXTURE_2D,t);/* the screen has no transparency, so its copy has none either */g.copyTexImage2D(g.TEXTURE_2D,0,g.RGB,0,0,W,H,0);this.c.width=w;this.c.height=h;this.into(null);g.disable(g.BLEND);const q=this.prog(S.copy);q.use();q.tex('uTex',t,0);this.draw();g.deleteTexture(t);}
  into(t){const g=this.g;g.bindFramebuffer(g.FRAMEBUFFER,t?t.fb:null);g.viewport(0,0,t?t.w:this.c.width,t?t.h:this.c.height);}
  /** src: {img,w,h,v} v changes when the picture changes. */
  upload(key,src){const g=this.g;let t=this.tex.get(key);if(!t){t={tex:this.newTex(),v:null,w:1,h:1,used:0};this.tex.set(key,t);}
    t.used=performance.now();
    if(src&&src.img&&(t.v!==src.v||src.v==null)){g.activeTexture(g.TEXTURE0);g.bindTexture(g.TEXTURE_2D,t.tex);g.pixelStorei(g.UNPACK_PREMULTIPLY_ALPHA_WEBGL,false);
      try{g.texImage2D(g.TEXTURE_2D,0,g.RGBA,g.RGBA,g.UNSIGNED_BYTE,src.img);t.v=src.v;t.w=src.w;t.h=src.h;t.ok=true;
        // a much larger picture is made small in good steps, otherwise fine lines flicker
        const mip=g.generateMipmap&&!this.live&&Math.min(src.w/this.c.width,src.h/this.c.height)>1.35;if(mip)g.generateMipmap(g.TEXTURE_2D);if(!!t.mip!==!!mip){g.texParameteri(g.TEXTURE_2D,g.TEXTURE_MIN_FILTER,mip?g.LINEAR_MIPMAP_LINEAR:g.LINEAR);t.mip=mip;}}catch(e){console.warn('texture',e);}}
    return t.ok?t:null;}
  /** The picture of a video. In slow motion src.m is the moment of this picture in the file and src.at the moment that is wanted, in seconds: what lies between two pictures is made here. */
  /** Keeps the last pictures of a slow video while it plays, so that there is always one before and one after the moment that is shown. */
  keep(rid,src){const M=this.ring??=new Map();let R=M.get(rid);if(!R){R={l:[],n:0};M.set(rid,R);}R.used=performance.now();for(const[q,o]of M)if(R.used-o.used>5000)M.delete(q);const z=R.l.at(-1);if(z&&z.v===src.v)return R;if(z&&(src.m<=z.m||src.m-z.m>.3)){if(src.m===z.m)return R;R.l=[];}
    const k=R.n++%6;R.l=R.l.filter(q=>q.k!==k);if(this.upload(rid+'~'+k,src))R.l.push({k,m:src.m,v:src.v});return R;}
  frame(id,src){if(!src||src.m==null)return this.upload(id,src);
    if(src.rid){const R=this.keep(src.rid,src),T=q=>this.upload(src.rid+'~'+q.k,null),l=R.l;if(!l.length)return null;const at=src.at;let i=l.length-1;while(i>0&&l[i].m>at)i--;const a=l[i],b=l[i+1];if(!b||at<=a.m)return T(a);const k=clamp((at-a.m)/(b.m-a.m),0,1),A=T(a),B=T(b);if(!A||!B||k<.02||A.w!==B.w)return A;if(k>.98)return B;this.flow??=new Flow(this);return this.flow.mid(src.rid,a.v+'|'+b.v,A,B,k)||(k<.5?A:B);}
    const s=(this.slow??=new Map()).get(id)||{slot:0,m:[null,null],v:[null,null]};this.slow.set(id,s);
    const put=(x,k)=>{const t=this.upload(id+'~'+k,x);if(t){s.m[k]=x.m;s.v[k]=x.v;}return t;};
    if(src.a&&s.v[0]!==src.a.v&&s.v[1]!==src.a.v){s.slot^=1;put(src.a,s.slot);}
    if(s.v[s.slot]!==src.v){if(s.v[s.slot^1]===src.v)s.slot^=1;else{s.slot^=1;if(!put(src,s.slot))return null;}}
    const b=this.upload(id+'~'+s.slot,null),a=this.upload(id+'~'+(s.slot^1),null),m1=s.m[s.slot],m0=s.m[s.slot^1];if(!b)return null;const d=m1-m0;if(!a||m0==null||!(d>.001&&d<.21)||a.w!==b.w||a.h!==b.h)return b;
    const k=clamp((src.a?src.at-m0:src.at-d-m0)/d,0,1);if(k<.02)return a;if(k>.98)return b;this.flow??=new Flow(this);return this.flow.mid(id,s.v[0]+'|'+s.v[1]+'|'+s.slot,a,b,k)||(k<.5?a:b);}
  /** A scene of the photo studio, drawn like a picture of the size of the film. With motion blur the camera's shutter is open for a while. */
  scene(c,lt,W,H){const st=this.stage??=new Stage(this),d=dur(c),n=this.live||/^[cpiwtdgfkl]_/.test(c.sc.t)?1:Math.max(1,Math.round((c.sc.cam?.mb??.5)*8)),o=this.target('scene',W,H),clear=c.sc.bg?.clear;let ok=true;const uris=[...c.sc.photos.map(p=>p.uri),...(c.sc.bg?.uri?[c.sc.bg.uri]:[])];for(const u of uris)if(!photo(u)&&!st.ph.has(u))ok=false;if(!ok){this.late=true;return null;}
    for(let i=0;i<n;i++){const t=Math.max(0,Math.min(d,lt+(n>1?((i+.5)/n-.5)*18:0))),to=n>1?this.target('scene1',W,H):o;const M=moment(c.sc,t/d,t/1000,W/H,d/1000);if(!st.draw(M,to,W,H,photo,clear)){this.late=true;return null;}if(M.post){const z=M.post;this.pass(WHIP,to,W,H,q=>{q.f2('uV',z[0],z[1]);q.f('uZm',z[2]);q.f('uSo',z[3]);q.f('uDk',z[4]);q.f('uAs',W/H);q.f('uCa',dot0(z)?0:z[5]||0);});}if(n>1){const g=this.g;this.into(o);if(i){g.enable(g.BLEND);g.blendColor(0,0,0,1/(i+1));g.blendFunc(g.CONSTANT_ALPHA,g.ONE_MINUS_CONSTANT_ALPHA);}else g.disable(g.BLEND);const q=this.prog(S.copy);q.use();q.tex('uTex',to.tex,0);this.draw();g.disable(g.BLEND);}}
    return o;}
  /** How a video comes, goes and moves all the time. */
  anim(c,dst,W,H,t,still,layer){const d=dur(c)/1000,go=(x,k,D,i=1)=>x&&this.pass(x.src,dst,W,H,q=>{q.f2('uR',W,H);q.f('uK',k);q.f('uD',D);q.f('uT',Math.max(0,t));q.f('uI',i);q.f('uL',layer?1:0);});
    if(c.combo)go(coOf(c.combo),clamp(t/d,0,1),1,c.comboI??1);if(c.ain>100&&t<c.aind)go(caOf(c.ain),t/c.aind,1);if(!still&&c.aout>100&&t>d-c.aoutd)go(caOf(c.aout),(d-t)/c.aoutd,-1);}
  tidy(){this.stage?.tidy();const n=performance.now(),g=this.g;for(const[k,t]of this.tex)if(n-t.used>9000){g.deleteTexture(t.tex);this.tex.delete(k);}}
  forget(){for(const t of this.tex.values())this.g.deleteTexture(t.tex);this.tex.clear();}

  clip(c,tx,W,H,t,dst,{still,layer,alpha=true}={}){
    const id0=c.id;if(this.raw===c.id)c={...c,adj:new Array(53).fill(0),filter:''};const g=this.g,w=tx.w,h=tx.h,turned=c.rot90%2!==0,rw=turned?h:w,rh=turned?w:h,kx=W/rw,ky=H/rh;
    const p=layer?{a:1,s:1,x:0,y:0,r:0}:pose(c,still?dur(c)/1000:t,still),bg=layer?0:c.bg;
    g.disable(g.BLEND);let bgT=null;
    if(bg===1){const s=c.sld?84:48;bgT=this.target('bg',Math.max(8,W>H?Math.round(s*W/H):s),Math.max(8,H>W?Math.round(s*H/W):s));this.into(bgT);const q=this.prog(S.bg);q.use();q.tex('uTex',tx.tex,0);q.f2('uOut',W,H);q.f2('uSrc',w,h);q.f('uFlipY',1);q.f('uAng',c.rot90*PI/2);q.f2('uMir',c.mx?-1:1,c.my?-1:1);q.f('uRot',turned?1:0);this.draw();if(c.sld){const b=this.target('bg2',bgT.w,bgT.h);this.into(b);const z=this.prog(CALM);z.use();z.tex('uTex',bgT.tex,0);z.f2('uPx',1/bgT.w,1/bgT.h);this.draw();bgT=b;}}
    this.into(dst);
    const plain=this.raw===id0;const q=this.ask(clipSrc(c.fx,hslOn(c),c.key,layer))||(this.late=true,this.prog(clipSrc(0,false,false,layer)));
    q.use();q.tex('uTex',tx.tex,0);q.tex('uBg',bgT?bgT.tex:tx.tex,1);q.f2('uOut',W,H);q.f2('uSrc',w,h);q.f('uFlipY',1);
    q.f('uPx',(layer||c.fit==='fill'?Math.max(kx,ky):Math.min(kx,ky))*(layer?1:c.zoom)*p.s);
    q.f('uAng',c.rot90*PI/2+(layer?0:c.ang*PI/180)+p.r);q.f2('uOff',(layer?0:c.ox)+p.x,-((layer?0:c.oy)+p.y));q.f2('uMir',c.mx?-1:1,c.my?-1:1);
    q.f('uBgMode',bg);q.f3('uBgCol',c.bgCol);q.f('uAlpha',p.a);{const A=c.adj.slice(0,53);if(proOn(c)&&(c.cg.pv??.5)!==.5)A[1]=0;q.fv('uA',A);}const F=FILTER[c.filter];q.fv('uF',F||new Array(16).fill(0));q.f('uFi',F?c.fi:0);
    if(c.key){q.f3('uKeyCol',c.keyCol);q.f3('uKey',c.keySet);}q.f('uFxI',c.fxi);q.f('uT',Math.max(0,t));this.draw();
    if(!plain&&rawOn(c))this.pass(RAW,dst,W,H,q=>{q.f2('uPx',Math.max(1,W/1280)/W,Math.max(1,W/1280)/H);q.f('uN',c.nl||0);q.f('uC',c.nc||0);q.fv('uR',c.rgb||new Array(15).fill(0));});
    if(!plain&&c.sh>0)this.pass(SHARP,dst,W,H,q=>{q.f2('uPx',Math.max(1,W/1920)/W,Math.max(1,W/1920)/H);q.f('uS',c.sh);});
    if(!plain&&c.fx>100&&D.fxsrc[c.fx])this.pass(FXHEAD+D.fxsrc[c.fx],dst,W,H,q=>{q.f2('uR',W,H);q.f('uT',Math.max(0,t+(c.fxt||0)));q.f('uI',c.fxi);});
    if(!plain&&c.fxs)for(const x of c.fxs)this.again(x,dst,W,H,t,layer);}
  /** One more effect on top of the first one. */
  again(x,dst,W,H,t,layer){if(!x.id||x.off)return;if(x.id>100){if(D.fxsrc[x.id])this.pass(FXHEAD+D.fxsrc[x.id],dst,W,H,q=>{q.f2('uR',W,H);q.f('uT',Math.max(0,t));q.f('uI',x.k);});return;}
    this.pass(clipSrc(x.id,false,false,layer),dst,W,H,q=>{const o=this.targets.get('pass');q.tex('uBg',o.tex,1);q.f2('uOut',W,H);q.f2('uSrc',W,H);q.f('uFlipY',0);q.f('uPx',1);q.f('uAng',0);q.f2('uOff',0,0);q.f2('uMir',1,1);q.f('uBgMode',0);q.f3('uBgCol',[0,0,0]);q.f('uAlpha',1);q.fv('uA',new Array(53).fill(0));q.fv('uF',new Array(16).fill(0));q.f('uFi',0);q.f('uFxI',x.k);q.f('uT',Math.max(0,t));});}
  /** The part of the picture that was chosen with Crop, and a steady hand: before everything else. */
  part(c,tx){const g=this.g;if(c._st){const s=c._st,o=this.target('steady',tx.w,tx.h);this.into(o);g.disable(g.BLEND);const q=this.ask(STEADY);if(q){q.use();q.tex('uTex',tx.tex,0);g.uniform4f(g.getUniformLocation(g.getParameter(g.CURRENT_PROGRAM),'uS'),s[0],s[1],s[2],s[3]);q.f('uAs',tx.w/tx.h);this.draw();tx={tex:o.tex,w:tx.w,h:tx.h};}else this.late=true;}
    const k=c.crop;if(!k||!k.some(v=>v>.0005))return tx;const w=Math.max(2,Math.round(tx.w*(1-k[0]-k[2]))),h=Math.max(2,Math.round(tx.h*(1-k[1]-k[3]))),o=this.target('crop',w,h);this.into(o);g.disable(g.BLEND);const q=this.prog(CROPS);q.use();q.tex('uTex',tx.tex,0);g.uniform4f(g.getUniformLocation(g.getParameter(g.CURRENT_PROGRAM),'uC'),k[0],k[1],1-k[0]-k[2],1-k[1]-k[3]);this.draw();return{tex:o.tex,w,h};}
  /** A shape and a lean in depth, over the finished picture. */
  shape(c,dst,W,H,layer){const t=c.tilt;if(t&&(t[0]||t[1]))this.pass(TILT,dst,W,H,q=>{q.f2('uV',t[0],t[1]);q.f('uL',layer?1:0);});const m=c.mask;if(m?.t)this.pass(MASK,dst,W,H,q=>{const g=this.g;g.uniform4f(g.getUniformLocation(g.getParameter(g.CURRENT_PROGRAM),'uB'),m.x,m.y,m.w,m.h);q.f('uT',m.t);q.f('uA',(m.a||0)*PI/180);q.f('uF',m.f||0);q.f('uI',m.inv?1:0);q.f('uAs',W/H);q.f('uL',layer?1:0);q.f('uR',m.r||0);});}
  /** One more step over a picture that is already drawn. */
  pass(src,dst,W,H,set){if(!this.ask(src)){this.late=true;return;}const o=this.target('pass',W,H);this.into(o);let q=this.prog(S.copy);q.use();q.tex('uTex',dst.tex,0);this.draw();this.into(dst);q=this.prog(src);q.use();q.tex('uTex',o.tex,0);set(q);this.draw();}

  /** t in ms. get(shot, msInSource, role) gives {img,w,h,v} or null while it is still loading. */
  render(p,t,get,opt={}){
    const g=this.g,W=this.c.width,H=this.c.height,base=this.target('base',W,H);this.late=false;
    if(opt.hold&&p.clips.length){const i=clipAt(p,t),c=p.clips[i],lt=t-startOf(p,i);if(lt>=0&&lt<dur(c)+1&&!get(c,srcOf(c,lt),'now'))return false;
      /* the same for a transition and for videos on top: nothing disappears for a moment while it is on its way */if(opt.wait){const x=trAt(p,t);if(x&&trSrc(p.clips[x.b].tr)){const A=p.clips[x.a],B=p.clips[x.b];for(const[q,l,r]of[[A,dur(A)+t-x.cut,t<x.cut?'now':'tail'],[B,t-x.cut,t<x.cut?'head':'now']])if(!q.sc&&!q.hid&&!get(q,srcAt(q,l),r))return false;}for(const q of p.layers){const l=t-q.startMs;if(!q.hid&&!q.sc&&!q.adjl&&l>=0&&l<dur(q)&&!get(q,srcOf(q,l),'now'))return false;}}}
    this.into(base);g.disable(g.BLEND);g.clearColor(0,0,0,1);g.clear(g.COLOR_BUFFER_BIT);
    const i=p.clips.length?clipAt(p,t):-1;
    // one clip with all its colours and fades, drawn into dst
    const one=(c,lt,role,dst)=>{if(c.hid){this.into(dst);g.clearColor(0,0,0,1);g.clear(g.COLOR_BUFFER_BIT);return;}let tx=c.sc?this.scene(c,clamp(lt,0,dur(c)),W,H):this.frame(c.id,get(c,srcAt(c,lt),role));if(!tx){this.into(dst);g.clear(g.COLOR_BUFFER_BIT);return;}const L=clamp(lt,0,dur(c));c=atMoment(c,L);tx=this.part(c,tx);this.clip(c,tx,W,H,L/1000,dst,{still:lt>dur(c)});if(this.raw!==c.id){if(c.wheel)this.wheel(c.wheel,dst,W,H);this.film(c,dst,W,H);this.pro(c,dst,W,H);if(this.split?.id===c.id){const o=this.raw,b=this.target('split',W,H);this.raw=c.id;this.clip(c,tx,W,H,L/1000,b,{still:lt>dur(c)});this.raw=o;this.into(dst);g.enable(g.SCISSOR_TEST);g.scissor(0,0,Math.round(W*this.split.x),H);const q=this.prog(S.copy);q.use();q.tex('uTex',b.tex,0);this.draw();g.disable(g.SCISSOR_TEST);}}if(this.raw!==c.id)this.shape(c,dst,W,H);this.anim(c,dst,W,H,L/1000,lt>dur(c));
      const k=seen(c,L)*(c.alpha??1);if(k<.999&&role==='now'){this.into(dst);g.enable(g.BLEND);g.blendFunc(g.SRC_ALPHA,g.ONE_MINUS_SRC_ALPHA);const q=this.prog(DARK);q.use();q.f('uAlpha',1-k);this.draw();g.disable(g.BLEND);}};
    if(i>=0){const c=p.clips[i],st=startOf(p,i),lt=t-st,x=trAt(p,t);
      if(x&&trSrc(p.clips[x.b].tr)){const A=p.clips[x.a],B=p.clips[x.b],a=this.target('from',W,H),b=this.target('to',W,H);one(A,dur(A)+t-x.cut,t<x.cut?'now':'tail',a);one(B,t-x.cut,t<x.cut?'head':'now',b);
        this.into(base);const f=this.ask(trSrc(B.tr))||(this.late=true,this.prog(CROSS)),k=clamp(x.k,0,1);f.use();f.tex('uFrom',a.tex,0);f.tex('uTo',b.tex,1);const tm=TXM.get(B.tr);f.f('progress',tm?way(B.trp,k):/^(p|w|hf)_/.test(B.tr)?k:k*.45+k*k*(3-2*k)*.55);if(tm)setTx(f,tm,B.trp);f.f('ratio',W/H);this.draw();
      }else if(lt>=0&&lt<dur(c)+1)one(c,lt,'now',base);}
    // videos over the main one
    for(let c of p.layers){const lt=t-c.startMs;if(c.hid||lt<0||lt>=dur(c))continue;let tx;if(c.adjl){/* an adjustment layer changes everything under it */tx=this.target('under',W,H);this.into(tx);g.disable(g.BLEND);const q=this.prog(FLIP);q.use();q.tex('uTex',base.tex,0);this.draw();}else tx=c.sc?this.scene(c,lt,W,H):this.frame(c.id,get(c,srcOf(c,lt),'now'));if(!tx)continue;c=atMoment(c,lt);tx=this.part(c,tx);
      const turned=c.rot90%2!==0,rw=turned?tx.h:tx.w,rh=turned?tx.w:tx.h,k=Math.min(W/rw,H/rh),ps=pose(c,lt/1000),fw=Math.max(2,Math.round(rw*k)),fh=Math.max(2,Math.round(rh*k)),q=Math.min(1,Math.max(.25,c.zoom*ps.s*1.05)),up=Math.max(1,Math.min(2,c.zoom));
      const tg=this.target('layer',Math.max(2,Math.round(fw*(c.zoom>1?up:q>.5?1:.5))),Math.max(2,Math.round(fh*(c.zoom>1?up:q>.5?1:.5))));
      if(c.sc?.bg?.clear){this.into(tg);const u=this.prog(UNP);u.use();u.tex('uTex',tx.tex,0);this.draw();}else{this.clip(c,tx,tg.w,tg.h,lt/1000,tg,{layer:true});if(c.wheel&&this.raw!==c.id)this.wheel(c.wheel,tg,tg.w,tg.h);if(this.raw!==c.id){this.film(c,tg,tg.w,tg.h);this.pro(c,tg,tg.w,tg.h);}}if(this.raw!==c.id)this.shape(c,tg,tg.w,tg.h,true);this.anim(c,tg,tg.w,tg.h,lt/1000,false,true);
      const bm=c.bm>0?this.target('base2',W,H):null;if(bm){this.into(bm);g.disable(g.BLEND);const q=this.prog(S.copy);q.use();q.tex('uTex',base.tex,0);this.draw();}
      this.into(base);g.enable(g.BLEND);g.blendFunc(g.ONE,g.ONE_MINUS_SRC_ALPHA);let j=this.prog(JOIN,S.ov_vert);j.use();
      const mv=c.m3,mk=clamp(lt/dur(c),0,1),ei=mv?.i?(1-clamp(lt/(mv.it||950),0,1))**3:0,eo=mv?.o?(1-clamp((dur(c)-lt)/(mv.ot||600),0,1))**3:0,at=(q,k)=>(q?q[0]+(q[1]-q[0])*mk:0)+(k&&mv?(mv.i?.[k]||0)*ei+(mv.o?.[k]||0)*eo:0),mz=mv?at(mv.z,'z'):1,X=.5+c.ox+ps.x+at(mv?.dx,'dx'),Y=.5+c.oy+ps.y+at(mv?.dy,'dy'),LW=fw*c.zoom*ps.s*mz,LH=fh*c.zoom*ps.s*mz,LR=c.ang*PI/180+ps.r+at(mv?.a,'a')*PI/180,put=(w,h,dy=0)=>j.f2('uE',c.brd||mv||c.ang?1.4/w:0,c.brd||mv||c.ang?1.4/h:0)||j.m4('uM',place(W,H,X,Y+dy/H,w,h,LR,clamp(at(mv?.y,'y'),-.75,.75),clamp(at(mv?.x,'x'),-.75,.75)));
      // a soft shadow and a paper frame behind the picture
      if(c.shd||c.brd){const aa=clamp(ps.a*c.alpha*seen(c,lt),0,1),b=(c.brd?.[0]||0)*Math.min(W,H)*ps.s,lo=(c.brd?.[2]||0)*Math.min(W,H)*ps.s;if(c.shd){j.tex('uTex',this.soft(),0);j.f('uAlpha',.72*aa);const e=1.26;put((LW+2*b)*e,(LH+2*b+lo)*e,lo/2+H*.026);this.draw();}if(c.brd){j.tex('uTex',this.flat(c.brd[1]),0);j.f('uAlpha',aa);put(LW+2*b,LH+2*b+lo,lo/2);this.draw();}}
      if(bm){j=this.prog(JOINB,S.ov_vert);j.use();j.tex('uBase',bm.tex,1);j.f('uMode',c.bm);j.f2('uRes',W,H);}put(LW,LH);j.tex('uTex',tg.tex,0);j.f('uAlpha',clamp(ps.a*c.alpha*seen(c,lt),0,1));this.draw();g.disable(g.BLEND);}
    // texts, stickers, photos
    const live=new Set();
    for(const o of p.overs){const on=t>=o.startMs&&t<o.endMs;if(o.hid||!on&&!(opt.show===o.id))continue;live.add(o.id);const L=this.textures(o,W);if(!L)continue;const whole=wholeWidth(o,W);
      for(const x of L){const still=opt.show===o.id&&!opt.playing||!on,v=pieceAt(o,x.p,clamp(t-o.startMs,0,o.endMs-o.startMs),W,whole,still);if(v[0]<.004||v[1]<=0)continue;
        const fw=x.p.w+x.m*2,fh=x.p.h+x.m*2,s=v[1];
        g.enable(g.BLEND);g.blendFunc(g.ONE,x.p.add?g.ONE:g.ONE_MINUS_SRC_ALPHA);const q=this.prog(S.ov_frag,S.ov_vert);q.use();q.m4('uM',place(W,H,o.x+v[2],o.y+v[3]*W/H,fw*s,fh*s,o.rot+v[4]));
        q.f('uAlpha',v[0]);q.f2('uShow',v[5]<.999?clamp(v[5],0,1):1,v[6]<.999?v[6]*(x.p.h+x.m)/fh:1);q.f2('uBlur',v[7]*(x.p.blur||0)/fw,v[7]*(x.p.blur||0)/fh);q.f('uShine',v[8]>-5?(v[8]*x.p.w+x.m)/fw:-9);q.f('uBand',whole*.1/fw);q.tex('uTex',x.tex,0);this.draw();}
      g.disable(g.BLEND);}
    for(const[k,v]of this.txt)if(!live.has(k)&&performance.now()-v.used>4000){v.l.forEach(x=>g.deleteTexture(x.tex));this.txt.delete(k);}
    this.into(null);const q=this.prog(S.copy);q.use();q.tex('uTex',base.tex,0);this.draw();return true;}

  /** A film look: a table of 33 x 33 x 33 colours. */
  pro(c,t,W,H){if(!proOn(c))return;const x=c.cg,b=x.bal||[0,0,0,0,0,0,0,0,0],u=Math.min(W,H)/1080;this.pass(PRO,t,W,H,q=>{q.f2('uPx',u/W,u/H);q.f2('uPv',(x.pv??.5)!==.5?c.adj[1]:0,x.pv??.5);q.f('uDet',x.det||0);q.f('uSkP',x.skP||0);q.f3('uBs',b.slice(0,3));q.f3('uBm',b.slice(3,6));q.f3('uBh',b.slice(6,9));q.fv('uSk',x.sk||[0,0,0,0]);q.fv('uCal',x.cal||[0,0,0,0,0,0]);q.f('uGlo',x.glow||0);q.f('uTx',x.tx||0);q.f('uBv',x.bgv||0);q.f('uMi',x.mic||0);const z=x.shp||[];this.g.uniform4f(this.g.getUniformLocation(this.g.getParameter(this.g.CURRENT_PROGRAM),'uShp'),z[0]||0,.8+(z[1]??.25)*3.2,z[2]??.3,z[3]||0);});}
  film(c,t,W,H){this.lutPass(c,t,W,H);if(c.cube&&(c.cubeK??1)>0){const q=cubeOf(c.cube.id);if(q)this.table('cube:'+c.cube.id,q.data,c.cubeK??1,t,W,H);}if(c.film>0&&!c.pure)this.pass(FILMC,t,W,H,q=>{q.f("uA",c.film);q.f2("uPx",Math.min(W,H)/1080/W,Math.min(W,H)/1080/H);});}
  lutPass(c,t,W,H){if(!c.lut||!(c.luk>0)||!lutData)return;const i=LUTS.findIndex(l=>l[0]===c.lut);if(i<0)return;this.table(c.lut,lutData.subarray(i*107811,(i+1)*107811),c.luk,t,W,H);}
  table(key,data,k,t,W,H){if(!this.ask(LUT)){this.late=true;return;}const g=this.g;let x=this.luts.get(key);if(!x){x=g.createTexture();g.activeTexture(g.TEXTURE1);g.bindTexture(g.TEXTURE_3D,x);g.pixelStorei(g.UNPACK_ALIGNMENT,1);g.texImage3D(g.TEXTURE_3D,0,g.RGB8,33,33,33,0,g.RGB,g.UNSIGNED_BYTE,data);g.pixelStorei(g.UNPACK_ALIGNMENT,4);for(const[n,v]of[[g.TEXTURE_MIN_FILTER,g.LINEAR],[g.TEXTURE_MAG_FILTER,g.LINEAR],[g.TEXTURE_WRAP_S,g.CLAMP_TO_EDGE],[g.TEXTURE_WRAP_T,g.CLAMP_TO_EDGE],[g.TEXTURE_WRAP_R,g.CLAMP_TO_EDGE]])g.texParameteri(g.TEXTURE_3D,n,v);this.luts.set(key,x);}
    const o=this.target('wheel',W,H);this.into(o);let q=this.prog(S.copy);q.use();q.tex('uTex',t.tex,0);this.draw();this.into(t);q=this.prog(LUT);q.use();q.tex('uTex',o.tex,0);g.activeTexture(g.TEXTURE1);g.bindTexture(g.TEXTURE_3D,x);q.i('uLut',1);q.f('uK',k);this.draw();}
  wheel(w,t,W,H){if(![...w.lift,...w.gam,...w.gain,...(w.all||[]),w.hal||0].some(x=>x))return;if(!this.ask(WHEEL)){this.late=true;return;}const o=this.target('wheel',W,H);this.into(o);let q=this.prog(S.copy);q.use();q.tex('uTex',t.tex,0);this.draw();this.into(t);q=this.prog(WHEEL);q.use();q.tex('uTex',o.tex,0);q.f3('uLift',w.lift);q.f3('uGam',w.gam);q.f3('uGain',w.gain);q.f3('uAll',w.all||[0,0,0]);q.f('uHal',w.hal||0);q.f2('uPx',Math.min(W,H)/1080/W,Math.min(W,H)/1080/H);this.draw();}

  textures(o,W){const g=this.g,{x,y,rot,startMs,endMs,alpha,loop,lsp,lam,id,...k}=o,key=JSON.stringify(k)+W+(o.kind==='photo'?!!photo(o.uri):'')+fontsV;let m=this.txt.get(o.id);
    if(m&&m.key===key){m.used=performance.now();return m.l;}
    const im=o.kind==='photo'?photo(o.uri):null;if(o.kind==='photo'&&!im)return null;
    if(m)m.l.forEach(x=>g.deleteTexture(x.tex));
    const l=pieces(o,W,im).map(p=>{const mg=p.add||o.kind==='photo'?0:Math.max(4,(p.blur||0)*1.3),fw=p.w+mg*2,fh=p.h+mg*2,k=Math.min(1,(p.add?1024:4000)/Math.max(fw,fh)),c=new OffscreenCanvas(Math.max(1,Math.ceil(fw*k)),Math.max(1,Math.ceil(fh*k))),x=c.getContext('2d');x.scale(k,k);x.translate(mg,mg);p.draw(x);
      const tex=this.newTex();g.pixelStorei(g.UNPACK_PREMULTIPLY_ALPHA_WEBGL,true);g.texImage2D(g.TEXTURE_2D,0,g.RGBA,g.RGBA,g.UNSIGNED_BYTE,c);g.pixelStorei(g.UNPACK_PREMULTIPLY_ALPHA_WEBGL,false);return{p,tex,m:mg};});
    this.txt.set(o.id,{key,l,used:performance.now()});return l;}
}
let fontsV=0;export const fontsChanged=()=>fontsV++;
const photos=new Map();let photoCb=()=>{};export const onPhoto=f=>photoCb=f;
export function photo(uri){if(!photos.has(uri)){photos.set(uri,null);loadPhoto(uri).then(b=>{photos.set(uri,b);photoCb();}).catch(()=>{});}return photos.get(uri);}
let urlOf=u=>u;export const setUrl=f=>urlOf=f;
export async function loadPhoto(uri,max=4096){const b=await(await fetch(/^blob:/.test(uri)?uri:urlOf(uri))).blob();let i=await createImageBitmap(b);const k=max/Math.max(i.width,i.height);if(k<1){const j=await createImageBitmap(i,{resizeWidth:Math.round(i.width*k),resizeHeight:Math.round(i.height*k),resizeQuality:'high'});i.close();i=j;}return i;}

/** Puts a square of -1..1 at (x,y) of the canvas, y down, with a size in px and a clockwise turn. */
/** px, py: how far the picture turns away in space, like a card seen from the side. */
function place(W,H,x,y,w,h,r,px=0,py=0){const c=Math.cos(r),s=Math.sin(r),X=2*x-1,Y=1-2*y,k=1-Math.min(.3,px*px*3),q=1-Math.min(.3,py*py*3);return[w*c*k/W+X*px,-w*s*k/H+Y*px,0,px,h*s*q/W+X*py,h*c*q/H+Y*py,0,py,0,0,1,0,X,Y,0,1];}

// Animations of a video or photo: how it comes, how it goes, and what it does all the time.
// Every body gives the picture at p; k goes from 0 (away) to 1 (complete), q=1-k, r is the raw time, D is 1 on the way in and -1 on the way out.
const HEAD=`precision highp float;varying vec2 vUv;uniform sampler2D uTex;uniform vec2 uR;uniform float uK,uD,uT,uI,uL;
#define PI 3.14159265
float h1(vec2 p){vec3 q=fract(vec3(p.xyx)*.1031);q+=dot(q,q.yzx+33.33);return fract((q.x+q.y)*q.z);}
float ns(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(h1(i),h1(i+vec2(1,0)),f.x),mix(h1(i+vec2(0,1)),h1(i+vec2(1,1)),f.x),f.y);}
float fbm(vec2 p){float v=0.,a=.5;for(int i=0;i<5;i++){v+=a*ns(p);p=mat2(.8,.6,-.6,.8)*p*2.02;a*=.5;}return v;}
vec2 mir(vec2 u){return 1.-abs(1.-mod(u,2.));}
vec4 G(vec2 p){if(uL>.5){vec2 e=step(vec2(0.),p)*step(p,vec2(1.));return texture2D(uTex,p)*e.x*e.y;}return texture2D(uTex,mir(p));}
vec4 N(vec2 p){vec2 e=step(vec2(0.),p)*step(p,vec2(1.));vec4 c=texture2D(uTex,p)*e.x*e.y;return uL>.5?c:vec4(c.rgb,1.);}
vec4 K(vec4 c,float a){return uL>.5?vec4(c.rgb,c.a*a):vec4(c.rgb*a,1.);}
float lu(vec3 c){return dot(c,vec3(.2126,.7152,.0722));}
vec2 A(){return vec2(uR.x/uR.y,1.);}
vec2 zr(vec2 p,float s,float a){vec2 c=(p-.5)*A();float x=cos(a),y=sin(a);return vec2(x*c.x-y*c.y,y*c.x+x*c.y)/s/A()+.5;}
float jt(vec2 p){return h1(p*uR);}
vec4 ZB(vec2 p,float a){vec4 s=vec4(0.);float j=jt(p);for(int i=0;i<22;i++)s+=G((p-.5)*(1.-a*(float(i)+j)/22.)+.5);return s/22.;}
vec4 DB(vec2 p,vec2 d){vec4 s=vec4(0.);float j=jt(p);for(int i=0;i<22;i++)s+=G(p+d*((float(i)+j)/22.-.5));return s/22.;}
vec4 SB(vec2 p,float a){vec4 s=vec4(0.);float j=jt(p);for(int i=0;i<20;i++)s+=G(zr(p,1.,a*((float(i)+j)/20.-.5)));return s/20.;}
vec4 LB(vec2 p,float r){if(r<.0005)return G(p);vec4 s=vec4(0.);float w=0.,j=jt(p)*6.283;for(int i=0;i<36;i++){float f=(float(i)+.5)/36.,a=float(i)*2.39996+j;vec4 c=G(p+vec2(cos(a),sin(a))*sqrt(f)*r/A());float g=1.+3.*pow(lu(c.rgb),4.);s+=c*g;w+=g;}return s/w;}
vec4 add(vec4 c,vec3 l){vec3 k=1.-(1.-clamp(c.rgb,0.,1.))*(1.-clamp(l,0.,1.));return vec4(k,uL>.5?c.a:1.);}
float so(float a,float b,float x){return smoothstep(a,b,x);}
`;
const src=(body,ease='1.-pow(1.-r,3.)')=>HEAD+`vec4 f(vec2 p,float r){float k=${ease},q=1.-k,D=uD;${body}}
void main(){gl_FragColor=clamp(f(vUv,clamp(uK,0.,1.)),0.,1.);}`;
const L=[],a=(id,n,g,t,body,ease)=>L.push({id,n,g,t,src:src(body,ease)});
const LIN='r',SOFT='r*r*(3.-2.*r)';
// ---- fades
a(101,'Black fade','Fade',1.2,'return K(G(p),k);',SOFT);
a(102,'White fade','Fade',1.2,'vec4 c=G(p);return vec4(mix(c.rgb,vec3(1.),pow(q,.8)),c.a);',SOFT);
a(103,'Black and white','Fade',1.6,'vec4 c=G(p);return vec4(mix(c.rgb,vec3(lu(c.rgb)),q),c.a);',SOFT);
a(104,'Black, then colour','Fade',2,'vec4 c=G(p);float b=so(0.,.45,r),s=so(.4,1.,r);return K(vec4(mix(vec3(lu(c.rgb)),c.rgb,s),c.a),b);',LIN);
a(105,'Blur fade','Fade',1.3,'return K(LB(p,.07*q),so(0.,.7,r));',SOFT);
a(106,'Warm fade','Fade',1.4,'vec4 c=G(p);vec3 w=vec3(1.,.62,.28)*(.35+.65*lu(c.rgb));return K(vec4(mix(c.rgb,w,q),c.a),so(0.,.5,r));',SOFT);
a(107,'Shadows first','Fade',1.6,'vec4 c=G(p);float l=lu(c.rgb);return vec4(c.rgb*so(0.,1.,k*1.9-(1.-l)*.9),c.a);',SOFT);
a(108,'Dark edges','Fade',1.4,'float d=length((p-.5)*A())/length(A()*.5);return K(G(p),so(0.,.55,k*1.6-d));',SOFT);
a(109,'Slow bloom','Fade',1.6,'vec4 c=LB(p,.05*q);return K(vec4(c.rgb*(1.+q*1.6),c.a),so(0.,.4,r));',SOFT);
// ---- lens
a(121,'Focus pull','Lens',1.4,'float b=q*.09;return LB(zr(p,1.+.06*q,0.),b);',SOFT);
a(122,'Zoom blur','Lens',.9,'return ZB(zr(p,1.+.5*q,0.),.55*q);');
a(123,'Pull back blur','Lens',.9,'return ZB(zr(p,1./(1.+.55*q),0.),.5*q);');
a(124,'Dreamy focus','Lens',1.8,'vec4 c=LB(p,.06*q),d=G(p);vec4 m=mix(d,c,min(1.,q*1.5));return add(m,c.rgb*q*.7);',SOFT);
a(125,'Tilt focus','Lens',1.6,'float m=so(0.,.5,abs(p.y-.5)+q*.6-.12);return LB(p,.06*q*m+.05*q*q);',SOFT);
a(126,'Colour split','Lens',.9,'vec2 d=(p-.5)*q*.16;vec4 c=G(p);return vec4(G(p+d).r,c.g,G(p-d).b,c.a);');
a(127,'Lens squeeze','Lens',1.1,'vec2 c=p-.5;float d=dot(c*A(),c*A());vec2 u=.5+c*(1.+q*(d*2.6-.4));return ZB(u,.15*q);');
// ---- camera
a(141,'Whip left','Camera',.7,'return DB(p+vec2(q*1.4,0.),vec2(q*.7,0.));','1.-pow(1.-r,4.)');
a(142,'Whip right','Camera',.7,'return DB(p-vec2(q*1.4,0.),vec2(q*.7,0.));','1.-pow(1.-r,4.)');
a(143,'Whip up','Camera',.7,'return DB(p+vec2(0.,q*1.4),vec2(0.,q*.7));','1.-pow(1.-r,4.)');
a(144,'Whip down','Camera',.7,'return DB(p-vec2(0.,q*1.4),vec2(0.,q*.7));','1.-pow(1.-r,4.)');
a(145,'Spin blur','Camera',.9,'return SB(zr(p,1.+.5*q,q*2.4),q*1.1);','1.-pow(1.-r,4.)');
a(146,'Camera roll','Camera',1.2,'return SB(zr(p,1.+.35*q,-q*.6),q*.25);');
a(147,'Slow settle','Camera',2,'return G(zr(p,1.+.16*q,0.));');
a(148,'Dolly in','Camera',2,'return K(ZB(zr(p,1./(1.+.18*q)+.0,0.)*1.,.10*q),so(0.,.25,r));');
a(149,'Crash zoom','Camera',.8,'float s=1.+1.6*q;vec2 j=vec2(ns(vec2(uT*31.,1.))-.5,ns(vec2(uT*27.,7.))-.5)*.05*so(1.,.55,r)*so(.2,.5,r);return ZB(zr(p,s,0.)+j,.6*q);','1.-pow(1.-r,5.)');
a(150,'Hit and shake','Camera',.9,'float e=exp(-r*4.)*(1.-r);vec2 j=vec2(ns(vec2(uT*24.,3.))-.5,ns(vec2(uT*21.,9.))-.5)*e*.22;return DB(zr(p,1.+.14*e,0.)+j,j*.7);',LIN);
a(151,'Bounce','Camera',1,'float s=1.-cos(r*PI*2.5)*exp(-r*5.)*(1.-r);return N(zr(p,max(.02,s),0.));',LIN);
a(152,'Tilt in 3D','Camera',1.1,'vec2 c=p-.5;float w=1.+c.x*q*1.5*D;vec2 u=c/max(.05,w)*(1.+.5*q);return K(N(u+.5),so(0.,.3,r));');
a(153,'Fold up 3D','Camera',1.1,'vec2 c=p-vec2(.5,0.);float w=1.-c.y*q*1.2;vec2 u=vec2(c.x/max(.05,w),c.y/max(.05,1.-q*.9)/max(.05,w));return K(N(u+vec2(.5,0.)),so(0.,.25,r));');
// ---- light
a(161,'Flash','Light',.7,'vec4 c=ZB(p,.12*q);return add(c,vec3(1.)*pow(q,1.6)*1.1);',LIN);
a(162,'Camera flashes','Light',1.2,'vec4 c=G(p);float s=max(exp(-pow((r-.08)*18.,2.)),max(exp(-pow((r-.36)*20.,2.)),.8*exp(-pow((r-.60)*22.,2.))));return add(K(c,so(0.,.1,r)),vec3(1.)*s);',LIN);
a(163,'Light leak','Light',1.6,'vec4 c=G(p);float x=p.x+.25*ns(vec2(p.y*2.,uT*.7));float g=exp(-pow((x-1.5*r+.1)*2.6,2.))*(1.-r*r);vec3 l=mix(vec3(1.,.32,.08),vec3(1.,.82,.45),g)*g*1.5;return add(K(c,so(0.,.35,r)),l);',LIN);
a(164,'Sun flare','Light',1.6,'vec2 o=vec2(mix(-.1,1.1,r),.78),d=(p-o)*A();float z=length(d);float g=exp(-z*z*7.)*1.2+.05/(z+.05)+exp(-abs(d.y)*42.)*exp(-abs(d.x)*1.3)*.8;return add(K(G(p),so(0.,.35,r)),vec3(1.,.80,.52)*g*sin(PI*min(1.,r*1.02)));',LIN);
a(165,'Film burn','Light',1.5,'float n=fbm(p*A()*2.6+vec2(uT*.35,0.));float e=n*.8+.1-r*1.15+.08;vec4 c=G(p);float g=exp(-abs(e)*13.);float in1=so(.02,-.02,e);vec3 fire=mix(vec3(1.,.25,.03),vec3(1.,.86,.5),g)*g*1.6;return add(K(c,in1),fire*(1.-r*r*r));',LIN);
a(166,'Light rays','Light',1.6,'vec4 s=vec4(0.);vec2 o=vec2(.5,1.15);float j=jt(p);for(int i=0;i<26;i++){vec4 c=G(mix(p,o,(float(i)+j)/26.*.8));s+=c*so(.45,.95,lu(c.rgb));}return add(K(G(p),so(0.,.4,r)),s.rgb/26.*3.2*q*vec3(1.,.9,.72));',SOFT);
a(167,'Neon outline','Light',1.4,'vec2 d=1.6/uR;float x=lu(G(p+vec2(d.x,0.)).rgb)-lu(G(p-vec2(d.x,0.)).rgb),y=lu(G(p+vec2(0.,d.y)).rgb)-lu(G(p-vec2(0.,d.y)).rgb);float e=so(.05,.35,length(vec2(x,y))*2.);vec4 c=G(p);return add(K(c,so(.35,1.,r)),mix(vec3(.35,.75,1.),vec3(1.,.55,.85),p.x)*e*(1.-so(.6,1.,r))*so(0.,.15,r));',LIN);
// ---- film
a(181,'Cinema bars','Film',1.4,'return K(G(zr(p,1.+.08*q,0.)),step(abs(p.y-.5),.5*k));',SOFT);
a(182,'Curtain','Film',1.3,'float w=.02;return K(G(zr(p,1.+.1*q,0.)),so(.5*k*(1.+w)+w,.5*k*(1.+w)-.0,abs(p.x-.5)));',SOFT);
a(183,'Round opening','Film',1.3,'float d=length((p-.5)*A())/length(A()*.5);return K(G(zr(p,1.+.12*q,0.)),so(k*1.08,k*1.08-.05,d));',SOFT);
a(184,'Projector start','Film',1.6,'float n=h1(vec2(floor(uT*24.),3.));vec2 j=vec2(0.,(n-.5)*.06*q);float fl=.55+.45*h1(vec2(floor(uT*24.),9.));float s=step(.9965,h1(vec2(floor(p.x*uR.x*.35),floor(uT*12.))));vec4 c=G(p+j);vec3 o=mix(c.rgb,vec3(lu(c.rgb))*vec3(1.05,.95,.78),q);return add(K(vec4(o,c.a),mix(1.,fl,q)*so(0.,.2,r)),vec3(s*.5*q));',LIN);
a(185,'Film roll','Film',1,'float y=p.y-fract(q*3.)*step(.001,q);vec4 c=DB(vec2(p.x,y),vec2(0.,q*.35));float b=so(.02,.0,min(fract(y+1.),1.-fract(y+1.)))*step(.02,q);return K(c,1.-b);','1.-pow(1.-r,2.)');
a(186,'Old television','Film',.8,'float h=so(.25,1.,r),w=so(0.,.35,r);vec2 c=(p-.5)/vec2(max(.004,w),max(.006,h));vec4 o=N(c+.5);return add(o,vec3(1.)*(1.-h)*step(abs(c.y),.5)*step(abs(c.x),.5)*.9);',LIN);
a(187,'Smoke','Film',1.8,'float n=fbm(p*A()*3.+vec2(uT*.12,-uT*.08));float m=so(0.,.28,r*1.3-n);vec3 sm=vec3(.78,.80,.84)*so(.2,.8,n);vec4 c=G(p);return add(K(c,m),sm*(1.-m)*r*(1.-r)*2.2);',LIN);
a(188,'Ink','Film',1.7,'float d=length((p-.5)*A());float n=fbm(p*A()*4.)*.55+fbm(p*A()*13.)*.12;return K(G(p),so(0.,.06,r*1.75-d-n+.05));',LIN);
a(189,'Dust','Film',1.8,'float n=fbm(p*A()*2.4)+.18*h1(floor(p*uR/3.));float e=r*1.35-n*.95-.02;vec2 w=vec2(fbm(p*5.+uT*.2)-.3,fbm(p*5.-uT*.2+9.)-.2)*max(0.,.25-e)*.5;vec4 c=G(p-w*D);float g=step(.5+.5*so(.25,0.,e),h1(floor(p*uR/2.5)+7.)+so(0.,.25,e)*.6);return K(c,so(-.02,.06,e)*mix(g,1.,so(.05,.3,e)));',LIN);
// ---- glitch
a(201,'Glitch','Glitch',.8,'float t=floor(uT*18.);float b=h1(vec2(floor(p.y*14.),t));float s=step(.62,b)*(h1(vec2(t,floor(p.y*14.)))-.5)*q*.5;vec2 u=p+vec2(s,0.);float d=.03*q;vec4 c=G(u);return K(vec4(G(u+vec2(d,0.)).r,c.g,G(u-vec2(d,0.)).b,c.a),so(0.,.12,r));','1.-pow(1.-r,2.)');
a(202,'Digital blocks','Glitch',.9,'vec2 g=floor(p*A()*9.);float n=h1(g+floor(uT*10.)*.0);float m=step(n,r*1.15);vec2 o=(vec2(h1(g+3.),h1(g+5.))-.5)*.3*(1.-so(n*.8,n*.8+.3,r));return K(G(p+o),m);',LIN);
a(203,'Pixels','Glitch',1,'float s=mix(1.,64.,q*q);vec2 g=s/uR*max(1.,uR.y/1080.*1.);vec2 u=s<1.5?p:(floor(p/g)+.5)*g;return K(G(u),so(0.,.2,r));','1.-pow(1.-r,2.)');
a(204,'Bad signal','Glitch',1.1,'float w=(ns(vec2(p.y*40.,uT*30.))-.5)*.14*q+(ns(vec2(p.y*3.,uT*9.))-.5)*.2*q;vec4 c=G(p+vec2(w,0.));float n=h1(p*uR+uT*60.);float l=.88+.12*sin(p.y*uR.y*1.4);return vec4(mix(c.rgb,vec3(n),.55*q)*mix(1.,l,q),c.a);',LIN);
// ---- shapes
a(221,'Diagonal wipe','Shapes',.9,'float x=(p.x+(1.-p.y)*.35)/1.35;return K(G(p+vec2(q*.12,0.)),so(k*1.04,k*1.04-.04,x));',SOFT);
a(222,'Blinds','Shapes',.9,'float x=fract(p.x*9.);return K(G(p),step(x,so(0.,1.,r*1.6-p.x*.6)));',LIN);
a(223,'Slices','Shapes',.9,'float i=floor(p.y*7.);float e=so(0.,1.,r*1.7-i*.1);float s=mod(i,2.)<.5?1.:-1.;return N(p+vec2(s*(1.-e)*1.05,0.));',LIN);
a(224,'Split doors','Shapes',1,'float s=p.x<.5?1.:-1.;vec2 u=p+vec2(s*q*.5,0.);float ok=p.x<.5?step(u.x,.5):step(.5,u.x);return K(N(u),ok);',SOFT);
a(225,'Heart','Shapes',1.3,'vec2 c=(p-vec2(.5,.47))*A()*2.1/max(.001,k*k*3.4);float x=abs(c.x);float h=pow(c.x*c.x+c.y*c.y-.30,3.)-c.x*c.x*c.y*c.y*c.y;return K(G(p),k>.985?1.:so(.004,-.004,h));',LIN);
a(226,'Ripple','Shapes',1.5,'vec2 c=(p-.5)*A();float d=length(c);vec2 o=c/max(d,.001)*sin(d*34.-uT*13.)*.03*q;return K(G(p+o/A()),so(0.,.3,r));',LIN);
a(227,'Water wave','Shapes',1.4,'vec2 o=vec2(sin(p.y*16.+uT*6.),cos(p.x*13.+uT*5.))*.035*q;return K(G(p+o),so(0.,.35,r));',LIN);
export const CA=L;
// ---- all the time: r is the part of the clip that has passed, uT the seconds, uI the strength
const C=[],b=(id,n,g,body)=>C.push({id,n,g,src:HEAD+`vec4 f(vec2 p,float r){float t=uT,i=uI;${body}}
void main(){gl_FragColor=clamp(f(vUv,clamp(uK,0.,1.)),0.,1.);}`});
b(301,'Hand camera','Camera','vec2 o=vec2(fbm(vec2(t*.55,3.))-.47,fbm(vec2(9.,t*.5))-.47)*.07*i;return G(zr(p,1.+.06*i,(fbm(vec2(t*.4,17.))-.47)*.045*i)+o);');
b(302,'Breathing zoom','Camera','return G(zr(p,1.+i*(.06+.05*sin(t*1.5-1.57)),0.));');
b(303,'Heartbeat','Camera','float x=fract(t*1.15);float e=exp(-pow((x-.12)*13.,2.))+.65*exp(-pow((x-.34)*13.,2.));return ZB(zr(p,1.+.09*i*e,0.),.10*i*e);');
b(304,'Beat zoom','Camera','float e=pow(1.-fract(t*2.),3.);return ZB(zr(p,1.+.13*i*e,0.),.16*i*e);');
b(305,'Swing','Camera','return G(zr(p,1.+.14*i,sin(t*1.7)*.07*i));');
b(306,'Strong shake','Camera','vec2 o=vec2(ns(vec2(t*15.,1.))-.5,ns(vec2(t*13.,8.))-.5)*.07*i;return DB(zr(p,1.+.08*i,0.)+o,o*.5);');
b(307,'Drift','Camera','return G(zr(p,1.+.14*i,0.)+vec2(sin(t*.5),cos(t*.37))*.05*i);');
b(308,'Slow push in','Camera','return G(zr(p,1.+.28*i*r,0.));');
b(309,'Slow pull out','Camera','return G(zr(p,1.+.28*i*(1.-r),0.));');
b(310,'Slow turn','Camera','return G(zr(p,1.+.22*i,(r-.5)*.22*i));');
b(311,'3D sway','Camera','vec2 c=p-.5;float w=1.+c.x*sin(t*1.1)*.28*i+c.y*cos(t*.8)*.18*i;return G(c/w/(1.+.20*i)+.5);');
b(321,'Pulse of light','Light','vec4 c=G(p);float e=.5+.5*sin(t*2.4);return add(c,max(LB(p,.02).rgb-.45,0.)*1.5*e*i);');
b(322,'Moving light','Light','float x=(p.x+p.y*.3)-fract(t*.22)*2.2+.5;float g=exp(-x*x*22.)*.38*i;return add(G(p),vec3(1.,.9,.72)*g);');
b(323,'Warm leaks','Light','float n=fbm(vec2(p.x*1.6-t*.16,p.y*1.2+t*.05));float e=so(.35,.0,min(p.x,1.-p.x))*so(.35,.85,n);return add(G(p),mix(vec3(1.,.28,.06),vec3(1.,.72,.3),n)*e*.95*i);');
b(324,'Old lamp','Light','float fl=1.-i*.28*so(.35,.9,ns(vec2(t*11.,2.)));return K(G(p),fl);');
b(325,'Party lights','Light','vec3 h=.5+.5*cos(6.283*(t*.35+p.x*.4+vec3(0.,.33,.67)));vec4 c=G(p);return vec4(c.rgb*mix(vec3(1.),h*1.5,.42*i),c.a);');
b(341,'Dream edges','Lens','float d=length((p-.5)*A())/length(A()*.5);vec4 c=LB(p,.045*i*so(.35,1.,d));return add(c,c.rgb*c.rgb*.22*i);');
b(342,'Moving focus','Lens','return LB(p,.03*i*pow(.5+.5*sin(t*1.3),2.));');
b(343,'Colour edges','Lens','vec2 d=(p-.5)*.022*i*(1.+.5*sin(t*2.));vec4 c=G(p);return vec4(G(p+d).r,c.g,G(p-d).b,c.a);');
b(344,'Under water','Lens','vec2 o=vec2(sin(p.y*11.+t*2.1),cos(p.x*9.+t*1.7))*.008*i;vec4 c=G(p+o);return vec4(mix(c.rgb,c.rgb*vec3(.72,1.02,1.12),.5*i),c.a);');
b(361,'Old projector','Film','float f=floor(t*18.);vec4 c=G(p+vec2(0.,(h1(vec2(f,1.))-.5)*.012*i));float l=1.-.13*i*h1(vec2(f,4.));float s=step(.9975,h1(vec2(floor(p.x*uR.x*.3),f)));vec3 o=mix(c.rgb,vec3(lu(c.rgb))*vec3(1.1,.96,.74),.55*i)*l;return add(vec4(o,c.a),vec3(.4*s*i));');
b(362,'Glitch now and then','Glitch','float w=step(.80,h1(vec2(floor(t*2.2),5.)))*i;float f=floor(t*20.);float s=step(.6,h1(vec2(floor(p.y*12.),f)))*(h1(vec2(f,floor(p.y*12.)))-.5)*.22*w;vec2 u=p+vec2(s,0.);float d=.012*w;vec4 c=G(u);return vec4(G(u+vec2(d,0.)).r,c.g,G(u-vec2(d,0.)).b,c.a);');
b(363,'Mirror','Glitch','return G(vec2(p.x>.5?1.-p.x:p.x,p.y));');
export const CO=C;
export const caOf=id=>L.find(x=>x.id===id),coOf=id=>C.find(x=>x.id===id);

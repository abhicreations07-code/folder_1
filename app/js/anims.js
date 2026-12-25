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
// ---- swing, turn, flip, zoom, slide: quick and lively, as in short videos
const EL='r<=0.?0.:r>=1.?1.:1.-pow(2.,-9.*r)*cos(r*13.)',BK='1.+2.7*pow(r-1.,3.)+1.7*pow(r-1.,2.)',PV='vec2 pv=',EX='1.-pow(1.-r,4.)';
const piv=(x,y,ang,s='1.')=>`vec2 o=vec2(${x},${y});vec2 c=(p-o)*A();float an=${ang},X=cos(an),Y=sin(an);vec2 u=vec2(X*c.x-Y*c.y,Y*c.x+X*c.y)/A()/max(.02,${s})+o;`;
a(231,'Pendulum','Swing',1.4,piv('.5','1.25','.75*exp(-r*3.6)*cos(r*13.)*(1.-r)')+'return K(N(u),so(0.,.12,r));',LIN);
a(232,'Swing from the left','Swing',1.1,piv('-.15','1.1','1.3*q')+'return K(N(u),so(0.,.15,r));',BK);
a(233,'Swing from the right','Swing',1.1,piv('1.15','1.1','-1.3*q')+'return K(N(u),so(0.,.15,r));',BK);
a(234,'Rock side to side','Swing',1.1,'float w=sin(r*19.)*exp(-r*3.4)*(1.-r);return DB(p+vec2(w*.32,0.),vec2(w*.10,0.));',LIN);
a(235,'Rock up and down','Swing',1.1,'float w=sin(r*19.)*exp(-r*3.4)*(1.-r);return DB(p+vec2(0.,w*.32),vec2(0.,w*.10));',LIN);
a(236,'Wiggle','Swing',1,'float w=sin(r*25.)*exp(-r*3.)*(1.-r)*.30;return G(zr(p,1.+abs(w)*.8,w));',LIN);
a(237,'Jelly','Swing',1.1,'float w=exp(-r*4.5)*cos(r*20.)*(1.-r);vec2 c=(p-.5)/vec2(1.+.45*w,1.-.45*w);return K(N(c+.5),so(0.,.08,r));',LIN);
a(238,'Rubber','Swing',1.1,'float w=exp(-r*4.)*sin(r*18.)*(1.-r);vec2 c=p-.5;c.x+=c.y*w*.9;return G(c/(1.+abs(w)*.4)+.5);',LIN);
a(241,'Turn in left','Turn',.9,'return K(SB(zr(p,max(.05,k),q*2.6),q*.5),so(0.,.2,r));',EX);
a(242,'Turn in right','Turn',.9,'return K(SB(zr(p,max(.05,k),-q*2.6),q*.5),so(0.,.2,r));',EX);
a(243,'Whirl','Turn',1.2,'return K(SB(zr(p,max(.03,k),q*12.),q*1.4),so(0.,.15,r));','1.-pow(1.-r,3.)');
a(244,'Roll in','Turn',1,'vec2 u=p+vec2(q*1.25,0.);return N(zr(u,1.,-q*3.14));',EX);
a(245,'Turn from a corner','Turn',1,piv('0.','0.','-1.57*q')+'return N(u);',EX);
a(246,'Turn and grow','Turn',1.1,'return N(zr(p,max(.03,k),q*1.57));',BK);
a(247,'Quarter turn','Turn',.7,'return SB(zr(p,1.+.42*sin(PI*k),q*1.5708),q*.5);',EX);
a(251,'Flip across','Flip',1,'float an=q*3.14159;float w=cos(an);vec2 c=p-.5;float d=1.+c.x*sin(an)*.8;c.x/=(abs(w)<.02?.02:w);c/=d;return K(N(c+.5),step(0.,w)*1.);','1.-pow(1.-r,3.)');
a(252,'Flip up','Flip',1,'float an=q*3.14159;float w=cos(an);vec2 c=p-.5;float d=1.+c.y*sin(an)*.8;c.y/=(abs(w)<.02?.02:w);c/=d;return K(N(c+.5),step(0.,w));','1.-pow(1.-r,3.)');
a(253,'Double flip','Flip',1.3,'float an=q*6.28318;float w=cos(an);vec2 c=p-.5;float d=1.+c.x*sin(an)*.7;c.x/=(abs(w)<.02?.02:w);c/=d;vec4 o=N(c+.5);return K(vec4(o.rgb*(.45+.55*abs(w)),o.a),so(0.,.1,r));','1.-pow(1.-r,3.)');
a(254,'Open like a door','Flip',1.1,'float an=q*1.5;float w=max(.02,cos(an));float x=p.x/w;float d=1.+x*sin(an)*.5*(1.-0.);vec2 u=vec2(x,(p.y-.5)*d+.5);vec4 o=N(u);return vec4(o.rgb*(.35+.65*k),o.a);',EX);
a(255,'Card falls','Flip',1,'float an=q*1.45;float w=max(.02,cos(an));float y=p.y/w;float d=1.+y*sin(an)*.55;vec2 u=vec2((p.x-.5)*d+.5,y);vec4 o=N(u);return vec4(o.rgb*(.35+.65*k),o.a);','r<.75?pow(r/.75,2.2):1.-.10*sin((r-.75)/.25*PI)');
a(261,'Small zoom','Zoom',.5,'return K(ZB(zr(p,.86+.14*k,0.),.08*q),so(0.,.4,r));',EX);
a(262,'Elastic zoom','Zoom',1.1,'return K(N(zr(p,max(.04,k),0.)),so(0.,.06,r));',EL);
a(263,'Zoom from a corner','Zoom',.9,'vec2 u=(p-vec2(0.,1.))/max(.03,k)+vec2(0.,1.);return N(u);',EX);
a(264,'Zoom twice','Zoom',1.1,'float s=r<.5?1.+1.1*pow(1.-r*2.,3.):1.+.55*pow(1.-(r-.5)*2.,3.);return ZB(zr(p,s,0.),(s-1.)*.45);',LIN);
a(265,'Zoom and turn','Zoom',.9,'return ZB(zr(p,1.+1.2*q,q*.7),.5*q);',EX);
a(266,'Stretch wide','Zoom',.8,'vec2 c=(p-.5)/vec2(max(.02,k),1.);return N(c+.5);',BK);
a(267,'Stretch tall','Zoom',.8,'vec2 c=(p-.5)/vec2(1.,max(.02,k));return N(c+.5);',BK);
a(268,'Squash','Zoom',.9,'vec2 c=(p-.5)/vec2(1.+1.6*q,max(.05,1.-.9*q));return K(DB(c+.5,vec2(q*.25,0.)),so(0.,.2,r));',EL);
a(271,'Slide up, soft','Slide',.9,'vec2 u=p+vec2(0.,q*1.02);return N(u);',EX);
a(272,'Slide down, soft','Slide',.9,'vec2 u=p-vec2(0.,q*1.02);return N(u);',EX);
a(273,'Slide and bounce','Slide',1.1,'vec2 u=p+vec2(q*1.05,0.);return N(u);',EL);
a(274,'Drop','Slide',1,'vec2 u=p-vec2(0.,q);return N(u);','r<.36?7.6*r*r:r<.73?1.-.25*(1.-pow((r-.545)/.185,2.)):r<.91?1.-.07*(1.-pow((r-.82)/.09,2.)):1.');
a(275,'Slip and slide','Slide',1,'float y=so(0.,1.,k*1.5-p.y*.5);return DB(p+vec2((1.-y)*1.3,0.),vec2((1.-y)*.3,0.));',LIN);
a(276,'From the corner','Slide',.9,'return N(p+vec2(q*1.05,q*1.05));',EX);
a(277,'Slide in 3D','Slide',1.1,'vec2 c=p-.5;float w=1.-c.x*q*1.3;return K(DB(vec2(c.x/max(.05,w)+.9*q,c.y/max(.05,w))+.5,vec2(q*.2,0.)),so(0.,.25,r));',EX);
a(278,'Funny mirror','Slide',1.2,'vec2 c=p-.5;c.x*=1.+q*.9*sin(p.y*9.+uT*9.);c.y*=1.+q*.4*sin(p.x*7.+uT*7.);return G(c+.5);');
a(281,'Flower','Shapes',1.2,'vec2 c=(p-.5)*A();float t=atan(c.x,c.y)+q*1.5;float d=length(c);float s=cos(floor(.5+t/1.2566)*1.2566-t);float e=k*k*2.6;float v=d*(s*.9+.25*0.)+d*.0;float b=abs(mod(t,1.2566)-.6283)/.6283;float z=mix(.45,1.,1.-b);return K(G(p),k>.985?1.:so(e*z+.008,e*z-.008,d));',LIN);
a(282,'Diamond','Shapes',1,'vec2 c=abs(p-.5)*A();float d=(c.x+c.y)/(uR.x/uR.y*.5+.5);return K(G(zr(p,1.+.15*q,0.)),so(k*1.03,k*1.03-.02,d));',SOFT);
a(283,'Clock','Shapes',1.2,'vec2 c=(p-.5)*A();float t=fract(atan(c.x,c.y)/6.28318+1.);return K(G(p),so(k*1.02,k*1.02-.012,t));',SOFT);
a(284,'Checkerboard','Shapes',1.1,'vec2 g=floor(p*A()*8.);float o=mod(g.x+g.y,2.);float e=so(0.,1.,r*2.-o);vec2 f=abs(fract(p*A()*8.)-.5);return K(G(p),step(max(f.x,f.y),e*.5));',LIN);
a(285,'Growing tiles','Shapes',1.3,'vec2 n=vec2(floor(7.*uR.x/uR.y),7.),i=floor(p*n),f=fract(p*n)-.5;float e=clamp(r*2.2-(i.x/n.x+1.-i.y/n.y)*.6,0.,1.);e=1.-pow(1.-e,3.);vec2 u=(i+.5+f/max(.02,e))/n;return K(G(u),step(max(abs(f.x),abs(f.y)),e*.5+.001));',LIN);
a(286,'Zigzag','Shapes',1,'float z=abs(fract(p.y*6.)-.5)*.16;return K(G(p),so(.004,-.004,p.x+z-k*1.09));',SOFT);
a(287,'Torn paper','Shapes',1.2,'float n=(fbm(vec2(p.y*7.,2.))-.45)*.24+(h1(vec2(floor(p.y*uR.y/2.),4.))-.5)*.008;float e=k*1.3-.12-p.x+n;vec4 c=G(p);vec4 w=vec4(vec3(.96,.95,.92),c.a);return e>.018?c:e>0.?w:K(c,0.);',SOFT);
a(288,'Honeycomb','Shapes',1.2,'vec2 g=p*A()*9.;vec2 R=vec2(1.,1.732),H=R*.5;vec2 a1=mod(g,R)-H,b1=mod(g-H,R)-H;vec2 h=dot(a1,a1)<dot(b1,b1)?a1:b1;vec2 id=g-h;float w=h1(floor(id*3.));float d=max(abs(h.x),dot(abs(h),normalize(R)));return K(G(p),step(d,clamp(r*1.8-w*.8,0.,1.)*.51));',LIN);
a(289,'Rising strips','Shapes',1.1,'float i=floor(p.x*8.);float e=clamp(r*1.9-h1(vec2(i,3.))*.9,0.,1.);e=1.-pow(1.-e,3.);return N(p+vec2(0.,1.-e));',LIN);
a(291,'Blink','Light',.7,'float b=step(.5,fract(r*4.))+step(.94,r);return K(G(p),min(1.,b));',LIN);
a(292,'Rainbow shine','Light',1.3,'float x=p.x+p.y*.3-r*1.9+.5;vec3 h=.5+.5*cos(6.283*(x*1.6+vec3(0.,.33,.67)));float g=exp(-x*x*9.);return add(K(G(p),so(0.,.3,r)),h*g*(1.-r*r)*1.2);',LIN);
a(293,'Laser scan','Light',1.3,'float y=1.-k*1.04;float d=p.y-y;vec4 c=K(G(p),step(0.,d));return add(c,vec3(.2,.85,1.)*(exp(-abs(d)*160.)*1.4+exp(-abs(d)*18.)*.35)*(1.-so(.95,1.,r)));',SOFT);
a(294,'Lightning','Light',1,'float f=max(exp(-pow((r-.10)*26.,2.)),.8*exp(-pow((r-.32)*30.,2.)));float x=p.x-.5-(fbm(vec2(p.y*4.,floor(r*9.)))-.45)*.6;float b=.006/(abs(x)+.004)*f;vec4 c=K(G(p),max(so(.34,.6,r),f*.8));return add(c,vec3(.75,.85,1.)*(b+f*.35));',LIN);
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
b(371,'Pendulum','Swing','vec2 o=vec2(.5,1.2);vec2 c=(p-o)*A();float an=sin(t*2.2)*.16*i,X=cos(an),Y=sin(an);return G(vec2(X*c.x-Y*c.y,Y*c.x+X*c.y)/A()/(1.+.26*i)+o-vec2(0.,.06*i));');
b(372,'Rock side to side','Swing','return G(zr(p,1.+.12*i,0.)+vec2(sin(t*3.)*.05*i,0.));');
b(373,'Rock up and down','Swing','return G(zr(p,1.+.12*i,0.)+vec2(0.,sin(t*3.)*.05*i));');
b(374,'Jelly','Swing','float w=sin(t*7.)*exp(-fract(t*.5)*3.)*.16*i;return G((p-.5)/(1.08+vec2(w,-w))+.5);');
b(375,'Lean left and right','Swing','vec2 c=p-.5;c.x+=c.y*sin(t*2.)*.18*i;return G(c/(1.+.14*i)+.5);');
b(376,'Zoom in, then out','Zoom','float e=sin(PI*clamp(r,0.,1.));return G(zr(p,1.+.36*i*e,0.));');
b(377,'Zoom out, then in','Zoom','float e=1.-sin(PI*clamp(r,0.,1.));return G(zr(p,1.+.36*i*e,0.));');
b(378,'Zoom in jumps','Zoom','float n=floor(t*1.6);float z=mod(n,4.)*.11*i;float e=exp(-fract(t*1.6)*8.)*i;return ZB(zr(p,1.+z+.05*e,0.),.10*e);');
b(379,'Turn and grow','Zoom','return G(zr(p,1.+.45*i*r,.35*i*r));');
b(380,'Turn and shrink','Zoom','return G(zr(p,1.+.45*i*(1.-r),-.35*i*(1.-r)));');
b(381,'Dolly zoom','Zoom','vec2 c=p-.5;float z=1.+.35*i*r;float d=length(c*A());return G(c/mix(z,1.+.02*i,so(.05,.6,d))+.5);');
b(382,'Go across','Slide','return G((p-.5)/(1.+.24*i)+.5+vec2((r-.5)*.20*i,0.));');
b(383,'Go up','Slide','return G((p-.5)/(1.+.24*i)+.5+vec2(0.,(r-.5)*.20*i));');
b(384,'From corner to corner','Slide','return G((p-.5)/(1.+.28*i)+.5+vec2((r-.5)*.22,(r-.5)*.20)*i);');
b(385,'Come, stay, go','Slide','float a1=1.-so(0.,.18,r),b1=so(.82,1.,r);float o=a1*a1*1.05-b1*b1*1.05;return DB(p+vec2(o,0.),vec2(o*.25,0.));');
b(386,'Turn now and then','Flip','float x=fract(t*.4);float an=so(.70,1.,x)*6.28318*i;float w=cos(an);vec2 c=p-.5;c.x/=(abs(w)<.03?.03:w);c/=1.+c.x*sin(an)*.4;return N(c+.5);');
b(387,'Going round in 3D','Flip','vec2 c=p-.5;float x=sin(t*1.2)*.42*i,y=cos(t*1.2)*.30*i;float w=1.+c.x*x+c.y*y;return N(c/w/(1.-.12*i)+.5);');
b(388,'Whirl slowly','Turn','return G(zr(p,1.+.55*i,t*.35*i));');
b(389,'Blinking lights','Light','float e=step(.5,fract(t*3.));return K(G(p),1.-.65*i*e);');
b(390,'Flash on the beat','Light','float e=exp(-fract(t*2.)*7.);return add(ZB(p,.06*e*i),vec3(1.,.97,.92)*e*.55*i);');
b(391,'Rainbow','Light','vec4 c=G(p);vec3 h=.5+.5*cos(6.283*(p.x*.8+p.y*.4-t*.25+vec3(0.,.33,.67)));return add(c,h*.26*i);');
b(392,'Glow on the beat','Light','float e=exp(-fract(t*2.)*4.);vec4 c=G(p);return add(c,max(LB(p,.035).rgb-.32,0.)*2.*e*i);');
b(393,'Shake on the beat','Camera','float e=exp(-fract(t*2.)*6.)*i;float n=floor(t*24.);vec2 o=vec2(h1(vec2(n,1.))-.5,h1(vec2(n,2.))-.5)*.09*e;return DB(zr(p,1.+.08*i+.05*e,0.)+o,o);');
b(394,'Colour split on the beat','Glitch','float e=exp(-fract(t*2.)*5.)*i;vec2 d=vec2(.03*e,.008*e);vec4 c=G(p);return vec4(G(p+d).r,c.g,G(p-d).b,c.a);');
b(395,'Water','Lens','vec2 o=vec2(sin(p.y*17.+t*3.),cos(p.x*14.+t*2.6))*.010*i;return G((p-.5)/(1.+.04*i)+.5+o);');
export const CO=C;
export const caOf=id=>L.find(x=>x.id===id),coOf=id=>C.find(x=>x.id===id);

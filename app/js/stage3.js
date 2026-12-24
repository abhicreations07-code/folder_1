// The photo studio: photos as real things in a room, seen by a camera with a lens.
const V3={sub:(a,b)=>[a[0]-b[0],a[1]-b[1],a[2]-b[2]],cross:(a,b)=>[a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]],norm:a=>{const l=Math.hypot(...a)||1;return a.map(x=>x/l);},dot:(a,b)=>a[0]*b[0]+a[1]*b[1]+a[2]*b[2]};
const mul=(a,b)=>{const o=new Float32Array(16);for(let c=0;c<4;c++)for(let r=0;r<4;r++)o[c*4+r]=a[r]*b[c*4]+a[4+r]*b[c*4+1]+a[8+r]*b[c*4+2]+a[12+r]*b[c*4+3];return o;};
const model=(p,r,my)=>{const[a,b,c]=r,ca=Math.cos(a),sa=Math.sin(a),cb=Math.cos(b),sb=Math.sin(b),cc=Math.cos(c),sc=Math.sin(c);// turn, then tilt, then roll
  const m=[cb*cc+sb*sa*sc,ca*sc,-sb*cc+cb*sa*sc,0,-cb*sc+sb*sa*cc,ca*cc,sb*sc+cb*sa*cc,0,sb*ca,-sa,cb*ca,0,p[0],p[1],p[2],1];if(my!=null)for(let c=0;c<4;c++)m[c*4+1]=c===3?2*my-m[13]:-m[c*4+1];return new Float32Array(m);};
const LIB=`#version 300 es
precision highp float;precision highp int;out vec4 o4;
#define PI 3.14159265
float h1(vec2 p){vec3 q=fract(vec3(p.xyx)*.1031);q+=dot(q,q.yzx+33.33);return fract((q.x+q.y)*q.z);}
float ns(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*f*(f*(f*6.-15.)+10.);return mix(mix(h1(i),h1(i+vec2(1,0)),f.x),mix(h1(i+vec2(0,1)),h1(i+vec2(1,1)),f.x),f.y);}
float fbm(vec2 p){float v=0.,a=.5;for(int i=0;i<5;i++){v+=a*ns(p);p=mat2(.8,.6,-.6,.8)*p*2.02;a*=.5;}return v;}
float sat(float x){return clamp(x,0.,1.);}
vec3 scr(vec3 a,vec3 b){return 1.-(1.-clamp(a,0.,1.))*(1.-clamp(b,0.,1.));}
float sf(vec2 p){return ns(p)*.72+ns(p*1.9+3.1)*.28;}
float SH(vec2 p,float t){vec2 w=vec2(sf(p*.95+t),sf(p*.95-t+5.));float a=p.x*.62+p.y*1.22+w.x*1.25;return sin(a*6.4+w.y*3.6)*.55+sin(a*13.+w.x*4.)*.13+sin(a*2.9-w.y*4.)*.42;}
vec3 silk(vec2 p,float t,vec3 col){float e=.006;float h=SH(p,t);vec3 n=normalize(vec3(-(SH(p+vec2(e,0.),t)-h)/e*.105,-(SH(p+vec2(0.,e),t)-h)/e*.105,1.));vec3 L=normalize(vec3(-.45,.75,.62)),H=normalize(L+vec3(0.,0.,1.));float d=clamp(dot(n,L),0.,1.);float s1=pow(clamp(dot(n,H),0.,1.),14.),s2=pow(clamp(dot(n,H),0.,1.),70.);float ao=clamp(.62+.42*h,0.,1.);vec3 c=mix(col*vec3(.17,.085,.022),col,pow(d*ao,1.1)*1.05);c+=mix(col,vec3(1.,.95,.78),.55)*s1*.42*ao+vec3(1.,.96,.84)*s2*.30*ao;c*=.975+.035*ns(p*vec2(420.,150.));return c;}
`;
// ---- one thing: a photo with its frame, a shadow, a flower
const VS=`#version 300 es
in vec4 aPos;uniform mat4 uVP,uM;uniform vec2 uS;uniform float uBend,uWave,uT;out vec2 vQ;out vec3 vW,vN,vX;
void main(){vec2 q=aPos.xy*uS;vec3 p=vec3(q,0.),n=vec3(0.,0.,1.),x=vec3(1.,0.,0.);if(abs(uBend)>.001){float a=q.x*uBend;p=vec3(sin(a)/uBend,q.y,(1.-cos(a))/uBend*1.);n=vec3(-sin(a),0.,cos(a));x=vec3(cos(a),0.,sin(a));}
if(uWave>.001){p.z+=sin(q.x*2.2+uT*1.3)*uWave;}
vQ=q;vec4 w=uM*vec4(p,1.);vW=w.xyz;vN=normalize(mat3(uM)*n);vX=normalize(mat3(uM)*x);gl_Position=uVP*w;gl_Position.y=-gl_Position.y;}`;
const FS=LIB+`in vec2 vQ;in vec3 vW,vN,vX;uniform sampler2D uPh;uniform vec4 uCrop;uniform vec2 uZ,uPx;uniform float uB,uA,uRev,uBlur,uT,uGlow,uMir,uFl,uSh,uBack,uSeed,uN,uEs,uDim,uInk,uBm,uSep;uniform vec4 uBru,uFad;uniform int uFr,uShp;uniform vec3 uEye,uC,uKey,uAmb;
float box(vec2 p,vec2 b){vec2 d=abs(p)-b;return length(max(d,0.))+min(max(d.x,d.y),0.);}
float heart(vec2 p){p.y+=.02;p.x=abs(p.x);if(p.y+p.x>1.)return length(p-vec2(.25,.75))-.35355;return length(p-vec2(0.,1.))<length(p-.5*max(p.x+p.y,0.))?length(p-vec2(0.,1.))*sign(p.x-p.y):length(p-.5*max(p.x+p.y,0.))*sign(p.x-p.y);}
vec3 pic(vec2 q){vec2 u=q/uZ+.5;u.y=1.-u.y;u=uCrop.xy+u*uCrop.zw;if(uBlur<.4)return texture(uPh,clamp(u,uCrop.xy,uCrop.xy+uCrop.zw)).rgb;vec3 s=vec3(0.);float w=0.,j=h1(gl_FragCoord.xy)*6.283;for(int i=0;i<22;i++){float f=(float(i)+.5)/22.,a=float(i)*2.39996+j;vec2 z=clamp(u+vec2(cos(a),sin(a))*sqrt(f)*uBlur*uPx,uCrop.xy,uCrop.xy+uCrop.zw);vec3 c=textureLod(uPh,z,max(0.,log2(uBlur*.42))).rgb;float g=1.+2.*pow(dot(c,vec3(.33)),4.);s+=c*g;w+=g;}return s/w;}
// the photo as it would be drawn in a comic: dark lines, few tones, old paper
vec3 inkOf(vec2 q,vec3 c){vec2 u=q/uZ+.5;u.y=1.-u.y;u=uCrop.xy+u*uCrop.zw;vec2 ts=vec2(textureSize(uPh,0));float R=max(1.,max(ts.x*uCrop.z,ts.y*uCrop.w)/720.),lo=log2(R);vec2 d=R/ts;vec3 w=vec3(.299,.587,.114);
#define LU(x,y) dot(textureLod(uPh,u+vec2(x,y)*d,lo).rgb,w)
float a=LU(-1.,-1.),b=LU(0.,-1.),e=LU(1.,-1.),f=LU(-1.,0.),m=LU(0.,0.),g=LU(1.,0.),h=LU(-1.,1.),i=LU(0.,1.),j=LU(1.,1.);float gx=e+2.*g+j-a-2.*f-h,gy=h+2.*i+j-a-2.*b-e;float ed=smoothstep(.20,.80,length(vec2(gx,gy)));float wide=dot(textureLod(uPh,u,lo+3.2).rgb,w);float dk=smoothstep(.012,.085,wide-m);
float v=smoothstep(.05,.84,m+(m-wide)*.8);v=mix(v,floor(v*5.+.5)/5.,.62);vec3 t=mix(vec3(.12,.070,.035),vec3(1.,.95,.845),v);t*=mix(vec3(1.),clamp(c/max(dot(c,w),.06),.3,2.),.30);float hs=(1.-smoothstep(.10,.55,v))*smoothstep(.35,.65,fract((q.x*.8+q.y)*62.))*.16;t+=hs*vec3(.5,.36,.2);t=mix(t,vec3(.075,.042,.022),clamp(ed*.62+dk*.58,0.,1.));t*=(.94+.12*ns(q*150.))*vec3(1.09,.985,.79);
float n=ns(u*8.)*.6+ns(u*27.)*.4;return mix(c,t,smoothstep(n-.13,n+.13,uInk*1.26-.13));}
// ink that spreads in water until the photo is there: big soft stains with lobed edges, veils and threads of paper between them
vec4 inkWet(vec2 q,vec3 c,float gr){vec2 n=q/uZ;float ar=uZ.x/uZ.y,s=uBru.y,k=uBru.x;vec2 p=vec2(n.x*ar,n.y);vec2 wp=vec2(fbm(p*1.9+s),fbm(p*1.9+s+7.3))-.5;vec2 pw=p+wp*.34;float d=9.;for(int i=0;i<10;i++){float z=float(i);vec2 o=vec2((h1(vec2(z,s))-.5)*ar*1.05,(h1(vec2(z+3.,s))-.5)*1.05);if(i==0)o*=.22;float t0=i<3?z*.045:.10+z*.055;float g=smoothstep(t0,t0+.55,k);if(g<=0.)continue;g=pow(g,.62);float R=(.30+.34*h1(vec2(z+5.,s)))*g*(1.+.25*ar*.5);vec2 w=(pw-o)*vec2(.86,1.06);d=min(d,length(w)-R);}
float a=fbm(p*5.2+wp*3.+s),b=ns(p*17.+wp*8.+s),e=ns(p*47.+s);float ro=(a-.5)*.24+(abs(b-.5)-.25)*.13+(e-.5)*.010;d+=ro-smoothstep(.74,1.,k)*.75;
float m=smoothstep(.007,-.014,d);float veil=smoothstep(.0,-.20,d);float al=max(m*mix(.58,1.,veil),.20*smoothstep(.085+.06*(a-.5),.0,d)*smoothstep(.05,.3,k));al=mix(al,1.,smoothstep(.80,1.,k));float L=dot(c,vec3(.299,.587,.114));float th=smoothstep(.030,.004,abs(fbm(p*2.3+wp*2.+s*1.7+uT*.012)-.5))*smoothstep(.35,.7,fbm(p*3.1+s+3.))*(1.-smoothstep(.70,1.,k)*.72);al*=1.-th*.55*smoothstep(-.34,-.05,d);
vec3 o=mix(c,vec3(.19,.19,.42)+c*.74,.80*(1.-L));o*=1.-.20*smoothstep(-.035,.0,d)*m;o=mix(o,vec3(.92,.92,.95),(1.-veil)*.16);float ed=max(abs(n.x)-.5,abs(n.y)-.5);if(uBru.z>.001)al*=smoothstep(0.,-uBru.z,ed+(a-.5)*uBru.z*.9);return vec4(o,al*gr);}
// a photo that a wet brush brings onto the paper. x how far, y seed, z how strong the drawing below is. m: 0 ink on white, 1 watercolour
vec4 brush(vec2 q,vec3 c,float gr){vec2 n=q/uZ;float ar=uZ.x/uZ.y;vec2 p=vec2(n.x*ar,n.y);float s=uBru.y,k=uBru.x;float d=9.;for(int i=0;i<9;i++){float z=float(i);vec2 o=vec2(h1(vec2(z,s))-.5,h1(vec2(z+3.,s))-.5)*vec2(ar*.80,.70);if(i==0)o*=.25;float g=smoothstep(z*.075,z*.075+.42,k);if(g<=0.)continue;float an=h1(vec2(z+7.,s))*1.4-.7;vec2 w=p-o;w=vec2(cos(an)*w.x-sin(an)*w.y,sin(an)*w.x+cos(an)*w.y);float R=(.20+.17*h1(vec2(z+5.,s)))*g;d=min(d,length(w*vec2(.66,1.15))-R);}
vec2 b=abs(n)-vec2(.5);float ed=max(b.x*ar,b.y);float ag=atan(n.y,n.x),rr=length(n);float r1=fbm(p*3.6+s)-.5,r2=ns(vec2(ag*17.+fbm(p*4.)*3.,rr*5.+s))-.5,r4=ns(vec2(ag*46.+s,rr*9.))-.5,r3=ns(p*52.+s)-.5;float ro=r1*.20+r2*.075+r4*.040*smoothstep(-.1,.25,r1+r2)+r3*.016;vec2 e4=abs(n)*2.;e4*=e4;float se=pow(e4.x*e4.x*e4.x*.96+e4.y*e4.y*e4.y,1./6.)*.5-.5;float lim=se*1.05+.055+ro*1.15;float full=smoothstep(.80,1.,k);d=mix(d,-.3,full*.0);d=min(d+ro,mix(9.,lim-.02,smoothstep(.55,1.,k)));d=max(d,lim);
float m=smoothstep(.010,-.012,d);for(int i=0;i<7;i++){float z=float(i);vec2 o=vec2((h1(vec2(z,s+9.))-.5)*ar*1.06,(h1(vec2(z+4.,s+9.))-.5)*1.05);float R=.010*h1(vec2(z,s+2.))+.004;m=max(m,smoothstep(R,R*.5,length(p-o)+r3*.02)*smoothstep(.2+z*.06,.3+z*.06,k)*.85);}
float L=dot(c,vec3(.299,.587,.114));vec3 sk=vec3(pow(clamp(L*1.12+.05,0.,1.),.85));float col=smoothstep(.02,-.16,d)*smoothstep(.18,.62,k);col=max(col,smoothstep(.75,1.,k));
if(uBm<.5){vec3 o=mix(sk*vec3(.96,.95,1.),c,col);o*=1.-.16*smoothstep(-.05,.0,d);return vec4(o,m*gr);}
float g2=0.;{vec2 u=n+.5;u.y=1.-u.y;u=uCrop.xy+u*uCrop.zw;vec3 w=vec3(.299,.587,.114);float wide=dot(textureLod(uPh,u,3.6+log2(max(1.,float(textureSize(uPh,0).x)/1400.))).rgb,w);g2=clamp((wide-L)*3.2+.04,0.,1.);}
float hat=.5+.5*sin((p.x*.7+p.y)*190.+r1*9.);float drw=clamp(g2*1.1+(1.-L)*(.14+.09*hat*smoothstep(.75,.25,L)),0.,.62);float la=smoothstep(.02,-.08,ed+.045+r1*.10)*uBru.z;vec3 pen=vec3(.36,.31,.33);vec3 wc=mix(c,c*c*(3.-2.*c),.25);wc=mix(wc,vec3(1.,.97,.93),.10*ns(p*6.+s)+.05);wc*=1.-.20*smoothstep(-.045,.0,d);float a1=m*.985,a2=drw*la*(1.-a1);return vec4((wc*a1+pen*a2)/max(a1+a2,.001),(a1+a2)*gr);}
// what polished metal sees around it: a dark room, a bright window above, a warm floor
vec3 env(vec3 r,vec3 dk,vec3 md,vec3 hi){float y=r.y*.5+.5;vec3 c=mix(dk,md,smoothstep(.10,.62,y));c=mix(c,hi,smoothstep(.62,.80,y)*(1.-smoothstep(.93,1.,y)*.5));c+=hi*.55*smoothstep(.86,.98,.5+.5*sin(r.x*5.+r.y*3.+1.));return c;}
void main(){vec2 q=vQ;float px=length(fwidth(q))*.75+.0002+uBlur*.0016*0.;vec3 c;float al=1.,e=box(q,uZ*.5);
if(uSh>.5){float s=uB;float d=box(q,uZ*.5);float a=1.-smoothstep(-s*.55,s,d);o4=vec4(0.,0.,0.,a*a*uA);return;}
vec3 N=normalize(vN),X=normalize(vX),Y=normalize(cross(N,X)),E=normalize(uEye-vW);if(dot(N,E)<0.){N=-N;if(uBack>.5){o4=vec4(uC*.12,uA);}}
float inn=1.;
if(uShp==1){float s=uZ.y*.90;vec2 p=q/s;p.y+=.52;float d=heart(p)*s;inn=smoothstep(px,-px,d);e=max(d,0.);if(d>uB)discard;e=d;}
if(uShp==2){float d=length(q)-uZ.y*.5;inn=smoothstep(px,-px,d);e=d;}
if(uShp==3){float d=e+(fbm(q*7.+uSeed)-.5)*.16+(fbm(q*24.+uSeed)-.5)*.05+.07;float st=(ns(vec2(q.x*2.+q.y*.7,q.y*42.)+uSeed)-.5)*.10*smoothstep(.12,.0,abs(d));inn=smoothstep(.035,-.035,d+st);e=d;}
if(uShp==0)inn=uFr==9?smoothstep(px+uEs*.6,-px-uEs*.6,e+(ns(q*46.+uSeed)-.5)*.007):smoothstep(px,-px,e);
if(uN>.5){float gl=uFr==3?.14:uFr==8?1.:0.;c=uFr==3?uC*.8+vec3(.2)*smoothstep(.75,1.,reflect(-E,N).y*.5+.5+.3*sin(q.x*9.+q.y*6.)):uC*(.55+.5*sat(N.y*.4+.6)+.12*fbm(q*40.));inn*=gl;e=max(e,0.);if(uFr==3||uFr==8){}}else if(inn>.001){c=pic(q);if(uInk>.001)c=inkOf(q,c);if(uBru.x>=0.&&uBru.w>.5){vec4 z=uBm>1.5?inkWet(q,c,inn):brush(q,c,inn);c=z.rgb;inn=z.a;}float dif=.90+.16*sat(dot(N,normalize(vec3(-.35,.75,.6))));c*=mix(vec3(1.),uKey,.22)*dif;vec3 H=normalize(E+normalize(vec3(-.5,.9,.5)));c+=uKey*pow(sat(dot(N,H)),60.)*.16;}
if(uShp==0||uShp==1||uShp==2){float b=uB;vec3 f=uFr==9?vec3(.93,.905,.865):vec3(0.);float fa=0.;vec2 a=abs(q)-uZ*.5;bool ver=uShp==0?a.x>a.y:false;float s=uShp==0?(ver?q.y:q.x):atan(q.y,q.x)*uZ.y*.5;vec3 out1=uShp==0?(ver?X*sign(q.x):Y*sign(q.y)):normalize(X*q.x+Y*q.y+1e-5);if(uShp==0)e=max(a.x,a.y);float t=sat(e/max(b,.0001));
 if(b>.0001&&e<=b+px){fa=smoothstep(b+px,b-px,uShp==0?max(a.x,a.y):e);if(uN>.5)fa*=smoothstep(-px,px,e);
  if(uFr==9){// a print torn by hand: small bites along the edge, fibres, old paper
   float bite=smoothstep(.52,.84,ns(q*34.+uSeed*3.))*.46+smoothstep(.60,.9,ns(q*13.+uSeed))*.26;float bo=b*(1.02-bite-.20*ns(q*85.+uSeed))+b*.50*(fbm(q*4.+uSeed)-.5);bo=max(bo,b*.30);fa=smoothstep(bo+px,bo-px,max(a.x,a.y));f*=.84+.13*ns(q*95.)+.10*fbm(q*22.);f*=1.-.22*smoothstep(bo-b*.35,bo,max(a.x,a.y));f*=.92+.12*sat(dot(N,normalize(vec3(-.3,.8,.6))));}
  else if(uFr==10){float bo=b*(.80+.45*(ns(q*17.+uSeed)-.5)+.25*(ns(q*60.+uSeed)-.5));fa=smoothstep(bo+px,bo-px,max(a.x,a.y));f=uC*(.8+.5*ns(q*70.));}
  else if(uFr==11){// white edge with a fine grey line in it
   f=vec3(.955,.95,.94)*(.90+.12*sat(dot(N,normalize(vec3(-.3,.8,.6)))));f*=1.-.42*smoothstep(.10,.03,abs(t-.40))*smoothstep(px*3.,px,abs(t-.40)*b*.15);f=mix(f,vec3(.55,.54,.55),smoothstep(.09,.04,abs(t-.38))*.75);f*=1.-.12*smoothstep(.10,0.,t);}
  else if(uFr==1){f=vec3(.965,.96,.95)*(.86+.18*sat(dot(N,normalize(vec3(-.3,.8,.6)))));f*=1.-.10*smoothstep(.12,0.,t);f*=.985+.03*ns(q*180.);}
  else if(uFr==2){// carved gold
   float pr=t<.16?sin(t/.16*PI)*.5:t<.72?.35+.65*sin((t-.16)/.56*PI):sin((t-.72)/.28*PI)*.6;float dpr=(t<.16?cos(t/.16*PI)*.5/.16:t<.72?.65*cos((t-.16)/.56*PI)/.56:.6*cos((t-.72)/.28*PI)/.28);
   float cell=b*1.9;float z=mod(s+cell*.5,cell)-cell*.5;float m=smoothstep(.16,.24,t)*smoothstep(.72,.62,t);vec2 l=vec2(z/cell*2.,(t-.44)/.28);float an=atan(l.y,l.x),rr=length(l);float leaf=cos(an*4.+rr*3.)*exp(-rr*rr*1.6)+.5*sin(rr*11.)*exp(-rr*2.2);float dl=dFdx(leaf)*0.;float gs=(cos(z/cell*PI*4.)*.5)*m;vec3 n=normalize(N*1.25-out1*dpr*.34+(ver?Y:X)*(-sin(an*4.+rr*3.)*exp(-rr*1.2)*.9*m+gs*.25)+out1*cos(rr*11.)*exp(-rr*1.7)*.75*m);
   float bd=abs(fract(s/(b*.17))-.5);if(t>.72&&t<.80){n=normalize(N+(ver?Y:X)*(fract(s/(b*.17))-.5)*2.2+out1*(t-.76)*18.);}
   vec3 r=reflect(-E,n);f=env(r,vec3(.13,.065,.015),vec3(.60,.38,.11),vec3(1.,.90,.62));f*=.72+.45*sat(dot(n,normalize(vec3(-.4,.8,.5))));f*=1.-.55*exp(-t*22.)-.25*m*sat(-leaf);f*=mix(vec3(1.),uC*1.15,.35);}
  else if(uFr==3){// glass edge
   vec3 r=reflect(-E,normalize(N+out1*(t-.5)*1.7));float fr=pow(1.-sat(dot(N,E)),2.);f=mix(uC*.35,vec3(.92,.98,1.),smoothstep(.55,.95,r.y*.5+.5)*.8)+uC*.35*(smoothstep(.12,0.,t)+smoothstep(.86,1.,t));f+=vec3(.5)*smoothstep(.9,1.,sin(s*3.+r.x*4.+uT*.3));fa*=.42+.45*(smoothstep(.10,.0,t)+smoothstep(.88,1.,t))+fr*.3;}
  else if(uFr==4){f=uC*(1.2+.4*sin(uT*1.4+s*2.));f=mix(f,vec3(1.),.62*exp(-pow((t-.5)*3.2,2.)));fa*=exp(-pow((t-.5)*2.2,2.));}
  else if(uFr==5){f=vec3(.035)+.03*smoothstep(.6,1.,reflect(-E,N).y*.5+.5);if(!ver){float hx=fract(q.x*(7.4/uZ.y)*1.);float g=step(.28,hx)*step(hx,.72)*step(.30,t)*step(t,.72);vec2 rr=abs(vec2(hx-.5,(t-.51)))-vec2(.17,.16);float hole=smoothstep(.06,.03,length(max(rr,0.)));f=mix(f,uAmb*1.5+.12,hole);fa=mix(fa,fa*.55,hole);}}
  else if(uFr==6){vec3 r=reflect(-E,normalize(N+out1*(t-.5)));f=env(r,uC*.12,uC*.55,mix(uC,vec3(1.),.75));}
  else if(uFr==7){f=vec3(.98,.975,.965)*(.92+.08*ns(q*120.));}
  else if(uFr==8){float g=fbm(vec2(s*3.,t*9.));f=mix(vec3(.19,.10,.045),vec3(.40,.24,.12),g)*(.6+.6*sin(t*PI));}
 }
 c=mix(f,c==c?c:vec3(0.),uN>.5?1.-fa:inn);if(uN>.5&&inn>0.&&fa<.01)c=c;al=max(inn,fa);
 if(uFr==9){float d0=max(a.x,a.y);c*=.965+.06*ns(q*170.)*(1.-inn*.4);if(inn>.5)c*=1.-.16*smoothstep(-.10,.0,d0);if(uEs>.002){al=smoothstep(uEs,-uEs,d0-b*.5);}}
}else al=inn;
if(uGlow>.001){float d=max(e-uB,0.);}
if(uBru.w>.5)al=inn;if(uSep>.001&&inn>.001){float Ls=dot(c,vec3(.299,.587,.114));vec3 old=mix(vec3(.12,.085,.055),vec3(1.,.95,.83),smoothstep(.02,.96,Ls));old*=.93+.10*ns(q*140.);c=mix(c,old,uSep*inn);}c*=uDim;c=mix(c,uFad.rgb,uFad.a);if(uRev<.999){float x=q.x/(uZ.x+2.*uB)+.5+(fbm(q*3.+uSeed)-.5)*.22;float tw=uFr==9?.012:.10;x+=uFr==9?(ns(q*38.+uSeed)-.5)*.03:0.;float k=smoothstep(tw,-tw,x-uRev*1.35+.16);float ed=(uFr==9?smoothstep(.05,.02,abs(x-uRev*1.35+.16))*.8:0.)+exp(-pow((x-uRev*1.35+.16)*11.,2.))*step(.002,uRev);c=scr(c,uKey*ed*.9);al*=k;}
if(uMir>.5){float d=sat((uFl-vW.y+.0)*0.+(vW.y<uFl?(uFl-vW.y):0.));al*=exp(-d*1.5)*.95;if(vW.y>uFl)al=0.;}
if(al*uA<.003)discard;o4=vec4(c,al*uA);}`;
// light around a thing, a beam, a flat floor
const FLOOR=LIB+`in vec2 vQ;in vec3 vW,vN,vX;uniform vec3 uEye,uC,uKey;uniform float uA,uT,uFl;uniform int uK;
void main(){vec3 E=normalize(uEye-vW);float d=length(vW.xz-uEye.xz);float f=pow(1.-sat(E.y),3.);vec3 c=uC;float a=.66-.40*f;
if(uK==1){vec2 q=vW.xz*.9;float m=fbm(q*1.4+fbm(q*2.)*1.5);float v=smoothstep(.06,.0,abs(m-.5));c=mix(c,c*1.7+.02,v*.45)*(0.85+.3*m);}
if(uK==2){vec2 q=vW.xz*vec2(1.,.22);c*=.75+.5*fbm(q*vec2(26.,3.));vec2 g=abs(fract(vW.xz*vec2(2.2,.35))-.5);c*=.72+.28*smoothstep(.5,.47,g.x);}
if(uK==3){vec2 g=abs(fract(vW.xz*.8)-.5);float l=smoothstep(.492,.5,max(g.x,g.y));c=mix(c*(.85+.3*h1(floor(vW.xz*.8+.0))),c*.45,l);}
float pool=exp(-dot(vW.xz*vec2(.55,.42),vW.xz*vec2(.55,.42)));c+=uKey*pool*.20;c+=uKey*f*.10;a*=exp(-max(d-7.,0.)*.12);o4=vec4(c,a*uA);}`;
const HALO=LIB+`in vec2 vQ;uniform vec2 uZ;uniform float uA,uT,uB;uniform int uK;uniform vec3 uC;
float seg(vec2 p,vec2 b){vec2 d=abs(p)-b;return length(max(d,0.))+min(max(d.x,d.y),0.);}
float heart(vec2 p){p.y+=.02;p.x=abs(p.x);if(p.y+p.x>1.)return length(p-vec2(.25,.75))-.35355;return min(length(p-vec2(0.,1.)),length(p-.5*max(p.x+p.y,0.)))*sign(p.x-p.y);}
void main(){vec2 q=vQ;vec3 c=vec3(0.);
if(uK==0){float d=max(seg(q,uZ*.5),0.);c=uC*(exp(-d*9.)*.75+exp(-d*2.6)*.32);}
if(uK==1){float s=uZ.y*.90;vec2 p=q/s;p.y+=.52;float d=abs(heart(p)*s-.012);float an=atan(q.y,q.x);float l=.0065/(d+.004)+exp(-d*13.)*.42;float n=0.;for(int i=0;i<4;i++){float z=float(i);float w=(ns(vec2(an*2.+z*5.+uT*.5,z*3.+uT*.3))-.5)*.10;n+=.0016/(abs(d-.02-z*.012-w*.7)+.0025);}c=mix(uC,vec3(1.,.93,.80),.35)*(l+n*.8);c+=uC*step(.997,h1(floor(q*90.+uT*.7)))*exp(-d*7.);}
if(uK==2){float r=length(q)-uZ.y*.5;float an=atan(q.y,q.x);float n=fbm(vec2(an*3.+uT*.25,r*7.-uT*.7));float fl=fbm(vec2(an*8.-uT*.5,r*16.-uT*1.6));float l=.010/(abs(r-.012)+.005)+exp(-abs(r)*8.)*(.35+n*.9)+smoothstep(.50,.9,fl)*exp(-max(r,0.)*4.5)*step(0.,r)*1.4;c=mix(uC,vec3(1.,.90,.66),sat(l*.33))*l;for(int i=0;i<3;i++){float z=float(i);vec2 k=vec2(an*(9.+z*5.),r*(9.+z*3.)-uT*(.8+z*.4));vec2 id=floor(k);float h=h1(id+z*7.);vec2 f=fract(k)-.5;c+=uC*step(.80,h)*exp(-dot(f,f)*60.)*exp(-max(r,0.)*3.4)*step(-.02,r)*1.6;}}
if(uK==3){vec2 p=q/uZ;float w=mix(.035,.30,p.y<.5?.5-p.y:0.);float b=smoothstep(w,w*.15,abs(p.x))*smoothstep(-.52,-.10,p.y)*smoothstep(.52,.40,p.y);b*=.60+.4*fbm(vec2(p.x*8.,p.y*2.-uT*.08));c=uC*b*.55;}
if(uK==4){float d=abs(length(q*vec2(1.,3.4))-uZ.x*.5);float an=atan(q.y*3.4,q.x);c=uC*(.010/(d+.006)+exp(-d*9.)*.22)*(.35+.65*pow(.5+.5*sin(an-uT*1.2),2.));c+=vec3(1.)*.004/(length(q-vec2(cos(uT*1.2+PI*.5),sin(uT*1.2+PI*.5)/3.4)*uZ.x*.5)+.004);}
if(uK==6){float r=length(q)/uB;float an=.5+.5*sin(uT*1.3+q.x*0.+uZ.y*40.);c=uC*(smoothstep(1.,.72,r)*(.55+.45*smoothstep(.3,1.,r))*.75+exp(-r*r*1.1)*.30)*(.55+.45*an)+vec3(1.)*exp(-r*r*7.)*.16;}
if(uK==5){float r=length(q)/(uZ.y*.5);float m=smoothstep(1.,.985,r);vec2 s=q/uZ.y*2.;vec3 n=vec3(s,sqrt(max(0.,1.-dot(s,s))));float t=fbm(s*2.6+3.)*.6+fbm(s*7.+1.)*.4;float cr=0.;for(int i=0;i<3;i++){float z=float(i);vec2 k=s*(3.+z*3.)+z*9.;vec2 id=floor(k);vec2 f=fract(k)-.5-(vec2(h1(id),h1(id+3.))-.5)*.5;float d=length(f)/(.12+.22*h1(id+5.));cr+=(smoothstep(1.15,.98,d)-smoothstep(.98,.7,d))*.10-smoothstep(.95,.3,d)*.05;}vec3 k=uC*(.52+.62*smoothstep(.30,.68,t)+cr)*(.70+.30*n.z);c=k*m+uC*exp(-max(r-1.,0.)*3.3)*.48*(1.-m)+uC*.5*exp(-max(r-1.,0.)*13.)*(1.-m);o4=vec4(c*uA,m*uA);return;}
o4=vec4(c*uA,0.);}`;
// a flower with soft petals, or a leaf branch
const FLOWER=LIB+`in vec2 vQ;uniform vec2 uZ;uniform float uA,uT,uBlur,uSeed;uniform vec3 uC;uniform int uK;
void main(){vec2 q=vQ/uZ.y*2.;float bl=.02+uBlur*.09;vec3 c=vec3(0.);float al=0.;float r=length(q),an=atan(q.y,q.x)+uSeed;
if(uK==2){vec2 p=vQ;float g=dot(p,normalize(vec2(1.,-.42)))+.16*sin(p.y*3.2+uT*.8)+.07*sin(p.y*7.+uT*1.3);float d=g-uSeed;float m=smoothstep(-.012,.012,d);if(m*uA<.004){float sh2=exp(-max(-d,0.)*5.5)*.55*uA;if(sh2<.01)discard;o4=vec4(0.,0.,0.,sh2);return;}vec3 k=silk(p*.95+vec2(-uSeed*.55,uSeed*.12),uT*.05,uC);k*=.72+.28*smoothstep(.0,.16,d);k+=vec3(1.,.9,.66)*exp(-d*60.)*.35;o4=vec4(k,m*uA);return;}
if(uK==1){vec2 p=q;p.x+=sin(p.y*2.2+uSeed)*.12;float st=smoothstep(.022+bl*.4,.0,abs(p.x))*step(-.95,p.y)*step(p.y,.92);c=vec3(.20,.27,.10);al=st*.9;for(int i=0;i<9;i++){float f=float(i);float sd=mod(f,2.)<.5?1.:-1.;vec2 o=vec2(0.,-.80+f*.205);float a=sd*(.95-.03*f)+(h1(vec2(f,uSeed))-.5)*.4;vec2 d=p-o;d=vec2(cos(a)*d.x-sin(a)*d.y,sin(a)*d.x+cos(a)*d.y);float L=.44*(1.-f*.055);d.y/=L;float w=.17*sin(PI*pow(sat(d.y),.8))+.0001;float m=smoothstep(1.+bl*3.,1.-bl*3.,abs(d.x)/w)*step(0.,d.y)*step(d.y,1.);vec3 l=mix(vec3(.10,.19,.07),vec3(.42,.54,.22),sat(d.y*.6+d.x*1.8+.25+h1(vec2(f,uSeed+4.))*.3));l*=1.-.35*smoothstep(.02,.0,abs(d.x));l=mix(l,uC,.22);c=mix(c,l,m);al=max(al,m);}o4=vec4(c,al*uA);if(al*uA<.004)discard;return;}
for(int l=0;l<4;l++){float z=float(l);float R=.98-z*.215;float n=l==3?6.:5.;float a=an+z*.78;float k=6.28318/n;float id=floor(a/k);float jt=h1(vec2(id,z+uSeed));float f=(fract(a/k)-.5)*2.+(jt-.5)*.16;float edge=R*(.86+.14*jt)*pow(max(1.-pow(abs(f)*.93,3.2),0.),.34)*(1.-.035*exp(-pow(f*5.,2.))+.012*sin(f*9.+jt*6.));float b2=bl*(1.+z*.2)+.012;float m=smoothstep(edge+b2,edge-b2,r);float t=sat(r/max(edge,.05));float cup=1.-f*f;vec3 p=mix(mix(uC,uC*vec3(.92,.50,.60),.55),mix(uC,vec3(1.),.62),smoothstep(.12,.95,t*(.72+.28*cup)));p*=.88+.12*cup;p*=1.+.03*sin(f*17.+sin(r*6.)*1.2)*smoothstep(.25,.8,t);vec2 L=normalize(vec2(-.5,.8));float side=dot(vec2(cos(an-uSeed),sin(an-uSeed)),L);p*=.93+.10*side;if(l>0){float sh=smoothstep(edge+.22,edge-.02,r)*(1.-m);c*=1.-.20*sh;}c=mix(c,p,m);al=max(al,m);}
float ce=smoothstep(.10+bl,.06,r);vec3 y=mix(vec3(.80,.56,.18),vec3(.98,.86,.42),ns(q*40.));c=mix(c,y*(.7+.5*sat(.5-q.x+q.y)),ce);for(int i=0;i<9;i++){float a=float(i)*.698+uSeed;vec2 p=vec2(cos(a),sin(a))*(.14+.05*h1(vec2(a,1.)));c=mix(c,vec3(.96,.82,.45),smoothstep(.020+bl*.6,.008,length(q-p))*.9);}
if(al*uA<.004)discard;o4=vec4(c,al*uA);}`;
// ---- the world behind everything; rd is the way the camera looks through this point
const BG=LIB+`in vec2 vUv;uniform vec3 uR3,uU3,uF3,uEye,uC,uC2;uniform vec2 uTan;uniform float uT,uBr,uBl,uSa,uHas,uAR,uSc,uK2,uRm,uWash,uGlw,uOp,uMo,uDur;uniform vec4 uGr;uniform vec2 uPo;uniform vec3 uKey;uniform sampler2D uBg;
float cloud(vec2 p){return fbm(p+fbm(p*1.7+uT*.01)*.8);}
vec3 bokeh(vec2 q,float n,float sp,vec3 a,vec3 b,float sz){vec3 s=vec3(0.);for(int i=0;i<4;i++){float z=float(i);vec2 g=q*(n+z*n*.45)+z*7.3;g.y-=uT*sp*(1.+z*.2);vec2 id=floor(g),f=fract(g)-.5;float h=h1(id+z*3.);vec2 o=(vec2(h1(id+5.),h1(id+9.))-.5)*.5;float r=(.10+.20*h1(id+2.))*sz;float d=length(f-o);float m=smoothstep(r,r*.82,d)*(.55+.45*smoothstep(r*.55,r,d));s+=m*step(.55,h)*mix(a,b,h1(id+1.))*(.25+.35*h1(id+7.))*(.7+.3*sin(uT*.8+h*30.));}return s;}
float ridge(float x,float s){float v=0.,a=.5;float p=x;for(int i=0;i<6;i++){v+=a*(1.-abs(ns(vec2(p,s+float(i)*3.))*2.-1.));p=p*2.05+s;a*=.47;}return v;}
vec3 sky(vec3 r,vec3 lo,vec3 mid,vec3 hi){float y=r.y;vec3 c=mix(lo,mid,smoothstep(-.02,.16,y));return mix(c,hi,smoothstep(.14,.62,y));}
void main(){vec2 n=vUv*2.-1.;n.y=-n.y;vec3 rd=normalize(uF3+uR3*n.x*uTan.x+uU3*n.y*uTan.y);vec2 q=vec2(atan(rd.x,-rd.z),asin(clamp(rd.y,-1.,1.)));vec3 c=vec3(0.);
if(uHas>.5){float a=uTan.x/uTan.y;vec2 u=n*.5/(uSc*(1.+.07*uMo*sin(uT*.16-1.2)+.07*uMo));u+=uPo*vec2(-.5,.5)+uMo*.018*vec2(sin(uT*.11),cos(uT*.13));if(a>uAR)u.y*=uAR/a;else u.x*=a/uAR;vec2 sh=vec2(atan(uF3.x,-uF3.z),-asin(uF3.y))*.30;u+=vec2(sh.x,-sh.y)*.6+uEye.xy*vec2(.012,.012);float d=clamp((uEye.z-3.)*.022,-.08,.08);u*=1.+d;u=vec2(u.x,-u.y)+.5;u=1.-abs(1.-mod(u,2.));
 if(uBl<.01)c=texture(uBg,u).rgb;else{float w=0.,j=h1(gl_FragCoord.xy)*6.283;for(int i=0;i<30;i++){float f=(float(i)+.5)/30.,an=float(i)*2.39996+j;vec3 k=textureLod(uBg,u+vec2(cos(an),sin(an))*sqrt(f)*uBl*.055*vec2(1./uAR,1.),uBl*4.).rgb;float g=1.+2.5*pow(dot(k,vec3(.33)),4.);c+=k*g;w+=g;}c/=w;}

 // the photo behind the photo: softer, darker at the edges, in the light of this scene
 c=(c-.5)*(1.+uGr.x)+.5;c+=vec3(.13,.02,-.13)*uGr.y+vec3(.06,-.08,.06)*uGr.z;float yy=dot(max(c,0.),vec3(.299,.587,.114));vec3 tn=uC/max(max(uC.r,max(uC.g,uC.b)),.01);c=mix(c,mix(yy*yy*tn*1.25,yy*tn*1.12,.5),uWash);if(uGlw>.001){vec2 lp=vec2(sin(uT*.13)*.45*uMo,.28);c+=uKey*uGlw*(exp(-dot(n-lp,n-lp)*1.5)*.34+pow(max(yy,0.),2.)*.30);}c=mix(uC2*.10,c,uOp);c=max(c,0.);}
vec3 pho=c;c=vec3(0.);if(uHas<.5||uRm>.001){
#if BGK==0
c=mix(uC2,uC,smoothstep(-.6,.7,q.y+q.x*.3));
#endif
#if BGK==1
{// dark room with one warm edge of light
float g=exp(-pow(length((q-vec2(.42,.26))*vec2(.9,1.2)),2.)*3.);c=mix(uC2*.35,uC2,smoothstep(-.7,.5,q.y))+uC*g*.42;float s=0.;for(int i=0;i<5;i++){float z=float(i);float a=.55+z*.05;float d=dot(q,vec2(sin(a),cos(a)))-(-.35+z*.21);s+=exp(-pow(d*(16.-z),2.))*.10*(.5+.5*sin(uT*.22+z*2.));}c+=uC*s*.6;c+=uC*.05*fbm(q*3.+uT*.03);c+=bokeh(q+2.,1.6,.010,uC,vec3(1.,.85,.6),1.)*.16;}
#endif
#if BGK==2
{// watercolour paper
vec2 p=q*2.4;float a=fbm(p+fbm(p*1.6)*1.6),b=fbm(p*2.2+4.+a);c=mix(vec3(.965,.955,.95),mix(uC,vec3(1.),.45),smoothstep(.42,.72,a)*.55);c=mix(c,uC2,smoothstep(.52,.78,b)*.32);float ed=smoothstep(.012,.0,abs(a-.55))*.10;c-=ed;c*=.965+.05*ns(q*260.)+.03*ns(q*90.);c*=1.-.20*smoothstep(.35,.95,length(q));}
#endif
#if BGK==3
{// tall lights of a golden hall
float d=abs(q.x);c=mix(uC2*.22,uC2*.9,exp(-pow(q.y*2.4,2.)));for(int i=0;i<18;i++){float z=float(i);float x=(z-8.5)*.145+uEye.x*(-.02-.004*mod(z,3.));float w=.0014+.0010*h1(vec2(z,2.));float l=w/(abs(q.x-x)+w)*(.35+.65*h1(vec2(z,5.)))*smoothstep(-.10,.05,q.y)*smoothstep(1.,.0,q.y);c+=uC*l*.34*(.75+.25*sin(uT*.5+z));}c+=uC*exp(-pow((q.y+.01)*6.,2.))*exp(-d*1.1)*.30;c+=bokeh(q+vec2(3.,1.),2.6,.012,uC,vec3(1.,.8,.4),.55)*.30;}
#endif
#if BGK==4
{c=mix(uC2*.35,uC2,exp(-dot(q*vec2(.9,1.3),q*vec2(.9,1.3))*2.));float nb=fbm(q*2.+uT*.012+fbm(q*3.)*1.2);c+=uC*smoothstep(.45,.85,nb)*.30;for(int i=0;i<3;i++){float z=float(i);vec2 k=q*(16.+z*14.);vec2 id=floor(k);float h=h1(id+z);vec2 f=fract(k)-.5;c+=vec3(.75,.88,1.)*step(.93,h)*exp(-dot(f,f)*(60.+z*30.))*(.5+.5*sin(uT*1.2+h*90.));}}
#endif
#if BGK==5
{c=mix(uC2,uC,smoothstep(-.35,.42,q.y+.18*q.x));c+=vec3(1.,.85,.62)*exp(-pow(length(q-vec2(-.5,.42)),2.)*2.6)*.42;c*=.92+.12*fbm(q*2.);c+=bokeh(q,1.3,.008,vec3(1.,.85,.6),vec3(1.),1.3)*.12;}
#endif
#if BGK==6
{// garden out of focus; uC the light, uC2 the leaves
vec2 p=q*1.6+uEye.xy*.03;float a=fbm(p*1.5),b=fbm(p*3.+7.);c=mix(uC2*.30,uC2*1.15,smoothstep(.28,.74,a));c=mix(c,uC*.8,smoothstep(.50,.86,b)*smoothstep(-.25,.45,q.y)*.75);c+=uC*exp(-pow(length((q-vec2(.18,.55))*vec2(.8,1.)),2.)*2.6)*.40;c+=bokeh(q+vec2(1.,3.),1.5,.004,uC,mix(uC,uC2,.4),1.25)*.55;c*=mix(.55,1.,smoothstep(-.55,.1,q.y));}
#endif
#if BGK==7
{float a=fbm(q*2.+uT*.02+fbm(q*2.7)*1.1);c=mix(uC2*.30,uC2*1.1,exp(-dot(q,q)*1.9))+uC*smoothstep(.45,.85,a)*.20;float an=0.;for(int i=0;i<5;i++){float z=float(i);float y=q.y+.22+.05*z-.22*pow(abs(q.x)*1.25,1.45)*1.7+.035*sin(q.x*3.+uT*.5+z);an+=.0018/(abs(y)+.0022)*smoothstep(.03,.40,abs(q.x));}c+=mix(uC,vec3(1.,.75,.55),.35)*an*.42;}
#endif
#if BGK==8
{// smoke that drifts in the dark, lit from below
float a=fbm(q*1.8+vec2(uT*.03,-uT*.02)+fbm(q*2.6-uT*.02)*1.3);c=uC2*.18+uC2*smoothstep(.35,.85,a)*.55;c+=uC*smoothstep(.40,.9,a)*exp(-dot(q,q)*1.5)*.32;}
#endif
#if BGK==9
{// sky and far mountains with mist: uC the light, uC2 the hills
vec3 s=sky(rd,mix(uC,vec3(1.),.35),mix(uC,vec3(.45,.62,.86),.62),vec3(.20,.38,.68));vec2 k=rd.xz/max(rd.y+.10,.04)*.35;float cl=cloud(k*vec2(.8,1.3)+uT*.008);s=mix(s,vec3(1.,.97,.93)*mix(vec3(1.),uC,.25),smoothstep(.46,.82,cl)*smoothstep(.0,.20,rd.y)*.78);c=s;for(int i=0;i<5;i++){float z=float(i);float px=q.x*(1.1+z*.55)+z*4.7+uEye.x*(.010+z*.014);float hh=(.255-z*.075)*(.45+.80*ridge(px,z*2.3+1.))-.040-z*.030;float m=smoothstep(.0035,-.0035,q.y-hh);float t=z/4.;vec3 col=mix(mix(uC,vec3(.62,.72,.86),.55),uC2,pow(t,.85));vec2 rp=vec2(px*5.+(hh-q.y)*3.5,(hh-q.y)*20.);float e1=fbm(rp),e2=fbm(rp+vec2(.10,.06));float sl=(e1-e2)*3.4;col*=1.+clamp(sl,-.35,.45)*(.25+t*.9);col*=.86+.26*fbm(vec2(px*22.,(hh-q.y)*60.))*t+.10*(1.-t);float mist=exp(-max(hh-q.y,0.)*(26.-z*3.))*0.+smoothstep(.0,-.16,q.y-hh)*(1.-t)*.62;col=mix(col,mix(uC,vec3(.86,.90,.96),.6),mist);c=mix(c,col,m);}}
#endif
#if BGK==10
{// sea at sunset
vec3 sun=normalize(vec3(.10,.055,-1.));float sd=max(dot(rd,sun),0.);
#define SKY(r) sky(r,vec3(1.,.62,.30),mix(uC,vec3(.86,.50,.48),.45),vec3(.24,.30,.52))
if(rd.y>0.){c=SKY(rd);vec2 k=rd.xz/(rd.y+.055)*.22;float cl=cloud(k*vec2(.55,1.6)+uT*.006),c2=cloud(k*vec2(.55,1.6)+vec2(.05,-.08)+uT*.006);float m=smoothstep(.40,.74,cl)*smoothstep(.0,.10,rd.y);vec3 lit=mix(vec3(.46,.30,.40),vec3(1.,.70,.42),sat(.5+(cl-c2)*5.+pow(sd,8.)*.6));c=mix(c,lit,m*.85);c+=vec3(1.,.72,.38)*pow(sd,26.)*.34+vec3(1.,.92,.72)*smoothstep(.99935,.9997,sd)*1.2+vec3(1.,.6,.3)*pow(sd,5.)*.09;}
else{float t=min(1.15/max(-rd.y,.004),190.);vec2 p=uEye.xz+rd.xz*t;float A=exp(-t*.012);vec2 g=vec2(0.);float f=.9,am=.30;vec2 dr=vec2(.25,1.);for(int i=0;i<6;i++){float ph=dot(p,dr)*f+uT*(.55+.38*float(i))*1.1;float w=ns(p*f*.35+float(i)*3.)*2.;g+=dr*cos(ph+w*2.)*f*am;f*=1.72;am*=.50;dr=mat2(.72,.69,-.69,.72)*dr;}g+=vec2(ns(p*5.+uT*.9)-.5,ns(p*5.-uT*.8+7.)-.5)*.6;vec3 N=normalize(vec3(-g.x*.30*A,1.,-g.y*.30*A));vec3 rf=reflect(rd,N);rf.y=abs(rf.y)+.01;float fr=.04+.96*pow(1.-max(dot(N,-rd),0.),5.);vec3 s=SKY(rf);s+=vec3(1.,.74,.40)*pow(max(dot(rf,sun),0.),220.)*3.2+vec3(1.,.62,.30)*pow(max(dot(rf,sun),0.),18.)*.34;c=mix(mix(vec3(.04,.10,.15),uC2,.4),s,sat(fr*1.15+.06));float foam=smoothstep(.62,.80,fbm(p*vec2(.5,1.6)+vec2(0.,uT*.25)))*exp(-t*.10);c=mix(c,vec3(1.,.90,.80)*.85,foam*.42);c=mix(c,SKY(vec3(rd.x,.01,rd.z)),1.-exp(-t*.010));}}
#endif
#if BGK==11
{// velvet curtain with deep folds
float x=q.x*1.35+.04*sin(q.y*3.);float w=fbm(vec2(x*2.2,q.y*.35))*1.1;float ph=x*26.+w*5.;float f=sin(ph)*.62+sin(ph*.47+1.7)*.38;float n=cos(ph);float l=pow(sat(.46+.50*f),1.7);float sh=pow(sat(.5+.5*sin(ph+1.1)),6.)*.42;c=uC*(.06+.78*l)+mix(uC,vec3(1.,.55,.42),.35)*sh;c*=.90+.12*ns(vec2(x*180.,q.y*60.));float top=.0;for(int i=0;i<3;i++){float z=float(i);float cx=(z-1.)*.78;float d=q.y-(.30+.34*pow(abs((q.x-cx)/.39),2.)*.62);if(abs(q.x-cx)<.40&&d>0.){float r=(d+.001)*24.+(q.x-cx)*3.;float k=sin(r)*.5+.5;vec3 s=uC*(.12+.80*pow(k,1.5))+uC*.25*pow(k,8.);c=mix(c,s*(1.-.4*smoothstep(.0,.05,.03-d)),smoothstep(0.,.006,d));}}c*=mix(.28,1.12,exp(-dot(q*vec2(.95,1.25),q*vec2(.95,1.25))*1.8));}
#endif
#if BGK==12
{// golden silk
c=silk(q*1.25+uEye.xy*.02,uT*.035,uC);c*=mix(.55,1.08,exp(-dot(q*vec2(.8,1.1),q*vec2(.8,1.1))*1.5));}
#endif
#if BGK==13
{// a tunnel of light: frames of six sides, one after the other
float R=1.45;float md=1e9;vec2 p0=uEye.xy;vec3 col=uC2*.05;for(int s=0;s<6;s++){float a=float(s)*PI/3.+PI/6.;vec2 nn=vec2(cos(a),sin(a));float dn=dot(rd.xy,nn);if(dn>1e-4){float t=(R-dot(p0,nn))/dn;if(t<md){md=t;}}}vec3 h=uEye+rd*md;float z=-h.z;float cell=1.15;float fz=abs(fract(z/cell)-.5)*cell;float dist=md;float w=.030+dist*.0012;float li=smoothstep(w,w*.35,fz);li=mix(li,.10,smoothstep(9.,17.,dist));float gl=exp(-fz*7.)*.42;float fade=exp(-dist*.075);float an=atan(h.y,h.x);float pn=.82+.18*step(.03,abs(fract(an/PI*3.+.5)-.5));float br=.6+.4*sin(z*.9-uT*1.1);col+=uC2*(.10+.22*fbm(vec2(an*6.,z*2.)))*pn*fade;col+=uC*(gl*(.7+.5*br))*fade;col=mix(col,mix(uC,vec3(1.),.68)*1.12,li*sat(fade*1.8));if(h.y<-.9){float rl=exp(-fz*3.2)*.30;col+=uC*rl*fade;}col+=uC*exp(-pow(length(rd.xy/max(-rd.z,.01))*5.,2.))*.55;c=col;}
#endif
#if BGK==14
{// dark stage with beams from above
c=mix(uC2*.12,uC2*.75,exp(-pow((q.y-.05)*2.,2.))*exp(-q.x*q.x*1.2));for(int i=0;i<2;i++){float s=i==0?-1.:1.;vec2 o=vec2(s*.42,.62);vec2 d=normalize(vec2(-s*.40,-1.));vec2 k=q-o;float al=dot(k,d);float ac=abs(dot(k,vec2(-d.y,d.x)));float w=.03+al*.20;float b=smoothstep(w,w*.2,ac)*step(0.,al)*exp(-al*1.1);b*=.72+.35*fbm(vec2(ac*9.,al*3.-uT*.10));c+=uC*b*.50;c+=mix(uC,vec3(1.),.6)*.0035/(length(k)+.010);}c+=uC*.05*fbm(q*3.+uT*.03);}
#endif
#if BGK==15
{// clear glass and cold light
c=mix(uC2*.18,uC2,exp(-dot(q*vec2(.8,1.1),q*vec2(.8,1.1))*1.5));for(int i=0;i<7;i++){float z=float(i);float x=(z-3.)*.30+uEye.x*(-.03-.008*z)+.05*sin(z*3.);float w=.10+.06*h1(vec2(z,3.));float d=abs(q.x-x-q.y*.10)-w;float in1=smoothstep(.004,-.004,d);float ed=.0022/(abs(d)+.0024);c+=uC*in1*.045+mix(uC,vec3(1.),.5)*ed*.20*smoothstep(-.45,.3,q.y);}c+=uC*pow(sat(q.y*1.2+.2),2.)*.30;c+=bokeh(q+5.,2.,.006,uC,vec3(1.),.7)*.12;}
#endif
#if BGK==16
{// palace against the evening sky
vec3 s=sky(rd,mix(uC,vec3(.95,.52,.36),.6),vec3(.34,.27,.44),vec3(.045,.07,.17));vec2 k=rd.xz/max(rd.y+.12,.05)*.30;s=mix(s,mix(uC,vec3(.72,.44,.46),.6),smoothstep(.50,.82,cloud(k+uT*.006))*smoothstep(.02,.22,rd.y)*.42);{vec2 z=rd.xy*60.;vec2 id=floor(z);s+=step(.975,h1(id))*exp(-dot(fract(z)-.5,fract(z)-.5)*30.)*smoothstep(.18,.5,rd.y)*.8;}c=s;vec2 p=rd.xy/max(-rd.z,.15)*2.35;p.x+=uEye.x*-.03-.10;p.y+=.02;float D=1e3;float ax=abs(p.x);
#define DM(X,B,W,H) {vec2 e=vec2(p.x-(X),p.y-(B));D=min(D,max(abs(e.x)-W*.86,max(e.y-H*.0,-e.y-3.)));vec2 g=e-vec2(0.,0.);float rr=W*(sqrt(max(0.,1.-pow(sat(g.y/(W*1.35)),2.)))+.10*sin(sat(g.y/(W*1.35))*PI));if(g.y>=0.&&g.y<W*1.42)D=min(D,abs(g.x)-rr);if(g.y>=W*1.30&&g.y<W*2.1)D=min(D,abs(g.x)-W*.035*(1.-(g.y-W*1.30)/(W*.8)));}
D=min(D,max(ax-1.32,p.y-.34));D=min(D,max(ax-.62,p.y-.52));DM(0.,.60,.25,1.)DM(-.52,.50,.105,1.)DM(.52,.50,.105,1.)DM(-.92,.36,.10,1.)DM(.92,.36,.10,1.)DM(-1.26,.42,.085,1.)DM(1.26,.42,.085,1.)
float m=smoothstep(.006,-.006,D);float fl=floor((p.y+2.)*7.5);vec2 a=vec2(fract(p.x*7.5+.5)-.5,fract((p.y+2.)*7.5));float arch=smoothstep(.02,-.02,max(abs(a.x)-.25,a.y-(.66-a.x*a.x*4.)))*step(.12,a.y)*step(p.y,.50);float h2=h1(vec2(floor(p.x*7.5+.5),fl));float up1=.5+.5*cos(p.x*7.5*6.2832);float lit=exp(-fract((p.y+2.)*2.5)*2.2)*(.45+.55*up1);vec3 w=mix(vec3(.17,.12,.13),uC*vec3(.95,.66,.42),lit*.72+.10);w*=.86+.22*fbm(p*18.);w*=1.-.30*smoothstep(.07,.0,a.y);vec3 win=mix(vec3(.09,.055,.05),vec3(1.,.74,.36),step(.42,h2)*(.55+.45*h2));w=mix(w,win,arch*.92);float bl2=exp(-max(D+.0,0.)*9.)*(1.-m);c+=uC*bl2*.16;w=mix(w,s,.10);c=mix(c,w,m);}
#endif
#if BGK==17
{// ceremony hall: thin rings of light around the middle
c=mix(uC2*.16,uC2*.8,exp(-dot(q*vec2(.85,1.),q*vec2(.85,1.))*1.9));vec2 p=q-vec2(0.,.10);float r=length(p);for(int i=0;i<4;i++){float z=float(i);float R=.34+z*.135;float d=abs(r-R);float an=atan(p.y,p.x);c+=uC*(.0011/(d+.0014)+exp(-d*28.)*.05)*(.35+.65*sat(.4+p.y*1.6))*(.7+.3*sin(an*3.+uT*(.3-.1*z)));}float b=0.;for(int i=0;i<9;i++){float a=(float(i)-4.)*.235;vec2 d=vec2(sin(a),cos(a));vec2 k=q-vec2(0.,-.10);float al=dot(k,d),ac=abs(dot(k,vec2(d.y,-d.x)));b+=smoothstep(.020+al*.05,.0,ac)*step(0.,al)*exp(-al*1.4)*(.5+.5*sin(uT*.35+float(i)*1.9));}c+=uC*b*.20;}
#endif
#if BGK==19
{// bright studio paper, soft in the middle
float d=length(q*vec2(.95,1.25)-vec2(-.02,-.05));c=mix(uC,uC2,smoothstep(.0,.78,d));c*=.985+.02*ns(q*300.);}
#endif
#if BGK==20
{// a black room, faint warm light at one side
c=mix(uC2,uC2*.25,smoothstep(.0,.8,length(q*vec2(.8,1.1))));c+=uC*exp(-pow(length(q-vec2(-.62+.1*sin(uT*.3),.1)),2.)*4.)*.42;c+=uC*.6*exp(-pow(length(q-vec2(.6,-.35)),2.)*5.)*.22;}
#endif
#if BGK==21
{// pale paper with a breath of pink that moves
c=mix(uC,uC2,smoothstep(-.5,.6,q.x*.9*sin(uT*.35)+q.y*.7*cos(uT*.27)));c*=.985+.02*ns(q*260.)+.012*ns(q*70.);}
#endif
#if BGK==22
{// an old room in the morning: a pale wall, sun through a window, stains
vec2 p=q+vec2(uEye.x*.03,uEye.y*.02);float n=fbm(p*2.2),f=fbm(p*8.);vec3 be=mix(vec3(.70,.61,.45),vec3(.88,.81,.66),smoothstep(-.4,.35,p.y+n*.2));float mu=abs(fract((p.x+p.y*.05+.03)/.215)-.5)*.215;float bars=smoothstep(.006,.030,mu);float hb=smoothstep(.004,.020,abs(p.y+.02));float win=smoothstep(.135,.085,p.y)*smoothstep(-.42,-.20,p.y);vec3 su=vec3(1.05,1.02,.94);c=mix(be*.90,su,win*(.30+.68*bars*mix(.7,1.,hb)));float bl2=smoothstep(.10,.03,abs(p.y-.215));c=mix(c,be*.98,.35*bl2);c=mix(c,vec3(.80,.71,.52)*(.92+.1*n),smoothstep(.275,.300,p.y));c*=1.-.30*smoothstep(.262,.288,p.y)*smoothstep(.315,.288,p.y);c=mix(c,vec3(.55,.40,.22),smoothstep(.62,.82,f)*smoothstep(.45,.65,n)*.38*(1.-smoothstep(.2,.3,p.y)));c*=.97+.04*ns(q*200.);}
#endif
#if BGK==18
{// deep blue room with leaning walls of light
c=mix(uC2*.22,uC2*.9,smoothstep(-.6,.6,q.x*.4+q.y));for(int i=0;i<6;i++){float z=float(i);float d=dot(q,normalize(vec2(1.,.55)))-(z-2.5)*.33+uEye.x*.03*(1.+z*.2);float w=.10;float in1=smoothstep(.006,-.006,abs(d)-w);c=mix(c,uC2*(.35+.9*smoothstep(-w,w,d)),in1*.6);c+=mix(uC,vec3(1.,.72,.42),step(3.5,mod(z*3.,5.)))*.0016/(abs(abs(d)-w)+.002)*.26;}}
#endif
}
if(uHas>.5){float g0=dot(pho,vec3(.299,.587,.114));pho=mix(vec3(g0),pho,uSa)*uBr;c=scr(pho*(1.-.35*uRm),max(c-.05,0.)*1.05*uRm);}else{float g=dot(c,vec3(.299,.587,.114));c=mix(vec3(g),c,uSa)*uBr;}c+=(h1(gl_FragCoord.xy+uT)-.5)*.006;o4=vec4(clamp(c,0.,1.),uK2);}`;
// ---- what is in the air, over everything
const AIR=LIB+`in vec2 vUv;uniform vec2 uR;uniform float uT,uGold,uPet,uBok,uSmk,uEmb,uRay,uFla,uVig,uSz,uSp,uFlash,uLeak,uLs,uBeam,uLm;uniform vec3 uC,uPc,uEye;
void main(){vec2 u=vUv;u.y=1.-u.y;float ra=uR.x/uR.y;vec2 q=u*vec2(ra,1.);float t=uT*uSp;vec3 l=vec3(0.);vec3 pc=vec3(0.);float al=0.;vec2 par=uEye.xy*.10;
if(uGold>.001)for(int i=0;i<5;i++){float z=float(i)+1.;float s=5.+z*z*2.1;vec2 w=vec2(fbm(q*1.1+z*3.+t*.06)-.45,fbm(q*1.1-z*2.+t*.05+8.)-.45)*.5;vec2 k=(q+w-par*(6.-z)*.25+vec2(-t*.012*z,-t*(.016+.006*z)))*s;vec2 id=floor(k),f=fract(k)-.5;float h=h1(id+z*3.),h2=h1(id+z*9.);vec2 o=(vec2(h2,h1(id+z*5.))-.5)*.6;float r=length(f-o),bg=pow(h2,6.);float sz=mix(.022,.15,bg)*uSz;l+=uC*(smoothstep(sz,sz*.2,r)*mix(.95,.22,bg)+.0010*uSz/(r*r+.004))*step(.60,h)*(.25+.75*pow(.5+.5*sin(t*(1.+h*1.6)+h*50.),2.))*uGold;}
if(uEmb>.001)for(int i=0;i<4;i++){float z=float(i)+1.;vec2 k=q*(4.+z*2.2);k.y-=t*(.55+z*.14);k.x+=(fbm(vec2(k.y*.35,z*3.+t*.12))-.5)*2.;vec2 id=floor(k),f=fract(k)-.5;float h=h1(id+z*7.),h2=h1(id+z*3.);vec2 d=f-(vec2(h2,h1(id+z))-.5)*.6;float r=length(d*vec2(1.,.55));l+=vec3(1.,.48,.14)*(.0007/(r*r+.0005))*step(.70,h)*(.4+.6*sin(t*7.+h*60.))*uEmb*uSz*.8;}
if(uBok>.001)for(int i=0;i<3;i++){float z=float(i)+1.;vec2 k=(q-par*z*.3)*(1.2+z*.8)+z*4.;k.y-=t*.02*z;vec2 id=floor(k),f=fract(k)-.5;float h=h1(id+z*31.);vec2 o=(vec2(h,h1(id+z*57.))-.5)*.45;float r=(.10+.17*h1(id+z*11.))*uSz;float d=length(f-o);l+=uC*smoothstep(r,r*.86,d)*(.45+.55*smoothstep(r*.5,r,d))*step(.58,h)*.16*(.6+.4*sin(t*.9+h*20.))*uBok;}
if(uRay>.001){vec2 o=vec2(.12*ra,1.20);vec2 d=q-o;float an=atan(d.x,-d.y);float b=ns(vec2(an*7.+t*.10,1.))*.6+ns(vec2(an*17.-t*.13,5.))*.4;l+=uC*smoothstep(.42,.95,b)*exp(-length(d)*.8)*.95*uRay;}
if(uSmk>.001){float a=fbm(q*1.6+vec2(t*.05,-t*.03)+fbm(q*2.4-t*.04)*1.2);float m=smoothstep(.42,.86,a)*smoothstep(.75,.0,u.y)*uSmk*.62;l+=mix(uC,vec3(.8),.6)*m*.42;}
if(uFla>.001){vec2 o=vec2((.5+.32*sin(t*.12))*ra,.80);vec2 d=q-o;l+=uC*(exp(-dot(d,d)*8.)*.30+exp(-abs(d.y)*90.)*exp(-abs(d.x)*1.5)*.34+.006/(length(d)+.02))*uFla;for(int i=1;i<5;i++){vec2 g=q-mix(o,vec2(ra,1.)-o,float(i)*.36);float r=.03+.02*float(i);l+=mix(uC,vec3(.4,.7,1.),float(i)*.2)*smoothstep(r,r*.7,length(g))*.05*uFla;}}
if(uPet>.001)for(int i=0;i<5;i++){float z=float(i);float s=(1.5+z*.95)/max(uSz,.3);vec2 gq=(q-par*(5.-z)*.4)*s;float tt=t*(.17-.016*z);gq-=vec2(tt*.75+sin(q.y*2.+z+t*.35)*.28,-tt*1.15);gq+=z*7.3;vec2 id=floor(gq),f=fract(gq)-.5;float h=h1(id+z*13.),h2=h1(id+z*5.),h3=h1(id+z);if(h<1.-.30*uPet)continue;vec2 o=(vec2(h3,h2)-.5)*.42;float a=h*6.28+t*.7*(h2-.4);vec2 d=f-o;d=vec2(cos(a)*d.x-sin(a)*d.y,sin(a)*d.x+cos(a)*d.y);float fl=cos(h2*6.+t*1.3*(h3-.3)*2.);d/=.10+.06*h2;d.x/=.30+.70*abs(fl);float ty=clamp(d.y*.5+.5,0.,1.);float w=.98*pow(sin(PI*pow(ty,.72)),.62);float so=z<.5?.40:z>3.5?.16:.07;float m=smoothstep(1.,1.-so*2.2,abs(d.x)/max(w,.001))*smoothstep(-1.02,-.98,d.y)*smoothstep(1.02,1.-so,d.y)*smoothstep(.20,.42,length((u-.5)*vec2(1.,.72)));vec3 k=mix(uPc*.42,mix(uPc,vec3(1.,.90,.92),.5),clamp(ty*.75+.18+.18*fl,0.,1.));k*=.74+.38*smoothstep(-1.,1.,d.x*sign(fl));pc=mix(pc,k,m);al=1.-(1.-al)*(1.-m);}
if(uLeak>.001&&uLm>.5){float lt=t*.75+uLs*2.9;for(int i=0;i<3;i++){float z=float(i);float a=lt*(.55+.13*z)+z*2.1+uLs;vec2 o=vec2((.5+.62*cos(a))*ra,.5+.62*sin(a*1.13+z));vec2 d=(q-o)*vec2(.85,1.1);float g=exp(-dot(d,d)*(uLm<1.5?3.4:uLm<2.5?2.2:3.));float on=pow(.5+.5*sin(lt*(1.1+.27*z)+z*1.9),uLm<1.5?2.2:1.4);vec3 k;if(uLm<1.5)k=i==0?vec3(1.,.52,.78):i==1?vec3(.52,.86,1.):vec3(1.,.93,.86)*1.25;else if(uLm<2.5)k=i==0?vec3(.90,.26,.12):i==1?vec3(.16,.42,.95):vec3(.55,.18,.42);else if(uLm>4.5)k=i==0?vec3(1.,.12,.46):i==1?vec3(.98,.22,.55):vec3(1.,.46,.30);else if(uLm<3.5)k=i==0?vec3(1.,.70,.74):i==1?vec3(1.,.88,.72):vec3(.78,.76,.98);else k=i==0?vec3(1.,.62,.18):i==1?vec3(.95,.45,.12):vec3(.25,.42,.30);l+=k*g*on*uLeak*(uLm<1.5?1.05:uLm<2.5?.72:uLm>4.5?.80:.6);}}
else if(uLeak>.001){float lt=t*.55+uLs*3.7;vec2 o=vec2((.70+.16*sin(lt*.8))*ra,.90+.10*cos(lt*.6));float r=(.21+.05*sin(lt*1.1))*min(1.,ra*.55+.3);float d=length(q-o);float k=pow(.5+.5*sin(lt*1.9),2.);l+=vec3(1.,.14,.32)*(smoothstep(r,r*.55,d)*.72*k+exp(-d*d*7.)*.20)*uLeak;vec2 o2=vec2((.93+.05*cos(lt*.7))*ra,.06+.08*sin(lt));float d2=length((q-o2)*vec2(1.,1.5));l+=vec3(.42,.24,1.)*(smoothstep(.20,.08,d2)*.42*pow(.5+.5*cos(lt*1.3),2.)+exp(-d2*d2*8.)*.14)*uLeak;vec2 o3=vec2(.02*ra,.95);l+=vec3(1.,.62,.34)*exp(-dot(q-o3,q-o3)*3.)*.10*uLeak;
for(int i=0;i<3;i++){float z=float(i);vec2 k2=(q+vec2(t*.013*(z+1.),t*.02*(z-1.)))*(9.+z*8.);vec2 id=floor(k2);float h=h1(id+z*17.);vec2 f=fract(k2)-.5-(vec2(h1(id+3.),h1(id+8.))-.5)*.7;l+=vec3(1.,.95,.86)*step(.955,h)*smoothstep(.055,.015,length(f*vec2(1.,.7+h1(id))))*(.3+.4*sin(t*1.7+h*90.))*.8;}}
float v=1.-uVig*smoothstep(.45,1.05,length((u-.5)*vec2(1.15,1.)));l/=1.+.45*max(l.r,max(l.g,l.b));
// out = petals over the picture, light on top, dark corners
float a=1.-(1.-al)*v;o4=vec4(pc*al*v+l*(1.-al*.5),a);if(uBeam>.001){vec2 c0=vec2(.5*ra,.46);vec2 e=(q-c0)*vec2(1.,1.9);float pool=smoothstep(.95,.05,length(e));vec2 o=vec2(.62*ra,1.12),dv=q-o;float an=atan(dv.x+.16*-dv.y,-dv.y);float ray=ns(vec2(an*22.+3.,t*.10))*.6+ns(vec2(an*55.,t*.16+4.))*.4;float shaft=smoothstep(.40,.02,abs(an))*smoothstep(1.25,.1,length(dv))*(.35+.9*ray);float dk=(1.-pool)*uBeam;o4=vec4(o4.rgb*(1.-dk),1.-(1.-o4.a)*(1.-dk));o4.rgb+=vec3(1.,.90,.70)*shaft*.42*uBeam;}
if(uFlash>.001){vec2 d=(u-vec2(.5,.52))*vec2(ra,1.);float r=dot(d,d);vec3 w=mix(vec3(.735,.70,.645),vec3(1.,.965,.90),exp(-r*2.4))+vec3(.12)*exp(-r*22.);float k=clamp(uFlash,0.,1.);o4=vec4(mix(o4.rgb,min(w,1.),k),mix(o4.a,1.,k));}}`;
// table, pages and cover of the comic book; uSp the place and size of the light on them
const PAPER=LIB+`in vec2 vQ;in vec3 vW;uniform vec2 uZ;uniform float uA,uT,uSeed,uSoft;uniform vec3 uC,uSp;uniform int uK;
void main(){vec2 q=vQ;vec3 c;float px=length(fwidth(q))*.8+.0003;vec2 a2=uZ*.5-abs(q);float al=smoothstep(-px,px,min(a2.x,a2.y));
if(uK==2){float r=q.y*1.18+.05*sin(q.x*.5);float id=floor(r);float f=fract(r);float of=h1(vec2(id,3.))*20.;vec2 g=vec2(q.x*.55+of,f*3.+id*7.);float kn=0.;for(int i=0;i<2;i++){vec2 k=vec2((floor((q.x+of)/5.+float(i)*.5)+.5+(h1(vec2(id,float(i)+floor((q.x+of)/5.)))-.5)*.7)*5.-of,.5);float d=length((vec2(q.x,f)-k)*vec2(1.2,3.));kn+=exp(-d*d*2.6);}float gr=fbm(vec2(g.x*1.3,g.y*5.+kn*3.5+fbm(g*1.7)*1.2));float fi=ns(vec2(q.x*5.+of,f*90.));float ring=.5+.5*sin((gr*9.+kn*7.));c=mix(vec3(.19,.125,.09),vec3(.64,.50,.42),gr*.62+fi*.22+ring*.12);c*=.80+.36*h1(vec2(id,9.));c*=1.-.72*exp(-min(f,1.-f)*34.);c+=vec3(.16,.13,.12)*exp(-pow((f-.10)*16.,2.))*.8;c=mix(c,vec3(.10,.06,.04),kn*.45*ring);}
else if(uK==1){float n=fbm(q*2.4+uSeed);c=mix(vec3(.15,.105,.035),vec3(.29,.215,.07),n);float fl=fbm(vec2(q.x*5.,q.y*1.6+3.)+fbm(q*3.)*1.6);float lo=smoothstep(.05*uZ.y,-.48*uZ.y,q.y);c=mix(c,mix(vec3(.62,.30,.05),vec3(.10,.05,.02),smoothstep(.42,.58,fl)),lo*smoothstep(.36,.62,fl+lo*.45));c*=.92+.12*ns(q*140.);c*=1.-.35*exp(-min(a2.x,a2.y)*26.);c+=vec3(.25,.2,.1)*smoothstep(.02,.0,abs(q.x+uZ.x*.5-.07))*.35;}
else if(uK==3){// dark slate
float n=fbm(q*1.3),f=fbm(q*7.+n*2.),s1=ns(q*vec2(3.,60.)+fbm(q*2.)*9.),s2=ns(vec2(q.x*70.,q.y*4.)+fbm(q*2.+4.)*9.);c=mix(vec3(.030,.034,.050),vec3(.115,.125,.165),n*.7+f*.35);c+=vec3(.30,.33,.42)*(smoothstep(.84,.99,s1)+smoothstep(.86,.99,s2))*smoothstep(.52,.85,f)*.20+vec3(.24,.27,.36)*smoothstep(.60,.86,fbm(q*19.+n*5.))*.22;c+=vec3(.55,.60,.72)*step(.9965,h1(floor(q*150.)))*.35*f;c*=1.35;}
else if(uK==8||uK==9){// old leather with a worn golden edge; 9 is the page inside
float rr=.045;vec2 z=abs(q)-uZ*.5+rr;float d=length(max(z,0.))+min(max(z.x,z.y),0.)-rr;d+=(ns(q*21.+uSeed)-.5)*.010+(ns(q*70.+uSeed)-.5)*.004;al=smoothstep(px+uSoft,-px-uSoft,d);float n=fbm(q*2.3+uSeed),f=fbm(q*9.+uSeed),g=ns(q*vec2(75.,68.)+f*5.);float bs=min(uSoft*14.,1.);f=mix(f,fbm(q*3.+uSeed+2.),bs);g=mix(g,.5,bs);vec3 le=uK==8?mix(vec3(.20,.115,.080),vec3(.42,.285,.215),n*.8+f*.3):mix(vec3(.255,.215,.165),vec3(.50,.445,.355),n*.75+f*.35);le*=.86+.24*g;le=mix(le,vec3(.60,.47,.25),smoothstep(.60,.86,f)*.30);float worn=smoothstep(-.075,-.012,d+(f-.5)*.07);vec3 go=mix(vec3(.42,.27,.10),vec3(.96,.82,.52),smoothstep(.35,.75,ns(q*13.+uSeed*2.)));c=mix(le,go,worn*(1.-bs)*(.46+.40*smoothstep(.15,.85,fbm(q*24.+uSeed))));float l1=smoothstep(.0045,.0015,abs(d+.075)),l2=smoothstep(.0035,.0012,abs(d+.092));vec2 co=abs(q)-uZ*.5+vec2(.105);float cu=smoothstep(.006,.002,abs(length(co)-.036))*step(-.05,min(co.x,co.y));c=mix(c,go*1.05,(l1*.75+l2*.55+cu*.8)*(.45+.55*f)*(1.-min(uSoft*20.,1.)));c*=1.+.10*smoothstep(-.4,.5,q.y/uZ.y);}
else if(uK==10){// four corners of paper that hold a photo
vec2 z=uZ*.5-abs(q);float s=z.x+z.y,k=smoothstep(.135+px,.135-px,s)*step(0.,min(z.x,z.y));al*=k;c=vec3(.93,.885,.79)*(.90+.12*ns(q*60.));c*=1.-.25*smoothstep(.115,.135,s);}
else if(uK==4){// a black card with round corners, a thin film edge
float rr=.05;vec2 z=abs(q)-uZ*.5+rr;float d=length(max(z,0.))+min(max(z.x,z.y),0.)-rr;al=smoothstep(px,-px,d);c=vec3(.018,.019,.021)+vec3(.05)*smoothstep(-.012,-.002,d)*(.4+.6*sat(q.y/uZ.y+.5));vec3 ye=vec3(.95,.80,.18);float yy=abs(q.y)-uZ.y*.5+.022;float bx=0.;for(int i=0;i<3;i++){float cx=(float(i)-1.)*uZ.x*.43;float dx=q.x-cx;float w=i==1?.052:.028;float cell=step(abs(dx),w)*step(abs(yy),.0065)*step(.38,h1(floor(vec2(dx*230.,yy*330.))));bx=max(bx,cell);}c=mix(c,ye,bx*.8);}
else if(uK==5){// charcoal mat, golden edge
float d=max(abs(q.x)-uZ.x*.5,abs(q.y)-uZ.y*.5);float e=smoothstep(-.020,-.016,d);c=vec3(.150,.140,.130)*(.92+.12*ns(q*90.))*(.85+.3*sat(q.y/uZ.y+.5));float gl=.5+.5*sin((q.x+q.y)*7.+uT*.7)*sin((q.x-q.y)*4.+1.3-uT*.4);vec3 go=mix(vec3(.36,.24,.08),vec3(1.,.86,.52),pow(gl,1.6));c=mix(c,go,e);c+=vec3(.5,.42,.25)*smoothstep(.004,.0,abs(d+.021))*.4;}
else if(uK==7){// hand made white paper
float w=(fbm(q*3.+uSeed)-.5)*.055+(ns(q*24.+uSeed)-.5)*.012;al=smoothstep(-px,px*2.,min(a2.x,a2.y)-.022+w);c=uC*(.955+.05*fbm(q*2.)+.025*ns(q*130.));c=mix(c,c*vec3(.72,.84,.90),smoothstep(.030,.0,min(a2.x,a2.y)-.022+w)*.8);c*=1.-.16*smoothstep(.35,.9,length(q/uZ)*1.25);}
else{float n=fbm(q*1.9+uSeed);c=uC*(.86+.20*n);c*=.95+.07*ns(q*150.);c=mix(c,c*vec3(.78,.62,.42),smoothstep(.30,.0,min(a2.x,a2.y))*.42);float sp=exp(-max(q.x+uZ.x*.5,0.)*7.)*step(0.,uSeed)+exp(-max(uZ.x*.5-q.x,0.)*7.)*step(uSeed,0.);c*=1.-.48*sp;}
vec2 L=(vW.xy-uSp.xy)/uSp.z;float li=uK==4||uK==5||uK>7?1.:uK==7?1.02:.24+1.22*exp(-dot(L,L)*1.05);c*=li;if(uK==4||uK==5||uK>=7){o4=vec4(c,al*uA);if(al*uA<.004)discard;return;}c=mix(c,c*c*1.3,.15);o4=vec4(c,al*uA);if(al*uA<.004)discard;}`;
const SCRIPT=LIB+`in vec2 vQ;uniform vec2 uZ;uniform float uA,uBlur;uniform vec3 uC;uniform sampler2D uPh;void main(){vec2 u=vQ/uZ+.5;float a=textureLod(uPh,vec2(u.x,1.-u.y),uBlur).a;a*=smoothstep(0.,.10,u.x)*smoothstep(1.,.90,u.x)*smoothstep(0.,.22,u.y)*smoothstep(1.,.80,u.y);if(a*uA<.004)discard;o4=vec4(uC,a*uA);}`;
const COPY=LIB+`in vec2 vUv;uniform sampler2D uTex;uniform float uA;void main(){o4=vec4(texture(uTex,vUv).rgb,uA);}`;
const LABEL=LIB+`in vec2 vQ;uniform vec2 uZ;uniform float uA;uniform sampler2D uPh;void main(){vec2 u=vQ/uZ+.5;vec4 t=texture(uPh,vec2(u.x,1.-u.y));if(t.a*uA<.004)discard;o4=vec4(t.rgb,t.a*uA);}`;
const QV=`#version 300 es
in vec4 aPos;out vec2 vUv;void main(){vUv=aPos.xy*.5+.5;gl_Position=vec4(aPos.xy,0.,1.);}`;
const hex=h=>[1,3,5].map(i=>parseInt(h.slice(i,i+2),16)/255);
export class Stage{
  constructor(r){this.r=r;const g=this.g=r.g;this.P=new Map();this.ph=new Map();const N=40,M=2,v=[],ix=[];for(let y=0;y<=M;y++)for(let x=0;x<=N;x++)v.push(x/N-.5,y/M-.5,0,1);for(let y=0;y<M;y++)for(let x=0;x<N;x++){const a=y*(N+1)+x,b=a+N+1;ix.push(a,a+1,b,b,a+1,b+1);}
    this.va=g.createVertexArray();g.bindVertexArray(this.va);const b=g.createBuffer();g.bindBuffer(g.ARRAY_BUFFER,b);g.bufferData(g.ARRAY_BUFFER,new Float32Array(v),g.STATIC_DRAW);g.enableVertexAttribArray(0);g.vertexAttribPointer(0,4,g.FLOAT,false,0,0);const e=g.createBuffer();g.bindBuffer(g.ELEMENT_ARRAY_BUFFER,e);g.bufferData(g.ELEMENT_ARRAY_BUFFER,new Uint16Array(ix),g.STATIC_DRAW);g.bindVertexArray(null);this.ni=ix.length;this.an=g.getExtension('EXT_texture_filter_anisotropic');}
  prog(key,vs,fs){let p=this.P.get(key);if(!p){const w=this.r.link(fs,vs);p={w,t:performance.now()};this.P.set(key,p);}if(!p.p){const g=this.g;if(this.r.live&&this.r.par&&!g.getProgramParameter(p.w.id,this.r.par.COMPLETION_STATUS_KHR)){this.r.late=true;return null;}p.p=this.r.wrap('stage:'+key,p.w);}return p.p;}
  /** Photos keep their small copies, so they stay calm when they are far away or out of focus. */
  photo(uri,im){let t=this.ph.get(uri);if(!t&&im){const g=this.g,tex=g.createTexture();g.activeTexture(g.TEXTURE0);g.bindTexture(g.TEXTURE_2D,tex);g.pixelStorei(g.UNPACK_PREMULTIPLY_ALPHA_WEBGL,false);g.texImage2D(g.TEXTURE_2D,0,g.RGBA,g.RGBA,g.UNSIGNED_BYTE,im);g.generateMipmap(g.TEXTURE_2D);for(const[k,v]of[[g.TEXTURE_MIN_FILTER,g.LINEAR_MIPMAP_LINEAR],[g.TEXTURE_MAG_FILTER,g.LINEAR],[g.TEXTURE_WRAP_S,g.CLAMP_TO_EDGE],[g.TEXTURE_WRAP_T,g.CLAMP_TO_EDGE]])g.texParameteri(g.TEXTURE_2D,k,v);if(this.an)g.texParameterf(g.TEXTURE_2D,this.an.TEXTURE_MAX_ANISOTROPY_EXT,8);t={tex,w:im.width,h:im.height};this.ph.set(uri,t);}if(t)t.used=performance.now();return t;}
  /** Lines written by hand, as a picture. Null until the letters are there. */
  script(text){const key='script:'+text;let t=this.ph.get(key);if(t){t.used=performance.now();return t;}const F='74px Dancing, LakkiReddy, cursive';if(Stage.pen!==2&&!document.fonts.check('54px Dancing')){if(!Stage.pen){Stage.pen=1;document.fonts.load('54px Dancing','Aa').catch(()=>{}).then(()=>Stage.pen=2);if(/[\u0C00-\u0C7F]/.test(text))document.fonts.load('54px LakkiReddy','అ').catch(()=>{});}this.r.late=true;return null;}
    const W=1024,H=640,c=new OffscreenCanvas(W,H),x=c.getContext('2d');x.font=F;x.fillStyle='#fff';x.textAlign='center';x.textBaseline='middle';const w=text.split(/\s+/).filter(Boolean),L=[];if(!w.length)w.push(' ');let i=0;while(L.length<6){let l='';while(x.measureText(l+' '+w[i%w.length]).width<W*.86||!l){l+=(l?' ':'')+w[i++%w.length];if(l.length>90)break;}L.push(l);}L.forEach((l,k)=>x.fillText(l,W/2+Math.sin(k*2.3)*26,H*(k+.6)/6.2));this.photo(key,c);return this.ph.get(key);}
  /** Words printed on the book. st: title, small, box. */
  label(text,st){const key='label:'+st+text;let t=this.ph.get(key);if(t){t.used=performance.now();return t;}const te=/[\u0C00-\u0C7F]/.test(text),need=te?'Ramabhadra':'Bangers';if(!document.fonts.check(`90px ${need}`,text)&&!(Stage.wait?.[need]>40)){Stage.wait??={};Stage.wait[need]=(Stage.wait[need]||0)+1;document.fonts.load(`90px ${need}`,text).catch(()=>{});this.r.late=true;return null;}
    const F=(te?92:120)+'px '+need+', Ramabhadra',m=new OffscreenCanvas(4,4).getContext('2d');m.font=F;m.letterSpacing=te?'0px':'5px';const w=Math.ceil(m.measureText(text).width)+90,h=190,c=new OffscreenCanvas(w,h),x=c.getContext('2d');x.font=F;x.letterSpacing=te?'0px':'5px';x.textAlign='center';x.textBaseline='middle';x.lineJoin='round';const y=te?92:102;
    if(st==='box'){x.fillStyle='#F4E8CC';x.strokeStyle='#1C1008';x.lineWidth=9;x.beginPath();x.moveTo(8,14);x.lineTo(w-10,8);x.lineTo(w-6,h-14);x.lineTo(10,h-8);x.closePath();x.fill();x.stroke();x.fillStyle='#1C1008';x.fillText(text,w/2,y);}
    else if(st==='title'){x.strokeStyle='#120A03';x.lineWidth=20;x.strokeText(text,w/2,y);const g=x.createLinearGradient(0,30,0,160);g.addColorStop(0,'#FFE08A');g.addColorStop(.55,'#E8A52C');g.addColorStop(1,'#B96E12');x.fillStyle=g;x.fillText(text,w/2,y);}
    else{x.strokeStyle='#120A03';x.lineWidth=12;x.strokeText(text,w/2,y);x.fillStyle='#F6EEDC';x.fillText(text,w/2,y);}
    this.photo(key,c);return this.ph.get(key);}
  tidy(){const n=performance.now();for(const[k,t]of this.ph)if(n-t.used>20000){this.g.deleteTexture(t.tex);this.ph.delete(k);}}
  /** d is what a template says for this moment; get(uri) the picture. Draws into dst. */
  draw(d,dst,W,H,get,clear){const g=this.g,R=this.r,A=W/H,cam=d.cam,F=V3.norm(V3.sub(cam.a,cam.p)),rl=cam.roll||0;let X=V3.norm(V3.cross(F,[0,1,0])),U=V3.cross(X,F);if(rl){const c=Math.cos(rl),s=Math.sin(rl),x=X.map((v,i)=>v*c+U[i]*s);U=U.map((v,i)=>v*c-X[i]*s);X=x;}
    // a tall picture sees as much of the height as a wide one sees of the width
    const ty=Math.tan(cam.fov*Math.PI/360)*(A<1?Math.min(1.75,1/Math.pow(A,.72)):A<1.5?1.18:1),tx=ty*A,n=.05,f=80,P=new Float32Array([1/tx,0,0,0,0,1/ty,0,0,0,0,-(f+n)/(f-n),-1,0,0,-2*f*n/(f-n),0]),V=new Float32Array([X[0],U[0],-F[0],0,X[1],U[1],-F[1],0,X[2],U[2],-F[2],0,-V3.dot(X,cam.p),-V3.dot(U,cam.p),V3.dot(F,cam.p),1]),VP=mul(P,V),T=d.t,key=hex(d.key||'#FFE9CC'),amb=hex(d.amb||'#5A5148');
    R.into(dst);g.disable(g.BLEND);const bi=d.bg.uri?this.photo(d.bg.uri,get(d.bg.uri)):null,kb=d.bg.uri&&!(d.bg.rm>0)?0:d.bg.k||0,bp=this.prog('bg'+kb,QV,BG.replace('precision highp float;','#define BGK '+kb+'\nprecision highp float;'));if(!bp)return false;
    bp.use();bp.f3('uR3',X);bp.f3('uU3',U);bp.f3('uF3',F);bp.f3('uEye',cam.p);bp.f2('uTan',tx,ty);bp.f3('uC',hex(d.bg.c));bp.f3('uC2',hex(d.bg.c2));bp.f('uT',T);bp.f('uBr',d.bg.br??1);bp.f('uBl',d.bg.bl??0);bp.f('uSa',d.bg.sa??1);bp.f('uHas',bi?1:0);bp.f('uAR',bi?bi.w/bi.h:1);bp.f('uSc',d.bg.sc??1.12);bp.f('uK2',clear?0:1);bp.f('uRm',bi?d.bg.rm||0:0);bp.f('uWash',d.bg.wash||0);bp.f('uGlw',d.bg.glow||0);bp.f('uOp',d.bg.op??1);bp.f('uMo',d.bg.mo??1);bp.f3('uKey',key);bp.f2('uPo',d.bg.x||0,d.bg.y||0);this.g.uniform4f(this.g.getUniformLocation(this.g.getParameter(this.g.CURRENT_PROGRAM),'uGr'),d.bg.con||0,d.bg.temp||0,d.bg.tin||0,0);bp.tex('uBg',(bi||R.targets.get('bgnone')||R.target('bgnone',2,2)).tex,0);R.into(dst);
    if(clear){g.clearColor(0,0,0,0);g.clear(g.COLOR_BUFFER_BIT);g.clearColor(0,0,0,1);}else R.draw();
    const ip=this.prog('item',VS,FS),fp=this.prog('floor',VS,FLOOR),hp=this.prog('halo',VS,HALO),wp=this.prog('flower',VS,FLOWER),ap=this.prog('air',QV,AIR),sp=d.items.some(i=>i.kind==='script')?this.prog('script',VS,SCRIPT):1,pp=d.items.some(i=>i.kind==='paper')?this.prog('paper',VS,PAPER):1,lp=d.items.some(i=>i.kind==='label')?this.prog('label',VS,LABEL):1;if(!pp||!lp||!sp||!ip||!fp||!hp||!wp||!ap)return false;
    g.bindVertexArray(this.va);g.enable(g.BLEND);const go=()=>g.drawElements(g.TRIANGLES,this.ni,g.UNSIGNED_SHORT,0),over=()=>clear?g.blendFuncSeparate(g.SRC_ALPHA,g.ONE_MINUS_SRC_ALPHA,g.ONE,g.ONE_MINUS_SRC_ALPHA):g.blendFunc(g.SRC_ALPHA,g.ONE_MINUS_SRC_ALPHA),set=(q,M,w,h,b=0,wv=0)=>{q.use();q.m4('uVP',VP);q.m4('uM',M);q.f2('uS',w,h);q.f('uBend',b);q.f('uWave',wv);q.f('uT',T);};
    const far=p=>V3.dot(V3.sub(p,cam.p),F),foc=cam.focus??far(d.items.find(i=>i.hero)?.p||[0,0,0]),coc=p=>{const z=Math.max(.15,far(p));return Math.abs(z-foc)/z*(cam.dof??.5)*H/1080*46;};
    const items=[...d.items].sort((a,b)=>(b.zo??0)-(a.zo??0)||far(b.p)-far(a.p));
    const one=(it,my)=>{const M=model(it.p,it.r||[0,0,0],my);if(it.kind==='halo'||it.kind==='moon'){if(my!=null&&!it.refl)return;const m=it.pad??.8,w=it.w+2*m,h=it.h+2*m;g.blendFunc(g.ONE,g.ONE_MINUS_SRC_ALPHA);set(hp,M,w,h);hp.f2('uZ',it.w,it.h);hp.f('uA',(it.a??1)*(my!=null?.35:1));hp.f('uB',it.b||.05);hp.f3('uC',hex(it.c||'#FFC36A'));hp.i('uK',it.k||0);go();return;}
      if(it.kind==='paper'){if(my!=null&&!it.refl)return;over();if(it.sh&&my==null){const s=it.sh;set(ip,model([it.p[0]+(s.x||.05),it.p[1]-(s.y??.06),it.p[2]-.004],it.r||[0,0,0]),it.w+1.4,it.h+1.4);ip.f('uSh',1);ip.f2('uZ',it.w,it.h);ip.f('uB',s.s||.2);ip.f('uA',(s.a??.6)*(it.a??1));go();}set(pp,M,it.w+.01+2*(it.soft||0),it.h+.01+2*(it.soft||0));pp.f2('uZ',it.w,it.h);pp.f('uA',(it.a??1)*(my!=null?(d.floor?.r??.5):1));pp.f('uSoft',it.soft||0);pp.f('uSeed',it.seed??1);pp.f3('uC',hex(it.c||'#D9C7A0'));pp.f3('uSp',d.spot||[0,0,3]);pp.i('uK',it.k||0);go();return;}
      if(it.kind==='label'){if(my!=null||!it.text?.trim())return;const t=this.label(it.text.trim(),it.st||'small');if(!t)return;over();let h=it.h,w=h*t.w/t.h;if(it.w&&w>it.w){h*=it.w/w;w=it.w;}const M2=it.left?mul(M,new Float32Array([1,0,0,0,0,1,0,0,0,0,1,0,w/2,0,0,1])):M;set(lp,M2,w,h);lp.f2('uZ',w,h);lp.f('uA',it.a??1);lp.tex('uPh',t.tex,0);go();return;}
      if(it.kind==='script'){if(my!=null)return;const t=this.script(it.text);if(!t)return;over();set(sp,M,it.w,it.h);sp.f2('uZ',it.w,it.h);sp.f('uA',it.a??1);sp.f('uBlur',Math.max(0,Math.log2(1+coc(it.p)*.5+1024/(H*it.w/(2*ty*Math.max(.3,far(it.p))))-1)));sp.f3('uC',hex(it.c||'#E9DEC9'));sp.tex('uPh',t.tex,0);go();return;}
      if(it.kind==='cloth'){if(my!=null)return;over();set(wp,M,it.w,it.h,0,0);wp.f2('uZ',it.w,it.h);wp.f('uA',it.a??1);wp.f('uBlur',0);wp.f('uSeed',it.at);wp.f3('uC',hex(it.c));wp.i('uK',2);go();return;}
      if(it.kind==='flower'){if(my!=null)return;over();set(wp,M,it.s,it.s,0,0);wp.f2('uZ',it.s,it.s);wp.f('uA',it.a??1);wp.f('uBlur',Math.min(6,coc(it.p)*.10+(it.bl||0)));wp.f('uSeed',it.seed||0);wp.f3('uC',hex(it.c||'#F06C9B'));wp.i('uK',it.leaf?1:0);go();return;}
      const src=it.ph!=null?d.photos[it.ph%d.photos.length]:null,im=src&&this.photo(src.uri,get(src.uri));if(src&&!im)return;const ar=it.ar||(im?im.w/im.h:1),h=it.h,w=h*ar,bd=it.b||0;
      if(it.sh&&my==null){over();const s=it.sh;set(ip,model([it.p[0]+(s.x||.05),it.p[1]-(s.y??.06),it.p[2]-(s.z||.08)],it.r||[0,0,0]),w+2*bd+1.2,h+2*bd+1.2,it.bend||0);ip.f('uSh',1);ip.f2('uZ',w+2*bd,h+2*bd);ip.f('uB',s.s||.16);ip.f('uA',(s.a??.5)*(it.a??1)*(it.rev??1));go();}
      over();const layers=it.th&&my==null&&(it.a??1)>.97?it.glass?4:Math.max(2,Math.round(it.th*70)):1;for(let L=layers-1;L>=0;L--){const back=L>0,z=-L*(it.th||0)/Math.max(1,layers-1),MM=back?mul(M,new Float32Array([1,0,0,0,0,1,0,0,0,0,1,0,0,0,z,1])):M;const cb=coc(it.p)+(it.bl||0),es=it.fr===9?cb*2*ty*Math.max(.2,far(it.p))/H*1.1:0;set(ip,MM,w+2*bd+(it.shp===1?.5:.02+2*es),h+2*bd+(it.shp===1?.5:.02+2*es),it.bend||0,it.wave||0);ip.f('uEs',es);ip.f('uDim',it.dim??1);ip.f('uInk',it.ink||0);ip.f('uSep',it.sep||0);const br=it.bru;g.uniform4f(g.getUniformLocation(g.getParameter(g.CURRENT_PROGRAM),'uBru'),br?br[0]:0,br?br[1]:0,br?br[2]:0,br?1:0);ip.f('uBm',br?br[3]:0);const fa=it.fade?[...hex(it.fade[0]),it.fade[1]]:[0,0,0,0];g.uniform4f(g.getUniformLocation(g.getParameter(g.CURRENT_PROGRAM),'uFad'),...fa);ip.f('uSh',0);ip.f('uN',im?0:1);ip.f2('uZ',w,h);ip.f('uB',bd);ip.i('uFr',back&&it.fr===3?3:it.fr||0);ip.i('uShp',it.shp||0);
        // the photo is cut to the frame: more of the top stays, because faces are there
        if(im){const s=src,z0=s.z||1,pa=im.w/im.h;let cw=1,ch=1;if(pa>ar)cw=ar/pa;else ch=pa/ar;cw/=z0;ch/=z0;const x=(1-cw)*(.5+(s.x||0)*.5),y=(1-ch)*((pa<ar?.30:.5)+(s.y||0)*.5);g.uniform4f(g.getUniformLocation(g.getParameter(g.CURRENT_PROGRAM),'uCrop'),Math.min(1-cw,Math.max(0,x)),Math.min(1-ch,Math.max(0,y)),cw,ch);ip.tex('uPh',im.tex,0);ip.f2('uPx',1/(H/1.2)*(cw/Math.max(.2,w)),1/(H/1.2)*(ch/Math.max(.2,h)));}
        ip.f('uBlur',my!=null?coc(it.p)+5*H/1080:coc(it.p)+(it.bl||0));ip.f('uA',(it.a??1)*(back?it.fr===3?.10:1:1)*(my!=null?(d.floor?.r??.5):1));ip.f('uRev',it.rev??1);ip.f('uGlow',0);ip.f('uMir',my!=null?1:0);ip.f('uFl',my??0);ip.f('uBack',0);ip.f('uSeed',it.seed||(it.ph||0)*3.7+1);ip.f3('uEye',cam.p);ip.f3('uC',hex(it.c||'#FFFFFF'));ip.f3('uKey',key);ip.f3('uAmb',amb);
        if(back&&it.fr!==3){ip.f2('uZ',.0001,.0001);ip.i('uFr',it.fr===2?6:it.fr||1);ip.f('uB',Math.max(w,h));ip.f3('uC',hex(it.side||(it.fr===2?'#8A5A1C':'#CFCBC4')));set(ip,MM,w+2*bd,h+2*bd,it.bend||0,it.wave||0);}go();}};
    const cull=it=>{if(!it.cull)return true;const m=model(it.p,it.r);return V3.dot([m[8],m[9],m[10]],V3.sub(cam.p,it.p))>0;};
    if(d.floor){for(const it of items)if(cull(it))one(it,d.floor.y);if(!clear){g.blendFunc(g.SRC_ALPHA,g.ONE_MINUS_SRC_ALPHA);set(fp,model([0,d.floor.y,-10],[-Math.PI/2,0,0]),60,60);fp.f3('uEye',cam.p);fp.f3('uC',hex(d.floor.c||'#15120E'));fp.f3('uKey',key);fp.f('uA',d.floor.a??1);fp.f('uFl',d.floor.y);fp.i('uK',d.floor.k||0);go();}
      // things that stand on the floor press a shadow into it
      for(const it of items)if(it.stand&&cull(it)){const ar=it.ar||1;over();set(ip,model([it.p[0],d.floor.y+.004,it.p[2]+.02],[-Math.PI/2,0,(it.r?.[1]||0)]),it.h*ar+1.6,1.9);ip.f('uSh',1);ip.f2('uZ',it.h*ar*.96,.06);ip.f('uB',.34);ip.f('uA',.80*(it.a??1));go();}}
    for(const it of items)if(cull(it))one(it,null);
    g.bindVertexArray(null);const a=d.air||{};g.enable(g.BLEND);g.blendFunc(g.ONE,g.ONE_MINUS_SRC_ALPHA);ap.use();ap.f2('uR',W,H);ap.f('uT',T);for(const[k,u]of[['gold','uGold'],['petals','uPet'],['bokeh','uBok'],['smoke','uSmk'],['embers','uEmb'],['rays','uRay'],['flare','uFla']])ap.f(u,a[k]||0);ap.f('uFlash',clear?0:a.flash||0);ap.f('uBeam',clear?0:a.beam||0);ap.f('uLeak',a.leak||0);ap.f('uLs',a.ls||0);ap.f('uLm',a.lm||0);ap.f('uVig',clear?0:a.vig??.5);ap.f('uSz',a.size??1);ap.f('uSp',a.speed??1);ap.f3('uC',hex(a.c||d.key||'#FFC36A'));ap.f3('uPc',hex(a.pc||'#E8476E'));ap.f3('uEye',cam.p);R.draw();g.disable(g.BLEND);return true;}
}

// Automatic colours: looks at the picture first, then puts a cinematic look on top. Also the scopes.
import{GRADES}from'./looks.js';
import{clamp}from'./model.js';
const r2=v=>Math.round(v*100)/100;
const X=(name,adj,lut,luk,lift=[0,0,0],gain=[0,0,0],hal=0)=>({name,adj,lut,luk,wheel:{lift,gam:[0,0,0],gain,all:[0,0,0],hal}});
/** Six automatic models. Every one keeps colour in the picture and detail in the dark parts. */
export const AUTOS=[
  X('Natural',{17:.10,15:.10,8:.12},'',0),
  X('Cinema camera',{17:.16,15:.12,7:.10,6:-.12},'c50',.62,[.0,.01,.03],[.03,.01,-.01],.18),
  X('Movie teal',{17:.24,2:.05,15:.14,7:.16,6:-.10,9:.16},'film',.72,[-.03,.02,.07],[.07,.02,-.05],.12),
  X('Golden film',{17:.24,15:.10,7:.12,6:-.10},'p400',.75,[.02,.01,0],[.07,.03,-.05],.30),
  X('Wedding glow',{17:.14,0:.05,7:.16,6:-.10},'portrait',.70,[.03,.015,.02],[.04,.015,.0],.45),
  X('Rich nature',{17:.26,15:.16,7:.22,6:-.14,42:.04},'v50',.42,[0,.02,.0],[.03,.02,-.02],.10)];
/** What this picture needs: light, contrast, colour cast. pics are small canvases. */
export function balance(pics){const H=new Float64Array(256);let n=0,sat=0,gr=0,gg=0,gb=0,gn=0;for(const p of pics){const d=p.getContext('2d').getImageData(0,0,p.width,p.height).data;for(let i=0;i<d.length;i+=8){const r=d[i],g=d[i+1],b=d[i+2],hi=Math.max(r,g,b),lo=Math.min(r,g,b),s=hi?(hi-lo)/hi:0;H[Math.round(.2126*r+.7152*g+.0722*b)]++;n++;sat+=s;if(s<.25&&hi>60&&hi<240){gr+=r;gg+=g;gb+=b;gn++;}}}
  if(!n)return{};const at=q=>{let s=0;for(let i=0;i<256;i++){s+=H[i];if(s>=n*q)return i/255;}return 1;},mid=at(.5),dark=at(.02),low=at(.15),light=at(.98),span=light-dark;sat/=n;
  const ev=clamp(Math.log2(.45/Math.max(.08,mid))*.5,-.35,.62),m={3:r2(ev/1.1),1:r2(clamp((.80/Math.max(.25,span)-1)*.42,0,.22)),6:light>.95?-.24:-.06,7:r2(clamp((.20-low)*1.5,.04,.30)),42:dark>.16?r2(Math.min(.42,(dark-.12)*2)):0,17:r2(clamp((.42-sat)*.7,0,.28)),14:r2(clamp((.03-dark)*3,0,.09))};
  if(gn>n*.04){const a=(gr+gg+gb)/gn/3;m[4]=r2(clamp(-(gr-gb)/gn/a*.55,-.22,.22));m[5]=r2(clamp((gg-(gr+gb)/2)/gn/a*1.1,-.18,.18));}return m;}
const add=(c,x,k)=>{for(const[i,v]of Object.entries(x.adj))c.adj[i]=clamp((c.adj[i]||0)+v*k,-1,1);const w=c.wheel??={lift:[0,0,0],gam:[0,0,0],gain:[0,0,0],all:[0,0,0],hal:0};w.all??=[0,0,0];for(const n of['lift','gam','gain','all'])w[n]=w[n].map((v,i)=>v+(x.wheel?.[n]?.[i]||0)*k);w.hal=clamp((w.hal||0)+(x.wheel?.hal||0)*k,0,1);};
/** Puts a look on a clip after bringing the picture itself in order. x null takes everything away. */
export function putLook(c,x,m){c.adj=Array.from({length:53},()=>0);c.wheel=null;c.rgb=null;if(!x)c.nl=c.nc=0;c.filter='';c.lut='';c.luk=0;c.grade=x?.name||'';c.gk=1;if(!x)return;for(const[i,v]of Object.entries(m||{}))c.adj[i]=v;add(c,x,1);c.lut=x.lut||'';c.luk=x.luk||0;}
export const lookOf=n=>AUTOS.find(x=>x.name===n)||GRADES.find(x=>x.name===n);
/** How strong the look is, without touching what was set by hand. */
export function strength(c,k){const x=lookOf(c.grade);if(!x)return;add(c,x,k-(c.gk??1));c.gk=k;if(x.lut&&c.lut===x.lut)c.luk=clamp(x.luk*k,0,1);}
export const copyLook=(q,c)=>{q.adj=[...c.adj];q.wheel=structuredClone(c.wheel);for(const k of['filter','fi','grade','gk','lut','luk','nl','nc'])q[k]=c[k];q.rgb=c.rgb?[...c.rgb]:null;};
/** The three colours of the picture from left to right, as colourists read them. */
const s0=typeof document==='undefined'?null:Object.assign(document.createElement('canvas'),{width:160,height:90});let sx=null;
export function scope(cv,from){sx??=s0.getContext('2d',{willReadFrequently:true});sx.drawImage(from,0,0,160,90);const d=sx.getImageData(0,0,160,90).data,g=cv.getContext('2d'),W=cv.width,H=cv.height,im=g.createImageData(W,H),o=im.data,w=Math.floor((W-16)/3);for(let i=3;i<o.length;i+=4)o[i]=255;
  for(let i=0;i<o.length;i+=4){o[i]=17;o[i+1]=18;o[i+2]=21;}for(const q of[0,.25,.5,.75,1]){const y=Math.round(4+(H-9)*q);for(let x=0;x<W;x++){const i=(y*W+x)*4;o[i]=o[i+1]=o[i+2]=42;}}
  const C=[[255,92,92],[86,226,120],[92,150,255]];for(let c=0;c<3;c++)for(let y=0;y<90;y++)for(let x=0;x<160;x++){const v=d[(y*160+x)*4+c],X=c*(w+8)+Math.floor(x/160*w),Y=Math.round(4+(H-9)*(1-v/255));for(let e=0;e<2;e++){const i=(Math.min(H-1,Y+e)*W+X)*4;for(let k=0;k<3;k++)o[i+k]=Math.min(255,o[i+k]+C[c][k]*.16);}}
  g.putImageData(im,0,0);}

// Colour work beyond the basic sliders: tables of colours from other programs, own looks, scenes, matching, scopes.
import*as MB from'../lib/mediabunny.mjs';
import{input}from'./media.js';
import{clamp,newId,dur,srcOf,startOf}from'./model.js';
const r2=v=>Math.round(v*100)/100;
// ---- colour tables (.cube), kept on this computer
const cubes=new Map();let db=null;
const store=()=>db??=new Promise((ok,no)=>{const q=indexedDB.open('procut-colour',1);q.onupgradeneeded=()=>q.result.createObjectStore('cubes',{keyPath:'id'});q.onsuccess=()=>ok(q.result);q.onerror=()=>no(q.error);});
const tx=async(m,f)=>{const d=await store();return new Promise((ok,no)=>{const q=f(d.transaction('cubes',m).objectStore('cubes'));q.onsuccess=()=>ok(q.result);q.onerror=()=>no(q.error);});};
export const cubesReady=typeof indexedDB==='undefined'?Promise.resolve():tx('readonly',s=>s.getAll()).then(l=>l.forEach(c=>cubes.set(c.id,c))).catch(e=>console.warn('tables',e));
export const cubeList=()=>[...cubes.values()],cubeOf=id=>cubes.get(id);
export async function dropCube(id){cubes.delete(id);await tx('readwrite',s=>s.delete(id));}
/** Reads a .cube text. Every size, one or three dimensions, becomes 33 x 33 x 33. */
export function parseCube(text,name='LUT'){let n3=0,n1=0,lo=[0,0,0],hi=[1,1,1];const v=[];for(let l of text.split(/\r?\n/)){l=l.trim();if(!l||l[0]==='#')continue;const p=l.split(/\s+/);if(/^TITLE/i.test(l)){const t=/"([^"]+)"/.exec(l)?.[1];if(t)name=t;}else if(/^LUT_3D_SIZE$/i.test(p[0]))n3=+p[1];else if(/^LUT_1D_SIZE$/i.test(p[0]))n1=+p[1];else if(/^DOMAIN_MIN$/i.test(p[0]))lo=p.slice(1,4).map(Number);else if(/^DOMAIN_MAX$/i.test(p[0]))hi=p.slice(1,4).map(Number);else if(/^[-+.\d]/.test(l)){const q=p.map(Number);if(q.length>=3&&q.slice(0,3).every(Number.isFinite))v.push(q[0],q[1],q[2]);}}
  const N=33,o=new Uint8Array(N*N*N*3),put=(i,c,x)=>o[i*3+c]=Math.round(clamp(x,0,1)*255);
  if(n3>1&&n3<=129&&v.length>=n3**3*3){const at=(r,g,b,c)=>v[(b*n3*n3+g*n3+r)*3+c];for(let b=0;b<N;b++)for(let g=0;g<N;g++)for(let r=0;r<N;r++){const p=[r,g,b].map((x,i)=>clamp((x/(N-1)-lo[i])/((hi[i]-lo[i])||1),0,1)*(n3-1)),f=p.map(x=>Math.min(n3-2,Math.floor(x))),d=p.map((x,i)=>x-f[i]);for(let c=0;c<3;c++){let s=0;for(let k=0;k<8;k++){const a=k&1,e=k>>1&1,h=k>>2;s+=at(f[0]+a,f[1]+e,f[2]+h,c)*(a?d[0]:1-d[0])*(e?d[1]:1-d[1])*(h?d[2]:1-d[2]);}put((b*N+g)*N+r,c,s);}}}
  else if(n1>1&&v.length>=n1*3){const f=(x,c)=>{const p=clamp((x-lo[c])/((hi[c]-lo[c])||1),0,1)*(n1-1),i=Math.min(n1-2,Math.floor(p));return v[i*3+c]*(1-p+i)+v[(i+1)*3+c]*(p-i);};for(let b=0;b<N;b++)for(let g=0;g<N;g++)for(let r=0;r<N;r++)[r,g,b].forEach((x,c)=>put((b*N+g)*N+r,c,f(x/(N-1),c)));}
  else throw new Error('This file has no colour table that can be read. Choose a .cube file.');
  return{id:'c'+newId(),name:String(name).slice(0,60),data:o};}
export async function addCube(text,name){const c=parseCube(text,name);cubes.set(c.id,c);await tx('readwrite',s=>s.put(c));return c;}
/** The colours of a clip as a .cube text. Vignette, grain, sharpness and the like belong to places in the picture and cannot be in a table. */
export async function cubeText(c,name){const{Renderer}=await import('./gl.js'),{shot,project}=await import('./model.js'),N=33,W=N*N,H=N,q=new OffscreenCanvas(W,H),x=q.getContext('2d'),im=x.createImageData(W,H);for(let b=0;b<N;b++)for(let g=0;g<N;g++)for(let r=0;r<N;r++){const i=(g*W+b*N+r)*4;im.data[i]=Math.round(r/32*255);im.data[i+1]=Math.round(g/32*255);im.data[i+2]=Math.round(b/32*255);im.data[i+3]=255;}x.putImageData(im,0,0);
  const s=shot({type:'image',uri:'cube',w:W,h:H,outMs:4000,fit:'fill'});for(const k of['wheel','rgb','lut','luk','cube','cubeK','filter','fi','film'])if(c[k]!==undefined)s[k]=structuredClone(c[k]);s.adj=c.adj.map((v,i)=>[8,9,15,16,42,43].includes(i)?0:v);if(s.wheel)s.wheel.hal=0;if(c.cg)s.cg={...structuredClone(c.cg),det:0};s.pure=true;
  const cv=new OffscreenCanvas(W,H),r=new Renderer(cv,true);r.render({...project('x',W+'x'+H),clips:[s]},1000,()=>({img:q,w:W,h:H,v:1}),{});const out=new OffscreenCanvas(W,H),y=out.getContext('2d');y.drawImage(cv,0,0);const d=y.getImageData(0,0,W,H).data;r.g.getExtension('WEBGL_lose_context')?.loseContext();
  let t=`TITLE "${name.replace(/"/g,'')}"\nLUT_3D_SIZE ${N}\nDOMAIN_MIN 0.0 0.0 0.0\nDOMAIN_MAX 1.0 1.0 1.0\n`;for(let b=0;b<N;b++)for(let g=0;g<N;g++)for(let r=0;r<N;r++){const i=(g*W+b*N+r)*4;t+=[0,1,2].map(k=>(d[i+k]/255).toFixed(6)).join(' ')+'\n';}return t;}
// ---- own looks and favourites
const get=(k,d)=>{try{return JSON.parse(localStorage.getItem(k))??d;}catch{return d;}},set=(k,v)=>{try{localStorage.setItem(k,JSON.stringify(v));}catch{}};
export const favs=()=>get('cgFav',[]),isFav=n=>favs().includes(n),flipFav=n=>{const l=favs();set('cgFav',l.includes(n)?l.filter(x=>x!==n):[...l,n]);};
const KEYS=['adj','wheel','rgb','filter','fi','lut','luk','film','cg','cube','cubeK','grade','gk'];
export const lookData=c=>{const o={};for(const k of KEYS)if(c[k]!==undefined)o[k]=structuredClone(c[k]);return o;};
export const mine=()=>get('cgMine',[]);export const saveMine=(name,c)=>set('cgMine',[...mine().filter(x=>x.name!==name),{name,look:lookData(c)}]),dropMine=n=>set('cgMine',mine().filter(x=>x.name!==n));
export const putData=(c,d)=>{for(const k of KEYS)if(d[k]!==undefined)c[k]=structuredClone(d[k]);else if(k==='wheel'||k==='rgb')c[k]=null;else if(k==='cg'||k==='cube')delete c[k];};
// ---- scenes
/** The moments (ms in the file) where a new scene begins. */
export async function sceneCuts(c,tell,signal){const t=await input(c.uri).getPrimaryVideoTrack(),first=await t.getFirstTimestamp(),sink=new MB.CanvasSink(t,{width:64,height:36,fit:'fill',poolSize:2}),st=Math.max(1/8,(c.outMs-c.inMs)/1000/6000),look=k=>{const d=k.getContext('2d',{willReadFrequently:true}).getImageData(0,0,64,36).data,h=new Float32Array(48),y=new Float32Array(64*36);for(let i=0;i<y.length;i++){const a=d[i*4],b=d[i*4+1],e=d[i*4+2];h[a>>4]++;h[16+(b>>4)]++;h[32+(e>>4)]++;y[i]=(a*.3+b*.59+e*.11)/255;}return{h,y};},far=(a,b)=>{let s=0,m=0;for(let i=0;i<48;i++)s+=Math.abs(a.h[i]-b.h[i]);for(let i=0;i<a.y.length;i++)m+=Math.abs(a.y[i]-b.y[i]);return s/(2*3*2304)*.65+m/2304*.9;};
  const T=[];for(let x=c.inMs/1000;x<c.outMs/1000;x+=st)T.push(first+x);const D=[];let was=null,i=0;for await(const f of sink.canvasesAtTimestamps(T)){if(signal?.aborted)throw new Error('stopped');if(f){const q=look(f.canvas);D.push([i,was?far(was,q):0]);was=q;}i++;if(i%12===0)tell?.(i/T.length*92);}
  const cuts=[];for(let k=1;k<D.length;k++){const v=D[k][1],near=[...D.slice(Math.max(1,k-5),k),...D.slice(k+1,k+6)].map(x=>x[1]).sort((a,b)=>a-b),mid=near[near.length>>1]||0;if(v>.20&&v>mid*3+.05&&v>=(D[k+1]?.[1]??0)&&v>=(D[k-1]?.[1]??0))cuts.push(D[k][0]);}
  // the exact picture between the two samples
  const out=[];for(const k of cuts){const a=T[k-1],b=T[k],L=[];for await(const f of new MB.CanvasSink(t,{width:64,height:36,fit:'fill'}).canvases(a,b+.05))L.push([f.timestamp,look(f.canvas)]);let best=0,at=b;for(let j=1;j<L.length;j++){const v=far(L[j-1][1],L[j][1]);if(v>best){best=v;at=L[j][0];}}const ms=Math.round((at-first)*1000);if(ms-(out.at(-1)??c.inMs)>400&&c.outMs-ms>400)out.push(ms);}
  tell?.(100);return out;}
/** Cuts a clip of the project at these moments. */
export function cutAt(p,kind,c,cuts){const l=p[kind],i=l.indexOf(c),t0=c.startMs||0;if(i<0||!cuts.length)return[c];const E=[c.inMs,...cuts,c.outMs],o=[];for(let k=0;k<E.length-1;k++){const q=k?structuredClone(c):c;o.push(q);}for(let k=0;k<o.length;k++){const q=o[k];if(k){q.id=newId();q.tr='';q.fadeIn=q.vin=0;q.ain=0;}if(k<o.length-1){q.fadeOut=q.vout=0;q.aout=0;}}
  for(let k=0;k<o.length;k++){o[k].inMs=E[k];o[k].outMs=E[k+1];}if(kind==='layers'){let t=t0;for(const q of o){q.startMs=Math.round(t);t+=dur(q);}}l.splice(i,1,...o);return o;}
// ---- one clip looks like another
/** What to add to clip q so that its light and colours come near those of a. A and Q are what balance() read in the two raw pictures. */
export function matchTo(q,a,A,Q){if(!A||!Q)return;const add=(i,v,m=.6)=>q.adj[i]=r2(clamp((q.adj[i]||0)+clamp(v,-m,m),-1,1));add(3,Math.log2(Math.max(.03,A.mid)/Math.max(.03,Q.mid))*.75/1.1);add(4,((A.warm-Q.warm))*.9,.4);add(5,-(A.green-Q.green)*1.1,.3);add(1,(A.span/Math.max(.2,Q.span)-1)*.45,.25);add(2,(A.sat/Math.max(.05,Q.sat)-1)*.35,.3);}
// ---- scopes
const s0=typeof document==='undefined'?null:Object.assign(document.createElement('canvas'),{width:200,height:112});let sx=null;
export const SCOPES=['Parade','Waveform','Vector','Histogram'];
export function drawScope(cv,from,kind){sx??=s0.getContext('2d',{willReadFrequently:true});sx.drawImage(from,0,0,200,112);const d=sx.getImageData(0,0,200,112).data,g=cv.getContext('2d'),W=cv.width,H=cv.height;g.fillStyle='#111113';g.fillRect(0,0,W,H);const line=(a,b,c,e,s='#2B2B2F')=>{g.strokeStyle=s;g.beginPath();g.moveTo(a,b);g.lineTo(c,e);g.stroke();};g.lineWidth=1;g.font='9px Outfit,sans-serif';
  if(kind==='Histogram'){const h=[0,1,2].map(()=>new Float32Array(64)),y=new Float32Array(64);for(let i=0;i<d.length;i+=4){for(let c=0;c<3;c++)h[c][d[i+c]>>2]++;y[Math.min(63,(d[i]*.2126+d[i+1]*.7152+d[i+2]*.0722)/4|0)]++;}let m=1;for(const q of[...h,y])for(let i=1;i<63;i++)m=Math.max(m,q[i]);for(const x of[.25,.5,.75])line(W*x,0,W*x,H);const draw=(q,s)=>{g.fillStyle=s;g.beginPath();g.moveTo(0,H);for(let i=0;i<64;i++)g.lineTo(i/63*W,H-4-Math.min(1,q[i]/m)*(H-10));g.lineTo(W,H);g.fill();};draw(y,'#ffffff30');g.globalCompositeOperation='screen';draw(h[0],'#d03c3cB0');draw(h[1],'#2f9d4fB0');draw(h[2],'#3a66d8B0');g.globalCompositeOperation='source-over';return;}
  const im=g.getImageData(0,0,W,H),o=im.data,dot=(x,y,c,k)=>{if(x<0||y<0||x>=W||y>=H)return;const i=(y*W+x)*4;for(let e=0;e<3;e++)o[i+e]=Math.min(255,o[i+e]+c[e]*k);};
  if(kind==='Vector'){const R=H/2-6,X=W/2,Y=H/2;for(let i=0;i<d.length;i+=4){const r=d[i]/255,q=d[i+1]/255,b=d[i+2]/255,cb=-.1146*r-.3854*q+.5*b,cr=.5*r-.4542*q-.0458*b;const x=Math.round(X+cb*2*R*1.25),y=Math.round(Y-cr*2*R*1.25),c=[90+r*165,90+q*165,90+b*165];dot(x,y,c,.07);dot(x+1,y,c,.03);dot(x,y+1,c,.03);}g.putImageData(im,0,0);g.strokeStyle='#3A3A40';g.beginPath();g.arc(X,Y,R,0,7);g.stroke();line(X-R,Y,X+R,Y);line(X,Y-R,X,Y+R);/* the line on which every skin lies */const a=123*Math.PI/180;line(X,Y,X+Math.cos(a)*R,Y-Math.sin(a)*R,'#C9A58C');g.fillStyle='#9A9AA0';g.fillText('Skin',X+Math.cos(a)*R-24,Y-Math.sin(a)*R+9);for(const[n,r,q,b]of[['R',1,0,0],['Y',1,1,0],['G',0,1,0],['C',0,1,1],['B',0,0,1],['M',1,0,1]]){const cb=-.1146*r-.3854*q+.5*b,cr=.5*r-.4542*q-.0458*b;g.fillText(n,X+cb*2*R*.98-3,Y-cr*2*R*.98+3);}return;}
  const C=[[255,92,92],[86,226,120],[92,150,255]],yy=v=>Math.round(4+(H-9)*(1-v/255));if(kind==='Waveform'){for(let y=0;y<112;y++)for(let x=0;x<200;x++){const i=(y*200+x)*4,v=d[i]*.2126+d[i+1]*.7152+d[i+2]*.0722,X=Math.floor(x/200*W);dot(X,yy(v),[215,215,220],.16);dot(X+1,yy(v),[215,215,220],.16);}}
  else{const w=Math.floor((W-16)/3);for(let c=0;c<3;c++)for(let y=0;y<112;y++)for(let x=0;x<200;x++)dot(c*(w+8)+Math.floor(x/200*w),yy(d[(y*200+x)*4+c]),C[c],.18);}
  g.putImageData(im,0,0);for(const q of[0,.25,.5,.75,1])line(0,Math.round(4+(H-9)*q)+.5,W,Math.round(4+(H-9)*q)+.5,'#ffffff14');}

// Texts: how they are drawn, cut into letters, and moved. Same numbers as the phone app.
import{toAnu}from'./anu.js';
const PI=Math.PI, cl=(x,a,b)=>Math.min(b,Math.max(a,x));
const mc=new OffscreenCanvas(8,8).getContext('2d');
const rgba=(h,a=1)=>{h=h||'#000000';return`rgba(${parseInt(h.slice(1,3),16)},${parseInt(h.slice(3,5),16)},${parseInt(h.slice(5,7),16)},${a})`;};
const seg=new Intl.Segmenter('te',{granularity:'grapheme'});
export const family=o=>o.kind==='emoji'?'"Segoe UI Emoji","Noto Color Emoji",sans-serif':`"${o.font}",${anu.has(o.font)?'"ProLatin",':''}"NotoTelugu","Segoe UI Emoji","Noto Color Emoji",sans-serif`;

/** Fonts with real weights: [lightest, heaviest, the one used when nothing is chosen]. */
export const WG={Cinzel:[400,900,400],CormorantGaramond:[300,700,600],BodoniModa:[400,900,700],Playfair:[400,900,400],Oswald:[200,700,400],Montserrat:[100,900,400],Inter:[100,900,600],DMSans:[100,1000,500],Lato:[300,900,400],Caveat:[400,700,700],Dancing:[400,700,400]};
const own0={PlayfairBlack:900,Anton:700,Bebas:600,ArchivoBlack:900,AbrilFatface:700,Ramabhadra:800,JosefinSans:500};
export const weightOf=o=>o.wt??Math.round((o.weight||WG[o.font]?.[2]||own0[o.font]||400)+(o.bold||0)/.0014);
/** Any boldness for any font: first the real weights of the font, then its letters get a thicker or thinner body. */
export function setWeight(o,w){o.wt=Math.round(w);const g=WG[o.font];if(g){o.weight=Math.round(cl(w,g[0],g[1]));o.bold=+cl((w-o.weight)*.0014,-1,1.8).toFixed(3);}else{delete o.weight;o.bold=+cl((w-(own0[o.font]||400))*.0014,-1,1.8).toFixed(3);}}

/** Gaps between letters and words, in parts of the letter size. */
const space=(c,o,fs)=>{c.letterSpacing=(((o.letterGap||0)+(o.bold>0&&!anu.has(o.font)?o.bold*.035:0))*fs).toFixed(2)+'px';c.wordSpacing=((o.wordGap||0)*fs).toFixed(2)+'px';};
function layout(o,cw){
  const old7=o.kind!=='emoji'&&anu.has(o.font),fs=cw*(o.kind==='emoji'?.20:(o.sub?.055:.085))*o.scale*(old7?1.28:1),pad=fs*(o.boxA>0?.30:.45),font=`${o.weight||WG[o.font]?.[2]||400} ${fs}px ${family(o)}`;space(mc,o,fs);mc.font=font;
  const wd=o.kind==='emoji'?1:o.wide||1,maxW=Math.max(fs,cw*.92*(o.boxW||1)*Math.max(1,o.scale)-pad*2)/wd,lines=[];let at=0;
  const old=legacy.has(o.font),empty=s=>old?!s.replace(/ /g,''):!s.trim(),trimE=s=>old?s.replace(/ +$/,''):s.trimEnd();
  for(const raw of(signs(o,o.text||' ')).split('\n')){let line='',from=at;const words=raw.split(old?/( +)/:/(\s+)/);let p=at;
    for(const w of words){if(!empty(line)&&!empty(w)&&mc.measureText(line+w).width>maxW){lines.push({s:trimE(line),at:from});line='';from=p;}line+=w;p+=w.length;}
    lines.push({s:line,at:from});at+=raw.length+1;}
  const m=mc.measureText('అగ్రిHg'),asc=m.fontBoundingBoxAscent*(old7?.9:1),desc=m.fontBoundingBoxDescent*(old7?.9:1),lh=Math.max(fs*(old7?1:1.25),(asc+desc)*(lines.length>1?.92:1))*(lines.length>1?(o.lineGap||1):1);
  let w=0;for(const l of lines){l.w=mc.measureText(l.s).width*wd;w=Math.max(w,l.w);}
  lines.forEach((l,i)=>{l.x=(w-l.w)*(o.align/2);l.y=i*lh;l.base=l.y+(lh-asc-desc)/2+asc;});
  return{fs,wd,pad,font,lines,w:w,h:lh*lines.length,lh,W:w+pad*2,H:lh*lines.length+pad*1.2};}

/** Paints text lines at (x0,y0): glow, shadow, outline, filling. */
function paint(c,o,L,lines,x0,y0,h){
  space(c,o,L.fs);c.font=L.font;c.textBaseline='alphabetic';c.lineJoin='round';const wd=L.wd,sl=o.slant||0,fat=L.fs*.075*Math.abs(o.bold||0),put=(k,s,x,y,c1=c)=>{if(wd===1&&!sl)return c1[k](s,x,y);c1.save();c1.transform(wd,0,-sl,1,x*(1-wd)+sl*y,0);c1[k](s,x,y);c1.restore();};
  const each=f=>lines.forEach(l=>f(l.s,x0+l.x,y0+l.base)),sw=L.fs*o.stroke*2,sb=sw+(o.bold>0?fat:0);
  if(o.kind==='emoji'){each((s,x,y)=>put('fillText',s,x,y));return;}
  // a blurred copy: the letters are painted far outside and only their shadow falls inside
  const soft=(col,sig,dx,dy)=>{const T=c.getTransform(),k=T.a||1;c.save();c.shadowColor=col;c.shadowBlur=sig*2*k;c.shadowOffsetX=(5000+dx)*k;c.shadowOffsetY=dy*k;c.fillStyle=c.strokeStyle='#000';c.lineWidth=sb;each((s,x,y)=>{if(sb)put('strokeText',s,x-5000,y);put('fillText',s,x-5000,y);});c.restore();};
  if(o.glow){soft(rgba(o.glow),L.fs*.20,0,0);soft(rgba(o.glow),L.fs*.09,0,0);soft(rgba(o.glow,.8),L.fs*.03,0,0);}
  if(o.shadow){const z=o.shadowSize??1;soft('rgba(0,0,0,.72)',L.fs*.045*z,L.fs*.02*z,L.fs*.05*z);if(z>1.2)soft('rgba(0,0,0,.6)',L.fs*.12*z,0,L.fs*.07*z);}
  if(sw){c.lineWidth=sb;c.strokeStyle=o.strokeColor;each((s,x,y)=>put('strokeText',s,x,y));}
  if(o.color2){const g=c.createLinearGradient(0,y0,0,y0+h);g.addColorStop(0,o.color);if(o.color3)g.addColorStop(.5,o.color3);g.addColorStop(1,o.color2);c.fillStyle=g;}else c.fillStyle=o.color;
  if(!o.bold||!fat){each((s,x,y)=>put('fillText',s,x,y));return;}
  // heavier: the letters get an edge of their own colour. Lighter: the same edge is taken away, on a sheet of its own
  if(o.bold>0){c.lineWidth=fat;c.strokeStyle=c.fillStyle;each((s,x,y)=>{put('strokeText',s,x,y);put('fillText',s,x,y);});return;}
  const q=new OffscreenCanvas(c.canvas.width,c.canvas.height),g=q.getContext('2d');g.setTransform(c.getTransform());space(g,o,L.fs);g.font=L.font;g.textBaseline='alphabetic';g.lineJoin='round';g.fillStyle=c.fillStyle;each((s,x,y)=>put('fillText',s,x,y,g));g.globalCompositeOperation='destination-out';g.lineWidth=fat*.62;g.strokeStyle='#000';each((s,x,y)=>put('strokeText',s,x,y,g));c.save();c.resetTransform();c.drawImage(q,0,0);c.restore();}

const photoSize=(o,cw)=>[cw*.5*o.scale,cw*.5*o.scale/o.aspect];
export function boxOf(o,cw){if(o.kind==='photo')return photoSize(o,cw);const L=layout(o,cw);return[L.W,L.H];}
/** The place of the letters themselves inside the box: for the frame around a chosen text. {w,h,x,y}: size and distance of its middle. */
export function inkOf(o,cw){const L=layout(o,cw);space(mc,o,L.fs);mc.font=L.font;let l=1e9,r=-1e9,t=1e9,b=-1e9;for(const q of L.lines){if(!q.s.trim())continue;const m=mc.measureText(q.s),x=L.pad+q.x,y=L.pad*.6+q.base;l=Math.min(l,x-m.actualBoundingBoxLeft*L.wd);r=Math.max(r,x+m.actualBoundingBoxRight*L.wd);t=Math.min(t,y-m.actualBoundingBoxAscent);b=Math.max(b,y+m.actualBoundingBoxDescent);}
  if(r<l||o.boxA>0)return{w:L.W,h:L.H,x:0,y:0};const e=L.fs*.09;l-=e;r+=e;t-=e;b+=e;return{w:r-l,h:b-t,x:(l+r)/2-L.W/2,y:(t+b)/2-L.H/2};}
export const wholeWidth=(o,cw)=>boxOf(o,cw)[0];
/** Fonts without Unicode Telugu (Anu fonts): their signs belong together, so words are never cut into letters. */
export const legacy=new Set(),symbol=new Set();
// signs of old fonts lie at the places of Windows-1252; symbol fonts have them at F000 and up
const W1252=new Map([...new TextDecoder('windows-1252').decode(Uint8Array.from({length:224},(_,i)=>i+32))].map((c,i)=>[c,String.fromCharCode(0xF000+i+32)]));
export const anu=new Set();
const RIGHT=/^(my_)?(aaradhana|amrutha|bapu ?(bold|brush|script)|brahma ?script|chandra ?script|kusuma|maanasa|madhubala|ramana ?(brush|script)|subhadra)/i,TEL=/[\u0C00-\u0C7F]/;
// where a font keeps its 224 signs: old fonts differ, so every sign is looked for at its three possible places
const places=new Map(),probe=new OffscreenCanvas(4,4).getContext('2d');
function placeOf(f){let m=places.get(f);if(m)return m;m=new Map();const sure=document.fonts.check('100px ProProbe','n');if(!sure)document.fonts.load('100px ProProbe','n');probe.font=`100px "${f}",ProProbe`;const has=c=>Math.abs(probe.measureText(c).width-777)>.5;
  for(let i=33;i<256;i++){const w=new TextDecoder('windows-1252').decode(Uint8Array.of(i)),l=[String.fromCharCode(0xF000+i),w,String.fromCharCode(i)];m.set(w,sure?l.find(has)||l[symbol.has(f)?0:1]:l[symbol.has(f)?0:1]);}if(sure)places.set(f,m);return m;}
/** Two signs under one letter would lie on top of each other. As in a book, each is moved to the right until it is free. Spaces of 1 to 80 hundredths are at U+E080. */
const free=new Map(),pc=new OffscreenCanvas(260,240).getContext('2d',{willReadFrequently:true});
function beside(f,m,pre,b,low){const key=[f,pre,b,...low].join('|');let u=free.get(key);if(u!=null)return u;const to=t=>[...t].map(c=>m.get(c)||c).join(''),W=260,H=240;pc.font=`80px "${f}"`;pc.fillStyle='#000';pc.textBaseline='alphabetic';
  const ink=(t,x)=>{pc.clearRect(0,0,W,H);pc.fillText(to(t),x,120);const d=pc.getImageData(0,0,W,H).data,o=new Uint8Array(W*H);for(let i=0;i<o.length;i++)o[i]=d[i*4+3]>90?1:0;return o;},wide=(a,n)=>{const o=new Uint8Array(W*H);for(let y=n;y<H-n;y++)for(let x=n;x<W-n;x++)if(a[y*W+x])for(let k=-n;k<=n;k++){o[y*W+x+k]=1;o[(y+k)*W+x]=1;}return o;};
  let pen=70;const wp=pc.measureText(to(pre)).width,wb=pc.measureText(to(b)).width,taken=new Uint8Array(W*H),add=a=>{for(let i=0;i<a.length;i++)taken[i]|=a[i];};if(pre)add(wide(ink(pre,pen),3));
  // the second half of the special ksha belongs to the signs below as well
  if(b.includes('\u0152')){const i=b.indexOf('\u0152');add(wide(ink('\u0152',pen+wp+pc.measureText(to(b.slice(0,i))).width),3));}
  pen+=wp+wb;u='';for(const v of low){const a=ink(v,pen),pts=[];for(let i=0;i<a.length;i++)if(a[i])pts.push(i);let s=0;for(;s<=64;s+=2)if(!pts.some(i=>i%W+s<W&&taken[i+s]))break;if(s>64)s=0;const n=Math.round(s/80*100);if(n)u+=String.fromCharCode(0xE080+n);u+=v;const moved=new Uint8Array(W*H);for(const i of pts)if(i%W+s<W)moved[i+s]=1;add(wide(moved,3));pen+=s+pc.measureText(to(v)).width;}
  if(free.size>3000)free.clear();free.set(key,u);return u;}
/** The text as this font needs it. Unicode Telugu is changed for Anu fonts; text typed with their own keyboard stays as it is. */
const done=new Map();
export function signs(o,s){return shaped(o.font,s).s;}
function shaped(f,s){if(!anu.has(f)&&!symbol.has(f))return{s,cut:null};const k=f+'\n'+s;let r=done.get(k);if(r)return r;const cut=[],tel=anu.has(f)&&TEL.test(s),m=placeOf(f),t=tel?toAnu(s,RIGHT.test(f),cut,document.fonts.check('100px ProLatin','\uE081')?(p,b,l)=>beside(f,m,p,b,l):null):s;r={s:[...t].map(c=>m.get(c)||c).join(''),cut:tel?new Set(cut):null};if(places.has(f)){if(done.size>800)done.clear();done.set(k,r);}return r;}
const still=[1,1,0,0,0,1,1,0];
const box=(c,o,L)=>{c.fillStyle=rgba(o.boxColor,o.boxA);c.beginPath();c.roundRect(0,0,L.W,L.H,L.fs*.22);c.fill();};

/** How long a text comes or goes, in ms: what the maker chose (ait, aot), or by itself as long as it suits the animation. */
export function animTime(o,out,auto,d=o.endMs-o.startMs){const id=out?o.aout:o.ain,own=auto?0:out?o.aot:o.ait,id0=o.ain>=20?o.ain:o.aout,std=id>=20?Math.min(o.sub?900:id0>=66?2300:1500,d*.42):Math.min(450,d/2);if(!own)return std;const max=d*.94;return out?Math.max(60,Math.min(own,max-(o.ain&&o.ain!==35&&o.ain!==36?Math.min(animTime(o,false,false,d),max*.6):0))):Math.max(60,Math.min(own,max));}
export function pieces(o,cw,im){
  if(o.kind==='photo'){const[w,h]=photoSize(o,cw);return[{w,h,bx:0,by:0,own:()=>still,draw:c=>{const m=Math.min(w,h);c.save();c.beginPath();c.roundRect(0,0,w,h,m*.03);c.clip();c.imageSmoothingQuality='high';c.drawImage(im,0,0,w,h);c.restore();
    if(o.frame){const b=m*.018,g=c.createLinearGradient(0,0,w,h);['#B8802A','#FFE9A8','#D29A3A','#FFF0BE','#A86F1E'].forEach((k,i)=>g.addColorStop([0,.28,.5,.74,1][i],k));c.strokeStyle=g;c.lineWidth=b;c.beginPath();c.roundRect(b/2,b/2,w-b,h-b,m*.03);c.stroke();}}}];}
  const L=layout(o,cw),out=[];
  if(o.kind==='text'&&o.deco>0)out.push(...deco(o,L.W,L.H,cw));
  const premium=o.kind==='text'&&(o.ain>=20||o.aout>=20)&&o.text.trim();
  if(!premium){out.push({w:L.W,h:L.H,bx:0,by:0,blur:L.fs*.5,own:()=>still,draw:c=>{if(o.boxA>0)box(c,o,L);paint(c,o,L,L.lines,L.pad,L.pad*.6,L.h);}});return out;}
  if(o.boxA>0)out.push({w:L.W,h:L.H,bx:0,by:0,own:(ms,d)=>[cl(Math.min(ms/300,(d-ms)/300),0,1),1,0,0,0,1,1,0],draw:c=>box(c,o,L)});
  // words or letters; a Telugu letter keeps all its marks
  const id0=o.ain>=20?o.ain:o.aout;let parts=[];
  const words=()=>{parts=[];L.lines.forEach(l=>{for(const m of l.s.matchAll(legacy.has(o.font)?/[^ ]+/g:/\S+/g))parts.push({l,a:m.index,b:m.index+m[0].length});});};
  const T0=d=>{const w=parts.map(q=>Math.max(2,q.b-q.a)),sum=w.reduce((a,b)=>a+b,0);let t=0;return w.map(x=>{const a=t/sum;t+=x;return[a*.94,t/sum*.94];});};
  // the words light up one after another, as they are sung
  if(id0===35||id0===36){words();const tm=T0(),hi={...o,color:o.hot||'#FFC93C',color2:'',color3:''};space(mc,o,L.fs);mc.font=L.font;parts.forEach(({l,a,b},i)=>{const s=l.s.slice(a,b),x0=mc.measureText(l.s.slice(0,a)).width*L.wd,w=mc.measureText(s).width*L.wd,g={w:w+L.pad*2,h:L.lh+L.pad*1.2,bx:L.pad+l.x+x0+w/2-L.W/2,by:L.pad*.6+l.y+L.lh/2-L.H/2,blur:L.fs*.5},pt=z=>c=>paint(c,z,L,[{s,x:0,base:l.base-l.y}],L.pad,L.pad*.6,L.lh),fd=(ms,d)=>cl(Math.min(ms/220,(d-ms)/220),0,1),[p,q]=tm[i];
      if(id0===35){out.push({...g,draw:pt(o),own:(ms,d)=>[fd(ms,d),1,0,0,0,1,1,0]},{...g,draw:pt(hi),own:(ms,d)=>{const k=cl((ms/d-p)/(q-p),0,1);return[fd(ms,d)*(k>0?1:0),1,0,0,0,Math.max(.001,k<1?(L.pad+k*w)/(w+L.pad*2):1),1,0];}});}
      else{const near=(ms,d)=>{const k=ms/d;return cl(Math.min((k-p)*d/90,(q-k)*d/90+1),0,1);};out.push({...g,draw:pt(o),own:(ms,d)=>[fd(ms,d)*(1-near(ms,d)),1,0,0,0,1,1,0]},{...g,draw:pt(hi),own:(ms,d)=>{const n=near(ms,d);return[fd(ms,d)*n,1+.12*Math.sin(cl((ms/d-p)*d/240,0,1)*PI*.5),0,0,0,1,1,0];}});}});return out;}
  if([28,31,34,38,47,48,49,60,63,67].includes(id0))L.lines.forEach(l=>{if(l.s.trim())parts.push({l,a:0,b:l.s.length});});
  else if(id0===23||id0===30||id0===32||id0===33||id0===39||[41,42,44,52,58,61,62].includes(id0)||legacy.has(o.font)&&!shaped(o.font,o.text).cut)words();
  else if(legacy.has(o.font)){const cut=shaped(o.font,o.text).cut;L.lines.forEach(l=>{let a=0;for(let i=1;i<=l.s.length;i++)if(i===l.s.length||cut.has(l.at+i)){if(l.s.slice(a,i).trim())parts.push({l,a,b:i});a=i;}});if(parts.length>60)words();}
  else{L.lines.forEach(l=>{let join=false;for(const g of seg.segment(l.s)){const e=g.index+g.segment.length,last=parts.at(-1);if(join&&last&&last.l===l)last.b=e;else if(g.segment.trim())parts.push({l,a:g.index,b:e});join=/[\u0C4D\u200D\u094D]$/.test(g.segment);}});if(parts.length>60)words();}
  const n=parts.length;space(mc,o,L.fs);mc.font=L.font;
  parts.forEach(({l,a,b},i)=>{const s=l.s.slice(a,b),x0=mc.measureText(l.s.slice(0,a)).width*L.wd,w=mc.measureText(s).width*L.wd,pw=w+L.pad*2,ph=L.lh+L.pad*1.2,bx=L.pad+l.x+x0+w/2-L.W/2,by=L.pad*.6+l.y+L.lh/2-L.H/2;
    out.push({w:pw,h:ph,bx,by,blur:L.fs*.5,draw:c=>paint(c,o,L,[{s,x:0,base:l.base-l.y}],L.pad,L.pad*.6-l.y*0,L.lh),own:(ms,d)=>{
      const back=!(o.ain>=20&&ms<animTime(o,false,false,d)+1),all=animTime(o,back,false,d),len=id0===20?1:([25,45,46,53,55,56,57,59,64,65].includes(id0)||n===1?all:id0===37||id0===40||id0===66?all*.55:all*.5),step=n===1?0:(all-len)/(n-1);
      if(o.ain>=20&&ms<all+1)return letter(o.ain,cl((ms-step*i)/len,0,1),bx,ph,cw);
      if(o.aout>=20&&ms>d-all)return letter(o.aout,cl((d-ms-step*(n-1-i))/len,0,1),bx,ph,cw);return still;}});});
  return out;}

const bounce=t=>{const n=7.5625,d=2.75;if(t<1/d)return n*t*t;if(t<2/d)return n*(t-=1.5/d)*t+.75;if(t<2.5/d)return n*(t-=2.25/d)*t+.9375;return n*(t-=2.625/d)*t+.984375;};
function letter(id,k,bx,hh,cw){const e=1-(1-k)**3,q=1-e,soon=Math.min(1,k*4);switch(id){
  case 20:return[k>0?1:0,1,0,0,0,1,1,0];case 21:return[soon,1,0,q*hh*.95/cw,0,1,Math.max(.001,e),0];case 22:return[soon,1,0,-(1-bounce(k))*.22,0,1,1,0];
  case 23:return[e,1,0,q*.045,0,1,1,q*.7];case 24:return[e,1+q*.4,0,0,0,1,1,q];case 25:return[e,1+q*.12,bx/cw*q*.75,0,0,1,1,q*.55];
  case 26:{const b=k>=1?1:1+2.7*(k-1)**3+1.7*(k-1)**2;return[soon,Math.max(0,b),0,-Math.sin(k*PI)*.035,0,1,1,0];}
  case 27:return[soon,Math.max(.01,e),0,0,-q*2.4,1,1,0];case 28:return[1,1,0,0,0,Math.max(.001,k*k*(3-2*k)),1,0];case 30:return[Math.min(1,k*3),1+q*1.5,0,0,0,1,1,q*.5];
  // cinema: the whole line comes out of a wide blur while it slowly comes closer
  case 31:return[e,1+q*.55,0,0,0,1,1,q*1.6];case 33:return[e,1,0,q*.030,0,1,1,q*.45];case 34:{const s=k*k*(3-2*k);return[s,1+(1-s)*.10,0,0,0,1,1,(1-s)*.8];}
  case 37:{const s=k*k*(3-2*k);return[s,1,0,0,0,1,1,(1-s)*1.1];}case 38:return[soon,1,0,q*hh*.5/cw,0,1,Math.max(.001,e),0];case 39:return[e,1+q*.22,0,q*.012,0,1,1,q*.9];
  case 40:{const s=k*k*(3-2*k);return[s,1,0,-(1-s)*.018,0,1,1,(1-s)*.35];}
  case 32:return[e,1+q*2.2,bx/cw*q*1.2,0,0,1,1,q*1.3];}
  const s=k*k*(3-2*k),n=1-s,z=1-(1-k)**5,g=bx>=0?1:-1,rd=((Math.sin(bx*12.9898)*43758.5453)%1+1)%1,kr=cl(k*2.2-rd*1.2,0,1),er=1-(1-kr)**3;switch(id){
  case 41:return[e,1,q*.16,0,0,1,1,q*.5];case 42:return[e,1,-q*.16,0,0,1,1,q*.5];case 43:return[soon,1,0,-q*.20,0,1,1,q*.4];case 44:return[e,1,0,q*.16,0,1,1,q*.6];
  case 45:return[e,1,-bx/cw*(1-z),0,0,1,1,q*.35];case 46:return[e,1,bx/cw*(1-z)*1.6,0,0,1,1,q*.6];case 47:return[1,1,0,0,0,1,Math.max(.001,s),0];
  case 48:return[s,.84+.16*s,0,0,0,1,1,n*.5];case 49:return[Math.min(1,k*2.5),1+(1-z)*2.6,0,0,0,1,1,(1-z)*1.2];case 50:return[e,1,0,q*.05,-q*.55,1,1,q*.2];
  case 51:return[soon,1,0,0,Math.exp(-4*k)*Math.cos(k*11)*.7*(1-k),1,1,0];case 52:return[soon,Math.max(.01,1-Math.exp(-6*k)*Math.cos(k*13)*(1-k)),0,0,0,1,1,0];
  case 53:return[k>=1?1:k<.12?0:(Math.sin(k*43+rd*9)*Math.sin(k*71+rd*5)>-.12+.5*(1-k)-.3?1:.12),1,0,0,0,1,1,k<1?.06:0];case 54:return[soon,1,0,Math.sin(k*PI*2)*(1-k)*-.05,0,1,1,0];
  case 55:return[s,1+n*.35,bx/cw*n*.14,-n*.035,0,1,1,n*1.15];case 56:return[er,1,0,0,0,1,1,0];case 57:return[er,1+(1-er)*.12,0,0,0,1,1,(1-er)*1.2];
  case 58:return[e,1,g*(1-z)*.34,0,0,1,1,q*.4];case 59:return[s,1,-bx/cw*n*.38,0,0,1,1,n*.35];
  case 60:{const h=cl(k/.42,0,1),v=1-(1-h)**3,j=k>.42?Math.exp(-(k-.42)*13)*Math.sin((k-.42)*70)*.010:0;return[Math.min(1,h*3),1+(1-v)*1.5,j,j*.6,0,1,1,(1-v)*.4];}
  case 61:return[soon,1,0,-q*hh*.45/cw,0,1,Math.max(.001,e),0];case 62:{const b=1+1.9*(k-1)**3+.9*(k-1)**2;return[e,1,0,(1-b)*.07,0,1,1,q*.25];}
  case 63:return[s,1+n*.28,0,0,0,1,1,n*.7];case 64:return[e,Math.max(.01,z),-bx/cw*(1-z)*.6,Math.sin(k*PI)*g*-.05,(1-z)*g*1.3,1,1,0];
  case 66:return[s,1,0,n*.006,0,1,1,n*.42];case 67:return[s,1+n*.035,0,0,0,1,1,n*1.9];
  case 65:return[er,1,(rd-.5)*(1-er)*.12,(rd*7%1-.5)*(1-er)*.10,(rd-.5)*(1-er)*.9,1,1,(1-er)*.5];}
  return still;}

function poseOf(o,ms){let a=o.alpha,s=1,dx=0,dy=0,r=0;const d=o.endMs-o.startMs,len=animTime(o),len2=animTime(o,true),t=ms/1000*(o.lsp||1),m=o.lam??1;
  const go=(id,k)=>{k=cl(k,0,1);const e=1-(1-k)**3,q=1-e;switch(id){case 1:a*=k;break;case 2:s*=Math.max(0,k>=1?1:1+2.2*(k-1)**3+1.2*(k-1)**2);a*=Math.min(1,k*4);break;case 3:dy+=q*.12;a*=e;break;case 4:dx+=q*.35;a*=e;break;case 5:s*=1+q*1.4;a*=e;break;case 6:dy-=q*.4;a*=Math.min(1,k*3);break;case 7:r-=q*PI;s*=Math.max(.01,e);a*=Math.min(1,k*3);break;}};
  if(o.ain>0&&o.ain<20&&ms<len)go(o.ain,ms/len);if(o.aout>0&&o.aout<20&&ms>d-len2)go(o.aout,(d-ms)/len2);
  switch(o.loop){case 1:s*=1+.06*m*Math.sin(t*PI*2);break;case 2:r+=.09*m*Math.sin(t*PI*1.6);break;case 3:dy+=.012*m*Math.sin(t*PI*1.4);break;case 4:dx+=.006*m*Math.sin(t*40);r+=.02*m*Math.sin(t*33);break;case 5:a*=(t*1.6)%1<.6?1:Math.max(0,1-.85*m);break;
    case 6:{const f=(t*1.1)%1;s*=1+m*(.14*Math.exp(-60*(f-.12)**2)+.09*Math.exp(-60*(f-.34)**2));break;}case 8:s*=1+.10*m*Math.min(1,ms/d*(o.lsp||1));break;}
  return[cl(a,0,1),s,dx,dy,r];}

export function pieceAt(o,p,ms,cw,whole,stay){const d=o.endMs-o.startMs,g=stay?[o.alpha,1,0,0,0]:poseOf(o,ms),l=p.own(stay&&!p.add?d/2:ms,d),a=o.rot+g[4],vx=(p.bx/cw+l[2])*g[1],vy=(p.by/cw+l[3])*g[1];let sh=-9;
  if(o.loop===7&&!p.add)sh=((-.7+2*((ms*(o.lsp||1)/2600)%1))*whole-p.bx)/p.w+.5;
  return[g[0]*l[0],g[1]*l[1],g[2]+vx*Math.cos(a)-vy*Math.sin(a),g[3]+vx*Math.sin(a)+vy*Math.cos(a),g[4]+l[4],l[5],l[6],l[7],sh];}

const rnd=(i,k)=>{const v=Math.sin(i*127.1+k*311.7)*43758.5453;return v-Math.floor(v);};
function dot(c,s,l,st){const g=c.createRadialGradient(s/2,s/2,0,s/2,s/2,s/2);l.forEach((k,i)=>g.addColorStop(st[i],k));c.fillStyle=g;c.fillRect(0,0,s,s);}
function deco(o,w,h,cw){const K=a=>rgba(o.decoColor,a),fade=(ms,d)=>cl(Math.min(ms/500,(d-ms)/400),0,1),out=[];
  if(o.deco===1){const s=Math.max(w,h)*1.5,f=Math.min(1,h*2.4/s);out.push({w:s,h:s,bx:0,by:0,add:true,draw:c=>{c.translate(0,s*.5*(1-f));c.scale(1,f);dot(c,s,[K(.95),K(.42),K(.1),K(0)],[0,.32,.66,1]);},own:(ms,d)=>[fade(ms,d)*(.62+.18*Math.sin(ms/420)),1+.05*Math.sin(ms/600),0,0,0,1,1,0]});}
  if(o.deco===2){const sw=w*1.1,sh=h*.55;for(const[dir,y]of[[1,h*.42],[-1,-h*.42]])out.push({w:sw,h:sh,bx:0,by:y,add:true,draw:c=>{const g=c.createLinearGradient(0,0,sw,0);g.addColorStop(0,K(0));g.addColorStop(.5,'#fff');g.addColorStop(1,K(0));c.fillStyle=g;c.beginPath();c.ellipse(sw/2,sh/2,sw/2,sh*.025,0,0,7);c.fill();c.translate(sw*.3,0);c.scale(.4,1);const q=c.createRadialGradient(sw/2,sh/2,0,sw/2,sh/2,sh/2);q.addColorStop(0,K(.9));q.addColorStop(1,K(0));c.fillStyle=q;c.fillRect(0,0,sw,sh);},own:(ms,d)=>{const p=(ms/2600)%1;return[fade(ms,d)*Math.sin(p*PI),1,dir*(p-.5)*w*1.1/cw,0,0,1,1,0];}});}
  if(o.deco===3||o.deco===4){const star=o.deco===4;for(let i=0;i<(star?16:30);i++){const s=cw*(star?.035+.05*rnd(i,1):.01+.028*rnd(i,1)**2);out.push({w:s,h:s,bx:0,by:0,add:true,draw:c=>{const m=s/2;if(star){c.fillStyle='#fff';c.beginPath();for(let k=0;k<8;k++){const a=k*PI/4,q=k%2?m*.11:m;c.lineTo(m+Math.sin(a)*q,m-Math.cos(a)*q);}c.fill();}dot(c,s,[star?K(.7):'#fff',K(star?.12:.75),K(0)],[0,star?.35:.3,1]);},
    own:(ms,d)=>{const life=1700+1500*rnd(i,2),t=ms/life+rnd(i,3),p=t%1,n=Math.floor(t),x=(rnd(i,4+n)-.5)*w*1.2,y=(rnd(i,40+n)-.5)*h*1.5,rise=star?0:-p*h*.9;return[fade(ms,d)*Math.sin(p*PI)*(.7+.3*Math.sin(ms/90+i)),star?.4+.6*Math.sin(p*PI):1,(x+(star?0:Math.sin(ms/700+i)*h*.15))/cw,(y+rise)/cw,star?p*.8:0,1,1,0];}});}}
  if(o.deco===5)for(let i=0;i<9;i++){const s=h*(1.6+1.2*rnd(i,1));out.push({w:s,h:s,bx:0,by:0,draw:c=>dot(c,s,[K(.5),K(.24),K(.05),K(0)],[0,.35,.7,1]),own:(ms,d)=>{const p=(ms/(4200+1500*rnd(i,2))+i/9)%1;return[fade(ms,d)*Math.sin(p*PI)*.75,.7+p*.8,((i/8-.5)*w*1.05+(p-.5)*h*1.2)/cw,(h*.3-p*h*.75)/cw,p*.8,1,1,0];}});}
  if(o.deco===6){const s=Math.max(w,h*2)*1.35;for(const d0 of[1,-1])out.push({w:s,h:s,bx:0,by:0,add:true,draw:c=>{const m=s/2;c.fillStyle=K(.6);for(let k=0;k<12;k++){const a=k*PI/6+(d0<0?.2:0),b=.05+.06*rnd(k,9);c.beginPath();c.moveTo(m,m);c.lineTo(m+Math.cos(a-b)*m,m+Math.sin(a-b)*m);c.lineTo(m+Math.cos(a+b)*m,m+Math.sin(a+b)*m);c.fill();}c.globalCompositeOperation='destination-in';dot(c,s,['#fff','rgba(255,255,255,.54)','rgba(255,255,255,0)'],[0,.4,1]);},own:(ms,d)=>[fade(ms,d)*.5,1,0,0,d0*ms/7000,1,1,0]});}
  // ---- lights and particles of film titles ----
  const warm=(a,k)=>[`rgba(255,${Math.round(120+90*k)},${Math.round(40+110*k)},${a})`],speck=(s,l,st,x,y,add,own)=>out.push({w:s,h:s,bx:0,by:0,add,draw:c=>dot(c,s,l,st),own:(ms,d)=>{const v=own(ms,d);return[v[0]*fade(ms,d),v[1]??1,(x+(v[2]||0))/cw,(y+(v[3]||0))/cw,0,1,1,0];}});
  const streak=(sw,sh,a,own)=>out.push({w:sw,h:sh,bx:0,by:0,add:true,draw:c=>{const m=sh/2;const g=c.createLinearGradient(0,0,sw,0);g.addColorStop(0,K(0));g.addColorStop(.28,K(a*.35));g.addColorStop(.5,`rgba(255,255,255,${a})`);g.addColorStop(.72,K(a*.35));g.addColorStop(1,K(0));c.fillStyle=g;for(const[t,k]of[[.5,.16],[.22,.35],[.07,1]]){c.globalAlpha=k;c.beginPath();c.ellipse(sw/2,m,sw/2,m*t,0,0,7);c.fill();}c.globalAlpha=1;},own});
  if(o.deco===7){ // a lens flare that wanders along the title
    const px=ms=>Math.sin(ms/2100-1.2)*w*.46,py=ms=>-h*.10+Math.sin(ms/3300)*h*.10,pw=ms=>.80+.20*Math.sin(ms/310)*Math.sin(ms/190);
    streak(Math.max(w*1.7,cw*.7),h*.34,.95,(ms,d)=>[fade(ms,d)*pw(ms),1,px(ms)/cw,py(ms)/cw,0,1,1,0]);
    speck(h*1.5,['#fff',K(.75),K(.16),K(0)],[0,.10,.42,1],0,0,true,ms=>[pw(ms)*.95,1,px(ms),py(ms)]);
    [[-.35,.20,.34],[-.62,.34,.22],[.45,.15,.30],[-1.05,.55,.16],[-1.4,.24,.24]].forEach(([k,z,a])=>speck(h*z*1.6,[K(a*.5),K(a*.65),K(a),K(0)],[0,.72,.90,1],0,0,true,ms=>[pw(ms),1,px(ms)*k,py(ms)*k+h*.08]));}
  if(o.deco===8)for(let i=0;i<54;i++){const z=rnd(i,1)**2.4,s=cw*(.0035+.020*z),x=(rnd(i,2)-.5)*Math.max(w*1.5,cw*.62),y=(rnd(i,3)-.5)*Math.max(h*2.4,cw*.20);speck(s,z>.35?[K(.34),K(.22),K(0)]:['#fff',K(.75),K(0)],[0,z>.35?.55:.34,1],x,y,true,ms=>{const t=ms/1000;return[(.35+.65*Math.sin(t*(.7+rnd(i,4))+i)**2)*(z>.35?.55:.95),1,Math.sin(t*(.25+.3*rnd(i,5))+i)*h*.30+t*h*.05*(rnd(i,6)-.35),Math.cos(t*(.2+.3*rnd(i,7))+i*2)*h*.22-t*h*.03];});}
  if(o.deco===9)for(let i=0;i<60;i++){const s=cw*(.0055+.012*rnd(i,1)**2);speck(s*2.4,['#FFF3D0',warm(.95,rnd(i,9))[0],warm(.28,.2)[0],'rgba(255,60,10,0)'],[0,.16,.45,1],(rnd(i,2)-.5)*w*1.4,h*.9,true,(ms,d)=>{const life=1500+1800*rnd(i,3),t=(ms/life+rnd(i,4))%1;return[Math.min(1,t*6)*(1-t)*(.55+.45*Math.sin(ms/45+i*3)),1-.5*t,Math.sin(t*6+i)*h*.35+(rnd(i,5)-.5)*h*t,-t*h*(1.7+1.5*rnd(i,6))];});}
  if(o.deco===10)for(let i=0;i<18;i++){const s=h*(.25+.70*rnd(i,1)),x=(rnd(i,2)-.5)*Math.max(w*1.5,cw*.7),y=(rnd(i,3)-.5)*h*2.3;out.push({w:s,h:s,bx:0,by:0,add:true,draw:c=>dot(c,s,[K(.09),K(.11),K(.20),K(0)],[0,.74,.90,1]),own:(ms,d)=>{const t=ms/1000;return[fade(ms,d)*(.30+.45*Math.sin(t*(.5+.6*rnd(i,4))+i*2)**2),1+.05*Math.sin(t+i),(x+Math.sin(t*.35+i)*h*.35)/cw,(y-((t*.10*(1+rnd(i,5)))%1.5-.7)*h*.6)/cw,0,1,1,0];}});}
  if(o.deco===11){ // light from behind the letters
    const s=Math.max(w*1.25,h*2.6);out.push({w:s,h:s*.62,bx:0,by:0,add:true,back:1,draw:c=>{c.scale(1,.62);dot(c,s,[K(.78),K(.34),K(.09),K(0)],[0,.26,.60,1]);},own:(ms,d)=>[fade(ms,d)*(.72+.16*Math.sin(ms/900)),1+.03*Math.sin(ms/1300),0,0,0,1,1,0]});
    streak(Math.max(w*1.9,cw*.8),h*.20,.62,(ms,d)=>[fade(ms,d)*(.55+.25*Math.sin(ms/1100)),1,0,h*.42/cw,0,1,1,0]);
    for(let i=0;i<14;i++){const L=s*(.8+.5*rnd(i,2));out.push({w:L,h:L,bx:0,by:0,add:true,draw:c=>{const m=L/2,b=.018+.03*rnd(i,1),g=c.createRadialGradient(m,m,L*.06,m,m,m);g.addColorStop(0,K(.34));g.addColorStop(1,K(0));c.fillStyle=g;c.beginPath();c.moveTo(m,m);c.arc(m,m,m,-b,b);c.fill();},own:(ms,d)=>[fade(ms,d)*(.25+.35*Math.sin(ms/1500+i*2)**2),1,0,0,i*PI/7+.10*Math.sin(ms/4200+i),1,1,0]});}}
  if(o.deco===12)for(let i=0;i<3;i++){const s=Math.max(w,cw*.55)*(1.1+.4*i);out.push({w:s,h:s*.55,bx:0,by:0,add:true,draw:c=>{c.scale(1,.55);dot(c,s,[`rgba(255,${190-40*i},${110-35*i},.55)`,`rgba(255,${110-20*i},${40-10*i},.26)`,'rgba(255,60,20,.07)','rgba(255,40,10,0)'],[0,.30,.64,1]);},own:(ms,d)=>{const t=ms/1000;return[fade(ms,d)*(.45+.35*Math.sin(t*.7+i*2.1)),1,Math.sin(t*.42+i*2.3)*w*.55/cw,(Math.cos(t*.33+i)*h*.45)/cw,Math.sin(t*.2+i)*.5,1,1,0];}});}
  if(o.deco===13)for(let i=0;i<11;i++){const s=h*(.38+.62*rnd(i,1));out.push({w:s,h:s,bx:0,by:0,add:true,draw:c=>{const m=s/2;for(const[a,k]of[[0,1],[PI/2,.72],[PI/4,.32],[-PI/4,.32]]){c.save();c.translate(m,m);c.rotate(a);const g=c.createLinearGradient(-m*k,0,m*k,0);g.addColorStop(0,K(0));g.addColorStop(.5,'#fff');g.addColorStop(1,K(0));c.fillStyle=g;c.beginPath();c.ellipse(0,0,m*k,s*.010,0,0,7);c.fill();c.restore();}c.save();c.translate(m-s*.16,m-s*.16);dot(c,s*.32,['#fff',K(.55),K(0)],[0,.25,1]);c.restore();},own:(ms,d)=>{const life=1500+1300*rnd(i,2),t=ms/life+rnd(i,3),p=t%1,n=Math.floor(t),v=Math.max(0,Math.sin(p*PI*2.2-.3))*(p<.55?1:0);return[fade(ms,d)*v**1.5,.35+.65*v,(rnd(i,4+n)-.5)*w*.94/cw,(rnd(i,40+n)-.5)*h*.62/cw,0,1,1,0];}});}
  if(o.deco===14||o.deco===15){const inn=o.deco===14;for(let i=0;i<70;i++){const s=cw*(.004+.009*rnd(i,1)**2),a=rnd(i,2)*PI*2,R=cw*(.16+.38*rnd(i,3)),x=(rnd(i,4)-.5)*w*.9,y=(rnd(i,5)-.5)*h*.6;speck(s*2,['#fff',K(.85),K(0)],[0,.28,1],0,0,true,(ms,d)=>{if(inn){const k=cl((ms-500*rnd(i,6))/1250,0,1),e=k*k*(3-2*k);return[k<1?Math.min(1,k*3)*(1-k**6):0,1,x+Math.cos(a+(1-e)*1.4)*R*(1-e),y+Math.sin(a+(1-e)*1.4)*R*.6*(1-e)];}const k=cl(ms/(1300+1500*rnd(i,6)),0,1),e=1-(1-k)**3;return[k<1?(1-k)**1.3:0,1-.4*k,x*.5+Math.cos(a)*R*1.35*e,y*.5+Math.sin(a)*R*.8*e+k*k*h*.5];});}
    if(!inn)speck(Math.max(w,h*3)*1.3,['#fff',K(.6),K(.12),K(0)],[0,.16,.5,1],0,0,true,ms=>[Math.exp(-ms/170),1+ms/900]);else speck(Math.max(w,h*3),[K(.75),K(.28),K(0)],[0,.35,1],0,0,true,ms=>[Math.exp(-(((ms-1500)/330)**2))*.9,1]);}
  if(o.deco===16)for(let i=0;i<46;i++){const z=rnd(i,1),s=cw*(.004+.013*z*z);speck(s,[z>.6?'rgba(235,238,242,.55)':'rgba(255,255,255,.9)',z>.6?'rgba(225,230,238,.35)':'rgba(230,236,244,.6)','rgba(220,228,238,0)'],[0,.5,1],(rnd(i,2)-.5)*Math.max(w*1.5,cw*.7),0,true,ms=>{const t=(ms/(3600-1700*z)+rnd(i,3))%1;return[Math.sin(t*PI)*.9,1,Math.sin(ms/900+i*2)*h*.25,(t-.5)*Math.max(h*3,cw*.26)];});}
  return out;}

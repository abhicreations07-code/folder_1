// The project: the same names as the phone app uses.
import D from './data.js';
export const newId=()=>Date.now().toString(36)+Math.floor(Math.random()*46656).toString(36);
export const clamp=(x,a,b)=>Math.min(b,Math.max(a,x));
export const RATIOS={'9:16':9/16,'16:9':16/9,'1:1':1,'4:5':4/5,'3:4':3/4,'4:3':4/3,'2.35:1':2.35};
const zeros=n=>new Array(n).fill(0);
export function shot(m){
  const s={id:newId(),type:'video',name:'',srcMs:0,w:1,h:1,inMs:0,startMs:0,snd:0,nr:0,key:false,keyCol:[0,.8,.2],keySet:[.6,.35,.9],alpha:1,hasAudio:false,mute:false,mx:false,my:false,speed:1,volume:1,
    zoom:1,ox:0,oy:0,ang:0,fi:.85,fxi:.7,aind:.5,aoutd:.5,fit:'fit',filter:'',lut:'',luk:0,tr:'',rot90:0,bg:1,fx:0,ain:0,aout:0,move:0,combo:0,comboI:1,trMs:0,fadeIn:0,fadeOut:0,vin:0,vout:0,fic:0,foc:0,bgCol:[0,0,0],...structuredClone(m)};
  if(s.outMs==null)s.outMs=s.type==='image'?4000:s.srcMs;
  s.adj=Array.from({length:53},(_,i)=>(m.adj&&m.adj[i])||0); return s;}
/** Volume points: [[moment in the source file, level], ...], straight between them. The level is counted times the volume. Kept in source time, so they stay on their word when the sound is cut, moved or made faster. */
export function level(x,src){const l=x.vk;if(!l?.length)return 1;if(src<=l[0][0])return l[0][1];for(let i=1;i<l.length;i++)if(src<l[i][0]){const[a,p]=l[i-1],[b,q]=l[i];return p+(q-p)*(src-a)/Math.max(1,b-a);}return l.at(-1)[1];}
/** Puts a point at this moment; the sound stays as it was until the point is moved. Gives its number. */
export function setPoint(x,src,g){src=Math.round(src);const l=x.vk??=[],j=l.findIndex(q=>Math.abs(q[0]-src)<25);if(j>=0){if(g!=null)l[j][1]=g;return j;}const v=g??level(x,src);let i=l.findIndex(q=>q[0]>src);if(i<0)i=l.length;l.splice(i,0,[src,v]);return i;}
/** The points that can be seen: [number, ms from the beginning of the clip, level]. */
export const pointsOf=x=>(x.vk||[]).map(([s,g],i)=>[i,ltOf(x,s),g]).filter(q=>q[1]>=-1&&q[1]<=dur(x)+1);
export const sound=m=>({id:newId(),name:'Audio',kind:'music',srcMs:0,startMs:0,inMs:0,outMs:m.srcMs,fadeIn:0,fadeOut:0,fic:0,foc:0,snd:0,nr:0,speed:1,volume:1,...structuredClone(m)});
export const over=m=>({id:newId(),kind:'text',text:'',font:'Ramabhadra',uri:'',x:.5,y:.5,scale:1,rot:0,aspect:1,stroke:0,boxA:0,alpha:1,startMs:0,endMs:3000,color:'#FFFFFF',color2:'',strokeColor:'#000000',boxColor:'#000000',glow:'',ain:0,aout:0,loop:0,align:1,deco:0,decoColor:'#FFC247',frame:0,shadow:false,shadowSize:1,lineGap:1,letterGap:0,wordGap:0,wide:1,boxW:1,bold:0,slant:0,sub:false,...structuredClone(m)});
// ---- speed that changes on the way: ramp = [[moment in the file in ms, speed], ...], smooth between the points
export const ramped=c=>!!(c.ramp&&c.ramp.length>1&&c.type!=='image');
/** Speed at a moment of the file. */
export function vAt(c,ms){if(!ramped(c))return c.speed||1;const r=c.ramp;if(ms<=r[0][0])return r[0][1];const z=r.at(-1);if(ms>=z[0])return z[1];let i=1;while(r[i][0]<ms)i++;const[a,u]=r[i-1],[b,v]=r[i],k=b-a<1?1:(ms-a)/(b-a),e=k*k*(3-2*k);return Math.exp(Math.log(u)*(1-e)+Math.log(v)*e);}
/** Is this a video in slow motion whose missing pictures are made? */
export const smooth=c=>c.type==='video'&&c.flow!==false&&(ramped(c)?c.ramp.some(p=>p[1]<.9):(c.speed||1)<.9);
const tabs=new WeakMap();
function tab(c){const key=c.inMs+'|'+c.outMs+'|'+c.ramp.join();let t=tabs.get(c.ramp);if(t&&t.key===key)return t;const L=Math.max(1,c.outMs-c.inMs),N=Math.min(6000,Math.max(80,Math.ceil(L/12))),d=L/N,T=new Float64Array(N+1);for(let i=0;i<N;i++)T[i+1]=T[i]+d/vAt(c,c.inMs+(i+.5)*d);t={key,T,N,d};tabs.set(c.ramp,t);return t;}
/** The moment of the file that is seen lt ms after the start of an item; and back. */
export function srcOf(c,lt){if(c.type==='image')return c.inMs+lt;if(!ramped(c))return c.inMs+lt*(c.speed||1);const{T,N,d}=tab(c);if(lt<=0)return c.inMs+lt*vAt(c,c.inMs);if(lt>=T[N])return c.outMs+(lt-T[N])*vAt(c,c.outMs);let a=0,b=N;while(b-a>1){const m=(a+b)>>1;T[m]<=lt?a=m:b=m;}return c.inMs+(a+(lt-T[a])/(T[b]-T[a]))*d;}
export function ltOf(c,ms){if(!ramped(c))return(ms-c.inMs)/(c.type==='image'?1:c.speed||1);const{T,N,d}=tab(c),x=(ms-c.inMs)/d;if(x<=0)return x*d/vAt(c,c.inMs);if(x>=N)return T[N]+(x-N)*d/vAt(c,c.outMs);const i=Math.floor(x);return T[i]+(T[i+1]-T[i])*(x-i);}
export const dur=s=>s.kind&&s.endMs!=null&&!s.outMs?s.endMs-s.startMs:s.type==='image'?s.outMs-s.inMs:ramped(s)?Math.round(tab(s).T[tab(s).N]):Math.round((s.outMs-s.inMs)/(s.speed||1));
/** Where the last thing on any track ends, a long song under a short film too. */
export const reach=p=>Math.max(total(p),0,...p.layers.map(l=>l.startMs+dur(l)),...p.overs.map(o=>o.endMs),...p.audio.map(a=>a.startMs+dur(a)));
export const total=p=>Math.max(p.clips.reduce((a,c)=>a+dur(c),p.clips.length?p.lead||0:0),p.clips.length?0:Math.max(0,...p.layers.map(l=>l.startMs+dur(l)),...p.overs.map(o=>o.endMs),...p.audio.map(a=>a.startMs+dur(a))));
export const startOf=(p,i)=>{let t=p.lead||0;for(let k=0;k<i;k++)t+=dur(p.clips[k]);return t;};
export function clipAt(p,ms){let t=p.lead||0;for(let i=0;i<p.clips.length;i++){t+=dur(p.clips[i]);if(ms<t)return i;}return p.clips.length-1;}
export function aspect(p){if(RATIOS[p.ratio])return RATIOS[p.ratio];const m=/^(\d+)x(\d+)$/.exec(p.ratio);return m?m[1]/m[2]:16/9;}
export function canvasSize(p,short){const a=aspect(p),e=v=>Math.round(v/2)*2;if(RATIOS[p.ratio]&&a>1.8)return[e(short*16/9),e(short*16/9/a)];return a>=1?[e(short*a),e(short)]:[e(short),e(short/a)];}
export function sizeFrom(p,m){const a=m.w/m.h,r=Object.entries(RATIOS).find(([k,v])=>Math.abs(v/a-1)<.012);p.ratio=r?r[0]:`${(m.w>>1)*2}x${(m.h>>1)*2}`;}
/** A fade: x from 0 to 1. Always a round curve, bent further by c from -1 (late) to 1 (early). */
export const bend=(x,c)=>x<=0?0:x>=1?1:Math.sin(Math.pow(x,Math.pow(3.2,-(c||0)))*Math.PI/2);
/** How much of the picture is seen at lt ms of a clip. */
/** Keyframes: size, place, turn and opacity change between points. c.kf={zoom:[[moment in the source, value],...],...}. */
export const KFK=['zoom','ox','oy','ang','alpha'];
export function kfVal(c,key,src){const l=c.kf?.[key];if(!l?.length)return c[key]??1;if(src<=l[0][0])return l[0][1];for(let i=1;i<l.length;i++)if(src<l[i][0]){const[a,p]=l[i-1],[b,q]=l[i],k=(src-a)/Math.max(1,b-a);return p+(q-p)*k*k*(3-2*k);}return l.at(-1)[1];}
export function kfSet(c,key,src,v){src=Math.round(src);const l=(c.kf??={})[key]??=[],i=l.findIndex(q=>Math.abs(q[0]-src)<25);if(i>=0)l[i][1]=v;else{l.push([src,v]);l.sort((a,b)=>a[0]-b[0]);}}
/** The clip as it is at one moment: keyframes and the steady hand are worked in. */
export function atMoment(c,lt){if(!c.kf&&!c.stab)return c;const s=srcOf(c,lt),o={...c};if(c.kf)for(const k of KFK)if(c.kf[k]?.length)o[k]=kfVal(c,k,s);
  if(c.stab?.on&&c.stab.d?.length){/* the picture that is shown began at the last entry; in slow motion there are pictures between */const S=c.stab,l=S.d;let a=0,b=l.length-1;while(a<b){const m=(a+b+1)>>1;l[m][0]<=s+3?a=m:b=m-1;}const n=l[Math.min(l.length-1,a+1)],k=vAt(c,s)<.95&&n[0]>l[a][0]?Math.max(0,Math.min(1,(s-l[a][0])/(n[0]-l[a][0]))):0,K=S.k??1,q=i=>(l[a][i]+(n[i]-l[a][i])*k)*K;o._st=[q(1),q(2),q(3),1+(S.z||0)*K];}return o;}
export const cropW=c=>c.crop?c.w*(1-c.crop[0]-c.crop[2]):c.w,cropH=c=>c.crop?c.h*(1-c.crop[1]-c.crop[3]):c.h;
export const seen=(c,lt)=>{let k=1;const d=dur(c);if(c.vin>0&&lt<c.vin)k*=bend(lt/c.vin,c.fic);if(c.vout>0&&lt>d-c.vout)k*=bend((d-lt)/c.vout,c.foc);return k;};
/** Length of the transition before clip i. */
export const trLen=(p,i)=>{const c=p.clips[i];if(!i||!c?.tr)return 0;const m=Math.min(c.trMs||0,dur(c)*.9,dur(p.clips[i-1])*.9);return m>20?m:0;};
/** The transition that is seen at t: from clip a to clip b, k from 0 to 1. */
/** How much of a transition lies before the cut: all of it, half, or nothing. */
export const trPre=c=>c?.trAl==='start'?0:c?.trAl==='end'?1:.5;
export function trAt(p,t){if(p.clips.length<2)return null;const i=clipAt(p,t),st=startOf(p,i),one=(b,cut)=>{const L=trLen(p,b);if(!L)return null;const a=cut-L*trPre(p.clips[b]);return t>=a&&t<a+L?{a:b-1,b,cut,k:(t-a)/L}:null;};return one(i,st)||(i+1<p.clips.length?one(i+1,st+dur(p.clips[i])):null);}
/** The moment of its file that a clip shows t ms after its start; before the start and after the end it goes on as far as the file reaches. */
export const srcAt=(c,lt)=>{const v=srcOf(c,lt);return c.type==='image'?v:Math.max(0,Math.min(v,Math.max(c.outMs-40,c.srcMs-60)));};
export const project=(name,ratio='16:9')=>({id:newId(),name,ratio,updated:Date.now(),clips:[],layers:[],audio:[],overs:[],media:[]});
export const mmss=(ms,f)=>{ms=Math.max(0,ms);const s=Math.floor(ms/1000),h=Math.floor(s/3600);return(h?h+':':'')+String(Math.floor(s/60)%60).padStart(2,'0')+':'+String(s%60).padStart(2,'0')+(f?'.'+String(Math.floor(ms%1000/10)).padStart(2,'0'):'');};
export const FILTER=Object.fromEntries(D.filters.map(f=>[f.id,f.v]));

/** Undo, selection and change events. */
// ---- the main row with free places: an empty stretch between two clips is a black piece that nobody sees as a clip
export const gapOf=ms=>shot({type:'image',uri:'a/gap.png',name:'',gap:1,w:32,h:18,fit:'fill',bg:0,inMs:0,outMs:Math.round(ms)});
/** The clips of the main row with their times, without the empty stretches. */
export function lay(p){const l=[];let t=p.lead||0;for(const c of p.clips){const d=dur(c);if(!c.gap)l.push({c,at:t,d});t+=d;}return l;}
/** Where everything lies when M ([{c,at}]) is put down: on a free place exactly there; on another clip it goes in before or after it. */
export function plan(p,M,ptr,over=0){const own=new Set(M.map(m=>m.c)),R=lay(p).filter(q=>!own.has(q.c)),low=Math.min(...M.map(m=>m.at));let N=M.map(m=>({c:m.c,at:Math.max(0,Math.round(m.at-Math.min(0,low))),d:dur(m.c)}));const hit=()=>N.some(n=>R.some(r=>n.at<r.at+r.d-1&&r.at<n.at+n.d-1));
  /* put freely over a neighbour: it goes inside it, and only the covered part of the neighbour is cut off (nothing is lost, its edge can be pulled out again) */
  if(over&&p.free&&N.some(n=>R.some(r=>Math.min(n.at+n.d,r.at+r.d)-Math.max(n.at,r.at)>over))){const o=[...N];let whole=false;for(const r of R){let l=[[r.at,r.at+r.d]];for(const n of N)l=l.flatMap(([a,z])=>n.at>=z||n.at+n.d<=a?[[a,z]]:[[a,n.at],[n.at+n.d,z]].filter(q=>q[1]-q[0]>1));const big=l.filter(q=>q[1]-q[0]>=200);if(!big.length){whole=true;break;}/* a rest that is too short to be seen goes with it */for(const[a,z]of big)o.push({c:r.c,at:a,d:z-a,cut:z-a<r.d-1?[a-r.at,z-r.at,r.d]:null});}
    if(!whole)return o.sort((a,b)=>a.at-b.at);}
  if(hit()&&!R.some(r=>ptr>=r.at&&ptr<r.at+r.d)){/* the mouse is on a free place: moved a little so that it fits in */const a=Math.max(0,...R.filter(r=>r.at+r.d<=ptr).map(r=>r.at+r.d)),z=Math.min(1e12,...R.filter(r=>r.at>ptr).map(r=>r.at)),A=Math.min(...N.map(n=>n.at)),Z=Math.max(...N.map(n=>n.at+n.d));if(Z-A<=z-a+1){const s=Math.max(a,Math.min(z-(Z-A),A))-A;N=N.map(n=>({...n,at:n.at+s}));}}
  if(!p.free){/* the clips hold together: no empty stretches, what is moved goes between the others */const i=R.findIndex(r=>ptr<r.at+r.d/2),o=[...R];o.splice(i<0?o.length:i,0,...N.sort((a,b)=>a.at-b.at));let t=0;return o.map(q=>{const r={c:q.c,at:t,d:q.d};t+=q.d;return r;});}
  if(!hit())return[...R,...N].sort((a,b)=>a.at-b.at);
  const l=p.clips.filter(c=>!own.has(c)),to=R.find(r=>ptr<r.at+r.d/2)?.c;let i=to?l.indexOf(to):l.length;l.splice(i,0,...N.sort((a,b)=>a.at-b.at).map(n=>n.c));let t=own.has(p.clips[0])&&!own.has(l[0])?0:p.lead||0;const o=[];for(const c of l){const d=dur(c);if(!c.gap)o.push({c,at:t,d});t+=d;}return o;}
/** Writes such an arrangement into the project. */
export function settle(p,L){placed=true;if(L.some(q=>q.cut)){const seen=new Set();L=L.map(q=>{if(!q.cut)return q;const[a,z,d]=q.cut,src=q.c,first=!seen.has(src);seen.add(src);const o=first?(src._o={inMs:src.inMs,outMs:src.outMs,s:structuredClone(src)}).s:src._o.s,c=first?src:Object.assign(structuredClone(o),{id:newId(),tr:'',trMs:0});delete c._o;const at=t=>Math.round(o.type==='image'?o.inMs+t:srcOf(o,t));c._x={inMs:a>0?at(a):o.inMs,outMs:z<d?at(z):o.outMs};if(a>0){c.fadeIn=0;c.ain=0;c.vin=0;}if(z<d){c.fadeOut=0;c.aout=0;c.vout=0;}if(first)src._o={s:o};return{...q,c};});for(const q of L){if(q.c._x){Object.assign(q.c,q.c._x);delete q.c._x;q.d=dur(q.c);}delete q.c._o;}}if(!p.free){let t=0;L=L.map(q=>{const d=dur(q.c),r={c:q.c,at:t,d};t+=d;return r;});}const o=[];let t=L.length?Math.max(0,Math.round(L[0].at)):0;p.lead=t<20?0:t;t=p.lead;const was=new Map(p.clips.map((c,i)=>[c,i?p.clips[i-1]:null]));L.forEach(({c,at,d},i)=>{const g=Math.round(at)-t;if(i&&g>=20){o.push(gapOf(g));t+=g;}if(was.has(c)&&was.get(c)!==(o.at(-1)||null))c.tr='';o.push(c);t+=d;});p.clips=o;tidy(p);}
/** Empty stretches: joined, never at the end, without looks and transitions. */
export function tidy(p){if(!p.clips.some(c=>c.gap))return;const o=[];for(const c of p.clips){if(c.gap){const d=dur(c);if(d<20)continue;if(o.at(-1)?.gap){o.at(-1).outMs+=d;continue;}if(!o.length){p.lead=(p.lead||0)+d;continue;}const g=gapOf(d);g.id=c.id;o.push(g);}else{if(o.at(-1)?.gap)c.tr='';o.push(c);}}while(o.at(-1)?.gap)o.pop();p.clips=o;if(!o.length)p.lead=0;}
/** While the clips lie freely, nothing slides together by itself: what is cut, shortened or taken away leaves its place empty, and every other clip stays where it was. */
let placed=false;export const placing=()=>{placed=true;};
export function hold(p,b){if(!p.free||placed||!b?.free||!p.clips.length)return;const old=new Map(),ord=[];for(const q of lay(b)){old.set(q.c.id,q);ord.push(q.c.id);}const L=p.clips.filter(c=>!c.gap),k=L.filter(c=>old.has(c.id)).map(c=>ord.indexOf(c.id));if(k.some((x,i)=>i&&x<k[i-1]))return;
  let t=0;const o=[];for(const c of L){const d=dur(c),q=old.get(c.id);let at=q?q.at:t;/* shortened from its beginning: the end stays */if(q&&c.inMs!==q.c.inMs&&c.outMs===q.c.outMs||q&&c.type==='image'&&c._l)at=q.at+q.d-d;at=Math.max(t,Math.round(at));o.push({c,at,d});t=at+d;}
  const now=lay(p);if(now.length===o.length&&now.every((q,i)=>q.c===o[i].c&&Math.abs(q.at-o[i].at)<20))return;const tr=new Map(p.clips.map(c=>[c,c.tr]));settle(p,o);const l=p.clips;l.forEach((c,i)=>{if(!c.gap&&i&&!l[i-1].gap&&tr.get(c)&&ord.indexOf(c.id)>0)c.tr=c.tr||tr.get(c);});placed=false;}
export class Store extends EventTarget{
  constructor(p){super();this.p=p;this.sel=null;this.many=[];this.undoL=[];this.redoL=[];this.before=null;}
  get item(){if(!this.sel)return null;return this.p[this.sel.kind]?.find(x=>x.id===this.sel.id)||null;}
  select(kind,id){this.many=[];this.sel=id?{kind,id}:null;this.fire('select');}
  /** Several things at once: [{kind,id}]. */
  selectMany(l){if(l.length<2)return this.select(l[0]?.kind,l[0]?.id);this.sel=null;this.many=l;this.fire('select');}
  selectAll(){this.selectMany(['overs','layers','clips','audio'].flatMap(k=>this.p[k].filter(x=>!x.gap).map(x=>({kind:k,id:x.id}))));}
  has(id){return this.sel?.id===id||this.many.some(m=>m.id===id);}
  /** What is chosen now as [{kind,x}]. */
  get chosen(){return(this.many.length?this.many:this.sel?[this.sel]:[]).map(m=>({kind:m.kind,x:this.p[m.kind].find(x=>x.id===m.id)})).filter(m=>m.x);}
  fire(n,d){this.dispatchEvent(new CustomEvent(n,{detail:d}));}
  begin(){if(this.before==null){this.before=JSON.stringify(this.p);placed=false;}}
  commit(){this.mirror?.();const b=this.before;if(this.p.free&&b)hold(this.p,JSON.parse(b));placed=false;tidy(this.p);for(const c of this.p.clips)delete c._l;this.before=null;if(b&&b!==JSON.stringify(this.p)){this.undoL.push(b);if(this.undoL.length>100)this.undoL.shift();this.redoL=[];this.p.updated=Date.now();this.fire('change');}else this.fire('live');}
  edit(f){this.begin();f(this.p);if(this.p.clips[0])this.p.clips[0].tr='';this.commit();}
  live(){this.mirror?.();this.fire('live');}
  back(a,b){if(!a.length)return;b.push(JSON.stringify(this.p));this.p=JSON.parse(a.pop());if(this.sel&&!this.item)this.sel=null;this.many=this.many.filter(m=>this.p[m.kind].some(x=>x.id===m.id));this.fire('change');this.fire('select',{stay:true});}
  undo(){this.back(this.undoL,this.redoL);}
  redo(){this.back(this.redoL,this.undoL);}
}

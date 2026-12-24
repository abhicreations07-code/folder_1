// The project: the same names as the phone app uses.
import D from './data.js';
export const newId=()=>Date.now().toString(36)+Math.floor(Math.random()*46656).toString(36);
export const clamp=(x,a,b)=>Math.min(b,Math.max(a,x));
export const RATIOS={'9:16':9/16,'16:9':16/9,'1:1':1,'4:5':4/5,'3:4':3/4,'4:3':4/3,'2.35:1':2.35};
const zeros=n=>new Array(n).fill(0);
export function shot(m){
  const s={id:newId(),type:'video',name:'',srcMs:0,w:1,h:1,inMs:0,startMs:0,snd:0,nr:0,key:false,keyCol:[0,.8,.2],keySet:[.6,.35,.9],alpha:1,hasAudio:false,mute:false,mx:false,my:false,speed:1,volume:1,
    zoom:1,ox:0,oy:0,ang:0,fi:.85,fxi:.7,aind:.5,aoutd:.5,fit:'fit',filter:'',tr:'',rot90:0,bg:1,fx:0,ain:0,aout:0,move:0,trMs:0,fadeIn:0,fadeOut:0,bgCol:[0,0,0],...structuredClone(m)};
  if(s.outMs==null)s.outMs=s.type==='image'?4000:s.srcMs;
  s.adj=Array.from({length:53},(_,i)=>(m.adj&&m.adj[i])||0); return s;}
export const sound=m=>({id:newId(),name:'Audio',kind:'music',srcMs:0,startMs:0,inMs:0,outMs:m.srcMs,fadeIn:0,fadeOut:0,snd:0,nr:0,speed:1,volume:1,...structuredClone(m)});
export const over=m=>({id:newId(),kind:'text',text:'',font:'Ramabhadra',uri:'',x:.5,y:.5,scale:1,rot:0,aspect:1,stroke:0,boxA:0,alpha:1,startMs:0,endMs:3000,color:'#FFFFFF',color2:'',strokeColor:'#000000',boxColor:'#000000',glow:'',ain:0,aout:0,loop:0,align:1,deco:0,decoColor:'#FFC247',frame:0,shadow:true,shadowSize:1,lineGap:1,letterGap:0,wordGap:0,sub:false,...structuredClone(m)});
export const dur=s=>s.kind&&s.endMs!=null&&!s.outMs?s.endMs-s.startMs:s.type==='image'?s.outMs-s.inMs:Math.round((s.outMs-s.inMs)/(s.speed||1));
export const total=p=>Math.max(p.clips.reduce((a,c)=>a+dur(c),0),p.clips.length?0:Math.max(0,...p.layers.map(l=>l.startMs+dur(l)),...p.overs.map(o=>o.endMs),...p.audio.map(a=>a.startMs+dur(a))));
export const startOf=(p,i)=>{let t=0;for(let k=0;k<i;k++)t+=dur(p.clips[k]);return t;};
export function clipAt(p,ms){let t=0;for(let i=0;i<p.clips.length;i++){t+=dur(p.clips[i]);if(ms<t)return i;}return p.clips.length-1;}
export function aspect(p){if(RATIOS[p.ratio])return RATIOS[p.ratio];const m=/^(\d+)x(\d+)$/.exec(p.ratio);return m?m[1]/m[2]:16/9;}
export function canvasSize(p,short){const a=aspect(p),e=v=>Math.round(v/2)*2;if(RATIOS[p.ratio]&&a>1.8)return[e(short*16/9),e(short*16/9/a)];return a>=1?[e(short*a),e(short)]:[e(short),e(short/a)];}
export function sizeFrom(p,m){const a=m.w/m.h,r=Object.entries(RATIOS).find(([k,v])=>Math.abs(v/a-1)<.012);p.ratio=r?r[0]:`${(m.w>>1)*2}x${(m.h>>1)*2}`;}
export const project=(name,ratio='16:9')=>({id:newId(),name,ratio,updated:Date.now(),clips:[],layers:[],audio:[],overs:[],media:[]});
export const mmss=(ms,f)=>{ms=Math.max(0,ms);const s=Math.floor(ms/1000),h=Math.floor(s/3600);return(h?h+':':'')+String(Math.floor(s/60)%60).padStart(2,'0')+':'+String(s%60).padStart(2,'0')+(f?'.'+String(Math.floor(ms%1000/10)).padStart(2,'0'):'');};
export const FILTER=Object.fromEntries(D.filters.map(f=>[f.id,f.v]));

/** Undo, selection and change events. */
export class Store extends EventTarget{
  constructor(p){super();this.p=p;this.sel=null;this.undoL=[];this.redoL=[];this.before=null;}
  get item(){if(!this.sel)return null;return this.p[this.sel.kind]?.find(x=>x.id===this.sel.id)||null;}
  select(kind,id){this.sel=id?{kind,id}:null;this.fire('select');}
  fire(n,d){this.dispatchEvent(new CustomEvent(n,{detail:d}));}
  begin(){this.before??=JSON.stringify(this.p);}
  commit(){const b=this.before;this.before=null;if(b&&b!==JSON.stringify(this.p)){this.undoL.push(b);if(this.undoL.length>100)this.undoL.shift();this.redoL=[];this.p.updated=Date.now();this.fire('change');}else this.fire('live');}
  edit(f){this.begin();f(this.p);if(this.p.clips[0])this.p.clips[0].tr='';this.commit();}
  live(){this.fire('live');}
  back(a,b){if(!a.length)return;b.push(JSON.stringify(this.p));this.p=JSON.parse(a.pop());if(this.sel&&!this.item)this.sel=null;this.fire('change');this.fire('select');}
  undo(){this.back(this.undoL,this.redoL);}
  redo(){this.back(this.redoL,this.undoL);}
}

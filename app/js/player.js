// Playing on the screen: video elements follow the sound clock; every picture is drawn by gl.js.
import{AC,schedule,limiter,url}from'./media.js';
import{Renderer,loadPhoto,onPhoto}from'./gl.js';
import{dur,startOf,clipAt,total,canvasSize,clamp}from'./model.js';
const images=new Map();
export function image(uri,cb){let i=images.get(uri);if(!i){i={img:null};images.set(uri,i);loadPhoto(uri).then(b=>{i.img=b;i.w=b.width;i.h=b.height;i.v=1;cb&&cb();}).catch(e=>{i.bad=true;console.warn('photo',uri,e);});if(images.size>30){const k=images.keys().next().value;if(k!==uri)images.delete(k);}}return i;}
export class Player extends EventTarget{
  constructor(canvas,store){super();this.s=store;this.canvas=canvas;this.r=new Renderer(canvas,true);this.t=0;this.on=false;this.v=new Map();this.short=720;this.out=limiter(AC);this.vol=AC.createGain();this.vol.connect(this.out);this.dirty=true;onPhoto(()=>this.dirty=true);
    const loop=()=>{requestAnimationFrame(loop);this.tick();};loop();this.fit();this.n=0;}
  fit(){const[w,h]=canvasSize(this.s.p,this.on?Math.min(this.short,this.lim||1e4):this.short);if(this.canvas.width!==w||this.canvas.height!==h){this.canvas.width=w;this.canvas.height=h;}this.dirty=true;}
  el(c){let e=this.v.get(c.id);if(e&&e.uri!==c.uri){this.drop(c.id);e=null;}if(!e){const v=document.createElement('video');v.muted=true;v.preload='auto';v.playsInline=true;v.src=url(c.uri);e={v,uri:c.uri,n:0,want:-1,used:0};const up=()=>{e.n++;this.dirty=true;e.seeking=false;};v.addEventListener('seeked',up);v.addEventListener('loadeddata',up);v.addEventListener('error',()=>{e.bad=true;});
      const f=()=>{e.n++;if(this.v.get(c.id)===e)v.requestVideoFrameCallback(f);};v.requestVideoFrameCallback?.(f);this.v.set(c.id,e);}e.used=performance.now();return e;}
  drop(id){const e=this.v.get(id);if(e){this.v.delete(id);e.v.pause();e.v.removeAttribute('src');e.v.load();}}
  /** The picture of a clip at a moment of its file. */
  get=(c,ms,role)=>{if(c.type==='image')return image(c.uri,()=>this.dirty=true);const e=this.el(c),v=e.v,t=Math.max(0,Math.min(ms,c.srcMs-30))/1000;if(v.readyState<1){return null;}
    if(this.on&&this.started){v.playbackRate=clamp(c.speed||1,.1,16);const gap=v.currentTime-t;if(role==='tail'&&ms>=c.srcMs-61){if(!v.paused)v.pause();}else if(v.paused&&!e.seeking){if(Math.abs(gap)>.04){v.currentTime=t;e.seeking=true;}v.play().catch(()=>{});}
      else if(Math.abs(gap)>.18&&!e.seeking){v.currentTime=t+(gap<0?.06:0);e.seeking=true;}else if(Math.abs(gap)>.035)v.playbackRate=clamp((c.speed||1)*(gap>0?.94:1.06),.1,16);}
    else{if(!v.paused)v.pause();if(Math.abs(v.currentTime-t)>.004){if(!e.seeking){e.seeking=true;e.want=t;v.currentTime=t;}else this.dirty=true;}}
    return v.readyState>=2?{img:v,w:v.videoWidth,h:v.videoHeight,v:this.on?e.n+'p':e.n+'_'+v.currentTime}:null;};
  /** The sound clock; on a computer without a sound device the ordinary clock takes over. */
  now(){if(!this.on||!this.started)return this.t;const a=(AC.currentTime-this.at)*1000-(AC.outputLatency||0)*1000,b=performance.now()-this.p0;if(!this.mute&&b>700&&a<b-450){this.mute=true;console.warn('no sound device, ordinary clock');}return this.from+(this.mute?b:a);}
  /** On a slow computer the picture gets coarser while it plays, not slower. The saved video is not touched. */
  pace(){const n=performance.now();if(!this.f0||n-this.f0>5000){this.f0=n;this.c0=this.frames;return;}if(n-this.f0>1500){const fps=(this.frames-this.c0)/(n-this.f0)*1000;this.f0=n;this.c0=this.frames;if(fps<19&&(this.lim||this.short)>300){this.lim=Math.max(300,Math.round(Math.min(this.lim||1e4,this.short)*.7));this.fit();}}}
  tick(){const T=total(this.s.p);if(this.on&&this.started){this.t=clamp(this.now(),0,T);if(this.t>=T-1){this.pause();this.t=T;this.dispatchEvent(new Event('time'));return;}this.dispatchEvent(new Event('time'));this.pace();}
    if(!this.on&&!this.dirty)return;this.dirty=false;
    try{this.r.render(this.s.p,Math.min(this.t,Math.max(0,T-1)),this.get,{show:this.s.sel?.kind==='overs'&&!this.on?this.s.sel.id:null,playing:this.on});this.frames=(this.frames||0)+1;}catch(e){if(this.last!==String(e)){this.last=String(e);console.error(e);this.dispatchEvent(new CustomEvent('bad',{detail:e}));}}
    if(++this.n%30===0||!this.on)this.near();}
  /** Opens what comes next and closes what is far away. */
  near(){const p=this.s.p,t=this.t;if(this.on){const i=clipAt(p,t),q=p.clips[i+1];if(q&&startOf(p,i+1)-t<2500)this.ready(q);for(const c of p.layers)if(c.startMs>t&&c.startMs-t<2500)this.ready(c);}
    const n=performance.now();for(const[id,e]of this.v)if(n-e.used>6000&&this.v.size>3)this.drop(id);if(this.n%240===0)this.r.tidy();
    const ids=new Set([...p.clips,...p.layers].map(c=>c.id));for(const id of this.v.keys())if(!ids.has(id))this.drop(id);
    // elements that are not shown now must not run on
    if(this.on)for(const[id,e]of this.v)if(n-e.used>200&&!e.v.paused)e.v.pause();}
  ready(c){if(c.type==='image'){image(c.uri);return;}const had=this.v.has(c.id),e=this.el(c);if(!had||(e.v.paused&&e.v.readyState>=1&&!e.seeking&&Math.abs(e.v.currentTime-c.inMs/1000)>.02&&performance.now()-(e.shown||0)>1000)){e.shown=performance.now();e.v.currentTime=c.inMs/1000;}}
  async play(){if(this.on||!total(this.s.p))return;if(this.t>=total(this.s.p)-30)this.t=0;this.on=true;this.started=false;const me=this.run=(this.run||0)+1;this.dispatchEvent(new Event('state'));await Promise.race([AC.resume(),new Promise(r=>setTimeout(r,400))]);
    const from=this.t;try{const q=await schedule(AC,this.vol,this.s.p,from,()=>AC.currentTime+.06);if(me!==this.run||!this.on){q.stop();return;}this.q=q;this.from=from;this.at=q.at;}catch(e){console.error(e);this.from=from;this.at=AC.currentTime;}this.p0=performance.now()+60;this.mute=AC.state!=='running';this.f0=0;this.started=true;this.fit();}
  pause(){if(!this.on)return;if(this.started)this.t=clamp(this.now(),0,total(this.s.p));this.on=this.started=false;this.run++;this.q?.stop();this.q=null;for(const e of this.v.values())e.v.pause();this.fit();this.dirty=true;this.dispatchEvent(new Event('state'));this.dispatchEvent(new Event('time'));}
  toggle(){this.on?this.pause():this.play();}
  seek(t){const was=this.on;if(was)this.pause();this.t=clamp(t,0,total(this.s.p));this.dirty=true;this.dispatchEvent(new Event('time'));if(was)this.play();}
  /** The project changed. */
  changed(){this.fit();if(this.on){clearTimeout(this.c);this.c=setTimeout(()=>{if(this.on){this.pause();this.play();}},120);}else if(this.t>total(this.s.p))this.seek(total(this.s.p));this.dirty=true;}
}

// Playing on the screen: video elements follow the sound clock; every picture is drawn by gl.js.
import{strip,AC,listen,heard,limiter,url,lightOf,lightEvents}from'./media.js';
import{Renderer,loadPhoto,onPhoto}from'./gl.js';
import{trLen,trPre,srcAt,dur,startOf,clipAt,total,reach,canvasSize,clamp,trAt,vAt,smooth}from'./model.js';
const images=new Map();
export function image(uri,cb){let i=images.get(uri);if(!i){i={img:null};images.set(uri,i);loadPhoto(uri).then(b=>{i.img=b;i.w=b.width;i.h=b.height;i.v=1;cb&&cb();}).catch(e=>{i.bad=true;console.warn('photo',uri,e);});if(images.size>30){const k=images.keys().next().value;if(k!==uri)images.delete(k);}}return i;}
export class Player extends EventTarget{
  constructor(canvas,store){super();this.s=store;this.canvas=canvas;this.r=new Renderer(canvas,true,true);this.seekT=0;this.sharp=false;lightEvents.addEventListener('new',()=>this.dirty=true);this.t=0;this.on=false;this.v=new Map();this.short=720;this.out=limiter(AC);this.vol=AC.createGain();this.vol.connect(this.out);this.dirty=true;onPhoto(()=>this.dirty=true);
    const loop=()=>{requestAnimationFrame(loop);this.tick();};loop();this.fit();this.n=0;}
  fit(){const q=!this.on&&this.small&&performance.now()-this.seekT<140?Math.min(this.short,540):!this.on?Math.max(this.short,Math.min(1080,this.view||0)):this.short,/* the same size while the playhead moves: the picture stays clear */[w,h]=canvasSize(this.s.p,this.on?Math.min(this.short,this.lim||1e4):q);/* a new size empties the picture: it is changed only at the moment when it is drawn, never in between */this.want=[w,h];if(!this.had)this.size();this.dirty=true;}
  size(){const[w,h]=this.want||[];if(!w||this.canvas.width===w&&this.canvas.height===h)return;if(this.had)this.r.resize(w,h);else{this.canvas.width=w;this.canvas.height=h;}}
  /** The file that is shown: the light copy when there is one. */
  file(c){return this.sharp||this.short>=1080?c.uri:lightOf(c.uri)||c.uri;}
  el(c,ms){const src=this.file(c);let e=this.v.get(c.id);if(e&&(e.uri!==c.uri||e.src!==src&&!this.on)){this.drop(c.id);e=null;}
    // after a cut the second part goes on in the same player, without a stop
    if(!e&&ms!=null)for(const[id,o]of this.v)if(o.src===src&&!this.vis.has(id)&&o.v.readyState>=2&&Math.abs(o.v.currentTime*1000-ms)<300){this.v.delete(id);this.v.set(c.id,o);e=o;break;}
    if(!e){const v=document.createElement('video');v.muted=true;v.preload='auto';v.playsInline=true;v.src=url(src);e={v,uri:c.uri,src,n:0,used:0,rid:'r'+(this.rn=(this.rn||0)+1)};const up=()=>{if(e.seeking&&e.t0)e.sk=(e.sk??performance.now()-e.t0)*.6+(performance.now()-e.t0)*.4;e.n++;e.seeking=false;e.has=v.currentTime;this.dirty=true;if(!this.hand)this.last0=0;};v.addEventListener('seeked',up);v.addEventListener('loadeddata',up);v.addEventListener('error',()=>{if(!e.dead){e.bad=true;console.warn('video',src,v.error?.message);}});
      const f=(_,q)=>{e.n++;{const m=q?.mediaTime,d=m-e.m;if(d>.004&&d<.12)e.fd=e.fd?Math.min(e.fd*1.02,d):d;e.m=m;}if(!e.dead)v.requestVideoFrameCallback(f);};v.requestVideoFrameCallback?.(f);this.v.set(c.id,e);}e.used=performance.now();return e;}
  drop(id){const e=this.v.get(id);if(e){e.dead=true;this.v.delete(id);e.v.pause();e.v.removeAttribute('src');e.v.load();}}
  go(e,t){e.seeking=true;e.t0=performance.now();e.v.currentTime=t;}
  /** When the playhead rests, the picture is taken from the original file, in full size. */
  rest(c,ms){const id=c.id+'#';let e=this.fine?.get(id);this.fine??=new Map();if(!e||e.uri!==c.uri){e&&this.shut(e);const v=document.createElement('video');v.muted=true;v.preload='auto';v.src=url(c.uri);e={v,uri:c.uri,n:0};const up=()=>{e.n++;e.seeking=false;this.dirty=true;};v.addEventListener('seeked',up);v.addEventListener('loadeddata',up);v.addEventListener('error',()=>e.bad=true);this.fine.set(id,e);}
    e.used=performance.now();const v=e.v,t=Math.max(0,Math.min(ms,c.srcMs-30))/1000;if(e.bad||v.readyState<1)return null;if(Math.abs(v.currentTime-t)>.004){if(!e.seeking){e.seeking=true;v.currentTime=t;}return null;}return e.seeking||v.readyState<2?null:{img:v,w:v.videoWidth,h:v.videoHeight,v:'f'+e.n+'_'+v.currentTime};}
  shut(e){e.v.removeAttribute('src');e.v.load();}
  /** The picture of a clip at a moment of its file. */
  get=(c,ms,role)=>{const now=performance.now();
    /* the hand runs over the clips: a video is opened only when the hand stays on it, until then its small picture from the timeline is shown at once */
    if(!this.on&&c.type==='video'){if(this.over!==c.id&&role!=='tail'){this.over=c.id;this.overT=now;this.fresh=c.id;}const e=this.v.get(c.id);if(this.hand&&!e&&now-this.overT<110){/* a slow graphics card keeps the last picture, the playhead comes first */const q=(this.gpu||0)<4&&this.quick(c,ms);this.miss=true;return q||null;}
      const r=this.pic(c,ms,role),e2=this.v.get(c.id),far=Math.abs((e2?.has??-9)-ms/1000)>.4;
      /* one kind of picture as long as the hand moves. The clear one stays until the next clear one is there; changing to the small one and back would blink. The small one is only for a clip that was just reached, and for a computer that needs very long for every place */
      if(this.fresh===c.id&&e2&&!e2.seeking&&!far)this.fresh=null;
      if(!this.hand&&!e2?.seeking)this.slowV=null;else if(this.hand&&(e2?.sk||0)>420)this.slowV=c.id;
      if(e2?.bad)return r;if(e2?.seeking||!r)this.miss=true;
      if(far&&(this.fresh===c.id||this.slowV===c.id)){const q=this.quick(c,ms);if(q)return q;if(this.fresh===c.id)return this.had?null:r;}
      if(r)return r;const T=this.r.tex.get(c.id);return e2&&this.fresh!==c.id&&T?.ok?{img:null,w:T.w,h:T.h,v:T.v}:this.quick(c,ms);}
    const r=this.pic(c,ms,role);if(!r&&!this.v.get(c.id)?.bad)this.miss=true;return r;};
  /** The nearest small picture of a video, from the row in the timeline. */
  quick(c,ms){const s=strip(c.uri,c.type,c.srcMs),n=s.pics.length;if(!n||!s.w)return null;let i=clamp(Math.floor(ms/s.step),0,n-1);while(i>0&&!s.pics[i])i--;const q=s.pics[i];if(!q)return null;/* as a ready bitmap: handing a canvas to the graphics card each time would hold up the hand */const M=this.bits??=new Map(),k=c.uri+i;let b=M.get(k);if(!b){b={};M.set(k,b);createImageBitmap(q).then(x=>{b.x=x;this.dirty=true;}).catch(()=>{});if(M.size>240){const o=M.keys().next().value;M.get(o).x?.close?.();M.delete(o);}}const n1=performance.now();if(this.lq&&this.lq.u===c.uri&&n1-this.lqT<70)return this.lq;if(!b.x)return this.lq?.u===c.uri?this.lq:null;this.lqT=n1;return this.lq={img:b.x,w:q.width,h:q.height,v:'q'+k,u:c.uri};}
  pic=(c,ms,role)=>{if(c.type==='image')return image(c.uri,()=>this.dirty=true);const e=this.el(c,ms),v=e.v,t=Math.max(0,Math.min(ms,c.srcMs-30))/1000;if(v.readyState<1)return null;
    if(this.on&&this.started){const slow=smooth(c)&&vAt(c,ms)<.9,/* a slow video runs a little ahead, so that the next picture is there before it is needed */lead=slow?this.lead(e):0,gap=v.currentTime-t-lead;if(role==='tail'&&ms>=c.srcMs-61){if(!v.paused)v.pause();}else if(role==='head'&&ms<=1){if(!v.paused)v.pause();if(gap>.04&&!e.seeking)this.go(e,0);}else if(v.paused&&!e.seeking&&!v.ended){/* it landed a little ahead on purpose: it waits there until the moment has come */if(!slow&&e.wait&&gap>.02&&gap<2.5)return this.stay(e,v);e.wait=false;if(slow?Math.abs(gap+lead)>.2:gap>.04||gap<-1)this.jump(e,t,c,ms);else{v.playbackRate=clamp(vAt(c,ms),.1,16);v.play().catch(()=>{});}}
      /* behind: it runs a little faster until it is there again. Jumping takes longer than what is missing, so it would be behind again at once, and jump again: the picture would stand still over and over */else if(e.seeking);else if(slow?Math.abs(gap)>.25:gap>.6||gap<-1.6&&performance.now()-(e.jT||0)>2500)slow?this.go(e,t+(gap<0?.08:0)):this.jump(e,t,c,ms);else if(slow){const q=clamp(vAt(c,ms)-gap*6,.1,3);if(Math.abs(q-v.playbackRate)>.03)v.playbackRate=Math.round(q*50)/50;}else{const a=Math.abs(gap),q=clamp(vAt(c,ms)*(a<.035?1:gap>0?(a>.2?.7:.94):a>.6?1.6:a>.2?1.3:1.06),.1,16);if(Math.abs(q-v.playbackRate)>.005)v.playbackRate=q;}}
    else{if(!v.paused)v.pause();if(Math.abs(v.currentTime-t)>.004){if(!e.seeking||performance.now()-e.t0>7000)this.go(e,t);else{this.wait??=setTimeout(()=>{this.wait=null;this.dirty=true;},120);}}
      if(e.src!==c.uri&&!e.seeking&&!this.hand&&performance.now()-this.seekT>130){const f=this.rest(c,ms);if(f)return f;}}
    if(this.on&&v.readyState>=2&&e.m!=null&&!e.seeking&&!v.paused&&vAt(c,ms)<.9&&smooth(c))return{img:v,w:v.videoWidth,h:v.videoHeight,v:'s'+e.m,m:e.m,at:t,rid:e.rid};
    return v.readyState>=2?{img:v,w:v.videoWidth,h:v.videoHeight,v:this.on?e.n+'p':e.n+'_'+v.currentTime}:null;};
  /** Jumps while the film runs: as far ahead as a jump takes here, and waits there. */
  jump(e,t,c,ms){const n=performance.now(),far=clamp((e.sk||160)/1000*1.25+.05,.12,1.6)*clamp(vAt(c,ms),.1,16);e.jT=n;e.wait=true;if(!e.v.paused)e.v.pause();this.go(e,Math.min(t+far,Math.max(0,c.srcMs-40)/1000));}
  /** The picture that is shown until then: the last one. */
  stay(e,v){return v.readyState>=2?{img:v,w:v.videoWidth,h:v.videoHeight,v:e.n+'p'}:null;}
  lead(e){return clamp((e.fd||.034)*1.7,.03,.1);}
  /** When the video after the next cut is first needed (a transition needs it earlier), and where its player waits: a player that has just been started shows nothing new for a moment, so it starts early, a little before its place. */
  next(p,i){const q=p.clips[i+1],c=p.clips[i];if(!q||q.type!=='video')return null;const pr=trLen(p,i+1)*trPre(q),ms=srcAt(q,-pr),sp=clamp(vAt(q,ms),.1,8),pre=Math.min(ms/1000,.3*sp,1);return{q,at:startOf(p,i+1)-pr,sp,pre,pos:ms/1000-pre,same:q.uri===c.uri&&!q.tr&&Math.abs(q.inMs-c.outMs)<60};}
  early(){const p=this.s.p,t=this.t;if(t<(p.lead||0))return;const N=this.next(p,clipAt(p,t));if(!N)return;const{q,sp,pre}=N,left=N.at-t,e=this.v.get(q.id);if(!e||left<0)return;if(N.same){if(left<700)this.drop(q.id);return;}if(e.v.readyState<3||e.seeking)return;
    const slow=smooth(q)&&sp<.9;if(left>(pre+(slow?this.lead(e):0))/sp*1000+(pre<.29*sp?slow?120:60:0))return;e.used=performance.now();if(e.v.paused&&Math.abs(e.v.currentTime-N.pos)<.06){if(slow&&e.m!=null)this.r.keep(e.rid,this.shot(e));e.v.playbackRate=clamp(sp,.1,16);e.v.play().catch(()=>{});}else if(slow&&e.m!=null)this.r.keep(e.rid,this.shot(e));}
  shot(e){return{img:e.v,w:e.v.videoWidth,h:e.v.videoHeight,v:'s'+e.m,m:e.m};}
  /** Which clips are seen now. */
  see(p,t){const s=new Set(),i=p.clips.length?clipAt(p,t):-1;if(i>=0){const c=p.clips[i];s.add(c.id);const x=trAt(p,t);if(x){s.add(p.clips[x.a].id);s.add(p.clips[x.b].id);}}for(const c of p.layers)if(t>=c.startMs&&t<c.startMs+dur(c))s.add(c.id);return s;}
  vis=new Set();
  /** The sound clock; on a computer without a sound device the ordinary clock takes over. */
  now(){if(!this.on||!this.started)return this.t;const a=(AC.currentTime-this.at)*1000-(AC.outputLatency||0)*1000,b=performance.now()-this.p0;if(!this.mute&&b>700&&a<b-450){this.mute=true;console.warn('no sound device, ordinary clock');}return this.from+(this.mute?b:a);}
  /** On a slow computer the picture gets coarser while it plays, not slower. The saved video is not touched. */
  pace(){const n=performance.now();if(!this.f0||n-this.f0>4000){this.f0=n;this.c0=this.frames;return;}if(n-this.f0>900){const fps=(this.frames-this.c0)/(n-this.f0)*1000;this.f0=n;this.c0=this.frames;if(fps<22&&(this.lim||this.short)>300){this.lim=Math.max(300,Math.round(Math.min(this.lim||1e4,this.short)*.7));this.fit();}}}
  tick(){const T=this.on?this.end:total(this.s.p);if(this.on&&this.started){this.t=clamp(this.now(),0,T);if(this.t>=T-1){this.pause();this.t=T;this.dispatchEvent(new Event('time'));return;}this.dispatchEvent(new Event('time'));this.pace();this.early();}
    if(this.fence){const g=this.r.g;if(g.getSyncParameter(this.fence,g.SYNC_STATUS)===g.SIGNALED){this.gpu=(this.gpu||0)*.6+/* it is looked at once in a screen picture */Math.max(0,Math.min(200,performance.now()-this.fence0)-18)*.4;g.deleteSync(this.fence);this.fence=null;}}
    if(!this.on&&!this.dirty)return;/* while the hand moves the playhead or a clip, the hand comes first: a slow computer draws the picture less often, never the movement */const n0=performance.now(),hand=!this.on&&n0-this.seekT<220;/* the graphics card must be free for the playhead: no new picture before the last one is finished, and a pause after it */if(this.fence){if(n0-this.fence0<(hand?180:70))return;this.r.g.deleteSync(this.fence);this.fence=null;this.gpu=200;}
    if(hand){const c=Math.max(this.cost||0,this.gpu||0);if(this.hand?n0-this.last0<Math.max(32,Math.min(c,60)*3):c>9&&n0-this.last0<Math.min(c,70)*1.9)return;if(c>22&&!this.small){this.small=true;this.fit();}}this.last0=n0;this.size();this.dirty=false;this.miss=false;/* behind the last video the picture is black */const T1=total(this.s.p),past=this.t>T1+1&&this.s.p.clips.length,pj=past?{...this.s.p,clips:[],lead:0}:this.s.p;this.vis=this.see(pj,this.t);
    try{const drawn=this.r.render(pj,past?this.t:Math.min(this.t,Math.max(0,T1-1)),this.get,{wait:!this.on&&n0-(this.good||0)<900,show:this.s.sel?.kind==='overs'&&!this.on?this.s.sel.id:null,playing:this.on,hold:this.had});if(drawn)this.good=n0;if(this.r.late)this.dirty=true;this.had=true;this.frames=(this.frames||0)+1;{const g=this.r.g;if(!this.fence&&g.fenceSync){this.fence0=performance.now();this.fence=g.fenceSync(g.SYNC_GPU_COMMANDS_COMPLETE,0);g.flush();}}this.cost=(this.cost||0)*.6+(performance.now()-n0)*.4;}catch(e){if(this.last!==String(e)){this.last=String(e);console.error(e);this.dispatchEvent(new CustomEvent('bad',{detail:e}));}}
    // a video that was not ready yet is asked for again, also while nothing moves
    if(this.miss&&!this.on&&!this.mt&&(/* a video that is on its way tells by itself when it is there */![...this.vis].some(i=>this.v.get(i)?.seeking)||(this.tries=(this.tries||0)+1)<=2))this.mt=setTimeout(()=>{this.mt=0;this.dirty=true;},this.hand?90:120);
    if(++this.n%30===0||!this.on)this.near();}
  /** Opens what comes next and closes what is far away. */
  near(){const p=this.s.p,t=this.t;if(this.on){const i=clipAt(p,t),c=p.clips[i],N=c&&this.next(p,i);if(N){if(N.at-t<3200&&N.at>t&&!N.same)this.ready(N.q,N.pos);}else if(p.clips[i+1]&&startOf(p,i+1)-t<3200)this.ready(p.clips[i+1]);if(t<(p.lead||0)&&c)this.ready(c);for(const c of p.layers)if(c.startMs>t&&c.startMs-t<2500)this.ready(c);}
    if(this.r.warm(p))setTimeout(()=>this.dirty=true,60);const n=performance.now();for(const[id,e]of this.v)if(n-e.used>6000&&this.v.size>3)this.drop(id);if(this.n%240===0)this.r.tidy();
    if(this.fine)for(const[id,e]of this.fine)if(n-e.used>4000||this.on&&n-e.used>300){this.shut(e);this.fine.delete(id);}
    if(!this.on&&!this.hand&&this.n%6===0){const i=clipAt(p,t);for(const c of[p.clips[i+1],p.clips[i-1]])if(c&&this.v.size<4&&n-this.seekT<4000&&!this.v.has(c.id))this.ready(c);}
    const ids=new Set([...p.clips,...p.layers].map(c=>c.id));for(const id of this.v.keys())if(!ids.has(id))this.drop(id);
    // elements that are not shown now must not run on
    if(this.on)for(const[id,e]of this.v)if(n-e.used>200&&!e.v.paused)e.v.pause();}
  ready(c,pos=c.inMs/1000){if(c.type==='image'){image(c.uri);return;}const had=this.v.has(c.id),e=this.el(c);if(!had||(e.v.paused&&e.v.readyState>=1&&!e.seeking&&Math.abs(e.v.currentTime-pos)>.02&&performance.now()-(e.shown||0)>1000)){e.shown=performance.now();this.go(e,pos);}}
  /** The film ends with its last video; started behind it, what lies there (a longer song) is played to its end. */
  get end(){return this.far?reach(this.s.p):total(this.s.p);}
  play(){if(this.on||!total(this.s.p))return;const T=total(this.s.p),Z=reach(this.s.p);this.far=this.t>T+30&&this.t<Z-30;if(this.t>=T-30&&!this.far)this.t=0;this.on=true;this.dispatchEvent(new Event('state'));this.sound();this.p0=performance.now()+20;this.f0=0;this.started=true;this.fit();if(AC.state!=='running')AC.resume().then(()=>{if(this.on&&this.quiet){this.from=this.now();this.p0=performance.now();this.sound();}}).catch(()=>{});}
  /** Starts what is heard at this moment; the picture does not wait for it. */
  sound(){this.q?.stop();this.quiet=AC.state!=='running';this.mute=this.quiet;this.from=this.on&&this.started?this.now():this.t;this.at=AC.currentTime+.02;this.ear=heard(this.s.p);this.q=this.quiet?null:listen(AC,this.vol,this.s.p,this.from,this.at);}
  pause(){if(!this.on)return;if(this.started)this.t=clamp(this.now(),0,this.end);this.on=this.started=false;this.q?.stop();this.q=null;for(const e of this.v.values())e.v.pause();this.fit();this.dirty=true;this.dispatchEvent(new Event('state'));this.dispatchEvent(new Event('time'));}
  /** Waits until the picture at this moment is complete, from the original files. */
  async still(){this.sharp=true;this.pause();for(let i=0;i<120;i++){this.dirty=true;await new Promise(r=>setTimeout(r,50));if(!this.r.late&&[...this.vis].every(id=>{const e=this.v.get(id);return!e||e.bad||!e.seeking&&e.v.readyState>=2;})&&i>4)break;}}
  toggle(){this.on?this.pause():this.play();}
  seek(t){const was=this.on;if(was)this.pause();this.t=clamp(t||0,0,216e5);this.tries=0;this.seekT=performance.now();clearTimeout(this.rt);this.rt=setTimeout(()=>{if(!this.on&&!this.hand){this.small=false;this.fit();this.dirty=true;}},this.hand?450:150);this.dirty=true;this.dispatchEvent(new Event('time'));if(was)this.play();}
  /** The project changed. */
  changed(){this.fit();if(this.on){if(heard(this.s.p)!==this.ear){const t=this.now();this.sound();this.from=t;this.p0=performance.now();}if(this.t>this.end)this.pause();}else if(!reach(this.s.p)&&this.t)this.seek(0);this.dirty=true;}
}

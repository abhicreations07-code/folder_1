// Saves the project as a file: every picture is drawn anew at full size, nothing is recorded from the screen.
import * as MB from '../lib/mediabunny.mjs';
import{api,input,schedule,limiter}from'./media.js';
import{ready as fontsOf}from'./fonts.js';
import{Renderer,lutsReady,loadPhoto,photo}from'./gl.js';
import{cubesReady}from'./grade.js';
import{dur,startOf,total,canvasSize,trAt,srcAt,srcOf,vAt,smooth}from'./model.js';
const pause=()=>new Promise(r=>{const c=new MessageChannel();c.port1.onmessage=r;c.port2.postMessage(0);});
let ready=false;
async function coders(){if(ready)return;ready=true;try{if(!(await MB.canEncodeAudio('mp3')))(await import('../lib/mediabunny-mp3-encoder.min.mjs')).registerMp3Encoder();}catch(e){console.warn('mp3',e);}
  try{if(!(await MB.canEncodeAudio('aac',{numberOfChannels:2,sampleRate:48000,bitrate:192000})))(await import('../lib/mediabunny-aac-encoder.min.mjs')).registerAacEncoder();}catch(e){console.warn('aac',e);}}
/** Windows writes AAC at a few fixed rates only: the best one it takes, up to [want]. */
async function aacRate(want,codec='aac'){for(const b of[320000,256000,192000,160000,128000,96000])if(b<=want&&await MB.canEncodeAudio(codec,{numberOfChannels:2,sampleRate:48000,bitrate:b}).catch(()=>false))return b;return 128000;}
export const bitrate=(w,h,fps,q,codec)=>Math.round(w*h*fps*[.075,.135,.23,.105,.175,.80][q]*Math.min(1.5,Math.max(.8,(2073600/(w*h))**.3))*(codec==='hevc'?.62:1)); // a smaller picture gets more for every point, so that it stays as clear
/** Which video types this computer can write at this size. */
export async function codecs(w,h,fps,q){const o={};for(const c of['avc','hevc','vp9','av1'])o[c]=await MB.canEncodeVideo(c,{width:w,height:h,bitrate:bitrate(w,h,fps,q,c),frameRate:fps}).catch(()=>false);return o;}

/** Pictures of one clip in rising order. */
class Feed{constructor(c,times){this.c=c;this.it=(async function*(){const t=await input(c.uri).getPrimaryVideoTrack(),first=await t.getFirstTimestamp();const at=times.map(x=>Math.max(first,x/1000+(first>0&&first<.2?first:0)));
    // straight from the decoder to the graphics card; turned videos take the longer way
    if(await t.getRotation?.()??t.rotation)yield*new MB.CanvasSink(t,{poolSize:4}).canvasesAtTimestamps(at);else yield*new MB.VideoSampleSink(t).samplesAtTimestamps(at);})();this.n=0;this.ask();}
  ask(){this.p=this.it.next();this.p.catch(()=>{});}
  async next(){const r=await this.p;if(!r.done)this.ask();if(!r.done&&r.value){const o=this.now;if(r.value.canvas)this.now={img:r.value.canvas,w:r.value.canvas.width,h:r.value.canvas.height,v:++this.n};else{const f=r.value.toVideoFrame();r.value.close();this.now={img:f,w:f.displayWidth,h:f.displayHeight,v:++this.n,vf:f};}o?.vf?.close();}return this.now;}
  end(){this.now?.vf?.close();this.now=null;this.p?.then(r=>r.value?.close?.()).catch(()=>{});this.it.return?.().catch(()=>{});}}

/** Slow motion: every picture of the file one after the other, always the two around the wanted moment. */
class SlowFeed{constructor(c,times){this.c=c;this.times=times;this.i=0;this.n=0;this.open=(async()=>{const t=await input(c.uri).getPrimaryVideoTrack(),first=await t.getFirstTimestamp();this.off=first>0&&first<.2?first:0;this.first=first;const from=Math.max(first,times[0]/1000+this.off-.12),to=times.at(-1)/1000+this.off+.25;this.turn=!!(await t.getRotation?.()??t.rotation);this.it=(this.turn?new MB.CanvasSink(t,{poolSize:6}).canvases(from,to):new MB.VideoSampleSink(t).samples(from,to));})();}
  async read(){const r=await this.it.next();if(r.done||!r.value)return null;const x=r.value,v='x'+ ++this.n;if(x.canvas)return{img:x.canvas,w:x.canvas.width,h:x.canvas.height,v,m:x.timestamp};const m=x.timestamp,f=x.toVideoFrame();x.close();return{img:f,w:f.displayWidth,h:f.displayHeight,v,m,vf:f};}
  async next(){await this.open;const ms=this.times[this.i++],at=Math.max(this.first,ms/1000+this.off);if(!this.b&&!this.over)this.b=await this.read();while(!this.over&&this.b&&this.b.m<=at){const x=await this.read();if(!x){this.over=true;break;}this.a?.vf?.close();this.a=this.b;this.b=x;}
    const a=this.a,b=this.b;if(!a||this.over&&b.m<=at)return this.now=b&&{...b,m:undefined};if(vAt(this.c,ms)>=.9)return this.now={...a,m:undefined};return this.now={...b,a,at};}
  end(){this.a?.vf?.close();this.b?.vf?.close();this.a=this.b=this.now=null;this.over=true;this.it?.return?.().catch(()=>{});}}

export async function saveVideo(p,o,tell,signal){
  await coders();p=structuredClone(p);const T=total(p);if(T<50)throw new Error('The project is empty.');
  const[W,H]=canvasSize(p,o.short),fps=o.fps,N=Math.max(1,Math.round(T/1000*fps)),br=o.br||bitrate(W,H,fps,o.q,o.codec);
  const can=await codecs(W,H,fps,o.q),codec=can[o.codec]?o.codec:['avc','hevc','vp9','av1'].find(c=>can[c]);if(!codec)throw new Error('This computer cannot write video of this size. Choose 1080p or 720p.');
  const canvas=new OffscreenCanvas(W,H),r=new Renderer(canvas,true,false),feeds=new Map(),imgs=new Map();
  for(const c of[...p.clips,...p.layers])if(c.type==='image'&&!imgs.has(c.uri)){const b=await loadPhoto(c.uri);imgs.set(c.uri,{img:b,w:b.width,h:b.height,v:1});}
  for(const x of p.overs)if(x.kind==='photo'){photo(x.uri);for(let i=0;i<200&&!photo(x.uri);i++)await new Promise(r=>setTimeout(r,25));}
  for(const c of[...p.clips,...p.layers])if(c.sc)for(const u of[...c.sc.photos.map(q=>q.uri),c.sc.bg?.uri].filter(Boolean)){photo(u);for(let i=0;i<400&&!photo(u);i++)await new Promise(r=>setTimeout(r,25));}
  await fontsOf(p);await document.fonts.ready;await lutsReady;await cubesReady;
  // the moments of its file that each video is asked for
  const plan=new Map(),ask=(c,k,ms)=>{if(c.type==='image')return;let l=plan.get(c.id);if(!l)plan.set(c.id,l={c,f:[],t:[]});if(l.f.at(-1)!==k){l.f.push(k);l.t.push(Math.max(l.t.at(-1)??0,ms));}};
  for(let k=0;k<N;k++){const t=k*1000/fps;moments(p,t,(c,ms)=>ask(c,k,ms));}
  const file=await api.saveStart(o.path);
  const out=new MB.Output({format:o.box==='mov'?new MB.MovOutputFormat({fastStart:false}):new MB.Mp4OutputFormat({fastStart:false}),target:new MB.StreamTarget(new WritableStream({write:c=>api.saveWrite(file,c.position,c.data)}),{chunked:true,chunkSize:4<<20})});
  const hw=await MB.canEncodeVideo(codec,{width:W,height:H,bitrate:br,frameRate:fps,hardwareAcceleration:'prefer-hardware',latencyMode:'quality'}).catch(()=>false);
  const vs=new MB.CanvasSource(canvas,{codec,bitrate:br,keyFrameInterval:2,latencyMode:'quality',...(hw?{hardwareAcceleration:'prefer-hardware'}:{contentHint:'detail'})});out.addVideoTrack(vs,{frameRate:fps});
  const any=p.clips.some(c=>c.hasAudio)||p.layers.length||p.audio.length;let as=null;const ac=await MB.getFirstEncodableAudioCodec(['aac','opus'],{numberOfChannels:2,sampleRate:48000,bitrate:192000});
  if(any&&ac){as=new MB.AudioBufferSource({codec:ac,bitrate:await aacRate((o.akbps||256)*1000,ac)});out.addAudioTrack(as);}
  try{await out.start();
    /* the sound is made beside the pictures, not before them */let bad=null;const sound=as?(async()=>{for await(const b of mix(p,T)){if(signal.aborted||bad)return;await as.add(b);await pause();}as.close();})().catch(e=>{bad=e;}):null,wait=[];
    const pos=new Map(),begin=performance.now();
    for(let k=0;k<N;k++){if(signal.aborted)throw new Error('stopped');if(bad)throw bad;const t=k*1000/fps,have=new Map();
      const w0=performance.now();const jobs=[];moments(p,t,c=>{if(c.type==='image'){have.set(c.id,imgs.get(c.uri));return;}const l=plan.get(c.id);let i=pos.get(c.id)||0;if(l.f[i]===k){let f=feeds.get(c.id);if(!f)feeds.set(c.id,f=smooth(c)?new SlowFeed(c,l.t):new Feed(c,l.t));pos.set(c.id,i+1);jobs.push(f.next().then(x=>have.set(c.id,x)));}});
      await Promise.all(jobs);const w1=performance.now();r.render(p,t,c=>have.get(c.id)||feeds.get(c.id)?.now||null,{playing:true});
      if(k%90===5||k===N-1){const err=r.g.getError();if(err)throw new Error('The graphics card ran out of memory. Choose a smaller size.');}
      const w2=performance.now();/* the next picture is drawn while the last ones are still being written */{const q=vs.add(k/fps,1/fps);q.catch(e=>{bad??=e;});if(k<3)await q;else{wait.push(q);if(wait.length>3)await wait.shift();}}{const w3=performance.now(),E=window.EXPT??={dec:0,ren:0,enc:0};E.dec+=w1-w0;E.ren+=w2-w1;E.enc+=w3-w2;}for(const[id,f]of feeds)if((pos.get(id)||0)>=plan.get(id).f.length){f.end();feeds.delete(id);}
      if(k%8===0){const q=(k+1)/N,s=(performance.now()-begin)/1000;tell(q*98,'video',k>10?s/q*(1-q):null);await pause();}}
    await Promise.all(wait);if(bad)throw bad;vs.close();await sound;if(bad)throw bad;await out.finalize();await api.saveEnd(file,true);tell(100,'done');return{path:file.path,w:W,h:H,codec,audio:as?ac:null,frames:N,ms:T,hw};
  }catch(e){try{await out.cancel();}catch{}await api.saveEnd(file,false);throw e;}finally{feeds.forEach(f=>f.end());r.g.getExtension('WEBGL_lose_context')?.loseContext();}}

/** Which clips are seen at t, and at which moment of their file. Same rule as Renderer.render. */
function moments(p,t,f){let st=p.lead||0,i=0;if(t<st&&p.clips.length)i=p.clips.length;else for(;i<p.clips.length;i++){const d=dur(p.clips[i]);if(t<st+d)break;st+=d;}
  if(i<p.clips.length){const x=trAt(p,t);if(x){const A=p.clips[x.a],B=p.clips[x.b];f(A,srcAt(A,dur(A)+t-x.cut));f(B,srcAt(B,t-x.cut));}else f(p.clips[i],srcAt(p.clips[i],t-st));}
  for(const c of p.layers){const lt=t-c.startMs;if(lt>=0&&lt<dur(c))f(c,srcOf(c,lt));}}

/** The finished sound in pieces of 20 seconds. */
async function*mix(p,T){const S=20000;for(let a=0;a<T;a+=S){const n=Math.min(S,T-a),pre=Math.min(a,3000),x=new OfflineAudioContext(2,Math.max(1,Math.round((n+pre)*48)),48000);await schedule(x,limiter(x),p,a-pre,0,a+n);const b=await x.startRendering();
    if(!pre){yield b;continue;}const k=Math.round(pre*48),o=new AudioBuffer({length:b.length-k,numberOfChannels:2,sampleRate:48000});for(let c=0;c<2;c++)o.copyToChannel(b.getChannelData(c).subarray(k),c);yield o;}}

export async function saveSound(p,o,tell,signal){await coders();const T=total(p),file=await api.saveStart(o.path),f=o.kind==='mp3'?new MB.Mp3OutputFormat():o.kind==='wav'?new MB.WavOutputFormat():new MB.Mp4OutputFormat({fastStart:false});
  const out=new MB.Output({format:f,target:new MB.StreamTarget(new WritableStream({write:c=>api.saveWrite(file,c.position,c.data)}))}),s=new MB.AudioBufferSource(o.kind==='wav'?{codec:'pcm-s16'}:{codec:o.kind==='mp3'?'mp3':'aac',bitrate:o.kind==='mp3'?o.kbps*1000:await aacRate(o.kbps*1000)});out.addAudioTrack(s);
  try{await out.start();let at=0;for await(const b of mix(p,T)){if(signal.aborted)throw new Error('stopped');await s.add(b);at+=b.duration*1000;tell(at/T*99,'sound');}s.close();await out.finalize();await api.saveEnd(file,true);tell(100,'done');return{path:file.path,ms:T};}catch(e){try{await out.cancel();}catch{}await api.saveEnd(file,false);throw e;}}

/** Writes a clip that runs backwards into the library. */
export async function reverseClip(c,tell,signal){await coders();const v=await input(c.uri).getPrimaryVideoTrack(),fps=Math.min(60,Math.round((await v.computePacketStats(60)).averagePacketRate)||30),k=Math.min(1,2160/Math.min(c.w,c.h)),W=Math.round(c.w*k/2)*2,H=Math.round(c.h*k/2)*2;
  const can=await codecs(W,H,fps,2),codec=['avc','hevc','vp9','av1'].find(x=>can[x]),file=await api.saveStart('lib:'+c.name.replace(/\.\w+$/,'')+' backwards.mp4'),cv=new OffscreenCanvas(W,H),x=cv.getContext('2d');
  const out=new MB.Output({format:new MB.Mp4OutputFormat({fastStart:false}),target:new MB.StreamTarget(new WritableStream({write:q=>api.saveWrite(file,q.position,q.data)}))}),vs=new MB.CanvasSource(cv,{codec,bitrate:bitrate(W,H,fps,2,codec),keyFrameInterval:1});out.addVideoTrack(vs,{frameRate:fps});
  let as=null;const ac=c.hasAudio&&await MB.getFirstEncodableAudioCodec(['aac','opus'],{numberOfChannels:2,sampleRate:48000,bitrate:192000});if(ac){as=new MB.AudioBufferSource({codec:ac,bitrate:await aacRate(256000,ac)});out.addAudioTrack(as);}
  try{await out.start();const T=(c.outMs-c.inMs)/1000,N=Math.max(1,Math.floor(T*fps)),B=Math.max(6,Math.round(4e7/(W*H))),sink=new MB.CanvasSink(v,{width:W,height:H,fit:'fill'}),first=await v.getFirstTimestamp();
    if(as){const{whole}=await import('./media.js'),b=await whole(c.uri),a=Math.floor(c.inMs*48),n=Math.min(b.length-a,Math.floor((c.outMs-c.inMs)*48)),o=new AudioBuffer({length:n,numberOfChannels:2,sampleRate:48000});for(let q=0;q<2;q++)o.copyToChannel(b.getChannelData(q).slice(a,a+n).reverse(),q);await as.add(o);as.close();}
    for(let e=N;e>0;e-=B){if(signal.aborted)throw new Error('stopped');const a=Math.max(0,e-B),l=[];for await(const f of sink.canvasesAtTimestamps(Array.from({length:e-a},(_,i)=>first+c.inMs/1000+(a+i)/fps)))l.push(f?.canvas);for(let i=l.length-1;i>=0;i--){if(l[i])x.drawImage(l[i],0,0);await vs.add((N-a-i-1)/fps,1/fps);}tell((N-a)/N*99);await pause();}
    vs.close();await out.finalize();await api.saveEnd(file,true);return file.path;}catch(e){try{await out.cancel();}catch{}await api.saveEnd(file,false);throw e;}}

/** Pictures in a second of the first video, as it was filmed. */
export async function ownFps(p){const c=[...p.clips,...p.layers].find(c=>c.type==='video');if(!c)return 0;const t=await input(c.uri).getPrimaryVideoTrack(),r=(await t.computePacketStats(120)).averagePacketRate;for(const f of[24000/1001,24,25,30000/1001,30,48,50,60000/1001,60])if(Math.abs(r-f)<.012)return f;return Math.max(10,Math.min(60,Math.round(r*100)/100));}

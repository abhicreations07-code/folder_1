// Files: details, pictures for the timeline, decoded sound.
import * as MB from '../lib/mediabunny.mjs';
import{level,pointsOf,srcOf,clamp,dur,bend,ramped,vAt}from'./model.js';
import{setUrl}from'./gl.js';
export const api=window.pc||await(await import('./dev.js')).default();
export const url=u=>/^a\//.test(u)?u:api.url(u);setUrl(url);
const inputs=new Map();
export function input(uri){let i=inputs.get(uri);if(!i){i=new MB.Input({formats:MB.ALL_FORMATS,source:new MB.UrlSource(new URL(url(uri),location.href).href)});inputs.set(uri,i);if(inputs.size>40){const k=inputs.keys().next().value;inputs.delete(k);}}return i;}

/** {type,w,h,srcMs,hasAudio,note} or an error text the person can act on. */
export async function probe(f){
  const m={uri:f.uri,name:f.name,size:f.size||0};
  if(/\.(jpe?g|png|webp|gif|bmp|avif)$/i.test(f.name)){const b=await createImageBitmap(await(await fetch(url(f.uri))).blob());return{...m,type:'image',w:b.width,h:b.height,srcMs:4000,hasAudio:false};}
  const i=input(f.uri);let v,a;try{v=await i.getPrimaryVideoTrack();a=await i.getPrimaryAudioTrack();}catch(e){throw new Error(`${f.name}: this file type cannot be opened.`);}
  if(!v&&!a)throw new Error(`${f.name}: no video or sound inside.`);
  const srcMs=Math.round(await i.computeDuration()*1000);
  if(v&&!(await v.canDecode()))throw new Error(`${f.name}: this computer cannot open its video type (${v.codec||'unknown'}). For iPhone or HEVC videos, install "HEVC Video Extensions" from the Microsoft Store.`);
  let hasAudio=!!a&&await a.canDecode();
  if(v)return{...m,type:'video',w:await v.getDisplayWidth(),h:await v.getDisplayHeight(),srcMs,hasAudio};
  if(!hasAudio)throw new Error(`${f.name}: this sound type cannot be opened.`);
  return{...m,type:'audio',w:0,h:0,srcMs,hasAudio:true};}

// ---- pictures along a video ----
const strips=new Map();export const stripEvents=new EventTarget();
// what was made once is kept on the disk: a project that is opened again shows everything at once
const recall=async(u,k)=>{try{const b=await api.cacheGet?.(u,k);return b?new Uint8Array(b):null;}catch{return null;}},keepIt=(u,k,b)=>{try{api.cachePut?.(u,k,b);}catch{}};
/** The pictures of a strip in one JPEG, ten in a row, with a line about it in front. */
async function keepStrip(uri,s){const n=s.pics.length;if(!n||!s.w)return;const c=new OffscreenCanvas(s.w*Math.min(10,n),s.h*Math.ceil(n/10)),g=c.getContext('2d');s.pics.forEach((p,i)=>p&&g.drawImage(p,i%10*s.w,Math.floor(i/10)*s.h,s.w,s.h));const j=new Uint8Array(await(await c.convertToBlob({type:'image/jpeg',quality:.86})).arrayBuffer()),t=new TextEncoder().encode(JSON.stringify({n,w:s.w,h:s.h,step:s.step})),o=new Uint8Array(4+t.length+j.length);new DataView(o.buffer).setUint32(0,t.length);o.set(t,4);o.set(j,4+t.length);keepIt(uri,'s',o);}
async function oldStrip(uri,s){const b=await recall(uri,'s');if(!b)return false;try{const L=new DataView(b.buffer,b.byteOffset).getUint32(0),m=JSON.parse(new TextDecoder().decode(b.subarray(4,4+L))),im=await createImageBitmap(new Blob([b.subarray(4+L)],{type:'image/jpeg'})),l=[];for(let i=0;i<m.n;i++){const c=new OffscreenCanvas(m.w,m.h);c.getContext('2d').drawImage(im,i%10*m.w,Math.floor(i/10)*m.h,m.w,m.h,0,0,m.w,m.h);l.push(c);}im.close();s.pics=l;s.w=m.w;s.h=m.h;s.step=m.step||1e12;s.done=true;stripEvents.dispatchEvent(new Event('new'));return true;}catch{return false;}}
/** Small pictures, evenly over the file. */
export function strip(uri,type,srcMs){let s=strips.get(uri);if(s)return s;s={pics:[],step:1,w:0,h:0};strips.set(uri,s);(async()=>{if(await oldStrip(uri,s))return;queue.push(async()=>{const H=144;
    if(type==='image'){const b=await createImageBitmap(await(await fetch(url(uri))).blob());const c=new OffscreenCanvas(Math.max(1,Math.round(b.width/b.height*H)),H);c.getContext('2d').drawImage(b,0,0,c.width,H);s.pics=[c];s.done=true;s.step=1e12;s.w=c.width;s.h=H;stripEvents.dispatchEvent(new Event('new'));keepStrip(uri,s);return;}
    const t=await input(uri).getPrimaryVideoTrack();if(!t)return;const n=clamp(Math.ceil(srcMs/1500),3,90);s.step=srcMs/n;const sink=new MB.CanvasSink(t,{height:H,fit:'contain'});const first=await t.getFirstTimestamp();let k=0;
    /* only pictures that stand whole in the file are opened (one step each, also in a file of many gigabytes): first a few over all of it, then the ones between them */
    const EP=MB.EncodedPacketSink?new MB.EncodedPacketSink(t):null,got=new Map(),make=async i=>{let at=first+(i+.5)*s.step/1000;try{const q=await EP?.getKeyPacket(at,{metadataOnly:true});if(q&&at-q.timestamp<Math.max(2.5,s.step/1000*1.5))at=q.timestamp;}catch{}const key=at.toFixed(3);if(got.has(key))return got.get(key);const f=await sink.getCanvas(at);if(f)got.set(key,f.canvas);return f?.canvas;};
    let said=0;const show=(i,c,w)=>{if(!c)return;s.w=c.width;s.h=H;for(let k=i;k<Math.min(n,i+w);k++)if(!real[k])s.pics[k]=c;s.pics[i]=c;real[i]=true;const m=performance.now();if(m-said>90){said=m;stripEvents.dispatchEvent(new Event('new'));}},real=[];
    let w=1;while(w*6<n)w*=2;for(let i=0;i<n;i+=w){while(still())await nap(200);show(i,await make(i),w);}if(!s.pics[0]){const c=s.pics.find(Boolean);if(c)s.pics[0]=c;}stripEvents.dispatchEvent(new Event('new'));queue2.push(async()=>{
    for(let v=w/2;v>=1;v/=2)for(let i=v;i<n;i+=v*2){while(still())await nap(250);show(i,await make(i),v);}stripEvents.dispatchEvent(new Event('new'));s.done=true;keepStrip(uri,s);});});run();})();return s;}
// ---- light copies for the preview: small, and every half second a whole picture, so that jumping and playing are quick ----
const light=new Map(),todo=[];let making=false,hold=()=>false;export const holdWhile=f=>hold=f;export const lightEvents=new EventTarget();
export const lightOf=u=>light.get(u)?.path||null;
export function prepare(l){for(const m of l){if(m.type!=='video'||Math.min(m.w,m.h)<400||light.has(m.uri))continue;light.set(m.uri,{});todo.push(m.uri);}next();}
export const preparing=()=>{const n=[...light.values()].filter(x=>!x.path&&!x.bad);return n.length?{n:n.length,p:Math.max(0,...n.map(x=>x.p||0))}:null;};
async function next(){if(making||!todo.length)return;making=true;const u=todo.shift(),me=light.get(u);try{const f=await api.preview?.(u);if(!f)me.bad=true;else if(f.ready)me.path=f.path;else me.path=await lighten(u,me);}catch(e){me.bad=true;console.warn('preview copy',e?.message||e);}making=false;lightEvents.dispatchEvent(new CustomEvent('new',{detail:u}));next();}
const nap=t=>new Promise(r=>setTimeout(r,t));
async function lighten(u,me){const t=await input(u).getPrimaryVideoTrack(),w=await t.getDisplayWidth(),z=await t.getDisplayHeight(),k=Math.min(1,720/Math.min(w,z)),W=Math.round(w*k/2)*2,H=Math.round(z*k/2)*2,T=await input(u).computeDuration(),o={width:W,height:H,bitrate:T>900?9e6:14e6};if(!await MB.canEncodeVideo('avc',o))throw new Error('no H.264');
  const file=await api.saveStart('pre:'+u),out=new MB.Output({format:new MB.Mp4OutputFormat({fastStart:false}),target:new MB.StreamTarget(new WritableStream({write:c=>api.saveWrite(file,c.position,c.data)}),{chunked:true,chunkSize:2<<20})}),vs=new MB.VideoSampleSource({codec:'avc',bitrate:o.bitrate,keyFrameInterval:.2,latencyMode:'realtime'});out.addVideoTrack(vs);
  try{await out.start();let at=-1,said=0;for await(const f of new MB.CanvasSink(t,{width:W,height:H,fit:'fill',poolSize:2}).canvases()){while(hold()||busy>0)await nap(150);/* the pictures on the timeline come first */if(f.timestamp<0||f.timestamp<at)continue;at=f.timestamp+1/33;const s=new MB.VideoSample(f.canvas,{timestamp:f.timestamp,duration:Math.max(f.duration,1/30)});await vs.add(s);s.close();me.p=f.timestamp/T;const n=performance.now();if(n-said>500){said=n;lightEvents.dispatchEvent(new Event('step'));await nap(0);}}
    vs.close();await out.finalize();await api.saveEnd(file,true);return file.path;}catch(e){try{await out.cancel();}catch{}await api.saveEnd(file,false);throw e;}}

const queue=[],queue2=[];let busy=0,still=()=>false;/** While a film is being saved nothing else may take the computer's time. */export const stillWhile=f=>still=f;function run(){if(still()&&(queue.length||queue2.length)){setTimeout(run,400);return;}while(busy<4&&(queue.length||queue2.length)){busy++;(queue.shift()||queue2.shift())().catch(e=>console.warn('strip',e)).finally(()=>{busy--;run();});}}
export async function thumb(uri,type,ms=0,h=270){if(type==='image'){const b=await createImageBitmap(await(await fetch(url(uri))).blob());const c=new OffscreenCanvas(Math.round(b.width/b.height*h),h);c.getContext('2d').drawImage(b,0,0,c.width,h);return c;}
  const t=await input(uri).getPrimaryVideoTrack();const f=await new MB.CanvasSink(t,{height:h,fit:'contain'}).getCanvas(await t.getFirstTimestamp()+ms/1000);return f?.canvas;}
/** The larger picture of a file for the media list. */
export async function poster(uri,make){const b=await recall(uri,'p');if(b)try{return await createImageBitmap(new Blob([b],{type:'image/jpeg'}));}catch{}const c=await make();if(c)blobOf(c,'image/jpeg',.86).then(async b=>keepIt(uri,'p',new Uint8Array(await b.arrayBuffer()))).catch(()=>{});return c;}
export const blobOf=(c,type='image/jpeg',quality=.9)=>c.convertToBlob?c.convertToBlob({type,quality}):new Promise(r=>c.toBlob(r,type,quality));
export const canvasUrl=async(c,q=.8)=>{const b=await blobOf(c,'image/jpeg',q);return new Promise(r=>{const f=new FileReader();f.onload=()=>r(f.result);f.readAsDataURL(b);});};

// ---- sound ----
export const AC=new AudioContext({sampleRate:48000,latencyHint:'interactive'});
const bufs=new Map();
/** The whole sound of a file, 48 kHz, two sides. Kept for the files used last. */
export function whole(uri){let b=bufs.get(uri);if(b){bufs.delete(uri);bufs.set(uri,b);return b;}b=(async()=>{const t=await input(uri).getPrimaryAudioTrack();if(!t)throw new Error('no sound');const T=await input(uri).computeDuration(),rate=await t.getSampleRate();
    const n=Math.ceil(T*rate)+rate,ch=[new Float32Array(n),new Float32Array(n)];
    for await(const w of new MB.AudioBufferSink(t).buffers()){const a=w.buffer;let at=Math.round(w.timestamp*rate),from=0;if(at<0){from=-at;at=0;}if(from>=a.length)continue;for(let c=0;c<2;c++){let d=a.getChannelData(Math.min(c,a.numberOfChannels-1)).subarray(from);if(at+d.length>n)d=d.subarray(0,Math.max(0,n-at));ch[c].set(d,Math.min(at,n));
        if(a.numberOfChannels>=6){const m=a.getChannelData(2);for(let i=0;i<d.length;i++)ch[c][at+i]=(ch[c][at+i]+m[from+i]*.7)*.7;}}}
    const len=Math.max(1,Math.round(T*rate));let o=new AudioBuffer({length:len,numberOfChannels:2,sampleRate:rate});o.copyToChannel(ch[0].subarray(0,len),0);o.copyToChannel(ch[1].subarray(0,len),1);
    if(rate!==48000){const x=new OfflineAudioContext(2,Math.max(1,Math.round(len*48000/rate)),48000),s=x.createBufferSource();s.buffer=o;s.connect(x.destination);s.start();o=await x.startRendering();}
    return o;})();bufs.set(uri,b);b.catch(()=>bufs.delete(uri));if(bufs.size>6)bufs.delete(bufs.keys().next().value);return b;}
/** Long files (over five minutes) are never opened as a whole: their sound is read a minute at a time, and only the last minutes stay in the memory. */
const LONG=300,MIN=60,times=new Map(),parts=new Map();
const timeOf=uri=>{let t=times.get(uri);if(!t){t=(async()=>input(uri).computeDuration())();times.set(uri,t);t.catch(()=>times.delete(uri));}return t;};
export const isLong=async uri=>await timeOf(uri)>LONG;
export function part(uri,k){const key=uri+'|'+k;let b=parts.get(key);if(b){parts.delete(key);parts.set(key,b);return b;}
  b=(async()=>{const T=await timeOf(uri),t=await input(uri).getPrimaryAudioTrack();if(!t)throw new Error('no sound');const rate=await t.getSampleRate(),a=k*MIN,z=Math.min(T,a+MIN),pad=k?.5:0,from=a-pad,n=Math.ceil((z-from+.5)*rate),ch=[new Float32Array(n),new Float32Array(n)],base=Math.round(from*rate);
    for await(const w of new MB.AudioBufferSink(t).buffers(Math.max(0,from),z+.4)){const q=w.buffer;let at=Math.round(w.timestamp*rate)-base,o=0;if(at<0){o=-at;at=0;}if(o>=q.length||at>=n)continue;for(let c=0;c<2;c++){let d=q.getChannelData(Math.min(c,q.numberOfChannels-1)).subarray(o);if(at+d.length>n)d=d.subarray(0,n-at);ch[c].set(d,at);if(q.numberOfChannels>=6){const m=q.getChannelData(2);for(let i=0;i<d.length;i++)ch[c][at+i]=(ch[c][at+i]+m[o+i]*.7)*.7;}}}
    let q=new AudioBuffer({length:n,numberOfChannels:2,sampleRate:rate});q.copyToChannel(ch[0],0);q.copyToChannel(ch[1],1);if(rate!==48000){const x=new OfflineAudioContext(2,Math.ceil(n*48000/rate),48000),r=x.createBufferSource();r.buffer=q;r.connect(x.destination);r.start();q=await x.startRendering();}
    const len=Math.max(1,Math.round((z-a)*48000)),o=new AudioBuffer({length:len,numberOfChannels:2,sampleRate:48000}),p=Math.round(pad*48000);for(let c=0;c<2;c++)o.copyToChannel(q.getChannelData(c).subarray(p,p+len),c);return o;})();
  parts.set(key,b);b.catch(()=>parts.delete(key));while(parts.size>12)parts.delete(parts.keys().next().value);return b;}
/** A stretch of a file's sound, from sample to sample at 48 kHz. */
export async function cutOf(uri,a,z){const T=Math.round(await timeOf(uri)*48000);a=Math.max(0,a);z=Math.min(z,T);if(z<=a)return[new Float32Array(0),new Float32Array(0)];if(!await isLong(uri)){const b=await whole(uri);return[b.getChannelData(0).slice(a,z),b.getChannelData(1).slice(a,z)];}
  const S=MIN*48000,o=[new Float32Array(z-a),new Float32Array(z-a)];for(let k=Math.floor(a/S);k*S<z;k++){const b=await part(uri,k),f=Math.max(0,a-k*S),e=Math.min(b.length,z-k*S);if(e>f)for(let c=0;c<2;c++)o[c].set(b.getChannelData(c).subarray(f,e),k*S+f-a);}return o;}
/** The wave of a long file, drawn as it is read. */
async function longWave(uri){const T=await timeOf(uri),t=await input(uri).getPrimaryAudioTrack(),o=new Float32Array(Math.ceil(T*100));if(!t)return o;let said=0,m0=0;for await(const w of new MB.AudioBufferSink(t).buffers()){const b=w.buffer,d=b.getChannelData(0),r=b.sampleRate,t0=w.timestamp*100,st=100/r;for(let i=0;i<d.length;i+=6){const v=Math.abs(d[i]),k=t0+i*st|0;if(k>=0&&k<o.length&&v>o[k])o[k]=v;}
    const n=performance.now();if(n-m0>24){await nap(0);while(still())await nap(250);m0=performance.now();}if(n-said>900){said=n;waves.set(uri,o);stripEvents.dispatchEvent(new Event('new'));}}return o;}
const waves=new Map();
/** The loudest point of every 10 ms, 0..1. */
export function wave(uri){let w=waves.get(uri);if(w!==undefined)return w;waves.set(uri,null);recall(uri,'w').then(q=>{if(q){const o=new Float32Array(q.length);for(let i=0;i<q.length;i++)o[i]=(q[i]/255)**2;waves.set(uri,o);stripEvents.dispatchEvent(new Event('new'));return;}const done=o=>{waves.set(uri,o);keepIt(uri,'w',Uint8Array.from(o,v=>Math.round(Math.sqrt(Math.min(1,v))*255)));stripEvents.dispatchEvent(new Event('new'));};return isLong(uri).then(l=>l?longWave(uri).then(done):whole(uri).then(b=>{const d=b.getChannelData(0),n=Math.ceil(d.length/480),o=new Float32Array(n);for(let i=0;i<n;i++){let m=0;for(let k=i*480;k<Math.min(d.length,(i+1)*480);k+=4){const v=Math.abs(d[k]);if(v>m)m=v;}o[i]=m;}done(o);}));}).catch(()=>waves.set(uri,new Float32Array(0)));return null;}

const worker=new Worker(new URL('./soundwork.js',import.meta.url),{type:'module'}),wait=new Map();let wid=0;worker.onmessage=e=>{const w=wait.get(e.data.id);wait.delete(e.data.id);e.data.error?w[1](new Error(e.data.error)):w[0](e.data);};
const made=new Map();
/** The cut piece of an item with speed, pitch and noise removal done. */
export function piece(it){const pitch=it.snd===6?.74:it.snd===7?1.55:1,speed=it.speed||1,rp=ramped(it),simple=speed===1&&!rp&&pitch===1&&!(it.nr>.01),key=[it.uri,it.inMs,it.outMs,rp?'r'+it.ramp.join():speed,pitch,it.nr].join('|');let m=made.get(key);if(m)return m;
  m=(async()=>{const long=await isLong(it.uri);if(simple)return long?{long:it.uri,off:it.inMs/1000}:{buf:await whole(it.uri),off:it.inMs/1000};const[L,R]=await cutOf(it.uri,Math.floor(it.inMs*48),Math.ceil(it.outMs*48));if(L.length<100)return null;const id=++wid;
    const r=await new Promise((ok,no)=>{wait.set(id,[ok,no]);const curve=rp?Float32Array.from({length:Math.ceil((it.outMs-it.inMs)/10)+2},(_,i)=>vAt(it,it.inMs+i*10)):null;worker.postMessage({id,L,R,rate:48000,speed:rp?1:speed,curve,ms:rp?dur(it):0,pitch,nr:it.nr||0},[L.buffer,R.buffer]);});const o=new AudioBuffer({length:r.L.length,numberOfChannels:2,sampleRate:48000});o.copyToChannel(r.L,0);o.copyToChannel(r.R,1);return{buf:o,off:0};})();
  made.set(key,m);m.catch(()=>made.delete(key));if(made.size>40)made.delete(made.keys().next().value);return m;}

function effect(x,n,out,t0){const G=v=>{const g=x.createGain();g.gain.value=v;return g;},B=(type,f,q,gain)=>{const b=x.createBiquadFilter();b.type=type;b.frequency.value=f;if(q)b.Q.value=q;if(gain)b.gain.value=gain;return b;},chain=(...l)=>{l.reduce((a,b)=>(a.connect(b),b));l.at(-1).connect(out);return l[0];};
  switch(n){
    case 1:{const i=G(1),d=x.createDelay(1),f=G(.42),w=G(.55);d.delayTime.value=.3;i.connect(out);i.connect(d);d.connect(f);f.connect(d);d.connect(w);w.connect(out);return i;}
    case 2:{const i=G(1),c=x.createConvolver(),len=48000*2.6|0,b=x.createBuffer(2,len,48000);for(let k=0;k<2;k++){const d=b.getChannelData(k);let s=7+k*13;for(let j=0;j<len;j++){s=(s*16807)%2147483647;d[j]=(s/1073741823-1)*Math.exp(-j/48000*2.4)*(j<900?j/900:1);}}c.buffer=b;const w=G(.5),dry=G(.8);i.connect(dry);dry.connect(out);i.connect(c);c.connect(w);w.connect(out);return i;}
    case 3:return chain(B('lowshelf',130,0,11),G(.72));
    case 4:return chain(B('highpass',110),B('peaking',3000,1,6));
    case 5:{const w=x.createWaveShaper(),c=new Float32Array(257);for(let i=0;i<257;i++)c[i]=Math.tanh((i/128-1)*2.6)*.7;w.curve=c;return chain(B('highpass',450),B('highpass',450),B('lowpass',2900),B('lowpass',2900),w);}
    case 8:{const i=G(1),r=G(0),o=x.createOscillator(),d=G(1.1),dry=G(.35);o.frequency.value=55;o.connect(d);d.connect(r.gain);i.connect(r);r.connect(out);i.connect(dry);dry.connect(out);o.start(t0);return i;}
    case 9:return chain(B('lowpass',480),B('lowpass',480),G(1.35));
    case 10:{const p=x.createStereoPanner(),o=x.createOscillator(),d=G(.92);o.frequency.value=.12;o.connect(d);d.connect(p.pan);o.start(t0);return chain(p,G(1.3));}}
  return out;}

export function limiter(x){const c=x.createDynamicsCompressor();c.threshold.value=-1.5;c.knee.value=0;c.ratio.value=20;c.attack.value=.002;c.release.value=.12;const g=x.createGain();g.gain.value=.97;c.connect(g);g.connect(x.destination);return c;}
/** All sounds of the project as {it, startMs, ms}. */
export function sounds(p){const l=[];let t=p.lead||0;for(const c of p.clips){const d=dur(c);if(c.type==='video'&&c.hasAudio&&!c.mute&&c.volume>0)l.push({it:c,startMs:t,ms:d});t+=d;}
  for(const c of p.layers)if(c.type==='video'&&c.hasAudio&&!c.mute&&c.volume>0)l.push({it:c,startMs:c.startMs,ms:dur(c)});for(const a of p.audio)if(!a.mute&&a.volume>0)l.push({it:a,startMs:a.startMs,ms:dur(a)});return l;}
/** Puts one ready sound on the clock: fromMs of the project is heard at context time [at]. */
function put(x,dest,s,q,fromMs,at,nodes,endMs=1e12,live=false){const late=Math.max(0,fromMs-s.startMs)/1000,len=s.ms/1000,begin=at+Math.max(0,s.startMs-fromMs)/1000,n=q.long?x.createGain():x.createBufferSource(),g=x.createGain(),v=s.it.volume,fi=Math.min(len,(s.it.fadeIn||0)/1000),fo=Math.min(len,(s.it.fadeOut||0)/1000);if(!q.long)n.buffer=q.buf;
  const T=k=>begin+(k-late),K=!!s.it.vk?.length,lv=k=>{let y=v;if(K)y*=level(s.it,srcOf(s.it,k*1000));if(fi&&k<fi)y*=bend(k/fi,s.it.fic);if(fo&&k>len-fo)y*=bend((len-k)/fo,s.it.foc);return y;},to=k=>{if(k>late+.003&&k<len-.003)g.gain.linearRampToValueAtTime(lv(k),T(k));};
  // two milliseconds at each end, so that a cut does not click
  g.gain.setValueAtTime(0,Math.max(0,begin));g.gain.linearRampToValueAtTime(lv(late+.002),begin+.002);if(K){/* volume points: every point, some steps between them and the fades, in the order of time */const E=.003,S=new Set([len-E]),add=(a,z,n)=>{for(let i=0;i<=n;i++)S.add(a+(z-a)*i/n);},P=[0,...pointsOf(s.it).map(q=>q[1]/1000),len];for(let i=1;i<P.length;i++)add(P[i-1],P[i],s.it.ramp?12:4);if(fi)add(0,fi,16);if(fo)add(len-fo,len,16);for(const k of[...S].sort((a,b)=>a-b))if(k>late+E&&k<=len-E)g.gain.linearRampToValueAtTime(lv(k),T(k));g.gain.linearRampToValueAtTime(0,T(Math.max(len,late+.006)));}else{
  if(fi)for(let i=1;i<=12;i++)to(fi*i/12);const l=Math.max(late+.003,len-Math.max(fo,.003));if(l<len)g.gain.setValueAtTime(lv(l),T(l));if(fo)for(let i=1;i<12;i++)to(len-fo+fo*i/12);g.gain.linearRampToValueAtTime(0,T(Math.max(len,late+.006)));}
  let end=g;if(s.it.duck?.length){const k=x.createGain(),low=.24;k.gain.setValueAtTime(1,Math.max(0,begin-.01));let was=late;for(const[a,z]of s.it.duck){const A=a/1000-.22,Z=z/1000+.45;if(Z<=late)continue;if(A>was){k.gain.setValueAtTime(1,T(Math.max(late,A)));k.gain.linearRampToValueAtTime(low,T(Math.max(late+.02,A+.22)));}else k.gain.setValueAtTime(low,Math.max(begin,T(Math.max(late,was))));if(Z<len){k.gain.setValueAtTime(low,T(Math.max(late+.03,Z-.4)));k.gain.linearRampToValueAtTime(1,T(Math.max(late+.05,Z)));}was=Z;}g.connect(k);nodes.push(k);end=k;}
  {const it=s.it,add=n=>{end.connect(n);nodes.push(n);end=n;};if(it.eq?.some(v=>v))for(const[i,ty,f]of[[0,'lowshelf',140],[1,'peaking',1300],[2,'highshelf',5200]])if(it.eq[i]){const b=x.createBiquadFilter();b.type=ty;b.frequency.value=f;if(i===1)b.Q.value=.7;b.gain.value=it.eq[i]*15;add(b);}if(it.cmp>0){const c=x.createDynamicsCompressor(),m=x.createGain();c.threshold.value=-14-26*it.cmp;c.knee.value=18;c.ratio.value=2+6*it.cmp;c.attack.value=.006;c.release.value=.2;m.gain.value=1+it.cmp*.55;add(c);add(m);}if(it.pan){const p=x.createStereoPanner();p.pan.value=it.pan;add(p);}}
  n.connect(effect(x,s.it.snd|0,g,begin));end.connect(dest);nodes.push(n,g);if(!q.long){n.start(begin,q.off+late,Math.max(.01,len-late));return;}
  const a=q.off+late,z=Math.min(q.off+len,q.off+(endMs-s.startMs)/1000);return(async()=>{for(let k=Math.floor(a/MIN);k*MIN<z;k++){const from=Math.max(a,k*MIN),when=begin+from-a;if(live)while(!nodes.dead&&when-x.currentTime>25)await nap(1500);if(nodes.dead)return;const b=await part(q.long,k);if(nodes.dead)return;const r=x.createBufferSource();r.buffer=b;r.connect(n);let w=when,o=from-k*MIN;const d=Math.min(z,(k+1)*MIN)-from;if(live&&w<x.currentTime){const l=x.currentTime+.01-w;w+=l;o+=l;if(l>=d)continue;r.start(w,o,d-l);}else r.start(w,o,d);nodes.push(r);}})();}
const quiet=nodes=>{nodes.dead=true;nodes.forEach(n=>{try{n.stop?.();}catch{}n.disconnect();});};
/** For the saved file: every sound from [fromMs], heard at context time [at]. */
export async function schedule(x,dest,p,fromMs,at,endMs=1e12){const nodes=[];await Promise.all(sounds(p).map(async s=>{if(s.startMs+s.ms<=fromMs||s.startMs>=endMs)return;try{const q=await piece(s.it);if(q)await put(x,dest,s,q,fromMs,at,nodes,endMs);}catch(e){console.warn('sound',s.it.name,e);}}));return{at,stop:()=>quiet(nodes)};}
/** For listening: starts at once; a sound that is still being prepared joins at the right place when it is ready. */
export function listen(x,dest,p,fromMs,at){const nodes=[];let off=false;for(const s of sounds(p)){if(s.startMs+s.ms<=fromMs)continue;piece(s.it).then(async q=>{if(off||!q)return;if(q.long)await part(q.long,Math.floor((q.off+Math.max(0,fromMs-s.startMs)/1000)/MIN));if(off)return;const n=Math.max(at,x.currentTime+.015),f=fromMs+(n-at)*1000;if(s.startMs+s.ms>f+20)put(x,dest,s,q,f,n,nodes,1e12,true);}).catch(e=>console.warn('sound',s.it.name,e));}return{at,stop(){off=true;quiet(nodes);}};}
/** Changes only when what is heard changes. */
export const heard=p=>JSON.stringify(sounds(p).map(({it:i,startMs,ms})=>[i.uri,i.inMs,i.outMs,startMs,ms,i.speed,i.ramp,i.volume,i.fadeIn,i.fadeOut,i.fic,i.foc,i.snd,i.nr,i.duck,i.vk,i.eq,i.pan,i.cmp]));

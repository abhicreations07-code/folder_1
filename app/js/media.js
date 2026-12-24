// Files: details, pictures for the timeline, decoded sound.
import * as MB from '../lib/mediabunny.mjs';
import{clamp,dur}from'./model.js';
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
/** Small pictures, evenly over the file. */
export function strip(uri,type,srcMs){let s=strips.get(uri);if(s)return s;s={pics:[],step:1,w:0,h:0};strips.set(uri,s);queue.push(async()=>{const H=64;
    if(type==='image'){const b=await createImageBitmap(await(await fetch(url(uri))).blob());const c=new OffscreenCanvas(Math.max(1,Math.round(b.width/b.height*H)),H);c.getContext('2d').drawImage(b,0,0,c.width,H);s.pics=[c];s.step=1e12;s.w=c.width;s.h=H;stripEvents.dispatchEvent(new Event('new'));return;}
    const t=await input(uri).getPrimaryVideoTrack();if(!t)return;const n=clamp(Math.ceil(srcMs/1500),3,90);s.step=srcMs/n;const sink=new MB.CanvasSink(t,{height:H,fit:'contain'});const first=await t.getFirstTimestamp();let k=0;
    for await(const f of sink.canvasesAtTimestamps(Array.from({length:n},(_,i)=>first+(i+.5)*s.step/1000))){if(f){s.pics[k]=f.canvas;s.w=f.canvas.width;s.h=H;}k++;if(k%4===0||k===n)stripEvents.dispatchEvent(new Event('new'));}});run();return s;}
const queue=[];let busy=0;function run(){while(busy<2&&queue.length){busy++;queue.shift()().catch(e=>console.warn('strip',e)).finally(()=>{busy--;run();});}}
export async function thumb(uri,type,ms=0,h=270){if(type==='image'){const b=await createImageBitmap(await(await fetch(url(uri))).blob());const c=new OffscreenCanvas(Math.round(b.width/b.height*h),h);c.getContext('2d').drawImage(b,0,0,c.width,h);return c;}
  const t=await input(uri).getPrimaryVideoTrack();const f=await new MB.CanvasSink(t,{height:h,fit:'contain'}).getCanvas(await t.getFirstTimestamp()+ms/1000);return f?.canvas;}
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
    return o;})();bufs.set(uri,b);b.catch(()=>bufs.delete(uri));if(bufs.size>10)bufs.delete(bufs.keys().next().value);return b;}
const waves=new Map();
/** The loudest point of every 10 ms, 0..1. */
export function wave(uri){let w=waves.get(uri);if(w!==undefined)return w;waves.set(uri,null);whole(uri).then(b=>{const d=b.getChannelData(0),n=Math.ceil(d.length/480),o=new Float32Array(n);for(let i=0;i<n;i++){let m=0;for(let k=i*480;k<Math.min(d.length,(i+1)*480);k+=4){const v=Math.abs(d[k]);if(v>m)m=v;}o[i]=m;}waves.set(uri,o);stripEvents.dispatchEvent(new Event('new'));}).catch(()=>waves.set(uri,new Float32Array(0)));return null;}

const worker=new Worker(new URL('./soundwork.js',import.meta.url),{type:'module'}),wait=new Map();let wid=0;worker.onmessage=e=>{const w=wait.get(e.data.id);wait.delete(e.data.id);e.data.error?w[1](new Error(e.data.error)):w[0](e.data);};
const made=new Map();
/** The cut piece of an item with speed, pitch and noise removal done. */
export function piece(it){const pitch=it.snd===6?.74:it.snd===7?1.55:1,speed=it.speed||1,simple=speed===1&&pitch===1&&!(it.nr>.01),key=[it.uri,it.inMs,it.outMs,speed,pitch,it.nr].join('|');let m=made.get(key);if(m)return m;
  m=(async()=>{const b=await whole(it.uri);if(simple)return{buf:b,off:it.inMs/1000};const a=Math.floor(it.inMs*48),z=Math.min(b.length,Math.ceil(it.outMs*48));if(z-a<100)return null;const L=b.getChannelData(0).slice(a,z),R=b.getChannelData(1).slice(a,z),id=++wid;
    const r=await new Promise((ok,no)=>{wait.set(id,[ok,no]);worker.postMessage({id,L,R,rate:48000,speed,pitch,nr:it.nr||0},[L.buffer,R.buffer]);});const o=new AudioBuffer({length:r.L.length,numberOfChannels:2,sampleRate:48000});o.copyToChannel(r.L,0);o.copyToChannel(r.R,1);return{buf:o,off:0};})();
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
export function sounds(p){const l=[];let t=0;for(const c of p.clips){const d=dur(c);if(c.type==='video'&&c.hasAudio&&!c.mute&&c.volume>0)l.push({it:c,startMs:t,ms:d});t+=d;}
  for(const c of p.layers)if(c.type==='video'&&c.hasAudio&&!c.mute&&c.volume>0)l.push({it:c,startMs:c.startMs,ms:dur(c)});for(const a of p.audio)if(!a.mute&&a.volume>0)l.push({it:a,startMs:a.startMs,ms:dur(a)});return l;}
/** Starts every sound from [fromMs]; it begins at context time [t0]. Returns a stop function. */
export async function schedule(x,dest,p,fromMs,t0,endMs=1e12){const live=[];
  await Promise.all(sounds(p).map(async s=>{if(s.startMs+s.ms<=fromMs||s.startMs>=endMs)return;let q;try{q=await piece(s.it);}catch(e){console.warn('sound',s.it.name,e);return;}if(!q)return;live.push({s,q});}));
  const at=typeof t0==='function'?t0():t0,nodes=[];
  for(const{s,q}of live){const late=Math.max(0,fromMs-s.startMs)/1000,len=s.ms/1000,begin=at+Math.max(0,s.startMs-fromMs)/1000,n=x.createBufferSource(),g=x.createGain(),v=s.it.volume;n.buffer=q.buf;
    const T=k=>begin+(k-late),lv=k=>{let y=v;const fi=(s.it.fadeIn||0)/1000,fo=(s.it.fadeOut||0)/1000;if(fi&&k<fi)y*=k/fi;if(fo&&k>len-fo)y*=Math.max(0,(len-k)/fo);return y;};
    // two milliseconds at each end, so that a cut does not click
    g.gain.setValueAtTime(0,Math.max(0,begin));g.gain.linearRampToValueAtTime(lv(late+.002),begin+.002);const fi=(s.it.fadeIn||0)/1000,fo=(s.it.fadeOut||0)/1000;if(fi>late)g.gain.linearRampToValueAtTime(lv(Math.min(fi,len)),T(fi));if(fo){if(len-fo>late)g.gain.setValueAtTime(lv(len-fo),T(len-fo));}else g.gain.setValueAtTime(v,T(Math.max(late+.003,len-.003)));g.gain.linearRampToValueAtTime(0,T(len));
    n.connect(effect(x,s.it.snd|0,g,begin));g.connect(dest);n.start(begin,q.off+late,Math.max(0.01,len-late));nodes.push(n,g);}
  return{at,stop:()=>nodes.forEach(n=>{try{n.stop?.();}catch{}n.disconnect();})};}

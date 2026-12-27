// ProCut for Windows: the window, the files, the library. The editor itself is in app/.
const{desktopCapturer,app,BrowserWindow,protocol,ipcMain,dialog,shell,Menu,powerSaveBlocker}=require('electron');
const path=require('path'),fs=require('fs'),fsp=fs.promises,{Readable}=require('stream');
const TEST=process.env.PROCUT_TEST||'';
if(TEST)app.setPath('userData',path.join(TEST,'data'));
protocol.registerSchemesAsPrivileged([{scheme:'app',privileges:{standard:true,secure:true,supportFetchAPI:true,stream:true,corsEnabled:true,codeCache:true}}]);
if(!app.requestSingleInstanceLock())app.quit();
app.commandLine.appendSwitch('force_high_performance_gpu'); // laptops with two graphics cards: the strong one
/* a real graphics card that Chromium does not trust (older ones) is used all the same; a computer without one is left alone. Found out at the first start, used from the next. */const gpuF=()=>path.join(app.getPath('userData'),'graphics.txt');try{if(fs.readFileSync(gpuF(),'utf8')==='use'){app.commandLine.appendSwitch('ignore-gpu-blocklist');app.commandLine.appendSwitch('enable-gpu-rasterization');}}catch{}
app.whenReady().then(()=>setTimeout(async()=>{try{const i=await app.getGPUInfo('basic'),real=(i.gpuDevice||[]).some(d=>d.vendorId&&d.vendorId!==0x1414&&d.vendorId!==0xffff),st=app.getGPUFeatureStatus(),off=/disabled|software/.test(st.gpu_compositing+st.webgl);const was=(()=>{try{return fs.readFileSync(gpuF(),'utf8');}catch{return '';}})();if(!was)fs.writeFileSync(gpuF(),real&&off?'use':'as it is');else if(was==='use'&&off)fs.writeFileSync(gpuF(),'as it is');}catch(e){console.warn(e);}},8000));
app.commandLine.appendSwitch('autoplay-policy','no-user-gesture-required');
app.commandLine.appendSwitch('enable-features','PlatformHEVCDecoderSupport,PlatformHEVCEncoderSupport');

const TYPES={html:'text/html; charset=utf-8',js:'text/javascript; charset=utf-8',mjs:'text/javascript; charset=utf-8',css:'text/css; charset=utf-8',json:'application/json',png:'image/png',jpg:'image/jpeg',jpeg:'image/jpeg',webp:'image/webp',gif:'image/gif',bmp:'image/bmp',avif:'image/avif',svg:'image/svg+xml',ttf:'font/ttf',otf:'font/otf',woff:'font/woff',woff2:'font/woff2',mp4:'video/mp4',m4v:'video/mp4',mov:'video/mp4',mkv:'video/x-matroska',webm:'video/webm',mp3:'audio/mpeg',m4a:'audio/mp4',aac:'audio/aac',wav:'audio/wav',ogg:'audio/ogg',flac:'audio/flac'};
const typeOf=f=>TYPES[path.extname(f).slice(1).toLowerCase()]||'application/octet-stream';
const MEDIA=/\.(mp4|m4v|mov|mkv|webm|avi|3gp|ts|mts|m2ts|mpg|mpeg|mp3|m4a|aac|wav|ogg|opus|flac|jpe?g|png|webp|gif|bmp|avif)$/i;
// only files that the person chose, and the library, may be read by the editor
const allowed=new Set();
const okFile=f=>allowed.has(path.normalize(f))||path.normalize(f).startsWith(path.normalize(root())+path.sep);

async function serve(req){const u=new URL(req.url);let f;
  if(u.pathname==='/media'){f=path.normalize(u.searchParams.get('p')||'');if(!okFile(f))return new Response('no',{status:403});f=real(f);}
  else{f=path.normalize(path.join(__dirname,'app',decodeURIComponent(u.pathname)));if(!f.startsWith(path.join(__dirname,'app')))return new Response('no',{status:403});}
  let st;try{st=await fsp.stat(f);}catch{return new Response('missing',{status:404});}
  const size=st.size,h={'content-type':typeOf(f),'accept-ranges':'bytes','cache-control':u.pathname==='/media'?'no-store':'max-age=3600'},m=/^bytes=(\d*)-(\d*)$/.exec(req.headers.get('range')||'');
  if(!m)return new Response(size?Readable.toWeb(fs.createReadStream(f)):null,{headers:{...h,'content-length':String(size)}});
  let a=m[1]?+m[1]:size-+m[2],b=m[1]&&m[2]?Math.min(+m[2],size-1):size-1;if(a>=size||a<0)return new Response(null,{status:416,headers:{'content-range':`bytes */${size}`}});
  return new Response(Readable.toWeb(fs.createReadStream(f,{start:a,end:b,highWaterMark:1<<20})),{status:206,headers:{...h,'content-length':String(b-a+1),'content-range':`bytes ${a}-${b}/${size}`}});}

// ---- library ----
const setFile=()=>path.join(app.getPath('userData'),'settings.json');
let S=null;function settings(){if(!S){S={limitGB:50,copy:true};try{S={...S,...JSON.parse(fs.readFileSync(setFile(),'utf8'))};}catch{}}return S;}
const keep=()=>{fs.mkdirSync(path.dirname(setFile()),{recursive:true});fs.writeFileSync(setFile(),JSON.stringify(S));};
const root=()=>settings().root||path.join(TEST||app.getPath('videos'),'ProCut Library');
const dir=n=>{const d=path.join(root(),n);fs.mkdirSync(d,{recursive:true});return d;};
const outDir=()=>{const d=settings().out||path.join(TEST||app.getPath('videos'),'ProCut');fs.mkdirSync(d,{recursive:true});return d;};
async function used(){let n=0;for(const d of['Media','Preview'])for(const f of await fsp.readdir(dir(d)).catch(()=>[]))n+=(await fsp.stat(path.join(dir(d),f)).catch(()=>({size:0}))).size;return n;}
const clean=n=>String(n).replace(/[\\/:*?"<>|\x00-\x1f]/g,' ').replace(/[. ]+$/,'').trim().slice(0,90)||'Video';
const h=(n,f)=>ipcMain.handle(n,(e,...a)=>f(...a));
let win;const tell=(n,d)=>win&&!win.isDestroyed()&&win.webContents.send(n,d);

/** Chosen files are usable at once. The copy into the library is made afterwards; until it is there, the original is read in its place. */
const coming=new Map();let copying=null;const real=f=>coming.get(f)?.from||f,cfile=()=>path.join(root(),'copying.json'),cnote=()=>{try{if(coming.size)fs.writeFileSync(cfile(),JSON.stringify([...coming].map(([to,x])=>({to,from:x.from,size:x.size}))));else fs.rmSync(cfile(),{force:true});}catch(e){console.warn(e);}};
async function bring(files){const out=[];/* a folder that was dropped: the files in it */{const l=[];for(const f of files){const st=await fsp.stat(f).catch(()=>null);if(st?.isDirectory())for(const n of(await fsp.readdir(f).catch(()=>[])).sort((a,z)=>a.localeCompare(z,undefined,{numeric:true})))l.push(path.join(f,n));else l.push(f);}files=l;}let n=await used();for(const x of coming.values())n+=x.size;for(const f0 of files){const f=path.normalize(f0);if(!MEDIA.test(f))continue;const st=await fsp.stat(f).catch(()=>null);if(!st||!st.isFile())continue;
    const name=path.basename(f);if(f.startsWith(path.normalize(dir('Media')))||!settings().copy){allowed.add(f);out.push({uri:f,name,size:st.size});continue;}
    const to=path.normalize(path.join(dir('Media'),`${st.size.toString(36)}_${name}`)),there=await fsp.stat(to).catch(()=>null);
    if(coming.has(to)||there&&there.size===st.size){out.push({uri:to,name,size:st.size});continue;}
    if(n+st.size>settings().limitGB*1e9){allowed.add(f);out.push({uri:f,name,size:st.size,full:true});continue;}
    n+=st.size;coming.set(to,{from:f,size:st.size,name});out.push({uri:to,name,size:st.size});}
  cnote();copyAll();return out;}
let calm=false;h('calm',v=>{calm=!!v;});
function copyAll(){return copying??=(async()=>{const tried=new Set();for(;;){const e=[...coming].find(x=>!tried.has(x[0]));if(!e)break;const[to,x]=e;tried.add(to);
    try{const st=await fsp.stat(x.from);let done=0,last=-1;const r=fs.createReadStream(x.from,{highWaterMark:4<<20});r.on('data',b=>{done+=b.length;const p=Math.round(done/st.size*100);if(p>=last+4){last=p;tell('copy',{name:x.name||path.basename(x.from),p,left:coming.size});}});/* while the film plays the disk belongs to it */const slow=new(require('stream').Transform)({highWaterMark:4<<20,async transform(b,_,ok){const t0=Date.now();while(calm&&Date.now()-t0<600000)await new Promise(r=>setTimeout(r,150));ok(null,b);}});await require('stream/promises').pipeline(r,slow,fs.createWriteStream(to+'.part'));await fsp.utimes(to+'.part',st.atime,st.mtime).catch(()=>{});await fsp.rename(to+'.part',to);if(x.gone)await fsp.rm(to,{force:true});coming.delete(to);cnote();}
    catch(err){console.warn('copy',err);await fsp.rm(to+'.part',{force:true}).catch(()=>{});}}
  tell('copy',null);copying=null;if([...coming.keys()].some(k=>!tried.has(k)))copyAll();})();}
app.whenReady().then(()=>{try{for(const x of JSON.parse(fs.readFileSync(cfile(),'utf8')))coming.set(x.to,{from:x.from,size:x.size,name:path.basename(x.from)});if(coming.size)setTimeout(copyAll,3000);}catch{}});
h('pick',async kind=>{const x=kind==='audio'?['mp3','m4a','aac','wav','ogg','opus','flac','mp4','mov','mkv','webm']:kind==='photo'?['png','jpg','jpeg','webp','bmp','gif']:['mp4','mov','m4v','mkv','webm','avi','3gp','ts','mts','mpg','jpg','jpeg','png','webp','bmp','gif','avif','mp3','m4a','aac','wav','ogg','flac'];
  const r=await dialog.showOpenDialog(win,{properties:['openFile','multiSelections'],filters:[{name:kind==='audio'?'Music':kind==='photo'?'Photos':'Videos, photos, music',extensions:x}]});return r.canceled?[]:bring(r.filePaths);});
h('bring',bring);
/** The project that is open now, on the disk at once: after a sudden end the program goes straight back to it. */
h('opened',async id=>{const f=path.join(root(),'open.txt');if(id===undefined)return fsp.readFile(f,'utf8').then(async x=>x&&await readP(pf(x)+'.json')?x:null).catch(()=>null);/* never half written, also when the current fails */try{const d=await fsp.open(f+'.tmp','w');try{await d.writeFile(String(id));await d.sync().catch(()=>{});}finally{await d.close();}await fsp.rename(f+'.tmp',f);}catch{await fsp.writeFile(f,String(id)).catch(()=>{});}});
/** Are two files the same inside? Looked at in five places of the file, so it is quick for a long video too. */
h('alike',async(a,b)=>{const look=async u=>{const f=path.normalize(u);if(!okFile(f)&&!coming.has(f))return null;const fd=await fsp.open(real(f),'r');try{const{size}=await fd.stat(),o=[Buffer.from(String(size))],n=65536;for(const k of[0,.25,.5,.75,1]){const x=Buffer.alloc(n),r=await fd.read(x,0,n,Math.max(0,Math.floor((size-n)*k)));o.push(x.subarray(0,r.bytesRead));}return Buffer.concat(o);}finally{await fd.close();}};
  try{const x=await look(a),y=await look(b);return!!x&&!!y&&x.equals(y);}catch{return false;}});
h('textFile',async kind=>{const cube=kind==='cube',r=await dialog.showOpenDialog(win,{properties:['openFile'],filters:[cube?{name:'Colour table (LUT)',extensions:['cube']}:{name:'Subtitles',extensions:['srt','vtt','txt']}]});if(r.canceled)return null;const f=r.filePaths[0];if((await fsp.stat(f)).size>8e7)return null;const text=await fsp.readFile(f,'utf8');return cube?{name:path.basename(f).replace(/\.cube$/i,''),text}:text;});

const pf=id=>{if(!/^[a-z0-9]+$/.test(id))throw new Error('id');return path.join(dir('Projects'),id);};
const readP=async f=>{const one=async f=>{try{const p=JSON.parse(await fsp.readFile(f,'utf8'));return p&&typeof p==='object'?p:null;}catch{return null;}};return await one(f)||(f.endsWith('.json')?await one(f.slice(0,-5)+'.bak'):null);};
const allP=async()=>{const o=[];for(const f of await fsp.readdir(dir('Projects')))if(f.endsWith('.json')){const p=await readP(path.join(dir('Projects'),f));if(p)o.push(p);}return o;};
const uris=p=>new Set([...(p.media||[]).map(m=>m.uri),...p.clips.map(c=>c.uri),...p.layers.map(c=>c.uri),...[...p.clips,...p.layers].flatMap(c=>c.sc?[...c.sc.photos.map(q=>q.uri),c.sc.bg?.uri].filter(Boolean):[]),...p.audio.map(c=>c.uri),...p.overs.map(o=>o.uri).filter(Boolean)]);
h('projects',async()=>{const o=[];for(const p of await allP()){let size=0;for(const u of uris(p))if(!u.startsWith('a/'))size+=(await fsp.stat(real(path.normalize(u))).catch(()=>({size:0}))).size;let pic='';try{pic='data:image/jpeg;base64,'+(await fsp.readFile(pf(p.id)+'.jpg')).toString('base64');}catch{}o.push({id:p.id,name:p.name,updated:p.updated,ms:p.ms||0,ratio:p.ratio,size,pic});}return o.sort((a,b)=>b.updated-a.updated);});
h('load',async id=>{const p=await readP(pf(id)+'.json');if(!p)return null;p.missing=[];for(const u of uris(p))if(!u.startsWith('a/')){if(fs.existsSync(real(path.normalize(u))))allowed.add(path.normalize(u));else p.missing.push(u);}return p;});
/** Written to the disk for certain before it takes the place of the old one, and the one before is kept: a power cut or a sudden log-out cannot lose the work. One after the other. */
const lineS=new Map(),bakT=new Map();const safeSave=async(f,t)=>{const fd=await fsp.open(f+'.tmp','w');try{await fd.writeFile(t);await fd.sync().catch(()=>{});}finally{await fd.close();}if(Date.now()-(bakT.get(f)||0)>60000){bakT.set(f,Date.now());if(await readP(f+'.json'))await fsp.copyFile(f+'.json',f+'.bak').catch(()=>{});}await fsp.rename(f+'.tmp',f+'.json');};
h('save',async(p,pic)=>{const f=pf(p.id),t=JSON.stringify(p),q=(lineS.get(f)||Promise.resolve()).catch(()=>{}).then(()=>safeSave(f,t));lineS.set(f,q);await q;if(pic)await fsp.writeFile(f+'.jpg',Buffer.from(pic.split(',')[1],'base64'));});
// music the person has put into categories: kept for every project
const mfile=()=>path.join(root(),'mymusic.json'),mread=async()=>{try{return JSON.parse(await fsp.readFile(mfile(),'utf8'));}catch{return[];}};
h('music',async l=>{if(Array.isArray(l)){const q=l.filter(x=>x&&typeof x.uri==='string'&&typeof x.name==='string').slice(0,5000).map(x=>({uri:x.uri,name:String(x.name).slice(0,200),srcMs:+x.srcMs||0,cat:String(x.cat||'').slice(0,60)}));await fsp.writeFile(mfile()+'.t',JSON.stringify(q));await fsp.rename(mfile()+'.t',mfile());return q;}return(await mread()).filter(x=>fs.existsSync(real(path.normalize(x.uri))));});
h('remove',async id=>{const p=await readP(pf(id)+'.json');await fsp.rm(pf(id)+'.json',{force:true});await fsp.rm(pf(id)+'.bak',{force:true});await fsp.rm(pf(id)+'.jpg',{force:true});if(!p)return;const still=new Set((await allP()).flatMap(q=>[...uris(q)].map(path.normalize)));for(const x of await mread())still.add(path.normalize(x.uri));for(const u of uris(p)){const f=path.normalize(u);if(f.startsWith(path.normalize(dir('Media'))+path.sep)&&!still.has(f)){const c=coming.get(f);if(c)c.gone=true;await fsp.rm(f,{force:true});}}});
/** Every folder where finished films were saved. */
const outs=()=>[...new Set([outDir(),...(settings().outs||[])])];
h('videos',async()=>{const o=[];for(const d of outs())for(const f of await fsp.readdir(d).catch(()=>[])){if(!/\.(mp4|mov|mp3|m4a|wav)$/i.test(f))continue;const full=path.join(d,f);if(d!==outDir()&&!(settings().done||[]).includes(full))continue;const s=await fsp.stat(full).catch(()=>null);if(!s)continue;allowed.add(path.normalize(full));o.push({path:full,uri:full,name:f,size:s.size,time:s.mtimeMs});}return o.sort((a,b)=>b.time-a.time);});
/** Asks where the finished film goes. The folder is offered again the next time. */
const granted=new Set();
h('askSave',async(name,ext)=>{const last=settings().last,d=last&&fs.existsSync(last)?last:outDir(),b=clean(name);let f=path.join(d,`${b}.${ext}`);for(let i=2;fs.existsSync(f);i++)f=path.join(d,`${b} ${i}.${ext}`);const r=await dialog.showSaveDialog(win,{title:'Save the film',buttonLabel:'Save here',defaultPath:f,filters:[{name:ext.toUpperCase(),extensions:[ext]}],properties:['createDirectory','showOverwriteConfirmation']});if(r.canceled||!r.filePath)return null;let q=path.normalize(r.filePath);if(path.extname(q).toLowerCase()!=='.'+ext)q+='.'+ext;granted.add(q);allowed.add(q);const o=path.dirname(q);S={...settings(),last:o,outs:[...new Set([...(settings().outs||[]),o])].slice(-30),done:[...new Set([...(settings().done||[]),q])].slice(-200)};keep();let free=0;try{const x=await fsp.statfs(o);free=x.bavail*x.bsize;}catch{}return{path:q,free};});
h('info',async()=>({...settings(),root:root(),out:outDir(),used:await used(),free:(await fsp.statfs(root())).bavail*(await fsp.statfs(root())).bsize,version:app.getVersion()}));
h('set',s=>{S={...settings(),...Object.fromEntries(Object.entries(s).filter(([k])=>['limitGB','copy','out'].includes(k)))};keep();});
h('folder',async()=>{const r=await dialog.showOpenDialog(win,{properties:['openDirectory','createDirectory'],defaultPath:outDir()});if(r.canceled)return null;S={...settings(),out:r.filePaths[0],last:r.filePaths[0]};keep();return r.filePaths[0];});
h('show',f=>okFile(f)?shell.showItemInFolder(path.normalize(f)):shell.openPath(outDir()));
h('open',f=>okFile(f)&&/\.(mp4|mov|mp3|m4a|wav)$/i.test(f)?shell.openPath(path.normalize(f)):null);
h('trash',async f=>{if(okFile(f)&&(path.normalize(f).startsWith(path.normalize(outDir()))||(settings().done||[]).includes(path.normalize(f))))await shell.trashItem(path.normalize(f));});

// ---- fonts ----
const FONT=/\.(ttf|otf|ttc)$/i;
// families that come with Anu Script Manager
const ANU=/^(anu|aaradhana|abhilasha|ajantha|akshara|amrutha|anjali|anusha|apoorva|apurupa|ashwini|avanthi|bapu|bhar?ghava|bhavya|brahma|chandrascript|charitha|deepika|dharani|dingbits|geetha|gowthami|harsha|hiranya|jyothi|kalaanjali|keerthi|kranthi|kusuma|maanasa|madhubala|meenascript|mohini|natyamayuri|neelima|padmini|pallavi|prabhava|pragathi|praveena|preethi|pridhvi|priyaanka|rachana|ramana ?(brush|script)|ravali|reshma|rohini|saagari|sanghavi|sowmya|sravya|srujana|suchithra|sujatha|suneetha|supriya|tejafont|telugu ?numbers|thripura|udayam|vaibhav|vasantha|vasundhara|veenaa|vikaas)/i;
/** Family, style and whether it knows Telugu, read from the file itself. */
async function fontInfo(f){const h=await fsp.open(f,'r');try{const rd=async(at,n)=>{const b=Buffer.alloc(n);const{bytesRead}=await h.read(b,0,n,at);return b.subarray(0,bytesRead);};let at=0,b=await rd(0,16);if(b.toString('latin1',0,4)==='ttcf'){at=b.readUInt32BE(12);b=await rd(at,12);}const n=b.readUInt16BE(4),d=await rd(at+12,n*16),T={};for(let i=0;i<n;i++)T[d.toString('latin1',i*16,i*16+4)]=[d.readUInt32BE(i*16+8),d.readUInt32BE(i*16+12)];if(!T.name||!T.cmap)return null;
    const N=await rd(T.name[0],Math.min(T.name[1],1<<17)),c=N.readUInt16BE(2),so=N.readUInt16BE(4),get=id=>{let r='';for(let i=0;i<c;i++){const o=6+i*12;if(N.readUInt16BE(o+6)!==id)continue;const p=N.readUInt16BE(o),lang=N.readUInt16BE(o+4),len=N.readUInt16BE(o+8),q=so+N.readUInt16BE(o+10),s=N.subarray(q,q+len),v=p===1?s.toString('latin1'):Buffer.from(s.subarray(0,len&~1)).swap16().toString('utf16le');if(p===3&&lang===0x409)return v;if(!r||p===3)r=v;}return r.replace(/\0/g,'').trim();};
    const C=await rd(T.cmap[0],Math.min(T.cmap[1],1<<18)),k=C.readUInt16BE(2);let te=false,sym=false,uni=false;for(let i=0;i<k&&!te;i++){if(C.readUInt16BE(4+i*8)===3){if(C.readUInt16BE(6+i*8)===0)sym=true;else uni=true;}const o=C.readUInt32BE(4+i*8+4);if(o+14>C.length)continue;const m=C.readUInt16BE(o);if(m===4){const s=C.readUInt16BE(o+6)/2;for(let j=0;j<s;j++){const e=o+14+j*2,g=e+s*2+2;if(g+2>C.length)break;if(C.readUInt16BE(e)>=0xC05){te=C.readUInt16BE(g)<=0xC05;break;}}}else if(m===12){const g=C.readUInt32BE(o+12);for(let j=0;j<g;j++){const e=o+16+j*12;if(e+8>C.length)break;if(C.readUInt32BE(e+4)>=0xC05){te=C.readUInt32BE(e)<=0xC05;break;}}}}
    const family=get(1);const by=[0,7,8,9,10,11,13].map(get).join(' ');return family?{family,style:get(2),anu:!te&&(/\banu\b|anu ?(graphics|fonts|script)/i.test(by)||ANU.test(family)||/[\\/][^\\/]*(\banu|script ?manager)[^\\/]*[\\/]/i.test(f)),te,sym:sym&&!uni,path:f}:null;}finally{await h.close();}}
const fontsIn=async(d,deep)=>{const o=[];for(const e of await fsp.readdir(d,{withFileTypes:true}).catch(()=>[])){const f=path.join(d,e.name);if(e.isDirectory()){if(deep>0)o.push(...await fontsIn(f,deep-1));}else if(FONT.test(e.name))o.push(f);}return o;};
const readFonts=async(l,installed)=>{const o=[];for(const f of l){try{const i=await fontInfo(f);if(i){allowed.add(path.normalize(f));o.push({...i,installed});}}catch{}}return o;};
const fontFile=()=>path.join(app.getPath('userData'),'fonts.json');let sysF=null;h('sysFonts',async()=>{if(TEST||sysF)return readSys();let old=null;try{old=JSON.parse(await fsp.readFile(fontFile(),'utf8'));}catch{}const now=()=>readSys().then(l=>{fsp.writeFile(fontFile(),JSON.stringify(l)).catch(()=>{});return l;});if(!old?.length)return now();for(const x of old)if(x.path)allowed.add(path.normalize(x.path));setTimeout(()=>now().catch(()=>{}),15000);return old.filter(x=>!x.path||fs.existsSync(x.path));});
const readSys=()=>(sysF??=(async()=>{const win1=path.join(process.env.WINDIR||'C:\\Windows','Fonts'),inst=new Set([...await fontsIn(win1,0),...await fontsIn(path.join(process.env.LOCALAPPDATA||'','Microsoft\\Windows\\Fonts'),0)]);
  // fonts that Windows was told about but that lie in another folder
  for(const k of['HKLM','HKCU'])await new Promise(r=>require('child_process').execFile('reg',['query',k+'\\SOFTWARE\\Microsoft\\Windows NT\\CurrentVersion\\Fonts'],{windowsHide:true,maxBuffer:1<<24},(e,s)=>{for(const m of String(s||'').matchAll(/REG_SZ\s+([A-Za-z]:\\[^\r\n]+\.(?:ttf|otf|ttc))/gi))inst.add(m[1].trim());r();}));
  // Anu Script Manager can keep its fonts in its own folder
  const own=[];for(const b of[process.env.ProgramFiles,process.env['ProgramFiles(x86)'],'C:\\',process.env.PUBLIC].filter(Boolean))for(const e of await fsp.readdir(b,{withFileTypes:true}).catch(()=>[]))if(e.isDirectory()&&/\banu|script ?manager/i.test(e.name))own.push(...await fontsIn(path.join(b,e.name),4));
  // where its shortcut points to, and where Windows says it is installed
  const ps=c=>new Promise(r=>require('child_process').execFile('powershell.exe',['-NoProfile','-NonInteractive','-Command','[Console]::OutputEncoding=[Text.Encoding]::UTF8;'+c],{windowsHide:true,maxBuffer:1<<24,timeout:20000},(e,s)=>r(String(s||'').split(/\r?\n/).map(x=>x.trim()).filter(Boolean))));
  const[dirs,fam]=await Promise.all([ps("$s=New-Object -ComObject WScript.Shell;foreach($d in [Environment]::GetFolderPath('Desktop'),[Environment]::GetFolderPath('CommonDesktopDirectory'),[Environment]::GetFolderPath('Programs'),[Environment]::GetFolderPath('CommonPrograms')){if($d){Get-ChildItem $d -Filter *.lnk -Recurse -ErrorAction SilentlyContinue|?{$_.Name -match 'anu|script manager'}|%{Split-Path ($s.CreateShortcut($_.FullName).TargetPath)}}};Get-ItemProperty 'HKLM:\\Software\\Microsoft\\Windows\\CurrentVersion\\Uninstall\\*','HKLM:\\Software\\WOW6432Node\\Microsoft\\Windows\\CurrentVersion\\Uninstall\\*','HKCU:\\Software\\Microsoft\\Windows\\CurrentVersion\\Uninstall\\*' -ErrorAction SilentlyContinue|?{$_.DisplayName -match '\\banu\\b|script manager' -and $_.InstallLocation}|%{$_.InstallLocation}"),ps("Add-Type -AssemblyName System.Drawing;(New-Object System.Drawing.Text.InstalledFontCollection).Families|%{$_.Name}")]);
  for(const d of new Set(dirs))if(/^[a-z]:\\[^\\]/i.test(d)&&!/^[a-z]:\\windows/i.test(d))own.push(...await fontsIn(d,4));
  const a=await readFonts([...inst],true),names=new Set(a.map(x=>x.family+x.style)),o=[...a,...(await readFonts([...new Set(own)],false)).filter(x=>!names.has(x.family+x.style)).map(x=>({...x,anu:!x.te}))],have=new Set(o.map(x=>x.family.toLowerCase()));
  // fonts that a program has put into Windows only for now have no file here, but they can be used by name
  return[...o,...fam.filter(n=>!have.has(n.toLowerCase())).map(n=>({family:n,style:'Regular',te:false,sym:false,path:'',installed:true,anu:ANU.test(n)}))];})().catch(e=>{sysF=null;throw e;}));
const keepFonts=async l=>{const o=[];for(const f of l){if(!FONT.test(f))continue;try{if(!await fontInfo(f))continue;const to=path.join(dir('Fonts'),clean(path.basename(f)));await fsp.copyFile(f,to);o.push(...await readFonts([to],false));}catch(e){console.warn(e);}}return o;};
h('addFont',async()=>{const r=await dialog.showOpenDialog(win,{title:'Add fonts',properties:['openFile','multiSelections'],filters:[{name:'Fonts',extensions:['ttf','otf','ttc']}]});return r.canceled?[]:keepFonts(r.filePaths);});h('dropFont',keepFonts);
h('myFonts',async()=>readFonts(await fontsIn(dir('Fonts'),0),false));

// ---- writing finished files ----
const open=new Map();let fid=0,block=null;
h('freeName',(name,ext)=>{const b=clean(name);let f=path.join(outDir(),`${b}.${ext}`);for(let i=2;fs.existsSync(f);i++)f=path.join(outDir(),`${b} ${i}.${ext}`);return f;});
h('saveStart',async f=>{if(f.startsWith('lib:')){f=path.join(dir('Media'),Date.now().toString(36)+'_'+clean(f.slice(4,-4))+f.slice(-4));}else if(f.startsWith('pre:'))f=await preOf(f.slice(4));else f=path.normalize(f);if(!(granted.has(f)||f.startsWith(path.normalize(dir('Preview'))+path.sep)||f.startsWith(path.normalize(outDir())+path.sep)||f.startsWith(path.normalize(dir('Media'))+path.sep))||!/\.(mp4|mov|mp3|m4a|wav|jpg|png|srt|cube)$/i.test(f))throw new Error('place');const t=f+'.part';const fd=await fsp.open(t,'w');const id=++fid;open.set(id,{fd,t,f});block??=powerSaveBlocker.start('prevent-app-suspension');return{id,path:f};});
h('saveWrite',async(id,pos,data)=>{const o=open.get(id);const b=Buffer.from(data.buffer,data.byteOffset,data.byteLength);let n=0;while(n<b.length)n+=(await o.fd.write(b,n,b.length-n,pos+n)).bytesWritten;});
h('saveEnd',async(id,ok)=>{const o=open.get(id);if(!o)return;open.delete(id);await o.fd.close();if(ok){await fsp.rename(o.t,o.f);allowed.add(o.f);}else await fsp.rm(o.t,{force:true});if(!open.size&&block!=null){powerSaveBlocker.stop(block);block=null;}});
// light copies of videos for the preview
const preOf=async u=>{const f=path.normalize(u),s=await fsp.stat(real(f));if(!okFile(f))throw new Error('place');return path.join(dir('Preview'),require('crypto').createHash('md5').update(f+s.size+(f.startsWith(path.normalize(dir('Media'))+path.sep)?'':Math.round(s.mtimeMs))).update('v2').digest('hex').slice(0,22)+'.mp4');};
h('preview',async u=>{const f=await preOf(u),s=await fsp.stat(f).catch(()=>null);if(s)fsp.utimes(f,new Date(),new Date()).catch(()=>{});return{path:f,ready:!!s};});
/** What was once worked out for a file (small pictures, sound waves) is kept on the disk, so that a project opens at once the next time. */
const cacheF=async(u,k)=>{if(!/^[a-z]$/.test(k))throw new Error('kind');return u.startsWith('a/')?path.join(dir('Preview'),require('crypto').createHash('md5').update(u).digest('hex').slice(0,22)+'.'+k+'.dat'):(await preOf(u)).slice(0,-4)+'.'+k+'.dat';};
h('cacheGet',async(u,k)=>{try{const f=await cacheF(u,k),b=await fsp.readFile(f),n=new Date();fsp.utimes(f,n,n).catch(()=>{});return b;}catch{return null;}});
h('cachePut',async(u,k,b)=>{try{const f=await cacheF(u,k);if(b.byteLength>4e7)return false;await fsp.writeFile(f+'.part',Buffer.from(b));await fsp.rename(f+'.part',f);return true;}catch{return false;}});
app.whenReady().then(async()=>{for(const n of await fsp.readdir(dir('Preview')).catch(()=>[])){const f=path.join(dir('Preview'),n),s=await fsp.stat(f).catch(()=>null);if(s&&(n.endsWith('.part')||Date.now()-s.mtimeMs>30*864e5))await fsp.rm(f,{force:true});}});
h('snapshot',async(name,data)=>{let f=path.join(outDir(),clean(name)+'.png');for(let i=2;fs.existsSync(f);i++)f=path.join(outDir(),`${clean(name)} ${i}.png`);await fsp.writeFile(f,Buffer.from(data));allowed.add(f);return f;});
h('bar',c=>{if(/^#[0-9a-f]{6}$/i.test(c))try{win.setTitleBarOverlay({color:c,symbolColor:'#C9CCD3',height:46});}catch{}});
h('win',w=>{if(w==='min')win.minimize();if(w==='max')win.isMaximized()?win.unmaximize():win.maximize();if(w==='close')win.close();if(w==='full')win.setFullScreen(!win.isFullScreen());});
h('testDone',(code,text)=>{if(!TEST)return;fs.writeFileSync(path.join(TEST,'result.txt'),text);app.exit(code);});
h('testShot',async n=>{if(!TEST)return;const i=await win.webContents.capturePage();fs.writeFileSync(path.join(TEST,n+'.png'),i.toPNG());});

let sure=false,ct;
// a small window that is there at once, while the editor gets ready behind it
let splash=null;const born=Date.now();if(!TEST)app.whenReady().then(()=>{splash=new BrowserWindow({width:640,height:380,frame:false,resizable:false,maximizable:false,minimizable:false,skipTaskbar:false,show:false,backgroundColor:'#0D1216',title:'ProCut',icon:path.join(__dirname,'app/a/icon.png'),webPreferences:{sandbox:true,contextIsolation:true}});splash.once('ready-to-show',()=>splash?.show());splash.loadFile(path.join(__dirname,'app/welcome.html'),{query:{v:app.getVersion()}});splash.on('closed',()=>splash=null);});
let shown=false;function reveal(){if(shown||!win||win.isDestroyed())return;shown=true;setTimeout(()=>{if(win.isDestroyed())return;if(!TEST)win.maximize();win.show();win.focus();setTimeout(()=>{splash?.destroy();splash=null;},120);},TEST?0:Math.max(0,1100-(Date.now()-born)));}
h('up',()=>reveal());
app.whenReady().then(()=>{protocol.handle('app',serve);Menu.setApplicationMenu(null);
  win=new BrowserWindow({width:1440,height:900,minWidth:1080,minHeight:680,show:false,backgroundColor:'#0E0F12',title:'ProCut',icon:path.join(__dirname,'app/a/icon.png'),titleBarStyle:'hidden',titleBarOverlay:{color:'#0E0E10',symbolColor:'#C9CCD3',height:53},
    webPreferences:{preload:path.join(__dirname,'preload.js'),contextIsolation:true,nodeIntegration:false,sandbox:true,backgroundThrottling:false}});
  win.once('ready-to-show',()=>{if(TEST)reveal();else setTimeout(reveal,9000);});
  win.webContents.setWindowOpenHandler(()=>({action:'deny'}));win.webContents.on('will-navigate',e=>e.preventDefault());
  /* only after Record the screen was pressed */win.webContents.session.setDisplayMediaRequestHandler((q,cb)=>desktopCapturer.getSources({types:['screen']}).then(l=>cb(l[0]?{video:l[0],audio:process.platform==='win32'?'loopback':undefined}:{})).catch(()=>cb({})));
  win.webContents.session.setPermissionRequestHandler((w,p,cb)=>cb(['media','display-capture','fullscreen','clipboard-read','clipboard-sanitized-write'].includes(p)));
  win.webContents.on('before-input-event',(e,i)=>{if(i.type==='keyDown'&&i.key==='F12')win.webContents.toggleDevTools();});
  if(TEST){win.webContents.on('console-message',e=>fs.appendFileSync(path.join(TEST,'console.log'),`${e.level}: ${e.message}\n`));win.webContents.on('render-process-gone',(e,d)=>{fs.appendFileSync(path.join(TEST,'console.log'),'GONE '+JSON.stringify(d));app.exit(9);});for(const f of(process.env.PROCUT_FILES||'').split('|'))if(f)allowed.add(path.normalize(f));}
  /* the editor itself broke down: it starts again by itself, in the same project at the same place. Not more than three times in a minute */
  if(!TEST){const at=[];const again=()=>{const n=Date.now();while(at.length&&n-at[0]>60000)at.shift();if(sure||win.isDestroyed()||at.push(n)>3)return false;win.webContents.reload();return true;};win.webContents.on('render-process-gone',(e,d)=>{if(d.reason!=='clean-exit')setTimeout(again,300);});h('again',again);}
  // the editor saves first, then the window closes
  /* Windows is shutting down or logging out: never stand in the way, only write the last change */for(const n of['query-session-end','session-end'])win.on(n,()=>{sure=true;tell('closing');});
  win.on('close',e=>{if(sure||TEST)return;e.preventDefault();tell('closing');clearTimeout(ct);ct=setTimeout(()=>{sure=true;win.close();},2500);});h('closeNow',()=>{sure=true;win.close();});h('closeWait',()=>clearTimeout(ct));
  win.loadURL('app://procut/index.html'+(TEST?'?'+(process.env.PROCUT_SHORT?'short=1&':'')+'test='+encodeURIComponent(process.env.PROCUT_FILES||''):''));});
app.on('second-instance',()=>{if(win&&shown){if(win.isMinimized())win.restore();win.focus();}});
// a copy that is under way is finished first, without a window
app.on('window-all-closed',async()=>{if(copying&&!TEST)await copying.catch(()=>{});app.quit();});

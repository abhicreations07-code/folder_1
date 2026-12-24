// Fonts: the ones of the app, the ones of this computer, and files the person adds.
import D from './data.js';
import{legacy,symbol,anu}from'./text.js';
const TE=[['GoogleSans','Google Sans'],['GoogleSansBold','Google Sans Bold'],['Vajram'],['Pothana','Pothana 2000'],['Vemana','Vemana 2000'],['Lohit','Lohit Telugu'],['TiroTeluguItalic','Tiro Telugu Italic'],['NotoTeluguLight','Noto Telugu Light'],['AnekTeluguLight','Anek Telugu Light'],['ChathuraLight','Chathura Light'],['NATS'],['AnekTeluguBlack','Anek Telugu Black'],['AnekTeluguNarrow','Anek Telugu Narrow'],['AnekTeluguWide','Anek Telugu Wide'],['NotoTeluguBlack','Noto Telugu Black'],['NotoSerifTeluguBlack','Noto Serif Telugu Black'],['NotoSerifTeluguLight','Noto Serif Telugu Light'],['BalooTammuduHeavy','Baloo Tammudu Heavy'],['ChathuraHeavy','Chathura Heavy'],['HindGunturLight','Hind Guntur Light']];
const EN='Inter,Manrope,DMSerifDisplay,CormorantGaramond,Italiana,JosefinSans,Allura,AlexBrush,Parisienne,Sacramento,PinyonScript,Tangerine,KaushanScript,ArchivoBlack,LeagueSpartan,Syne,FjallaOne,Teko,BarlowCondensed,CinzelDecorative,Forum,BodoniModa,YesevaOne,Monoton,Orbitron,SpecialElite,Caveat,AmaticSC,Staatliches,Unbounded,SpaceGrotesk,Italianno,PlayfairBlack,Sora,Gloock,MarckScript,MonsieurLaDoulaise,PetitFormalScript,Limelight,Bungee,PermanentMarker'.split(',');
const nice=f=>f.replace(/-Bold$/,'').replace(/2$/,' 2').replace(/([a-z])([A-Z])/g,'$1 $2').replace(/^DMSerif/,'DM Serif ').replace(/ +/g,' ');
const kind={Allura:1,AlexBrush:1,Parisienne:1,Sacramento:1,PinyonScript:1,Tangerine:1,KaushanScript:1,Caveat:1,AmaticSC:1,Italianno:1,MarckScript:1,MonsieurLaDoulaise:1,PetitFormalScript:1,PermanentMarker:1,Pacifico:1,Dancing:1,GreatVibes:1,Lobster:1,Satisfy:1};
/** {f: name for drawing, n: shown name, g: group, te: knows Telugu} */
export const FONTS=[...D.fonts.filter(([,n])=>/[\u0C00-\u0C7F]/.test(n)).map(([f])=>({f,n:nice(f),g:'Telugu',te:true})),...TE.map(([f,n])=>({f,n:n||f,g:'Telugu',te:true})),...[...D.fonts.filter(([,n])=>!/[\u0C00-\u0C7F]/.test(n)).map(x=>x[0]),...EN].map(f=>({f,n:nice(f),g:kind[f]?'Handwriting':'English'}))];
for(const x of FONTS)document.fonts.add(new FontFace(x.f,`url(a/fonts/${x.f}.ttf)`));
if(!FONTS.some(x=>x.f==='NotoTelugu'))document.fonts.add(new FontFace('NotoTelugu','url(a/fonts/NotoTelugu.ttf)'));
document.fonts.load('20px NotoTelugu','అ');
for(const f of['ProLatin','ProProbe']){const x=new FontFace(f,`url(a/fonts/${f}.ttf)`);document.fonts.add(x);x.load().catch(()=>{});}
export const mine=[];export const system=[];let sysP=null;
const seen=new Map();
async function own(api,l,g){const bad=[];for(const x of l){const f='my_'+x.family.replace(/["\\]/g,'')+(x.style&&!/^(regular|normal|book)$/i.test(x.style)?' '+x.style:'');if(seen.has(f))continue;const u=api.fontUrl?.(x.path)||api.url(x.path),ff=new FontFace(f,`url("${u}")`);try{await ff.load();document.fonts.add(ff);const e={f,n:f.slice(3),g,te:x.te,anu:x.anu,path:x.path};seen.set(f,e);(g==='My fonts'?mine:system).push(e);if(!x.te)legacy.add(f);if(x.sym)symbol.add(f);if(x.anu)anu.add(f);}catch(e){bad.push(x.family);console.warn('font',x.family,e?.message);}}return bad;}
/** Fonts that were added before. */
export const loadMine=async api=>own(api,await api.myFonts?.()||[],'My fonts');
export async function addFonts(api,files){const l=await(files?api.dropFont(files):api.addFont());return l.length?{n:l.length,bad:await own(api,l,'My fonts')}:null;}
/** Every font that is installed on this computer, Anu fonts too. */
export function loadSystem(api){return sysP??=(async()=>{const l=await api.sysFonts?.()||[],by=new Set();for(const x of l){if(!x.installed||by.has(x.family))continue;by.add(x.family);system.push({f:x.family,n:x.family,g:'This computer',te:x.te,anu:x.anu});if(!x.te)legacy.add(x.family);if(x.sym)symbol.add(x.family);if(x.anu)anu.add(x.family);}await own(api,l.filter(x=>!x.installed),'This computer');system.sort((a,b)=>(b.anu?1:0)-(a.anu?1:0)||(b.te?1:0)-(a.te?1:0)||a.n.localeCompare(b.n));return system;})();}
export const info=f=>FONTS.find(x=>x.f===f)||mine.find(x=>x.f===f)||system.find(x=>x.f===f);
/** Waits until the fonts of a project are there. */
export const ready=p=>Promise.all([...new Set([...p.overs.map(o=>o.font),...([...p.clips,...p.layers].some(c=>c.sc)?['Dancing','LakkiReddy']:[])])].map(f=>document.fonts.load(`40px "${f}"`,'అAa').catch(()=>{})));

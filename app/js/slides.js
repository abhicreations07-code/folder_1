// Slideshow in the manner of After Effects: every photo fills the screen, the camera moves slowly, and light and particles take their colours from the photo itself.
import{shot,dur,aspect}from'./model.js';
const FILM=['p_b_focus','p_b_warm','p_b_breathe','p_b_glow','p_b_left','p_b_sun','p_b_zoom','p_b_rack'],WED=['p_b_glow','p_b_warm','w_bokeh','p_b_focus','p_b_sun','w_glow'];
/** n name, g group, d words, tr transitions, ms their time, fx particles or light, k how strong, look, music, sec seconds, mv camera movements (1 closer, 2 away, 3 left, 4 right, 5 up). */
export const SLIDES=[
{n:'Automatic',g:'Cinematic',d:'Slow camera, soft light, cinematic blur',tr:FILM,ms:1500,fx:142,k:.85,look:'Cinema hall',music:'ic_gnapakalu',sec:5,mv:[1,2,3,1,4,5]},
{n:'Photo to dust',g:'Cinematic',d:'Each photo blows away like sand and shows the next one',tr:['p_particles'],ms:2600,fx:142,k:1,look:'Cinema hall',music:'ic_shikharam',sec:5.4,mv:[1,2]},
{n:'Cinema film',g:'Cinematic',d:'Slow camera, soft dissolves',tr:['p_b_focus','p_film','p_b_breathe','p_b_mist'],ms:1500,fx:142,k:.45,look:'Cinema hall',music:'ic_neeli_meghalu',sec:5.2,mv:[1,3,2,4]},
{n:'Light and lens',g:'Cinematic',d:'Lens flares and moving light',tr:['p_b_sun','p_b_ana','p_b_warm','p_b_prism'],ms:1400,fx:130,k:.7,look:'Cinema hall',music:'ic_kottha_udayam',sec:4.8,mv:[1,4,2,3]},
{n:'Trailer',g:'Cinematic',d:'Strong and dark, embers in the air',tr:['p_b_shadow','p_b_zoom','p_flash','p_b_ana'],ms:1000,fx:127,k:.8,look:'Blockbuster',music:'ic_vijayam',sec:3.8,mv:[1,1,2]},
{n:'Royal wedding',g:'Wedding',d:'Golden dust and warm light',tr:WED,ms:1700,fx:118,k:.75,look:'Royal wedding',music:'ic_muhurtham',sec:5.2,mv:[1,2,3,4]},
{n:'Rose petals',g:'Wedding',d:'Petals fall over every photo',tr:['w_petals','p_b_glow','p_b_focus'],ms:1600,fx:117,k:.7,look:'Royal wedding',music:'ic_aasirvadam',sec:5.2,mv:[1,2]},
{n:'Golden bokeh',g:'Wedding',d:'Soft round lights',tr:['w_bokeh','p_b_rack','p_b_glow'],ms:1700,fx:116,k:.6,look:'Royal wedding',music:'ic_saptapadi',sec:5.6,mv:[1,2,5]},
{n:'Haldi colours',g:'Wedding',d:'Bright, yellow and lively',tr:['p_b_sun','w_petals','p_b_warm','p_b_glow'],ms:1200,fx:29,k:.6,look:'Haldi gold',music:'ic_pelli_sandadi',sec:4.2,mv:[1,3,2,4]},
{n:'Memories',g:'Moods',d:'Old film and light leaks',tr:['p_b_warm','p_leak','p_b_dream'],ms:1500,fx:104,k:.6,look:'Old memories',music:'ic_amma',sec:5.2,mv:[1,2]},
{n:'Travel',g:'Moods',d:'Fresh colours, smooth moves',tr:['p_b_left','p_b_zoom','p_b_up','p_b_right'],ms:1000,fx:142,k:.5,look:'Travel blue',music:'ic_parugu',sec:4,mv:[1,3,4,2]},
{n:'Festival',g:'Moods',d:'Gold dust and sparkle',tr:['p_b_glow','w_sparkle','p_b_zoom','p_b_sun'],ms:1100,fx:29,k:.65,look:'Natural',music:'ic_sankranti',sec:4,mv:[1,2,3,4]},
{n:'Birthday',g:'Moods',d:'Confetti',tr:['p_b_glow','w_sparkle','p_b_turn'],ms:1000,fx:26,k:.7,look:'Bright creator',music:'ic_allari',sec:4,mv:[1,2]},
{n:'Devotion',g:'Moods',d:'Rays of light, slow and calm',tr:['p_b_sun','p_b_dream','w_glow','p_b_focus'],ms:1700,fx:108,k:.6,look:'Haldi gold',music:'ic_suprabhatam',sec:5.6,mv:[1,2]},
{n:'Fast beat',g:'Moods',d:'Quick cuts on the beat, for reels',tr:['p_snap','p_flash','p_shake','p_spinzoom'],ms:420,fx:142,k:.4,look:'Blockbuster',music:'ic_entry',sec:2.2,mv:[1,2]}];
/** pics: photos and videos. o.k length, o.marks beats of the song in ms, o.fill length of the song when the film shall last as long, o.caps words for each photo. -> {clips, layers, caps} */
export function slides(p,pics,st,o={}){const a=aspect(p),base=pics,clips=[],caps=[];let sec=st.sec*(o.k||1)*1000,t=0;
  if(o.fill){for(let i=0;i<40&&o.fill/pics.length>7500;i++)pics=[...pics,...base];sec=Math.max(1400,o.fill/pics.length);} // a song that is long for these photos shows them again
  const beat=x=>{let b=x,d=sec*.16;for(const m of o.marks||[])if(Math.abs(m-x)<d){d=Math.abs(m-x);b=m;}return b;};
  pics.forEach((m,n)=>{const last=n===pics.length-1;let T=sec;if(o.fill&&last)T=Math.max(T*.6,o.fill-t);else if(o.marks?.length)T=Math.max(sec*.6,beat(t+T)-t);T=Math.round(T);let src={inMs:0,outMs:T};
    if(m.type!=='image'){const s=Math.max(0,Math.min(m.srcMs*.2,m.srcMs-T)),z=Math.min(m.srcMs,s+T);src={inMs:Math.round(s),outMs:Math.round(z),speed:z-s<T-30?Math.max(.25,(z-s)/T):1};}
    const q=m.w/m.h/a,c=shot({...m,...src,mute:true,bg:1,sld:1,move:st.mv[n%st.mv.length],fx:st.fx,fxi:st.k,fxt:t/1000});c.fit=q>.55&&q<1.85?'fill':'fit';
    // faces are in the upper part: a tall photo on a wide screen shows more of its top
    if(c.fit==='fill'&&q<.9)c.oy=+Math.min(.10,(1/q-1)*.12).toFixed(3);
    if(n){c.tr=st.tr[(n-1)%st.tr.length];c.trMs=Math.round(Math.min(st.ms,T*.42,dur(clips.at(-1))*.42));}clips.push(c);
    const cap=o.caps?.[base.indexOf(m)];if(cap)caps.push({text:cap,x:.5,y:.88,startMs:Math.round(t+(n?700:1000)),endMs:Math.round(t+T-400)});t+=dur(c);});
  if(clips[0]){clips[0].vin=Math.min(1100,st.ms);clips.at(-1).vout=1500;}
  return{clips,layers:[],caps};}

// Slideshow: photos on a soft background, in frames that move slowly in space, one, two or three at a time.
import{shot,over,dur,aspect,total}from'./model.js';
/** n name, d words, tr transitions, ms their time, fx effect, look, music, lay the order of the pictures on the screen (0 = the whole screen), f frame [width, colour, more at the bottom], sec seconds. */
export const SLIDES=[
{n:'Premium frames',d:'White frames, slow turn in space',lay:['one','two','one','three'],f:[.016,'#FFFFFF',0],tilt:1,tr:['p_soft','p_film'],ms:1100,fx:123,look:'Natural',music:'ic_aanandam',sec:5},
{n:'Cinema',d:'Whole screen, like a film',lay:['full'],f:null,tr:['p_film','p_defocus','p_leak','p_zoomin'],ms:1300,fx:123,look:'Cinema hall',music:'ic_gnapakalu',sec:4.6},
{n:'Wedding gold',d:'Gold frames, petals and light',lay:['one','full','two','one','three'],f:[.010,'#D9B36A',0],tilt:.8,tr:['w_petals','w_bokeh','w_glow','w_sparkle'],ms:1300,fx:118,look:'Royal wedding',music:'ic_muhurtham',sec:5},
{n:'3D album',d:'Pages that turn towards you',lay:['two','one','three','two'],f:[.012,'#F4F1EA',0],tilt:2.2,tr:['p_defocus','p_soft'],ms:1200,fx:0,look:'Natural',music:'ic_bandham',sec:5.2},
{n:'Memories',d:'Paper photos on a table',lay:['pol1','pol3','pol2'],f:[.016,'#F3EFE4',.055],tilt:.25,tr:['p_leak','p_film'],ms:1200,fx:104,look:'Old memories',music:'ic_amma',sec:5.2},
{n:'Collage',d:'Three and four at a time',lay:['three','four','two','four'],f:[.008,'#FFFFFF',0],tilt:.5,tr:['p_left','p_up','p_zoomin'],ms:800,fx:0,look:'Natural',music:'ic_santosham',sec:4.4},
{n:'Festival',d:'Lively, with golden dust',lay:['one','three','full','two'],f:[.012,'#E9C46A',0],tilt:1,tr:['p_zoomin','w_sparkle','p_spin','w_dust'],ms:800,fx:29,look:'Natural',music:'ic_sankranti',sec:3.8},
{n:'Fast beat',d:'Quick cuts for reels',lay:['full','full','one','full'],f:[.012,'#FFFFFF',0],tilt:1.4,tr:['p_snap','p_flash','p_shake','p_spinzoom'],ms:420,fx:0,look:'Blockbuster',music:'ic_entry',sec:2.2}];
const NUM={full:1,one:1,two:2,three:3,four:4,pol1:1,pol2:2,pol3:3};
/** Places: [x, y, share of the width, share of the height, angle] for wide pictures and for tall ones. */
const WIDE={one:[[0,0,.70,.78,0]],two:[[-.235,.0,.43,.70,-2],[.235,.0,.43,.70,2]],three:[[-.215,0,.47,.76,-1.5],[.265,-.21,.36,.37,2],[.265,.21,.36,.37,-1]],four:[[-.235,-.225,.40,.40,-1],[.235,-.225,.40,.40,1],[-.235,.225,.40,.40,1],[.235,.225,.40,.40,-1]],pol1:[[0,0,.60,.70,-3]],pol2:[[-.21,-.03,.42,.62,-6],[.21,.04,.42,.62,5]],pol3:[[-.27,-.06,.36,.52,-8],[.0,.10,.36,.52,3],[.28,-.07,.36,.52,7]]};
const TALL={one:[[0,0,.84,.66,0]],two:[[0,-.215,.82,.38,-1.5],[0,.215,.82,.38,1.5]],three:[[0,-.27,.80,.29,-1],[0,.03,.80,.27,1],[0,.31,.80,.25,-1]],four:[[-.235,-.2,.44,.34,-1],[.235,-.2,.44,.34,1],[-.235,.2,.44,.34,1],[.235,.2,.44,.34,-1]],pol1:[[0,0,.80,.60,-3]],pol2:[[-.05,-.2,.72,.34,-5],[.05,.2,.72,.34,4]],pol3:[[-.08,-.27,.66,.26,-6],[.08,.02,.66,.26,4],[-.06,.30,.66,.26,-3]]};
/** pics: photos and videos. marks: beats of the song in ms. -> {clips, layers} */
export function slides(p,pics,st,o={}){const a=aspect(p),P=a<.9?TALL:WIDE,sec=(st.sec*(o.k||1))*1000,clips=[],layers=[];let i=0,n=0,t=0;const beat=x=>{let b=x,d=sec*.16;for(const m of o.marks||[])if(Math.abs(m-x)<d){d=Math.abs(m-x);b=m;}return b;};
  while(i<pics.length){let k=st.lay[n%st.lay.length];const left=pics.length-i;if(NUM[k]>left)k=k.startsWith('pol')?'pol'+Math.min(3,left):['','one','two','three'][left];const l=pics.slice(i,i+NUM[k]);i+=l.length;
    // the first and the last picture have the screen for themselves
    if((n===0||i>=pics.length)&&l.length===1&&!k.startsWith('pol')&&st.lay.includes('full'))k='full';
    const long=l.length>2?1.18:1;let T=sec*long;if(o.marks?.length)T=Math.max(sec*.6,beat(t+T)-t);T=Math.round(T);const src=m=>m.type==='image'?{inMs:0,outMs:T}:(()=>{const s=Math.max(0,Math.min(m.srcMs*.2,m.srcMs-T)),z=Math.min(m.srcMs,s+T);return{inMs:Math.round(s),outMs:Math.round(z),speed:z-s<T-30?Math.max(.25,(z-s)/T):1};})();
    if(k==='full'){const m=l[0],r=m.w/m.h/a,c=shot({...m,...src(m),mute:true,volume:m.type==='image'?1:0,move:[1,3,2,5,4][n%5],bg:1});c.fit=r>.62&&r<1.7?'fill':'fit';clips.push(c);}
    else{const m=l[0],c=shot({...m,...src(m),mute:true,fit:'fit',bg:1,zoom:.04,ox:3,sld:1});c.adj[0]=-.16;c.adj[9]=.45;clips.push(c);
      l.forEach((m,j)=>{const[x,y,w,z,ang]=P[k][j],W=a,H=1,fit=Math.min(W/(m.w/m.h),H),fw=fit*(m.w/m.h)/a,fh=fit,zoom=Math.min(w/fw,z/fh),d=j*(l.length>2?170:230),s=j%2?-1:1,q=st.tilt||0,v=n%2?1:-1;
        const lay=shot({...m,...src(m),mute:true,startMs:Math.round(t+d+(n?st.ms*.10:0)),zoom:+zoom.toFixed(4),ox:x,oy:y,ang:ang*(st.tilt<.5?1:.5),lane:j,ain:k.startsWith('pol')?6:[3,1,7,1][(n+j)%4],aind:.85,aout:1,aoutd:.38,brd:st.f,shd:1,
          m3:{z:[.965,1.055],a:[-.7*s*v,.7*s*v],y:[.085*q*s*v,-.05*q*s*v],x:[.03*q,-.02*q],dx:[.012*s*v,-.012*s*v],dy:[.006,-.006]}});
        const end=t+T-(i<pics.length?st.ms*.30:0),len=Math.max(600,end-lay.startMs);if(lay.type==='image')lay.outMs=Math.round(len);else lay.outMs=Math.round(Math.min(lay.outMs,lay.inMs+len*lay.speed));layers.push(lay);});}
    const c=clips.at(-1);if(n){c.tr=st.tr[(n-1)%st.tr.length];c.trMs=Math.round(Math.min(st.ms,dur(c)*.4,dur(clips.at(-2))*.4));}if(st.fx){c.fx=st.fx;c.fxi=k==='full'?.55:.8;c.fxt=t/1000;}t+=dur(c);n++;}
  if(clips[0]){clips[0].vin=Math.min(900,st.ms);clips.at(-1).vout=1300;}
  return{clips,layers};}

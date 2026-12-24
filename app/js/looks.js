// Names for the settings, and ready cinematic grades.
export const ADJ=[['Light',[['Exposure',3,1],['Brightness',0,1],['Contrast',1,1],['Highlights',6,1],['Shadows',7,1],['Whites',13,1],['Blacks',14,1],['Brilliance',12,1]]],['Colour',[['Warmth',4,1],['Tint',5,1],['Saturation',2,1],['Vibrance',17,1],['Hue',11,1]]],['Detail',[['Sharpen',8,0],['Clarity',15,1],['Texture',43,1],['Dehaze',42,1],['Grain',16,0],['Fade',10,0],['Vignette',9,0]]]];
export const HUES=['#FF4B4B','#FF9A3D','#FFE04A','#4CD964','#35D6E0','#4C7DFF','#9B5CFF','#FF4FC3'];
export const ANIM=['None','Fade','Zoom out','Zoom in','From left','From right','From top','From bottom','Spin','Bounce'];
export const MOVE=['None','Closer','Away','To left','To right','Up','Turn'];
export const SND=['None','Echo','Hall','Bass','Clear voice','Radio','Deep voice','Chipmunk','Robot','Underwater','8D'];
const TA=(g,...l)=>l.map(([i,n])=>[i,n,g]);
export const TIN=[[0,'None'],...TA('Cinematic',[66,'Memory letters'],[67,'Blur reveal'],[37,'Focus pull'],[34,'Slow reveal'],[63,'Slow settle'],[31,'Cinema zoom blur'],[55,'Out of smoke'],[59,'Tracking out'],[25,'Tracking in'],[48,'Come closer'],[45,'From the middle'],[57,'Scattered focus'],[40,'Gentle letters'],[49,'Dolly in'],[60,'Heavy stamp'],[53,'Old neon'],[47,'Curtain']),
 ...TA('Soft',[33,'Soft rise'],[39,'Word bloom'],[38,'Line lift'],[62,'Float up'],[41,'Glide left'],[42,'Glide right'],[44,'Rise from far'],[43,'Fall softly'],[56,'Here and there'],[24,'Blur in'],[23,'Word by word'],[54,'Wave'],[1,'Fade']),
 ...TA('Lively',[35,'Karaoke'],[36,'Word pop'],[32,'Words from blur'],[58,'From both sides'],[46,'From outside'],[52,'Elastic'],[51,'Swing'],[50,'Tilt in'],[26,'Pop wave'],[30,'Punch'],[27,'Spin letters'],[64,'Spiral'],[65,'Come together'],[22,'Drop']),
 ...TA('Classic',[20,'Typewriter'],[21,'Rise'],[61,'Unfold'],[28,'Wipe'],[2,'Pop'],[3,'Slide up'],[4,'Slide left'],[5,'Zoom in'],[6,'Fall in'],[7,'Spin'])];
export const TLOOP=[[0,'None'],[8,'Slow zoom'],[7,'Gold shine'],[1,'Pulse'],[2,'Swing'],[3,'Float'],[4,'Shake'],[5,'Blink'],[6,'Heartbeat']];
export const DECO=['None','Soft light','Light streak','Gold dust','Sparkles','Smoke','Rays','Optical flare','Film dust','Embers','Bokeh','Light from behind','Light leak','Star glints','Particles come in','Particle burst','Falling ash'];
const W=(lift=[0,0,0],gam=[0,0,0],gain=[0,0,0],hal=0)=>({lift,gam,gain,hal});
const L=(name,adj,wheel,filter='',fi=.6)=>({name,adj,wheel,filter,fi});
const G=(name,group,lut,luk,adj,wheel)=>({name,group,lut,luk,adj:{25:/gold|warm|Golden|Seventies|memories/i.test(name)?-.15:-.32,...adj},wheel});
export const GRADES=[
  G('Blockbuster','Movie','film',.75,{17:.2,15:.14,7:.14,9:.22},W([-.05,.02,.10],[0,0,0],[.09,.02,-.07],.15)),
  G('Modern movie','Movie','c400',.7,{17:.18,15:.12,7:.10,9:.16},W([-.02,.01,.05],[0,0,0],[.05,.02,-.03],.18)),
  G('Clean natural','Movie','c50',.45,{17:.12,15:.10,8:.12},W([0,0,.01],[0,0,0],[.02,.01,0],.08)),
  G('Epic warm','Movie','amber',.7,{17:.16,15:.18,7:.12,6:-.14,9:.24},W([-.02,.0,.05],[.01,0,-.01],[.09,.04,-.06],.22)),
  G('Thriller green','Movie','ind',.6,{17:-.06,1:.08,15:.18,9:.34,7:.05},W([-.05,.03,.02],[-.01,.02,-.01],[.03,.03,-.03])),
  G('Soft drama','Movie','p160',.8,{17:.10,1:-.05,7:.16,9:.20},W([.01,.01,.03],[0,0,0],[.04,.02,-.01],.25)),
  G('Period film','Movie','plus',.6,{17:.05,7:.10,9:.26,16:.10,10:.05},W([.03,.01,-.02],[.02,.01,-.01],[.05,.03,-.05],.2)),
  G('Royal wedding','Wedding','portrait',.75,{17:.16,7:.18,6:-.12,15:.06},W([.03,.012,.01],[.01,.005,0],[.06,.025,-.015],.42)),
  G('Haldi gold','Wedding','gold',.7,{17:.24,7:.16,6:-.12,4:.06},W([.02,.01,-.01],[.01,.01,-.01],[.07,.04,-.05],.28)),
  G('Reception lights','Wedding','c800',.6,{17:.20,7:.20,15:.10,9:.18},W([0,.0,.06],[.01,0,.01],[.06,.02,.0],.45)),
  G('White church','Wedding','h400',.75,{17:.12,0:.06,7:.18,1:-.04},W([.01,.015,.02],[0,0,0],[.03,.025,.01],.35)),
  G('Bride glow','Wedding','p800',.65,{17:.14,7:.18,6:-.14,43:-.18},W([.03,.01,.015],[.015,.005,.002],[.05,.02,-.005],.5)),
  G('Rose romance','Wedding','portrait',.55,{17:.12,5:.08,7:.14},W([.04,.0,.03],[.015,0,.008],[.05,.012,.02],.45)),
  G('Golden hour','Nature','amber',.85,{17:.18,6:-.14,7:.14,4:.05},W([.02,.0,-.01],[.02,.005,-.01],[.08,.035,-.05],.35)),
  G('Village green','Nature','xtra',.55,{17:.26,7:.14,42:.08,15:.12},W([-.01,.03,0],[0,.012,-.005],[.04,.035,-.03],.1)),
  G('Travel blue','Nature','prov',.6,{17:.24,15:.16,7:.12,42:.08},W([-.02,.01,.05],[0,0,.005],[.03,.02,0],.08)),
  G('Vivid nature','Nature','v50',.5,{17:.18,15:.16,7:.20,6:-.12},W([0,.02,.01],[0,0,0],[.03,.02,-.02])),
  G('Rainy day','Nature','c800',.55,{17:.04,4:-.10,7:.12,9:.18},W([-.03,.0,.06],[-.01,0,.015],[-.01,.01,.03],.15)),
  G('Morning mist','Nature','fade',.5,{17:.14,7:.18,10:.05,42:-.08},W([.0,.012,.03],[0,0,0],[.05,.03,.0],.3)),
  G('Bright creator','Social','ultra',.6,{17:.20,0:.05,15:.12,8:.14,7:.12},W([0,0,.01],[0,0,0],[.03,.02,0],.08)),
  G('Fashion','Social','ek',.5,{17:.06,15:.14,1:.06,8:.12},W([.0,.0,.03],[0,0,0],[.03,.015,.01],.12)),
  G('Food warm','Social','gold',.55,{17:.28,4:.06,15:.14,7:.10},W([.01,0,-.01],[.01,.005,-.005],[.05,.03,-.03])),
  G('Neon night','Night','neon',.8,{17:.20,7:.12,15:.14,9:.20},W([-.03,.0,.10],[.01,-.005,.015],[.05,-.01,.05],.35)),
  G('Moonlight','Night','c800',.6,{17:.02,3:-.12,4:-.10,7:.12,9:.30},W([-.04,-.005,.09],[-.015,0,.025],[0,.01,.04],.2)),
  G('Street lamp','Night','c800',.7,{17:.16,7:.16,9:.22},W([-.02,.01,.06],[.01,.0,0],[.09,.035,-.04],.5)),
  G('Old memories','Vintage','plus',.8,{17:-.02,4:.08,10:.10,16:.14,9:.26},W([.03,.015,-.01],[.01,.005,-.005],[.05,.03,-.04],.25)),
  G('Seventies warm','Vintage','gold',.8,{4:.08,10:.09,16:.16,9:.22},W([.04,.01,.0],[.01,.005,-.01],[.05,.03,-.04],.35)),
  G('Bleach','Vintage','film',.45,{2:-.42,1:.14,15:.22,16:.10,9:.18},W([0,0,.02],[0,0,0],[.02,.02,0])),
  G('Classic black white','Vintage','trix',1,{15:.14,7:.08,16:.12,9:.20},W()),
  G('Soft black white','Vintage','acros',1,{7:.16,6:-.10,16:.06,9:.14},W([0,0,0],[0,0,0],[0,0,0],.2))];
// a full set of text colours, in rows of ten: light to dark
export const COLOURS=['#FFFFFF','#E6E8EC','#B9BDC7','#7C818D','#454952','#16181C','#000000','#FFF6E0','#E8D3B0','#8A5A33',
 '#FFF3A8','#FFE14D','#FFC247','#FFA51F','#FF7A3D','#F4511E','#C2410C','#FFD7C2','#FFB199','#D4AF37',
 '#FFD0D6','#FF8FA3','#FF5C6C','#FF3B4E','#E0142C','#A30D22','#6E0A16','#FFC4E4','#FF7AC2','#FF2E93',
 '#F0D4FF','#D59BFF','#B65CFF','#8E35F0','#6320B8','#D6DBFF','#9AA7FF','#6C7BFF','#3C4BE0','#1E2A8A',
 '#CDEBFF','#7CCBFF','#35B6FF','#0A84FF','#0B5BB5','#C9FBFF','#6FE8FF','#22D3FF','#0E9FB8','#0B5E6E',
 '#C8FFF0','#5FF0D0','#2BE0C8','#0FA68F','#0B6B5E','#D9FFC9','#A6F06A','#4CDB6A','#1FA84A','#0F6B2E'];
export const GRADS=[['#FFF6CF','#FFC94A','#C97A10'],['#FFFFFF','#C9CED8','#7C818D'],['#FFD15C','#FF6A3D','#FF2E93'],['#6FE8FF','#4C8DFF','#6C3BFF'],['#FF9AD5','#FF2E93','#8E35F0'],['#D9FFC9','#4CDB6A','#0F8F5E'],['#FFF3A8','#FF8A1F','#E0142C'],['#E7C9FF','#8E6BFF','#22D3FF'],['#FFE0B8','#E8A06A','#9A4E2A'],['#FFB3C1','#FFF0C2','#A6E3FF'],['#FFFFFF','#FFE14D','#FF7A3D'],['#5FF0D0','#22D3FF','#3C4BE0']];
export const SUBS=[
  {n:'Plain',color:'#FFFFFF',shadow:false,font:'Ramabhadra'},
  {n:'Cinema',color:'#FFFFFF',shadow:true,shadowSize:1.6,font:'NotoSerifTelugu'},{n:'Bold outline',color:'#FFFFFF',stroke:.10,strokeColor:'#000000',shadow:true,shadowSize:1.2,font:'Ramabhadra'},{n:'Yellow',color:'#FFE14D',stroke:.11,strokeColor:'#000000',shadow:true,shadowSize:1,font:'Ramabhadra'},
  {n:'Gold gradient',color:'#FFF6CF',color3:'#FFC94A',color2:'#C97A10',stroke:.06,strokeColor:'#3A2000',shadow:true,shadowSize:1.6,font:'Ramabhadra'},{n:'Black box',color:'#FFFFFF',boxColor:'#000000',boxA:.66,shadow:false,font:'AnekTelugu'},{n:'Gold box',color:'#1B1300',boxColor:'#FFC247',boxA:1,shadow:false,font:'AnekTelugu'},
  {n:'Pink glow',color:'#FFFFFF',glow:'#FF2E93',shadow:false,font:'Mallanna'},{n:'Blue glow',color:'#FFFFFF',glow:'#22D3FF',shadow:false,font:'Mallanna'},{n:'Sunset gradient',color:'#FFD15C',color3:'#FF6A3D',color2:'#FF2E93',stroke:.07,strokeColor:'#FFFFFF',shadow:true,shadowSize:1.2,font:'BalooTammudu2'}];

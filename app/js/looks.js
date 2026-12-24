// Names for the settings, and ready cinematic grades.
export const ADJ=[['Light',[['Exposure',3,1],['Brightness',0,1],['Contrast',1,1],['Highlights',6,1],['Shadows',7,1],['Whites',13,1],['Blacks',14,1],['Brilliance',12,1]]],['Colour',[['Warmth',4,1],['Tint',5,1],['Saturation',2,1],['Vibrance',17,1],['Hue',11,1]]],['Detail',[['Sharpen',8,0],['Clarity',15,1],['Texture',43,1],['Dehaze',42,1],['Grain',16,0],['Fade',10,0],['Vignette',9,0]]]];
export const HUES=['#FF4B4B','#FF9A3D','#FFE04A','#4CD964','#35D6E0','#4C7DFF','#9B5CFF','#FF4FC3'];
export const ANIM=['None','Fade','Zoom out','Zoom in','From left','From right','From top','From bottom','Spin','Bounce'];
export const MOVE=['None','Closer','Away','To left','To right','Up','Turn'];
export const SND=['None','Echo','Hall','Bass','Clear voice','Radio','Deep voice','Chipmunk','Robot','Underwater','8D'];
export const TIN=[[0,'None'],[31,'Cinema zoom blur'],[32,'Words from blur'],[25,'Cinematic'],[24,'Blur in'],[21,'Rise'],[23,'Word by word'],[28,'Wipe'],[20,'Typewriter'],[22,'Drop'],[26,'Pop wave'],[30,'Punch'],[27,'Spin letters'],[1,'Fade'],[2,'Pop'],[3,'Slide up'],[4,'Slide left'],[5,'Zoom in'],[6,'Fall in'],[7,'Spin']];
export const TLOOP=[[0,'None'],[8,'Slow zoom'],[7,'Gold shine'],[1,'Pulse'],[2,'Swing'],[3,'Float'],[4,'Shake'],[5,'Blink'],[6,'Heartbeat']];
export const DECO=['None','Soft light','Light streak','Gold dust','Sparkles','Smoke','Rays'];
const W=(lift=[0,0,0],gam=[0,0,0],gain=[0,0,0],hal=0)=>({lift,gam,gain,hal});
const L=(name,adj,wheel,filter='',fi=.6)=>({name,adj,wheel,filter,fi});
export const GRADES=[
  L('Blockbuster',{1:.22,2:.06,6:-.2,7:.12,9:.35,15:.14},W([-.12,.02,.2],[0,0,0],[.16,.04,-.12])),
  L('Golden hour',{1:.1,4:.3,17:.2,6:-.18,7:.1,9:.2},W([.06,0,-.06],[.03,0,-.03],[.12,.04,-.1],.35)),
  L('Wedding glow',{1:.05,4:.12,17:.14,6:-.12,7:.16,10:.06},W([.05,.02,.02],[.03,.01,0],[.05,.02,-.02],.5)),
  L('Moody night',{3:-.22,1:.24,2:-.12,4:-.22,7:-.05,9:.5,15:.16},W([-.08,-.02,.16],[-.03,0,.05],[.02,.02,.04])),
  L('Kodak film',{1:.12,4:.12,2:.04,10:.1,16:.14,9:.22},W([.03,.05,.02],[0,0,0],[.09,.04,-.08],.4)),
  L('Fuji soft',{1:.04,2:-.06,17:.18,10:.08,16:.08},W([-.02,.06,.04],[0,.02,0],[.02,.03,-.03])),
  L('Bleach bypass',{1:.38,2:-.55,15:.25,8:.2,16:.12,9:.25},W([0,0,.03],[0,0,0],[.02,.02,0])),
  L('Village green',{1:.12,17:.34,4:.08,6:-.18,7:.1,42:.15},W([-.02,.05,0],[0,.02,-.01],[.05,.04,-.04])),
  L('Festival colours',{1:.16,2:.18,17:.28,4:.1,15:.14,9:.2},W([.03,-.02,.03],[0,0,0],[.07,.02,-.02],.25)),
  L('Dream',{1:-.12,3:.12,10:.16,4:.06,17:.1},W([.05,.02,.07],[.02,0,.03],[.04,.01,.03],.8)),
  L('Old memories',{1:.02,2:-.28,4:.3,10:.22,16:.24,9:.42},W([.06,.03,-.03],[0,0,0],[.06,.03,-.1],.2)),
  L('Silver screen',{1:.3,2:-1,15:.2,16:.18,9:.4},W([0,0,0],[0,0,0],[0,0,0],.25))];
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

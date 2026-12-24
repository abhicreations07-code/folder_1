// Automatic colours: looks at the picture first, then puts a cinematic look on top. Also the scopes.
import{GRADES}from'./looks.js';
import{clamp}from'./model.js';
const r2=v=>Math.round(v*100)/100;
const X=(name,adj,lut,luk,lift=[0,0,0],gain=[0,0,0],hal=0,g='')=>({name,g,adj,lut,luk,wheel:{lift,gam:[0,0,0],gain,all:[0,0,0],hal}});
/** Automatic models in groups. Every one keeps colour in the picture and detail in the dark parts. */
// 24 to 26 turn yellow: leaves and sunlight stay green and white, not yellow. 18 and up are hue, colour and light of the eight colours
const I='Indian Cinema',cine=(name,adj,lut,luk,lift,gain,hal,cg={})=>({...X(name,adj,lut,luk,lift,gain,hal,I),cg:{skP:.6,...cg}});
const BE='Beauty',beau=(name,adj,lut,luk,lift,gain,hal,cg={})=>({...X(name,adj,lut,luk,lift,gain,hal,BE),film:.35,cg:{skP:.85,...cg}});
export const AUTOS=[
  beau('Premium Beauty Glow',{0:.15,3:.06,1:.16,17:.14,7:.11,6:-.26,25:-.14},'portrait',.30,[.0,.0,.004],[.022,.010,.0],.16,{glow:.42,sk:[.06,.02,.20,.02],tx:-.22,mic:.10,shp:[.28,.25,.35,.35],bgv:.10}),
  beau('Luxury Golden Beauty',{0:.11,3:.04,1:.22,17:.16,4:.10,7:.09,6:-.26,9:.10},'p400',.34,[.006,.0,-.008],[.055,.026,-.034],.18,{glow:.30,sk:[.12,-.03,.14,.05],tx:-.12,det:.10,shp:[.26,.25,.35,.35],bgv:.08}),
  beau('Crystal Clear Pro',{0:.08,3:.04,1:.26,17:.18,15:.55,42:.20,7:.16,6:-.24,34:.08},'c50',.14,[-.004,.0,.004],[.0,.002,.004],.0,{sk:[0,0,.08,0],det:.20,mic:.34,shp:[.55,.20,.55,.22],bgv:.16}),
  beau('Hollywood Beauty Cinema',{0:.02,3:.0,1:.26,17:.10,15:.25,7:.18,6:-.28,9:.18,25:-.28,28:-.12},'c400',.50,[-.036,.004,.038],[.040,.012,-.022],.14,{glow:.16,sk:[.04,-.02,.18,-.02],tx:-.08,det:.18,pv:.45,shp:[.30,.25,.35,.30],bgv:-.06}),
  beau('Indian Wedding Glow',{0:.13,3:.05,1:.24,17:.30,7:.10,6:-.28,19:.10,25:-.02,37:.10},'portrait',.34,[.008,.0,.0],[.044,.018,-.014],.24,{glow:.40,sk:[.08,.0,.20,.05],tx:-.14,det:.12,shp:[.28,.25,.35,.35],bgv:.18}),
  beau('Soft Pastel Beauty',{0:.20,1:-.06,17:.04,2:-.10,7:.16,6:-.20,10:.08,25:-.24},'h400',.42,[.018,.014,.020],[.020,.014,.012],.26,{glow:.34,sk:[.02,.03,.12,-.08],tx:-.24,shp:[.18,.30,.25,.45],bgv:-.10}),
  beau('Rich Contrast Pro',{0:.07,1:.32,17:.26,15:.42,7:.20,6:-.26,9:.16,14:-.10,25:-.10},'v50',.26,[-.012,-.004,.004],[.018,.008,-.006],.04,{sk:[.03,-.02,.12,-.02],det:.30,mic:.18,pv:.44,shp:[.42,.22,.45,.26],bgv:.12}),
  beau('Natural Daylight Master',{0:.12,3:.06,1:.12,17:.16,15:.20,7:.18,6:-.24,24:.14,25:-.10,28:.06,34:.10},'c50',.10,[.0,.0,.002],[.004,.004,.002],.02,{sk:[.02,-.01,.12,0],det:.12,mic:.12,shp:[.34,.22,.40,.28],bgv:.10}),
  beau('Sunset Film Beauty',{0:.06,1:.18,17:.18,4:.14,7:.16,6:-.32,9:.16,10:.05,22:.08},'amber',.42,[.014,-.004,.018],[.078,.022,-.052],.30,{glow:.30,sk:[.06,.02,.16,.0],tx:-.10,det:.08,shp:[.22,.28,.30,.38]}),
  beau('Ultimate Camera Raw Master',{0:.10,3:.05,1:.28,17:.22,15:.35,42:.08,7:.18,6:-.30,13:.06,24:.12,25:-.12,28:.04,34:.10},'c50',.22,[-.010,.0,.010],[.020,.010,-.006],.08,{glow:.10,sk:[.04,-.01,.16,.0],tx:.06,det:.24,mic:.20,pv:.46,shp:[.48,.20,.50,.26],bgv:.14,cal:[.06,.04,.04,.06,-.04,.08]}),
  cine('Indian Cinema Bright',{0:.18,3:.10,1:.26,17:.24,15:.35,7:.16,6:-.24,9:.08,24:.16,25:-.12,28:.12,37:-.35,4:.05,34:.07},'c50',.40,[-.012,-.002,.012],[.026,.012,-.006],.10,{det:.20}),
  cine('Golden Movie Tone',{0:.10,3:.04,1:.24,17:.18,4:.12,15:.30,7:.12,6:-.24,9:.14,25:-.05},'gold',.55,[.004,.0,-.006],[.085,.034,-.06],.20,{det:.15}),
  cine('Teal Orange Cinema',{1:.32,17:.16,15:.35,7:.12,6:-.22,9:.18,24:.12,25:-.35,27:.42,28:-.18,30:.05,31:.10,33:-.30,34:.02},'film',.62,[-.065,.012,.070],[.065,.014,-.045],.12,{det:.18,skP:.8}),
  cine('Romantic Movie Look',{0:.16,1:.02,17:.12,7:.20,6:-.20,8:.04,25:-.25,22:-.04},'portrait',.55,[.018,.002,.018],[.045,.010,.012],.36,{det:-.15}),
  cine('Village Cinema Look',{0:.12,3:.04,1:.24,17:.28,4:.08,15:.35,7:.14,6:-.24,9:.12,24:.22,25:.0,27:-.05,28:.22,29:-.10},'p400',.45,[-.006,.008,-.006],[.050,.030,-.030],.10,{det:.22}),
  cine('Epic Movie Look',{3:-.04,1:.42,17:.14,15:.60,7:.12,6:-.30,9:.30,25:-.28,28:-.12,34:.02},'c400',.62,[-.025,.0,.032],[.052,.022,-.026],.14,{det:.42,pv:.44}),
  cine('Festival Color Look',{0:.14,3:.06,1:.26,17:.46,15:.35,7:.16,6:-.26,19:.18,25:.06,28:.16,34:.07,40:.18},'v50',.30,[.0,-.004,.004],[.034,.014,-.012],.16,{det:.20,skP:.9}),
  cine('Emotional Drama Look',{3:-.05,1:.14,17:-.02,2:-.10,15:.30,7:.16,6:-.24,9:.24,25:-.35,28:-.30},'c400',.60,[-.008,.004,.026],[.022,.010,-.004],.18,{det:.18}),
  cine('Cool Blue Cinema',{0:.04,1:.28,17:.12,4:-.14,15:.35,7:.12,6:-.20,9:.18,25:-.45,28:-.22,30:.10,34:.08},'c800',.40,[-.045,.002,.062],[-.018,.006,.030],.12,{det:.18,skP:.9}),
  cine('Sunset Cinema',{3:-.02,1:.26,17:.24,4:.16,15:.30,7:.12,6:-.32,9:.20,22:.10,25:-.02,37:.14},'amber',.55,[.014,-.008,.026],[.100,.022,-.070],.34,{det:.12}),
  cine('Premium Rich Cinema',{0:.02,1:.38,17:.30,15:.45,7:.08,6:-.26,9:.18,25:-.12,20:-.08,29:-.10,35:-.12},'v50',.34,[-.014,-.006,.006],[.026,.010,-.010],.08,{det:.30,pv:.46}),
  cine('Soft Pastel Cinema',{0:.24,1:-.16,17:.08,2:-.10,7:.24,6:-.16,10:.10,25:-.28},'h400',.55,[.022,.016,.026],[.026,.018,.014],.30,{det:-.10}),
  cine('Super Vibrant Cinema',{0:.12,3:.05,1:.34,17:.60,2:.10,15:.45,7:.14,6:-.28,25:-.02,28:.20,34:.09},'v50',.38,[-.010,-.006,.006],[.022,.010,-.006],.06,{det:.28,skP:1}),
  cine('Indian Skin Tone Pro',{0:.14,3:.05,1:.16,17:.12,15:.18,7:.20,6:-.24,25:-.20,28:-.08},'portrait',.38,[.0,.0,.006],[.020,.010,-.002],.12,{det:.06,skP:1,sk:[.10,-.04,.16,-.05]}),
  cine('Theatrical Movie Master',{0:.08,3:.04,1:.34,17:.20,15:.42,7:.14,6:-.28,9:.16,24:.12,25:-.22,28:-.02,34:.04},'c50',.58,[-.022,.002,.026],[.036,.014,-.014],.14,{det:.28,skP:.7,pv:.45}),
  X('Golden film light',{0:.04,1:.14,17:.20,4:.22,7:.08,6:-.18,9:.20,25:-.10},'gold',.60,[.012,.0,-.012],[.10,.035,-.075],.30,'Film colour'),
  X('Warm story',{0:.05,1:.12,17:.14,4:.14,7:.12,6:-.20,9:.14,25:-.25,28:-.25},'p400',.70,[.018,.004,-.008],[.06,.026,-.03],.22,'Film colour'),
  X('Rich print',{1:.28,17:.12,7:.06,6:-.18,9:.18,25:-.22,37:-.40,40:-.35},'v50',.30,[-.01,-.004,-.012],[.02,.008,-.01],.08,'Film colour'),
  X('Teal evening',{3:-.08,1:.24,17:.16,7:.06,9:.24,24:.20,25:-.45,27:.40,28:-.35},'film',.70,[-.075,.012,.075],[.06,.012,-.045],.16,'Film colour'),
  X('Forest film',{1:.18,17:.16,7:.06,6:-.18,9:.18,24:.35,25:-.35,27:.18,28:-.12,29:-.20},'c400',.62,[-.03,.022,.0],[.03,.026,-.02],.14,'Film colour'),
  X('Soft morning',{0:.14,1:-.10,17:.10,7:.26,6:-.10,10:.10,25:-.30},'portrait',.70,[.03,.022,.03],[.04,.022,.0],.46,'Film colour'),
  X('Deep drama',{3:-.22,1:.44,17:.06,2:-.16,7:-.06,6:-.12,9:.42,25:-.35,28:-.40},'c400',.70,[-.03,-.012,.012],[.035,.016,-.012],.10,'Film colour'),
  X('Cool mist',{0:.06,1:-.04,2:-.16,4:-.18,7:.16,6:-.14,10:.12,25:-.55,28:-.35},'fade',.50,[-.012,.012,.045],[-.03,.008,.04],.26,'Film colour'),
  X('Moon film',{3:-.42,1:.26,2:-.22,4:-.34,7:.04,9:.40,25:-.60,28:-.45},'c800',.45,[-.05,-.004,.075],[-.055,.0,.05],.20,'Film colour'),
  X('Vintage reel',{1:.06,2:-.10,4:.12,10:.24,16:.12,7:.10,6:-.18,9:.26,28:-.25,34:-.30},'plus',.75,[.045,.018,-.015],[.05,.024,-.06],.24,'Film colour'),
  X('Cinema hall',{0:.05,1:.12,17:.18,15:.12,7:.10,6:-.18,8:.14,13:.06,9:.10,24:.22,25:-.42},'c50',.45,[-.015,.0,.03],[.0,.005,.012],.08,'Hollywood'),
  X('Movie teal',{0:.04,1:.10,17:.18,15:.12,7:.12,6:-.16,8:.12,9:.14,24:.18,25:-.45},'film',.50,[-.035,.01,.06],[.018,.004,.002],.08,'Hollywood'),
  X('Hollywood',{0:.03,1:.14,17:.16,15:.14,7:.12,6:-.20,8:.10,9:.12,21:.06,22:-.08,24:-.10,25:-.40,27:.30,28:-.45,29:-.06,30:-.05,33:-.22,34:-.10},'film',0.35,[-0.045, 0.008, 0.055],[0.035, 0.008, -0.03],0.1,'Hollywood'),
  X('Blockbuster teal',{1:.18,17:.20,15:.18,7:.10,6:-.22,9:.18,21:.06,22:-.08,24:-.10,25:-.40,27:.30,28:-.45,29:-.06,30:-.05,33:-.22,34:-.10},'film',0.6,[-0.06, 0.012, 0.07],[0.05, 0.01, -0.045],0.12,'Hollywood'),
  X('Superhero',{1:.20,17:.10,15:.24,43:.12,7:.08,6:-.20,9:.20,2:-.08,21:.06,22:-.08,24:-.10,25:-.40,27:.30,28:-.45,29:-.06,30:-.05,33:-.22,34:-.10},'c50',0.4,[-0.03, 0.0, 0.06],[0.03, 0.012, -0.01],0.08,'Hollywood'),
  X('Space epic',{3:-.06,1:.20,17:.12,15:.18,7:.08,9:.26,25:-.45,33:-.08,34:.14},'c800',0.35,[-0.03, -0.005, 0.07],[0.02, 0.012, 0.0],0.2,'Hollywood'),
  X('Spy thriller',{3:-.06,1:.18,2:-.10,15:.18,7:.10,9:.22,25:-.45,28:-.35},'c400',0.55,[-0.025, 0.012, 0.03],[0.012, 0.015, -0.005],0.06,'Hollywood'),
  X('Desert war',{1:.16,17:.10,15:.22,43:.14,6:-.22,9:.16,28:-.40,31:-.30,34:-.30},'amber',0.35,[-0.01, 0.004, 0.02],[0.05, 0.025, -0.03],0.1,'Hollywood'),
  X('Romantic film',{0:.05,1:.04,17:.12,7:.18,6:-.18,8:.04,25:-.35,22:-.06},'portrait',0.45,[0.015, 0.0, 0.02],[0.03, 0.005, 0.012],0.3,'Hollywood'),
  X('City night',{3:-.12,1:.18,17:.22,15:.14,7:.14,9:.28,25:-.30},'neon',0.45,[-0.03, -0.005, 0.07],[0.03, 0.0, 0.02],0.28,'Hollywood'),
  X('Oscar drama',{1:.10,17:.06,2:-.06,15:.12,7:.12,6:-.20,9:.18,25:-.42,28:-.25},'c400',0.7,[-0.005, 0.004, 0.018],[0.025, 0.012, -0.008],0.14,'Hollywood'),
  X('Future blue',{1:.16,17:.10,15:.16,7:.10,9:.18,25:-.55,28:-.50,31:.10,34:.12},'ind',0.4,[-0.05, 0.005, 0.075],[-0.012, 0.008, 0.03],0.14,'Hollywood'),
  X('Mojo',{1:.12,17:.10,15:.10,7:.10,6:-.18,8:.08,9:.10,21:.06,22:-.08,24:-.10,25:-.40,27:.30,28:-.45,29:-.06,30:-.05,33:-.22,34:-.10},'',0,[-0.055, 0.012, 0.06],[0.04, 0.008, -0.036],0.06,'Mojo'),
  X('Mojo soft',{0:.03,1:.05,17:.10,7:.16,6:-.16,8:.06,21:.06,22:-.08,24:-.10,25:-.40,27:.30,28:-.45,29:-.06,30:-.05,33:-.22,34:-.10},'',0,[-0.03, 0.01, 0.038],[0.026, 0.006, -0.02],0.14,'Mojo'),
  X('Mojo strong',{1:.20,17:.16,15:.16,7:.08,6:-.22,8:.10,9:.18,21:.06,22:-.08,24:-.10,25:-.40,27:.30,28:-.45,29:-.06,30:-.05,33:-.22,34:-.10},'',0,[-0.085, 0.014, 0.085],[0.06, 0.012, -0.055],0.08,'Mojo'),
  X('Mojo warm',{1:.12,17:.14,15:.10,7:.12,6:-.18,8:.08,9:.10,21:.06,22:-.08,24:-.10,25:-.40,27:.30,28:-.45,29:-.06,30:-.05,33:-.22,34:-.10},'p400',0.3,[-0.035, 0.008, 0.04],[0.058, 0.02, -0.045],0.14,'Mojo'),
  X('Mojo cool',{1:.13,17:.08,15:.12,7:.10,6:-.18,8:.10,9:.12,21:.06,22:-.08,24:-.10,25:-.40,27:.30,28:-.45,29:-.06,30:-.05,33:-.22,34:-.10},'c50',0.3,[-0.06, 0.01, 0.08],[0.012, 0.01, -0.004],0.06,'Mojo'),
  X('Mojo matte',{1:.04,17:.08,10:.16,7:.10,6:-.18,8:.06,21:.06,22:-.08,24:-.10,25:-.40,27:.30,28:-.45,29:-.06,30:-.05,33:-.22,34:-.10},'',0,[-0.03, 0.014, 0.05],[0.034, 0.008, -0.03],0.1,'Mojo'),
  X('Mojo night',{3:-.16,1:.16,17:.12,15:.14,7:.14,9:.28,21:.06,22:-.08,24:-.10,25:-.40,27:.30,28:-.45,29:-.06,30:-.05,33:-.22,34:-.10},'',0,[-0.055, 0.006, 0.085],[0.034, 0.01, -0.024],0.2,'Mojo'),
  X('Mojo skin',{0:.04,1:.06,17:.06,7:.14,6:-.16,8:.05,21:.03,22:-.10,23:.08,25:-.45,28:-.40},'portrait',0.3,[-0.028, 0.006, 0.034],[0.03, 0.006, -0.018],0.18,'Mojo'),
  X('Golden village light',{0:.04,1:.06,17:.14,15:.08,7:.12,6:-.14,8:.10,25:-.25},'p400',.60,[.01,.005,.01],[.035,.015,-.012],.20,'South cinema'),
  X('Mass action',{1:.20,17:.24,15:.20,43:.10,7:.10,6:-.22,9:.18,25:-.30,28:-.12},'film',0.35,[-0.035, 0.0, 0.04],[0.055, 0.018, -0.035],0.12,'South cinema'),
  X('Village story',{0:.05,1:.08,17:.22,15:.10,7:.16,6:-.18,8:.10,24:.18,25:-.30,28:.08},'p160',0.35,[0.0, 0.004, 0.012],[0.028, 0.014, -0.008],0.14,'South cinema'),
  X('Temple gold',{0:.02,1:.12,17:.18,15:.12,7:.12,6:-.20,9:.16,25:-.12,28:-.25},'gold',0.35,[-0.012, 0.0, 0.022],[0.05, 0.026, -0.03],0.24,'South cinema'),
  X('Song shoot',{0:.08,1:.10,17:.30,15:.10,7:.18,6:-.20,8:.10,25:-.28},'ultra',0.3,[-0.012, 0.0, 0.03],[0.016, 0.006, 0.012],0.18,'South cinema'),
  X('Coastal green',{0:.03,1:.12,17:.18,15:.12,7:.14,6:-.18,24:.24,25:-.38,27:.10,28:.10},'xtra',0.25,[-0.02, 0.012, 0.022],[0.016, 0.012, -0.008],0.08,'South cinema'),
  X('Royal film',{1:.14,17:.18,15:.14,7:.12,6:-.20,9:.20,25:-.22,28:-.22},'ek',0.4,[-0.015, -0.005, 0.032],[0.04, 0.012, -0.008],0.22,'South cinema'),
  X('Natural',{0:.03,1:.05,17:.10,15:.08,8:.14,7:.06,25:-.18},'',0,[0,0,0],[0,0,0],0,'Bright'),
  X('Bright cinema',{0:.12,1:.08,17:.18,15:.10,7:.22,6:-.18,8:.14,13:.08,24:.16,25:-.36},'prov',.40,[.0,.005,.02],[.0,.005,.01],.12,'Bright'),
  X('Clean white',{0:.16,1:-.02,17:.10,7:.26,6:-.10,8:.10,13:.10,25:-.45},'h400',.45,[.01,.012,.02],[.01,.012,.015],.18,'Bright'),
  X('Crystal clear',{0:.07,1:.10,17:.16,15:.16,43:.10,7:.18,6:-.20,8:.14,13:.08,25:-.40},'',0,[-0.005, 0.002, 0.012],[0.002, 0.004, 0.008],0.0,'Bright'),
  X('Daylight',{0:.09,1:.07,17:.14,15:.08,7:.20,6:-.20,8:.08,25:-.38},'e100',0.35,[0.0, 0.002, 0.01],[0.006, 0.006, 0.006],0.08,'Bright'),
  X('Fresh vlog',{0:.10,1:.05,17:.20,7:.22,6:-.20,8:.08,25:-.42,28:-.12,33:-.10},'prov',0.25,[-0.008, 0.004, 0.018],[0.01, 0.006, 0.006],0.1,'Bright'),
  X('Ad film',{0:.08,1:.14,17:.18,15:.14,43:.06,7:.16,6:-.22,8:.12,13:.10,25:-.42},'c50',0.25,[-0.012, 0.002, 0.022],[0.01, 0.006, 0.002],0.06,'Bright'),
  X('Pearl',{0:.12,1:-.02,17:.06,7:.22,6:-.18,8:.04,25:-.48,22:-.06},'h400',0.35,[0.014, 0.012, 0.022],[0.012, 0.008, 0.012],0.24,'Bright'),
  X('Dark cinema',{3:-.22,1:.18,17:.20,15:.16,7:.06,6:-.16,8:.14,9:.36,24:.16,25:-.40},'c50',.45,[-.03,.0,.03],[.02,.01,.0],.12,'Dark'),
  X('Black gold',{3:-.24,1:.20,17:.10,15:.18,7:.04,6:-.10,8:.12,9:.42,25:-.10,28:-.30},'film',.40,[-.01,.0,.015],[.07,.03,-.03],.26,'Dark'),
  X('Night movie',{3:-.28,1:.14,17:.12,15:.14,7:.10,4:-.14,8:.12,9:.38,25:-.50},'c800',.45,[-.04,.0,.08],[-.01,.01,.04],.24,'Dark'),
  X('Thriller',{3:-.18,1:.20,17:.0,2:-.12,15:.20,7:.04,8:.14,9:.40,25:-.45},'ind',.50,[-.04,.015,.025],[.01,.015,-.005],0,'Dark'),
  X('Coal and silver',{3:-.14,1:.20,2:-.30,15:.24,43:.12,7:.06,9:.32},'',0,[-0.01, 0.0, 0.016],[0.004, 0.006, 0.01],0.08,'Dark'),
  X('Horror green',{3:-.22,1:.18,2:-.22,15:.18,7:.06,9:.42,25:-.40,21:.04},'xtra',0.35,[-0.03, 0.022, 0.012],[-0.006, 0.018, -0.008],0.06,'Dark'),
  X('Rain day',{3:-.08,1:.12,2:-.16,15:.16,7:.12,9:.22,25:-.50,28:-.30},'c800',0.35,[-0.025, 0.004, 0.045],[-0.01, 0.004, 0.02],0.08,'Dark'),
  X('Deep forest',{3:-.14,1:.16,17:.08,15:.16,7:.10,9:.30,24:.26,25:-.45,27:.16,28:-.18},'film',0.35,[-0.035, 0.012, 0.024],[0.012, 0.01, -0.012],0.1,'Dark'),
  X('Red and black',{3:-.16,1:.24,15:.18,7:.04,9:.36,18:0,19:.24,22:-.05,25:-.60,28:-.70,31:-.70,34:-.70},'',0,[-0.01, 0.0, 0.012],[0.02, 0.0, 0.0],0.12,'Dark'),
  X('Wedding glow',{0:.07,1:.03,17:.12,7:.16,6:-.16,8:.08,25:-.40},'portrait',.50,[.02,.01,.02],[.018,.006,.012],.36,'Wedding'),
  X('Soft pastel',{0:.10,1:-.10,17:.08,7:.24,6:-.16,10:.05,25:-.40},'p160',.70,[.02,.015,.035],[.015,.01,.012],.30,'Wedding'),
  X('Bridal white',{0:.11,1:.02,17:.10,7:.22,6:-.22,8:.06,25:-.46,22:-.05},'portrait',0.4,[0.01, 0.006, 0.016],[0.014, 0.008, 0.01],0.34,'Wedding'),
  X('Haldi',{0:.06,1:.08,17:.20,7:.16,6:-.20,8:.08,28:-.20},'p400',0.45,[0.004, 0.002, 0.01],[0.04, 0.024, -0.022],0.24,'Wedding'),
  X('Reception night',{3:-.04,1:.14,17:.20,15:.12,7:.14,6:-.20,9:.18,25:-.32},'ek',0.35,[-0.018, -0.002, 0.046],[0.03, 0.008, 0.012],0.32,'Wedding'),
  X('Candid',{0:.06,1:.05,17:.10,7:.18,6:-.18,8:.08,25:-.38,28:-.22},'p160',0.55,[0.004, 0.004, 0.014],[0.02, 0.008, 0.004],0.18,'Wedding'),
  X('Cinematic wedding',{0:.03,1:.12,17:.12,15:.10,7:.16,6:-.20,8:.08,9:.12,21:.06,22:-.08,24:-.10,25:-.40,27:.30,28:-.45,29:-.06,30:-.05,33:-.22,34:-.10},'portrait',0.35,[-0.03, 0.006, 0.042],[0.034, 0.012, -0.016],0.26,'Wedding'),
  X('Rich nature',{0:.04,1:.10,17:.20,15:.14,7:.16,6:-.20,8:.14,24:.26,25:-.34},'v50',.32,[-.01,.005,.02],[.0,.005,.01],.04,'Nature'),
  X('Sunset',{0:.0,1:.10,17:.20,15:.12,7:.12,6:-.20,8:.10,9:.16,25:-.15},'amber',.55,[.0,.0,.05],[.07,.02,-.03],.30,'Nature'),
  X('Drone view',{0:.04,1:.14,17:.22,15:.18,42:.18,7:.12,6:-.20,8:.12,24:.22,25:-.35},'v50',0.25,[-0.02, 0.002, 0.03],[0.008, 0.006, 0.0],0.0,'Nature'),
  X('Blue sea',{0:.06,1:.10,17:.20,15:.12,7:.14,6:-.20,8:.10,25:-.45,30:.06,31:.18,33:-.12,34:.14},'v100',0.3,[-0.024, 0.004, 0.03],[0.006, 0.006, 0.008],0.06,'Nature'),
  X('Mountain mist',{0:.05,1:-.02,2:-.10,7:.14,6:-.16,10:.10,25:-.46,28:-.22},'fade',0.4,[0.004, 0.01, 0.024],[0.002, 0.006, 0.012],0.18,'Nature'),
  X('Monsoon',{1:.10,17:.12,15:.12,7:.14,6:-.18,24:.26,25:-.46,27:.12,28:.06},'c400',0.35,[-0.024, 0.01, 0.026],[0.0, 0.01, 0.004],0.1,'Nature'),
  X('Evening film',{1:.08,17:.10,7:.12,6:-.18,16:.10,9:.12,25:-.18},'gold',0.55,[0.01, 0.002, 0.006],[0.036, 0.014, -0.02],0.26,'Film and old'),
  X('Seventies',{1:-.02,17:.02,10:.18,16:.16,7:.10,9:.18,28:-.20},'plus',0.6,[0.022, 0.008, -0.004],[0.03, 0.014, -0.022],0.24,'Film and old'),
  X('Super 8',{1:.06,2:-.08,10:.12,16:.26,9:.30,6:-.18},'fade',0.55,[0.018, 0.006, 0.01],[0.03, 0.01, -0.018],0.3,'Film and old'),
  X('Black and white',{1:.14,15:.20,7:.10,8:.14,9:.24,16:.08},'xx',1,[0,0,0],[0,0,0],0,'Black and white'),
  X('Silver screen',{1:.20,15:.24,43:.08,7:.08,8:.12,9:.26},'trix',1,[0, 0, 0],[0, 0, 0],0,'Black and white'),
  X('Soft grey',{0:.05,1:.0,7:.20,6:-.16,8:.04,10:.08},'acros',1,[0, 0, 0],[0, 0, 0],0.2,'Black and white')];
AUTOS.push({...X('Vintage Memories',{1:.10,17:-.14,2:-.12,10:.24,6:-.12,25:-.10},'portrait',.30,[.026,.018,.010],[.030,.012,-.026],.08,'Film colour')});
export const AGROUPS=[...new Set(AUTOS.map(x=>x.g))];
/** What Enhance puts on top of a corrected picture. */
export const ENHANCE={...AUTOS.find(x=>x.name==='Indian Cinema Bright'),name:'Enhance',g:''};
/** Reads a scene: light, contrast, colour cast, lost light and shadow, skin, leaves and sky, indoors or outdoors. pics are small canvases of the raw video. */
export function read(pics){const H=new Float64Array(256),K=new Float64Array(256);let n=0,sat=0,gr=0,gg=0,gb=0,gn=0,wr=0,wb=0,wg=0,wn=0,hi=0,lo=0,sk=0,sh=0,ss=0,gre=0,gs=0,blu=0,bs=0,top=0,tn=0;
  for(const p of pics){const d=p.getContext('2d').getImageData(0,0,p.width,p.height).data;for(let i=0;i<d.length;i+=8){const r=d[i],g=d[i+1],b=d[i+2],a=Math.max(r,g,b),e=Math.min(r,g,b),s=a?(a-e)/a:0,y=.2126*r+.7152*g+.0722*b;H[Math.round(y)]++;n++;sat+=s;if(a>=252)hi++;if(a<=7)lo++;if(i<d.length/3){top+=y;tn++;}
    if(s<.25&&a>60&&a<240){gr+=r;gg+=g;gb+=b;gn++;}if(y>165&&a<250&&s<.35){wr+=r;wg+=g;wb+=b;wn++;}
    if(a-e>8){let h=a===r?(g-b)/(a-e):a===g?(b-r)/(a-e)+2:(r-g)/(a-e)+4;h*=60;if(h<0)h+=360;if(h>4&&h<40&&s>.18&&s<.68&&a>45){sk++;K[Math.round(y)]++;sh+=h;ss+=s;}else if(h>62&&h<165&&s>.15){gre++;gs+=s;}else if(h>185&&h<255&&s>.15){blu++;bs+=s;}}}}
  if(!n)return null;const at=(q,h=H,m=n)=>{let s=0;for(let i=0;i<256;i++){s+=h[i];if(s>=m*q)return i/255;}return 1;},w=(r,g,b)=>{const a=(r+g+b)/3||1;return[(r-b)/a,(g-(r+b)/2)/a];},G=gn>n*.04?w(gr/gn,gg/gn,gb/gn):[0,0],B=wn>n*.02?w(wr/wn,wg/wn,wb/wn):G;
  const o={mid:at(.5),dark:at(.02),low:at(.15),light:at(.98),up:at(.85),sat:sat/n,grey:gn/n,warm:G[0]*.6+B[0]*.4,green:G[1]*.6+B[1]*.4,hi:hi/n,lo:lo/n,skin:sk/n,skinMid:sk?at(.5,K,sk):0,skinHue:sk?sh/sk:0,skinSat:sk?ss/sk:0,leaf:gre/n,leafSat:gre?gs/gre:0,sky:blu/n,skySat:blu?bs/blu:0,bright:tn?top/tn/255:0};o.span=o.light-o.dark;o.night=o.mid<.13&&o.up<.34&&o.light>.45;o.indoor=!o.night&&o.warm>.16&&o.sky<.05&&o.bright<.62;return o;}
/** What this scene needs, as slider values. The words in .why say what was found. */
export function balance(pics){const x=read(pics);if(!x)return{};const face=x.skin>.05&&x.skin<.6,why=[],want=x.night?.24:.45,mid=face?x.mid*.55+x.skinMid*.45:x.mid;let ev=clamp(Math.log2(want/Math.max(.06,mid))*.58,-.34,x.night?.42:.78);if(x.hi>.04&&ev>0)ev*=Math.max(.35,1-x.hi*5);
  if(ev>.14)why.push(x.night?'Night scene, lifted a little':'Too dark, made brighter');else if(ev<-.10)why.push('Too bright, light pulled back');
  const m={3:r2(ev/1.1)},flat=clamp((.80/Math.max(.22,x.span)-1)*.42,0,.26),hard=x.span>.93&&x.low<.07&&x.up>.72;m[1]=hard?-.14:r2(flat);if(flat>.06)why.push('Flat picture, contrast added');if(hard)why.push('Hard contrast, made softer');
  m[6]=x.hi>.012||x.light>.95?r2(-clamp(.18+x.hi*4,.18,.55)):-.06;if(x.hi>.012)why.push('Burnt light, brought down');m[7]=r2(clamp((.20-x.low)*1.5+(x.lo>.06?.10:0),.04,.38));if(x.lo>.06)why.push('Lost shadows, opened');
  m[42]=x.dark>.16?r2(Math.min(.42,(x.dark-.12)*2)):0;if(m[42]>.05)why.push('Haze, cleared');m[17]=r2(clamp((.40-x.sat)*.75,-.10,.32));if(m[17]>.09)why.push('Dull colours, made richer');if(x.sat>.62){m[2]=r2(-clamp((x.sat-.62)*.6,0,.16));why.push('Too strong colours, calmed');}m[14]=r2(clamp((.03-x.dark)*3,0,.09));
  if(x.grey>.04){let k=x.indoor?.35:.55;const near=v=>Math.sign(v)*Math.max(0,Math.abs(v)-.04);if(x.night)k*=.5;if(face&&x.skinHue>13&&x.skinHue<30)k*=.6;m[4]=r2(clamp(-near(x.warm)*k,-.32,.32));m[5]=r2(clamp(near(x.green)*1.1*(k+.25),-.20,.20));if(Math.abs(m[4])>.06)why.push(m[4]<0?(x.indoor?'Yellow room light, partly corrected':'Too warm, corrected'):'Too blue, corrected');if(Math.abs(m[5])>.05)why.push(m[5]>0?'Green cast, removed':'Pink cast, removed');}
  if(x.leaf>.10&&x.leafSat>.62)m[28]=-.30;if(x.leaf>.10&&x.leafSat<.36)m[28]=.30;if(x.sky>.12&&x.skySat>.22&&x.skySat<.40&&x.bright>.45)m[34]=.30;if(face)why.push('Skin colours found, protected');
  Object.defineProperties(m,{why:{value:why.length?why:['The picture is already good']},x:{value:x}});return m;}
// A film is graded with a light hand: hardly any local contrast and sharpening, soft contrast, colours nudged and not replaced.
const HAND={0:.45,15:.18,43:0,8:.12,42:.35,1:.42,17:.40,2:.8,9:.60,6:.85,7:.50,13:.40,24:.18};
const hand=(x,i)=>x.g==='Black and white'?(i==15||i==43?.5:1):HAND[i]??(+i>=18&&+i<42?.42:1);
const add=(c,x,k)=>{for(const[i,v]of Object.entries(x.adj))c.adj[i]=clamp((c.adj[i]||0)+v*k*hand(x,i),-1,1);
  const w=c.wheel??={lift:[0,0,0],gam:[0,0,0],gain:[0,0,0],all:[0,0,0],hal:0};w.all??=[0,0,0];for(const n of['lift','gam','gain','all'])w[n]=w[n].map((v,i)=>v+(x.wheel?.[n]?.[i]||0)*k*(x.g==='Black and white'?1:.6));w.hal=clamp((w.hal||0)+(x.wheel?.hal||0)*k,0,1);};
const lk=x=>(x.luk||0)*(x.g==='Black and white'?1:.72);
/** Puts a look on a clip after bringing the picture itself in order. x null takes everything away. */
export function putLook(c,x,m){c.adj=Array.from({length:53},()=>0);c.wheel=null;c.rgb=null;if(!x)c.nl=c.nc=c.sh=0;c.film=x?x.film??(x.g==='Black and white'?0:.85):0;c.filter='';c.lut='';c.luk=0;c.grade=x?.name||'';c.gk=1;delete c.cg;delete c.cube;delete c.cubeK;if(!x)return;if(x.cg)c.cg=structuredClone(x.cg);for(const[i,v]of Object.entries(m||{}))c.adj[i]=+(v*({1:.5,7:.45,17:.5,14:.4,42:.6,6:1,4:.4,5:.4}[i]??1)*(+i===3&&v<0?1.1:1)).toFixed(3);add(c,x,1);c.lut=x.lut||'';c.luk=lk(x);}
export const lookOf=n=>n==='Enhance'?ENHANCE:AUTOS.find(x=>x.name===n)||GRADES.find(x=>x.name===n);
/** How strong the look is, without touching what was set by hand. */
const cgAdd=(c,x,d)=>{if(!x.cg||!c.cg)return;for(const n of['det','mic','glow','tx','bgv'])if(x.cg[n])c.cg[n]=clamp((c.cg[n]||0)+x.cg[n]*d,-1,1);for(const n of['sk','cal'])x.cg[n]?.forEach((v,i)=>{if(v&&c.cg[n])c.cg[n][i]=clamp(c.cg[n][i]+v*d,-1,1);});if(x.cg.shp&&c.cg.shp)c.cg.shp[0]=clamp(c.cg.shp[0]+x.cg.shp[0]*d,0,1);};
export function strength(c,k){const x=lookOf(c.grade);if(!x)return;add(c,x,k-(c.gk??1));cgAdd(c,x,k-(c.gk??1));c.gk=k;if(x.lut&&c.lut===x.lut)c.luk=clamp(lk(x)*k,0,1);}
export const copyLook=(q,c)=>{q.adj=[...c.adj];q.wheel=structuredClone(c.wheel);for(const k of['filter','fi','grade','gk','lut','luk','nl','nc','sh','film'])q[k]=c[k];for(const k of['cg','cube','cubeK'])if(c[k]===undefined)delete q[k];else q[k]=structuredClone(c[k]);q.rgb=c.rgb?[...c.rgb]:null;};
/** The three colours of the picture from left to right, as colourists read them. */
const s0=typeof document==='undefined'?null:Object.assign(document.createElement('canvas'),{width:160,height:90});let sx=null;
export function scope(cv,from){sx??=s0.getContext('2d',{willReadFrequently:true});sx.drawImage(from,0,0,160,90);const d=sx.getImageData(0,0,160,90).data,g=cv.getContext('2d'),W=cv.width,H=cv.height,im=g.createImageData(W,H),o=im.data,w=Math.floor((W-16)/3);for(let i=3;i<o.length;i+=4)o[i]=255;
  for(let i=0;i<o.length;i+=4){o[i]=17;o[i+1]=18;o[i+2]=21;}for(const q of[0,.25,.5,.75,1]){const y=Math.round(4+(H-9)*q);for(let x=0;x<W;x++){const i=(y*W+x)*4;o[i]=o[i+1]=o[i+2]=42;}}
  const C=[[255,92,92],[86,226,120],[92,150,255]];for(let c=0;c<3;c++)for(let y=0;y<90;y++)for(let x=0;x<160;x++){const v=d[(y*160+x)*4+c],X=c*(w+8)+Math.floor(x/160*w),Y=Math.round(4+(H-9)*(1-v/255));for(let e=0;e<2;e++){const i=(Math.min(H-1,Y+e)*W+X)*4;for(let k=0;k<3;k++)o[i+k]=Math.min(255,o[i+k]+C[c][k]*.16);}}
  g.putImageData(im,0,0);}
/** Noise and softness of a full picture: noise is measured where nothing happens, sharpness at the edges. */
export function measure(cv,srcH){const w=cv.width,h=cv.height,d=cv.getContext('2d').getImageData(0,0,w,h).data,B=8,R=[],y=new Float32Array(w*h),cb=new Float32Array(w*h);for(let i=0;i<y.length;i++){const a=d[i*4],b=d[i*4+1],c=d[i*4+2];y[i]=.299*a+.587*b+.114*c;cb[i]=c-y[i];}
  for(let j=B;j<h-B*2;j+=B)for(let i=B;i<w-B*2;i+=B){let n=0,m=0,e=0,c=0,lo=255,hi=0;for(let q=0;q<B;q++)for(let p=0;p<B;p++){const k=(j+q)*w+i+p,v=y[k],l=4*v-y[k-1]-y[k+1]-y[k-w]-y[k+w];n+=Math.abs(l);const u=4*cb[k]-cb[k-1]-cb[k+1]-cb[k-w]-cb[k+w];c+=Math.abs(u);m+=v;lo=Math.min(lo,v);hi=Math.max(hi,v);e=Math.max(e,Math.abs(l));}R.push({n:n/64/4.47*1.25,c:c/64/4.47*1.25,m:m/64,s:hi-lo,e});}
  const flat=R.filter(x=>x.m>14&&x.m<236).sort((a,b)=>a.s-b.s).slice(0,Math.max(6,Math.floor(R.length*.12))),mid=l=>l.sort((a,b)=>a-b)[l.length>>1]||0,noise=mid(flat.map(x=>x.n)),chroma=mid(flat.map(x=>x.c)),ed=R.map(x=>x.e).sort((a,b)=>b-a),edge=ed[Math.floor(ed.length*.03)]||0;
  return{nl:r2(clamp((noise-1.3)*.14,0,.55)),nc:r2(clamp((chroma-1)*.16,0,.6)),sh:r2(clamp(.26-(edge-40)/420+(srcH<900?.06:0)-noise*.03,0,.20))};}

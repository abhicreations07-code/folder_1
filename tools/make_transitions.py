import re,sys,json
SRC=sys.argv[1]
# (file, id, label, group, overrides)
L=[("Fade","fade","Dissolve","Basic",{}),("FadeColor","black","Fade black","Basic",{}),("FadeColor","white","Fade white","Basic",{"color":"vec4(1.0)"}),
("FlashFade","flash","Flash","Basic",{}),("DefocusBlur","blur","Blur","Basic",{}),("Morph","morph","Morph","Basic",{}),("StretchSlide","stretch","Stretch","Basic",{}),
("WhipPan","whipL","Whip left","Camera",{}),("WhipPan","whipR","Whip right","Camera",{"direction":"vec2(1.0,0.0)"}),("WhipPan","whipU","Whip up","Camera",{"direction":"vec2(0.0,1.0)"}),
("WhipSpin","spin","Whip spin","Camera",{}),("CrossZoom","czoom","Pull in","Camera",{}),("DreamyZoom","dzoom","Dream zoom","Camera",{}),("SimpleZoom","zoom","Zoom","Camera",{}),
("RotateScaleFade","rzoom","Rotate zoom","Camera",{}),("ZoomInCircles","circles","Zoom rings","Camera",{}),("SpeedLines","speed","Speed lines","Camera",{}),("ParallaxPush","parallax","Parallax","Camera",{}),
("FilmBurn","burn","Film burn","Light",{}),("LensFlare","flare","Lens flare","Light",{}),("LightRays","rays","Light rays","Light",{}),("LightStreaks","streaks","Streaks","Light",{}),("UndulatingBurnOut","burnout","Burn out","Light",{}),
("GlitchMemories","glitch1","Glitch","Glitch",{}),("GlitchDisplace","glitch2","Glitch warp","Glitch",{}),("GlitchBands","glitch3","Glitch bands","Glitch",{}),("TvStatic","tv","TV static","Glitch",{}),("VhsTracking","vhs","VHS","Glitch",{}),("ColorPhase","phase","Color phase","Glitch",{}),("Pixelize","pixel","Pixelate","Glitch",{}),
("Cube","cube","Cube","3D",{}),("Doorway","door","Doorway","3D",{}),("Swap","swap","Swap","3D",{}),("GridFlip","grid","Grid flip","3D",{}),("InvertedPageCurl","page","Page turn","3D",{}),("Shatter","shatter","Shatter","3D",{}),
("CrossWarp","warp","Warp","Liquid",{}),("DirectionalWarp","dwarp","Soft wipe","Liquid",{}),("Swirl","swirl","Swirl","Liquid",{}),("Ripple","ripple","Ripple","Liquid",{}),("WaterDrop","drop","Water drop","Liquid",{}),("InkBleed","ink","Ink","Liquid",{}),("SmokeDissolve","smoke","Smoke","Liquid",{}),
("CircleOpen","circle","Circle","Shapes",{}),("HeartWipe","heart","Heart","Shapes",{}),("StarWipe","star","Star","Shapes",{}),("RadialWipe","clock","Clock","Shapes",{}),("WindowBlinds","blinds","Blinds","Shapes",{}),("WindowSlices","slices","Slices","Shapes",{}),("RandomSquares","squares","Squares","Shapes",{}),("Hexagonalize","hexa","Hexagon","Shapes",{}),("PaperTear","paper","Paper tear","Shapes",{}),("Bounce","bounce","Bounce","Shapes",{}),("Kaleidoscope","kalei","Kaleido","Shapes",{}),
]
# more, chosen for a finished look
for g,l in {"Premium":"GlowDissolve:Glow GoldenHour:Golden_hour LensPush:Lens_push BloomDissolve:Bloom BokehDissolve:Bokeh GlintDissolve:Glint GlitterDissolve:Glitter EchoSlide:Echo_slide DirectionalEased:Smooth_slide StickySplit:Sticky_split FacetedGlass:Cut_glass ReededGlass:Reeded_glass Prisms:Prisms Hologram:Hologram PhotoDevelop:Photo SplitDiopter:Diopter FilmDissolve:Film",
"Festive":"Kolam:Muggu SkyLanterns:Lanterns PetalGust:Petals FlowerWipe:Flower Blossom:Blossom Champagne:Champagne SparkCurtain:Sparks Sparkler:Sparkler ButterflyFlight:Butterfly CurtainRise:Curtain_up Curtains:Curtains GoldenSpiral:Gold_spiral",
"Action":"Shockwave:Shockwave LightningFlash:Lightning WarpSpeed:Warp_speed CameraShake:Shake KickSnare:Beat_kick ImpactFrames:Impact SlashSplit:Slash Snap:Snap Vortex:Vortex Wormhole:Wormhole Tunnel:Tunnel Whirlwind:Whirlwind FlameWipe:Flames NeonTrails:Neon ZoomInOut:Zoom_bounce",
"3D":"BookFlip:Book QuadTurn:Turn CylinderRoll:Roll PaperFold:Fold FilmStrip:Film_strip CardDeal:Cards InsideCube:Inside_cube Unbox:Unbox",
"Premium+":"BlackLight:Black_light FoilBalloon:Foil RainPuddle:Rain_puddle GlassRelief:Glass_relief Refraction:Refraction LensWipe:Lens FrostWipe:Frost IceFerns:Ice SoapFilm:Soap_film HeatHaze:Heat_haze CloudDive:Cloud_dive SpotlightWipe:Spotlight LightWipe:Light_wipe GlowDissolve:-","Action+":"ShardPush:Shards StrobeToss:Strobe LaserClean:Laser LightningRift:Rift LichtenbergBurn:Electric FlameJets:Fire_jets JetStreams:Jet_streams GravityLens:Black_hole ForceField:Force_field Disintegrate:Disintegrate Vaporize:Vaporize Reentry:Re_entry Runway:Runway","Festive+":"LeafWipe:Leaves Snowflake:Snowflake SandDrift:Sand StarTrails:Star_trails PrimaryLights:Stage_lights Chrysanthemum:Chrysanthemum Girih:Star_pattern Cloisonne:Enamel JacquardWeave:Silk_weave ColorPowder:Holi_colours Nightfall:Night Tinsel:Tinsel","3D+":"Globe:Globe Sphere:Sphere PaperPlane:Paper_plane RibbonTwist:Ribbon CornerPin:Corner PuzzleCube:Puzzle_cube Umbrella:Umbrella Origami:- Gallery:Gallery Revolve:Revolve TriangleFlip:Triangle_flip ComicPanels:Comic Clapperboard:Clapper Polaroid:- Snapshot:Snapshot","Liquid":"MarblingDissolve:Marble LavaLamp:Lava HoneyDrip:Honey Quicksilver:Mercury WaterfallWipe:Waterfall ShoreWash:Shore GooeyWipe:Gooey LiquidFill:Liquid WatercolorDissolve:Watercolour PaintDissolve:Paint ViscousFingers:Oil TidalBands:Tide"}.items():
    for x in l.split():
        f,n=x.split(':')
        if n=='-' or not __import__('os').path.exists(f'{SRC}/{f}.glsl'): continue
        g=g.rstrip('+'); L.append((f,'x'+f.lower(),n.replace('_',' '),g,{}))
order=["Premium","Basic","Camera","Action","Light","Festive","3D","Liquid","Glitch","Shapes"]; L.sort(key=lambda r:order.index(r[3]))
rows=[]
for f,i,n,g,o in L:
    s=open(f"{SRC}/{f}.glsl").read()
    def r(m):
        t,name,v=m.group(1),m.group(2),m.group(3)
        v=re.sub(r"[;\s]*(//.*|/\*.*)?$","",v).strip()
        v=o.get(name,v)
        if t=="float" and re.fullmatch(r"-?\d+",v): v+=".0"
        if t.startswith(("vec","ivec")) and not v.startswith(t): v=t+"("+v+")"
        return f"const {t} {name} = {v};"
    s=re.sub(r"^\s*uniform\s+(\w+)\s+(\w+)\s*(?:;\s*//\s*=|/\*\s*=)\s*(.*?)(?:\*/\s*;)?\s*$",r,s,flags=re.M)
    left=re.findall(r"^\s*uniform.*$",s,flags=re.M)
    if left: print("UNCONVERTED",f,left)
    open(f"assets/shaders/tr/{i}.glsl","w").write(s); rows.append((i,n,g))
open("lib/transitions.dart","w").write("// Made by tools/make_transitions.py. The shaders come from github.com/gl-transitions (MIT; page: BSD-3).\n\nclass TrDef {\n  final String id, name, group;\n  const TrDef(this.id, this.name, this.group);\n}\n\nconst transitions = <TrDef>[\n"+"".join(f"  TrDef('{a}', '{b}', '{c}'),\n" for a,b,c in rows)+"];\n")
json.dump([r[0] for r in rows],open("/tmp/tr.json","w")); print(len(rows))

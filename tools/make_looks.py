# sat contrast bright temp tint lift gamma sR sG sB hR hG hB vig grain
F=[("vivid","Vivid","Popular",[1.32,1.10,.01,.05,0,0,.96,0,0,0,0,0,0,0,0]),
("clear","Clear","Popular",[1.12,1.08,.03,-.12,0,0,.92,0,0,.01,.01,.01,.02,0,0]),
("golden","Golden","Popular",[1.12,1.06,.01,.55,.1,.03,.97,.03,.01,-.03,.05,.02,-.05,.1,0]),
("teal","Teal orange","Cinema",[1.18,1.14,0,.12,0,.02,1,-.05,.03,.07,.09,.02,-.07,.18,0]),
("movie","Movie","Cinema",[.92,1.18,-.01,-.1,-.1,.04,1.05,-.02,.03,.05,.04,.03,-.02,.3,.02]),
("noir","Noir","Cinema",[0,1.35,-.02,0,0,.01,1.08,0,0,0,0,0,0,.45,.05]),
("dusk","Dusk","Cinema",[1.0,1.06,-.02,-.15,.5,.05,1.03,.05,-.02,.09,.07,.0,.02,.25,0]),
("green","Matrix","Cinema",[.75,1.18,-.01,-.05,-.7,.02,1.04,-.03,.06,0,-.02,.05,-.03,.3,.02]),
("portrait","Portrait","Skin",[1.05,1.02,.03,.18,.12,.03,.92,.02,.01,.01,.03,.01,0,0,0]),
("soft","Soft","Skin",[.95,.90,.04,.12,.15,.10,.93,.02,.01,.03,.02,.01,.01,0,0]),
("rose","Rose","Skin",[1.05,1.0,.02,.1,.45,.06,.95,.05,0,.03,.04,.0,.02,0,0]),
("peach","Peach","Skin",[1.08,.98,.02,.42,.2,.07,.94,.05,.02,0,.04,.02,-.01,0,0]),
("film","Film","Vintage",[.86,1.02,0,.2,-.1,.13,1,.0,.02,.05,.05,.03,-.04,.2,.05]),
("retro","Retro","Vintage",[.78,.98,.01,.5,.05,.16,1,.06,.01,.03,.03,.03,-.08,.22,.05]),
("faded","Faded","Vintage",[.65,.92,.02,.05,0,.2,1,.02,.02,.05,.02,.01,-.01,.1,.03]),
("sepia","Sepia","Vintage",[.25,1.05,0,.75,.1,.08,1,.04,.01,-.03,.06,.03,-.05,.25,.04]),
("bw","B and W","Mono",[0,1.10,.01,0,0,0,.98,0,0,0,0,0,0,0,0]),
("silver","Silver","Mono",[0,.95,.05,0,0,.12,.92,.0,.01,.03,.0,.0,.01,0,.03]),
("ink","Blue ink","Mono",[.0,1.15,0,0,0,.05,1,.0,.03,.12,.02,.03,.0,.2,0]),
("nature","Nature","Scene",[1.28,1.06,.01,.05,-.35,0,.97,-.01,.02,0,.01,.02,0,0,0]),
("ocean","Ocean","Scene",[1.15,1.08,.01,-.5,-.1,.02,.97,-.03,.02,.06,0,.01,.02,.05,0]),
("food","Food","Scene",[1.30,1.06,.02,.3,.05,0,.93,.02,0,0,.03,.01,-.01,0,0]),
("night","Night","Scene",[1.10,1.12,.0,-.35,.25,.03,.86,-.01,0,.09,.03,.0,.03,.15,0]),
("snow","Snow","Scene",[.9,1.02,.05,-.3,.05,.04,.9,.0,.01,.03,.0,.01,.03,0,0])]
E_=[(1,"Blur","Basic"),(15,"Glow","Basic"),(17,"Zoom blur","Basic"),(14,"Lens","Basic"),(24,"Cinema bars","Basic"),(9,"Mosaic","Basic"),
(5,"Shake","Motion"),(6,"Beat zoom","Motion"),(20,"Strobe","Motion"),(13,"Wave","Motion"),
(2,"Glitch","Retro"),(7,"RGB split","Retro"),(3,"VHS","Retro"),(18,"Old film","Retro"),(4,"Grain","Retro"),(16,"Neon","Retro"),
(19,"Light leak","Light"),(22,"Bokeh","Light"),(21,"Snow","Light"),(23,"Rain","Light"),
(36,"Dust","Particles"),(29,"Gold dust","Particles"),(32,"Embers","Particles"),(38,"Stars","Particles"),(41,"Star speed","Particles"),(31,"Bubbles","Particles"),
(37,"Smoke","Smoke"),(34,"Fog","Smoke"),(39,"Colour smoke","Smoke"),(33,"Lightning","Smoke"),(40,"Sun rays","Smoke"),
(25,"Hearts","Festive"),(26,"Confetti","Festive"),(28,"Fireworks","Festive"),(27,"Sparkles","Festive"),(30,"Petals","Festive"),(42,"Marigold","Festive"),(35,"Neon frame","Festive"),
(8,"Mirror","Split"),(10,"Four","Split"),(11,"Three","Split"),(12,"Kaleido","Split")]
if __name__=="__main__":
    o="// Made by tools/make_looks.py\n\nclass FilterDef {\n  final String id, name, group;\n  final List<double> v;\n  const FilterDef(this.id, this.name, this.group, this.v);\n}\n\nconst filters = <FilterDef>[\n"
    for a,b,c,v in F: o+=f"  FilterDef('{a}', '{b}', '{c}', [{', '.join(str(float(x)) for x in v+[0])}]),\n"
    o+="];\n\nclass FxDef {\n  final int id;\n  final String name, group;\n  const FxDef(this.id, this.name, this.group);\n}\n\nconst effects = <FxDef>[\n"
    for a,b,c in E_: o+=f"  FxDef({a}, '{b}', '{c}'),\n"
    open("/home/claude/procut/lib/looks.dart","w").write(o+"];\n")

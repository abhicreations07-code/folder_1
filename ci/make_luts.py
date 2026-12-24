# Packs open .cube looks into app/a/luts.bin (33x33x33 RGB bytes each) and app/js/luts.js. Usage: make_luts.py <slay> <glass>
import sys,json,re
s,g=sys.argv[1:3];G=lambda n:f'{g}/luts/cube-srgb-33/{n}.cube';Y=lambda n:f'{s}/luts/slay-{n}.cube'
L=[('amber','Golden sunset','Cinema',Y('01-amber')),('film','Movie teal','Cinema',Y('04-film')),('portrait','Soft skin','Cinema',Y('05-portrait')),('neon','Night city','Cinema',Y('03-neon')),('fade','Matte film','Cinema',Y('02-fade')),
('c50','Daylight cinema','Cinema',G('cinestill-50d')),('c400','Modern cinema','Cinema',G('cinestill-400d')),('c800','Tungsten cinema','Cinema',G('cinestill-800t')),
('p160','Natural portrait','Film',G('kodak-portra-160')),('p400','Warm portrait','Film',G('kodak-portra-400')),('p800','Rich portrait','Film',G('kodak-portra-800')),('ek','Deep colour','Film',G('kodak-ektar-100')),('gold','Gold film','Film',G('kodak-gold-200')),('ultra','Bright holiday','Film',G('kodak-ultramax-400')),('plus','Old album','Film',G('kodak-colorplus-200')),('e100','Clean slide','Film',G('kodak-ektachrome-e100')),
('h400','Soft wedding','Film',G('fuji-pro-400h')),('xtra','Green street','Film',G('fuji-superia-xtra-400')),('ind','Cool street','Film',G('fuji-industrial-100')),('prov','True slide','Film',G('fuji-provia-100f')),('v50','Vivid nature','Film',G('fuji-velvia-50')),('v100','Vivid sky','Film',G('fuji-velvia-100')),
('trix','Classic black white','Black and white',G('kodak-trix-400-v2')),('acros','Fine black white','Black and white',G('fuji-acros-100-ii')),('xx','Cinema black white','Black and white',G('kodak-double-x-v2'))]
o=bytearray()
for i,n,k,f in L:
    v=[[float(x) for x in l.split()] for l in open(f) if re.match(r'^-?[\d.]',l)];assert len(v)==35937,(n,len(v));assert 'LUT_3D_SIZE 33' in open(f).read()
    # greys stay (almost) grey: the look colours the picture, it does not lay yellow over it
    if k!='Black and white':
        lu=lambda c:.2126*c[0]+.7152*c[1]+.0722*c[2];gr=[v[q*(1+33+33*33)] for q in range(33)];keep={'amber':.45,'gold':.35,'plus':.35}.get(i,.14)
        w=[]
        for q,r in enumerate(v):
            y=lu((q%33/32,q//33%33/32,q//1089/32))*32;a=int(y);f=y-a;b=min(32,a+1);g=[gr[a][c]*(1-f)+gr[b][c]*f for c in range(3)];l=lu(g);w.append([r[c]-(1-keep)*(g[c]-l) for c in range(3)])
        v=w
    for r in v:o+=bytes(min(255,max(0,round(x*255))) for x in r)
open('app/a/luts.bin','wb').write(o);open('app/js/luts.js','w').write('// Made by ci/make_luts.py. Looks: slay (slaycamera.com) and GlassMeter by Glass Works (glass-works.ai), both CC BY 4.0, renamed and packed.\nexport default '+json.dumps([[i,n,k] for i,n,k,f in L])+';\n')

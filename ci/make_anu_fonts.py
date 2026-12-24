"""Two small helper fonts for Anu text. ProLatin: Latin letters at U+E000 + code, made from Poppins (OFL). ProProbe: every sign equally wide, to see which signs a font has."""
import sys
from fontTools.ttLib import TTFont
from fontTools.subset import Subsetter,Options
from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen
o=Options();o.name_IDs=[0,13,14];o.notdef_outline=True
f=TTFont('app/a/fonts/Poppins.ttf');s=Subsetter(o);s.populate(unicodes=range(33,127));s.subset(f)
m=f.getBestCmap();n={0xE000+k:v for k,v in m.items()}
from fontTools.ttLib.tables._c_m_a_p import cmap_format_4
c=cmap_format_4(4);c.platformID,c.platEncID,c.language,c.cmap=3,1,0,n;f['cmap'].tables=[c]
for i,t in((1,'ProCut Latin'),(2,'Regular'),(4,'ProCut Latin'),(6,'ProCutLatin')):f['name'].setName(t,i,3,1,0x409)
from fontTools.ttLib.scaleUpem import scale_upem
u0=f['head'].unitsPerEm;scale_upem(f,round(u0*.72));f['head'].unitsPerEm=u0  # as small as the Telugu letters beside them
# spaces of 1 to 80 hundredths of the letter size, to put signs side by side
g=TTGlyphPen(None).glyph();order=list(f.getGlyphOrder())
for i in range(1,81):
    k='sp%d'%i;f['glyf'][k]=g;f['hmtx'][k]=(round(u0*i/100),0);c.cmap[0xE080+i]=k
f.save('app/a/fonts/ProLatin.ttf')
b=FontBuilder(1000,isTTF=True);b.setupGlyphOrder(['.notdef','x']);p=TTGlyphPen(None);p.moveTo((0,0));p.lineTo((10,0));p.lineTo((10,10));p.closePath();g=p.glyph()
u=set(range(0x20,0x100))|set(range(0xF020,0xF100))|{ord(bytes([i]).decode('cp1252',errors='ignore') or ' ') for i in range(128,160)}
b.setupCharacterMap({k:'x' for k in u});b.setupGlyf({'.notdef':g,'x':g});b.setupHorizontalMetrics({'.notdef':(500,0),'x':(7770,0)});b.setupHorizontalHeader(ascent=800,descent=-200);b.setupNameTable({'familyName':'ProProbe','styleName':'Regular'});b.setupOS2();b.setupPost();b.save('app/a/fonts/ProProbe.ttf')

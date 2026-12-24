# Original decorated backgrounds for invitations, drawn with cairo.
import cairocffi as C, math, random, os
from PIL import Image, ImageFilter
import numpy as np
W,H=1080,1920; O='assets/bg/'; random.seed(5)
def grad(ctx,a,b,c=None):
    g=C.RadialGradient(W/2,H*.45,60,W/2,H*.5,H*.72); g.add_color_stop_rgb(0,*a); 
    if c: g.add_color_stop_rgb(.5,*c)
    g.add_color_stop_rgb(1,*b); ctx.set_source(g); ctx.paint()
def gold(ctx,x0,y0,x1,y1,al=1):
    g=C.LinearGradient(x0,y0,x1,y1)
    for s,c in((0,(.72,.49,.16)),(.28,(1,.88,.55)),(.5,(.83,.6,.22)),(.74,(1,.92,.66)),(1,(.68,.45,.14))): g.add_color_stop_rgba(s,*c,al)
    ctx.set_source(g)
def petal(ctx,r0,r1,w):
    ctx.move_to(0,-r0); ctx.curve_to(w,-(r0+(r1-r0)*.35),w*.75,-(r0+(r1-r0)*.8),0,-r1); ctx.curve_to(-w*.75,-(r0+(r1-r0)*.8),-w,-(r0+(r1-r0)*.35),0,-r0)
def mandala(ctx,x,y,R,al=1,lw=2.2):
    ctx.save(); ctx.translate(x,y); gold(ctx,-R,-R,R,R,al); ctx.set_line_width(lw)
    for n,a,b,w in((16,.10,.30,.045),(24,.30,.46,.05),(16,.44,.66,.095),(32,.64,.78,.05),(24,.76,1.0,.085)):
        for i in range(n):
            ctx.save(); ctx.rotate(2*math.pi*i/n); petal(ctx,a*R,b*R,w*R); ctx.stroke(); petal(ctx,a*R+(b-a)*R*.22,b*R-(b-a)*R*.2,w*R*.5); ctx.stroke()
            ctx.arc(0,-b*R-R*.018,R*.009,0,7); ctx.fill(); ctx.restore()
    for r in(.09,.3,.45,.65,.77): ctx.arc(0,0,r*R,0,7); ctx.stroke()
    ctx.restore()
def flower(ctx,x,y,r,c1,c2):
    for k,(q,c) in enumerate(((1,c1),(.72,c2),(.44,c1))):
        n=14-k*3
        for i in range(n):
            a=2*math.pi*i/n+k*.3; ctx.save(); ctx.translate(x,y); ctx.rotate(a); g=C.LinearGradient(0,0,0,-r*q); g.add_color_stop_rgb(0,c[0]*.62,c[1]*.55,c[2]*.5); g.add_color_stop_rgb(1,*c); ctx.set_source(g); petal(ctx,0,r*q,r*q*.3); ctx.fill(); ctx.restore()
def leaf(ctx,x,y,a,l):
    ctx.save(); ctx.translate(x,y); ctx.rotate(a); g=C.LinearGradient(0,0,0,-l); g.add_color_stop_rgb(0,.05,.28,.1); g.add_color_stop_rgb(1,.24,.58,.2); ctx.set_source(g); petal(ctx,0,l,l*.2); ctx.fill(); ctx.set_source_rgba(.75,.9,.5,.5); ctx.set_line_width(1.6); ctx.move_to(0,0); ctx.line_to(0,-l*.93); ctx.stroke(); ctx.restore()
MO,MY=(1,.55,.08),(1,.78,.15)
def garlands(ctx):
    for i in range(27): x=i*W/26; leaf(ctx,x,-6,math.pi+random.uniform(-.13,.13),random.uniform(88,122))
    for x0,x1,s in((-40,W/2,170),(W/2,W+40,170)):
        for k in range(15): t=k/14; flower(ctx,x0+(x1-x0)*t,34+s*4*t*(1-t),30,*( (MO,MY) if k%2 else (MY,MO)))
    for x,n in((46,15),(W-46,15),(W/2,5)):
        for k in range(n): flower(ctx,x,70+k*47,24,*((MO,MY) if k%2 else (MY,MO)))
        leaf(ctx,x,70+n*47-14,math.pi,64)
def frame(ctx,al=1):
    gold(ctx,0,0,W,H,al)
    for d,w in((44,5),(60,1.8)):
        ctx.set_line_width(w); r=70; x,y,X,Y=d,d,W-d,H-d; ctx.new_path(); ctx.move_to(x+r,y); ctx.line_to(X-r,y); ctx.arc_negative(X,y,r,math.pi,math.pi/2); ctx.line_to(X,Y-r); ctx.arc_negative(X,Y,r,-math.pi/2,math.pi); ctx.line_to(x+r,Y); ctx.arc_negative(x,Y,r,0,-math.pi/2); ctx.line_to(x,y+r); ctx.arc_negative(x,y,r,math.pi/2,0); ctx.close_path(); ctx.stroke()
def lamp(ctx,x,y,s):
    ctx.save(); ctx.translate(x,y); ctx.scale(s,s)
    g=C.RadialGradient(0,-86,2,0,-86,150); g.add_color_stop_rgba(0,1,.8,.3,.75); g.add_color_stop_rgba(1,1,.5,0,0); ctx.set_source(g); ctx.arc(0,-86,150,0,7); ctx.fill()
    ctx.move_to(0,-140); ctx.curve_to(26,-92,22,-62,0,-58); ctx.curve_to(-22,-62,-26,-92,0,-140); g=C.LinearGradient(0,-140,0,-58); g.add_color_stop_rgb(0,1,.96,.7); g.add_color_stop_rgb(.6,1,.7,.1); g.add_color_stop_rgb(1,1,.35,.05); ctx.set_source(g); ctx.fill()
    gold(ctx,-90,-60,90,30); ctx.move_to(-92,-56); ctx.curve_to(-70,24,70,24,92,-56); ctx.curve_to(40,-38,-40,-38,-92,-56); ctx.fill(); ctx.rectangle(-9,2,18,80); ctx.fill(); ctx.move_to(-58,104); ctx.curve_to(-40,70,40,70,58,104); ctx.close_path(); ctx.fill(); ctx.restore()
def dots(ctx,n,al):
    for _ in range(n): r=random.uniform(.8,3.2); ctx.set_source_rgba(1,.86,.5,random.uniform(.1,al)); ctx.arc(random.uniform(0,W),random.uniform(0,H),r,0,7); ctx.fill()
def balloon(ctx,x,y,r,c):
    ctx.set_source_rgba(1,1,1,.45); ctx.set_line_width(2); ctx.move_to(x,y+r*1.2); ctx.curve_to(x+20,y+r*2,x-24,y+r*2.8,x+6,y+r*4); ctx.stroke()
    ctx.save(); ctx.translate(x,y); ctx.scale(1,1.2); g=C.RadialGradient(-r*.35,-r*.4,r*.05,0,0,r); g.add_color_stop_rgb(0,*[min(1,v+.45) for v in c]); g.add_color_stop_rgb(.45,*c); g.add_color_stop_rgb(1,*[v*.55 for v in c]); ctx.set_source(g); ctx.arc(0,0,r,0,7); ctx.fill(); ctx.restore()
def make(name,f):
    s=C.ImageSurface(C.FORMAT_RGB24,W,H); ctx=C.Context(s); f(ctx); a=np.frombuffer(s.get_data(),'u1').reshape(H,W,4)[...,2::-1].copy()
    n=np.random.default_rng(1).normal(0,2.2,(H,W,1)); Image.fromarray(np.clip(a+n,0,255).astype('u1')).save(O+name+'.jpg',quality=86)
def wed1(c): grad(c,(.60,.05,.09),(.20,.005,.03)); mandala(c,W/2,H*.47,470,.30); dots(c,260,.5); frame(c); garlands(c); lamp(c,150,H-170,1.05); lamp(c,W-150,H-170,1.05)
def wed2(c): grad(c,(.03,.34,.24),(.005,.11,.09)); mandala(c,0,H,560,.55); mandala(c,W,0,560,.55); mandala(c,W/2,H*.47,330,.16); dots(c,240,.5); frame(c)
def wed3(c): grad(c,(1,.97,.89),(.94,.83,.64)); mandala(c,W/2,H*.47,480,.45); frame(c); garlands(c)
def wed4(c): grad(c,(.36,.09,.42),(.10,.015,.17)); mandala(c,W/2,30,430,.75); mandala(c,W/2,H-20,430,.75); dots(c,420,.6); frame(c)
def bday1(c):
    grad(c,(.98,.45,.62),(.36,.10,.52),(.78,.24,.62)); cs=[(1,.76,.2),(.25,.75,1),(1,.35,.45),(.5,.9,.5),(.95,.95,1)]
    for x,y,r,i in((110,250,92,0),(250,130,80,1),(970,230,98,2),(820,110,76,3),(80,520,66,4),(1010,520,70,0),(540,90,70,2)): balloon(c,x,y,r,cs[i])
    for _ in range(190): c.save(); c.translate(random.uniform(0,W),random.uniform(H*.1,H)); c.rotate(random.uniform(0,6)); c.set_source_rgba(*random.choice(cs),.8); c.rectangle(-8,-4,16,8); c.fill(); c.restore()
def bday2(c):
    grad(c,(.12,.18,.42),(.02,.03,.12)); dots(c,900,.8); mandala(c,W/2,H*.47,430,.14); frame(c)
    for x,y,r in((130,260,82),(960,250,88),(250,150,66),(840,140,62)): balloon(c,x,y,r,(.95,.72,.25))
def home1(c): grad(c,(1,.80,.36),(.86,.36,.06)); mandala(c,W/2,H*.47,480,.5); frame(c); garlands(c); lamp(c,160,H-180,1.15); lamp(c,W-160,H-180,1.15)
def home2(c): grad(c,(.98,.96,.88),(.80,.87,.72)); mandala(c,W/2,H-10,520,.7); frame(c); garlands(c)
if __name__=='__main__':
    for n,f in dict(wed1=wed1,wed2=wed2,wed3=wed3,wed4=wed4,bday1=bday1,bday2=bday2,home1=home1,home2=home2).items(): make(n,f)
    S=Image.new('RGB',(8*274,484))
    for i,n in enumerate('wed1 wed2 wed3 wed4 bday1 bday2 home1 home2'.split()): S.paste(Image.open(O+n+'.jpg').resize((270,480)),(i*274,0))
    S.save('/tmp/bg.png')

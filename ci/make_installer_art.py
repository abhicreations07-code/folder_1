# Draws the pictures of the installer from the app's own home page scene. Needs a server on 8123 that shows app/.
import io,os
from PIL import Image
from playwright.sync_api import sync_playwright
OUT=os.path.join(os.path.dirname(__file__),'..','build','installer')
H="""<style>@font-face{font-family:Outfit;src:url(/a/fonts/Outfit.ttf);font-weight:100 900}*{box-sizing:border-box}body{margin:0;background:#0E0F11;font-family:Outfit;color:#fff}#h{position:relative;width:780px;height:330px;overflow:hidden}#h canvas{position:absolute;left:0;top:0;width:780px;height:330px}#h:after{content:"";position:absolute;inset:0;background:linear-gradient(90deg,#05070bb0,#0000 62%),linear-gradient(#0000 62%,#0E0F11 100%)}
.l{position:absolute;left:40px;top:128px;z-index:2;font-size:76px;font-weight:700;letter-spacing:-.03em;line-height:1;background:linear-gradient(100deg,#FFFFFF,#E8E8EC 60%,#BDBDC4);-webkit-background-clip:text;color:transparent}.p{position:absolute;left:44px;top:212px;z-index:2;font-size:18px;color:#ffffffd8}
.b{width:176px;height:48px;border-radius:24px;background:linear-gradient(#F6F6F8,#CDCDD3);color:#151517;font-weight:600;font-size:17px;display:grid;place-items:center}
#s{position:relative;width:164px;height:314px;overflow:hidden}#s canvas{position:absolute;left:-250px;top:0;width:520px;height:314px}#s:after{content:"";position:absolute;inset:0;background:linear-gradient(#05070b66,#0000 50%,#05070baa)}#s b{position:absolute;left:18px;top:22px;z-index:2;font-size:34px;letter-spacing:-.03em;color:#F2F2F4}</style><div id=h><canvas id=c></canvas><div class=l>ProCut</div><div class=p>Video editor for Windows</div></div><div id=s><canvas id=d></canvas><b>ProCut</b></div><div class=b id=b1>Install</div><div class=b id=b2>Open ProCut</div>"""
with sync_playwright() as p:
    b=p.chromium.launch(args=['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist'])
    for k in (100,125,150,175,200):
        c=b.new_context(viewport={'width':800,'height':900},device_scale_factor=k/100,reduced_motion='reduce');g=c.new_page();g.goto('http://localhost:8123/js/luts.js');g.set_content(H)
        g.evaluate("async k=>{await document.fonts.load('700 40px Outfit');const m=await import('/js/scene.js');for(const id of['c','d']){const e=document.getElementById(id);Object.defineProperty(e,'clientWidth',{value:Math.round(e.getBoundingClientRect().width*k)});Object.defineProperty(e,'clientHeight',{value:Math.round(e.getBoundingClientRect().height*k)});await m.scene(e);}}",k/100);g.wait_for_timeout(1500)
        d=f'{OUT}/{k}';os.makedirs(d,exist_ok=True)
        for i,n in (('h','hero'),('b1','install'),('b2','open')):
            Image.open(io.BytesIO(g.locator('#'+i).screenshot())).convert('RGB').save(f'{d}/{n}.bmp')
        if k==200:Image.open(io.BytesIO(g.locator('#s').screenshot())).convert('RGB').save(f'{OUT}/side.bmp')
        c.close()

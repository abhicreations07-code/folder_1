"""Turns the lists of the phone app into data.js, so both apps have the same looks."""
import re,json,glob,os
R='/home/claude/procut/'; L=lambda f:open(R+'lib/'+f).read()
def tuples(src,name): return [m for m in re.findall(name+r"\((.*?)\),?\n",src)]
q=lambda s:json.loads('['+s.replace("'",'"')+']')
out={};MORE=[]
out['filters']=[dict(zip(('id','name','group','v'),q(x))) for x in tuples(L('looks.dart'),r"  FilterDef")]
out['effects']=[dict(zip(('id','name','group'),q(x))) for x in tuples(L('looks.dart'),r"  FxDef")]
out['transitions']=[dict(zip(('id','name','group'),q(x))) for x in re.findall(r"TrDef\(('[^)]*')\)",L('transitions.dart'))]
for n in('tunes','sfx'): out[n]=[dict(zip(('id','name','group','ms'),q(x))) for x in re.findall(r"  Tune\(('[^)]*)\)",L(n+'.dart'))]
o=L('overs.dart')
out['fonts']=[q(x) for x in re.findall(r"  \(('[^']+', '[^']+')\),",o[:o.index('const textColors')])]
for f in sorted(os.listdir('app/a/fonts')):
    n=f[:-4]
    if n in('Montserrat','Cinzel','Oswald','Lobster','GreatVibes','Raleway','Marcellus','Righteous','Satisfy','AbrilFatface'): out['fonts'].append([n,re.sub(r'(?<=[a-z])(?=[A-Z])',' ',n)])
hexs=lambda s:re.sub(r'0xFF([0-9A-F]{6})',r'"#\1"',s)
b=o[o.index('const textStyles'):]; b=b[b.index('['):b.index('];')+1]
out['textStyles']=json.loads(re.sub(r',\s*\]',']',hexs(b).replace("'",'"')))
b=o[o.index('const textColors'):]; b=b[b.index('['):b.index('];')+1]; out['textColors']=json.loads(re.sub(r',\s*\]',']',hexs(b)))
m=re.search(r"'(😀[^']*)'",L('panels.dart')).group(1); out['stickers']=m.split(' ')
for k in(0,1):
    f=f'/tmp/more_{k}.json'
    if os.path.exists(f):
        for x in json.load(open(f)): MORE.append(x)
order=['Premium','Cinematic','Camera','Basic','Light','3D','Festive','Liquid','Action','Glitch','Shapes','More']
out['transitions']=sorted(out['transitions']+[{k:x[k] for k in('id','name','group')} for x in MORE],key=lambda t:order.index(t['group']))
sh={}
for f in glob.glob(R+'assets/shaders/*.glsl'): sh[os.path.basename(f)[:-5]]=open(f).read()
out['shaders']=sh; out['tr']={os.path.basename(f)[:-5]:open(f).read() for f in glob.glob(R+'assets/shaders/tr/*.glsl')}
out['tr'].update({x['id']:x['src'] for x in MORE})
open('app/js/data.js','w').write('// Made by ci/make_data.py\nexport default '+json.dumps(out,ensure_ascii=False)+';\n')
print({k:len(v) for k,v in out.items()})

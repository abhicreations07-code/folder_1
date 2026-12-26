import re,sys
try: s=open('u.xml').read()
except OSError: s=''
for m in re.finditer(r'<node[^>]*>',s):
    n=m.group(0)
    if f'"{sys.argv[1]}"' in n:
        b=list(map(int,re.findall(r'\d+',re.search(r'bounds="([^"]*)"',n).group(1))));print((b[0]+b[2])//2,(b[1]+b[3])//2);break

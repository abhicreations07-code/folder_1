set -e
mkdir -p assets/demo; O=assets/demo; F="-hide_banner -loglevel error -y"
Z(){ echo "scale=$2:$3:force_original_aspect_ratio=increase,crop=$2:$3,zoompan=z='1+0.0016*on':x='iw/2-(iw/zoom/2)+20*sin(on/14)':y='ih/2-(ih/zoom/2)':d=1:s=$1:fps=30"; }
ffmpeg $F -loop 1 -framerate 30 -i demo/a.jpg -f lavfi -i "sine=f=330:r=44100" -vf "$(Z 1080x1920 1620 2880)" -t 5 -c:v libx264 -preset veryfast -crf 24 -pix_fmt yuv420p -c:a aac $O/v1.mp4
# filmed sideways, like phones do: rotation is only written in the file
ffmpeg $F -loop 1 -framerate 30 -i demo/b.jpg -f lavfi -i "sine=f=440:r=48000" -vf "$(Z 1080x1920 1620 2880),transpose=1" -t 4 -c:v libx264 -preset veryfast -crf 24 -pix_fmt yuv420p -c:a aac /tmp/r.mp4
ffmpeg $F -display_rotation:v:0 90 -i /tmp/r.mp4 -c copy $O/v2.mp4
cp demo/c.jpg $O/p1.jpg; cp demo/a.jpg $O/p2.jpg; cp demo/d.jpg $O/p3.jpg; cp demo/b.jpg $O/p4.jpg
python3 - <<'P'
from PIL import Image,ImageDraw
i=Image.new('RGBA',(600,240),(0,0,0,0));d=ImageDraw.Draw(i);d.rounded_rectangle((8,8,592,232),50,fill=(255,194,71,255));d.ellipse((40,50,180,190),fill=(27,19,0,255));d.rounded_rectangle((220,70,540,110),18,fill=(27,19,0,255));d.rounded_rectangle((220,135,450,170),16,fill=(27,19,0,255));i.save('assets/demo/logo.png')
W,H=1080,1920
b=Image.open('demo/b.jpg').convert('RGB');k=max(700/b.width,1100/b.height);b=b.resize((int(b.width*k)+1,int(b.height*k)+1)).crop((0,0,700,1100));m=Image.new('L',(700,1100),0);d=ImageDraw.Draw(m);d.ellipse((150,20,550,480),fill=255);d.rounded_rectangle((40,440,660,1300),160,fill=255)
g=Image.new('RGB',(W,H),(24,184,64));g.paste(b,(190,820),m);g.save('/tmp/g.png')
P
ffmpeg $F -loop 1 -framerate 30 -i /tmp/g.png -t 6 -c:v libx264 -preset veryfast -crf 22 -pix_fmt yuv420p $O/green.mp4
ffmpeg $F -loop 1 -framerate 30 -i demo/d.jpg -vf "$(Z 1920x1080 2880 1620)" -t 8 -c:v libx264 -preset veryfast -crf 24 -pix_fmt yuv420p $O/v3.mp4
ffmpeg $F -f lavfi -i "aevalsrc='0.35*sin(2*PI*(220+110*floor(mod(t*2,4)))*t)*exp(-3*mod(t,0.5))':d=30:s=44100" -c:a libmp3lame -b:a 128k $O/song.mp3 || ffmpeg $F -f lavfi -i "sine=f=220:d=30" $O/song.mp3
# a reel filmed while the song played from a phone speaker: weak, thin, with room noise; it begins at 7.3 s of the song
ffmpeg $F -loop 1 -framerate 30 -t 12 -i demo/b.jpg -ss 7.3 -t 12 -i assets/music/party.m4a -f lavfi -t 12 -i "anoisesrc=c=pink:a=0.05:r=48000" -filter_complex "[1:a]aresample=48000,highpass=f=350,lowpass=f=4200,aecho=0.8:0.5:23|37:0.3|0.2,volume=0.35[a];[a][2:a]amix=inputs=2:normalize=0[s];[0:v]scale=720:1280:force_original_aspect_ratio=increase,crop=720:1280[v]" -map "[v]" -map "[s]" -c:v libx264 -preset veryfast -crf 26 -pix_fmt yuv420p -c:a aac -b:a 128k $O/lips.mp4
for i in 1 2; do s=$([ $i = 1 ] && echo a || echo c); ffmpeg $F -i demo/$s.jpg -vf "scale=2400:-2:flags=lanczos,noise=alls=4:allf=t" -q:v 1 $O/big$i.jpg; done
sed -i 's|    #DEMO|    - assets/demo/|' pubspec.yaml; ls -la $O

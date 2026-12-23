set -e
mkdir -p assets/demo; O=assets/demo; F="-hide_banner -loglevel error -y"
Z(){ echo "scale=$2:$3:force_original_aspect_ratio=increase,crop=$2:$3,zoompan=z='1+0.0016*on':x='iw/2-(iw/zoom/2)+20*sin(on/14)':y='ih/2-(ih/zoom/2)':d=1:s=$1:fps=30"; }
ffmpeg $F -loop 1 -framerate 30 -i demo/a.jpg -f lavfi -i "sine=f=330:r=44100" -vf "$(Z 1080x1920 1620 2880)" -t 5 -c:v libx264 -preset veryfast -crf 24 -pix_fmt yuv420p -c:a aac $O/v1.mp4
# filmed sideways, like phones do: rotation is only written in the file
ffmpeg $F -loop 1 -framerate 30 -i demo/b.jpg -f lavfi -i "sine=f=440:r=48000" -vf "$(Z 1080x1920 1620 2880),transpose=1" -t 4 -c:v libx264 -preset veryfast -crf 24 -pix_fmt yuv420p -c:a aac /tmp/r.mp4
ffmpeg $F -display_rotation:v:0 90 -i /tmp/r.mp4 -c copy $O/v2.mp4
cp demo/c.jpg $O/p1.jpg
ffmpeg $F -loop 1 -framerate 30 -i demo/d.jpg -vf "$(Z 1920x1080 2880 1620)" -t 8 -c:v libx264 -preset veryfast -crf 24 -pix_fmt yuv420p $O/v3.mp4
ffmpeg $F -f lavfi -i "aevalsrc='0.35*sin(2*PI*(220+110*floor(mod(t*2,4)))*t)*exp(-3*mod(t,0.5))':d=30:s=44100" -c:a libmp3lame -b:a 128k $O/song.mp3 || ffmpeg $F -f lavfi -i "sine=f=220:d=30" $O/song.mp3
sed -i 's|    #DEMO|    - assets/demo/|' pubspec.yaml; ls -la $O

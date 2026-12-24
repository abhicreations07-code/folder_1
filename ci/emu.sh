#!/bin/bash
mkdir -p out; PK=com.abhicreations.procut
adb root; sleep 3; adb wait-for-device
adb shell settings put global window_animation_scale 0
adb shell settings put global hide_error_dialogs 1
adb logcat -c; adb logcat -G 8M
adb install -r demo.apk || exit 1
adb logcat -v time > out/full.log & L=$!
adb shell "mkdir -p /data/data/$PK/files; echo ${PART:-1} > /data/data/$PK/files/part; chown -R \$(stat -c %u:%g /data/data/$PK) /data/data/$PK/files; restorecon -R /data/data/$PK/files"
adb shell appops set $PK WRITE_SETTINGS allow; adb shell pm grant $PK android.permission.RECORD_AUDIO
adb shell am start -W -n $PK/.MainActivity
END=$((SECONDS+2700)); seen=0
while [ $SECONDS -lt $END ]; do
  grep -a "PC:" out/full.log | sed 's/.*PC:/PC:/' | tr -d '\r' > out/pc.log
  n=$(wc -l < out/pc.log)
  while [ $seen -lt $n ]; do seen=$((seen+1)); l=$(sed -n "${seen}p" out/pc.log); echo "$l"
    case "$l" in "PC:SHOT "*) timeout 25 adb exec-out screencap -p > "out/${l#PC:SHOT }.png"; adb shell "touch /data/data/$PK/files/ack_${l#PC:SHOT }; chmod 666 /data/data/$PK/files/ack_*";;
      "PC:FAIL preview"*|"PC:FAIL playback"*) adb shell "debuggerd -b \$(pidof $PK)" > "out/threads_$seen.txt" 2>&1;; "PC:HOLD "*) set -- ${l#PC:HOLD }; M=""; for k in 1 2 3 4 5 6 7 8; do M="$M input motionevent MOVE $(($1+($3-$1)*k/8)) $2;"; done; adb shell "input motionevent DOWN $1 $2; sleep 1; $M input motionevent UP $3 $2; touch /data/data/$PK/files/ack_in; chmod 666 /data/data/$PK/files/ack_in";;
      "PC:INPUT "*) adb shell input ${l#PC:INPUT }; adb shell "touch /data/data/$PK/files/ack_in; chmod 666 /data/data/$PK/files/ack_in";; "PC:END"*) END=0;; esac; done
  adb shell pidof $PK > /dev/null || { sleep 2; echo "APP DIED"; break; }
  sleep 0.5
done
kill $L
D=/data/data/$PK/files; [ -n "$(ls out/threads* 2>/dev/null)" ] || true; adb pull $D/result.txt out/ ; adb pull $D/t out/ 2>/dev/null; adb shell settings get system ringtone; adb shell settings get system notification_sound; for s in 720 1080 2160 slides invite; do adb pull $D/out_$s.mp4 out/ 2>/dev/null; done
grep -aE " E/|FATAL|AndroidRuntime|ProCut|Media3|Transformer|CompositionPlayer|flutter " out/full.log | tail -400 > out/err.log
for f in out/out_*.mp4; do [ -f "$f" ] || continue; ffprobe -v error -show_entries stream=codec_name,width,height,r_frame_rate,duration,bit_rate,nb_frames:stream_side_data=rotation -of compact "$f" | tee "$f.txt"
  ffmpeg -hide_banner -loglevel error -y -i "$f" -vf "fps=2,scale=180:-2,tile=9x5" -frames:v 1 "$f.jpg"; done
rm -f out/full.log.gz; gzip out/full.log; cat out/result.txt

mkdir -p out; P=com.abhicreations.chinnari
A="timeout 60 adb"
adb wait-for-device; for k in 1 2 3; do adb devices; timeout 200 adb install -r build/app/outputs/flutter-apk/app-release.apk && break; adb kill-server; sleep 8; adb start-server; done
shot() { $A exec-out screencap -p > out/$1.png; echo "shot $1"; }
tap() { $A shell input tap $1 $2; sleep 3; }
$A logcat -c; $A shell monkey -p $P -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1; sleep 14; shot 0_banner
tap 480 700; sleep 4; shot 1_song
tap 560 210; sleep 4; shot 2_video
sleep 8; shot 3_video_next
tap 760 210; sleep 3; shot 4_flow
tap 135 2170; sleep 5; shot 5_nav_home
$A logcat -d | grep -E "FATAL|E flutter|E/flutter" | tail -40 > out/log.txt; cat out/log.txt
[ "$(stat -c%s out/2_video.png)" -gt 30000 ] && [ "$(stat -c%s out/4_flow.png)" -gt 30000 ] && touch out/ok
true

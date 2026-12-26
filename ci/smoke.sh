mkdir -p out; P=com.abhicreations.chinnari
A="timeout 25 adb"
timeout 120 adb install -r build/app/outputs/flutter-apk/app-release.apk
shot() { $A exec-out screencap -p > out/$1.png; echo "shot $1"; }
tap() { $A shell input tap $1 $2; sleep 3; }
$A logcat -c; $A shell monkey -p $P -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1; sleep 14; shot 0_banner
tap 480 700; sleep 4; shot 1_song
tap 812 1870; shot 2_next
tap 268 1870; shot 3_previous
tap 487 212; shot 4_video
$A shell input swipe 500 1700 500 500 160; sleep 3; shot 5_video_wide
tap 278 212; shot 6_song_second
tap 748 212; shot 7_flow
$A shell input swipe 500 1700 500 500 160; sleep 3; shot 8_flow_third
$A shell input tap 487 212; sleep 1; shot 9_no_video
$A logcat -d | grep -E "FATAL|E flutter|E/flutter" | tail -40 > out/log.txt; cat out/log.txt
true

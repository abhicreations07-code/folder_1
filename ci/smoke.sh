mkdir -p out; P=com.abhicreations.chinnari
adb install -r build/app/outputs/flutter-apk/app-release.apk
shot() { timeout 20 adb exec-out screencap -p > out/$1.png; echo "shot $1"; }
tap() { timeout 40 adb shell uiautomator dump /sdcard/u.xml >/dev/null 2>&1; timeout 10 adb pull /sdcard/u.xml u.xml >/dev/null 2>&1; cp u.xml out/last.xml
  XY=$(python3 ci/find.py "$1"); echo "$1 -> $XY" | tee -a out/taps.txt; [ -n "$XY" ] && adb shell input tap $XY; }
adb logcat -c; adb shell monkey -p $P -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1; sleep 14
adb shell uiautomator dump /sdcard/u.xml >/dev/null 2>&1; sleep 1; shot 0_banner
adb shell input tap 480 700; sleep 6; shot 1_song
tap Next; sleep 2; shot 2_next
tap Previous; sleep 2; shot 3_previous
tap Video; sleep 2; shot 4_video
adb shell input swipe 500 1700 500 500 160; sleep 2; shot 5_video_wide
tap Song; sleep 2; shot 6_song_second
tap 'Music Flow'; sleep 2; shot 7_flow
adb shell input swipe 500 1700 500 500 160; sleep 2; shot 8_flow_third
tap Video; sleep 1; shot 9_no_video
adb logcat -d | grep -E "FATAL|E flutter|E/flutter" | tail -40 > out/log.txt; cat out/log.txt out/taps.txt
true

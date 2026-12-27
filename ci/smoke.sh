set -x
mkdir -p out
adb install -r build/app/outputs/flutter-apk/app-release.apk
A=com.abhicreations.maniraj
adb shell monkey -p $A -c android.intent.category.LAUNCHER 1
sleep 25; adb exec-out screencap -p > out/1_first.png
adb shell input keyevent 4; sleep 3; adb exec-out screencap -p > out/2.png
adb shell am force-stop $A; adb shell monkey -p $A -c android.intent.category.LAUNCHER 1; sleep 14; adb exec-out screencap -p > out/3_again.png
W=$(adb shell wm size | sed 's/.*: //;s/x.*//'); H=$(adb shell wm size | sed 's/.*x//' | tr -d '\r')
adb shell input tap $((W*9/10)) $((H*96/100)); sleep 4; adb exec-out screencap -p > out/4_profile.png
for i in 1 2 3; do adb shell input swipe $((W/2)) $((H*8/10)) $((W/2)) $((H*3/10)) 300; sleep 1; done; sleep 2; adb exec-out screencap -p > out/5_profile_end.png
adb logcat -d | grep -iE "flutter|FATAL" | tail -30 > out/log.txt
true

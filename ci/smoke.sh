set -x
mkdir -p out
adb install -r build/app/outputs/flutter-apk/app-release.apk
A=com.abhicreations.maniraj
adb shell monkey -p $A -c android.intent.category.LAUNCHER 1
sleep 25
W=$(adb shell wm size | sed 's/.*: //;s/x.*//'); H=$(adb shell wm size | sed 's/.*x//' | tr -d '\r')
S() { adb exec-out screencap -p > out/$1.png; }
S 1_ch; adb shell input tap $((W/2)) $((H*85/100)); sleep 1; adb shell input keyevent 4; sleep 2
for i in 1 2 3 4 5 6; do adb shell input swipe $((W/2)) $((H*7/10)) $((W/2)) $((H*4/10)) 500; sleep 2; S 2_$i; done
D=$(adb shell wm density | sed 's/.*: //' | tr -d '\r')
T=$((D*138/160))
adb shell input tap $((W*3/4)) $T; sleep 9; S 3_preview
adb shell "input tap $((W*35/100)) $((H*38/100)); input tap $((W*35/100)) $((H*38/100))"; sleep 2; S 4_double
adb shell input swipe $((W*7/10)) $((H/2)) $((W*3/10)) $((H*45/100)) 400; sleep 2; S 5_moved
adb shell input tap $((W-D*39/160)) $((H-D*175/160)); sleep 2; S 6_button
adb logcat -d | grep -iE "flutter|FATAL" | tail -30 > out/log.txt
true

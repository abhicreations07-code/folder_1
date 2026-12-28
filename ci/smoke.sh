set -x
mkdir -p out
adb install -r build/app/outputs/flutter-apk/app-release.apk
adb shell settings put global hide_error_dialogs 1
adb shell am force-stop com.google.android.apps.nexuslauncher
A=com.abhicreations.maniraj
adb shell monkey -p $A -c android.intent.category.LAUNCHER 1
sleep 25
W=$(adb shell wm size | sed 's/.*: //;s/x.*//'); H=$(adb shell wm size | sed 's/.*x//' | tr -d '\r')
S() { adb exec-out screencap -p > out/$1.png; }
D=$(adb shell wm density | sed 's/.*: //' | tr -d '\r')
adb shell am force-stop $A; adb shell monkey -p $A -c android.intent.category.LAUNCHER 1; sleep 22
S 0_update; adb shell input tap $((W/2)) $((H/2+D*58/160)); sleep 2; S 0_update2; sleep 60; S 0_update3
adb shell appops set $A REQUEST_INSTALL_PACKAGES allow; adb shell input keyevent 4; sleep 3; S 0_update4
adb shell input tap $((W/2)) $((H/2+D*78/160)); sleep 12; S 0_update5
adb shell am force-stop $A; adb shell monkey -p $A -c android.intent.category.LAUNCHER 1; sleep 22
adb shell input keyevent 4; sleep 2; S 1_wide
for i in 1 2 3; do adb shell input swipe $((W/2)) $((H*75/100)) $((W/2)) $((H*30/100)) 600; sleep 2; S 2_$i; done
D=$(adb shell wm density | sed 's/.*: //' | tr -d '\r')
T=$((D*138/160))
adb shell input tap $((W*3/4)) $T; sleep 25; S 3_preview
adb shell "input tap $((W*35/100)) $((H*38/100)); input tap $((W*35/100)) $((H*38/100))"; sleep 2; S 4_double
adb shell input swipe $((W*7/10)) $((H/2)) $((W*3/10)) $((H*45/100)) 400; sleep 2; S 5_moved
adb shell input tap $((W-D*39/160)) $((H-D*175/160)); sleep 2; S 6_button; adb shell input keyevent 4; sleep 3; S 7_back; adb shell am force-stop $A; adb shell monkey -p $A -c android.intent.category.LAUNCHER 1; sleep 12; S 8_again
adb logcat -d | grep -iE "flutter|FATAL" | tail -30 > out/log.txt
true

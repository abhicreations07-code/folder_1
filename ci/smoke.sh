set -x
mkdir -p out
adb install -r build/app/outputs/flutter-apk/app-release.apk
adb shell settings put global hide_error_dialogs 1
adb shell am force-stop com.google.android.apps.nexuslauncher
A=com.abhicreations.maniraj
adb shell monkey -p $A -c android.intent.category.LAUNCHER 1
sleep 32; adb logcat -d | grep "FACE " > out/face0.txt
W=$(adb shell wm size | sed 's/.*: //;s/x.*//'); H=$(adb shell wm size | sed 's/.*x//' | tr -d '\r')
S() { adb exec-out screencap -p > out/$1.png; }
D=$(adb shell wm density | sed 's/.*: //' | tr -d '\r')
adb shell am force-stop $A; adb shell monkey -p $A -c android.intent.category.LAUNCHER 1; sleep 22
S 0_update; adb shell input tap $((W/2)) $((H/2+D*58/160)); sleep 2; S 0_update2; sleep 60; S 0_update3
adb shell appops set $A REQUEST_INSTALL_PACKAGES allow; adb shell input keyevent 4; sleep 3; S 0_update4
adb shell input tap $((W/2)) $((H/2+D*78/160)); sleep 12; S 0_update5
adb shell am force-stop $A; adb shell monkey -p $A -c android.intent.category.LAUNCHER 1; sleep 22
adb shell input keyevent 4; sleep 2; S 1_wide
S 2_3
adb shell input swipe $((W/2)) $((H*80/100)) $((W/2)) $((H*20/100)) 250; sleep 3; S 3_preview
adb shell input swipe $((W*80/100)) $((H*50/100)) $((W*15/100)) $((H*50/100)) 250; sleep 2; S 6_which
adb shell input swipe $((W/2)) $((H*25/100)) $((W/2)) $((H*85/100)) 250; sleep 2; adb shell input swipe $((W/2)) $((H*50/100)) $((W/2)) $((H*85/100)) 400; sleep 1; S 6_key; sleep 3; S 7_jpg
adb shell input tap $((W/2)) $((H*45/100)); sleep 2; S 8_after
# HOLD: finger pulled far down and still on the screen
(adb shell input swipe $((W/2)) $((H*50/100)) $((W/2)) $((H*58/100)) 3000 &) ; sleep 2; S 9_hold; sleep 4; S 9_back
for i in 1 2 3; do adb shell input swipe $((W/2)) $((H*75/100)) $((W/2)) $((H*30/100)) 180; sleep 1; adb shell input swipe $((W/2)) $((H*30/100)) $((W/2)) $((H*75/100)) 180; sleep 1; done
adb shell dumpsys gfxinfo $A | head -40 > out/gfx.txt
adb logcat -d | grep "FACE " > out/face.txt
adb logcat -d | grep -iE "flutter|FATAL|FACE " | tail -60 > out/log.txt
true

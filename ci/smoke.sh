set -x
mkdir -p out
adb install -r -g build/app/outputs/flutter-apk/app-release.apk
adb shell settings put global hide_error_dialogs 1
adb shell am force-stop com.google.android.apps.nexuslauncher
A=com.abhicreations.maniraj
S() { adb exec-out screencap -p > out/$1.png; }
W=$(adb shell wm size | sed 's/.*: //;s/x.*//'); H=$(adb shell wm size | sed 's/.*x//' | tr -d '\r')
O() { adb shell am force-stop $A; adb shell monkey -p $A -c android.intent.category.LAUNCHER 1; }
adb emu geo fix 79.9929 14.9132
O; sleep 32; adb logcat -d | grep "FACE " > out/face0.txt
O; sleep 20; adb shell input keyevent 4; sleep 6; S m1; for i in 1 2 3 4 5 6; do adb emu geo fix 79.99$((i+20)) 14.91$((i+50)); sleep 4; done; S m2; sleep 6; S m3; adb shell input tap $((W*9/10)) $((H*70/100)); sleep 5; S m3b
adb shell dumpsys notification --noredact | grep -A25 "$A" | grep -iE "title|text" > out/notif.txt
adb shell dumpsys activity services $A | head -30 > out/service.txt
adb shell input keyevent 3; sleep 3; for i in 1 2 3; do adb emu geo fix 79.98$((i+20)) 14.92$((i+50)); sleep 5; done; S m4_home
O; sleep 18; adb shell input keyevent 4; sleep 4; S p1; adb shell input swipe $((W/2)) $((H/2)) $((W/4)) $((H/3)) 500; sleep 3; S p2
O; sleep 15; S h1
adb logcat -d | grep -iE "flutter|FATAL|FACE |TRIP|AndroidRuntime|mbgl|maplibre" | tail -150 > out/log.txt
true

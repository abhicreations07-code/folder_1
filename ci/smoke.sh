set -x
mkdir -p out
adb install -r build/app/outputs/flutter-apk/app-release.apk
adb shell settings put global hide_error_dialogs 1
adb shell am force-stop com.google.android.apps.nexuslauncher
A=com.abhicreations.maniraj
W=$(adb shell wm size | sed 's/.*: //;s/x.*//'); H=$(adb shell wm size | sed 's/.*x//' | tr -d '\r'); D=$(adb shell wm density | sed 's/.*: //' | tr -d '\r')
S() { adb exec-out screencap -p > out/$1.png; }
adb shell monkey -p $A -c android.intent.category.LAUNCHER 1; sleep 40; S 0_start
adb shell input keyevent 4; sleep 3; S 1_back
adb shell monkey -p $A -c android.intent.category.LAUNCHER 1; sleep 15; S 2_who
adb shell input tap $((W/2)) $((D*375/160)); sleep 4; S 3_owner
adb shell input keyevent 4; sleep 3
adb shell input tap $((W/2)) $((D*530/160)); sleep 4; S 4_staff
adb shell input tap $((W/2)) $((D*345/160)); sleep 3; adb shell input text nobody@x.in; sleep 2; S 5_type
adb logcat -d | grep -iE "flutter|FATAL" | tail -30 > out/log.txt
true

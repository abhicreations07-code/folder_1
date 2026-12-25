mkdir -p out; P=com.abhicreations.maniraj
adb install -r build/app/outputs/flutter-apk/app-release.apk
shot() { adb exec-out screencap -p > out/$1.png; }
adb logcat -c
adb shell monkey -p $P -c android.intent.category.LAUNCHER 1; sleep 14; shot 1_open
tap() { # by text
  adb shell uiautomator dump /sdcard/u.xml >/dev/null 2>&1; adb pull -q /sdcard/u.xml u.xml >/dev/null 2>&1
  XY=$(python3 - "$1" <<'PY'
import re,sys
s=open('u.xml').read()
for m in re.finditer(r'<node[^>]*>',s):
    n=m.group(0)
    if sys.argv[1] in n:
        b=list(map(int,re.findall(r'\d+',re.search(r'bounds="([^"]*)"',n).group(1))))
        print((b[0]+b[2])//2,(b[1]+b[3])//2);break
PY
); echo "$1 -> $XY"; [ -n "$XY" ] && adb shell input tap $XY; sleep 3; }
tap 'Owner'; shot 2_owner
tap 'Shop code'; shot 3_code; adb shell input keyevent 4; sleep 2
tap 'Staff'; tap 'Create ID'; shot 4_create
F=$(adb shell wm size)
adb logcat -d | grep -E "FATAL|flutter|AndroidRuntime" | tail -60 > out/log.txt
(cd ci && npm init -y >/dev/null 2>&1; npm i miniflare@4 >/dev/null 2>&1; node srv.mjs > ../out/srv.txt 2>&1 &)
sleep 25; cat out/srv.txt
flutter test integration_test/bills_test.dart -d emulator-5554 --dart-define=CLOUD=http://10.0.2.2:8787 > out/bills.txt 2>&1 || true
tail -40 out/bills.txt
flutter test integration_test/face_test.dart -d emulator-5554 > out/face.txt 2>&1 || true
tail -60 out/face.txt

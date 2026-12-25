mkdir -p out; P=com.abhicreations.maniraj
adb install -r build/app/outputs/flutter-apk/app-release.apk; adb shell pm grant $P android.permission.CAMERA
shot() { timeout 20 adb exec-out screencap -p > out/$1.png; echo "shot $1"; }
tap() { timeout 40 adb shell uiautomator dump /sdcard/u.xml >/dev/null 2>&1; timeout 10 adb pull /sdcard/u.xml u.xml >/dev/null 2>&1
  XY=$(python3 - "$1" <<'PY'
import re,sys
try: s=open('u.xml').read()
except: s=''
for m in re.finditer(r'<node[^>]*>',s):
    n=m.group(0)
    if sys.argv[1] in n:
        b=list(map(int,re.findall(r'\d+',re.search(r'bounds="([^"]*)"',n).group(1))));print((b[0]+b[2])//2,(b[1]+b[3])//2);break
PY
); echo "$1 -> $XY"; [ -n "$XY" ] && adb shell input tap $XY; sleep 3; }
adb logcat -c; adb shell monkey -p $P -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1; sleep 16; shot 1_staff
tap 'Face Attendance'; sleep 7; shot 2_face; sleep 1; shot 3_face
adb shell input keyevent 4; sleep 3; tap 'Owner'; shot 4_owner; tap 'Sign up'; shot 5_signup
adb logcat -d | grep -E "FATAL|E flutter|E/flutter|mlkit|tflite|litert|CameraX" | tail -40 > out/log.txt; cat out/log.txt | tail -15
true

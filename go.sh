adb install -r -t app/build/outputs/apk/debug/app-debug.apk
adb install -r -t app/build/outputs/apk/androidTest/debug/app-debug-androidTest.apk
(adb shell am instrument -w com.j.test/androidx.test.runner.AndroidJUnitRunner > inst.txt 2>&1 &)
for i in $(seq 60); do sleep 2; adb logcat -d -s JPGT:I | grep -q "ms " && break; done
adb exec-out run-as com.j cat files/o.jpg > o.jpg
adb logcat -d | grep "JPGT\|AndroidRuntime\|TestRunner" > log.txt; cat inst.txt >> log.txt; ls -la o.jpg >> log.txt

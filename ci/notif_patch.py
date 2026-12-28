import re,os
M='android/app/src/main/AndroidManifest.xml'
s=open(M).read()
perms='''    <uses-permission android:name="android.permission.INTERNET"/>
    <uses-permission android:name="android.permission.CAMERA"/>
    <uses-feature android:name="android.hardware.camera" android:required="false"/>
    <uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>
    <uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED"/>
    <uses-permission android:name="android.permission.VIBRATE"/>
    <uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION"/>
    <uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/>
    <uses-feature android:name="android.hardware.location.gps" android:required="false"/>
    <uses-permission android:name="android.permission.FOREGROUND_SERVICE"/>
    <uses-permission android:name="android.permission.FOREGROUND_SERVICE_LOCATION"/>
    <uses-permission android:name="android.permission.WAKE_LOCK"/>
'''
if 'POST_NOTIFICATIONS' not in s:
    s=s.replace('<application',perms+'    <application',1)
rec='''        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver"/>
        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver">
            <intent-filter>
                <action android:name="android.intent.action.BOOT_COMPLETED"/>
                <action android:name="android.intent.action.MY_PACKAGE_REPLACED"/>
                <action android:name="android.intent.action.QUICKBOOT_POWERON"/>
                <action android:name="com.htc.intent.action.QUICKBOOT_POWERON"/>
            </intent-filter>
        </receiver>
'''
if 'ScheduledNotificationReceiver' not in s:
    s=s.replace('</application>',rec+'    </application>',1)
open(M,'w').write(s)
for g in ['android/app/build.gradle.kts','android/app/build.gradle']:
    if not os.path.exists(g): continue
    t=open(g).read()
    kts=g.endswith('.kts')
    if 'Desugaring' not in t:
        t=t.replace('compileOptions {','compileOptions {\n        '+('isCoreLibraryDesugaringEnabled = true' if kts else 'coreLibraryDesugaringEnabled true'),1)
        t+='\ndependencies {\n    '+('coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")' if kts else "coreLibraryDesugaring 'com.android.tools:desugar_jdk_libs:2.1.4'")+'\n}\n'
    open(g,'w').write(t)
    print(g, 'patched'); print(t[-300:])

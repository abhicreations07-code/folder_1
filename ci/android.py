# Turns the project made by "flutter create" into ProCut: native engine, icon, names, permissions.
import os,re,shutil,glob
A='android/app/src/main/'
for f in glob.glob('android/app/src/main/kotlin/**/*.kt',recursive=True): os.remove(f)
K=A+'kotlin/com/abhicreations/procut/'; os.makedirs(K,exist_ok=True)
for f in glob.glob('android_src/kotlin/*.kt'): shutil.copy(f,K)
g='android/app/build.gradle.kts'; s=open(g).read()
s=re.sub(r'namespace = "[^"]*"','namespace = "com.abhicreations.procut"',s)
s=re.sub(r'applicationId = "[^"]*"','applicationId = "com.abhicreations.procut"',s)
s=re.sub(r'minSdk = .*','minSdk = 29',s); s=re.sub(r'compileSdk = .*','compileSdk = maxOf(36, flutter.compileSdkVersion)',s)
s=s.replace('android {','android {\n    externalNativeBuild { cmake { path = file("../../android_src/cpp/CMakeLists.txt") } }',1)
V='1.11.2'
s+='\ndependencies {\n'+''.join(f'    implementation("androidx.media3:media3-{m}:{V}")\n' for m in('common','effect','exoplayer','transformer'))+'    implementation("androidx.annotation:annotation-experimental:1.4.1")\n}\n'
open(g,'w').write(s)
m=A+'AndroidManifest.xml'; s=open(m).read()
s=re.sub(r'android:label="[^"]*"','android:label="ProCut"',s)
s=s.replace('<application','<uses-permission android:name="android.permission.RECORD_AUDIO"/>\n    <uses-permission android:name="android.permission.WRITE_SETTINGS"/>\n    <uses-permission android:name="android.permission.READ_CONTACTS"/>\n    <uses-permission android:name="android.permission.WRITE_CONTACTS"/>\n    <uses-permission android:name="android.permission.MODIFY_AUDIO_SETTINGS"/>\n    <uses-feature android:name="android.hardware.microphone" android:required="false"/>\n    <application android:largeHeap="true"',1)
s=s.replace('<queries>','<queries>\n        <intent><action android:name="android.intent.action.VIEW"/><data android:mimeType="video/*"/></intent>',1)
open(m,'w').write(s)
from PIL import Image
im=Image.open('assets/icon.png')
for d in glob.glob(A+'res/mipmap-*'): im.save(d+'/ic_launcher.png')
R=A+'res/'; w=lambda p,t:(os.makedirs(os.path.dirname(R+p),exist_ok=True),open(R+p,'w').write('<?xml version="1.0" encoding="utf-8"?>\n'+t))
os.makedirs(R+'drawable-nodpi',exist_ok=True); shutil.copy('ci/fg.png',R+'drawable-nodpi/ic_fg.png')
N='xmlns:android="http://schemas.android.com/apk/res/android"'
w('drawable/ic_bg.xml',f'<shape {N}><solid android:color="#0D0F14"/></shape>')
w('mipmap-anydpi-v26/ic_launcher.xml',f'<adaptive-icon {N}><background android:drawable="@drawable/ic_bg"/><foreground android:drawable="@drawable/ic_fg"/></adaptive-icon>')
for d in('drawable','drawable-v21'): w(d+'/launch_background.xml',f'<layer-list {N}><item><color android:color="#0A0B0E"/></item></layer-list>')
for v in('values','values-night','values-v31','values-night-v31'):
    x='<item name="android:windowSplashScreenBackground">#0A0B0E</item>' if 'v31' in v else ''
    w(v+'/styles.xml',f'''<resources><style name="LaunchTheme" parent="@android:style/Theme.Black.NoTitleBar"><item name="android:windowBackground">@drawable/launch_background</item>{x}</style>
<style name="NormalTheme" parent="@android:style/Theme.Black.NoTitleBar"><item name="android:windowBackground">#0A0B0E</item></style></resources>''')
open('android/app/proguard-rules.pro','a').write('\n-dontobfuscate\n')
s=open(g).read()
if 'proguardFiles' not in s: s=s.replace('buildTypes {\n        release {','buildTypes {\n        release {\n            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")',1)
open(g,'w').write(s)

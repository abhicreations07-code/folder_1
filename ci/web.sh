# The website of the app for a computer: build/web. The phone app is not touched by it.
set -e
flutter create --platforms=web --org com.maniraj --project-name maniraj .
rm -f test/widget_test.dart
mkdir -p assets/fonts
if [ ! -f assets/fonts/Inter-Regular.ttf ]; then
  curl -fsSL -o /tmp/inter.zip https://github.com/rsms/inter/releases/download/v4.1/Inter-4.1.zip
  mkdir -p /tmp/inter && unzip -q -o /tmp/inter.zip -d /tmp/inter
  for w in Regular Medium SemiBold Bold ExtraBold Black; do cp "$(find /tmp/inter -name "Inter-$w.ttf" | head -1)" assets/fonts/Inter-$w.ttf; done
  curl -fsSL -o assets/fonts/Ramabhadra-Regular.ttf https://raw.githubusercontent.com/google/fonts/main/ofl/ramabhadra/Ramabhadra-Regular.ttf
fi
if [ ! -f assets/img/google.png ]; then
  curl -fsSL -o /tmp/g.zip https://developers.google.com/static/identity/images/signin-assets.zip; unzip -q -o /tmp/g.zip -d /tmp/g
  cp "$(find /tmp/g -path '*Android*@4x*' -name 'Theme=Light, Show text=No, Shape=Square*.png' | head -1)" assets/img/google.png
fi
cp assets/icons/launcher.png web/favicon.png
for n in web/icons/*.png; do cp assets/icons/launcher.png "$n"; done
python3 - <<'P'
import re
p='web/index.html'; s=open(p).read()
s=re.sub(r'<title>.*?</title>','<title>Maniraj Flex</title>',s)
s=re.sub(r'content="A new Flutter project\."','content="Maniraj Flex Printing"',s)
s=s.replace('</head>','  <meta name="robots" content="noindex">\n  <link rel="stylesheet" href="https://unpkg.com/maplibre-gl@4.7.1/dist/maplibre-gl.css">\n  <script src="https://unpkg.com/maplibre-gl@4.7.1/dist/maplibre-gl.js"></script>\n</head>')
open(p,'w').write(s)
P
flutter pub get
flutter build web --release --no-tree-shake-icons --no-web-resources-cdn --no-wasm-dry-run

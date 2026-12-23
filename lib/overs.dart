import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'engine.dart';
import 'models.dart';

const fonts = <(String, String)>[
  ('Ramabhadra', 'రామభద్ర'), ('NotoTelugu', 'నోటో'), ('Mandali', 'మండలి'), ('NTR', 'ఎన్టీఆర్'), ('Suranna', 'సూరన్న'), ('Dhurjati', 'ధూర్జటి'),
  ('Gurajada', 'గురజాడ'), ('SreeKrushna', 'కృష్ణదేవ'), ('Tenali', 'తెనాలి'), ('Timmana', 'తిమ్మన'), ('Ramaraja', 'రామరాజ'), ('Peddana', 'పెద్దన'),
  ('LakkiReddy', 'లక్కిరెడ్డి'), ('Suravaram', 'సురవరం'), ('Mallanna', 'మల్లన్న'), ('RaviPrakash', 'రవిప్రకాశ్'), ('Gidugu', 'గిడుగు'), ('Chathura', 'చతుర'),
  ('Outfit', 'Outfit'), ('Poppins', 'Poppins'), ('Bebas', 'Bebas'), ('Anton', 'Anton'), ('Pacifico', 'Pacifico'), ('Dancing', 'Dancing'), ('Playfair', 'Playfair'),
];

const textColors = [
  0xFFFFFFFF, 0xFF000000, 0xFFFFC247, 0xFFFFE14D, 0xFFFF7A3D, 0xFFFF3B4E, 0xFFFF4FA0, 0xFFB65CFF, 0xFF6C7BFF, 0xFF35B6FF, 0xFF2BE0C8, 0xFF4CDB6A, 0xFFB6F04A, 0xFF9AA0AE, 0xFF7A4B2A,
];

/// Ready text styles. Values not given go back to normal.
const textStyles = <Map<String, dynamic>>[
  {'color': 0xFFFFFFFF, 'shadow': true},
  {'color': 0xFFFFFFFF, 'stroke': 0.10, 'strokeColor': 0xFF000000},
  {'color': 0xFFFFE14D, 'stroke': 0.12, 'strokeColor': 0xFF000000},
  {'color': 0xFFFFFFFF, 'stroke': 0.13, 'strokeColor': 0xFFFF3B4E},
  {'color': 0xFFFFF3C4, 'color2': 0xFFE29A1B, 'stroke': 0.08, 'strokeColor': 0xFF4A2A00, 'shadow': true},
  {'color': 0xFFFF8A3D, 'color2': 0xFFFF2E93, 'stroke': 0.07, 'strokeColor': 0xFFFFFFFF},
  {'color': 0xFF6FE8FF, 'color2': 0xFF6C5BFF, 'stroke': 0.07, 'strokeColor': 0xFF0B1030},
  {'color': 0xFFFFFFFF, 'glow': 0xFFFF2E93},
  {'color': 0xFFFFFFFF, 'glow': 0xFF22D3FF},
  {'color': 0xFFEFFFD0, 'glow': 0xFF6CFF3A},
  {'color': 0xFFFFFFFF, 'boxColor': 0xFF000000, 'boxA': 0.62},
  {'color': 0xFF111111, 'boxColor': 0xFFFFFFFF, 'boxA': 1.0},
  {'color': 0xFF1B1300, 'boxColor': 0xFFFFC247, 'boxA': 1.0},
  {'color': 0xFFFFFFFF, 'boxColor': 0xFFE5232E, 'boxA': 1.0},
];

void applyStyle(Over o, Map<String, dynamic> s) {
  o
    ..color = s['color']
    ..color2 = s['color2'] ?? 0
    ..stroke = (s['stroke'] as num?)?.toDouble() ?? 0
    ..strokeColor = s['strokeColor'] ?? 0xFF000000
    ..glow = s['glow'] ?? 0
    ..boxColor = s['boxColor'] ?? 0xFF000000
    ..boxA = (s['boxA'] as num?)?.toDouble() ?? 0
    ..shadow = s['shadow'] ?? false;
}

/// Draws a text, sticker or photo. The same painter is used on the screen and in the exported video.
class OverArt {
  final Over o;
  final double cw; // canvas width in px
  late final Size size;
  TextPainter? _fill, _stroke;
  late final double fs, pad;
  ui.Image? photo;

  OverArt(this.o, this.cw, {this.photo}) {
    if (o.kind == 'photo') {
      fs = pad = 0;
      final w = cw * 0.5 * o.scale;
      size = Size(w, w / o.aspect);
      return;
    }
    fs = cw * (o.kind == 'emoji' ? 0.20 : 0.085) * o.scale;
    pad = fs * (o.boxA > 0 ? 0.30 : 0.45);
    final al = [TextAlign.left, TextAlign.center, TextAlign.right][o.align];
    TextPainter mk(Paint? p, Color? c) => TextPainter(
          text: TextSpan(
            text: o.text.isEmpty ? ' ' : o.text,
            style: TextStyle(fontFamily: o.kind == 'emoji' ? null : o.font, fontFamilyFallback: const ['NotoTelugu'], fontSize: fs, height: 1.25, color: c, foreground: p),
          ),
          textAlign: al,
          textDirection: TextDirection.ltr,
        )..layout(maxWidth: math.max(fs, cw * 0.92 * math.max(1, o.scale) - pad * 2));
    final probe = mk(null, Color(o.color));
    size = Size(probe.width + pad * 2, probe.height + pad * 1.2);
    if (o.kind == 'emoji') {
      _fill = probe;
      return;
    }
    if (o.stroke > 0) {
      _stroke = mk(
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = fs * o.stroke * 2
            ..strokeJoin = StrokeJoin.round
            ..color = Color(o.strokeColor),
          null);
    }
    _fill = o.color2 == 0
        ? probe
        : mk(Paint()..shader = ui.Gradient.linear(Offset(0, 0), Offset(0, probe.height), [Color(o.color), Color(o.color2)]), null);
  }

  void paint(Canvas c) {
    if (o.kind == 'photo') {
      final r = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(size.shortestSide * 0.03));
      if (photo == null) {
        c.drawRRect(r, Paint()..color = const Color(0x33FFFFFF));
      } else {
        c.save();
        c.clipRRect(r);
        c.drawImageRect(photo!, Offset.zero & Size(photo!.width.toDouble(), photo!.height.toDouble()), Offset.zero & size, Paint()..filterQuality = FilterQuality.high);
        c.restore();
      }
      return;
    }
    final at = Offset(pad, pad * 0.6);
    if (o.boxA > 0) {
      c.drawRRect(RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(fs * 0.22)), Paint()..color = Color(o.boxColor).withValues(alpha: o.boxA));
    }
    void soft(Color col, double blur, Offset d) {
      c.saveLayer((Offset.zero & size).inflate(fs), Paint()..imageFilter = ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur)..colorFilter = ColorFilter.mode(col, BlendMode.srcIn));
      (_stroke ?? _fill)!.paint(c, at + d);
      c.restore();
    }

    if (o.glow != 0) {
      soft(Color(o.glow), fs * 0.20, Offset.zero);
      soft(Color(o.glow), fs * 0.09, Offset.zero);
      soft(Color(o.glow).withValues(alpha: 0.8), fs * 0.03, Offset.zero);
    }
    if (o.shadow && o.kind == 'text') soft(const Color(0x99000000), fs * 0.045, Offset(fs * 0.02, fs * 0.05));
    _stroke?.paint(c, at);
    _fill!.paint(c, at);
  }
}

class Photos {
  static final _m = <String, ui.Image?>{};
  static ui.Image? get(String uri) {
    if (!_m.containsKey(uri)) {
      _m[uri] = null;
      load(uri, 1080).then((i) {
        _m[uri] = i;
        Thumbs.changed.fire();
      });
    }
    return _m[uri];
  }

  static Future<ui.Image?> load(String uri, int size) async {
    final b = await Engine.thumbBytes(uri, true, 0, size);
    if (b == null) return null;
    return (await (await ui.instantiateImageCodec(b)).getNextFrame()).image;
  }
}

const inAnims = ['None', 'Fade', 'Pop', 'Slide up', 'Slide left', 'Zoom in', 'Drop', 'Spin'];
const outAnims = ['None', 'Fade', 'Shrink', 'Slide up', 'Slide left', 'Zoom out', 'Fall', 'Spin'];
const loopAnims = ['None', 'Pulse', 'Swing', 'Float', 'Shake', 'Blink', 'Heartbeat'];

/// alpha, scale, dx, dy, rotation at [ms] after the start.
List<double> poseOf(Over o, double ms) {
  var a = o.alpha, s = 1.0, dx = 0.0, dy = 0.0, r = 0.0;
  final dur = (o.endMs - o.startMs).toDouble();
  final len = math.min(450.0, dur / 2);
  void go(int id, double k) {
    k = k.clamp(0.0, 1.0);
    final e = 1 - math.pow(1 - k, 3).toDouble(), q = 1 - e;
    switch (id) {
      case 1:
        a *= k;
      case 2:
        final b = k >= 1 ? 1.0 : 1 + 2.2 * math.pow(k - 1, 3) + 1.2 * math.pow(k - 1, 2);
        s *= math.max(0.0, b.toDouble());
        a *= math.min(1, k * 4);
      case 3:
        dy += q * 0.12;
        a *= e;
      case 4:
        dx += q * 0.35;
        a *= e;
      case 5:
        s *= 1 + q * 1.4;
        a *= e;
      case 6:
        dy -= q * 0.4;
        a *= math.min(1, k * 3);
      case 7:
        r += q * -math.pi;
        s *= math.max(0.01, e);
        a *= math.min(1, k * 3);
    }
  }

  if (o.ain > 0 && ms < len) go(o.ain, ms / len);
  if (o.aout > 0 && ms > dur - len) go(o.aout, (dur - ms) / len);
  final t = ms / 1000;
  switch (o.loop) {
    case 1:
      s *= 1 + 0.06 * math.sin(t * math.pi * 2);
    case 2:
      r += 0.09 * math.sin(t * math.pi * 1.6);
    case 3:
      dy += 0.012 * math.sin(t * math.pi * 1.4);
    case 4:
      dx += 0.006 * math.sin(t * 40);
      r += 0.02 * math.sin(t * 33);
    case 5:
      a *= (t * 1.6) % 1 < 0.6 ? 1 : 0.15;
    case 6:
      final f = (t * 1.1) % 1;
      s *= 1 + 0.14 * math.exp(-60 * math.pow(f - 0.12, 2)) + 0.09 * math.exp(-60 * math.pow(f - 0.34, 2));
  }
  return [a.clamp(0.0, 1.0), s, dx, dy, r];
}

/// Makes the pictures and the movement list for the export.
Future<List<Map>> exportOvers(Project p, int short, int fps) async {
  final (w, h) = p.canvas(short);
  final dir = Directory('${Engine.dir}/tmp')..createSync(recursive: true);
  final list = <Map>[];
  final total = p.durMs;
  for (final o in p.overs) {
    final end = math.min(o.endMs, total);
    if (end - o.startMs < 20) continue;
    final art = OverArt(o, w.toDouble(), photo: o.kind == 'photo' ? await Photos.load(o.uri, short) : null);
    final m = o.kind == 'photo' ? 0.0 : art.fs * 0.6;
    final rec = ui.PictureRecorder();
    final c = Canvas(rec)..translate(m, m);
    art.paint(c);
    // Very large text is stored smaller than it is shown so it always fits in one picture.
    final fw = art.size.width + m * 2, fh = art.size.height + m * 2;
    final k = math.min(1.0, 4000 / math.max(fw, fh));
    final pic = rec.endRecording();
    final r2 = ui.PictureRecorder();
    Canvas(r2)
      ..scale(k)
      ..drawPicture(pic);
    final img = await r2.endRecording().toImage((fw * k).ceil(), (fh * k).ceil());
    final f = File('${dir.path}/o_${o.id}.png');
    await f.writeAsBytes((await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
    img.dispose();
    final n = math.max(1, ((end - o.startMs) * fps / 1000).ceil());
    final anim = Float32List(n * 5);
    for (var i = 0; i < n; i++) {
      final q = poseOf(o, i * 1000 / fps);
      q[3] = q[3] * w / h * 1.0; // movement is measured in canvas widths
      for (var j = 0; j < 5; j++) {
        anim[i * 5 + j] = q[j];
      }
    }
    list.add({
      'png': f.path, 'startMs': o.startMs, 'endMs': end, 'x': o.x, 'y': o.y, 'w': fw / w, 'h': fh / h, 'rot': o.rot, 'fps': fps,
      'anim': [for (final v in anim) double.parse(v.toStringAsFixed(4))],
    });
  }
  return list;
}

class OverPaint extends CustomPainter {
  final OverArt art;
  OverPaint(this.art);
  @override
  void paint(Canvas canvas, Size size) => art.paint(canvas);
  @override
  bool shouldRepaint(OverPaint old) => true;
}

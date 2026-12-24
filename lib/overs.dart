import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'engine.dart';
import 'models.dart';

const fonts = <(String, String)>[
  ('Ramabhadra', 'రామభద్ర'),
  ('AnekTelugu', 'అనేక్'),
  ('BalooTammudu2', 'బాలూ తమ్ముడు'),
  ('HindGuntur-Bold', 'హింద్ గుంటూరు'),
  ('NotoSerifTelugu', 'నోటో సెరిఫ్'),
  ('NotoTelugu', 'నోటో'),
  ('TiroTelugu', 'టీరో తెలుగు'),
  ('Ponnala', 'పొన్నాల'),
  ('AkayaTelivigala', 'తెలివిగల'),
  ('Sirivennela', 'సిరివెన్నెల'),
  ('Mandali', 'మండలి'),
  ('NTR', 'ఎన్టీఆర్'),
  ('Suranna', 'సూరన్న'),
  ('Dhurjati', 'ధూర్జటి'),
  ('Gurajada', 'గురజాడ'),
  ('SreeKrushna', 'కృష్ణదేవ'),
  ('Tenali', 'తెనాలి'),
  ('Timmana', 'తిమ్మన'),
  ('Ramaraja', 'రామరాజ'),
  ('Peddana', 'పెద్దన'),
  ('LakkiReddy', 'లక్కిరెడ్డి'),
  ('Suravaram', 'సురవరం'),
  ('Mallanna', 'మల్లన్న'),
  ('RaviPrakash', 'రవిప్రకాశ్'),
  ('Gidugu', 'గిడుగు'),
  ('Chathura', 'చతుర'),
  ('Outfit', 'Outfit'),
  ('Poppins', 'Poppins'),
  ('Bebas', 'Bebas'),
  ('Anton', 'Anton'),
  ('Pacifico', 'Pacifico'),
  ('Dancing', 'Dancing'),
  ('Playfair', 'Playfair'),
  ('Cinzel', 'Cinzel'),
  ('CormorantGaramond', 'Cormorant'),
  ('BodoniModa', 'Bodoni'),
  ('Italianno', 'Italianno'),
  ('Allura', 'Allura'),
  ('GreatVibes', 'Great Vibes'),
  ('Parisienne', 'Parisienne'),
  ('Oswald', 'Oswald'),
  ('Montserrat', 'Montserrat'),
  ('Lato', 'Lato'),
  ('Bangers', 'Bangers'),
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

/// Cinema titles: a font with its colours and the way it comes in.
const cinema = <(String, String, Map<String, dynamic>, int)>[
  ('Epic', 'Cinzel', {'color': 0xFFFFF6DC, 'color2': 0xFFC79A4B, 'shadow': true}, 25),
  ('Luxury', 'BodoniModa', {'color': 0xFFFFFFFF, 'color2': 0xFFB9BECB, 'shadow': true}, 24),
  ('Trailer', 'Bebas', {'color': 0xFFFFFFFF, 'shadow': true}, 30),
  ('Action', 'Oswald', {'color': 0xFFFFD9A0, 'color2': 0xFFE2571E, 'stroke': 0.03, 'strokeColor': 0xFF1A0A04, 'shadow': true}, 30),
  ('Romantic', 'GreatVibes', {'color': 0xFFFFFFFF, 'shadow': true}, 28),
  ('Wedding', 'Allura', {'color': 0xFFFFF3C4, 'color2': 0xFFE0A93B, 'shadow': true}, 28),
  ('Memories', 'Italianno', {'color': 0xFFFFF4E2, 'shadow': true}, 24),
  ('Classic', 'CormorantGaramond', {'color': 0xFFF6EFE2, 'shadow': true}, 23),
  ('Modern', 'Montserrat', {'color': 0xFFFFFFFF, 'shadow': true}, 21),
  ('Comic', 'Bangers', {'color': 0xFFFFE14D, 'stroke': 0.08, 'strokeColor': 0xFF111111}, 26),
  ('మాస్', 'Ramabhadra', {'color': 0xFFFFE9A8, 'color2': 0xFFE0861B, 'stroke': 0.05, 'strokeColor': 0xFF2A0E00, 'shadow': true}, 30),
  ('ప్రేమ', 'Sirivennela', {'color': 0xFFFFFFFF, 'glow': 0xFFFF5C93}, 24),
  ('రాజసం', 'Ramaraja', {'color': 0xFFFFF6DC, 'color2': 0xFFC79A4B, 'shadow': true}, 25),
  ('ఊరు', 'Suranna', {'color': 0xFFFFFFFF, 'shadow': true}, 23),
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
  final String? part; // only this piece of the text
  late final Size size;
  TextPainter? _fill, _stroke;
  late final double fs, pad;
  TextPainter get painter => _fill!;
  ui.Image? photo;

  OverArt(this.o, this.cw, {this.photo, this.part}) {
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
            text: part ?? (o.text.isEmpty ? ' ' : o.text),
            style: TextStyle(fontFamily: o.kind == 'emoji' ? null : o.font, fontFamilyFallback: const ['NotoTelugu'], fontSize: fs, height: 1.25, color: c, foreground: p),
          ),
          textAlign: al,
          textDirection: TextDirection.ltr,
        )..layout(maxWidth: part != null ? double.infinity : math.max(fs, cw * 0.92 * math.max(1, o.scale) - pad * 2));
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
        if (o.frame > 0) {
          final b = size.shortestSide * 0.018;
          c.drawRRect(
              r.deflate(b / 2),
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = b
                ..shader = ui.Gradient.linear(Offset.zero, Offset(size.width, size.height), const [Color(0xFFB8802A), Color(0xFFFFE9A8), Color(0xFFD29A3A), Color(0xFFFFF0BE), Color(0xFFA86F1E)], const [0, 0.28, 0.5, 0.74, 1]));
        }
      }
      return;
    }
    final at = Offset(pad, pad * 0.6);
    if (o.boxA > 0 && part == null) {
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
const loopAnims = ['None', 'Pulse', 'Swing', 'Float', 'Shake', 'Blink', 'Heartbeat', 'Gold shine'];

/// Letter by letter animations, for text only.
const letterAnims = <(int, String)>[(25, 'Cinematic'), (21, 'Rise'), (24, 'Blur in'), (23, 'Word by word'), (28, 'Wipe'), (20, 'Typewriter'), (22, 'Drop'), (26, 'Pop wave'), (30, 'Punch'), (27, 'Spin letters')];

/// Lights and particles behind the text.
const decos = ['None', 'Soft light', 'Light streak', 'Gold dust', 'Sparkles', 'Smoke', 'Rays'];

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

  if (o.ain > 0 && o.ain < 20 && ms < len) go(o.ain, ms / len);
  if (o.aout > 0 && o.aout < 20 && ms > dur - len) go(o.aout, (dur - ms) / len);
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

/// One picture of a text: the whole of it, one letter, or one spark behind it.
class Piece {
  final Size size;
  final Offset base; // from the middle of the text, px
  final void Function(Canvas) draw;
  final bool add; // light is added to the video
  final double blurPx; // how wide a full blur is
  /// ms, length -> alpha, scale, dx, dy (canvas widths), turn, part shown from the left, part shown from the top, blur
  final List<double> Function(double ms, double dur) own;
  const Piece(this.size, this.base, this.draw, this.own, {this.add = false, this.blurPx = 0});
}

const _still = [1.0, 1.0, 0.0, 0.0, 0.0, 1.0, 1.0, 0.0];
double _rnd(int i, int k) {
  final v = math.sin(i * 127.1 + k * 311.7) * 43758.5453;
  return v - v.floorToDouble();
}

double _bounce(double t) {
  const n = 7.5625, d = 2.75;
  if (t < 1 / d) return n * t * t;
  if (t < 2 / d) return n * (t -= 1.5 / d) * t + 0.75;
  if (t < 2.5 / d) return n * (t -= 2.25 / d) * t + 0.9375;
  return n * (t -= 2.625 / d) * t + 0.984375;
}

List<double> _letter(int id, double k, Offset base, double hh, double cw) {
  final e = 1 - math.pow(1 - k, 3).toDouble(), q = 1 - e, soon = math.min(1.0, k * 4);
  switch (id) {
    case 20:
      return [k > 0 ? 1 : 0, 1, 0, 0, 0, 1, 1, 0];
    case 21:
      return [soon, 1, 0, q * hh * 0.95 / cw, 0, 1, math.max(0.001, e), 0];
    case 22:
      return [soon, 1, 0, -(1 - _bounce(k)) * 0.22, 0, 1, 1, 0];
    case 23:
      return [e, 1, 0, q * 0.045, 0, 1, 1, q * 0.7];
    case 24:
      return [e, 1 + q * 0.4, 0, 0, 0, 1, 1, q];
    case 25:
      return [e, 1 + q * 0.12, base.dx / cw * q * 0.75, 0, 0, 1, 1, q * 0.55];
    case 26:
      final b = k >= 1 ? 1.0 : 1 + 2.7 * math.pow(k - 1, 3) + 1.7 * math.pow(k - 1, 2);
      return [soon, math.max(0.0, b.toDouble()), 0, -math.sin(k * math.pi) * 0.035, 0, 1, 1, 0];
    case 27:
      return [soon, math.max(0.01, e), 0, 0, -q * 2.4, 1, 1, 0];
    case 28:
      return [1, 1, 0, 0, 0, math.max(0.001, k * k * (3 - 2 * k)), 1, 0];
    case 30:
      return [math.min(1, k * 3), 1 + q * 1.5, 0, 0, 0, 1, 1, q * 0.5];
  }
  return _still;
}

/// Everything that must be drawn for [o], back to front.
List<Piece> piecesOf(Over o, double cw, {ui.Image? photo}) {
  final whole = OverArt(o, cw, photo: photo);
  final out = <Piece>[];
  final z = whole.size;
  if (o.kind == 'text' && o.deco > 0) out.addAll(_deco(o, z, cw));
  final premium = o.kind == 'text' && (o.ain >= 20 || o.aout >= 20) && o.text.trim().isNotEmpty;
  if (!premium) return out..add(Piece(z, Offset.zero, whole.paint, (_, __) => _still, blurPx: whole.fs * 0.5));

  if (o.boxA > 0) {
    final box = RRect.fromRectAndRadius(Offset.zero & z, Radius.circular(whole.fs * 0.22));
    out.add(Piece(z, Offset.zero, (c) => c.drawRRect(box, Paint()..color = Color(o.boxColor).withValues(alpha: o.boxA)), (ms, dur) {
      final a = math.min(1.0, math.min(ms / 300, (dur - ms) / 300)).clamp(0.0, 1.0);
      return [a, 1, 0, 0, 0, 1, 1, 0];
    }));
  }
  // cut the text into words or letters; a Telugu letter keeps all its marks
  const byWord = {23, 30}, one = {28};
  final id0 = o.ain >= 20 ? o.ain : o.aout;
  var parts = <(int, int)>[];
  void words() {
    parts = [for (final m in RegExp(r'\S+').allMatches(o.text)) (m.start, m.end)];
  }

  if (one.contains(id0)) {
    parts = [for (final m in RegExp(r'[^\n]+').allMatches(o.text)) (m.start, m.end)];
  } else if (byWord.contains(id0)) {
    words();
  } else {
    var at = 0;
    var join = false;
    for (final ch in o.text.characters) {
      final end = at + ch.length;
      if (join && parts.isNotEmpty) {
        parts.last = (parts.last.$1, end);
      } else if (ch.trim().isNotEmpty) {
        parts.add((at, end));
      }
      join = ch.endsWith('\u0C4D') || ch.endsWith('\u200D') || ch.endsWith('\u094D');
      at = end;
    }
    if (parts.length > 60) words();
  }
  final n = parts.length;
  final at = Offset(whole.pad, whole.pad * 0.6) - Offset(z.width / 2, z.height / 2);
  for (var i = 0; i < n; i++) {
    final (s, e) = parts[i];
    final b = whole.painter.getBoxesForSelection(TextSelection(baseOffset: s, extentOffset: e));
    if (b.isEmpty) continue;
    // a line wrapped by itself gives several boxes only for whole lines; the first is enough for letters and words
    final art = OverArt(o, cw, part: o.text.substring(s, e));
    final r = b.map((x) => x.toRect()).reduce((a, c) => a.expandToInclude(c));
    final base = at + r.center;
    out.add(Piece(art.size, base, art.paint, (ms, dur) {
      final all = math.min(1500.0, dur * 0.42), len = id0 == 20 ? 1.0 : (id0 == 25 || n == 1 ? all : all * 0.5), step = n == 1 ? 0.0 : (all - len) / (n - 1);
      if (o.ain >= 20 && ms < all + 1) return _letter(o.ain, ((ms - step * i) / len).clamp(0.0, 1.0), base, art.size.height, cw);
      if (o.aout >= 20 && ms > dur - all) return _letter(o.aout, ((dur - ms - step * (n - 1 - i)) / len).clamp(0.0, 1.0), base, art.size.height, cw);
      return _still;
    }, blurPx: whole.fs * 0.5));
  }
  return out;
}

void _dot(Canvas c, Size s, List<Color> l, [List<double>? st]) =>
    c.drawRect(Offset.zero & s, Paint()..shader = ui.Gradient.radial(s.center(Offset.zero), s.width / 2, l, st ?? [for (var i = 0; i < l.length; i++) i / (l.length - 1)]));

List<Piece> _deco(Over o, Size z, double cw) {
  final col = Color(o.decoColor), w = z.width, h = z.height;
  double fade(double ms, double dur) => math.min(1.0, math.min(ms / 500, (dur - ms) / 400)).clamp(0.0, 1.0);
  final out = <Piece>[];
  switch (o.deco) {
    case 1:
      final s = Size.square(math.max(w, h) * 1.5);
      out.add(Piece(s, Offset.zero, (c) {
        c.save();
        c.translate(0, s.height * 0.5 * (1 - math.min(1, h * 2.4 / s.height)));
        c.scale(1, math.min(1, h * 2.4 / s.height));
        _dot(c, s, [col.withValues(alpha: 0.95), col.withValues(alpha: 0.42), col.withValues(alpha: 0.10), col.withValues(alpha: 0)], [0, 0.32, 0.66, 1]);
        c.restore();
      }, (ms, dur) => [fade(ms, dur) * (0.62 + 0.18 * math.sin(ms / 420)), 1 + 0.05 * math.sin(ms / 600), 0, 0, 0, 1, 1, 0], add: true));
    case 2:
      final s = Size(w * 1.1, h * 0.55);
      for (final (dir, y) in [(1.0, h * 0.42), (-1.0, -h * 0.42)]) {
        out.add(Piece(s, Offset(0, y), (c) {
          final r = Rect.fromCenter(center: s.center(Offset.zero), width: s.width, height: s.height * 0.05);
          c.drawOval(r, Paint()..shader = ui.Gradient.linear(r.centerLeft, r.centerRight, [col.withValues(alpha: 0), Colors.white, col.withValues(alpha: 0)], [0, 0.5, 1]));
          c.save();
          c.translate(s.width * 0.3, 0);
          c.scale(0.4, 1);
          c.drawOval(Offset.zero & s, Paint()..shader = ui.Gradient.radial(Offset(s.width / 2, s.height / 2), s.height / 2, [col.withValues(alpha: 0.9), col.withValues(alpha: 0)]));
          c.restore();
        }, (ms, dur) {
          final p = (ms / 2600) % 1.0;
          return [fade(ms, dur) * math.sin(p * math.pi), 1, dir * (p - 0.5) * w * 1.1 / cw, 0, 0, 1, 1, 0];
        }, add: true));
      }
    case 3 || 4:
      final star = o.deco == 4;
      for (var i = 0; i < (star ? 16 : 30); i++) {
        final s = Size.square(cw * (star ? 0.035 + 0.05 * _rnd(i, 1) : 0.010 + 0.028 * math.pow(_rnd(i, 1), 2)));
        out.add(Piece(s, Offset.zero, (c) {
          final m = s.center(Offset.zero), r = s.width / 2;
          if (star) {
            final p = Path()..moveTo(m.dx, 0);
            for (var k = 1; k < 8; k++) {
              final a = k * math.pi / 4, q = k.isEven ? r : r * 0.11;
              p.lineTo(m.dx + math.sin(a) * q, m.dy - math.cos(a) * q);
            }
            c.drawPath(p..close(), Paint()..color = Color.lerp(col, Colors.white, 0.6)!);
          }
          _dot(c, s, [star ? col.withValues(alpha: 0.7) : Colors.white, col.withValues(alpha: star ? 0.12 : 0.75), col.withValues(alpha: 0)], [0, star ? 0.35 : 0.3, 1]);
        }, (ms, dur) {
          final life = 1700 + 1500 * _rnd(i, 2), t = ms / life + _rnd(i, 3), p = t % 1.0, n = t.floor();
          final x = (_rnd(i, 4 + n) - 0.5) * w * 1.2, y = (_rnd(i, 40 + n) - 0.5) * h * 1.5;
          final rise = star ? 0.0 : -p * h * 0.9;
          return [fade(ms, dur) * math.sin(p * math.pi) * (0.7 + 0.3 * math.sin(ms / 90 + i)), star ? 0.4 + 0.6 * math.sin(p * math.pi) : 1, (x + (star ? 0 : math.sin(ms / 700 + i) * h * 0.15)) / cw, (y + rise) / cw, star ? p * 0.8 : 0, 1, 1, 0];
        }, add: true));
      }
    case 5:
      for (var i = 0; i < 9; i++) {
        final s = Size.square(h * (1.6 + 1.2 * _rnd(i, 1)));
        out.add(Piece(s, Offset.zero, (c) => _dot(c, s, [col.withValues(alpha: 0.50), col.withValues(alpha: 0.24), col.withValues(alpha: 0.05), col.withValues(alpha: 0)], [0, 0.35, 0.7, 1]), (ms, dur) {
          final p = (ms / (4200 + 1500 * _rnd(i, 2)) + i / 9) % 1.0;
          return [fade(ms, dur) * math.sin(p * math.pi) * 0.75, 0.7 + p * 0.8, ((i / 8 - 0.5) * w * 1.05 + (p - 0.5) * h * 1.2) / cw, (h * 0.30 - p * h * 0.75) / cw, p * 0.8, 1, 1, 0];
        }));
      }
    case 6:
      final s = Size.square(math.max(w, h * 2) * 1.35);
      for (final d in [1.0, -1.0]) {
        out.add(Piece(s, Offset.zero, (c) {
          final m = s.center(Offset.zero), r = s.width / 2;
          c.saveLayer(Offset.zero & s, Paint());
          for (var k = 0; k < 12; k++) {
            final a = k * math.pi / 6 + (d < 0 ? 0.2 : 0), b = 0.05 + 0.06 * _rnd(k, 9);
            c.drawPath(
                Path()
                  ..moveTo(m.dx, m.dy)
                  ..lineTo(m.dx + math.cos(a - b) * r, m.dy + math.sin(a - b) * r)
                  ..lineTo(m.dx + math.cos(a + b) * r, m.dy + math.sin(a + b) * r)
                  ..close(),
                Paint()..color = col.withValues(alpha: 0.6));
          }
          c.drawRect(Offset.zero & s, Paint()..blendMode = BlendMode.dstIn..shader = ui.Gradient.radial(m, r, [Colors.white, Colors.white54, Colors.transparent], [0, 0.4, 1]));
          c.restore();
        }, (ms, dur) => [fade(ms, dur) * 0.5, 1, 0, 0, d * ms / 7000, 1, 1, 0], add: true));
      }
  }
  return out;
}

/// The piece joined with the movement of the whole text.
/// alpha, scale, dx, dy (canvas widths), turn, left part, top part, blur, shine (place of the bright band inside the piece, -9 for none)
List<double> pieceAt(Over o, Piece p, double ms, double cw, double wholeW, {bool still = false}) {
  final dur = (o.endMs - o.startMs).toDouble();
  final g = still ? [o.alpha, 1.0, 0.0, 0.0, 0.0] : poseOf(o, ms), l = p.own(still && !p.add ? dur / 2 : ms, dur);
  final a = o.rot + g[4];
  final v = Offset(p.base.dx / cw + l[2], p.base.dy / cw + l[3]) * g[1];
  var sh = -9.0;
  if (o.loop == 7 && !p.add) {
    final band = (-0.7 + 2.0 * ((ms / 2600) % 1.0)) * wholeW;
    sh = (band - p.base.dx) / p.size.width + 0.5;
  }
  return [g[0] * l[0], g[1] * l[1], g[2] + v.dx * math.cos(a) - v.dy * math.sin(a), g[3] + v.dx * math.sin(a) + v.dy * math.cos(a), g[4] + l[4], l[5], l[6], l[7], sh];
}

/// Draws all texts, stickers and photos over the video on the screen.
class OversPaint extends CustomPainter {
  final List<Over> list;
  final double t;
  final String chosen;
  final bool playing, typing;
  OversPaint(this.list, this.t, {this.chosen = '', this.playing = false, this.typing = false});

  static final _made = <String, (String, double, List<Piece>)>{};

  static List<Piece> made(Over o, double cw) {
    final ph = o.kind == 'photo' ? Photos.get(o.uri) : null;
    final j = o.toJson()..removeWhere((k, _) => const {'x', 'y', 'rot', 'startMs', 'endMs', 'alpha', 'loop'}.contains(k));
    final key = '$j $cw ${ph != null}';
    final m = _made[o.id];
    if (m != null && m.$1 == key) return m.$3;
    if (_made.length > 80) _made.clear();
    final l = piecesOf(o, cw, photo: ph);
    _made[o.id] = (key, cw, l);
    return l;
  }

  @override
  void paint(Canvas c, Size s) {
    for (final o in list) {
      final on = o.id == chosen;
      final inside = t >= o.startMs && t < o.endMs;
      if (!inside && !(on && !playing)) continue;
      final l = made(o, s.width);
      final whole = OverArt(o, s.width).size.width;
      for (final p in l) {
        final v = pieceAt(o, p, (t - o.startMs).clamp(0, o.endMs - o.startMs).toDouble(), s.width, whole, still: on && !playing || !inside);
        if (v[0] <= 0.004 || v[1] <= 0) continue;
        c.save();
        c.translate((o.x + v[2]) * s.width, o.y * s.height + v[3] * s.width);
        c.rotate(o.rot + v[4]);
        c.scale(v[1]);
        c.translate(-p.size.width / 2, -p.size.height / 2);
        final room = (Offset.zero & p.size).inflate(p.blurPx * 1.4);
        if (v[5] < 0.999 || v[6] < 0.999) c.clipRect(Rect.fromLTWH(room.left, room.top, room.width * v[5], (p.size.height - room.top) * v[6]));
        final blur = v[7] * p.blurPx * 0.5;
        final layer = p.add || v[0] < 0.996 || blur > 0.3 || v[8] > -5;
        if (layer) {
          final q = Paint()..color = Color.fromRGBO(0, 0, 0, v[0]);
          if (p.add) q.blendMode = BlendMode.plus;
          if (blur > 0.3) q.imageFilter = ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur, tileMode: TileMode.decal);
          c.saveLayer(blur > 0.3 ? null : room, q);
        }
        p.draw(c);
        if (v[8] > -5) {
          final x = v[8] * p.size.width, b = whole * 0.10;
          c.drawRect(room, Paint()
            ..blendMode = BlendMode.srcATop
            ..shader = ui.Gradient.linear(Offset(x - b, 0), Offset(x + b, b * 0.6), const [Color(0x00FFFFFF), Color(0xE6FFFFFF), Color(0x00FFFFFF)], const [0, 0.5, 1]));
        }
        if (layer) c.restore();
        c.restore();
      }
    }
  }

  @override
  bool shouldRepaint(OversPaint old) => true;
}

/// Makes the pictures and the movement list for the export.
Future<List<Map>> exportOvers(Project p, int short, int fps) async {
  final (w, h) = p.canvas(short);
  final cw = w.toDouble();
  final dir = Directory('${Engine.dir}/tmp');
  if (dir.existsSync()) dir.deleteSync(recursive: true);
  dir.createSync(recursive: true);
  final list = <Map>[];
  final total = p.durMs, step = math.min(30, fps);
  for (final o in p.overs) {
    final end = math.min(o.endMs, total);
    if (end - o.startMs < 20) continue;
    final pieces = piecesOf(o, cw, photo: o.kind == 'photo' ? await Photos.load(o.uri, short) : null);
    final whole = OverArt(o, cw).size.width;
    for (var i = 0; i < pieces.length; i++) {
      final x = pieces[i];
      final m = x.add || o.kind == 'photo' ? 0.0 : math.max(4.0, x.blurPx * 1.3);
      // Very large text is stored smaller than it is shown so it always fits in one picture.
      final fw = x.size.width + m * 2, fh = x.size.height + m * 2;
      final k = math.min(1.0, (x.add ? 1024 : 4000) / math.max(fw, fh));
      final rec = ui.PictureRecorder();
      x.draw(Canvas(rec)
        ..scale(k)
        ..translate(m, m));
      final img = await rec.endRecording().toImage(math.max(1, (fw * k).ceil()), math.max(1, (fh * k).ceil()));
      final f = File('${dir.path}/o_${o.id}_$i.png');
      await f.writeAsBytes((await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
      img.dispose();
      final n = math.max(1, ((end - o.startMs) * step / 1000).ceil());
      final anim = <double>[];
      for (var q = 0; q < n; q++) {
        final v = pieceAt(o, x, q * 1000 / step, cw, whole);
        v[3] = v[3] * w / h; // movement is measured in canvas widths
        if (v[5] < 0.999) v[5] = v[5].clamp(0.0, 1.0);
        if (v[6] < 0.999) v[6] = v[6] * (x.size.height + m) / fh;
        if (v[8] > -5) v[8] = (v[8] * x.size.width + m) / fw;
        for (final e in v) {
          anim.add((e * 1e4).roundToDouble() / 1e4);
        }
      }
      list.add({
        'png': f.path, 'startMs': o.startMs, 'endMs': end, 'x': o.x, 'y': o.y, 'w': fw / w, 'h': fh / h, 'rot': o.rot, 'fps': step, 'add': x.add,
        'bx': x.blurPx / fw, 'by': x.blurPx / fh, 'sw': whole * 0.10 / fw, 'anim': anim,
      });
    }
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

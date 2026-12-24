import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'ui.dart';

/// The moving pictures of the home page. Each one shows what its box does.
/// All of them run on one clock; it stops while another page is open.
class HomeClock extends StatefulWidget {
  final Widget Function(BuildContext, Animation<double>) builder;
  const HomeClock(this.builder, {super.key});
  @override
  State<HomeClock> createState() => _HomeClockState();
}

class _HomeClockState extends State<HomeClock> with SingleTickerProviderStateMixin {
  late final c = AnimationController(vsync: this, duration: const Duration(seconds: 24));
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // people who turned animations off on their phone get a still page
    if (MediaQuery.of(context).disableAnimations) {
      c.stop();
      c.value = 0.12;
    } else if (!c.isAnimating) {
      c.repeat();
    }
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, c);
}

double _wave(double x) => math.sin(x * math.pi * 2);
double _ease(double x) => Curves.easeInOutCubic.transform(x.clamp(0.0, 1.0));

/// A village evening that a playhead cuts from dawn to day to night.
class ScenePaint extends CustomPainter {
  final Animation<double> t;
  ScenePaint(this.t) : super(repaint: t);

  static const looks = [
    // sky top, sky bottom, sun, far hills, near hills, ground
    [Color(0xFF3A1C5C), Color(0xFFFF8A3D), Color(0xFFFFE3A3), Color(0xFF7A2E5D), Color(0xFF46183F), Color(0xFF1C0A1E)],
    [Color(0xFF0C5F8C), Color(0xFFBCEBDD), Color(0xFFFFFFFF), Color(0xFF2F8F83), Color(0xFF14605A), Color(0xFF07302F)],
    [Color(0xFF050A24), Color(0xFF2B3E8F), Color(0xFFF1F4FF), Color(0xFF1B2766), Color(0xFF101A47), Color(0xFF060A20)],
  ];

  @override
  void paint(Canvas c, Size s) {
    final x = t.value * 6, i = x.floor(), f = x - i;
    _scene(c, s, looks[i % 3], i % 3 == 2);
    final cut = _ease((f - 0.62) / 0.38);
    if (cut <= 0) return;
    final px = -s.height * 0.22 + cut * (s.width + s.height * 0.44), lean = s.height * 0.18;
    c.save();
    c.clipPath(Path()
      ..moveTo(0, 0)
      ..lineTo(px + lean, 0)
      ..lineTo(px - lean, s.height)
      ..lineTo(0, s.height)
      ..close());
    _scene(c, s, looks[(i + 1) % 3], (i + 1) % 3 == 2);
    c.restore();
    final a = Offset(px + lean, 0), b = Offset(px - lean, s.height);
    c.drawLine(a, b, Paint()..color = const Color(0x55FFC247)..strokeWidth = 12..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8));
    c.drawLine(a, b, Paint()..color = const Color(0xFFFFE2A0)..strokeWidth = 2);
  }

  void _scene(Canvas c, Size s, List<Color> k, bool night) {
    final w = s.width, h = s.height, v = t.value;
    c.drawRect(Offset.zero & s, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: const Alignment(0, 0.45), colors: [k[0], k[1]]).createShader(Offset.zero & s));
    if (night) {
      final p = Paint();
      for (var i = 0; i < 46; i++) {
        final q = (i * 0.61803) % 1, r = (i * 0.38196 * 1.7) % 1;
        p.color = Colors.white.withValues(alpha: 0.35 + 0.5 * (0.5 + 0.5 * _wave(v * 8 + q * 5)).clamp(0, 1));
        c.drawCircle(Offset(q * w, r * h * 0.48), 0.7 + (i % 3) * 0.45, p);
      }
    }
    final sun = Offset(w * 0.72, h * (0.36 + 0.02 * _wave(v)));
    c.drawCircle(sun, h * 0.26, Paint()..shader = RadialGradient(colors: [k[2].withValues(alpha: night ? 0.28 : 0.6), k[2].withValues(alpha: 0)]).createShader(Rect.fromCircle(center: sun, radius: h * 0.26)));
    c.drawCircle(sun, h * (night ? 0.055 : 0.075), Paint()..color = k[2]);
    // hills slide at three speeds
    void hill(double y, double a, double speed, Color col, double n) {
      final p = Path()..moveTo(0, h);
      for (var px = 0.0; px <= w + 6; px += 6) {
        final u = px / w * n + v * speed;
        p.lineTo(px, h * (y - a * (0.6 * _wave(u) + 0.4 * _wave(u * 2 + 0.3))));
      }
      p
        ..lineTo(w, h)
        ..close();
      c.drawPath(p, Paint()..color = col);
    }

    hill(0.56, 0.05, 1, k[3], 1);
    hill(0.66, 0.045, 2, k[4], 1);
    // coconut trees
    final tree = Paint()..color = k[5]..style = PaintingStyle.stroke..strokeCap = StrokeCap.round;
    for (var i = 0; i < 4; i++) {
      final bx = ((i * 0.29 + 0.06 - v * 2) % 1.15 + 1.15) % 1.15 * w - w * 0.07, th = h * (0.26 + 0.07 * ((i * 7) % 3)), sway = _wave(v * 6 + i * 0.3) * 5;
      final top = Offset(bx + 9 + sway, h * 0.8 - th);
      tree.strokeWidth = 3.4;
      c.drawPath(Path()..moveTo(bx, h * 0.82)..quadraticBezierTo(bx + 2, h * 0.8 - th * 0.5, top.dx, top.dy), tree);
      for (var l = 0; l < 7; l++) {
        final an = -math.pi + l * math.pi / 6, r = th * 0.42;
        tree.strokeWidth = 2.6;
        c.drawPath(Path()..moveTo(top.dx, top.dy)..quadraticBezierTo(top.dx + math.cos(an) * r * 0.6, top.dy + math.sin(an) * r * 0.75 - r * 0.12, top.dx + math.cos(an) * r + sway * 0.4, top.dy + math.sin(an) * r * 0.35 + r * 0.38), tree);
      }
    }
    hill(0.79, 0.02, 3, k[5], 1);
    // birds
    final bird = Paint()..color = k[5].withValues(alpha: 0.75)..style = PaintingStyle.stroke..strokeWidth = 1.6..strokeCap = StrokeCap.round;
    for (var i = 0; i < 5; i++) {
      final b = Offset(((v * 2 + i * 0.055) % 1.0) * (w + 80) - 40, h * (0.2 + 0.035 * (i % 3) + 0.015 * _wave(v * 3 + i)));
      final u = 3.2 + 2 * _wave(v * 40 + i * 0.2);
      c.drawPath(Path()..moveTo(b.dx - 6, b.dy - u)..quadraticBezierTo(b.dx - 2, b.dy - 1, b.dx, b.dy)..quadraticBezierTo(b.dx + 2, b.dy - 1, b.dx + 6, b.dy - u), bird);
    }
  }

  @override
  bool shouldRepaint(ScenePaint o) => false;
}

/// The timeline under the scene; its playhead moves with the cuts.
class StripPaint extends CustomPainter {
  final Animation<double> t;
  StripPaint(this.t) : super(repaint: t);
  @override
  void paint(Canvas c, Size s) {
    final x = t.value * 6, w3 = s.width / 3;
    for (var i = 0; i < 3; i++) {
      final k = ScenePaint.looks[i], r = RRect.fromRectAndRadius(Rect.fromLTWH(i * w3 + 1.5, 0, w3 - 3, s.height * 0.56), const Radius.circular(5));
      c.drawRRect(r, Paint()..shader = LinearGradient(colors: [k[0], k[1]]).createShader(r.outerRect));
    }
    final p = Paint()..color = const Color(0xCC43D6C5)..strokeWidth = 1.6..strokeCap = StrokeCap.round;
    for (var q = 2.0; q < s.width; q += 3.6) {
      final h = s.height * 0.17 * (0.25 + 0.75 * (0.5 + 0.5 * _wave(q * 0.037) * _wave(q * 0.011 + 0.2)));
      c.drawLine(Offset(q, s.height * 0.81 - h), Offset(q, s.height * 0.81 + h), p);
    }
    final hx = (x % 3) / 3 * s.width;
    c.drawRect(Rect.fromLTWH(hx - 1, -3, 2, s.height + 5), Paint()..color = Colors.white);
    c.drawCircle(Offset(hx, -3), 3.6, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(StripPaint o) => false;
}

/// Letters of gold with a light that passes over them.
class GoldTitle extends StatelessWidget {
  final String text;
  final double size;
  final Animation<double> t;
  const GoldTitle(this.text, this.size, this.t, {super.key});
  @override
  Widget build(BuildContext context) {
    final st = TextStyle(fontSize: size, height: 1.05, fontWeight: FontWeight.w800, letterSpacing: -size * 0.035, color: Colors.white);
    return Stack(children: [
      Text(text, style: st.copyWith(color: const Color(0x99000000), shadows: const [Shadow(blurRadius: 22, color: Color(0xCC000000)), Shadow(offset: Offset(0, 3), blurRadius: 5, color: Color(0xAA000000))])),
      AnimatedBuilder(
        animation: t,
        builder: (_, child) {
          final p = (t.value * 5) % 1 * 2.6 - 0.8;
          return ShaderMask(
            blendMode: BlendMode.srcIn,
            shaderCallback: (r) => LinearGradient(
              begin: Alignment(-1 + (p - 0.5) * 2, -0.6),
              end: Alignment(1 + (p - 0.5) * 2, 0.6),
              colors: const [Color(0xFFFFB52E), Color(0xFFFFD983), Color(0xFFFFFFFF), Color(0xFFFFD983), Color(0xFFFF9D2E)],
              stops: const [0, 0.42, 0.5, 0.58, 1],
            ).createShader(r),
            child: child,
          );
        },
        child: Text(text, style: st),
      ),
    ]);
  }
}

/// Small moving picture inside a box. [kind]: slides, reels, audio, ring, photo, petals, confetti.
class BoxArt extends CustomPainter {
  final String kind;
  final Animation<double> t;
  BoxArt(this.kind, this.t) : super(repaint: t);

  @override
  void paint(Canvas c, Size s) {
    final v = t.value, w = s.width, h = s.height;
    final white = Paint()..color = Colors.white;
    switch (kind) {
      case 'slides':
        // photos that fly to the back of the pile, one after another
        final x = v * 10, i = x.floor(), f = _ease((x - i) * 1.7 - 0.5);
        for (var k = 3; k >= 0; k--) {
          final n = (i + k) % 3, d = k - f;
          c.save();
          var o = Offset(w * 0.6 - d * 13, h * 0.4 - d * 7), a = -0.05 + d * 0.075;
          var alpha = 1.0;
          if (k == 0) {
            o = Offset(w * 0.6 + f * w * 0.62, h * 0.4 - math.sin(f * math.pi) * 14);
            a = -0.05 + f * 0.5;
            alpha = 1 - f * 0.4;
          }
          if (k == 3) alpha = f;
          c.translate(o.dx, o.dy);
          c.rotate(a);
          final cw = w * 0.5, r = Rect.fromCenter(center: Offset.zero, width: cw, height: cw * 0.78);
          c.drawRRect(RRect.fromRectAndRadius(r.inflate(4), const Radius.circular(7)), Paint()..color = Colors.white.withValues(alpha: alpha));
          final l = ScenePaint.looks[n];
          c.clipRRect(RRect.fromRectAndRadius(r, const Radius.circular(4)));
          c.drawRect(r, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [l[0].withValues(alpha: alpha), l[1].withValues(alpha: alpha)]).createShader(r));
          c.drawCircle(Offset(cw * 0.17, -cw * 0.09), cw * 0.075, Paint()..color = l[2].withValues(alpha: alpha));
          c.drawPath(
              Path()
                ..moveTo(r.left, r.bottom)
                ..lineTo(r.left, r.height * 0.12)
                ..lineTo(-cw * 0.2, -r.height * 0.08)
                ..lineTo(cw * 0.06, r.height * 0.2)
                ..lineTo(cw * 0.24, r.height * 0.04)
                ..lineTo(r.right, r.height * 0.24)
                ..lineTo(r.right, r.bottom)
                ..close(),
              Paint()..color = l[4].withValues(alpha: alpha));
          c.restore();
        }
      case 'reels':
        // a phone whose mouth and song move together
        final r = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(w * 0.58, h * 0.4), width: h * 0.36, height: h * 0.6), const Radius.circular(12));
        c.drawRRect(r, Paint()..color = const Color(0x40000000));
        c.drawRRect(r, Paint()..color = Colors.white..style = PaintingStyle.stroke..strokeWidth = 2.6);
        final m = Offset(w * 0.58, h * 0.35), beat = (0.5 + 0.5 * _wave(v * 34)) * (0.6 + 0.4 * _wave(v * 9));
        c.drawPath(
            Path()
              ..moveTo(m.dx - 15, m.dy)
              ..quadraticBezierTo(m.dx - 7, m.dy - 9, m.dx, m.dy - 5)
              ..quadraticBezierTo(m.dx + 7, m.dy - 9, m.dx + 15, m.dy)
              ..quadraticBezierTo(m.dx, m.dy + 11 + beat * 9, m.dx - 15, m.dy)
              ..close(),
            white);
        c.drawOval(Rect.fromCenter(center: m + Offset(0, 1.5 + beat * 2.5), width: 19, height: 2 + beat * 9), Paint()..color = const Color(0xFF8E0F45));
        for (var i = 0; i < 7; i++) {
          final z = 2.5 + 8 * (0.5 + 0.5 * _wave(v * 34 + i * 0.21)) * (0.6 + 0.4 * _wave(v * 9));
          c.drawLine(Offset(m.dx - 13.5 + i * 4.5, h * 0.57 - z), Offset(m.dx - 13.5 + i * 4.5, h * 0.57 + z), Paint()..color = K.gold..strokeWidth = 2.4..strokeCap = StrokeCap.round);
        }
        for (var i = 0; i < 3; i++) {
          final f = (v * 7 + i / 3) % 1;
          _heart(c, Offset(w * 0.86 + 6 * _wave(f + i * 0.3), h * (0.62 - f * 0.55)), 6 + 3 * f, Colors.white.withValues(alpha: math.sin(f * math.pi) * 0.9));
        }
      case 'audio':
        final p = Paint()..strokeWidth = 3.6..strokeCap = StrokeCap.round;
        const n = 13;
        for (var i = 0; i < n; i++) {
          final z = h * 0.24 * (0.2 + 0.8 * (0.5 + 0.5 * _wave(v * (22 + (i * 5) % 7) + i * 0.17)) * (1 - ((i - 6).abs() / 9)));
          p.color = Color.lerp(Colors.white, const Color(0xFF8FD3FF), i / n)!;
          c.drawLine(Offset(w * 0.16 + i * w * 0.68 / (n - 1), h * 0.34 - z), Offset(w * 0.16 + i * w * 0.68 / (n - 1), h * 0.34 + z), p);
        }
      case 'ring':
        final o = Offset(w * 0.52, h * 0.34);
        for (var i = 0; i < 3; i++) {
          final f = (v * 14 + i / 3) % 1;
          c.drawCircle(o, h * (0.14 + 0.24 * f), Paint()..color = Colors.white.withValues(alpha: (1 - f) * 0.5)..style = PaintingStyle.stroke..strokeWidth = 2);
        }
        c.save();
        c.translate(o.dx, o.dy);
        final on = (v * 7) % 1 < 0.62;
        c.rotate(on ? 0.2 * _wave(v * 160) : 0);
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: h * 0.19, height: h * 0.34), const Radius.circular(7)), white);
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: const Offset(0, -2), width: h * 0.15, height: h * 0.24), const Radius.circular(3)), Paint()..color = const Color(0xFF0C6340));
        final tp = TextPainter(text: const TextSpan(text: '♪', style: TextStyle(color: Colors.white, fontSize: 17, height: 1)), textDirection: TextDirection.ltr)..layout();
        tp.paint(c, Offset(-tp.width / 2, -tp.height / 2 - 2));
        c.restore();
      case 'photo':
        // the picture stays, its weight goes down
        final f = _ease(((v * 5) % 1) * 1.8 - 0.4), r = Rect.fromCenter(center: Offset(w * 0.5, h * 0.27), width: w * 0.56, height: h * 0.33);
        final l = ScenePaint.looks[0];
        c.drawRRect(RRect.fromRectAndRadius(r.inflate(3), const Radius.circular(7)), white);
        c.save();
        c.clipRRect(RRect.fromRectAndRadius(r, const Radius.circular(5)));
        c.drawRect(r, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [l[0], l[1]]).createShader(r));
        c.drawCircle(r.center + Offset(r.width * 0.2, -r.height * 0.12), 5, Paint()..color = l[2]);
        c.drawPath(Path()..moveTo(r.left, r.bottom)..lineTo(r.left + r.width * 0.3, r.center.dy)..lineTo(r.left + r.width * 0.55, r.bottom - 4)..lineTo(r.left + r.width * 0.75, r.center.dy + 5)..lineTo(r.right, r.bottom)..close(), Paint()..color = l[4]);
        c.restore();
        final b = Rect.fromLTWH(r.left - 3, h * 0.52, r.width + 6, 6);
        c.drawRRect(RRect.fromRectAndRadius(b, const Radius.circular(3)), Paint()..color = const Color(0x45FFFFFF));
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(b.left, b.top, b.width * (1 - 0.78 * f), 6), const Radius.circular(3)), Paint()..color = Color.lerp(const Color(0xFFFF8A8A), const Color(0xFF7CF0B0), f)!);
      case 'petals':
        for (var i = 0; i < 12; i++) {
          final f = (v * (2 + i % 3) + i * 0.137) % 1;
          c.save();
          c.translate(((i * 0.618) % 1) * w + 12 * _wave(f + i * 0.2), f * (h + 24) - 12);
          c.rotate(f * 7 + i);
          c.scale(1, 0.55 + 0.45 * _wave(f * 3 + i * 0.1).abs());
          c.drawOval(Rect.fromCenter(center: Offset.zero, width: 11, height: 7), Paint()..color = (i.isEven ? const Color(0xFFFFB02E) : const Color(0xFFFF6B3D)).withValues(alpha: 0.9));
          c.restore();
        }
      case 'confetti':
        const k = [Color(0xFFFFE14D), Color(0xFF6CE5FF), Color(0xFFFFFFFF), Color(0xFF9BFF8A), Color(0xFFFF9BD2)];
        for (var i = 0; i < 20; i++) {
          final f = (v * (3 + i % 3) + i * 0.0931) % 1;
          c.save();
          c.translate(((i * 0.618) % 1) * w + 9 * _wave(f * 2 + i * 0.13), f * (h + 20) - 10);
          c.rotate(f * 12 + i);
          c.drawRect(Rect.fromCenter(center: Offset.zero, width: 6, height: 3.2 * _wave(f * 6 + i * 0.1).abs() + 0.8), Paint()..color = k[i % 5]);
          c.restore();
        }
    }
  }

  void _heart(Canvas c, Offset o, double r, Color k) => c.drawPath(
      Path()
        ..moveTo(o.dx, o.dy + r)
        ..cubicTo(o.dx - r * 1.7, o.dy - r * 0.2, o.dx - r * 0.8, o.dy - r * 1.3, o.dx, o.dy - r * 0.4)
        ..cubicTo(o.dx + r * 0.8, o.dy - r * 1.3, o.dx + r * 1.7, o.dy - r * 0.2, o.dx, o.dy + r)
        ..close(),
      Paint()..color = k);

  @override
  bool shouldRepaint(BoxArt o) => o.kind != kind;
}

/// One box of the home page: moving picture above, name below.
class HomeBox extends StatelessWidget {
  final String title, sub, art;
  final List<Color> colors;
  final String? photo;
  final Animation<double> t;
  final VoidCallback onTap;
  final bool big;
  const HomeBox(this.title, this.sub, this.art, this.colors, this.t, this.onTap, {super.key, this.photo, this.big = false});
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: '$title. $sub',
        excludeSemantics: true,
        child: Material(
          borderRadius: BorderRadius.circular(22),
          clipBehavior: Clip.antiAlias,
          color: colors.last,
          child: Stack(fit: StackFit.expand, children: [
            DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: colors))),
            if (photo != null)
              AnimatedBuilder(
                animation: t,
                builder: (_, child) => Transform.scale(scale: 1.1 + 0.07 * _wave(t.value * 2), alignment: Alignment.topCenter, child: child),
                child: Image.asset(photo!, fit: BoxFit.cover, alignment: Alignment.topCenter, cacheWidth: 540),
              ),
            RepaintBoundary(child: CustomPaint(painter: BoxArt(art, t))),
            const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment(0, -0.1), end: Alignment.bottomCenter, colors: [Color(0x00000000), Color(0x99000000)]))),
            Align(
              alignment: Alignment.bottomLeft,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(13, 0, 10, 12),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.white, fontSize: big ? 19 : 15, fontWeight: FontWeight.w700, shadows: const [Shadow(blurRadius: 8, color: Color(0x99000000))])),
                  Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xE6FFFFFF), fontSize: 12)),
                ]),
              ),
            ),
            Material(type: MaterialType.transparency, child: InkWell(onTap: onTap)),
          ]),
        ),
      );
}

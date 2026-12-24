import 'dart:math' as math;

import 'package:flutter/material.dart';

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

/// The lake at sunset, slowly coming closer. Between the two looks a line passes, as in the editor.
class HomeScene extends StatelessWidget {
  final Animation<double> t;
  const HomeScene(this.t, {super.key});
  static const _cool = ColorFilter.matrix([0.72, 0.10, 0.02, 0, -6, 0.04, 0.86, 0.10, 0, 0, 0.02, 0.16, 1.12, 0, 14, 0, 0, 0, 1, 0]);
  @override
  Widget build(BuildContext context) {
    const im = Image(image: AssetImage('assets/home/hero.webp'), fit: BoxFit.cover, alignment: Alignment(0.35, -0.5), gaplessPlayback: true);
    const cool = ColorFiltered(colorFilter: _cool, child: SizedBox.expand(child: im));
    return AnimatedBuilder(
      animation: t,
      builder: (_, child) {
        final w = 0.5 - 0.5 * math.cos(t.value * math.pi * 2), x = 0.5 - 0.5 * math.cos(t.value * math.pi * 4);
        return Transform.scale(
          scale: 1.04 + 0.07 * w,
          alignment: const Alignment(0.35, -0.2),
          child: Stack(fit: StackFit.expand, children: [child!, ClipRect(clipper: _Part(x), child: cool), CustomPaint(painter: _Line(x))]),
        );
      },
      child: im,
    );
  }
}

class _Part extends CustomClipper<Rect> {
  final double x;
  const _Part(this.x);
  @override
  Rect getClip(Size s) => Rect.fromLTRB(s.width * x, 0, s.width, s.height);
  @override
  bool shouldReclip(_Part o) => o.x != x;
}

class _Line extends CustomPainter {
  final double x;
  const _Line(this.x);
  @override
  void paint(Canvas c, Size s) => c.drawRect(Rect.fromLTWH(s.width * x - 0.6, 0, 1.2, s.height), Paint()..color = const Color(0xB3FFFFFF));
  @override
  bool shouldRepaint(_Line o) => o.x != x;
}

/// Letters of silver with a light that passes over them.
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
              colors: const [Color(0xFFF4F5F8), Color(0xFFCDD1DA), Color(0xFFFFFFFF), Color(0xFFC9CDD6), Color(0xFFEDEFF3)],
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

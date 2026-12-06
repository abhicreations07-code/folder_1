import 'dart:math';

import 'package:flutter/material.dart';

/// తెరవగానే వచ్చే animated flash screen
/// బొమ్మ 412 × 917 — Welcome to, logo, సీతాకోకచిలుక విడిగా animate అవుతాయి
class SplashAnim extends StatefulWidget {
  const SplashAnim({super.key});
  @override
  State<SplashAnim> createState() => _SplashAnimState();
}

class _SplashAnimState extends State<SplashAnim> with TickerProviderStateMixin {
  late final AnimationController _in = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600))..forward();
  late final AnimationController _loop = AnimationController(vsync: this, duration: const Duration(seconds: 6))..repeat();

  static const _w = 412.0, _h = 917.0;

  @override
  void dispose() {
    _in.dispose();
    _loop.dispose();
    super.dispose();
  }

  Animation<double> _iv(double a, double b, [Curve c = Curves.easeOutCubic]) => CurvedAnimation(parent: _in, curve: Interval(a, b, curve: c));

  @override
  Widget build(BuildContext context) {
    final bg = _iv(0, .3, Curves.easeOut);
    final zoom = _iv(0, 1, Curves.easeOutCubic);
    final wel = _iv(.12, .38);
    final logo = _iv(.28, .70, Curves.elasticOut);
    final logoFade = _iv(.28, .42);
    final fly = _iv(.55, .90);
    final walk = _iv(.20, .78, Curves.easeOut);
    return ColoredBox(
      color: const Color(0xFFF4EEF7),
      child: SizedBox.expand(
        child: FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(
            width: _w,
            height: _h,
            child: AnimatedBuilder(
              animation: Listenable.merge([_in, _loop]),
              builder: (context, _) {
                final t = _loop.value * 2 * pi;
                final breathe = 1 + .025 * sin(t * 2);
                final flap = .55 + .45 * (sin(t * 22).abs());
                final drift = Offset(4 * sin(t * 1.5), 5 * sin(t * 2.3));
                return Stack(clipBehavior: Clip.hardEdge, children: [
                  // పూర్తి background — మెల్లగా zoom
                  Positioned.fill(
                    child: Opacity(
                      opacity: bg.value,
                      child: Transform.scale(scale: 1.07 - .07 * zoom.value, child: Image.asset('assets/splash/splash_bg.jpg', fit: BoxFit.fill)),
                    ),
                  ),
                  // మెల్లగా పైకి ఎగిరే రంగుల బుడగలు, మెరుపులు
                  Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _Bubbles(_loop.value, bg.value)))),
                  // Welcome to
                  Positioned(
                    left: 8,
                    right: 0,
                    top: 189 - 18 * (1 - wel.value),
                    child: Opacity(
                      opacity: wel.value.clamp(0.0, 1.0),
                      child: const Text('Welcome to',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Color(0xFF23527D), fontSize: 28, height: 1.0, fontWeight: FontWeight.w900, fontFamily: 'Roboto', letterSpacing: .2, shadows: [Shadow(color: Color(0x33FFFFFF), blurRadius: 6)])),
                    ),
                  ),
                  // చిన్నారి logo — ఎగిరి పడి, తర్వాత మెల్లగా ఊపిరి
                  Positioned(
                    left: 128,
                    top: 249,
                    width: 162,
                    child: Opacity(
                      opacity: logoFade.value.clamp(0.0, 1.0),
                      child: Transform.scale(scale: (.35 + .65 * logo.value) * (_in.isCompleted ? breathe : 1), child: Image.asset('assets/splash/logo.png')),
                    ),
                  ),
                  // పాప — ఎడమ నుంచి నడుచుకుంటూ వస్తుంది
                  Positioned(
                    left: 124 - 280 * (1 - walk.value),
                    top: 450 - (walk.value < 1 ? 7 * sin(walk.value * pi * 9).abs() : 3 * sin(t * 3).abs()),
                    width: 158,
                    child: Opacity(
                      opacity: walk.value > 0 ? 1 : 0,
                      child: Transform.rotate(
                        angle: walk.value < 1 ? .05 * sin(walk.value * pi * 9) : .015 * sin(t * 3),
                        child: Image.asset('assets/splash/girl.png'),
                      ),
                    ),
                  ),
                  // సీతాకోకచిలుక — ఎగురుకుంటూ వచ్చి రెక్కలు ఆడిస్తుంది
                  Positioned(
                    left: 232.0 + 150 * (1 - fly.value) + (fly.value > .99 ? drift.dx : 0),
                    top: 249 - 120 * (1 - fly.value) + (fly.value > .99 ? drift.dy : 0) + 20 * sin(fly.value * pi),
                    width: 41,
                    child: Opacity(
                      opacity: fly.value > 0 ? 1 : 0,
                      child: Transform(
                        alignment: Alignment.center,
                        transform: Matrix4.identity()..scale(flap, 1.0),
                        child: Image.asset('assets/splash/butterfly.png'),
                      ),
                    ),
                  ),
                ]);
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _Bubbles extends CustomPainter {
  final double t;
  final double o;
  _Bubbles(this.t, this.o);

  static const _cols = [Color(0xFFFF8FB1), Color(0xFF8FD3FF), Color(0xFFFFD54A), Color(0xFFA68DFF), Color(0xFF7BE0A1), Color(0xFFFFB347)];

  @override
  void paint(Canvas canvas, Size s) {
    final r = Random(7);
    for (var i = 0; i < 22; i++) {
      final x = r.nextDouble() * s.width;
      final speed = .5 + r.nextDouble();
      final phase = r.nextDouble();
      final rad = 3 + r.nextDouble() * 7;
      final p = (t * speed + phase) % 1.0;
      final y = s.height * (1.02 - p * 1.1);
      final dx = 10 * sin((p * 4 + phase) * pi);
      final a = (sin(p * pi) * .55 * o).clamp(0.0, 1.0);
      final c = _cols[i % _cols.length];
      canvas.drawCircle(Offset(x + dx, y), rad, Paint()..color = c.withOpacity(a * .55));
      canvas.drawCircle(Offset(x + dx - rad * .3, y - rad * .3), rad * .28, Paint()..color = Colors.white.withOpacity(a * .8));
    }
    // మెరుపులు ✦
    for (var i = 0; i < 9; i++) {
      final x = r.nextDouble() * s.width;
      final y = 60 + r.nextDouble() * s.height * .5;
      final tw = (sin((t * 6 + i * .7) * pi) + 1) / 2;
      final size = 3 + 4 * tw;
      final paint = Paint()..color = Colors.white.withOpacity(tw * .9 * o);
      final path = Path()
        ..moveTo(x, y - size)
        ..quadraticBezierTo(x, y, x + size, y)
        ..quadraticBezierTo(x, y, x, y + size)
        ..quadraticBezierTo(x, y, x - size, y)
        ..quadraticBezierTo(x, y, x, y - size);
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _Bubbles old) => old.t != t || old.o != o;
}

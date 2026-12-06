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
    final walk = _iv(.20, .50, Curves.easeOut);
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
                  // Welcome to
                  Positioned(
                    left: 8,
                    right: 0,
                    top: 189 - 18 * (1 - wel.value),
                    child: Opacity(
                      opacity: wel.value.clamp(0.0, 1.0),
                      child: const Text('Welcome to',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Color(0xFF23527D), fontSize: 27, height: 1.0, fontWeight: FontWeight.w900, fontFamily: 'Roboto', letterSpacing: 0, shadows: [Shadow(color: Color(0x33FFFFFF), blurRadius: 6)])),
                    ),
                  ),
                  // చిన్నారి logo — ఎగిరి పడి, తర్వాత మెల్లగా ఊపిరి
                  Positioned(
                    left: 128,
                    top: 249,
                    width: 162,
                    child: Opacity(
                      opacity: logoFade.value.clamp(0.0, 1.0),
                      child: Transform.scale(scale: .35 + .65 * logo.value, child: Image.asset('assets/splash/logo.png')),
                    ),
                  ),
                  // పాప — ఒకే చోట, కదలకుండా (మెల్లగా కనిపిస్తుంది)
                  Positioned(
                    left: 124,
                    top: 450,
                    width: 158,
                    child: Opacity(opacity: walk.value.clamp(0.0, 1.0), child: Image.asset('assets/splash/girl.png')),
                  ),
                  // సీతాకోకచిలుక — ఎగురుకుంటూ వచ్చి రెక్కలు ఆడిస్తుంది
                  Positioned(
                    left: 232.0 + 150 * (1 - fly.value) + fly.value * (14 * sin(t) + drift.dx),
                    top: 249 - 120 * (1 - fly.value) + 20 * sin(fly.value * pi) + fly.value * (10 * sin(t * 2) + drift.dy),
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

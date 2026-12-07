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
    final top = MediaQuery.of(context).padding.top;
    final wel = _iv(.08, .34);
    final logo = _iv(.18, .62, Curves.elasticOut);
    final logoFade = _iv(.18, .32);
    final girl = _iv(.10, .40, Curves.easeOut);
    final appear = _iv(.32, .48, Curves.easeOut); // సీతాకోకచిలుక అక్కడే కనిపిస్తుంది
    final land = _iv(.60, .96, Curves.easeInOutCubic); // చిన్నారి పేరు మీద వాలుతుంది
    return ColoredBox(
      color: const Color(0xFFF4EEF7),
      child: Stack(children: [
        SizedBox.expand(
          child: FittedBox(
            fit: BoxFit.cover,
            child: SizedBox(
              width: _w,
              height: _h,
              child: AnimatedBuilder(
                animation: Listenable.merge([_in, _loop]),
                builder: (context, _) {
                  final t = _loop.value * 2 * pi;
                  final drift = Offset(4 * sin(t * 1.5), 4 * sin(t * 2.3));
                  // ఎగురుతున్నప్పుడు వేగంగా, వాలాక మెల్లగా రెక్కలు
                  final fast = .55 + .45 * (sin(t * 22).abs());
                  final slow = .78 + .22 * (sin(t * 5).abs());
                  final flap = fast + (slow - fast) * land.value;
                  // పేరు పైన చిన్న వలయంలో ఎగురుతూ...
                  final hx = 262.0 + 18 * sin(t * 1.3) + drift.dx;
                  final hy = 206.0 + 12 * sin(t * 2.1) + drift.dy;
                  // ...'రి' అక్షరం మీద వాలుతుంది
                  const lx = 236.0, ly = 270.0;
                  final bx = hx + (lx - hx) * land.value;
                  final by = hy + (ly - hy) * land.value - 22 * sin(land.value * pi) + (land.value >= 1 ? 1.2 * sin(t * 3) : 0);
                  return Stack(clipBehavior: Clip.hardEdge, children: [
                    // background — మొదటి నుంచే పూర్తిగా, తెలుపు లేకుండా
                    Positioned.fill(child: Image.asset('assets/splash/splash_bg.jpg', fit: BoxFit.fill)),
                    // Welcome to
                    Positioned(
                      left: 8,
                      right: 0,
                      top: 203 - 16 * (1 - wel.value),
                      child: Opacity(
                        opacity: wel.value.clamp(0.0, 1.0),
                        child: const Text('Welcome to',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Color(0xFF23527D), fontSize: 23, height: 1.0, fontWeight: FontWeight.w900, fontFamily: 'Roboto', shadows: [Shadow(color: Color(0x33FFFFFF), blurRadius: 6)])),
                      ),
                    ),
                    // చిన్నారి logo — కొంచెం చిన్నగా
                    Positioned(
                      left: 141,
                      top: 256,
                      width: 136,
                      child: Opacity(
                        opacity: logoFade.value.clamp(0.0, 1.0),
                        child: Transform.scale(scale: .4 + .6 * logo.value, child: Image.asset('assets/splash/logo.png')),
                      ),
                    ),
                    // పాప — కొంచెం చిన్నగా, కదలకుండా
                    Positioned(
                      left: 137,
                      top: 489,
                      width: 132,
                      child: Opacity(opacity: girl.value.clamp(0.0, 1.0), child: Image.asset('assets/splash/girl.png')),
                    ),
                    // సీతాకోకచిలుక
                    Positioned(
                      left: bx,
                      top: by,
                      width: 30,
                      child: Opacity(
                        opacity: appear.value.clamp(0.0, 1.0),
                        child: Transform(
                          alignment: Alignment.center,
                          transform: Matrix4.identity()
                            ..rotateZ(-.18 * land.value)
                            ..scale(flap, 1.0),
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
        // పైన time అక్షరాలు తెల్లగా కనిపించడానికి మెత్తని నీడ
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: top + 26,
          child: const IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x59203A5C), Color(0x00203A5C)],
                ),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

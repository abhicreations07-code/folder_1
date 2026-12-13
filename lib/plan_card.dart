import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Profile లో Subscription box — blue theme, round % circle, మిగిలిన రోజులు, validity
class PlanCard extends StatelessWidget {
  final String planName;
  final int start, until; // milliseconds
  final VoidCallback? onTap;
  const PlanCard({super.key, required this.planName, required this.start, required this.until, this.onTap});

  static String fd(int t) {
    final d = DateTime.fromMillisecondsSinceEpoch(t);
    const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${d.day.toString().padLeft(2, '0')} ${m[d.month - 1]} ${d.year}';
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now().millisecondsSinceEpoch;
    final total = (until - start).clamp(1, 1 << 62);
    final frac = ((until - now) / total).clamp(0.0, 1.0);
    final days = ((until - now) / 86400000).ceil().clamp(0, 9999);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0x404C7BEA)),
          gradient: const RadialGradient(center: Alignment.topLeft, radius: 1.6, colors: [Color(0xFF1C2F63), Color(0xFF141C33), Color(0xFF111829)], stops: [0, .52, 1]),
          boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 24, offset: Offset(0, 8))],
        ),
        child: Row(children: [
          SizedBox(
            width: 106,
            height: 106,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: frac),
              duration: const Duration(milliseconds: 900),
              curve: Curves.easeOutCubic,
              builder: (_, v, __) => CustomPaint(
                painter: _Ring(v),
                child: Center(child: Text('${(v * 100).round()}%', style: const TextStyle(color: Colors.white, fontSize: 23, fontWeight: FontWeight.w700, letterSpacing: -.5))),
              ),
            ),
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Text('PREMIUM', style: TextStyle(color: Color(0xFF9DB8FF), fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: 2)),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(color: const Color(0x223FD48F), borderRadius: BorderRadius.circular(20)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Container(width: 6, height: 6, decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF3FD48F), boxShadow: [BoxShadow(color: Color(0xFF3FD48F), blurRadius: 6)])),
                    const SizedBox(width: 5),
                    const Text('Active', style: TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w500)),
                  ]),
                ),
              ]),
              const SizedBox(height: 10),
              Text('$days', style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w700, height: 1)),
              const SizedBox(height: 4),
              const Text('రోజులు మిగిలాయి', style: TextStyle(color: Color(0xFFC9CFDA), fontSize: 13)),
              Container(height: 1, color: const Color(0x14FFFFFF), margin: const EdgeInsets.symmetric(vertical: 10)),
              Text.rich(
                TextSpan(style: const TextStyle(color: Color(0xFF9AA3B2), fontSize: 11.5), children: [
                  TextSpan(text: '$planName  ·  Valid till '),
                  TextSpan(text: fd(until), style: const TextStyle(color: Color(0xFFE6E9EF), fontWeight: FontWeight.w500)),
                ]),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _Ring extends CustomPainter {
  final double v;
  _Ring(this.v);
  @override
  void paint(Canvas c, Size s) {
    const sw = 6.0;
    final r = Rect.fromLTWH(sw / 2 + 2, sw / 2 + 2, s.width - sw - 4, s.height - sw - 4);
    c.drawArc(r, 0, math.pi * 2, false, Paint()..style = PaintingStyle.stroke..strokeWidth = sw..color = const Color(0x12FFFFFF));
    if (v <= 0) return;
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = sw
      ..strokeCap = StrokeCap.round
      ..shader = const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF8FB0FF), Color(0xFF2B55C4)]).createShader(r);
    c.drawArc(r, -math.pi / 2, math.pi * 2 * v, false, Paint()..style = PaintingStyle.stroke..strokeWidth = sw + 6..strokeCap = StrokeCap.round..color = const Color(0x334C7BEA)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6));
    c.drawArc(r, -math.pi / 2, math.pi * 2 * v, false, p);
  }

  @override
  bool shouldRepaint(_Ring o) => o.v != v;
}

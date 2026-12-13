import 'package:flutter/material.dart';

import '../data.dart';
import '../ui.dart';

class PremiumPage extends StatefulWidget {
  const PremiumPage({super.key});
  @override
  State<PremiumPage> createState() => _PremiumPageState();
}

class _PremiumPageState extends State<PremiumPage> {
  String _sel = 'y1';

  String _fd(num? t) {
    if (t == null) return '—';
    final d = DateTime.fromMillisecondsSinceEpoch(t.toInt());
    const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${d.day.toString().padLeft(2, '0')} ${m[d.month - 1]} ${d.year}';
  }

  @override
  Widget build(BuildContext context) {
    final Map<String, dynamic> p = Store.I.plan ?? <String, dynamic>{};
    Plan? cp;
    for (final x in kPlans) {
      if (x.id == p['id']) cp = x;
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    final active = cp != null && ((p['until'] as num?) ?? 0) > now;
    final left = active ? (((p['until'] as num) - now) / ((p['until'] as num) - (p['start'] as num)) * 100).clamp(0, 100).round() : 0;
    final daysLeft = active ? (((p['until'] as num) - now) / 86400000).ceil() : 0;
    final sel = kPlans.firstWhere((x) => x.id == _sel);

    return Scaffold(
      appBar: const PageHead('Premium'),
      body: Stack(children: [
        Positioned(
          top: -40,
          left: 0,
          right: 0,
          height: 240,
          child: const DecoratedBox(decoration: BoxDecoration(gradient: RadialGradient(colors: [Color(0x40E8A33D), Colors.transparent]))),
        ),
        ListView(
          padding: const EdgeInsets.fromLTRB(14, 18, 14, 130),
          children: [
            Center(
              child: Container(
                width: 70,
                height: 70,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFF5C76A), Color(0xFFD98E1F)]),
                  boxShadow: const [BoxShadow(color: Color(0x99D98E1F), blurRadius: 30, offset: Offset(0, 14), spreadRadius: -12)],
                ),
                child: const Icon(Icons.workspace_premium_rounded, color: Color(0xFF2A1604), size: 36),
              ),
            ),
            const SizedBox(height: 12),
            const Center(child: Text('Premium', style: TextStyle(color: C.text, fontSize: 24, fontWeight: FontWeight.w700))),
            const SizedBox(height: 20),
            // Current plan
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: C.card2, borderRadius: BorderRadius.circular(14), border: Border.all(color: Colors.white10)),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(
                  width: 74,
                  height: 74,
                  child: Stack(alignment: Alignment.center, children: [
                    SizedBox.expand(child: CircularProgressIndicator(value: left / 100, strokeWidth: 6, color: C.gold, backgroundColor: Colors.white12)),
                    Column(mainAxisSize: MainAxisSize.min, children: [
                      Text('$left%', style: const TextStyle(color: C.text, fontSize: 15, fontWeight: FontWeight.w700)),
                      const Text('LEFT', style: TextStyle(color: Color(0xFFFFD48A), fontSize: 8.5, fontWeight: FontWeight.w600, letterSpacing: .5)),
                    ]),
                  ]),
                ),
                const SizedBox(width: 18),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      const Expanded(child: Text('Current plan', style: TextStyle(color: Color(0xFFAAB4C6), fontSize: 12.5))),
                      Container(
                        height: 26,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        decoration: BoxDecoration(
                          color: active ? const Color(0x242EC48C) : Colors.white10,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: active ? const Color(0x592EC48C) : Colors.white24),
                        ),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Container(width: 7, height: 7, decoration: BoxDecoration(shape: BoxShape.circle, color: active ? const Color(0xFF3FD48F) : const Color(0xFF8792A8))),
                          const SizedBox(width: 6),
                          Text(active ? 'Active' : 'Inactive', style: TextStyle(color: active ? const Color(0xFF7FE0B0) : const Color(0xFFC9D0DC), fontSize: 12, fontWeight: FontWeight.w600)),
                        ]),
                      ),
                    ]),
                    const SizedBox(height: 4),
                    Text(active ? cp!.name : 'Free', style: const TextStyle(color: C.text, fontSize: 19, fontWeight: FontWeight.w700)),
                    if (active) Text('$daysLeft days left', style: const TextStyle(color: Color(0xFFFFD48A), fontSize: 12.5)),
                    const SizedBox(height: 10),
                    const Divider(height: 1, color: Colors.white12),
                    const SizedBox(height: 10),
                    Row(children: [
                      Expanded(child: _date('Purchased', active ? _fd(p['start'] as num) : '—')),
                      Expanded(child: _date('Ends on', active ? _fd(p['until'] as num) : '—')),
                    ]),
                  ]),
                ),
              ]),
            ),
            const SizedBox(height: 22),
            for (final pl in kPlans) ...[
              _plan(pl),
              const SizedBox(height: 14),
            ],
          ],
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: Container(
            padding: EdgeInsets.fromLTRB(14, 14, 14, 14 + MediaQuery.of(context).padding.bottom),
            decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x000A0F1E), C.bg], stops: [0, .28])),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Pressable(
                onTap: () => toast(context, 'పేమెంట్ త్వరలో అందుబాటులోకి వస్తుంది'),
                child: Container(
                  height: 54,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    gradient: const LinearGradient(colors: [Color(0xFFF5C76A), Color(0xFFD98E1F)]),
                    boxShadow: const [BoxShadow(color: Color(0x99D98E1F), blurRadius: 24, offset: Offset(0, 12), spreadRadius: -12)],
                  ),
                  child: Text('Continue · ₹${sel.price}', style: const TextStyle(color: Color(0xFF2A1604), fontSize: 16.5, fontWeight: FontWeight.w700)),
                ),
              ),
              const SizedBox(height: 10),
              const Text('Cancel anytime · Secure payment', style: TextStyle(color: Color(0xFFAAB4C6), fontSize: 11.5)),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _date(String l, String v) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(l, style: const TextStyle(color: Color(0xFFAAB4C6), fontSize: 11)),
        const SizedBox(height: 1),
        Text(v, style: const TextStyle(color: C.text, fontSize: 13.5, fontWeight: FontWeight.w600)),
      ]);

  Widget _plan(Plan pl) {
    final on = _sel == pl.id;
    final off = ((1 - pl.price / pl.mrp) * 100).round();
    final pm = (pl.price / pl.months).round();
    return Pressable(
      onTap: () => setState(() => _sel = pl.id),
      child: Stack(clipBehavior: Clip.none, children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            color: on ? const Color(0x24E8A33D) : C.card2,
            border: Border.all(color: on ? C.gold : Colors.white24, width: 1.5),
          ),
          child: Row(children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 22,
              height: 22,
              decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: on ? C.gold : const Color(0xFF6B7690), width: 2)),
              alignment: Alignment.center,
              child: AnimatedScale(
                scale: on ? 1 : 0,
                duration: const Duration(milliseconds: 150),
                child: Container(width: 10, height: 10, decoration: const BoxDecoration(shape: BoxShape.circle, color: C.gold)),
              ),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(pl.name, style: const TextStyle(color: C.text, fontSize: 16.5, fontWeight: FontWeight.w600)),
                const SizedBox(height: 3),
                Text('₹$pm / month', style: const TextStyle(color: Color(0xFFAAB4C6), fontSize: 12.5)),
              ]),
            ),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              if (off > 0)
                Container(
                  margin: const EdgeInsets.only(bottom: 3),
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(color: const Color(0x242EC48C), borderRadius: BorderRadius.circular(4)),
                  child: Text('SAVE $off%', style: const TextStyle(color: Color(0xFF7FE0B0), fontSize: 9.5, fontWeight: FontWeight.w700)),
                ),
              Text('₹${pl.price}', style: const TextStyle(color: C.text, fontSize: 19, fontWeight: FontWeight.w700)),
              if (pl.mrp > pl.price)
                Text('₹${pl.mrp}', style: const TextStyle(color: Color(0xFF8792A8), fontSize: 11.5, decoration: TextDecoration.lineThrough, decorationColor: Color(0xFF8792A8))),
            ]),
          ]),
        ),
        if (pl.id == 'y1')
          Positioned(
            top: -10,
            left: 14,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(5), gradient: const LinearGradient(colors: [Color(0xFFF5C76A), Color(0xFFD98E1F)])),
              child: const Text('MOST POPULAR', style: TextStyle(color: Color(0xFF2A1604), fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: .5)),
            ),
          ),
      ]),
    );
  }
}

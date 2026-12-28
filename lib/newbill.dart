import 'package:flutter/material.dart';

import 'data.dart';
import 'editor.dart';
import 'join.dart';
import 'staff.dart';
import 'ui.dart';

/// The colour picture of a kind of work on its pale square.
class KindIcon extends StatelessWidget {
  final String kind; // one of [kinds], or 'full'
  final double size;
  const KindIcon(this.kind, {super.key, this.size = 84});

  static const _bg = {
    'flex': Color(0xFFEFF6FF),
    'offset': Color(0xFFF5F3FF),
    'mic': Color(0xFFFEF2F2),
    'auto': Color(0xFFF0FDF4),
    'led': Color(0xFFECFEFF),
    'cutout': Color(0xFFFFF7ED),
    'placard': Color(0xFFF0FDFA),
    'selfie': Color(0xFFFDF2F8),
    'full': Color(0xFFF0F9FF),
  };

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        padding: EdgeInsets.all(size * .17),
        decoration: BoxDecoration(color: _bg[kind], borderRadius: BorderRadius.circular(size * .28)),
        child: Image.asset('assets/img/k_${kind == 'auto' ? 'autop' : kind}.png'),
      );
}

const _works = [
  ('flex', 'Flex Bill', 'Banners', Color(0xFF1D4ED8)),
  ('offset', 'Offset Bill', 'Cards, books', Color(0xFF7C3AED)),
  ('mic', 'Mic Bill', 'Announcement', Color(0xFFDC2626)),
  ('auto', autoName, 'Flex on auto', Color(0xFF16A34A)),
  ('led', 'LED Work', 'Boards, letters', Color(0xFF0891B2)),
  ('cutout', 'Cutout Work', 'Wood, iron', Color(0xFFEA580C)),
  ('placard', 'Placards', 'Hand boards', Color(0xFF0D9488)),
  ('selfie', 'Selfie Booth', 'Photo frame', Color(0xFFDB2777)),
  ('full', 'Full Bill', 'All in one', Color(0xFF0EA5E9)),
];

/// "Flex Bill", "LED Work": what a saved bill is called.
String billTitle(Bill b) => _works.firstWhere((w) => w.$1 == b.oneKind).$2;

/// The first page of a new bill: which work is it? With the amount of the last one that was made.
class NewBillPage extends StatelessWidget {
  const NewBillPage({super.key});

  static double _last(String kind) {
    final l = Store.i.bills.where((b) => kind == 'full' ? b.used.length > 1 : b.sumOf(kind) > 0).toList();
    if (l.isEmpty) return 0;
    final b = l.reduce((a, b) => b.created > a.created ? b : a);
    return kind == 'full' ? b.t.grand : b.sumOf(kind);
  }

  @override
  Widget build(BuildContext context) {
    void open(String k) => Navigator.pushReplacement(
        context,
        MaterialPageRoute(
            builder: (_) => k == 'full' && JoinPage.customers().isNotEmpty
                ? const JoinPage() // bills that were made separately can be put together
                : EditorPage(bill: Store.i.newBill(), isNew: true, kind: k)));
    Widget one(String k, String t, String sub, Color c) {
      final v = _last(k);
      return Expanded(
        child: Material(
          color: Colors.white,
          elevation: 1.5,
          shadowColor: const Color(0x330B2A6B),
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(19), side: BorderSide(color: c.withValues(alpha: .28), width: 1.4)),
          child: InkWell(
            borderRadius: BorderRadius.circular(19),
            onTap: () => open(k),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(5, 13, 5, 7),
              child: Column(children: [
                KindIcon(k, size: 64),
                const SizedBox(height: 9),
                FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(t, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: C.nv))),
                const SizedBox(height: 1),
                FittedBox(
                    fit: BoxFit.scaleDown, child: Text(sub, style: const TextStyle(fontSize: 12, color: Color(0xFF334155)))),
                SizedBox(
                  height: 24,
                  child: v <= 0
                      ? null
                      : FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(inrC(v),
                              style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: Color(0xFF15803D)))),
                ),
              ]),
            ),
          ),
        ),
      );
    }

    const all = _works;
    return BluePage(
      title: 'New bill',
      high: 116,
      over: 22,
      children: [
        Panel(
          pad: const EdgeInsets.fromLTRB(12, 20, 12, 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Padding(
                padding: EdgeInsets.only(left: 4, bottom: 15),
                child: Text('Which bill?', style: TextStyle(fontSize: 21, fontWeight: FontWeight.w700, color: C.nv))),
            for (var r = 0; r < all.length; r += 3)
              Padding(
                padding: EdgeInsets.only(top: r == 0 ? 0 : 10),
                child: Row(children: [
                  for (final (i, (k, t, sub, c)) in all.skip(r).take(3).indexed) ...[
                    if (i > 0) const SizedBox(width: 9),
                    one(k, t, sub, c),
                  ],
                ]),
              ),
          ]),
        ),
      ],
    );
  }
}

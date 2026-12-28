import 'package:flutter/material.dart';

import 'data.dart';
import 'editor.dart';
import 'join.dart';
import 'printing.dart';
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
  ('flex', 'Flex Bill', 'Banners'),
  ('offset', 'Offset Bill', 'Cards, books'),
  ('mic', 'Mic Bill', 'Announcement'),
  ('auto', autoName, 'Flex on auto'),
  ('led', 'LED Work', 'Boards, letters'),
  ('cutout', 'Cutout Work', 'Wood, iron'),
  ('placard', 'Placards', 'Hand boards'),
  ('selfie', 'Selfie Booth', 'Photo frame'),
  ('full', 'Full Bill', 'All in one'),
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
    Widget money(double v, {double size = 16.5, Color c = const Color(0xFF15803D)}) => FittedBox(
        fit: BoxFit.scaleDown, child: Text(inrC(v), style: TextStyle(fontSize: size, height: 1.2, fontWeight: FontWeight.w700, color: c)));
    Widget one(String k, String t, String sub) {
      final v = _last(k);
      return Expanded(
        child: Container(
          decoration: softBox(22), // no line around it, a light shadow under it
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(22),
              onTap: () => open(k),
              child: SizedBox(
                height: 178,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    KindIcon(k, size: 74),
                    const SizedBox(height: 11),
                    FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(t, style: const TextStyle(fontSize: 17, height: 1.2, fontWeight: FontWeight.w600, color: C.nv))),
                    const SizedBox(height: 2),
                    FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(sub, style: const TextStyle(fontSize: 13.5, height: 1.25, color: Color(0xFF334155)))),
                    if (v > 0) ...[const SizedBox(height: 3), money(v)],
                  ]),
                ),
              ),
            ),
          ),
        ),
      );
    }

    final works = _works.where((w) => w.$1 != 'full').toList(), all = _last('full');
    return Scaffold(
      backgroundColor: const Color(0xFFF6F8FD),
      appBar: blueBar('New bill'),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 18, 16, 10), children: [
        const Padding(
            padding: EdgeInsets.only(left: 3, bottom: 14),
            child: Text('Which bill?', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: C.nv))),
        for (var r = 0; r < works.length; r += 2)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Row(children: [
              one(works[r].$1, works[r].$2, works[r].$3),
              const SizedBox(width: 14),
              one(works[r + 1].$1, works[r + 1].$2, works[r + 1].$3),
            ]),
          ),
      ]),
      // always in sight, however small the phone is
      bottomNavigationBar: Builder(
        builder: (c) => Padding(
          padding: EdgeInsets.fromLTRB(16, 6, 16, 14 + MediaQuery.paddingOf(c).bottom),
          child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: const LinearGradient(colors: [Color(0xFF061539), Color(0xFF0B2A6B), Color(0xFF1A44B4)], stops: [0, .55, 1]),
            boxShadow: const [BoxShadow(color: Color(0x590B2A6B), blurRadius: 18, offset: Offset(0, 8))],
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(22),
              onTap: () => open('full'),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(17, 18, 18, 18),
                child: Row(children: [
                  const KindIcon('full', size: 64),
                  const SizedBox(width: 15),
                  const Expanded(
                    child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Full Bill', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: Colors.white)),
                      Text('All in one', style: TextStyle(fontSize: 14, color: Color(0xFFDCE6FF))),
                    ]),
                  ),
                  if (all > 0) Flexible(child: money(all, size: 21, c: Colors.white)),
                ]),
              ),
            ),
          ),
        ),
        ),
      ),
    );
  }
}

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
        padding: EdgeInsets.all(size * (kind == 'flex' ? .11 : .17)), // the flex machine is a wide picture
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
    Widget money(double v, double size, FontWeight w) => FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(inrC(v), style: TextStyle(fontSize: size, height: 1.2, fontWeight: w, color: const Color(0xFF065F2C))));
    Widget next(double size, Color bg, Color c) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
        child: Icon(Icons.chevron_right_rounded, size: size * .72, color: c));
    Widget words(String t, String sub, double size, double small) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(t, style: TextStyle(fontSize: size, height: 1.2, letterSpacing: .1, fontWeight: FontWeight.w600, color: C.nv))),
            const SizedBox(height: 2),
            FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(sub,
                    style: TextStyle(
                        fontSize: small, height: 1.25, letterSpacing: .15, fontWeight: FontWeight.w400, color: const Color(0xFF1F2937)))),
          ],
        );
    // A white box without a line around it, on a soft light shadow.
    Widget box(String k, double r, EdgeInsets pad, Color shade, Widget child) => Container(
          decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(r),
              boxShadow: [BoxShadow(color: shade, blurRadius: 20, offset: const Offset(0, 3))]),
          child: Material(
            color: Colors.transparent,
            child: InkWell(borderRadius: BorderRadius.circular(r), onTap: () => open(k), child: Padding(padding: pad, child: child)),
          ),
        );
    Widget one((String, String, String) w) {
      final v = _last(w.$1);
      return Expanded(
        child: SizedBox(
          height: 130,
          child: box(
            w.$1,
            20,
            const EdgeInsets.fromLTRB(14, 14, 14, 0),
            const Color(0x1C0B2A6B),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                KindIcon(w.$1, size: 52),
                const SizedBox(width: 8),
                Expanded(
                  child: Align(
                    alignment: Alignment.topRight,
                    child: v > 0
                        ? Padding(padding: const EdgeInsets.only(top: 3), child: money(v, 13.5, FontWeight.w500))
                        : next(22, const Color(0xFFF5F8FE), const Color(0xFFA9B8D3)),
                  ),
                ),
              ]),
              const SizedBox(height: 10),
              words(w.$2, w.$3, 16.5, 12.5),
            ]),
          ),
        ),
      );
    }

    final works = _works.where((w) => w.$1 != 'full').toList(), all = _last('full');
    return Scaffold(
      backgroundColor: const Color(0xFFF6F8FD),
      appBar: blueBar('New bill'),
      body: ListView(
        padding: EdgeInsets.only(bottom: 16 + MediaQuery.paddingOf(context).bottom),
        physics: const ClampingScrollPhysics(),
        children: [
          // The blue of the bar goes on behind the upper part of the Full Bill box.
          Stack(children: [
            Container(height: 60, color: barBlue.last),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
              child: box(
                'full',
                24,
                const EdgeInsets.all(15),
                const Color(0x1F0B2A6B),
                Row(children: [
                  const KindIcon('full', size: 52),
                  const SizedBox(width: 14),
                  Expanded(child: words('Full Bill', 'All in one', 19.5, 13)),
                  if (all > 0) ...[const SizedBox(width: 8), money(all, 18, FontWeight.w600)],
                  const SizedBox(width: 13),
                  next(28, const Color(0xFFEAF0FF), const Color(0xFF5B7BC0)),
                ]),
              ),
            ),
          ]),
          const Padding(
              padding: EdgeInsets.fromLTRB(18, 20, 16, 12),
              child: Text('Bill category',
                  style: TextStyle(fontSize: 17, letterSpacing: .2, fontWeight: FontWeight.w700, color: Color(0xFF111827)))),
          for (var r = 0; r < works.length; r += 2)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 11),
              child: Row(children: [one(works[r]), const SizedBox(width: 11), one(works[r + 1])]),
            ),
        ],
      ),
    );
  }
}

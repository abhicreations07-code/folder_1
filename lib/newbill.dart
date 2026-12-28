import 'package:flutter/material.dart';

import 'data.dart';
import 'editor.dart';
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
        context, MaterialPageRoute(builder: (_) => EditorPage(bill: Store.i.newBill(), isNew: true, kind: k)));
    Widget words(String t, String sub, double v, bool wide) => Column(
            crossAxisAlignment: wide ? CrossAxisAlignment.start : CrossAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(t, style: const TextStyle(fontSize: 17.5, fontWeight: FontWeight.w600, color: C.nv))),
              const SizedBox(height: 2),
              Text(sub, maxLines: 1, style: const TextStyle(fontSize: 13.5, color: Color(0xFF334155))),
              SizedBox(
                height: 27,
                child: v <= 0
                    ? null
                    : FittedBox(
                        fit: BoxFit.scaleDown,
                        child:
                            Text(inrC(v), style: const TextStyle(fontSize: 18.5, fontWeight: FontWeight.w700, color: Color(0xFF15803D)))),
              ),
            ]);
    Widget card(String k, Color edge, Widget child) => Material(
          color: Colors.white,
          elevation: 2,
          shadowColor: const Color(0x330B2A6B),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22), side: BorderSide(color: edge, width: 1.5)),
          child: InkWell(borderRadius: BorderRadius.circular(22), onTap: () => open(k), child: child),
        );
    Widget one(String k, String t, String sub, Color edge) => Expanded(
          child: card(
              k,
              edge,
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 17, 8, 12),
                child: Column(children: [KindIcon(k), const SizedBox(height: 12), words(t, sub, _last(k), false)]),
              )),
        );
    return BluePage(
      title: 'New bill',
      high: 116,
      over: 22,
      children: [
        Panel(
          pad: const EdgeInsets.fromLTRB(14, 20, 14, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Padding(
                padding: EdgeInsets.only(left: 4, bottom: 15),
                child: Text('Which bill?', style: TextStyle(fontSize: 21, fontWeight: FontWeight.w700, color: C.nv))),
            Row(children: [
              one('flex', 'Flex Bill', 'Banners and boards', const Color(0xFFCFDCFB)),
              const SizedBox(width: 12),
              one('offset', 'Offset Bill', 'Cards and books', const Color(0xFFE0D5FA)),
            ]),
            const SizedBox(height: 12),
            Row(children: [
              one('mic', 'Mic Bill', 'Announcement', const Color(0xFFF8D2D2)),
              const SizedBox(width: 12),
              one('auto', autoName, 'Flex on the auto', const Color(0xFFC8ECD5)),
            ]),
            const SizedBox(height: 12),
            card(
                'full',
                const Color(0xFFB9E4F8),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 10, 14),
                  child: Row(children: [
                    const KindIcon('full', size: 76),
                    const SizedBox(width: 17),
                    Expanded(child: words('Full Bill', 'All in one bill', _last('full'), true)),
                    const Icon(Icons.chevron_right_rounded, size: 30, color: C.nv),
                  ]),
                )),
          ]),
        ),
      ],
    );
  }
}

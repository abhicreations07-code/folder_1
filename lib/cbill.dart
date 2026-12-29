import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'biz.dart';
import 'data.dart';
import 'editor.dart';
import 'ui.dart';

/// C Bill Work: the shop's works for Kavali Municipality, kept apart from the ordinary bills.
class CSec {
  final String key, name, short, sub;
  final IconData icon;
  final Color a, b; // the colours of its sign, from light to deep
  /// Its flat colour picture.
  Widget pic([double? size]) =>
      Image(image: AssetImage('assets/img/cb_$key.png'), width: size, height: size, fit: BoxFit.contain, filterQuality: FilterQuality.medium);
  const CSec(this.key, this.name, this.short, this.sub, this.icon, this.a, this.b);
}

const cSecs = [
  CSec('town', 'Town Planning', 'Town', 'Plans, layouts', Icons.map_outlined, Color(0xFF3B82F6), Color(0xFF1E3FAE)),
  CSec('revenue', 'Revenue', 'Revenue', 'Tax, receipts', Icons.account_balance_outlined, Color(0xFFF59E0B), Color(0xFFB45309)),
  CSec('sanitary', 'Sanitary', 'Sanitary', 'Cleaning works', Icons.cleaning_services_outlined, Color(0xFF22B455), Color(0xFF0B7A3B)),
  CSec('admin', 'Administration', 'Admin', 'Office works', Icons.badge_outlined, Color(0xFF8B5CF6), Color(0xFF5B21B6)),
  CSec('engg', 'Engineering', 'Engg', 'Roads, buildings', Icons.engineering_outlined, Color(0xFFEF4444), Color(0xFFA11616)),
  CSec('mbook', 'M Book', 'M Book', 'Measurements', Icons.menu_book_outlined, Color(0xFF14B8A6), Color(0xFF0F6B63)),
];

const cStates = ['Pending', 'Bill given', 'Money received'];

List<Map<String, dynamic>> cWorks([String? sec]) => [for (final e in bz.of('cbill')) if (sec == null || e['sec'] == sec) e];
double _amt(Iterable<Map> l) => l.fold(0.0, (s, e) => s + numOf('${e['amt'] ?? ''}'));

const _town = 'కావలి మునిసిపాలిటీ';

/// The large white box on the home page, as big as four of the small ones: the emblem,
/// the name, a line, and the money of these works.
class CBillHome extends StatelessWidget {
  const CBillHome({super.key});

  @override
  Widget build(BuildContext context) => Container(
        decoration: homeBox, // the same as the six boxes beside it
        clipBehavior: Clip.antiAlias,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CBillPage())),
            child: Stack(fit: StackFit.expand, children: [
              // the emblem once more, large and very light, in the corner
              const Positioned(
                  right: -46,
                  bottom: -40,
                  width: 170,
                  height: 170,
                  child: Opacity(opacity: .07, child: Image(image: AssetImage('assets/img/kmc.png'), fit: BoxFit.contain))),
              Positioned(
                right: 15,
                top: 17,
                // white on white: only a soft shadow and a fine blue arrow
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white, boxShadow: [
                    BoxShadow(color: Color(0x2E2F6BD8), blurRadius: 12, offset: Offset(0, 4)),
                    BoxShadow(color: Color(0x140B2A6B), blurRadius: 2, offset: Offset(0, 1)),
                  ]),
                  child: const Icon(Icons.chevron_right_rounded, size: 23, color: Color(0xFF3E7BE6)),
                ),
              ),
              Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 14, 21),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const SizedBox(
                    width: 72,
                    height: 72,
                    child: Image(image: AssetImage('assets/img/kmc.png'), fit: BoxFit.contain, filterQuality: FilterQuality.medium)),
                const SizedBox(height: 7),
                const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text('C BILL-Work', style: TextStyle(fontSize: 18.5, height: 1.25, fontWeight: FontWeight.w700, letterSpacing: -.3, color: Color(0xFFC40000)))),
                const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(_town, style: TextStyle(fontSize: 10.6, height: 1.35, fontWeight: FontWeight.w600, color: Color(0xFF085C30)))),
                const Spacer(),
                // a line that fades away towards its end
                Container(
                  height: 1.2,
                  decoration: const BoxDecoration(
                      gradient: LinearGradient(colors: [Color(0xFFB9C7DF), Color(0xFFB9C7DF), Color(0x00B9C7DF)], stops: [0, .45, 1])),
                ),
                const Spacer(),
                ListenableBuilder(
                  listenable: bz,
                  builder: (_, __) {
                    final l = cWorks(), all = _amt(l), got = _amt(l.where((e) => e['st'] == cStates[2]));
                    return Column(children: [
                      // the whole amount alone, without a word, larger and bold
                      Align(
                        alignment: Alignment.centerLeft,
                        child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(inrC(all), style: const TextStyle(fontSize: 20, height: 1.25, fontWeight: FontWeight.w800, letterSpacing: -.2, color: C.ink))),
                      ),
                      const SizedBox(height: 5),
                      // the same small lines as on the box at the top of the page
                      for (final (c, words) in [
                        (const Color(0xFF116631), 'Received: ${inrC(got)}'),
                        (const Color(0xFFC81E1E), 'Due: ${inrC(all - got)}'),
                      ])
                        Padding(
                          padding: EdgeInsets.zero,
                          child: Row(children: [
                            Container(width: 7, height: 7, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
                            const SizedBox(width: 7),
                            Expanded(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(words, style: TextStyle(fontSize: 11.8, height: 1.35, fontWeight: FontWeight.w500, color: c)),
                              ),
                            ),
                          ]),
                        ),
                    ]);
                  },
                ),
              ]),
            ),
            ]),
          ),
        ),
      );
}

const _light = SystemUiOverlayStyle(statusBarColor: Colors.transparent, statusBarIconBrightness: Brightness.light, statusBarBrightness: Brightness.dark);
/// Total, received and due, with the ring beside them, as on the home page.
Widget _money(List<Map<String, dynamic>> l) {
    final all = _amt(l), got = _amt(l.where((e) => e['st'] == cStates[2]));
    final pc = all > 0 ? (got / all).clamp(0.0, 1.0) : 0.0;
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [BoxShadow(color: Color(0x170B2A6B), blurRadius: 10, offset: Offset(0, 3))],
      ),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Total Billed', style: TextStyle(fontSize: 13, height: 1.3, fontWeight: FontWeight.w500, color: Color(0xFF475569))),
            const SizedBox(height: 2),
            FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(inrC(all), style: const TextStyle(fontSize: 21, height: 1.25, fontWeight: FontWeight.w700, color: C.ink))),
            Container(
              height: 1,
              width: 150,
              margin: const EdgeInsets.symmetric(vertical: 9),
              decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFFC3D0E6), Color(0x00C3D0E6)])),
            ),
            for (final (c, words) in [
              (const Color(0xFF116631), 'Received: ${inrC(got)}'),
              (const Color(0xFFC81E1E), 'Due: ${inrC(all - got)}'),
            ])
              Row(children: [
                Container(width: 7, height: 7, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
                const SizedBox(width: 7),
                Flexible(
                  child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(words, style: TextStyle(fontSize: 12.5, height: 1.4, fontWeight: FontWeight.w500, color: c))),
                ),
              ]),
          ]),
        ),
        const SizedBox(width: 12),
        SizedBox(
          width: 104,
          height: 104,
          child: Stack(fit: StackFit.expand, children: [
            CircularProgressIndicator(
              value: pc,
              strokeWidth: 9,
              strokeAlign: BorderSide.strokeAlignInside,
              strokeCap: StrokeCap.round,
              backgroundColor: const Color(0xFFE6ECF7),
              valueColor: const AlwaysStoppedAnimation(Color(0xFF198644)),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text('${(pc * 100).round()}%', style: const TextStyle(fontSize: 24, height: 1.1, fontWeight: FontWeight.w700, color: Color(0xFF116631))),
                  const Text('Received', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500, color: Color(0xFF475569))),
                ]),
              ),
            ),
          ]),
        ),
      ]),
    );
  }

/// The blue bar with the name, and the white money box half over it.
Widget _head(BuildContext context, List<Map<String, dynamic>> l) => Stack(children: [
      Container(height: 54, color: const Color(0xFF0F2A78)),
      Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 0), child: _money(l)),
    ]);

AppBar _bar(String t, {bool sign = false}) => AppBar(
      backgroundColor: const Color(0xFF0F2A78),
      foregroundColor: Colors.white,
      flexibleSpace: const UnderBar(),
      toolbarHeight: 60,
      titleSpacing: 0,
      elevation: 0,
      scrolledUnderElevation: 0,
      title: !sign
          ? Text(t, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: Colors.white))
          : Row(children: [
              Container(
                  width: 44,
                  height: 44,
                  padding: const EdgeInsets.all(2.5),
                  decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                  child: const Image(image: AssetImage('assets/img/kmc.png'), fit: BoxFit.contain, filterQuality: FilterQuality.medium)),
              const SizedBox(width: 11),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(t, style: const TextStyle(fontSize: 19, height: 1.2, fontWeight: FontWeight.w700, color: Colors.white)),
                  const Text(_town, style: TextStyle(fontSize: 12.5, height: 1.4, fontWeight: FontWeight.w500, color: Colors.white)),
                ]),
              ),
            ]),
    );

Widget _title(String t, [Widget? end]) => Padding(
      padding: EdgeInsets.fromLTRB(18, 24, 16, 12),
      child: Row(children: [
        Expanded(child: Text(t, style: const TextStyle(fontSize: 19, height: 1.2, fontWeight: FontWeight.w600, letterSpacing: -.3, color: C.ink))),
        if (end != null) end,
      ]),
    );

/// Above the six boxes: what is typed here once fills all the papers.
class _NewBill extends StatelessWidget {
  const _NewBill();
  @override
  Widget build(BuildContext context) => Container(
        height: 86,
        margin: const EdgeInsets.fromLTRB(16, 14, 16, 0),
        decoration: homeBox,
        clipBehavior: Clip.antiAlias,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const EstimatePage())),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 14, 0),
              child: Row(children: [
                Container(
                    width: 56,
                    height: 56,
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(color: const Color(0xFFD9E7FD), borderRadius: BorderRadius.circular(13)),
                    child: const Image(image: AssetImage('assets/img/cb_new.png'), fit: BoxFit.contain, filterQuality: FilterQuality.medium)),
                const SizedBox(width: 15),
                Expanded(
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('New Bill', style: TextStyle(fontSize: 18, height: 1.2, fontWeight: FontWeight.w700, letterSpacing: -.4, color: C.ink)),
                    const SizedBox(height: 2),
                    const FittedBox(
                        fit: BoxFit.scaleDown, child: Text('Enter once, all bills are ready', style: TextStyle(fontSize: 13, height: 1.35, color: C.ink))),
                  ]),
                ),
                const SizedBox(width: 6),
                Container(
                    width: 38,
                    height: 38,
                    decoration: const BoxDecoration(color: Color(0xFF163A9E), shape: BoxShape.circle),
                    child: const Icon(Icons.add_rounded, size: 24, color: Colors.white)),
              ]),
            ),
          ),
        ),
      );
}

/// The six sections.
class CBillPage extends StatefulWidget {
  const CBillPage({super.key});
  @override
  State<CBillPage> createState() => _CBillPageState();
}

class _CBillPageState extends State<CBillPage> {
  @override
  void initState() {
    super.initState();
    bz.load();
  }

  Widget _card(CSec s) {
    final l = cWorks(s.key);
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(color: Color(0x1A0B2A6B), blurRadius: 12, offset: Offset(0, 3)),
          BoxShadow(color: Color(0x0D0B2A6B), blurRadius: 3, offset: Offset(0, 1)),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CWorksPage(s))),
          child: Stack(fit: StackFit.expand, children: [
            // a soft light of its own colour comes in from the corner
            Positioned(
              right: -46,
              top: -46,
              width: 132,
              height: 132,
              child: DecoratedBox(decoration: BoxDecoration(shape: BoxShape.circle, color: s.a.withAlpha(26))),
            ),
            Positioned(
                right: 13,
                top: 14,
                child: Text(l.length == 1 ? '1 bill' : '${l.length} bills', style: TextStyle(fontSize: 12.5, height: 1.2, fontWeight: FontWeight.w600, color: s.b))),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 13),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  width: 54,
                  height: 54,
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(color: Color.alphaBlend(s.a.withAlpha(52), Colors.white), borderRadius: BorderRadius.circular(12)),
                  child: s.pic(),
                ),
                const Spacer(),
                FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(s.name, style: const TextStyle(fontSize: 14.8, height: 1.25, fontWeight: FontWeight.w600, letterSpacing: -.2, color: C.ink))),
                Text(s.sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11.5, height: 1.3, color: C.ink)),
                // a fine line over the amount, thinner towards its end
                Container(
                  height: 1,
                  margin: const EdgeInsets.symmetric(vertical: 7),
                  decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFFB9C7DF), Color(0xFFB9C7DF), Color(0x00B9C7DF)], stops: [0, .5, 1])),
                ),
                FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(inrC(_amt(l)), style: TextStyle(fontSize: 19, height: 1.2, fontWeight: FontWeight.w700, color: s.b))),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: _light,
        child: Scaffold(
          backgroundColor: const Color(0xFFFDFEFF),
          appBar: _bar('C BILL-Work', sign: true),
          body: ListenableBuilder(
            listenable: bz,
            builder: (_, __) => LayoutBuilder(builder: (context, box) {
              final down = MediaQuery.viewPaddingOf(context).bottom;
              // everything stands on one screen: the six boxes share the height that is left
              const gap = 10.0, moneyH = 146.0;
              final head = 8 + moneyH + 86 + 63 + 14;
              final h = ((box.maxHeight - head - down - 16 - gap * 2) / 3).clamp(158.0, 174.0);
              return ListView(padding: EdgeInsets.only(bottom: down + 16), children: [
                _head(context, cWorks()),
                const _NewBill(),
                _title('Categories'),
                for (var i = 0; i < cSecs.length; i += 2)
                  Padding(
                    padding: EdgeInsets.fromLTRB(16, 0, 16, i < 4 ? gap : 0),
                    child: SizedBox(
                      height: h,
                      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Expanded(child: _card(cSecs[i])),
                        const SizedBox(width: gap),
                        Expanded(child: _card(cSecs[i + 1])),
                      ]),
                    ),
                  ),
              ]);
            }),
          ),
        ),
      );
}

/// The works of one section.
class CWorksPage extends StatelessWidget {
  final CSec s;
  const CWorksPage(this.s, {super.key});

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: _light,
        child: Scaffold(
          backgroundColor: const Color(0xFFFDFEFF),
          appBar: _bar(s.name),
          body: ListenableBuilder(
            listenable: bz,
            builder: (_, __) {
              final l = cWorks(s.key);
              return ListView(padding: const EdgeInsets.only(bottom: 110), children: [
                _head(context, l),
                _title('Bill History'),
                if (l.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 36),
                    child: Column(children: [
                      s.pic(84),
                      const SizedBox(height: 14),
                      const Text('No bills yet', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: C.ink)),
                      const SizedBox(height: 4),
                      const Text('Tap New Bill to begin', style: TextStyle(fontSize: 14, color: C.ink)),
                    ]),
                  )
                else
                  for (final e in l) Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: _WorkRow(e, s)),
              ]);
            },
          ),
          floatingActionButton: FloatingActionButton.extended(
            backgroundColor: const Color(0xFF163A9E),
            foregroundColor: Colors.white,
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => EstimatePage(sec: s.key))),
            icon: const Icon(Icons.add_rounded),
            label: const Text('New Bill', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600)),
          ),
        ),
      );
}

class _WorkRow extends StatelessWidget {
  final Map<String, dynamic> e;
  final CSec s;
  const _WorkRow(this.e, this.s);

  void _view(BuildContext c, [int paper = 0]) => Navigator.push(c, MaterialPageRoute(builder: (_) => EstimateView(e, paper: paper)));

  Widget _btn(IconData ic, String l, Color c, bool full, VoidCallback f) => Expanded(
        child: SizedBox(
          height: 42,
          child: TextButton.icon(
            style: TextButton.styleFrom(
                backgroundColor: full ? c : Colors.white,
                foregroundColor: full ? Colors.white : c,
                side: BorderSide(color: full ? c : const Color(0xFFCBD5E6)),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
            onPressed: f,
            icon: Icon(ic, size: 18),
            label: Text(l, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
          ),
        ),
      );
  @override
  Widget build(BuildContext context) {
    final st = '${e['st'] ?? cStates[0]}', d = '${e['d'] ?? ''}';
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      // a clear fine line all round the added bill
      decoration: cardDeco(18).copyWith(border: Border.all(color: const Color(0xFFB9C8E2), width: 1.1)),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _view(context),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(15, 13, 15, 13),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final (k, v, c, big) in [
                ('Work Name', '${e['name']}', C.ink, true),
                ('Bill Amount', inrC(numOf('${e['amt'] ?? ''}')), const Color(0xFF0F2A78), true),
                if (d.isNotEmpty) ('Date', longDate(d), C.ink, false),
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    SizedBox(width: 84, child: Text(k, style: const TextStyle(fontSize: 13.5, height: 1.4, color: C.ink))),
                    const SizedBox(width: 14, child: Text(':', style: TextStyle(fontSize: 13.5, height: 1.4, color: C.ink))),
                    Expanded(child: Text(v, style: TextStyle(fontSize: big ? 15 : 14, height: 1.3, fontWeight: big ? FontWeight.w700 : FontWeight.w500, color: c))),
                  ]),
                ),
              for (final (k, chip) in [
                ('Work Status', e['ws'] == 'Completed' ? Chip2.paid('Completed') : Chip2.pend('Pending')),
                ('Bill Status', st == cStates[2] ? Chip2.paid(st) : st == cStates[1] ? Chip2.prom(st) : Chip2.pend(st)),
              ])
                Row(children: [
                  SizedBox(width: 84, child: Text(k, style: const TextStyle(fontSize: 13.5, height: 1.4, color: C.ink))),
                  const SizedBox(width: 14, child: Text(':', style: TextStyle(fontSize: 13.5, height: 1.4, color: C.ink))),
                  chip,
                ]),
              const SizedBox(height: 12),
              // the three papers of this work, each opened with one touch
              Row(children: [
                for (final (i, x) in ['Estimate', 'C Bill', 'Telugu'].indexed) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(
                    child: SizedBox(
                      height: 42,
                      child: TextButton(
                        style: TextButton.styleFrom(
                            backgroundColor: const Color(0xFF163A9E), foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 4), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                        onPressed: () => _view(context, i),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(children: [
                            const Icon(Icons.picture_as_pdf_outlined, size: 16),
                            const SizedBox(width: 5),
                            Text(x, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                          ]),
                        ),
                      ),
                    ),
                  ),
                ],
              ]),
              const SizedBox(height: 8),
              Row(children: [
                _btn(Icons.edit_outlined, 'Edit', const Color(0xFF163A9E), false,
                    () => Navigator.push(context, MaterialPageRoute(builder: (_) => EstimatePage(old: e, sec: s.key)))),
              ]),
            ]),
          ),
        ),
      ),
    );
  }
}

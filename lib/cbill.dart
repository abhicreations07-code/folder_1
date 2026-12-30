import 'cpdf.dart' show plain;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'biz.dart';
import 'data.dart';
import 'editor.dart';
import 'printing.dart' show Segments;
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

/// What has come in for one bill, as {'d': day, 'a': amount}: the first is the advance.
List<Map<String, dynamic>> cPays(Map e) => [for (final x in (e['pays'] as List? ?? const [])) if (x is Map) Map<String, dynamic>.from(x)];

/// What was cut from the bill (income tax): it does not come in, and is not due.
double cCut(Map e) => cPays(e).where((x) => x['k'] == 'cut').fold(0.0, (s, x) => s + numOf('${x['a'] ?? ''}'));

/// All of it when the bill is marked as received, otherwise what was paid so far.
double cGot(Map e) {
  final all = numOf('${e['amt'] ?? ''}') - cCut(e), p = cPays(e).where((x) => x['k'] != 'cut').fold(0.0, (s, x) => s + numOf('${x['a'] ?? ''}'));
  return e['st'] == cStates[2] || p > all ? all : p;
}

/// What is still to come.
double cDue(Map e) {
  final d = numOf('${e['amt'] ?? ''}') - cCut(e) - cGot(e);
  return d < .5 ? 0 : d;
}

double _due(Iterable<Map> l) => l.fold(0.0, (s, e) => s + cDue(e));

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
              padding: const EdgeInsets.fromLTRB(16, 14, 14, 29),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const SizedBox(
                    width: 86,
                    height: 86,
                    child: Image(image: AssetImage('assets/img/kmc.png'), fit: BoxFit.contain, filterQuality: FilterQuality.medium)),
                const SizedBox(height: 7),
                const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text('C BILL-Work', style: TextStyle(fontSize: 18.5, height: 1.25, fontWeight: FontWeight.w700, letterSpacing: -.3, color: Color(0xFFC40000)))),
                const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(_town, style: TextStyle(fontSize: 10.6, height: 1.35, fontWeight: FontWeight.w600, color: Color(0xFF085C30)))),
                const Spacer(flex: 3),
                // in place of a line: three small marks in the colours of the emblem
                Row(children: [
                  for (final (w, c) in [(26.0, const Color(0xFF0B8F47)), (13.0, const Color(0xFFF7C531)), (7.0, const Color(0xFFC81E1E))])
                    Container(width: w, height: 4.5, margin: const EdgeInsets.only(right: 4), decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(3))),
                ]),
                const Spacer(flex: 2),
                ListenableBuilder(
                  listenable: bz,
                  builder: (_, __) {
                    final l = cWorks(), all = _amt(l), got = l.fold(0.0, (s, e) => s + cGot(e));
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
                        (const Color(0xFFC81E1E), 'Due: ${inrC(_due(l))}'),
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
    final all = _amt(l), got = l.fold(0.0, (s, e) => s + cGot(e));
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
              (const Color(0xFFC81E1E), 'Due: ${inrC(_due(l))}'),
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
      Container(height: 66, color: const Color(0xFF0F2A78)),
      Padding(padding: const EdgeInsets.fromLTRB(16, 20, 16, 0), child: _money(l)),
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

/// Above the six boxes: what is typed here once fills all the papers. Deep green with yellow, and
/// the three papers themselves: they open like a fan when the page comes, then move very lightly.
class _NewBill extends StatefulWidget {
  const _NewBill();
  @override
  State<_NewBill> createState() => _NewBillState();
}

class _NewBillState extends State<_NewBill> with TickerProviderStateMixin {
  late final _open = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
  late final _float = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));
  static const _yellow = Color(0xFFF9C82E), _deep = Color(0xFF033B20);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // still, when the phone is set to have no animations
    if (MediaQuery.disableAnimationsOf(context)) {
      _open.value = 1;
      _float.stop();
    } else {
      _open.forward();
      if (!_float.isAnimating) _float.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _open.dispose();
    _float.dispose();
    super.dispose();
  }

  /// One paper: from the right edge, from the top, its slope in degrees; [n] is its turn.
  Widget _paper(String k, double right, double top, double slope, int n) => AnimatedBuilder(
        animation: Listenable.merge([_open, _float]),
        builder: (_, child) {
          final o = Curves.easeOutBack.transform(Interval(n * .14, 1 - (2 - n) * .1).transform(_open.value)), f = Curves.easeInOut.transform(_float.value);
          return Positioned(
            right: 42 + (right - 42) * o,
            top: top + 46 * (1 - o) - (n.isEven ? 2.4 : 1.2) * f,
            child: Transform.rotate(angle: (slope * o + (n.isEven ? .8 : -.8) * f) * 3.14159 / 180, child: child),
          );
        },
        child: Container(
          width: 60,
          height: 78,
          decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(4), boxShadow: const [BoxShadow(color: Color(0x47000000), blurRadius: 9, offset: Offset(0, 3))]),
          child: Image(image: AssetImage('assets/img/nb_$k.png'), fit: BoxFit.fill, filterQuality: FilterQuality.medium),
        ),
      );

  @override
  Widget build(BuildContext context) => Container(
        height: 92,
        margin: const EdgeInsets.fromLTRB(16, 14, 16, 0),
        decoration: BoxDecoration(
          gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [_deep, Color(0xFF065A31), Color(0xFF0A7A42)]),
          borderRadius: BorderRadius.circular(20),
          boxShadow: const [BoxShadow(color: Color(0x40033B20), blurRadius: 16, offset: Offset(0, 6))],
        ),
        clipBehavior: Clip.antiAlias,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const EstimatePage())),
            child: Stack(fit: StackFit.expand, children: [
              const CustomPaint(painter: _Curve()),
              RepaintBoundary(
                child: Stack(children: [
                  _paper('te', 12, 25, 10, 0),
                  _paper('cb', 43, 20, 1, 1),
                  _paper('est', 76, 18, -9, 2),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.only(left: 15, right: 152),
                child: Row(children: [
                  Container(
                      width: 44,
                      height: 44,
                      decoration: const BoxDecoration(color: Color(0xFFC4F0D2), shape: BoxShape.circle, boxShadow: [BoxShadow(color: Color(0x47000000), blurRadius: 8, offset: Offset(0, 3))]),
                      child: const Icon(Icons.add_rounded, size: 29, color: _deep)),
                  const SizedBox(width: 13),
                  const Expanded(
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                      FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text('New C Bill', style: TextStyle(fontSize: 20, height: 1.2, fontWeight: FontWeight.w700, letterSpacing: -.3, color: Colors.white))),
                      SizedBox(height: 6),
                      // the words to press, in a yellow box of their own
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: DecoratedBox(
                          decoration: BoxDecoration(color: _yellow, borderRadius: BorderRadius.all(Radius.circular(9))),
                          child: Padding(
                            padding: EdgeInsets.fromLTRB(11, 5, 8, 5),
                            child: Row(children: [
                              Text('Create C Bill', style: TextStyle(fontSize: 13.5, height: 1.25, fontWeight: FontWeight.w700, color: _deep)),
                              SizedBox(width: 3),
                              Icon(Icons.arrow_forward_rounded, size: 16, color: _deep),
                            ]),
                          ),
                        ),
                      ),
                    ]),
                  ),
                ]),
              ),
            ]),
          ),
        ),
      );
}

/// The yellow that comes in behind the papers, with a lighter green before it.
class _Curve extends CustomPainter {
  const _Curve();
  @override
  void paint(Canvas c, Size z) {
    final w = z.width, h = z.height;
    Path at(double x) => Path()
      ..moveTo(w - x, h)
      ..cubicTo(w - x + 22, h * .66, w - x + 6, h * .36, w - x + 46, 0)
      ..lineTo(w, 0)
      ..lineTo(w, h)
      ..close();
    c.drawPath(at(158), Paint()..color = const Color(0xFF14934F));
    c.drawPath(at(136), Paint()..color = const Color(0xFFF9C82E));
  }

  @override
  bool shouldRepaint(_Curve o) => false;
}

/// The six sections.
class CBillPage extends StatefulWidget {
  const CBillPage({super.key});
  @override
  State<CBillPage> createState() => _CBillPageState();
}

class _CBillPageState extends State<CBillPage> {
  int tab = 0; // Home, Bills, Due, Received
  @override
  void initState() {
    super.initState();
    bz.load();
  }

  Widget _card(CSec s) {
    final l = cWorks(s.key), got = l.fold(0.0, (s, e) => s + cGot(e));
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
            Positioned(
                right: 13,
                top: 14,
                // how many bills, in a small round of the category's own colour
                child: Container(
                    height: 25,
                    constraints: const BoxConstraints(minWidth: 25),
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: s.a.withAlpha(34), borderRadius: BorderRadius.circular(13)),
                    child: Text('${l.length}', style: TextStyle(fontSize: 12.5, height: 1.1, fontWeight: FontWeight.w500, color: s.b)))),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 13),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  width: 46,
                  height: 46,
                  padding: const EdgeInsets.all(5),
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
                    child: Text(inrC(_amt(l)), style: TextStyle(fontSize: 16, height: 1.25, fontWeight: FontWeight.w700, color: s.b))),
                const SizedBox(height: 3),
                for (final (c, w) in [(const Color(0xFF116631), 'Received: ${inrC(got)}'), (const Color(0xFFC81E1E), 'Due: ${inrC(_due(l))}')])
                  FittedBox(fit: BoxFit.scaleDown, child: Text(w, style: TextStyle(fontSize: 11, height: 1.4, fontWeight: FontWeight.w500, color: c))),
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
          floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
          floatingActionButton: const _Plus(),
          bottomNavigationBar: _CNav(tab, (i) => setState(() => tab = i)),
          body: ListenableBuilder(
            listenable: bz,
            builder: (_, __) => tab > 0 ? _CList(tab, key: ValueKey(tab)) : LayoutBuilder(builder: (context, box) {
              final down = MediaQuery.viewPaddingOf(context).bottom;
              // everything stands on one screen: the six boxes share the height that is left
              const gap = 10.0, moneyH = 146.0;
              final head = 20 + moneyH + 92 + 63 + 14;
              final h = ((box.maxHeight - head - down - 16 - gap * 2) / 3).clamp(178.0, 190.0);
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

void _newBill(BuildContext c) => Navigator.push(c, MaterialPageRoute(builder: (_) => const EstimatePage()));

/// The round button of the home page, with a blue line round it.
class _Plus extends StatelessWidget {
  const _Plus();
  @override
  Widget build(BuildContext context) => Transform.translate(
        offset: const Offset(0, 9),
        child: Semantics(
          button: true,
          label: 'Create a new bill',
          child: GestureDetector(
            onTap: () => _newBill(context),
            child: Container(
              width: 60.5,
              height: 60.5,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white, border: Border.all(color: const Color(0xFF2F63FF), width: 1.3)),
              child: Container(
                decoration: const BoxDecoration(
                    shape: BoxShape.circle, gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF2F63FF), C.nv])),
                child: const Icon(Icons.add_rounded, color: Colors.white, size: 30),
              ),
            ),
          ),
        ),
      );
}

/// The bar under the page: all the bills, a new one, what is still to come and what has come in.
class _CNav extends StatelessWidget {
  final int at;
  final ValueChanged<int> go;
  const _CNav(this.at, this.go);

  Widget _one(String l, int i, Widget Function(Color, bool) pic) {
    final sel = at == i, c = sel ? const Color(0xFF163A9E) : const Color(0xFF475569);
    return Expanded(
      child: Semantics(
        button: true,
        selected: sel,
        child: InkResponse(
          onTap: () => go(i),
          radius: 38,
          child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
            SizedBox(height: 28, child: Center(child: pic(c, sel))),
            const SizedBox(height: 3),
            Text(l, maxLines: 1, style: TextStyle(fontSize: 11, height: 1.25, fontWeight: sel ? FontWeight.w700 : FontWeight.w500, color: c)),
            const SizedBox(height: 9),
          ]),
        ),
      ),
    );
  }

  static Widget Function(Color, bool) _img(String k) => (c, sel) => Image.asset('assets/img/$k${sel ? '_b' : ''}.png', gaplessPlayback: true, width: 25, height: 25, color: c, filterQuality: FilterQuality.medium);

  @override
  Widget build(BuildContext context) => Container(
        decoration: const BoxDecoration(
            color: Colors.white,
            boxShadow: [BoxShadow(color: Color(0x1F0B2A6B), blurRadius: 16, offset: Offset(0, -3))]),
        padding: EdgeInsets.only(bottom: MediaQuery.viewPaddingOf(context).bottom),
        child: SizedBox(
          height: 70,
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _one('Home', 0, _img('nav_home')),
            _one('Bills', 1, _img('nav_bill')),
            // under the round button that stands over the bar, as on the home page
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _newBill(context),
                child: const Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                      padding: EdgeInsets.only(bottom: 9), child: Text('New C Bill', style: TextStyle(fontSize: 11, height: 1.25, fontWeight: FontWeight.w500, color: Color(0xFF475569)))),
                ),
              ),
            ),
            _one('Due', 2, _img('nav_wallet')),
            _one('Received', 3, (c, sel) => Icon(sel ? Icons.check_circle_rounded : Icons.task_alt_rounded, size: 25, color: c)),
          ]),
        ),
      );
}

/// The bills of all categories: every one, those with money to come, or those that brought some.
class _CList extends StatelessWidget {
  final int tab;
  const _CList(this.tab, {super.key});

  @override
  Widget build(BuildContext context) {
    final l = [for (final e in cWorks()) if (tab == 1 || (tab == 2 ? cDue(e) > 0 : cGot(e) > 0)) e];
    final (name, sum, color, none) = switch (tab) {
      1 => ('All Bills', l.fold(0.0, (s, e) => s + numOf('${e['amt'] ?? ''}')), const Color(0xFF0F2A78), 'No bills yet'),
      2 => ('Due', l.fold(0.0, (s, e) => s + cDue(e)), const Color(0xFFC81E1E), 'Nothing is due'),
      _ => ('Received', l.fold(0.0, (s, e) => s + cGot(e)), const Color(0xFF116631), 'Nothing received yet'),
    };
    return ListView(padding: const EdgeInsets.fromLTRB(16, 18, 16, 24), children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(2, 0, 2, 14),
        child: Row(children: [
          Text(name, style: const TextStyle(fontSize: 19, height: 1.2, fontWeight: FontWeight.w600, letterSpacing: -.3, color: C.ink)),
          const SizedBox(width: 9),
          Container(
              height: 25,
              constraints: const BoxConstraints(minWidth: 25),
              padding: const EdgeInsets.symmetric(horizontal: 7),
              alignment: Alignment.center,
              decoration: BoxDecoration(color: color.withAlpha(24), borderRadius: BorderRadius.circular(13)),
              child: Text('${l.length}', style: TextStyle(fontSize: 12.5, height: 1.1, fontWeight: FontWeight.w600, color: color))),
          const SizedBox(width: 12),
          Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child: FittedBox(fit: BoxFit.scaleDown, child: Text(inrC(sum), style: TextStyle(fontSize: 20, height: 1.2, fontWeight: FontWeight.w700, color: color))),
            ),
          ),
        ]),
      ),
      if (l.isEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 60),
          child: Column(children: [
            Image.asset('assets/img/nav_${tab == 1 ? 'bill' : 'wallet'}.png', width: 54, height: 54, color: const Color(0xFFB9C8E2)),
            const SizedBox(height: 14),
            Text(none, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: C.ink)),
          ]),
        )
      else
        for (final e in l) _WorkRow(e, cSecs.firstWhere((x) => x.key == e['sec'], orElse: () => cSecs.first), tag: true),
    ]);
  }
}

/// 2026-12 as December 2026.
String cMonth(String k) => k.length < 7 ? 'No date' : '${monFull[(int.tryParse(k.substring(5, 7)) ?? 1).clamp(1, 12) - 1]} ${k.substring(0, 4)}';

/// Bills one after the other under their months, newest month first; one month can be chosen.
class _Months extends StatefulWidget {
  final String title;
  final List<Map<String, dynamic>> l;
  final Widget Function(Map<String, dynamic>, int) row;
  const _Months(this.title, this.l, this.row);
  @override
  State<_Months> createState() => _MonthsState();
}

class _MonthsState extends State<_Months> {
  String pick = ''; // empty: all months

  @override
  Widget build(BuildContext context) {
    String key(Map e) => '${e['d'] ?? ''}'.length < 7 ? '' : '${e['d']}'.substring(0, 7);
    final by = <String, List<Map<String, dynamic>>>{};
    for (final e in [...widget.l]..sort((a, b) => '${b['d'] ?? ''}'.compareTo('${a['d'] ?? ''}'))) {
      (by[key(e)] ??= []).add(e);
    }
    final at = by.containsKey(pick) ? pick : '';
    final show = [for (final k in by.keys) if (at.isEmpty || k == at) k];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _title(
        widget.title,
        PopupMenuButton<String>(
          tooltip: 'Choose the month',
          position: PopupMenuPosition.under,
          color: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          onSelected: (x) => setState(() => pick = x == 'all' ? '' : x),
          itemBuilder: (_) => [
            for (final k in ['all', ...by.keys.where((k) => k.isNotEmpty)])
              PopupMenuItem(
                value: k,
                height: 46,
                child: Row(children: [
                  Expanded(
                    child: Text(k == 'all' ? 'All months' : cMonth(k),
                        style: TextStyle(fontSize: 15, fontWeight: (k == 'all' ? '' : k) == at ? FontWeight.w700 : FontWeight.w500, color: (k == 'all' ? '' : k) == at ? const Color(0xFF163A9E) : C.ink)),
                  ),
                  const SizedBox(width: 18),
                  Text('${k == 'all' ? widget.l.length : by[k]!.length}', style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: Color(0xFF475569))),
                ]),
              ),
          ],
          child: Container(
            height: 38,
            padding: const EdgeInsets.fromLTRB(12, 0, 8, 0),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFB9C8E2), width: 1.1)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.calendar_month_rounded, size: 17, color: Color(0xFF163A9E)),
              const SizedBox(width: 7),
              Text(at.isEmpty ? 'All months' : cMonth(at), style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: Color(0xFF163A9E))),
              const Icon(Icons.keyboard_arrow_down_rounded, size: 21, color: Color(0xFF163A9E)),
            ]),
          ),
        ),
      ),
      for (final k in show) ...[
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 4, 18, 10),
          child: Row(children: [
            Text(cMonth(k), style: const TextStyle(fontSize: 14.5, height: 1.2, fontWeight: FontWeight.w600, color: C.ink)),
            const SizedBox(width: 10),
            const Expanded(child: Divider(height: 1, thickness: 1, color: Color(0xFFDCE5F3))),
            const SizedBox(width: 10),
            Text(inrC(_amt(by[k]!)), style: const TextStyle(fontSize: 14.5, height: 1.2, fontWeight: FontWeight.w700, color: Color(0xFF0F2A78))),
          ]),
        ),
        for (final (i, e) in by[k]!.indexed) Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: widget.row(e, i + 1)),
        const SizedBox(height: 6),
      ],
    ]);
  }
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
            builder: (context, _) {
              final l = cWorks(s.key);
              return ListView(padding: EdgeInsets.only(bottom: 20 + MediaQuery.viewPaddingOf(context).bottom), children: [
                _head(context, l),
                if (l.isEmpty) _title('Bill History'),
                if (l.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 36),
                    child: Column(children: [
                      s.pic(84),
                      const SizedBox(height: 14),
                      const Text('No bills yet', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: C.ink)),
                      const SizedBox(height: 4),
                      const Text('Bills of this category come here', style: TextStyle(fontSize: 14, color: C.ink)),
                    ]),
                  )
                else
                  _Months('Bill History', l, (e, n) => _WorkRow(e, s, no: n)),
              ]);
            },
          ),
        ),
      );
}

/// One bill: its name, amount and day. The arrow opens the money: total, advance, what came between, balance.
class _WorkRow extends StatefulWidget {
  final Map<String, dynamic> e;
  final CSec s;
  final bool tag; // the category is written on it, where the categories are mixed
  final int no; // its place in the list, 0 where it is not counted
  _WorkRow(this.e, this.s, {this.tag = false, this.no = 0}) : super(key: ValueKey(e['id']));
  @override
  State<_WorkRow> createState() => _WorkRowState();
}

class _WorkRowState extends State<_WorkRow> {
  bool open = false;
  Map<String, dynamic> get e => widget.e;
  static const _blue = Color(0xFF163A9E), _green = Color(0xFF116631), _red = Color(0xFFC81E1E);

  void _view() => Navigator.push(context, MaterialPageRoute(builder: (_) => EstimateView(e)));

  Widget _btn(IconData ic, String l, bool full, VoidCallback f) => Expanded(
        child: SizedBox(
          height: 42,
          child: TextButton.icon(
            style: TextButton.styleFrom(
                backgroundColor: full ? _blue : Colors.white,
                foregroundColor: full ? Colors.white : _blue,
                side: BorderSide(color: full ? _blue : const Color(0xFFB9C8E2)),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
            onPressed: f,
            icon: Icon(ic, size: 18),
            label: Text(l, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
          ),
        ),
      );

  /// One line of the money: the name on the left, all amounts straight under each other on the right.
  Widget _line(String l, double v, {String day = '', Color c = C.ink, bool big = false, VoidCallback? away}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(children: [
          Expanded(
            child: Text.rich(TextSpan(children: [
              TextSpan(text: l, style: TextStyle(fontSize: big ? 15.5 : 14, fontWeight: big ? FontWeight.w700 : FontWeight.w500, color: big ? c : C.ink)),
              if (day.isNotEmpty) TextSpan(text: '   ${fmtD(day)}', style: const TextStyle(fontSize: 12.5, color: Color(0xFF475569))),
            ])),
          ),
          if (away != null)
            InkWell(
                onTap: away,
                borderRadius: BorderRadius.circular(20),
                child: const Padding(padding: EdgeInsets.symmetric(horizontal: 9, vertical: 3), child: Icon(Icons.close_rounded, size: 17, color: Color(0xFF64748B)))),
          Text(inrC(v), style: TextStyle(fontSize: big ? 18 : 15, fontWeight: FontWeight.w700, color: c)),
        ]),
      );

  /// Nothing left: the bill is received. Something is taken away again: it is due again.
  Future<void> _put(List<Map<String, dynamic>> p) {
    final left = numOf('${e['amt'] ?? ''}') - p.fold(0.0, (s, x) => s + numOf('${x['a'] ?? ''}'));
    final st = left < .5 ? cStates[2] : e['st'] == cStates[2] ? cStates[1] : e['st'];
    return bz.put('cbill', {...e, 'pays': p, 'st': st});
  }

  Future<void> _add() async {
    final left = cDue(e), had = cPays(e);
    final t = TextEditingController(text: plain(left));
    t.selection = TextSelection(baseOffset: 0, extentOffset: t.text.length);
    var d = todayStr(), clear = false, how = 2; // the office pays into the bank most of the time
    const ways = ['Cash', 'PhonePe', 'Bank'];
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) {
          final v = numOf(t.text), rest = left - v;
          return AlertDialog(
            title: const Text('Amount received'),
            content: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text('Due: ${inrC(left)}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: _red)),
                const SizedBox(height: 14),
                TextField(
                    controller: t,
                    autofocus: true,
                    onChanged: (_) => set(() {}),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [AmountFmt()],
                    decoration: const InputDecoration(labelText: 'Amount (₹)')),
                const SizedBox(height: 12),
                Segments(ways, how, (i) => set(() => how = i)),
                const SizedBox(height: 14),
                InkWell(
                  onTap: () async {
                    final x = await showDatePicker(context: c, initialDate: parseYmd(d), firstDate: DateTime(2015), lastDate: DateTime(2040));
                    if (x != null) set(() => d = ymd(x));
                  },
                  child: InputDecorator(
                      decoration: const InputDecoration(labelText: 'Date', suffixIcon: Icon(Icons.calendar_month_rounded, size: 20, color: C.nv)),
                      child: Text(fmtD(d), style: const TextStyle(fontSize: 15, color: C.ink))),
                ),
                if (v > 0 && rest >= .5) ...[
                  const SizedBox(height: 6),
                  // less came in because the tax was cut: nothing more is to come
                  CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      dense: true,
                      value: clear,
                      onChanged: (x) => set(() => clear = x == true),
                      title: Text('${inrC(rest)} is IT cut, clear the due', style: const TextStyle(fontSize: 14, color: C.ink))),
                ],
                const SizedBox(height: 10),
                Text('Balance after this: ${inrC(rest < .5 || clear ? 0 : rest)}',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: rest < .5 || clear ? _green : C.ink)),
              ]),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel', style: TextStyle(color: C.red))),
              FilledButton(
                  onPressed: () {
                    if (v <= 0) {
                      toast(c, 'Type the amount');
                    } else if (rest < -.5) {
                      toast(c, 'More than the due ${inrC(left)}');
                    } else {
                      Navigator.pop(c, true);
                    }
                  },
                  child: const Text('Save')),
            ],
          );
        },
      ),
    );
    final v = numOf(t.text), rest = left - v;
    WidgetsBinding.instance.addPostFrameCallback((_) => t.dispose());
    if (ok != true) return;
    final over = mounted ? Overlay.of(context, rootOverlay: true) : null, done = rest < .5 || clear;
    await _put([
      ...had,
      {'d': d, 'a': plain(v), 'm': ways[how]},
      if (clear && rest >= .5) {'d': d, 'a': plain(rest), 'k': 'cut'},
    ]);
    if (over != null) donePopOn(over, done ? 'Paid\nDue ₹0' : 'Amount saved');
  }

  Future<void> _away(int i) async {
    final p = cPays(e);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(title: Text('Remove ${inrC(numOf('${p[i]['a']}'))}?'), actions: [
        TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Yes', style: TextStyle(color: C.red))),
        FilledButton(onPressed: () => Navigator.pop(c, false), child: const Text('No')),
      ]),
    );
    if (ok == true) await _put(p..removeAt(i));
  }

  @override
  Widget build(BuildContext context) {
    final st = '${e['st'] ?? cStates[0]}', d = '${e['d'] ?? ''}', all = numOf('${e['amt'] ?? ''}'), due = cDue(e), p = cPays(e), full = st == cStates[2];
    final listed = p.fold(0.0, (s, x) => s + numOf('${x['a'] ?? ''}'));
    const thin = Divider(height: 1, thickness: 1, color: Color(0xFFDCE5F3));
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      // a clear fine line all round the added bill
      decoration: cardDeco(18).copyWith(border: Border.all(color: const Color(0xFFB9C8E2), width: 1.1)),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          InkWell(
            onTap: () => setState(() => open = !open),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(15, 14, 12, 12),
              child: Row(children: [
                if (widget.no > 0)
                  Container(
                      width: 30,
                      height: 30,
                      margin: const EdgeInsets.only(right: 12),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: widget.s.a.withAlpha(34), shape: BoxShape.circle),
                      child: Text('${widget.no}', style: TextStyle(fontSize: 13.5, height: 1.1, fontWeight: FontWeight.w600, color: widget.s.b))),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${e['name']}',
                        maxLines: open ? 6 : 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15.5, height: 1.3, fontWeight: FontWeight.w600, color: C.ink)),
                    const SizedBox(height: 6),
                    Text(inrC(all), style: const TextStyle(fontSize: 18, height: 1.25, fontWeight: FontWeight.w700, color: Color(0xFF0F2A78))),
                    const SizedBox(height: 4),
                    Wrap(spacing: 9, crossAxisAlignment: WrapCrossAlignment.center, children: [
                      if (d.isNotEmpty) Text(longDate(d), style: const TextStyle(fontSize: 13, height: 1.4, color: C.ink)),
                      if (widget.tag) Chip2(widget.s.name, widget.s.a.withAlpha(34), widget.s.b),
                      full ? Chip2.paid('Paid') : st == cStates[1] ? Chip2.prom(st) : Chip2.pend(st),
                    ]),
                  ]),
                ),
                const SizedBox(width: 10),
                AnimatedRotation(
                  turns: open ? .5 : 0,
                  duration: const Duration(milliseconds: 220),
                  child: Container(
                      width: 36,
                      height: 36,
                      decoration: const BoxDecoration(color: Color(0xFFE7F0FE), shape: BoxShape.circle),
                      child: const Icon(Icons.keyboard_arrow_down_rounded, size: 25, color: _blue)),
                ),
              ]),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: !open
                ? const SizedBox(width: double.infinity)
                : Container(
                    margin: const EdgeInsets.fromLTRB(15, 0, 15, 12),
                    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 3),
                    decoration: BoxDecoration(color: const Color(0xFFF7FAFE), borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFFDCE5F3))),
                    child: Column(children: [
                      _line('Total', all),
                      thin,
                      if (p.isEmpty) _line('Advance', 0),
                      for (final (i, x) in p.indexed) ...[
                        if (i > 0) thin,
                        _line(x['k'] == 'cut' ? 'IT cut' : '${x['m'] ?? ''}'.isNotEmpty ? '${x['m']}' : i == 0 && due > 0 ? 'Advance' : 'Received', numOf('${x['a'] ?? ''}'), day: '${x['d'] ?? ''}', c: _green, away: () => _away(i)),
                      ],
                      // marked as received: the rest came in with that mark
                      if (full && all - listed > 0) ...[thin, _line('Received', all - listed, c: _green)],
                      thin,
                      _line('Balance', due, c: due > 0 ? _red : _green, big: true),
                    ]),
                  ),
          ),
          // the money that comes in is typed here, without opening anything
          if (due > 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(15, 0, 15, 10),
              child: SizedBox(
                height: 44,
                child: TextButton(
                  style: TextButton.styleFrom(
                      backgroundColor: const Color(0xFFE4F4E9), foregroundColor: _green, padding: const EdgeInsets.symmetric(horizontal: 13), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                  onPressed: _add,
                  child: Row(children: [
                    const Icon(Icons.add_rounded, size: 20),
                    const SizedBox(width: 6),
                    const Text('Amount received', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600)),
                    const SizedBox(width: 8),
                    Expanded(
                        child: Align(
                            alignment: Alignment.centerRight,
                            child: FittedBox(fit: BoxFit.scaleDown, child: Text('Due ${inrC(due)}', style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: _red))))),
                  ]),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(15, 0, 15, 14),
            child: Row(children: [
              _btn(Icons.picture_as_pdf_outlined, 'PDF View', true, _view),
              const SizedBox(width: 9),
              _btn(Icons.edit_outlined, 'Edit', false, () => Navigator.push(context, MaterialPageRoute(builder: (_) => EstimatePage(old: e, sec: widget.s.key)))),
            ]),
          ),
        ]),
      ),
    );
  }
}

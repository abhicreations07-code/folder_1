import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'biz.dart';
import 'data.dart';
import 'ui.dart';

/// C Bill Work: the shop's works for Kavali Municipality, kept apart from the ordinary bills.
class CSec {
  final String key, name, short, sub;
  final IconData icon;
  final Color a, b; // the colours of its sign, from light to deep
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

const _g1 = Color(0xFF11824A), _g2 = Color(0xFF075C33), _g3 = Color(0xFF032A18), _gold = Color(0xFFFFD978);
const cStates = ['Pending', 'Bill given', 'Money received'];

List<Map<String, dynamic>> cWorks([String? sec]) => [for (final e in bz.of('cbill')) if (sec == null || e['sec'] == sec) e];
double _amt(Iterable<Map> l) => l.fold(0.0, (s, e) => s + numOf('${e['amt'] ?? ''}'));

/// Thin rings, as on the opening page.
class _Rings extends CustomPainter {
  const _Rings();
  @override
  void paint(Canvas c, Size z) {
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..color = const Color(0x1FFFE29A);
    for (final r in [38.0, 66.0, 96.0, 128.0, 162.0]) {
      c.drawCircle(Offset(z.width - 6, z.height * .1), r, p);
    }
  }

  @override
  bool shouldRepaint(_Rings o) => false;
}

class _Logo extends StatelessWidget {
  final double size;
  const _Logo(this.size);
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        padding: EdgeInsets.all(size * .05),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(size * .24),
          boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 14, offset: Offset(0, 5))],
        ),
        child: ClipRRect(
            borderRadius: BorderRadius.circular(size * .2),
            child: Image.asset('assets/img/kmc.png', fit: BoxFit.contain, filterQuality: FilterQuality.medium)),
      );
}

int cPlace = 0; // where it stands on the home page: 0 on top, 1 the first box of Shop Manage

void _open(BuildContext c) => Navigator.push(c, MaterialPageRoute(builder: (_) => const CBillPage()));

/// The slim box right under the month's total.
class CBillStrip extends StatelessWidget {
  const CBillStrip({super.key});
  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          gradient: const LinearGradient(begin: Alignment.centerLeft, end: Alignment.centerRight, colors: [_g1, _g3]),
          borderRadius: BorderRadius.circular(22),
          boxShadow: const [BoxShadow(color: Color(0x3307341E), blurRadius: 14, offset: Offset(0, 6))],
        ),
        clipBehavior: Clip.antiAlias,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => _open(context),
            child: CustomPaint(
              painter: const _Rings(),
              child: const Padding(
                padding: EdgeInsets.fromLTRB(11, 11, 14, 11),
                child: Row(children: [
                  _Logo(66),
                  SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('C BILL WORK',
                            style: TextStyle(fontSize: 19, height: 1.2, fontWeight: FontWeight.w700, letterSpacing: .3, color: Colors.white)),
                      ),
                      SizedBox(height: 3),
                      FittedBox(fit: BoxFit.scaleDown, child: Text('Kavali Municipality', style: TextStyle(fontSize: 13.5, height: 1.25, color: _gold))),
                    ]),
                  ),
                  SizedBox(width: 10),
                  CircleAvatar(radius: 17, backgroundColor: _gold, child: Icon(Icons.arrow_forward_rounded, size: 19, color: _g3)),
                ]),
              ),
            ),
          ),
        ),
      );
}

int cModel = 1; // which look the box has

Widget _go(Color bg, Color fg) => Container(
    width: 36, height: 36, decoration: BoxDecoration(shape: BoxShape.circle, color: bg), child: Icon(Icons.arrow_forward_rounded, size: 19, color: fg));

/// The box on the home page, in three looks to choose from.
class CBillHome extends StatelessWidget {
  const CBillHome({super.key});

  Widget _shell(BuildContext context, Color c, Widget child) => Container(
        decoration: BoxDecoration(
          color: c,
          borderRadius: BorderRadius.circular(24),
          boxShadow: const [
            BoxShadow(color: Color(0x240B2A6B), blurRadius: 20, offset: Offset(0, 7)),
            BoxShadow(color: Color(0x0D0B2A6B), blurRadius: 3, offset: Offset(0, 1)),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Material(color: Colors.transparent, child: InkWell(onTap: () => _open(context), child: child)),
      );

  static const _pic = Image(image: AssetImage('assets/img/kmc.png'), fit: BoxFit.contain, filterQuality: FilterQuality.medium);

  Widget _names(Color a, Color b, {CrossAxisAlignment at = CrossAxisAlignment.start}) => Column(crossAxisAlignment: at, children: [
        FittedBox(
            fit: BoxFit.scaleDown,
            child: Text('C Bill Work', style: TextStyle(fontSize: 21, height: 1.2, fontWeight: FontWeight.w700, letterSpacing: -.4, color: a))),
        const SizedBox(height: 3),
        FittedBox(fit: BoxFit.scaleDown, child: Text('Kavali Municipality', style: TextStyle(fontSize: 13.5, height: 1.25, fontWeight: FontWeight.w500, color: b))),
      ]);

  @override
  Widget build(BuildContext context) => switch (cModel) {
        // 1: white, and the six works stand in it already: a tap opens that one at once
        1 => _shell(
            context,
            Colors.white,
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 13, 14, 14),
              child: Column(children: [
                Row(children: [
                  const SizedBox(width: 76, height: 76, child: _pic),
                  const SizedBox(width: 13),
                  Expanded(child: _names(C.ink, const Color(0xFF0B6B3A))),
                  const SizedBox(width: 8),
                  _go(const Color(0xFF0B6B3A), Colors.white),
                ]),
                const SizedBox(height: 12),
                // how much money is in these works
                ListenableBuilder(
                  listenable: bz,
                  builder: (_, __) {
                    final l = cWorks(), all = _amt(l), got = _amt(l.where((e) => e['st'] == cStates[2]));
                    return Row(children: [
                      for (final (t, v, c) in [('Total', all, C.ink), ('Received', got, C.ok), ('Balance', all - got, const Color(0xFFB91C1C))])
                        Expanded(
                          child: Column(children: [
                            Text(t, style: const TextStyle(fontSize: 12, height: 1.25, color: C.ink)),
                            const SizedBox(height: 2),
                            FittedBox(fit: BoxFit.scaleDown, child: Text(inrC(v), style: TextStyle(fontSize: 17, height: 1.25, fontWeight: FontWeight.w700, color: c))),
                          ]),
                        ),
                    ]);
                  },
                ),
                const SizedBox(height: 14),
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  for (final x in cSecs)
                    Expanded(
                      child: InkResponse(
                        radius: 30,
                        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CWorksPage(x))),
                        child: Column(children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(color: x.a.withAlpha(34), borderRadius: BorderRadius.circular(14)),
                            child: Icon(x.icon, size: 22, color: x.b),
                          ),
                          const SizedBox(height: 5),
                          Text(x.short, maxLines: 1, style: const TextStyle(fontSize: 10.5, height: 1.2, fontWeight: FontWeight.w500, color: C.ink)),
                        ]),
                      ),
                    ),
                ]),
              ]),
            )),
        // 2: the emblem large on the right, partly out of the box
        2 => _shell(
            context,
            const Color(0xFF0B6B3A),
            SizedBox(
              height: 108,
              child: Stack(children: [
                const Positioned(right: -14, top: -16, width: 140, height: 140, child: DecoratedBox(decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white))),
                const Positioned(right: 6, top: 5, width: 98, height: 98, child: _pic),
                Positioned(left: 18, top: 0, bottom: 0, right: 134, child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  _names(Colors.white, _gold),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.fromLTRB(12, 4, 8, 4),
                    decoration: BoxDecoration(color: _gold, borderRadius: BorderRadius.circular(99)),
                    child: const Row(mainAxisSize: MainAxisSize.min, children: [
                      Text('Open', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _g3)),
                      SizedBox(width: 4),
                      Icon(Icons.arrow_forward_rounded, size: 16, color: _g3),
                    ]),
                  ),
                ])),
              ]),
            )),
        // 3: the light yellow and the red of the emblem
        _ => _shell(
            context,
            const Color(0xFFFFF4CC),
            Row(children: [
              Container(width: 7, height: 104, color: const Color(0xFFB5121B)),
              const SizedBox(width: 11),
              const SizedBox(width: 86, height: 86, child: _pic),
              const SizedBox(width: 14),
              Expanded(child: _names(const Color(0xFF9B0F17), C.ink)),
              const SizedBox(width: 8),
              _go(const Color(0xFFB5121B), Colors.white),
              const SizedBox(width: 14),
            ])),
      };
}

/// The same as one of the Shop Manage boxes.
class CBillTile extends StatelessWidget {
  final double w;
  const CBillTile(this.w, {super.key});
  @override
  Widget build(BuildContext context) => Container(
        width: w,
        height: w / .7,
        decoration: BoxDecoration(
          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [_g1, _g3]),
          borderRadius: BorderRadius.circular(16),
          boxShadow: const [BoxShadow(color: Color(0x330B2A6B), blurRadius: 13, offset: Offset(0, 6))],
        ),
        clipBehavior: Clip.antiAlias,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => _open(context),
            child: Padding(
              padding: EdgeInsets.all(w * .1),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                _Logo(w * .58),
                const Spacer(),
                const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text('C Bill Work', style: TextStyle(fontSize: 19, height: 1.2, fontWeight: FontWeight.w600, letterSpacing: -.3, color: Colors.white))),
                const SizedBox(height: 3),
                const FittedBox(fit: BoxFit.scaleDown, child: Text('Kavali Municipality', style: TextStyle(fontSize: 12.5, height: 1.3, color: _gold))),
              ]),
            ),
          ),
        ),
      );
}

/// The wide green box on the home page.
class CBillCard extends StatelessWidget {
  const CBillCard({super.key});
  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [_g1, _g2, _g3], stops: [0, .5, 1]),
          borderRadius: BorderRadius.circular(24),
          boxShadow: const [BoxShadow(color: Color(0x4D07341E), blurRadius: 18, offset: Offset(0, 8))],
        ),
        clipBehavior: Clip.antiAlias,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => _open(context),
            child: CustomPaint(
              painter: const _Rings(),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 14, 16),
                child: Row(children: [
                  const _Logo(106),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('C BILL WORK',
                            style: TextStyle(fontSize: 22, height: 1.15, fontWeight: FontWeight.w700, letterSpacing: .4, color: Colors.white)),
                      ),
                      const SizedBox(height: 5),
                      const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('Kavali Municipality', style: TextStyle(fontSize: 14, height: 1.25, fontWeight: FontWeight.w500, color: _gold)),
                      ),
                      const SizedBox(height: 14),
                      Row(children: [
                        // a thin golden line runs to the arrow
                        Expanded(
                          child: Container(
                            height: 1.5,
                            decoration: const BoxDecoration(gradient: LinearGradient(colors: [_gold, Color(0x33FFD978)])),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Container(
                          width: 36,
                          height: 36,
                          decoration: const BoxDecoration(shape: BoxShape.circle, color: _gold),
                          child: const Icon(Icons.arrow_forward_rounded, size: 20, color: _g3),
                        ),
                      ]),
                    ]),
                  ),
                ]),
              ),
            ),
          ),
        ),
      );
}

/// The green top of its pages.
class _Top extends StatelessWidget {
  final Widget child;
  const _Top({required this.child});
  @override
  Widget build(BuildContext context) => Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [_g1, _g2, _g3]),
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(34)),
        ),
        clipBehavior: Clip.antiAlias,
        child: CustomPaint(
          painter: const _Rings(),
          child: SafeArea(
            bottom: false,
            child: Padding(padding: const EdgeInsets.fromLTRB(6, 6, 16, 20), child: child),
          ),
        ),
      );
}

const _light = SystemUiOverlayStyle(statusBarColor: Colors.transparent, statusBarIconBrightness: Brightness.light, statusBarBrightness: Brightness.dark);
Widget _back(BuildContext c) =>
    IconButton(tooltip: 'Back', onPressed: () => Navigator.maybePop(c), icon: const Icon(Icons.arrow_back_rounded, color: Colors.white));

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

  Widget _card(CSec s, int i) {
    final n = cWorks(s.key).length;
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [BoxShadow(color: Color(0x1A07341E), blurRadius: 16, offset: Offset(0, 6))],
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CWorksPage(s))),
          child: Stack(children: [
            // the same sign once more, very light, in the corner
            Positioned(right: -20, bottom: -20, child: Icon(s.icon, size: 104, color: s.a.withAlpha(24))),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 14, 15),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Container(
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [s.a, s.b]),
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: [BoxShadow(color: s.b.withAlpha(70), blurRadius: 10, offset: const Offset(0, 5))],
                    ),
                    child: Icon(s.icon, size: 28, color: Colors.white),
                  ),
                  const Spacer(),
                  Text('0${i + 1}', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: s.b.withAlpha(120))),
                ]),
                const Spacer(),
                FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(s.name, style: const TextStyle(fontSize: 16.5, height: 1.2, fontWeight: FontWeight.w600, letterSpacing: -.3, color: C.ink))),
                const SizedBox(height: 3),
                Text(s.sub, style: const TextStyle(fontSize: 12.5, height: 1.3, color: C.ink)),
                const SizedBox(height: 9),
                Text(n == 1 ? '1 work' : '$n works', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: s.b)),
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
          backgroundColor: const Color(0xFFF4F8F5),
          body: ListenableBuilder(
            listenable: bz,
            builder: (_, __) => ListView(padding: EdgeInsets.zero, children: [
              _Top(
                child: Column(children: [
                  Align(alignment: Alignment.centerLeft, child: _back(context)),
                  const Padding(
                    padding: EdgeInsets.only(left: 10),
                    child: Column(children: [
                      _Logo(122),
                      SizedBox(height: 14),
                      Text('C BILL WORK',
                          style: TextStyle(fontSize: 24, height: 1.2, fontWeight: FontWeight.w700, letterSpacing: .6, color: Colors.white)),
                      SizedBox(height: 3),
                      Text('Kavali Municipality', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500, color: _gold)),
                    ]),
                  ),
                ]),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(16, 20, 16, 24 + MediaQuery.viewPaddingOf(context).bottom),
                child: GridView(
                  padding: EdgeInsets.zero,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 260, mainAxisSpacing: 12, crossAxisSpacing: 12, mainAxisExtent: 172),
                  children: [for (var i = 0; i < cSecs.length; i++) _card(cSecs[i], i)],
                ),
              ),
            ]),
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
          backgroundColor: const Color(0xFFF4F8F5),
          body: ListenableBuilder(
            listenable: bz,
            builder: (_, __) {
              final l = cWorks(s.key), got = _amt(l.where((e) => e['st'] == cStates[2]));
              return ListView(padding: EdgeInsets.zero, children: [
                _Top(
                  child: Row(children: [
                    _back(context),
                    const SizedBox(width: 2),
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [s.a, s.b]), borderRadius: BorderRadius.circular(16)),
                      child: Icon(s.icon, size: 26, color: Colors.white),
                    ),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(s.name, style: const TextStyle(fontSize: 19.5, height: 1.2, fontWeight: FontWeight.w700, color: Colors.white))),
                        const Text('Kavali Municipality', style: TextStyle(fontSize: 13, height: 1.35, color: _gold)),
                      ]),
                    ),
                  ]),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 18, 16, 110),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    if (l.isEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 70),
                        child: Column(children: [
                          Icon(s.icon, size: 74, color: s.a.withAlpha(110)),
                          const SizedBox(height: 14),
                          const Text('No works yet', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: C.ink)),
                          const SizedBox(height: 4),
                          const Text('Tap Add work to begin', style: TextStyle(fontSize: 14, color: C.ink)),
                        ]),
                      )
                    else ...[
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        decoration: cardDeco(20),
                        child: Row(children: [
                          for (final (t, v, c) in [('Total', _amt(l), C.ink), ('Received', got, C.ok), ('Balance', _amt(l) - got, const Color(0xFFB91C1C))])
                            Expanded(
                              child: Column(children: [
                                Text(t, style: const TextStyle(fontSize: 12.5, color: C.ink)),
                                const SizedBox(height: 3),
                                FittedBox(fit: BoxFit.scaleDown, child: Text(inrC(v), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c))),
                              ]),
                            ),
                        ]),
                      ),
                      const SizedBox(height: 12),
                      for (final e in l) _WorkRow(e, s),
                    ],
                  ]),
                ),
              ]);
            },
          ),
          floatingActionButton: FloatingActionButton.extended(
            backgroundColor: C.save,
            foregroundColor: Colors.white,
            onPressed: () => editCWork(context, s),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Add work', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600)),
          ),
        ),
      );
}

class _WorkRow extends StatelessWidget {
  final Map<String, dynamic> e;
  final CSec s;
  const _WorkRow(this.e, this.s);
  @override
  Widget build(BuildContext context) {
    final st = '${e['st'] ?? cStates[0]}', no = '${e['no'] ?? ''}'.trim(), d = '${e['d'] ?? ''}';
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: cardDeco(18),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => editCWork(context, s, e),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(15, 13, 15, 13),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${e['name']}', style: const TextStyle(fontSize: 16, height: 1.25, fontWeight: FontWeight.w600, color: C.ink)),
                  if (no.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text('Work No : $no', style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: C.v)),
                  ],
                  if (d.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text('Date : ${longDate(d)}', style: const TextStyle(fontSize: 12.5, color: C.ink)),
                  ],
                ]),
              ),
              const SizedBox(width: 10),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(inrC(numOf('${e['amt'] ?? ''}')), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: C.ink)),
                const SizedBox(height: 3),
                st == cStates[2] ? Chip2.paid(st) : st == cStates[1] ? Chip2.prom(st) : Chip2.pend(st),
              ]),
            ]),
          ),
        ),
      ),
    );
  }
}

/// A new work of a section, or changing one.
Future<void> editCWork(BuildContext context, CSec s, [Map<String, dynamic>? old]) async {
  final name = TextEditingController(text: '${old?['name'] ?? ''}'),
      no = TextEditingController(text: '${old?['no'] ?? ''}'),
      amt = TextEditingController(text: '${old?['amt'] ?? ''}'),
      note = TextEditingController(text: '${old?['note'] ?? ''}');
  var d = '${old?['d'] ?? todayStr()}', st = '${old?['st'] ?? cStates[0]}';
  Widget box(TextEditingController c, String l, {bool words = false, bool money = false, int lines = 1}) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: TextField(
          controller: c,
          maxLines: lines,
          keyboardType: money ? const TextInputType.numberWithOptions(decimal: true) : null,
          textCapitalization: words ? TextCapitalization.words : TextCapitalization.none,
          inputFormatters: money ? [AmountFmt()] : words ? [NameFmt()] : null,
          decoration: InputDecoration(labelText: l),
        ),
      );
  await sheet<void>(context, title: old == null ? 'Add work' : 'Change work', sub: s.name, children: [
    const SizedBox(height: 6),
    box(name, 'Work name', words: true),
    box(no, 'Work No · optional'),
    box(amt, 'Amount (₹)', money: true),
    StatefulBuilder(
      builder: (c, set) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () async {
            final v = await showDatePicker(context: c, initialDate: parseYmd(d), firstDate: DateTime(2015), lastDate: DateTime(2040));
            if (v != null && c.mounted) set(() => d = ymd(v));
          },
          child: InputDecorator(
            decoration: const InputDecoration(labelText: 'Date', suffixIcon: Icon(Icons.calendar_month_rounded, color: C.nv, size: 21)),
            child: Text(fmtD(d), style: const TextStyle(fontSize: 16, color: C.ink)),
          ),
        ),
        const SizedBox(height: 14),
        InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () async {
            FocusScope.of(c).unfocus();
            final v = await pickSheet(c, 'Status', cStates, st);
            if (v != null && c.mounted) set(() => st = v);
          },
          child: InputDecorator(
            decoration: const InputDecoration(labelText: 'Status', suffixIcon: Icon(Icons.keyboard_arrow_down_rounded, color: C.nv, size: 28)),
            child: Text(st, style: const TextStyle(fontSize: 16, color: C.ink)),
          ),
        ),
      ]),
    ),
    const SizedBox(height: 14),
    box(note, 'Notes · optional', lines: 2),
    Builder(
      builder: (c) => PrimaryBtn('Save', color: C.save, onTap: () async {
        if (name.text.trim().isEmpty) return toast(c, 'Type the work name');
        await bz.put('cbill', {
          ...?old,
          'id': old?['id'] ?? 'c${DateTime.now().microsecondsSinceEpoch}',
          'sec': s.key,
          'name': name.text.trim(),
          'no': no.text.trim(),
          'amt': amt.text.trim(),
          'd': d,
          'st': st,
          'note': note.text.trim(),
        });
        if (c.mounted) {
          Navigator.pop(c);
          donePop(context, 'Work saved');
        }
      }),
    ),
    if (old != null)
      Builder(
        builder: (c) => TextButton.icon(
          style: TextButton.styleFrom(foregroundColor: C.red, minimumSize: const Size(double.infinity, 48)),
          icon: const Icon(Icons.delete_outline_rounded, size: 20),
          label: const Text('Delete this work'),
          onPressed: () async {
            final ok = await showDialog<bool>(
              context: c,
              builder: (x) => AlertDialog(
                title: const Text('Delete this work?'),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(x, false), child: const Text('No')),
                  FilledButton(style: FilledButton.styleFrom(backgroundColor: C.red), onPressed: () => Navigator.pop(x, true), child: const Text('Yes')),
                ],
              ),
            );
            if (ok != true) return;
            await bz.remove('cbill', old);
            if (c.mounted) Navigator.pop(c);
          },
        ),
      ),
  ]);
}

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

const _town = 'కావలి మున్సిపాలిటీ';

/// The large white box on the home page, as big as four of the small ones: the emblem,
/// the name, a line, and the money of these works.
class CBillHome extends StatelessWidget {
  const CBillHome({super.key});

  @override
  Widget build(BuildContext context) => Container(
        // white, with a fine light-gold rim and a deep, soft shadow
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: const Color(0xFFF1E3BC), width: 1.3),
          boxShadow: const [
            BoxShadow(color: Color(0x240B2A6B), blurRadius: 20, offset: Offset(0, 7)),
            BoxShadow(color: Color(0x0D0B2A6B), blurRadius: 3, offset: Offset(0, 1)),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(26),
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
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF0B6B3A)),
                  child: const Icon(Icons.arrow_forward_rounded, size: 18, color: Colors.white),
                ),
              ),
              Padding(
              padding: const EdgeInsets.fromLTRB(18, 17, 18, 17),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const SizedBox(
                    width: 78,
                    height: 78,
                    child: Image(image: AssetImage('assets/img/kmc.png'), fit: BoxFit.contain, filterQuality: FilterQuality.medium)),
                const SizedBox(height: 7),
                const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text('C BILL-Work', style: TextStyle(fontSize: 20, height: 1.2, fontWeight: FontWeight.w700, letterSpacing: -.3, color: Color(0xFF0F2A78)))),
                const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(_town, style: TextStyle(fontSize: 12.5, height: 1.35, fontWeight: FontWeight.w600, color: Color(0xFF0B6B3A)))),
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
                      // the same small lines as on the box at the top of the page
                      for (final (c, words) in [
                        (const Color(0xFF0F2A78), 'Total: ${inrC(all)}'),
                        (const Color(0xFF116631), 'Received: ${inrC(got)}'),
                        (const Color(0xFFC81E1E), 'Balance: ${inrC(all - got)}'),
                      ])
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 1.5),
                          child: Row(children: [
                            Container(width: 7, height: 7, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
                            const SizedBox(width: 7),
                            Expanded(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(words, style: TextStyle(fontSize: 13.5, height: 1.35, fontWeight: FontWeight.w500, color: c)),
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

/// The blue top of its pages.
class _Top extends StatelessWidget {
  final Widget child;
  const _Top({required this.child});
  @override
  Widget build(BuildContext context) => Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1A3FA8), Color(0xFF0F2A78), Color(0xFF051238)]),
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

  Widget _card(CSec s) {
    final l = cWorks(s.key), n = l.length;
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(color: Color(0x1F0B2A6B), blurRadius: 16, offset: Offset(0, 5)),
          BoxShadow(color: Color(0x0D0B2A6B), blurRadius: 3, offset: Offset(0, 1)),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CWorksPage(s))),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(15, 13, 13, 13),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Align(
                  alignment: Alignment.topLeft,
                  child: ConstrainedBox(constraints: const BoxConstraints(maxHeight: 66), child: s.pic()),
                ),
              ),
              const SizedBox(height: 8),
              FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(s.name, style: const TextStyle(fontSize: 16, height: 1.2, fontWeight: FontWeight.w600, letterSpacing: -.3, color: C.ink))),
              const SizedBox(height: 4),
              Row(children: [
                Text(n == 1 ? '1 work' : '$n works', style: const TextStyle(fontSize: 12.5, height: 1.25, color: C.ink)),
                const SizedBox(width: 6),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Text(inrC(_amt(l)), style: TextStyle(fontSize: 14.5, height: 1.25, fontWeight: FontWeight.w700, color: s.b)),
                  ),
                ),
              ]),
            ]),
          ),
        ),
      ),
    );
  }

  /// Total, received and due, with the ring beside them, as on the home page.
  Widget _money() {
    final l = cWorks(), all = _amt(l), got = _amt(l.where((e) => e['st'] == cStates[2]));
    final pc = all > 0 ? (got / all).clamp(0.0, 1.0) : 0.0;
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [BoxShadow(color: Color(0x260B2A6B), blurRadius: 20, offset: Offset(0, 8))],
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
              valueColor: const AlwaysStoppedAnimation(Color(0xFF1FA855)),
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

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: _light,
        child: Scaffold(
          backgroundColor: C.bg,
          body: ListenableBuilder(
            listenable: bz,
            builder: (_, __) => LayoutBuilder(builder: (context, box) {
              final up = MediaQuery.viewPaddingOf(context).top, down = MediaQuery.viewPaddingOf(context).bottom;
              // everything stands on one screen: the six boxes share the height that is left
              const gap = 10.0, moneyH = 146.0;
              final head = up + 72 + moneyH + 14 + 42;
              final h = ((box.maxHeight - head - down - 16 - gap * 2) / 3).clamp(112.0, 168.0);
              return ListView(padding: EdgeInsets.only(bottom: down + 16), children: [
                Stack(children: [
                  Container(
                    height: up + 72 + moneyH / 2,
                    decoration: const BoxDecoration(
                        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1A3FA8), Color(0xFF0F2A78), Color(0xFF051238)])),
                  ),
                  Padding(
                    padding: EdgeInsets.only(top: up + 6),
                    child: Column(children: [
                      SizedBox(
                        height: 60,
                        child: Row(children: [
                          const SizedBox(width: 6),
                          _back(context),
                          const _Logo(46),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text('C BILL-Work', style: TextStyle(fontSize: 20, height: 1.2, fontWeight: FontWeight.w700, letterSpacing: -.2, color: Colors.white)),
                              Text(_town, style: TextStyle(fontSize: 12.5, height: 1.35, fontWeight: FontWeight.w500, color: _gold)),
                            ]),
                          ),
                        ]),
                      ),
                      const SizedBox(height: 6),
                      Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: _money()),
                    ]),
                  ),
                ]),
                const Padding(
                  padding: EdgeInsets.fromLTRB(18, 16, 16, 10),
                  child: Text('Categories', style: TextStyle(fontSize: 19, height: 1.2, fontWeight: FontWeight.w600, letterSpacing: -.3, color: C.ink)),
                ),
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
          backgroundColor: C.bg,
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
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
                      child: s.pic(),
                    ),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(s.name, style: const TextStyle(fontSize: 19.5, height: 1.2, fontWeight: FontWeight.w700, color: Colors.white))),
                        const Text(_town, style: TextStyle(fontSize: 13, height: 1.35, color: _gold)),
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
                          s.pic(84),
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

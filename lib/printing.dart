import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'biz.dart';
import 'cloud.dart';
import 'data.dart';
import 'staff.dart';
import 'ui.dart';

/* ---------------- WHAT IS TO BE PRINTED ---------------- */

/// One flex of a bill, as the printing machine needs it: no price and no customer.
class PrintJob {
  final String k, no, t, sz, pass, what; // k names this flex: the bill, its type and its size
  final double q, one; // how many, and the sq.ft of one
  double done; // printed already
  PrintJob(this.k, this.no, this.t, this.sz, this.q, {this.one = 0, this.pass = '', this.what = '', this.done = 0});
  double get left => q > done ? q - done : 0;
}

String sizeKey(String sz) {
  final i = Item(sz: sz);
  return '${trimNum(i.w)}x${trimNum(i.h)}';
}

String niceSize(String sz) {
  final i = Item(sz: sz);
  return i.w > 0 && i.h > 0 ? '${trimNum(i.w)} × ${trimNum(i.h)}' : sz;
}

/// The flexes of one bill. The same type and size twice gets a number, so that moving a line changes nothing.
List<PrintJob> jobsOf(Bill b) {
  final n = <String, int>{};
  return [
    for (final i in b.printed)
      () {
        final t = i.d.trim().isEmpty ? 'Flex Banner' : i.d.trim(), a = '${b.id}|$t|${sizeKey(i.sz)}';
        final at = n[a] = (n[a] ?? -1) + 1, q = i.pieces > 0 ? i.pieces : 1.0;
        return PrintJob('$a|$at', b.billNo, t, i.sz.trim(), q, one: i.area / q, pass: i.o['pass'] ?? '', what: i.m.trim());
      }(),
  ];
}

String? _billOf(String k) => k.contains('|') ? k.substring(0, k.indexOf('|')) : null;

PrintJob? jobBy(String k) {
  final id = _billOf(k), b = id == null ? null : Store.i.byId(id);
  return b == null ? null : jobsOf(b).where((j) => j.k == k).firstOrNull;
}

Iterable<Map<String, dynamic>> get allPrints => bz.of('print').where((e) => e['x'] != 1);

/// The flexes of the pending bills of the last days. What was printed is taken off.
List<PrintJob> openJobs() {
  final from = addDays(todayStr(), -15), did = <String, double>{};
  for (final e in allPrints) {
    final k = '${e['k'] ?? ''}';
    if (k.isNotEmpty) did[k] = (did[k] ?? 0) + numOf('${e['q']}');
  }
  return [
    for (final b in Store.i.sorted(Store.i.bills))
      if (!b.done && !b.estimate && b.billDate.compareTo(from) >= 0)
        for (final j in jobsOf(b))
          if (j.one > 0 && Item(sz: j.sz).h > 0) j..done = did[j.k] ?? 0,
  ];
}

/// What the operator's phone gets. Its own prints are on the server already, so only the owner's are taken off here.
Map<String, Object> jobsForServer() {
  final mine = <String, double>{};
  for (final e in allPrints.where((e) => e['by'] == 'owner')) {
    final k = '${e['k'] ?? ''}';
    if (k.isNotEmpty) mine[k] = (mine[k] ?? 0) + numOf('${e['q']}');
  }
  return {
    'jobs': [
      for (final j in openJobs())
        {'k': j.k, 'no': j.no, 't': j.t, 'sz': j.sz, 'q': j.q, 'p': mine[j.k] ?? 0, 'pass': j.pass, 'for': j.what},
    ],
    'drop': [for (final e in bz.of('print')) if (e['x'] == 1 && e['by'] != 'owner') '${e['id']}'],
  };
}

/// The owner printed something himself. Nothing chosen from a bill: a waiting flex of the same type and size is meant.
Future<PrintJob?> ownerPrinted({PrintJob? job, required String t, required String sz, required String pass, required double q, String what = ''}) async {
  await bz.load();
  final j = job ??
      openJobs()
          .where((j) => j.left > 0 && sizeKey(j.sz) == sizeKey(sz) && stockTypeOf(Item(d: j.t)) == stockTypeOf(Item(d: t)))
          .firstOrNull;
  final now = DateTime.now();
  await bz.put('print', {
    'id': 'o${now.microsecondsSinceEpoch}', 'at': now.millisecondsSinceEpoch, 't': t, 'sz': sz.trim(), 'pass': pass.trim(), //
    'q': q, 'by': 'owner', 'name': 'Owner',
    if (what.trim().isNotEmpty) 'for': what.trim() else if (j != null && j.what.isNotEmpty) 'for': j.what,
    if (j != null) ...{'k': j.k, 'no': j.no},
  });
  bz.syncUsage();
  return j;
}

/// sq.ft printed on a day.
double printedFt(String day) => allPrints
    .where((e) => ymd(DateTime.fromMillisecondsSinceEpoch((e['at'] as num).toInt())) == day)
    .fold(0.0, (s, e) => s + Item(sz: '${e['sz']}', q: '1').area * numOf('${e['q']}'));

/* ---------------- SMALL PARTS ---------------- */

/// A colour printer on a white tile: the four inks run down the flex that comes out.
class PrintSign extends StatelessWidget {
  final double size;
  const PrintSign({super.key, this.size = 76});
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Colors.white, Color(0xFFE6EDFB)]),
          borderRadius: BorderRadius.circular(size * .27),
          boxShadow: const [BoxShadow(color: Color(0x33041030), blurRadius: 12, offset: Offset(0, 5))],
        ),
        child: CustomPaint(painter: _PrintSignPainter()),
      );
}

class _PrintSignPainter extends CustomPainter {
  @override
  void paint(Canvas c, Size z) {
    final k = z.width / 100;
    RRect box(double l, double t, double w, double h, double r) =>
        RRect.fromRectAndRadius(Rect.fromLTWH(l * k, t * k, w * k, h * k), Radius.circular(r * k));
    Paint down(Rect at, List<Color> l) =>
        Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: l).createShader(at);
    // the roll at the back
    final roll = box(30, 17, 40, 20, 5);
    c.drawRRect(roll, down(roll.outerRect, const [Color(0xFFB9C8E8), Color(0xFF8DA3D2)]));
    // the machine
    final body = box(16, 31, 68, 33, 9);
    c.drawRRect(body, down(body.outerRect, const [Color(0xFF3D6BF0), Color(0xFF12307F)]));
    c.drawRRect(box(16, 31, 68, 11, 9), Paint()..color = const Color(0x2EFFFFFF));
    c.drawCircle(Offset(75 * k, 42 * k), 2.6 * k, Paint()..color = const Color(0xFF4ADE80));
    c.drawRRect(box(24, 51, 52, 6, 3), Paint()..color = const Color(0xFF071A4D));
    // the flex with the inks
    final flex = box(28, 54, 44, 31, 4);
    c.drawRRect(flex.shift(Offset(0, 1.6 * k)), Paint()
      ..color = const Color(0x40071A4D)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, 2.2 * k));
    c.save();
    c.clipRRect(flex);
    c.drawRRect(flex, Paint()..color = Colors.white);
    for (final (i, x) in const [Color(0xFF06B6D4), Color(0xFFEC2A7B), Color(0xFFFBBF24), Color(0xFF1E293B)].indexed) {
      c.drawRect(Rect.fromLTWH((28 + 11 * i) * k, 54 * k, 11.2 * k, 23 * k), Paint()..color = x);
    }
    c.drawRect(Rect.fromLTWH(28 * k, 54 * k, 44 * k, 5 * k), down(Rect.fromLTWH(0, 54 * k, 1, 5 * k), const [Color(0x66071A4D), Color(0x00071A4D)]));
    c.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

/// The big green button at the bottom of a page.
class BigSubmit extends StatelessWidget {
  final String t;
  final bool busy;
  final VoidCallback? onTap;
  const BigSubmit({super.key, this.t = 'Submit', this.busy = false, this.onTap});
  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF16A34A), Color(0xFF12703A)]),
          boxShadow: const [BoxShadow(color: Color(0x5915803D), blurRadius: 16, offset: Offset(0, 6))],
        ),
        child: SizedBox(
          width: double.infinity,
          height: 66,
          child: TextButton(
            style: TextButton.styleFrom(
                foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18))),
            onPressed: busy ? null : onTap,
            child: busy
                ? const SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 3, color: Colors.white))
                : Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.check_circle_rounded, size: 29, color: Colors.white),
                    const SizedBox(width: 11),
                    Text(t, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Colors.white)),
                  ]),
          ),
        ),
      );
}

/// White, without a line around it: only a soft shadow under it.
BoxDecoration softBox([double r = 20]) => BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(r),
      boxShadow: const [BoxShadow(color: Color(0x1F0B2A6B), blurRadius: 16, offset: Offset(0, 6))],
    );

Widget submitBar(BuildContext context, Widget child) => Container(
      decoration: const BoxDecoration(color: Colors.white, boxShadow: [BoxShadow(color: Color(0x140B2A6B), blurRadius: 14, offset: Offset(0, -3))]),
      padding: EdgeInsets.fromLTRB(18, 14, 18, 14 + MediaQuery.paddingOf(context).bottom),
      child: child,
    );

class Segments extends StatelessWidget {
  static const _pickBg = Color(0xFFEDF3FF), _pickLine = Color(0xFF7FA3EE); // light, with a line around it
  final List<String> l;
  final int at;
  final ValueChanged<int> on;
  const Segments(this.l, this.at, this.on, {super.key});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(4),
        decoration: softBox(16),
        child: Row(children: [
          for (final (i, t) in l.indexed)
            // a longer word gets a wider box, so every word has the same space at its sides
            Expanded(
              flex: t.length + 5,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => on(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  height: 46,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                      color: i == at ? _pickBg : Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: i == at ? _pickLine : Colors.white, width: 1.4)),
                  child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(t,
                          style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: C.ink))),
                ),
              ),
            ),
        ]),
      );
}

InputDecoration _dec(String l, [String h = '']) => InputDecoration(
    labelText: l,
    hintText: h.isEmpty ? null : h,
    floatingLabelBehavior: FloatingLabelBehavior.always,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 17));

const _typed = TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: C.ink);

/// The pass is one tap: 1 to 6. A bill that was written with another one keeps it as one more box.
class PassPick extends StatelessWidget {
  final String v;
  final ValueChanged<String> onPick;
  final String also;
  const PassPick(this.v, this.onPick, {super.key, this.also = ''});
  @override
  Widget build(BuildContext context) {
    final l = ['1', '2', '3', '4', '5', '6'];
    if (also.isNotEmpty && !l.contains(also)) l.add(also);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Padding(
          padding: EdgeInsets.only(left: 4, bottom: 9),
          child: Text('Pass', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: Color(0xFF475569)))),
      Row(children: [
        for (final x in l)
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(right: x == l.last ? 0 : 8),
              child: Semantics(
                button: true,
                selected: x == v,
                label: 'Pass $x',
                excludeSemantics: true,
                child: Material(
                  color: x == v ? Segments._pickBg : Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14), side: BorderSide(color: x == v ? Segments._pickLine : const Color(0xFFD9E1EE), width: x == v ? 1.8 : 1.2)),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      onPick(x);
                    },
                    child: SizedBox(
                      height: 50,
                      child: Center(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(x,
                              key: ValueKey('pass$x'),
                              style: TextStyle(fontSize: 18.5, fontWeight: FontWeight.w700, color: C.ink)),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ]),
    ]);
  }
}

Widget _fact(String l, String v) => Expanded(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(l, style: const TextStyle(fontSize: 13, color: Color(0xFF475569))),
        const SizedBox(height: 1),
        FittedBox(fit: BoxFit.scaleDown, child: Text(v, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600, color: C.ink))),
      ]),
    );

Widget _none(String t) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 60),
    child: Column(children: [
      const Icon(Icons.print_outlined, size: 44, color: Color(0xFF94A3B8)),
      const SizedBox(height: 10),
      Text(t, textAlign: TextAlign.center, style: const TextStyle(fontSize: 15.5, color: Color(0xFF475569))),
    ]));

class _JobCard extends StatelessWidget {
  final PrintJob j;
  final VoidCallback onTap;
  const _JobCard(this.j, this.onTap);
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 14),
        decoration: softBox(),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
              child: Column(children: [
                Row(children: [
                  Expanded(child: Text(j.t, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: C.ink))),
                  Text('Bill ${j.no}', style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500, color: Color(0xFF475569))),
                  const Icon(Icons.chevron_right_rounded, color: C.nv),
                ]),
                const SizedBox(height: 10),
                Row(children: [
                  _fact('Size (ft)', niceSize(j.sz)),
                  _fact('Pass', j.pass.isEmpty ? '—' : j.pass),
                  _fact('Qty', j.done > 0 ? '${trimNum(j.left)} of ${trimNum(j.q)}' : trimNum(j.left)),
                ]),
              ]),
            ),
          ),
        ),
      );
}

/// What was printed, a box for every day.
class PrintedList extends StatelessWidget {
  final List<Map> l;
  final void Function(Map)? onHold;
  const PrintedList(this.l, {super.key, this.onHold});

  @override
  Widget build(BuildContext context) {
    final days = <String, List<Map>>{};
    for (final e in [...l]..sort((a, b) => (b['at'] as num).compareTo(a['at'] as num))) {
      (days[ymd(DateTime.fromMillisecondsSinceEpoch((e['at'] as num).toInt()))] ??= []).add(e);
    }
    if (days.isEmpty) return _none('Nothing printed yet');
    double ft(Map e) => Item(sz: '${e['sz']}', q: '1').area * numOf('${e['q']}');
    final t = todayStr();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final MapEntry(key: d, value: es) in days.entries.take(62)) ...[
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 6, 4, 10),
          child: Row(children: [
            Expanded(
                child: Text(d == t ? 'Today, ${nice(d)}' : d == addDays(t, -1) ? 'Yesterday, ${nice(d)}' : nice(d),
                    style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: Color(0xFF475569)))),
            Text('${trimNum(es.fold(0.0, (s, e) => s + ft(e)))} sq.ft', style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: C.ink)),
          ]),
        ),
        Container(
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
          decoration: softBox(),
          child: Column(children: [
            for (final e in es)
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onLongPress: onHold == null ? null : () => onHold!(e),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  decoration: e == es.last ? null : const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFE9EEF6)))),
                  child: Row(children: [
                    CircleAvatar(
                        radius: 18,
                        backgroundColor: e['by'] == 'owner' ? C.nv : C.v,
                        child: Text('${e['name']}'.trim().isEmpty ? '?' : '${e['name']}'.trim()[0].toUpperCase(),
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Colors.white))),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${e['t']} ${niceSize('${e['sz']}')}, ${trimNum(numOf('${e['q']}'))} qty, ${e['pass']} pass',
                            style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: C.ink)),
                        Text(
                            [
                              '${e['name']}, ${clock((e['at'] as num).toInt())}',
                              if ('${e['no'] ?? ''}'.isNotEmpty) 'Bill ${e['no']}',
                              if ('${e['for'] ?? ''}'.isNotEmpty) '${e['for']}',
                            ].join(' · '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 13, color: Color(0xFF475569))),
                      ]),
                    ),
                    const SizedBox(width: 8),
                    Text('${trimNum(ft(e))} ft', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: C.ink)),
                  ]),
                ),
              ),
          ]),
        ),
      ],
    ]);
  }
}

/* ---------------- ONE FLEX: PASS, HOW MANY, SUBMIT ---------------- */

class JobPage extends StatefulWidget {
  final PrintJob j;
  final Future<void> Function(String pass, double q) onSubmit;
  const JobPage(this.j, this.onSubmit, {super.key});
  @override
  State<JobPage> createState() => _JobPageState();
}

class _JobPageState extends State<JobPage> {
  late String pass = widget.j.pass;
  late int q = widget.j.left < 1 ? 1 : widget.j.left.round();
  bool busy = false;

  Future<void> _go() async {
    if (pass.trim().isEmpty) return toast(context, 'Choose the pass');
    FocusScope.of(context).unfocus();
    setState(() => busy = true);
    try {
      await widget.onSubmit(pass.trim(), q.toDouble());
      HapticFeedback.mediumImpact();
      if (mounted) Navigator.pop(context, true);
    } on CloudErr catch (e) {
      if (mounted) toast(context, e.msg);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget _line(String l, String v, {bool last = false}) => Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: last ? null : const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFE9EEF6)))),
        child: Row(children: [
          Text(l, style: const TextStyle(fontSize: 15, color: Color(0xFF475569))),
          const SizedBox(width: 14),
          Expanded(child: Text(v, textAlign: TextAlign.right, style: const TextStyle(fontSize: 17.5, fontWeight: FontWeight.w700, color: C.ink))),
        ]),
      );

  Widget _step(IconData ic, VoidCallback? on) => Material(
        color: const Color(0xFFEEF3FF),
        borderRadius: BorderRadius.circular(15),
        child: InkWell(
            borderRadius: BorderRadius.circular(15),
            onTap: on,
            child: SizedBox(width: 56, height: 56, child: Icon(ic, size: 28, color: on == null ? const Color(0xFF94A3B8) : C.nv))),
      );

  @override
  Widget build(BuildContext context) {
    final j = widget.j, one = Item(sz: j.sz, q: '1').area;
    return Scaffold(
      backgroundColor: const Color(0xFFF6F8FD),
      appBar: blueBar(j.t),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 18, 16, 24), children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
          decoration: softBox(),
          child: Column(children: [
            _line('Flex type', j.t),
            _line('Size (ft)', niceSize(j.sz)),
            if (j.what.isNotEmpty) _line('For', j.what),
            _line('Qty to print', trimNum(j.left), last: true),
          ]),
        ),
        const SizedBox(height: 26),
        PassPick(pass, (v) => setState(() => pass = v), also: widget.j.pass),
        const Padding(
            padding: EdgeInsets.fromLTRB(4, 22, 0, 10),
            child: Text('How many printed?', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: Color(0xFF475569)))),
        Container(
          padding: const EdgeInsets.all(9),
          decoration: softBox(),
          child: Row(children: [
            _step(Icons.remove_rounded, q > 1 ? () => setState(() => q--) : null),
            Expanded(child: Text('$q', textAlign: TextAlign.center, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: C.ink))),
            _step(Icons.add_rounded, q < 999 ? () => setState(() => q++) : null),
          ]),
        ),
        const SizedBox(height: 16),
        Text('Total ${trimNum(one * q)} sq.ft of ${j.t}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 14.5, color: Color(0xFF475569))),
      ]),
      bottomNavigationBar: Builder(builder: (c) => submitBar(c, BigSubmit(busy: busy, onTap: _go))),
    );
  }
}

/* ---------------- TODAY PRINTING: TYPE, SIZE, QTY, PASS ---------------- */

/// The same boxes for the operator and for the owner, who enters it himself when the operator did not come.
mixin _PrintForm<W extends StatefulWidget> on State<W> {
  String type = 'Star Flex', pass = '';
  final sz = TextEditingController(), q = TextEditingController(text: '1'), what = TextEditingController();
  late final _all = Listenable.merge([sz, q]);
  void _again() => setState(() {});

  @override
  void initState() {
    super.initState();
    _all.addListener(_again);
  }

  @override
  void dispose() {
    _all.removeListener(_again);
    for (final c in [sz, q, what]) {
      c.dispose();
    }
    super.dispose();
  }

  double get _ft => Item(sz: sz.text, q: '1').area * numOf(q.text);

  bool ready() {
    final e = _ft <= 0 ? 'Type the size (10 x 5) and qty' : pass.isEmpty ? 'Choose the pass' : null;
    if (e != null) toast(context, e);
    FocusScope.of(context).unfocus();
    return e == null;
  }

  void clear() => setState(() {
        sz.clear();
        what.clear();
        q.text = '1';
      });

  Widget form() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
          decoration: softBox(),
          child: Row(children: [
            const PrintSign(size: 56),
            const SizedBox(width: 13),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Today printing, ${nice(todayStr())}',
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: C.ink)),
                const Text('Flex and ink come off the stock', style: TextStyle(fontSize: 13, color: Color(0xFF475569))),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 24),
        const Padding(
            padding: EdgeInsets.only(left: 4, bottom: 9),
            child: Text('Flex type', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: Color(0xFF475569)))),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final x in flexTypes)
            Semantics(
              button: true,
              selected: x == type,
              child: Material(
                color: x == type ? Segments._pickBg : Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                    side: BorderSide(color: x == type ? Segments._pickLine : const Color(0xFFD9E1EE), width: x == type ? 1.8 : 1.2)),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() => type = x);
                  },
                  child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
                      child: Text(x, style: TextStyle(fontSize: 14.5, fontWeight: x == type ? FontWeight.w700 : FontWeight.w500, color: C.ink))),
                ),
              ),
            ),
        ]),
        const SizedBox(height: 20),
        Row(children: [
          Expanded(
              flex: 12,
              child: TextField(
                  controller: sz,
                  style: _typed,
                  autocorrect: false,
                  enableSuggestions: false,
                  keyboardType: TextInputType.visiblePassword,
                  decoration: _dec('Size (ft)', '10 x 5'))),
          const SizedBox(width: 10),
          Expanded(
              flex: 9,
              child: TextField(controller: q, style: _typed, keyboardType: TextInputType.number, inputFormatters: [AmountFmt()], decoration: _dec('Qty', '1'))),
        ]),
        const SizedBox(height: 18),
        PassPick(pass, (v) => setState(() => pass = v)),
        const SizedBox(height: 24),
        TextField(
            controller: what, style: _typed, textCapitalization: TextCapitalization.sentences, decoration: _dec('For (optional)', 'Shop opening - Sai')),
        const SizedBox(height: 18),
        Text('Total ${trimNum(_ft)} sq.ft of $type', textAlign: TextAlign.center, style: const TextStyle(fontSize: 14.5, color: Color(0xFF475569))),
      ]);
}

/* ---------------- THE OPERATOR'S PAGE ---------------- */

class OperatorPage extends StatefulWidget {
  const OperatorPage({super.key});
  @override
  State<OperatorPage> createState() => _OperatorPageState();
}

class _OperatorPageState extends State<OperatorPage> with _PrintForm {
  int tab = 0;
  bool busy = false;
  String? _id; // the same for a second try, so it is written once
  List<PrintJob>? jobs;
  List<Map> mine = [];
  String? err;
  Timer? t;

  @override
  void initState() {
    super.initState();
    _load();
    t = Timer.periodic(const Duration(seconds: 20), (_) => _load());
  }

  @override
  void dispose() {
    t?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final r = await cloud.api('GET', '/print');
      final drop = {for (final x in r['drop'] as List) '$x'};
      final all = [for (final e in r['prints'] as List) if (!drop.contains('${(e as Map)['id']}')) e];
      final did = <String, double>{};
      for (final e in all) {
        did['${e['k']}'] = (did['${e['k']}'] ?? 0) + numOf('${e['q']}');
      }
      if (!mounted) return;
      setState(() {
        err = null;
        mine = all.where((e) => e['by'] == r['me']).toList();
        jobs = [
          for (final e in (r['jobs'] as List).cast<Map>())
            PrintJob('${e['k']}', '${e['no']}', '${e['t']}', '${e['sz']}', numOf('${e['q']}'),
                pass: '${e['pass'] ?? ''}', what: '${e['for'] ?? ''}', done: numOf('${e['p'] ?? 0}') + (did['${e['k']}'] ?? 0)),
        ].where((j) => j.left > 0).toList();
      });
    } on CloudErr catch (e) {
      if (mounted) setState(() => err = e.msg);
    }
  }

  /// Printed without choosing it from the list: a waiting flex of the same type and size is meant, if there is one.
  Future<void> _submit() async {
    if (busy || !ready()) return;
    setState(() => busy = true);
    _id ??= 's${DateTime.now().microsecondsSinceEpoch}';
    final j = (jobs ?? [])
        .where((j) => sizeKey(j.sz) == sizeKey(sz.text) && stockTypeOf(Item(d: j.t)) == stockTypeOf(Item(d: type)))
        .firstOrNull;
    try {
      await cloud.api('POST', '/print', {
        'id': _id, 'pass': pass, 'q': numOf(q.text).round(), 't': type, 'sz': sz.text.trim(), 'for': what.text.trim(), //
        if (j != null) 'k': j.k,
      });
      _id = null;
      HapticFeedback.mediumImpact();
      if (!mounted) return;
      toast(context, j == null ? 'Submitted' : 'Submitted, taken for Bill ${j.no}');
      clear();
      setState(() => tab = 2);
      _load();
    } on CloudErr catch (e) {
      if (mounted) toast(context, e.msg);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _open(PrintJob j) async {
    final id = 's${DateTime.now().microsecondsSinceEpoch}'; // the same for a second try, so it is written once
    final ok = await Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => JobPage(j, (pass, q) => cloud.api('POST', '/print', {'id': id, 'k': j.k, 'pass': pass, 'q': q.round()}))));
    if (ok == true && mounted) {
      toast(context, 'Submitted');
      _load();
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFFF6F8FD),
        appBar: blueBar('Printing'),
        body: RefreshIndicator(
          color: C.nv,
          onRefresh: _load,
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 18, 16, 30), physics: const AlwaysScrollableScrollPhysics(), children: [
            Segments(['Today printing', 'To print (${jobs?.length ?? 0})', 'Printed'], tab, (i) => setState(() => tab = i)),
            const SizedBox(height: 16),
            if (err != null)
              Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Text(err!, textAlign: TextAlign.center, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: C.red))),
            if (tab == 0)
              form()
            else if (jobs == null && err == null)
              const Padding(padding: EdgeInsets.all(50), child: Center(child: CircularProgressIndicator(color: C.nv)))
            else if (tab == 2)
              PrintedList(mine)
            else if ((jobs ?? []).isEmpty)
              _none('No flex is waiting to be printed')
            else
              for (final j in jobs!) _JobCard(j, () => _open(j)),
          ]),
        ),
        bottomNavigationBar: tab == 0 ? Builder(builder: (c) => submitBar(c, BigSubmit(busy: busy, onTap: _submit))) : null,
      );
}

/* ---------------- THE OWNER'S PAGE ---------------- */

class PrintingPage extends StatefulWidget {
  const PrintingPage({super.key});
  @override
  State<PrintingPage> createState() => _PrintingPageState();
}

class _PrintingPageState extends State<PrintingPage> with _PrintForm {
  int tab = 0;

  @override
  void initState() {
    super.initState();
    bz.load();
    cloud.sync();
  }

  Future<void> _submit() async {
    if (!ready()) return;
    final j = await ownerPrinted(t: type, sz: sz.text, pass: pass, q: numOf(q.text), what: what.text);
    HapticFeedback.mediumImpact();
    if (!mounted) return;
    toast(context, j == null ? 'Submitted' : 'Submitted, taken for Bill ${j.no}');
    clear();
    setState(() => tab = 2);
  }

  Future<void> _open(PrintJob j) async {
    final ok = await Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => JobPage(j, (p, n) async => ownerPrinted(job: j, t: j.t, sz: j.sz, pass: p, q: n))));
    if (ok == true && mounted) toast(context, 'Submitted');
  }

  Future<void> _remove(Map e) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Remove this print?'),
        content: Text('${e['t']} ${niceSize('${e['sz']}')}, ${trimNum(numOf('${e['q']}'))} qty. The flex goes back into the stock.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(
              style: FilledButton.styleFrom(backgroundColor: C.red), onPressed: () => Navigator.pop(c, true), child: const Text('Remove')),
        ],
      ),
    );
    if (ok == true) await bz.unprint('${e['id']}');
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([bz, Store.i]),
        builder: (context, _) {
          final jobs = openJobs().where((j) => j.left > 0).toList();
          return Scaffold(
            backgroundColor: const Color(0xFFF6F8FD),
            appBar: blueBar('Printing'),
            body: ListView(padding: const EdgeInsets.fromLTRB(16, 18, 16, 30), children: [
              Segments(['Today printing', 'To print (${jobs.length})', 'Printed'], tab, (i) => setState(() => tab = i)),
              const SizedBox(height: 16),
              if (tab == 0)
                form()
              else if (tab == 2) ...[
                PrintedList(allPrints.toList(), onHold: _remove),
                if (allPrints.isNotEmpty)
                  const Text('Wrong one? Press and hold it to remove.',
                      textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: Color(0xFF64748B))),
              ] else if (jobs.isEmpty)
                _none('No flex is waiting to be printed')
              else
                for (final j in jobs) _JobCard(j, () => _open(j)),
            ]),
            bottomNavigationBar: tab == 0 ? Builder(builder: (c) => submitBar(c, BigSubmit(onTap: _submit))) : null,
          );
        },
      );
}

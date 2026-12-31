import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'avatar.dart';
import 'piper.dart' show piperSpeech;
import 'clips.dart';
import 'data.dart';
import 'sheets.dart';
import 'ui.dart';
import 'voicecall.dart';

const _teDays = ['సోమవారం', 'మంగళవారం', 'బుధవారం', 'గురువారం', 'శుక్రవారం', 'శనివారం', 'ఆదివారం'];

const _teMonths = ['జనవరి', 'ఫిబ్రవరి', 'మార్చి', 'ఏప్రిల్', 'మే', 'జూన్', 'జూలై', 'ఆగస్టు', 'సెప్టెంబర్', 'అక్టోబర్', 'నవంబర్', 'డిసెంబర్'];

class _Line {
  final IconData ic;
  final Color c;
  final List<InlineSpan> show;
  final String say;
  final List<P> parts; // empty: only shown, not read aloud
  final List<(String, String, Color)> under; // a person: what stands under the name, as on the bills
  final String phone, head; // a call button under the name; [head]: a heading over the names
  final (String, Color)? amt; // the amount at the right of the name, with the rupee sign
  final bool person;
  _Line(this.ic, this.c, this.show, this.say, this.parts,
      {this.phone = '', this.head = '', this.under = const [], this.amt, this.person = false});
}

/// An amount said the way people say it: 1200 = "పన్నెండు వందల రూపాయలు", 10350 = "పది వేల మూడు వందల యాభై రూపాయలు";
/// never "ఒక వెయ్యి".
String _rs(double v) {
  final n = v.round();
  if (n == 1) return 'ఒక్క రూపాయి';
  var w = teNum(n);
  // "పన్నెండు వందలు" + రూపాయలు = "పన్నెండు వందల రూపాయలు"
  for (final (x, y) in const [('వందలు', 'వందల'), ('వేలు', 'వేల'), ('లక్షలు', 'లక్షల'), ('కోట్లు', 'కోట్ల')]) {
    if (w.endsWith(x)) w = w.substring(0, w.length - x.length) + y;
  }
  return '$w రూపాయలు';
}

const _u = ['సున్నా', 'ఒకటి', 'రెండు', 'మూడు', 'నాలుగు', 'ఐదు', 'ఆరు', 'ఏడు', 'ఎనిమిది', 'తొమ్మిది', 'పది', 'పదకొండు', 'పన్నెండు',
  'పదమూడు', 'పద్నాలుగు', 'పదిహేను', 'పదహారు', 'పదిహేడు', 'పద్దెనిమిది', 'పందొమ్మిది'];
const _t = ['', '', 'ఇరవై', 'ముప్పై', 'నలభై', 'యాభై', 'అరవై', 'డెబ్బై', 'ఎనభై', 'తొంభై'];

String _two(int n) => n < 20 ? _u[n] : (n % 10 == 0 ? _t[n ~/ 10] : '${_t[n ~/ 10]} ${_u[n % 10]}');
// before వేల / లక్షల / వందల: "ఒకటి" becomes "ఒక్క" (ఇరవై ఒక్క వేలు)
String _pre(int n) {
  final w = _two(n);
  return w.endsWith('ఒకటి') ? '${w.substring(0, w.length - 4)}ఒక్క' : w;
}

String _hund(int n) {
  // 0..999
  if (n < 100) return _two(n);
  final h = n ~/ 100, r = n % 100;
  if (r == 0) return h == 1 ? 'వంద' : '${_pre(h)} వందలు';
  return '${h == 1 ? 'నూట' : '${_pre(h)} వందల'} ${_two(r)}';
}

/// people, the way it is said: ఒకరి నుండి, ఇద్దరి నుండి, ముగ్గురి నుండి … పది మంది నుండి
String teFrom(int n) {
  const w = {1: 'ఒకరి', 2: 'ఇద్దరి', 3: 'ముగ్గురి', 4: 'నలుగురి', 5: 'ఐదుగురి', 6: 'ఆరుగురి', 7: 'ఏడుగురి'};
  return w[n] ?? '${teNum(n)} మంది';
}

String teNum(int n) {
  if (n < 0) return 'మైనస్ ${teNum(-n)}';
  if (n < 1000) return _hund(n);
  // 1100..1999 as hundreds: పన్నెండు వందల ఇరవై
  if (n >= 1100 && n < 2000) {
    final h = n ~/ 100, r = n % 100;
    return r == 0 ? '${_two(h)} వందలు' : '${_two(h)} వందల ${_two(r)}';
  }
  if (n < 100000) {
    final k = n ~/ 1000, r = n % 1000;
    final head = k == 1 ? 'వెయ్యి' : (r == 0 ? '${_pre(k)} వేలు' : '${_pre(k)} వేల');
    return r == 0 ? head : '$head ${_hund(r)}';
  }
  if (n < 10000000) {
    final l = n ~/ 100000, r = n % 100000;
    final head = l == 1 ? 'లక్ష' : (r == 0 ? '${_pre(l)} లక్షలు' : '${_pre(l)} లక్షల');
    return r == 0 ? head : '$head ${teNum(r)}';
  }
  final c = n ~/ 10000000, r = n % 10000000;
  final head = c == 1 ? 'కోటి' : (r == 0 ? '${teNum(c)} కోట్లు' : '${teNum(c)} కోట్ల');
  return r == 0 ? head : '$head ${teNum(r)}';
}

/// Bills with a balance, the promised days first.
List<Bill> dueBills() => st.bills.where((b) => !b.estimate && b.t.bal > 0).toList()
  ..sort((a, b) => (a.promise.isEmpty ? '9999' : a.promise).compareTo(b.promise.isEmpty ? '9999' : b.promise));

bool get voiceIsEnglish => voiceLang == 'en';

List<_Line> _lines() {
  final t = todayStr();
  final work = st.bills.where((b) => b.dDate == t && !b.done && !b.estimate).toList();
  String nm(Bill b) => b.cName.trim().isEmpty ? 'కస్టమర్' : b.cName.trim();
  // two colours all through: red and white
  const red = Color(0xFF0C2670), brown = Color(0xFFB91C1C); // red only for the headings; the rest in blue
  _Line head(IconData ic, Color c, String title, String right, String say, List<P> parts) =>
      _Line(ic, c, [TextSpan(text: title)], say, parts, head: right.isEmpty ? ' ' : right);
  _Line who(Bill b, Color c, {(String, Color)? amt, List<(String, String, Color)> under = const [], List<P> parts = const []}) =>
      _Line(Icons.person_rounded, c, [TextSpan(text: nm(b))], '', parts, phone: b.cPhone, amt: amt, under: under, person: true);
  final l = <_Line>[];

  // deliveries of today
  if (work.isEmpty) {
    l.add(head(Icons.local_shipping_rounded, brown, 'ఈరోజు డెలివరీలు', '0', 'ఈరోజు డెలివరీలు ఏమీ లేవు.',
        [const P('ఈరోజు డెలివరీలు ఏమీ లేవు.', 'no_delivery', 'No deliveries today.')]));
  } else {
    l.add(head(Icons.local_shipping_rounded, brown, 'ఈరోజు డెలివరీలు', '${work.length}', 'ఈరోజు మీరు ${work.length} డెలివరీలు ఇవ్వాలి.',
        [P(work.length == 1 ? 'ఈరోజు మీరు ఒక్క డెలివరీ ఇవ్వాలి.' : 'ఈరోజు మీరు ${teNum(work.length)} డెలివరీలు ఇవ్వాలి.', 'deliveries', 'You have ${work.length} deliveries today.')]));
    for (final b in work) {
      final bal = b.t.bal;
      l.add(who(b, brown, amt: bal > 0 ? (inr0(bal), red) : null, parts: [
        P('ఈరోజు మీరు ${nm(b)} గారికి డెలివరీ ఇవ్వాలి.', null, 'Deliver to ${nm(b)} today.'),
        if (bal > 0) P('${_rs(bal)} రావాలి.', null, '${bal.round()} rupees to collect.'),
      ]));
    }
  }

  // everybody else who has still to pay: the name, the amount at its right, the call under it
  final due = dueBills();
  // always both slides, and both are read, also when there is nothing
  if (due.isEmpty) {
    l.add(head(Icons.account_balance_wallet_rounded, brown, 'డబ్బులు రావాల్సినవి', '₹0', '',
        [const P('డబ్బులు రావాల్సినవి ఏమీ లేవు.', null, 'No money is pending.')]));
  }
  if (due.isNotEmpty) {
    final sum = due.fold(0.0, (s, b) => s + b.t.bal);
    l.add(head(Icons.account_balance_wallet_rounded, brown, 'డబ్బులు రావాల్సినవి', inrC(sum), '',
        [P('${teFrom(due.length)} నుండి మొత్తం ${_rs(sum)} రావాలి.', null, '${due.length} people have to pay ${sum.round()} rupees.')]));
    for (final b in due.take(60)) {
      l.add(who(b, red, amt: (inrC(b.t.bal), red), under: [if (b.promise.isNotEmpty) ('Date', longDate(b.promise), C.ink)], parts: [
        // the name and గారు in one breath
        P('${nm(b)} గారు ${_rs(b.t.bal)} ఇవ్వాలి.', null, '${nm(b)} has to pay ${b.t.bal.round()} rupees.'),
      ]));
    }
  }
  return l;
}

Future<void> welcomePopup(BuildContext context, {bool speak = true}) => showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'welcome',
      barrierColor: const Color(0x8C0A142D),
      transitionDuration: const Duration(milliseconds: 320),
      pageBuilder: (_, __, ___) => _Welcome(speak),
      transitionBuilder: (_, a, __, child) => FadeTransition(
        opacity: a,
        child: ScaleTransition(scale: Tween(begin: .92, end: 1.0).animate(CurvedAnimation(parent: a, curve: Curves.easeOutBack)), child: child),
      ),
    );

class _Welcome extends StatefulWidget {
  final bool speak;
  const _Welcome(this.speak);
  @override
  State<_Welcome> createState() => _WelcomeState();
}

class _WelcomeState extends State<_Welcome> with SingleTickerProviderStateMixin {
  final tts = FlutterTts();
  late final List<_Line> lines = _lines();
  late final AnimationController wave = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat();
  int cur = -1; // -1 = greeting
  final pages = PageController();
  int page = 0;
  /// The first line of each slide: deliveries, then the money to come.
  late final List<int> heads = [for (var i = 0; i < lines.length; i++) if (lines[i].head.isNotEmpty) i];
  int _pageOf(int i) {
    var p = 0;
    for (var k = 0; k < heads.length; k++) {
      if (heads[k] <= i) p = k;
    }
    return p;
  }

  final _keys = <int, GlobalKey>{};
  void _show(int i) {
    // the name that is read stays in sight
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final c = _keys[i]?.currentContext;
      if (c != null) Scrollable.ensureVisible(c, duration: const Duration(milliseconds: 350), alignment: .3);
    });
    final p = _pageOf(i);
    if (p != page && pages.hasClients) pages.animateToPage(p, duration: const Duration(milliseconds: 450), curve: Curves.easeOutCubic);
  }
  bool talking = false, alive = true;

  Timer? _turn;

  @override
  void initState() {
    super.initState();
    widget.speak ? _run() : cur = lines.length;
    // the slides also turn by themselves when nothing is spoken
    _turn = Timer.periodic(const Duration(seconds: 6), (_) {
      if (!mounted || talking || heads.length < 2 || !pages.hasClients) return;
      pages.animateToPage((page + 1) % heads.length, duration: const Duration(milliseconds: 450), curve: Curves.easeOutCubic);
    });
  }

  Future<void> _setup() => setupTts(tts);

  Future<void> _run() async {
    await _setup();
    if (!alive) return;
    setState(() {
      talking = true;
      cur = -1;
    });
    try {
      await playParts([const P('హాయ్ మణిరాజ్, వెల్కమ్.', 'hi', 'Hi Maniraj, welcome.')], tts, alive: () => alive);
      for (var i = 0; i < lines.length && alive; i++) {
        if (lines[i].parts.isEmpty) continue;
        setState(() => cur = i);
        _show(i); // the next slide comes by itself
        // the first slide in a woman's voice, the second in a man's
        await playParts(lines[i].parts, tts, alive: () => alive, male: _pageOf(i) == 1);
      }
    } catch (_) {}
    if (alive) {
      setState(() {
        talking = false;
        cur = lines.length;
      });
      // at the end: whom to call, said by voice
      if (mounted && dueBills().any((b) => b.cPhone.trim().isNotEmpty)) await askWhoToCall(context, dueBills());
    }
  }

  Future<void> _quiet() async {
    alive = false;
    await tts.stop();
    await stopClips();
    if (mounted) {
      setState(() {
        talking = false;
        cur = lines.length;
      });
    }
  }

  Future<void> _replay() async {
    alive = true;
    await tts.stop();
    await stopClips();
    _run();
  }

  @override
  void dispose() {
    alive = false;
    tts.stop();
    stopClips();
    _turn?.cancel();
    wave.dispose();
    pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final n = DateTime.now();
    return Center(
      child: Material(
        color: Colors.transparent,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 26),
          constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * .82, maxWidth: 480),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: const [BoxShadow(color: Color(0x40081A52), blurRadius: 30, offset: Offset(0, 14))],
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            // header
            Container(
              clipBehavior: Clip.hardEdge,
              padding: const EdgeInsets.fromLTRB(16, 16, 14, 16),
              // the deep blue of the home page, lighter at the top
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(bottom: BorderSide(color: Color(0xFFF1F3F6))),
              ),
              child: Stack(clipBehavior: Clip.none, children: [
                Row(children: [
                Container(
                  padding: const EdgeInsets.all(2),
                  decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFFDE2E2)),
                  child: const OwnerAvatar(size: 52, plain: true),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('Hi Maniraj',
                        style: TextStyle(fontSize: 21, height: 1.15, fontWeight: FontWeight.w700, letterSpacing: -.4, color: C.ink)),
                    const Text('Welcome',
                        style: TextStyle(fontSize: 15, height: 1.2, fontWeight: FontWeight.w500, color: C.ink)),
                    const SizedBox(height: 2),
                    Text('${_teDays[n.weekday - 1]}, ${n.day} ${_teMonths[n.month - 1]} ${n.year}',
                        style: const TextStyle(fontSize: 13, color: Color(0xFF64748B))),
                  ]),
                ),
                GestureDetector(
                  // the loudspeaker: a tap says everything once more, or makes it quiet
                  onTap: talking ? _quiet : _replay,
                  child: Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                        color: const Color(0xFFEEF3FC),
                        shape: BoxShape.circle,
                        border: Border.all(color: const Color(0xFFC9D6F0), width: .8)),
                    child: AnimatedBuilder(
                      animation: wave,
                      builder: (_, __) => Icon(
                          talking && wave.value > .5 ? Icons.volume_down_rounded : Icons.volume_up_rounded,
                          color: const Color(0xFF163A9E),
                          size: 24),
                    ),
                  ),
                ),
              ]),
              ]),
            ),
            // two slides: today's deliveries, then the money to come; each list one by one
            SizedBox(
              height: _slideHeight(context),
              child: PageView(
                controller: pages,
                onPageChanged: (p) => setState(() => page = p),
                children: [
                  for (final w in _sections())
                    SingleChildScrollView(padding: const EdgeInsets.fromLTRB(8, 8, 8, 2), child: w),
                ],
              ),
            ),
            if (heads.length > 1)
              Padding(
                padding: const EdgeInsets.only(top: 2, bottom: 2),
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  for (var k = 0; k < heads.length; k++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      width: k == page ? 20 : 7,
                      height: 7,
                      decoration: BoxDecoration(
                          color: k == page ? const Color(0xFF163A9E) : const Color(0xFFCBD5E1), borderRadius: BorderRadius.circular(9)),
                    ),
                ]),
              ),
            // one short row: the call by voice and the way home
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 12),
              child: Row(children: [
                if (dueBills().any((b) => b.cPhone.trim().isNotEmpty)) ...[
                  Expanded(
                    child: _barBtn(false, Icons.call_rounded, 'ఎవరికి కాల్?', () async {
                      alive = false; // the reminder is quiet while a name is asked
                      await tts.stop();
                      await stopClips();
                      if (mounted) await askWhoToCall(context, dueBills());
                    }),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(child: _barBtn(true, Icons.home_rounded, 'OK, Home', () => Navigator.pop(context))),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  /// [solid] deep blue with white letters; else white with blue letters and a thin line.
  Widget _barBtn(bool solid, IconData ic, String t, VoidCallback f) => SizedBox(
        height: 52,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: solid
                ? const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF1D47B8), Color(0xFF0C2670)])
                : null,
            color: solid ? null : Colors.white,
            border: solid ? null : Border.all(color: const Color(0xFFC9D6F0), width: .8),
          ),
          child: TextButton.icon(
            style: TextButton.styleFrom(
                foregroundColor: solid ? Colors.white : const Color(0xFF163A9E),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
            onPressed: f,
            icon: Icon(ic, size: 24),
            label: Text(t, maxLines: 1, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500)),
          ),
        ),
      );

  Widget _ring(double d) => IgnorePointer(
        child: Container(
          width: d,
          height: d,
          decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0x1AFFFFFF), width: 18)),
        ),
      );

  /// As tall as the longer slide, but never more than half the screen.
  double _slideHeight(BuildContext context) {
    var most = 1;
    for (var k = 0; k < heads.length; k++) {
      final end = k + 1 < heads.length ? heads[k + 1] : lines.length;
      final n = [for (var j = heads[k] + 1; j < end; j++) if (lines[j].person) j].length;
      if (n > most) most = n;
    }
    final h = 72.0 + most * 80;
    return h.clamp(150.0, MediaQuery.of(context).size.height * .5);
  }

  /// Each heading with its names in a box of its own.
  List<Widget> _sections() {
    final out = <Widget>[];
    for (var i = 0; i < lines.length; i++) {
      final l = lines[i];
      if (l.head.isEmpty) continue; // the names are taken with their heading; a line only spoken is not shown
      final rows = <int>[];
      for (var j = i + 1; j < lines.length && lines[j].head.isEmpty && lines[j].person; j++) {
        rows.add(j);
      }
      out.add(_box(i, rows));
    }
    return out;
  }

  Widget _box(int h, List<int> rows) {
    final l = lines[h], now = h == cur, count = l.head.trim();
    return Container(
      margin: const EdgeInsets.fromLTRB(2, 2, 2, 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(color: Color(0x170B2A6B), blurRadius: 14, offset: Offset(0, 4)),
          BoxShadow(color: Color(0x0A0B2A6B), blurRadius: 3, offset: Offset(0, 1)),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          child: Row(children: [
            _Coin(l.ic, l.c, 32),
            const SizedBox(width: 10),
            Expanded(
              child: Text.rich(TextSpan(children: l.show),
                  style: const TextStyle(fontSize: 15.5, height: 1.25, fontWeight: FontWeight.w600, color: Color(0xFFB91C1C))),
            ),
            if (now) ...[const Icon(Icons.volume_up_rounded, size: 18, color: Color(0xFF163A9E)), const SizedBox(width: 6)],
            if (count.isNotEmpty)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: const Color(0xFFF3F6FB), borderRadius: BorderRadius.circular(99)),
                child: Text(count, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: const Color(0xFFB91C1C))),
              ),
          ]),
        ),
        if (rows.isEmpty)
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 8, 16, 9),
            child: Row(children: [
              Icon(Icons.check_rounded, size: 18, color: Color(0xFF64748B)),
              SizedBox(width: 6),
              Text('ఏమీ లేవు', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: Color(0xFF64748B))),
            ]),
          ),
        for (final j in rows) _person(j),
      ]),
    );
  }

  /// A person: the name with the amount at its right; the day under it; then the call with the number.
  Widget _person(int i) {
    final l = lines[i], now = i == cur;
    return AnimatedContainer(
      key: _keys.putIfAbsent(i, () => GlobalKey()),
      duration: const Duration(milliseconds: 250),
      color: Colors.white, // always white; the speaker sign shows who is read
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
      foregroundDecoration: const BoxDecoration(border: Border(top: BorderSide(color: Color(0xFFEEF2F8)))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          // the man sign of the bills, without a round
          Image.asset('assets/img/nav_user.png', width: 18, height: 18, color: const Color(0xFF163A9E), filterQuality: FilterQuality.medium),
          const SizedBox(width: 10),
          Expanded(
            child: Text.rich(TextSpan(children: l.show),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 16, height: 1.25, fontWeight: FontWeight.w500, color: C.ink)),
          ),
          if (now) ...[const SizedBox(width: 6), Icon(Icons.volume_up_rounded, size: 18, color: Color(0xFF163A9E))],
          if (l.amt != null) ...[
            const SizedBox(width: 10),
            Text(l.amt!.$1, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: l.amt!.$2)),
          ],
        ]),
        for (final (_, v, c) in l.under)
          Padding(
            padding: const EdgeInsets.only(top: 4, left: 6),
            child: Row(children: [
              const Icon(Icons.calendar_month_outlined, size: 16, color: Color(0xFF64748B)),
              const SizedBox(width: 12),
              Text(v, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: c)),
            ]),
          ),
        if (l.phone.trim().isNotEmpty)
          InkWell(
            borderRadius: BorderRadius.circular(99),
            onTap: () => callNow(l.phone),
            child: Padding(
              padding: const EdgeInsets.only(top: 5, right: 10),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const _Coin(Icons.call_rounded, Color(0xFF163A9E), 28),
                const SizedBox(width: 9),
                Text(l.phone.trim(), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w400, color: C.ink, letterSpacing: .3)),
              ]),
            ),
          ),
      ]),
    );
  }
}

Future<void> setupTts(FlutterTts tts) async {
    try {
      try {
        final engines = await tts.getEngines;
        if (engines is List && engines.contains('com.google.android.tts')) {
          await tts.setEngine('com.google.android.tts');
        }
      } catch (_) {}
      await tts.awaitSpeakCompletion(true);
      try {
        final sp = await SharedPreferences.getInstance();
        // 29 Dec 2026: he wants Telugu; an older choice of English is set back once
        if (sp.getBool('voice_te') != true) {
          await sp.setBool('voice_te', true);
          await sp.setString('voice_lang', 'te');
          await sp.remove('tts_voice_te-IN');
        }
        voiceLang = sp.getString('voice_lang') ?? 'te';
      } catch (_) {}
      var lang = voiceLang == 'en' ? 'en-IN' : 'te-IN';
      final ok = await tts.isLanguageAvailable(lang);
      if (ok != true) lang = 'en-IN';
      await tts.setLanguage(lang);
      try {
        final vs = await tts.getVoices;
        if (vs is List) {
          final mine = vs
              .whereType<Map>()
              .where((v) => '${v['locale']}'.toLowerCase().replaceAll('_', '-') == lang.toLowerCase())
              .toList();
          int score(Map v) {
            final n = '${v['name']}'.toLowerCase();
            final g = '${v['gender'] ?? ''}'.toLowerCase();
            var sc = 0;
            if (g.contains('female') || n.contains('female')) sc += 100;
            if (g == 'male' || n.contains('-male') || n.endsWith('male') && !n.contains('female')) sc -= 100;
            if ('${v['network_required']}' == '1' || '${v['network_required']}' == 'true') sc += 15; // Google's online voices sound more like a person
            final q = int.tryParse('${v['quality'] ?? ''}') ?? 0;
            sc += q ~/ 50;
            return sc;
          }
          mine.sort((a, b) => score(b).compareTo(score(a)));
          if (mine.isNotEmpty) {
            await tts.setVoice({'name': '${mine.first['name']}', 'locale': '${mine.first['locale']}'});
          }
        }
      } catch (_) {}
      try {
        final sp = await SharedPreferences.getInstance();
        final sv = sp.getString('tts_voice_$lang');
        if (sv != null && sv.contains('|')) {
          final p = sv.split('|');
          await tts.setVoice({'name': p[0], 'locale': p[1]});
        }
      } catch (_) {}
      await tts.setSpeechRate(.42);
      await tts.setPitch(1.08);
      await tts.setVolume(1);
    } catch (_) {}
  }


final _voice = FlutterTts();
bool _voiceReady = false;

/// Speak a Telugu sentence (used for delivery-time reminders).
Future<void> speakParts(List<P> parts) async {
  if (!_voiceReady) {
    await setupTts(_voice);
    _voiceReady = true;
  }
  await playParts(parts, _voice);
}

Future<void> speakTe(String text, {bool phone = false}) async {
  if (!_voiceReady) {
    await setupTts(_voice);
    _voiceReady = true;
  }
  // the same Piper voice as the popup; the phone's voice only when Piper is not on
  final f = phone || voiceLang != 'te' ? null : await piperSpeech(text);
  if (f != null) {
    await playFile(f);
    return;
  }
  try {
    await _voice.speak(text);
  } catch (_) {}
}


/// Telugu (and Indian English) voices on this phone.
Future<List<Map<String, String>>> phoneVoices() async {
  final t = FlutterTts();
  try {
    final engines = await t.getEngines;
    if (engines is List && engines.contains('com.google.android.tts')) await t.setEngine('com.google.android.tts');
  } catch (_) {}
  final out = <Map<String, String>>[];
  try {
    final vs = await t.getVoices;
    if (vs is List) {
      for (final v in vs.whereType<Map>()) {
        final loc = '${v['locale']}'.toLowerCase().replaceAll('_', '-');
        if (loc == 'te-in' || loc == 'en-in') out.add({'name': '${v['name']}', 'locale': '${v['locale']}'});
      }
    }
  } catch (_) {}
  out.sort((a, b) => (a['locale']!.toLowerCase().startsWith('te') ? 0 : 1)
      .compareTo(b['locale']!.toLowerCase().startsWith('te') ? 0 : 1));
  return out;
}

Future<void> testVoice(Map<String, String> v) async {
  await _voice.stop();
  if (!_voiceReady) {
    await setupTts(_voice);
    _voiceReady = true;
  }
  await _voice.setVoice({'name': v['name']!, 'locale': v['locale']!});
  final te = v['locale']!.toLowerCase().startsWith('te');
  await _voice.speak(te ? 'హాయ్ మణిరాజ్, ఈరోజు మీరు రెండు డెలివరీలు ఇవ్వాలి.' : 'Hi Maniraj, today you have two deliveries.');
}

Future<void> saveVoice(Map<String, String> v) async {
  final sp = await SharedPreferences.getInstance();
  await sp.setString('tts_voice', '${v['name']}|${v['locale']}');
}

Future<String?> savedVoice() async => (await SharedPreferences.getInstance()).getString('tts_voice')?.split('|').first;

Future<void> voiceSheet(BuildContext context) async {
  final sp = await SharedPreferences.getInstance();
  var sel = sp.getString('voice_lang') ?? 'te';
  if (!context.mounted) return;
  await showModalBottomSheet(
    context: context,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (c) => StatefulBuilder(
      builder: (c, set) {
        Widget opt(String k, String title, String sample) => Container(
              margin: const EdgeInsets.fromLTRB(16, 6, 16, 6),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: sel == k ? C.v : const Color(0xFFD5DCE6), width: sel == k ? 1.6 : 1),
              ),
              child: ListTile(
                onTap: () async {
                  await sp.setString('voice_lang', k);
                  voiceLang = k;
                  _voiceReady = false;
                  set(() => sel = k);
                  speakTe(sample, phone: true);
                },
                leading: Icon(sel == k ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                    color: sel == k ? C.v : C.mute),
                title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
                trailing: IconButton(
                  icon: const Icon(Icons.play_circle_outline_rounded, color: C.v, size: 30),
                  onPressed: () async {
                    await sp.setString('voice_lang', k);
                    voiceLang = k;
                    _voiceReady = false;
                    set(() => sel = k);
                    speakTe(sample, phone: true);
                  },
                ),
              ),
            );
        return SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(18, 18, 18, 6),
              child: Text('Voice language', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Color(0xFF111827))),
            ),
            opt('te', 'Telugu', 'హాయ్ మణిరాజ్, ఈరోజు మీరు రెండు డెలివరీలు ఇవ్వాలి.'),
            opt('en', 'English', 'Hi Maniraj, you have two deliveries today.'),
            const SizedBox(height: 12),
          ]),
        );
      },
    ),
  );
}

/// One look for every icon of the popup: a deep round coin with a white picture,
/// a fine white ring and a pale rim of the same colour.
class _Coin extends StatelessWidget {
  final IconData ic;
  final Color c;
  final double d;
  const _Coin(this.ic, this.c, this.d);
  @override
  Widget build(BuildContext context) => Container(
        width: d,
        height: d,
        padding: const EdgeInsets.all(1.5),
        decoration: BoxDecoration(shape: BoxShape.circle, color: Color.lerp(c, Colors.white, .72)),
        child: Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: c,
            border: Border.all(color: Colors.white, width: d > 36 ? 2.2 : 1.8),
          ),
          child: Icon(ic, size: d * .48, color: Colors.white),
        ),
      );
}

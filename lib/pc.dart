import 'dart:math';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import 'avatar.dart';
import 'biz.dart';
import 'cbill.dart';
import 'data.dart';
import 'editor.dart';
import 'login.dart';
import 'printing.dart';
import 'screens.dart';
import 'sheets.dart';
import 'staff.dart' show longDay;
import 'ui.dart';
import 'workers.dart';

/// The shop as a website for a computer: a menu at the left, wide pages at the right.
/// The phone app does not use any of this.
bool pcTest = false; // a page test makes the pictures without a browser
final pcOpen = ValueNotifier(false); // the menu is on the screen
final pcNav = GlobalKey<NavigatorState>();

bool pcWide(BuildContext c) {
  MediaQuery.sizeOf(c); // looks again when the window changes
  final v = View.of(c);
  return (kIsWeb || pcTest) && v.physicalSize.width / v.devicePixelRatio >= 1000;
}

const _ink2 = Color(0xFF475569), _red = Color(0xFFB91C1C), _green = Color(0xFF116631), _blue = Color(0xFF163A9E);

/// The login of the website: the shop at the left, the form at the right.
class PcFront extends StatelessWidget {
  final Widget child;
  final bool open; // the shop itself: the whole width is its own
  const PcFront(this.child, {super.key, this.open = false});
  @override
  Widget build(BuildContext context) {
    final q = MediaQuery.of(context), w = open ? q.size.width : min(620.0, q.size.width * .46);
    return Row(textDirection: TextDirection.ltr, children: [
      SizedBox(
        width: q.size.width - w,
        child: open ? null : DecoratedBox(
          decoration: const BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF1A43AE), Color(0xFF0F2A78), Color(0xFF051238)])),
          child: Material(
            type: MaterialType.transparency,
            child: Padding(
              padding: const EdgeInsets.all(48),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Image.asset('assets/img/splash_logo.png', height: 56, fit: BoxFit.contain),
                const Spacer(),
                const Text('Maniraj Flex Printing',
                    style: TextStyle(fontSize: 42, height: 1.15, fontWeight: FontWeight.w800, letterSpacing: -1, color: Colors.white)),
                const SizedBox(height: 14),
                const Text('Bills, balance, printing and staff in one place.',
                    style: TextStyle(fontSize: 18, height: 1.5, color: Color(0xFFD5DFF7))),
                const SizedBox(height: 30),
                for (final (ic, t) in [
                  (Icons.receipt_long_outlined, 'Make and print bills'),
                  (Icons.account_balance_wallet_outlined, 'See who has to pay'),
                  (Icons.sync_rounded, 'The same bills on the phone and the PC'),
                ])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Row(children: [
                      Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(color: const Color(0x24FFFFFF), borderRadius: BorderRadius.circular(12)),
                          child: Icon(ic, size: 21, color: Colors.white)),
                      const SizedBox(width: 14),
                      Flexible(child: Text(t, style: const TextStyle(fontSize: 16, color: Colors.white))),
                    ]),
                  ),
                const Spacer(),
              ]),
            ),
          ),
        ),
      ),
      SizedBox(width: w, child: ClipRect(child: MediaQuery(data: q.copyWith(size: Size(w, q.size.height)), child: child))),
    ]);
  }
}

/// Pages made for the phone stand as a panel in the middle; the wide ones fill the place.
class _PcRoutes extends PageTransitionsBuilder {
  const _PcRoutes();
  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext context, Animation<double> a, Animation<double> s, Widget child) {
    final page = route.settings.name == 'wide'
        ? child
        : LayoutBuilder(builder: (context, c) {
            final w = min(940.0, c.maxWidth - 48), h = c.maxHeight - 48;
            return Center(
              child: Container(
                width: w,
                height: h,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                    color: C.bg,
                    borderRadius: BorderRadius.circular(22),
                    boxShadow: const [BoxShadow(color: Color(0x240B2A6B), blurRadius: 30, offset: Offset(0, 10))]),
                child: MediaQuery(data: MediaQuery.of(context).copyWith(size: Size(w, h)), child: child),
              ),
            );
          });
    return ColoredBox(
        color: const Color(0xFFEFF3FA), child: FadeTransition(opacity: CurvedAnimation(parent: a, curve: Curves.easeOut), child: page));
  }
}

const _places = [
  ('Dashboard', Icons.dashboard_outlined),
  ('Bills', Icons.receipt_long_outlined),
  ('Due', Icons.account_balance_wallet_outlined),
  ('C BILL-Work', Icons.account_balance_outlined),
  ('Office Staff', Icons.groups_outlined),
  ('Business', Icons.business_center_outlined),
  ('Printing', Icons.print_outlined),
  ('Statement', Icons.description_outlined),
  ('Profile', Icons.person_outline_rounded),
];

class PcShell extends StatefulWidget {
  const PcShell({super.key});
  @override
  State<PcShell> createState() => _PcShellState();
}

class _PcShellState extends State<PcShell> {
  int at = 0;
  int _run = 0;
  bool ready = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      pcOpen.value = true; // first the whole width, then the page
      setState(() => ready = true);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.addPostFrameCallback((_) => pcOpen.value = false);
    super.dispose();
  }

  Widget _page(int i) => switch (i) {
        1 => const PcBills(),
        2 => const PcBills(due: true),
        3 => const CBillPage(),
        4 => const WorkersPage(),
        5 => const BusinessPage(),
        6 => const PrintingPage(),
        7 => const StatementPage(),
        _ => Scaffold(backgroundColor: C.bg, body: ProfileTab(onBack: () => go(0))),
      };

  Future<void> go(int i) async {
    final nav = pcNav.currentState!;
    final me = ++_run;
    nav.popUntil((r) => r.isFirst);
    setState(() => at = i);
    if (i == 0) return;
    await nav.push(MaterialPageRoute(settings: RouteSettings(name: i <= 2 ? 'wide' : 'panel'), builder: (_) => _page(i)));
    if (mounted && me == _run) setState(() => at = 0); // came back with the arrow
  }

  @override
  Widget build(BuildContext context) => !ready ? const ColoredBox(color: Color(0xFFEFF3FA)) : Scaffold(
        backgroundColor: const Color(0xFFEFF3FA),
        body: Row(children: [
          Container(
            width: 236,
            decoration: const BoxDecoration(
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF15399A), Color(0xFF0C2468), Color(0xFF051238)])),
            child: Material(
              type: MaterialType.transparency,
              child: ListView(padding: const EdgeInsets.fromLTRB(14, 24, 14, 18), children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Align(alignment: Alignment.centerLeft, child: Image.asset('assets/img/splash_logo.png', height: 44, fit: BoxFit.contain)),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  height: 46,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                        backgroundColor: Colors.white, foregroundColor: _blue, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13))),
                    onPressed: () => openEditor(pcNav.currentContext!),
                    icon: const Icon(Icons.add_rounded, size: 21),
                    label: const Text('New Bill', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                  ),
                ),
                const SizedBox(height: 18),
                for (var i = 0; i < _places.length; i++) _item(i),
              ]),
            ),
          ),
          Expanded(
            child: Theme(
              data: Theme.of(context).copyWith(
                  pageTransitionsTheme: PageTransitionsTheme(builders: {for (final p in TargetPlatform.values) p: const _PcRoutes()})),
              child: ClipRect(
                child: Navigator(
                  key: pcNav,
                  observers: [HeroController()],
                  onGenerateRoute: (_) => MaterialPageRoute(settings: const RouteSettings(name: 'wide'), builder: (_) => PcHome(go: go)),
                ),
              ),
            ),
          ),
        ]),
      );

  Widget _item(int i) {
    final (t, ic) = _places[i];
    final on = at == i;
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: Material(
        color: on ? const Color(0x2EFFFFFF) : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          hoverColor: const Color(0x17FFFFFF),
          onTap: () => go(i),
          child: SizedBox(
            height: 44,
            child: Row(children: [
              const SizedBox(width: 13),
              Icon(ic, size: 20, color: on ? Colors.white : const Color(0xFFC6D3F2)),
              const SizedBox(width: 13),
              Text(t, style: TextStyle(fontSize: 14.5, fontWeight: on ? FontWeight.w600 : FontWeight.w500, color: on ? Colors.white : const Color(0xFFD9E2F7))),
            ]),
          ),
        ),
      ),
    );
  }
}

Widget _box(Widget child, {EdgeInsets pad = const EdgeInsets.all(20)}) => Container(decoration: homeBox, padding: pad, child: child);

Widget _h(String t, [Widget? end]) => Row(children: [
      Expanded(child: Text(t, style: const TextStyle(fontSize: 17, height: 1.25, fontWeight: FontWeight.w600, letterSpacing: -.2, color: C.ink))),
      if (end != null) end,
    ]);

/// The first page of the website.
class PcHome extends StatefulWidget {
  final void Function(int) go;
  const PcHome({super.key, required this.go});
  @override
  State<PcHome> createState() => _PcHomeState();
}

class _PcHomeState extends State<PcHome> {
  String mv = todayStr().substring(0, 7);

  void _shift(int d) => setState(() => mv = ymd(DateTime(int.parse(mv.substring(0, 4)), int.parse(mv.substring(5, 7)) + d, 1)).substring(0, 7));

  Widget _kpi(String t, String v, Color c, Color bg, IconData ic) => _box(
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500, color: _ink2)),
              const SizedBox(height: 7),
              FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(v, style: TextStyle(fontSize: 27, height: 1.15, fontWeight: FontWeight.w800, letterSpacing: -.4, color: c))),
            ]),
          ),
          const SizedBox(width: 10),
          Container(
              width: 48, height: 48, decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(15)), child: Icon(ic, size: 24, color: c)),
        ]),
      );

  Widget _tile(IconData ic, String t, String v, Color c, Color bg, VoidCallback f) => Container(
        decoration: homeBox,
        clipBehavior: Clip.antiAlias,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            hoverColor: const Color(0x080B2A6B),
            onTap: f,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 15, 14, 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                    width: 38, height: 38, decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)), child: Icon(ic, size: 21, color: c)),
                const Spacer(),
                Text(t, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500, color: C.ink)),
                const SizedBox(height: 4),
                FittedBox(fit: BoxFit.scaleDown, child: Text(v, style: TextStyle(fontSize: 19, height: 1.2, fontWeight: FontWeight.w700, color: c))),
              ]),
            ),
          ),
        ),
      );

  /// What was billed in every month of the year.
  Widget _year(int y) {
    final v = List.filled(12, 0.0);
    for (final b in st.bills) {
      if (!b.estimate && b.billDate.startsWith('$y-')) v[int.parse(b.billDate.substring(5, 7)) - 1] += b.t.grand;
    }
    final top = max(1.0, v.reduce(max)), now = int.parse(mv.substring(5, 7)) - 1;
    return _box(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _h('Billed in $y', Text(inrC(v.fold(0.0, (a, b) => a + b)), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: C.ink))),
      const SizedBox(height: 14),
      Expanded(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (var i = 0; i < 12; i++)
            Expanded(
              child: Tooltip(
                message: '${monFull[i]} : ${inrC(v[i])}',
                child: Column(children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: FractionallySizedBox(
                        heightFactor: v[i] <= 0 ? .02 : max(.05, v[i] / top),
                        child: Container(
                          width: 18,
                          decoration: BoxDecoration(
                              color: v[i] <= 0 ? const Color(0xFFE2E8F3) : i == now ? _blue : const Color(0xFFA9C1F5),
                              borderRadius: const BorderRadius.vertical(top: Radius.circular(5))),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 7),
                  Text(monShort[i], style: TextStyle(fontSize: 11.5, fontWeight: i == now ? FontWeight.w700 : FontWeight.w400, color: i == now ? C.ink : _ink2)),
                ]),
              ),
            ),
        ]),
      ),
    ]));
  }

  @override
  Widget build(BuildContext context) => Material(
        color: const Color(0xFFEFF3FA),
        child: ListenableBuilder(
          listenable: Listenable.merge([Store.i, bz, ws]),
          builder: (context, _) {
            final y = int.parse(mv.substring(0, 4)), m = int.parse(mv.substring(5, 7)), t = todayStr();
            final ms = st.bills.where((b) => b.billDate.startsWith(mv)).toList();
            var tot = 0.0, rec = 0.0, bal = 0.0;
            for (final b in ms) {
              final x = b.t;
              tot += x.grand;
              rec += min(x.paid, x.grand);
              bal += x.bal;
            }
            final pc = tot > 0 ? (rec / tot).clamp(0.0, 1.0) : 0.0;
            final done = ms.where((b) => b.done).toList(), pend = ms.where((b) => !b.done).toList(), owe = ms.where((b) => b.t.bal > 0).toList();
            final cust = ms.where((b) => b.cName.trim().isNotEmpty).map((b) => b.custKey).toSet().length;
            final name = '${monFull[m - 1]} $y';
            final last = st.sorted(st.bills).take(7).toList();
            final due = st.bills.where((b) => b.t.bal > 0).toList()
              ..sort((a, b) => (a.promise.isEmpty ? '9999' : a.promise).compareTo(b.promise.isEmpty ? '9999' : b.promise));
            final who = st.shop.owner.trim().isEmpty ? 'Maniraj' : neat(st.shop.owner.trim());
            return LayoutBuilder(builder: (context, c) {
              const g = 16.0;
              final w = min(1360.0, c.maxWidth) - 56, wide = w >= 1060;
              final rows = [
                    [
                      _tile(Icons.receipt_long_outlined, 'All Bills', '${ms.length}', const Color(0xFF0E7490), const Color(0xFFE6F7FB),
                          () => monthBillsSheet(context, 'All Bills', name, ms)),
                      _tile(Icons.local_shipping_outlined, 'Delivered', '${done.length}', const Color(0xFFA16207), const Color(0xFFFFF4D6),
                          () => monthBillsSheet(context, 'Delivered', name, done)),
                      _tile(Icons.handyman_outlined, 'Pending', '${pend.length}', C.v, const Color(0xFFE8EFFF), () => workSheet(context, month: mv, name: name)),
                    ],
                    [
                      _tile(Icons.groups_outlined, 'Customers', '$cust', const Color(0xFF5B3FD1), const Color(0xFFF1ECFF),
                          () => customersSheet(context, month: mv, name: name)),
                      _tile(Icons.payments_outlined, 'Collected', inrC(rec), C.ok, const Color(0xFFE6F6EC),
                          () => monthBillsSheet(context, 'Collected', name, ms.where((b) => b.t.paid > 0).toList(), money: 'paid')),
                      _tile(Icons.currency_rupee_rounded, 'Balance', inrC(bal), _red, const Color(0xFFFDE8E8),
                          () => monthBillsSheet(context, 'Balance', name, owe, money: 'bal')),
                    ],
              ];
              final tiles = SizedBox(
                height: 284,
                child: Column(children: [
                  for (var r = 0; r < 2; r++) ...[
                    if (r > 0) const SizedBox(height: 12),
                    Expanded(
                      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        for (var i = 0; i < 3; i++) ...[if (i > 0) const SizedBox(width: 12), Expanded(child: rows[r][i])],
                      ]),
                    ),
                  ],
                ]),
              );
              return ListView(children: [
                Center(
                  child: SizedBox(
                    width: w,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      const SizedBox(height: 24),
                      Row(children: [
                        const OwnerAvatar(size: 50),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('Hi $who', style: const TextStyle(fontSize: 25, height: 1.2, fontWeight: FontWeight.w700, letterSpacing: -.5, color: C.ink)),
                            const SizedBox(height: 2),
                            Text(longDay(), style: const TextStyle(fontSize: 14, color: _ink2)),
                          ]),
                        ),
                        const SavedSign(onWhite: true),
                        const SizedBox(width: 12),
                        MonthPick(
                          label: y == DateTime.now().year ? monFull[m - 1] : '${monShort[m - 1]} $y',
                          onPrev: () => _shift(-1),
                          onNext: mv.compareTo(t.substring(0, 7)) < 0 ? () => _shift(1) : null,
                        ),
                      ]),
                      const SizedBox(height: 20),
                      Row(children: [
                        Expanded(child: _kpi('Total Billed', inrC(tot), C.ink, const Color(0xFFE8EFFF), Icons.receipt_long_outlined)),
                        const SizedBox(width: g),
                        Expanded(child: _kpi('Received', inrC(rec), _green, const Color(0xFFE6F6EC), Icons.payments_outlined)),
                        const SizedBox(width: g),
                        Expanded(child: _kpi('Due', inrC(bal), _red, const Color(0xFFFDE8E8), Icons.account_balance_wallet_outlined)),
                        const SizedBox(width: g),
                        Expanded(
                          child: _box(
                            Row(children: [
                              Expanded(
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  const Text('Collected', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500, color: _ink2)),
                                  const SizedBox(height: 7),
                                  Text('${(pc * 100).round()}%',
                                      style: const TextStyle(fontSize: 27, height: 1.15, fontWeight: FontWeight.w800, letterSpacing: -.4, color: _green)),
                                ]),
                              ),
                              SizedBox(
                                width: 48,
                                height: 48,
                                child: CircularProgressIndicator(
                                    value: pc,
                                    strokeWidth: 7,
                                    strokeAlign: BorderSide.strokeAlignInside,
                                    strokeCap: StrokeCap.round,
                                    backgroundColor: const Color(0xFFE6ECF7),
                                    valueColor: const AlwaysStoppedAnimation(Color(0xFF198644))),
                              ),
                            ]),
                          ),
                        ),
                      ]),
                      const SizedBox(height: g),
                      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const SizedBox(width: 262, height: 284, child: CBillHome()),
                        const SizedBox(width: g),
                        Expanded(flex: 10, child: tiles),
                        if (wide) ...[const SizedBox(width: g), Expanded(flex: 9, child: SizedBox(height: 284, child: _year(y)))],
                      ]),
                      if (!wide) ...[const SizedBox(height: g), SizedBox(height: 250, child: _year(y))],
                      const SizedBox(height: g),
                      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Expanded(
                          flex: 19,
                          child: _box(
                              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                                Padding(
                                    padding: const EdgeInsets.fromLTRB(20, 14, 12, 8),
                                    child: _h('Recent Bills', TextButton(onPressed: () => widget.go(1), child: const Text('See all')))),
                                _Table(last, small: true),
                              ]),
                              pad: const EdgeInsets.only(bottom: 8)),
                        ),
                        const SizedBox(width: g),
                        Expanded(
                          flex: 9,
                          child: _box(
                              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                                Padding(
                                    padding: const EdgeInsets.fromLTRB(20, 14, 12, 8),
                                    child: _h('Balance to collect', TextButton(onPressed: () => widget.go(2), child: const Text('See all')))),
                                if (due.isEmpty)
                                  const Padding(padding: EdgeInsets.fromLTRB(20, 14, 20, 24), child: Text('All money is collected', style: TextStyle(color: _ink2)))
                                else
                                  for (final b in due.take(6))
                                    InkWell(
                                      hoverColor: const Color(0xFFF5F8FE),
                                      onTap: () => openEditor(context, bill: b, view: true),
                                      child: Padding(
                                        padding: const EdgeInsets.fromLTRB(20, 9, 20, 9),
                                        child: Row(children: [
                                          Expanded(
                                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                              Text(b.cName.isEmpty ? 'No name' : b.cName,
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: const TextStyle(fontSize: 14.5, height: 1.3, fontWeight: FontWeight.w600, color: C.ink)),
                                              Text(b.promise.isEmpty ? b.cPhone : 'Date : ${longDate(b.promise)}',
                                                  style: TextStyle(
                                                      fontSize: 12.5,
                                                      height: 1.4,
                                                      color: b.promise.isNotEmpty && b.promise.compareTo(t) < 0 ? _red : _ink2)),
                                            ]),
                                          ),
                                          const SizedBox(width: 10),
                                          Text(inrC(b.t.bal), style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: _red)),
                                        ]),
                                      ),
                                    ),
                              ]),
                              pad: const EdgeInsets.only(bottom: 10)),
                        ),
                      ]),
                      const SizedBox(height: 28),
                    ]),
                  ),
                ),
              ]);
            });
          },
        ),
      );
}

/// Bills one under the other, with a name over every column. A tap opens the bill as it is printed.
class _Table extends StatelessWidget {
  final List<Bill> l;
  final bool small, due;
  const _Table(this.l, {this.small = false, this.due = false});

  static const _hs = TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: _ink2);

  Widget _line(List<(int, Widget, bool)> cells) => Row(children: [
        for (final (f, w, right) in cells)
          Expanded(flex: f, child: Padding(padding: const EdgeInsets.only(right: 10), child: Align(alignment: right ? Alignment.centerRight : Alignment.centerLeft, child: w))),
      ]);

  @override
  Widget build(BuildContext context) {
    Text c(String t, {Color col = C.ink, FontWeight w = FontWeight.w500}) =>
        Text(t, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, height: 1.3, fontWeight: w, color: col));
    final t = todayStr();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
        color: const Color(0xFFF4F7FC),
        padding: const EdgeInsets.fromLTRB(20, 10, 10, 10),
        child: _line([
          (5, const Text('Bill No', style: _hs), false),
          (8, const Text('Date', style: _hs), false),
          (14, const Text('Customer', style: _hs), false),
          if (!small) (9, const Text('Mobile', style: _hs), false),
          (8, const Text('Total', style: _hs), true),
          if (!small) (8, const Text('Paid', style: _hs), true),
          (8, const Text('Balance', style: _hs), true),
          if (due) (9, const Text('Pay date', style: _hs), false) else (8, const Text('Work', style: _hs), false),
          if (!small) (6, const Text('', style: _hs), true),
        ]),
      ),
      if (l.isEmpty) const Padding(padding: EdgeInsets.all(30), child: Text('No bills', textAlign: TextAlign.center, style: TextStyle(fontSize: 15, color: _ink2))),
      for (final b in l)
        Container(
          decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFEDF1F8)))),
          child: InkWell(
            hoverColor: const Color(0xFFF5F8FE),
            onTap: () => openEditor(context, bill: b, view: true),
            child: Padding(
              padding: EdgeInsets.fromLTRB(20, small ? 10 : 8, 10, small ? 10 : 8),
              child: _line([
                (5, c(b.billNo, col: C.v, w: FontWeight.w600), false),
                (8, c(b.billDate.isEmpty ? '' : longDate(b.billDate)), false),
                (14, c(b.cName.isEmpty ? 'No name' : b.cName, w: FontWeight.w600), false),
                if (!small) (9, c(b.cPhone), false),
                (8, c(inrC(b.t.grand), w: FontWeight.w600), true),
                if (!small) (8, c(inrC(b.t.paid), col: _green), true),
                (8, c(inrC(b.t.bal), col: b.t.bal > 0 ? _red : _green, w: FontWeight.w600), true),
                if (due)
                  (9, c(b.promise.isEmpty ? 'Not set' : longDate(b.promise), col: b.promise.isNotEmpty && b.promise.compareTo(t) < 0 ? _red : C.ink), false)
                else
                  (8, b.done ? Chip2.paid('Completed') : Chip2.pend('Pending'), false),
                if (!small)
                  (
                    6,
                    Row(mainAxisSize: MainAxisSize.min, children: [
                      if (b.t.bal > 0)
                        IconButton(
                            tooltip: 'Add payment',
                            visualDensity: VisualDensity.compact,
                            onPressed: () => paySheet(context, b),
                            icon: const Icon(Icons.add_card_rounded, size: 19, color: _blue)),
                      IconButton(
                          tooltip: 'Edit',
                          visualDensity: VisualDensity.compact,
                          onPressed: () => openEditor(context, bill: b),
                          icon: const Icon(Icons.edit_outlined, size: 19, color: _blue)),
                    ]),
                    true
                  ),
              ]),
            ),
          ),
        ),
    ]);
  }
}

/// All bills, or the ones with a balance.
class PcBills extends StatefulWidget {
  final bool due;
  const PcBills({super.key, this.due = false});
  @override
  State<PcBills> createState() => _PcBillsState();
}

class _PcBillsState extends State<PcBills> {
  int yr = DateTime.now().year, show = 60;
  String q = '', f = 'All';

  @override
  Widget build(BuildContext context) => Material(
        color: const Color(0xFFEFF3FA),
        child: ListenableBuilder(
          listenable: Store.i,
          builder: (context, _) {
            final qq = q.trim().toLowerCase();
            bool hit(Bill b) => qq.isEmpty || '${b.cName} ${b.cPhone} ${b.billNo}'.toLowerCase().contains(qq);
            final all = widget.due ? st.bills.where((b) => b.t.bal > 0).toList() : st.bills.where((b) => b.billDate.startsWith('$yr')).toList();
            var l = all
                .where((b) =>
                    hit(b) && switch (f) { 'Pending' => !b.done, 'Delivered' => b.done, 'Balance' => b.t.bal > 0, _ => true })
                .toList();
            if (widget.due) {
              l.sort((a, b) => (a.promise.isEmpty ? '9999' : a.promise).compareTo(b.promise.isEmpty ? '9999' : b.promise));
            } else {
              l = st.sorted(l);
            }
            double sum(double Function(Totals) g) => l.fold(0.0, (s, b) => s + g(b.t));
            return ListView(children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1360),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(28, 26, 28, 28),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Row(children: [
                        Expanded(
                            child: Text(widget.due ? 'Due' : 'Bills',
                                style: const TextStyle(fontSize: 25, height: 1.2, fontWeight: FontWeight.w700, letterSpacing: -.5, color: C.ink))),
                        SizedBox(
                          width: 340,
                          child: TextField(
                            onChanged: (v) => setState(() => q = v),
                            autocorrect: false,
                            enableSuggestions: false,
                            decoration: const InputDecoration(hintText: 'Search name, mobile or bill no.', prefixIcon: Icon(Icons.search_rounded, color: _ink2)),
                          ),
                        ),
                      ]),
                      const SizedBox(height: 18),
                      if (!widget.due)
                        for (final d in st.drafts)
                          Container(
                            margin: const EdgeInsets.only(bottom: 14),
                            padding: const EdgeInsets.fromLTRB(20, 10, 12, 10),
                            decoration: BoxDecoration(color: const Color(0xFFFFFBEB), borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFFF5D67A))),
                            child: Row(children: [
                              const Text('Unfinished bill', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: C.ink)),
                              const SizedBox(width: 16),
                              Expanded(
                                  child: Text('${d.bill.cName.trim().isEmpty ? 'No name yet' : d.bill.cName}  ·  ${inrC(d.bill.t.grand)}',
                                      maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, color: C.ink))),
                              TextButton(onPressed: () => openDraft(context, d), child: const Text('Continue')),
                            ]),
                          ),
                      Row(children: [
                        for (final (t, v, c) in [
                          ('Bills', '${l.length}', C.ink),
                          ('Total Billed', inrC(sum((t) => t.grand)), C.ink),
                          ('Received', inrC(sum((t) => min(t.paid, t.grand))), _green),
                          ('Balance', inrC(sum((t) => t.bal)), _red),
                        ]) ...[
                          if (t != 'Bills') const SizedBox(width: 14),
                          Expanded(
                            child: _box(
                                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Text(t, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: _ink2)),
                                  const SizedBox(height: 5),
                                  FittedBox(fit: BoxFit.scaleDown, child: Text(v, style: TextStyle(fontSize: 21, height: 1.2, fontWeight: FontWeight.w700, color: c))),
                                ]),
                                pad: const EdgeInsets.fromLTRB(18, 14, 18, 15)),
                          ),
                        ],
                      ]),
                      const SizedBox(height: 16),
                      _box(
                          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                            if (!widget.due)
                              Padding(
                                padding: const EdgeInsets.fromLTRB(20, 14, 16, 12),
                                child: Row(children: [
                                  for (final x in ['All', 'Pending', 'Delivered', 'Balance'])
                                    Padding(
                                      padding: const EdgeInsets.only(right: 8),
                                      child: Material(
                                        color: f == x ? _blue : const Color(0xFFF0F4FB),
                                        borderRadius: BorderRadius.circular(99),
                                        child: InkWell(
                                          borderRadius: BorderRadius.circular(99),
                                          onTap: () => setState(() => f = x),
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 9),
                                            child: Text(x,
                                                style: TextStyle(fontSize: 13.5, height: 1.2, fontWeight: FontWeight.w600, color: f == x ? Colors.white : C.ink)),
                                          ),
                                        ),
                                      ),
                                    ),
                                  const Spacer(),
                                  MonthPick(
                                      label: '$yr',
                                      onPrev: () => setState(() => yr--),
                                      onNext: yr < DateTime.now().year ? () => setState(() => yr++) : null),
                                ]),
                              )
                            else
                              const SizedBox(height: 12),
                            _Table(l.take(show).toList(), due: widget.due),
                            if (l.length > show)
                              TextButton(onPressed: () => setState(() => show += 100), child: Text('Show more (${l.length - show})')),
                          ]),
                          pad: const EdgeInsets.only(bottom: 12)),
                    ]),
                  ),
                ),
              ),
            ]);
          },
        ),
      );
}

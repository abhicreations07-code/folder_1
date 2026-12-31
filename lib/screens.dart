import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'avatar.dart';
import 'cbill.dart';
import 'cloud.dart';
import 'lock.dart';
import 'login.dart';
import 'data.dart';
import 'printing.dart';
import 'editor.dart';
import 'sheets.dart';
import 'staff.dart';
import 'ui.dart';
import 'voicecall.dart';
import 'update.dart';
import 'welcome.dart';
import 'piper.dart' show piperSheet;
import 'clips.dart';
import 'workers.dart';
import 'biz.dart';

/* ---------------- HOME ---------------- */
/// Brings what the other phones and the staff did, and saves what is here.
Future<void> refreshAll(BuildContext context) async {
  await Future.wait([cloud.sync(), Future.delayed(const Duration(milliseconds: 700))]);
  if (context.mounted) {
    if (cloud.owner && cloud.problem != null) {
      toast(context, cloud.problem!.msg);
    } else {
      toast(context, 'Updated', color: const Color(0xFF15803D)); // the long bar, in green
    }
  }
}

/// The blue behind the time, the name and the upper half of the white box on the home page.
const homeBlue = Color(0xFF173FA6), homeBlue2 = Color(0xFF0C2670);

class HomeTab extends StatefulWidget {
  final void Function(int) goTab;
  final Widget? header;
  const HomeTab({super.key, required this.goTab, this.header});
  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  String mv = todayStr().substring(0, 7);
  final _sc = ScrollController();
  /// 0: the page is at its top; 1: it has gone up under the name row.
  double get _up => _sc.hasClients ? ((_sc.offset - 36) / 16).clamp(0.0, 1.0) : 0;
  @override
  void dispose() {
    _sc.dispose();
    super.dispose();
  }

  void _shift(int d) {
    final y = int.parse(mv.substring(0, 4)), m = int.parse(mv.substring(5, 7));
    final n = DateTime(y, m + d, 1);
    setState(() => mv = ymd(n).substring(0, 7));
  }

  @override
  Widget build(BuildContext context) {
    final t = todayStr();
    final y = int.parse(mv.substring(0, 4)), m = int.parse(mv.substring(5, 7));
    final ms = st.bills.where((b) => b.billDate.startsWith(mv)).toList();
    var tot = 0.0, rec = 0.0, bal = 0.0;
    final ppl = <String>{};
    for (final b in ms) {
      final x = b.t;
      tot += x.grand;
      rec += min(x.paid, x.grand);
      bal += x.bal;
      if (x.bal > 0) ppl.add(b.custKey);
    }
    final pc = tot > 0 ? (rec / tot).clamp(0.0, 1.0) : 0.0;
    final days = List.generate(7, (i) => addDays(t, i - 6));
    final vals = days.map((d) => st.bills.where((b) => b.billDate == d).fold<double>(0, (s, b) => s + b.t.grand)).toList();
    final mx = max(1.0, vals.fold<double>(0, (a, b) => max(a, b)));
    // The six boxes below belong to the chosen month only.
    final mDone = ms.where((b) => b.done).toList();
    final mPend = ms.where((b) => !b.done).toList();
    final mDue = ms.where((b) => b.t.bal > 0).toList();
    final mCust = ms.where((b) => b.cName.trim().isNotEmpty).map((b) => b.custKey).toSet().length;
    final urgent = mPend.any((b) => !b.estimate && b.dDate.isNotEmpty && b.dDate.compareTo(t) <= 0);
    final broken = mDue.any((b) => b.promise.isNotEmpty && b.promise.compareTo(t) < 0);
    final monthName = '${monFull[m - 1]} $y';
    final recent = st.sorted(st.bills).take(3).toList();

    final topCard = Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: const [BoxShadow(color: Color(0x260B2A6B), blurRadius: 20, offset: Offset(0, 8))],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: Stack(children: [
                Column(children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('${monFull[m - 1]} · Total Billed',
                              style: const TextStyle(fontSize: 13, height: 1.3, fontWeight: FontWeight.w500, color: Color(0xFF475569))),
                          const SizedBox(height: 2),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(inrC(tot),
                                style: const TextStyle(fontSize: 26, height: 1.2, fontWeight: FontWeight.w800, color: C.ink)),
                          ),
                          // a thin line under the amount
                          Container(
                            height: 1,
                            width: 150,
                            margin: const EdgeInsets.only(top: 9, bottom: 9),
                            decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFFC3D0E6), Color(0x33C3D0E6)])),
                          ),
                          // deep green and red, easy to read on white
                          for (final (dot, words) in [
                            (const Color(0xFF116631), 'Received: ${inrC(rec)}'),
                            (const Color(0xFFC81E1E), 'Due: ${inrC(bal)}'),
                          ])
                            Padding(
                              padding: EdgeInsets.zero,
                              child: Row(children: [
                                Container(width: 7, height: 7, decoration: BoxDecoration(color: dot, shape: BoxShape.circle)),
                                const SizedBox(width: 7),
                                Flexible(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(words,
                                        style: TextStyle(fontSize: 12.5, height: 1.4, fontWeight: FontWeight.w500, color: dot)),
                                  ),
                                ),
                              ]),
                            ),
                        ]),
                      ),
                      const SizedBox(width: 12),
                      SizedBox(
                        width: 106,
                        height: 106,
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
                            child: FittedBox(fit: BoxFit.scaleDown, child: Column(mainAxisSize: MainAxisSize.min, children: [
                              Text('${(pc * 100).round()}%',
                                  style: const TextStyle(fontSize: 24, height: 1.1, fontWeight: FontWeight.w700, color: Color(0xFF116631))),
                              const Text('Collected', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500, color: Color(0xFF475569))),
                            ])),
                          ),
                        ]),
                      ),
                    ]),
                  ),
                ]),
                ])),
              );
    // The blue top never moves. The page goes up under the name row, and at both ends it gives a little under the finger.
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (widget.header != null)
        Stack(clipBehavior: Clip.none, children: [
          Container(
            decoration: const BoxDecoration(
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [homeBlue, homeBlue2])),
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: widget.header!,
          ),
          const Positioned(left: 0, right: 0, top: -2, height: 3, child: ColoredBox(color: homeBlue)), // no thin line under the clock
          const Positioned(left: 0, right: 0, bottom: -2, height: 3, child: ColoredBox(color: homeBlue2)), // nor under the name row
        ]),
      Expanded(
        child: ClipRect(
          child: Stack(fit: StackFit.expand, children: [
      // stands still behind the page, down to the middle of the white box
      Positioned(
        left: 0,
        right: 0,
        top: -1,
        height: 150,
        child: AnimatedBuilder(
          animation: _sc,
          builder: (_, child) => Opacity(opacity: 1 - _up, child: child),
          child: const DecoratedBox(
            decoration: BoxDecoration(
                gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [homeBlue2, Color(0xFF051238), Color(0xFF051238)],
                    stops: [0, .5, 1]))),
        ),
      ),
      StretchingOverscrollIndicator(
      axisDirection: AxisDirection.down,
      child: ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(overscroll: false),
      child: RefreshIndicator(
      color: C.nv,
      backgroundColor: Colors.white,
      strokeWidth: 2.4,
      displacement: 26,
      onRefresh: () => refreshAll(context),
      child: CustomScrollView(controller: _sc, physics: const ClampingScrollPhysics(parent: AlwaysScrollableScrollPhysics()), slivers: [
      SliverToBoxAdapter(
        child: Stack(clipBehavior: Clip.none, children: [
          const Positioned(left: 0, right: 0, top: 74, bottom: -2, child: ColoredBox(color: C.bg)),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: RepaintBoundary(child: Material(type: MaterialType.transparency, child: topCard)),
          ),
        ]),
      ),
      DecoratedSliver(
        decoration: const BoxDecoration(color: C.bg),
        sliver: SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 30),
        sliver: SliverToBoxAdapter(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: <Widget>[
        _MonthRow(
          title: 'Works & Bills',
          month: MonthPick(
            label: y == DateTime.now().year ? monFull[m - 1] : '${monShort[m - 1]} $y',
            onPrev: () => _shift(-1),
            onNext: mv.compareTo(t.substring(0, 7)) < 0 ? () => _shift(1) : null,
          ),
          children: [
            _Tile(Icons.receipt_long_outlined, 'All Bills', '${ms.length}', const Color(0xFFE6F7FB),
                const Color(0xFF0E7490), onTap: () => monthBillsSheet(context, 'All Bills', monthName, ms)),
            _Tile(Icons.local_shipping_outlined, 'Delivered', '${mDone.length}', const Color(0xFFFFF4D6),
                const Color(0xFFA16207), onTap: () => monthBillsSheet(context, 'Delivered', monthName, mDone)),
            _Tile(Icons.handyman_outlined, 'Pending', '${mPend.length}', const Color(0xFFE8EFFF), C.v,
                onTap: () => workSheet(context, month: mv, name: monthName)),
            _Tile(Icons.groups_outlined, 'Customers', '$mCust', const Color(0xFFF1ECFF), const Color(0xFF5B3FD1),
                onTap: () => customersSheet(context, month: mv, name: monthName)),
            _Tile(Icons.payments_outlined, 'Collected', inrC(rec), const Color(0xFFE6F6EC), C.ok,
                valColor: C.ok,
                onTap: () => monthBillsSheet(
                    context, 'Collected', monthName, ms.where((b) => b.t.paid > 0).toList(), money: 'paid')),
            _Tile(Icons.currency_rupee_rounded, 'Balance', inrC(bal), const Color(0xFFFDE8E8),
                const Color(0xFFB91C1C),
                valColor: const Color(0xFFB91C1C),
                dot: broken,
                onTap: () => monthBillsSheet(context, 'Balance', monthName, mDue, money: 'bal')),
          ],
        ),
        const SecTitle('Shop Manage', top: 10),
        const ManageBoxes(),
        SecTitle('Recent Bills',
            trailing: TextButton(
                // no taller than the heading, so that the box below stands as near as under Shop Manage
                style: TextButton.styleFrom(
                    padding: EdgeInsets.zero, minimumSize: const Size(60, 23), tapTargetSize: MaterialTapTargetSize.shrinkWrap, visualDensity: VisualDensity.compact),
                onPressed: () => widget.goTab(1),
                child: const Text('See all', style: TextStyle(height: 1.2)))),
        if (recent.isNotEmpty)
          for (final b in recent)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Container(
                decoration: cardDeco(16),
                clipBehavior: Clip.antiAlias,
                child: BillRow(b, flat: true, commas: true),
              ),
            )
        else
        Container(
          decoration: cardDeco(18),
          clipBehavior: Clip.antiAlias,
          child: recent.isEmpty
              ? const Padding(
                  padding: EdgeInsets.all(26),
                  child: Column(children: [
                    Text('No bills yet', style: TextStyle(fontWeight: FontWeight.w700, color: C.ink, fontSize: 16)),
                    SizedBox(height: 4),
                    Text('Tap "Create bill" above to start.', style: TextStyle(color: C.mute)),
                  ]),
                )
              : const SizedBox.shrink(),
        ),
          ].map((w) => RepaintBoundary(child: w)).toList()),
        ),
      )),
    ])))),
      // while the page is up: a clear white band under the blue, so the boxes do not stick to it
      Positioned(
        left: 0,
        right: 0,
        top: -1,
        height: 15,
        child: IgnorePointer(
          child: AnimatedBuilder(
            animation: _sc,
            builder: (_, child) => Opacity(opacity: _up, child: child),
            child: const DecoratedBox(
                decoration: BoxDecoration(color: Colors.white, boxShadow: [BoxShadow(color: Color(0x140B2A6B), blurRadius: 12, spreadRadius: -4, offset: Offset(0, 6))])),
          ),
        ),
      ),
          ]),
        ),
      ),
    ]);
  }

  String _greet() {
    final h = DateTime.now().hour;
    return h < 12 ? 'Good morning' : (h < 17 ? 'Good afternoon' : 'Good evening');
  }

  String _todayLong() {
    final n = DateTime.now();
    return '${weekDays[n.weekday - 1]}, ${n.day} ${monShort[n.month - 1]} ${n.year}';
  }

  Widget _leg(Color c, String l, String v) => Row(children: [
        Container(width: 8, height: 8, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Text.rich(TextSpan(style: const TextStyle(color: Color(0xFFDBE4FF), fontSize: 13.5), children: [
          TextSpan(text: l),
          TextSpan(text: v, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
        ])),
      ]);
}

class _DateStrip extends StatelessWidget {
  final int work, due;
  const _DateStrip({required this.work, required this.due});
  @override
  Widget build(BuildContext context) {
    final n = DateTime.now();
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: cardDeco(14),
      child: Row(children: [
        Container(
          width: 52,
          height: 56,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: C.line)),
          clipBehavior: Clip.antiAlias,
          child: Column(children: [
            Container(
              height: 18,
              width: double.infinity,
              color: C.red,
              alignment: Alignment.center,
              child: Text(monShort[n.month - 1].toUpperCase(),
                  style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w700, letterSpacing: 1)),
            ),
            Expanded(
              child: Center(
                child: Text('${n.day}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: C.ink, height: 1)),
              ),
            ),
          ]),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(weekDays[n.weekday - 1], style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: C.ink)),
            Text('${n.day} ${monFull[n.month - 1]} ${n.year}', style: const TextStyle(fontSize: 13, color: C.mute)),
          ]),
        ),
        const _TodayMini(),
      ]),
    );
  }
}

class _Action extends StatelessWidget {
  final IconData ic;
  final String label;
  final bool primary;
  final int badge;
  final VoidCallback onTap;
  const _Action(this.ic, this.label, {this.primary = false, this.badge = 0, required this.onTap});
  @override
  Widget build(BuildContext context) => Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(children: [
              Stack(clipBehavior: Clip.none, children: [
                Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: primary ? null : Colors.white,
                    border: primary ? null : Border.all(color: C.line),
                    gradient: primary
                        ? const LinearGradient(
                            begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF2F63FF), C.nv])
                        : null,
                  ),
                  child: Icon(ic, color: primary ? Colors.white : C.nv, size: primary ? 30 : 25),
                ),
                if (badge > 0)
                  Positioned(
                    right: -2,
                    top: -2,
                    child: Container(
                      constraints: const BoxConstraints(minWidth: 20),
                      height: 20,
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                          color: C.red, borderRadius: BorderRadius.circular(10), border: Border.all(color: Colors.white, width: 2)),
                      child: Text('$badge', style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w700)),
                    ),
                  ),
              ]),
              const SizedBox(height: 7),
              Text(label,
                  style: TextStyle(
                      fontSize: 12.5, fontWeight: primary ? FontWeight.w700 : FontWeight.w500, color: primary ? C.nv : C.ink)),
            ]),
          ),
        ),
      );
}

class _NewBillCard extends StatelessWidget {
  final VoidCallback onTap;
  const _NewBillCard({required this.onTap});
  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: const LinearGradient(colors: [C.red, C.v, Color(0xFFE6EDFF)], stops: [0, .45, 1]),
          boxShadow: shadow,
        ),
        padding: const EdgeInsets.all(1.5),
        child: Material(
          borderRadius: BorderRadius.circular(21),
          color: Colors.white,
          child: InkWell(
            borderRadius: BorderRadius.circular(21),
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.fromLTRB(18, 16, 12, 16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(21),
                gradient: const LinearGradient(colors: [Colors.white, Color(0xFFF1F5FF), Color(0xFFE6EDFF)]),
              ),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('Make a new bill',
                        style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: C.ink)),
                    const SizedBox(height: 3),
                    const Text('Flex · Banner · Sign board', style: TextStyle(fontSize: 13, color: C.mute)),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                      decoration: BoxDecoration(color: C.nv, borderRadius: BorderRadius.circular(99)),
                      child: const Text('+ Create bill',
                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14)),
                    ),
                  ]),
                ),
                const SizedBox(width: 120, height: 86, child: CustomPaint(painter: _BoardPainter())),
              ]),
            ),
          ),
        ),
      );
}

class _TodayDeliveries extends StatelessWidget {
  const _TodayDeliveries();
  @override
  Widget build(BuildContext context) {
    final t = todayStr();
    final today = st.bills.where((b) => b.dDate == t && !b.done && !b.estimate).toList();
    final lateL = st.bills.where((b) => !b.done && !b.estimate && b.dDate.isNotEmpty && b.dDate.compareTo(t) < 0).toList()
      ..sort((a, b) => a.dDate.compareTo(b.dDate));
    final next = st.bills.where((b) => !b.done && !b.estimate && b.dDate.compareTo(t) > 0).toList()
      ..sort((a, b) => a.dDate.compareTo(b.dDate));
    final rows = [...lateL.map((b) => (b, true)), ...today.map((b) => (b, false))];
    return Container(
      decoration: cardDeco(16),
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 10, 10),
          child: Row(children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(color: const Color(0xFFFFF4D6), borderRadius: BorderRadius.circular(10)),
              child: const Icon(Icons.local_shipping_outlined, color: Color(0xFFA16207), size: 19),
            ),
            const SizedBox(width: 10),
            const Expanded(
                child: Text("Today's deliveries", style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: C.ink))),
            Chip2.pend('${today.length} today'),
            if (lateL.isNotEmpty) ...[const SizedBox(width: 6), Chip2.overdue('${lateL.length} late')],
          ]),
        ),
        const Divider(height: 1, color: C.line),
        if (rows.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
            child: Row(children: [
              const Icon(Icons.check_circle_outline_rounded, color: C.ok, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                    next.isEmpty
                        ? 'No delivery today. All orders are done.'
                        : 'No delivery today. Next: ${next.first.cName} on ${nice(next.first.dDate)}',
                    style: const TextStyle(fontSize: 13.5, color: C.mute)),
              ),
            ]),
          )
        else
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const Divider(height: 1, color: C.line, indent: 14, endIndent: 14),
            _DeliveryRow(rows[i].$1, isLate: rows[i].$2),
          ],
      ]),
    );
  }
}

class _DeliveryRow extends StatelessWidget {
  final Bill b;
  final bool isLate;
  const _DeliveryRow(this.b, {required this.isLate});
  @override
  Widget build(BuildContext context) {
    final what = b.items.where((i) => i.d.trim().isNotEmpty || i.area > 0).map((i) {
      final n = i.d.trim().isEmpty ? 'Flex' : i.d.trim();
      return i.area > 0 ? '$n ${trimNum(i.w)}×${trimNum(i.h)}' : n;
    }).join(', ');
    return InkWell(
      onTap: () => billSheet(context, b),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(b.cName.isEmpty ? 'No name' : b.cName,
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
              Text(what.isEmpty ? 'Bill ${b.billNo}' : what,
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, color: C.mute)),
              if (isLate) Chip2.overdue('Late · was due ${nice(b.dDate)}') else if (b.t.bal > 0) Chip2.due('Collect ${inr0(b.t.bal)}'),
            ]),
          ),
          if (b.phoneDigits.isNotEmpty)
            IconButton(
              tooltip: 'Call',
              onPressed: () => openUrl('tel:${b.phoneDigits}'),
              icon: const Icon(Icons.call_outlined, color: C.v),
            ),
          FilledButton(
            onPressed: () async {
              await st.put(b.copy()..status = 'Completed');
              if (context.mounted) toast(context, 'Marked delivered');
            },
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFE6F6EC),
              foregroundColor: C.ok,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              minimumSize: const Size(0, 36),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('Done', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        ]),
      ),
    );
  }
}

class _BoardPainter extends CustomPainter {
  const _BoardPainter();
  @override
  void paint(Canvas c, Size s) {
    final k = s.width / 140;
    c.scale(k);
    final p = Paint()..style = PaintingStyle.fill;
    p.color = const Color(0xFF94A3B8);
    c.drawRect(const Rect.fromLTWH(22, 70, 5, 26), p);
    c.drawRect(const Rect.fromLTWH(93, 70, 5, 26), p);
    final r = RRect.fromRectAndRadius(const Rect.fromLTWH(8, 14, 104, 58), const Radius.circular(5));
    c.drawRRect(r, Paint()..color = Colors.white);
    c.drawRRect(r, Paint()
      ..color = C.nv
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3);
    c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(18, 24, 60, 12), const Radius.circular(3)), Paint()..color = C.red);
    final path = Path()
      ..moveTo(18, 46)
      ..quadraticBezierTo(55, 39, 92, 44);
    c.drawPath(path, Paint()
      ..color = C.v
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round);
    c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(18, 56, 40, 5), const Radius.circular(2.5)),
        Paint()..color = const Color(0xFFCBD5E1));
    c.save();
    c.translate(118, 40);
    c.rotate(-38 * pi / 180);
    c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-4.5, -38, 9, 36), const Radius.circular(4.5)), Paint()..color = C.nv);
    c.drawRect(const Rect.fromLTWH(-5.5, -4, 11, 9), Paint()..color = const Color(0xFFCBD5E1));
    final br = Path()
      ..moveTo(-5.5, 5)
      ..lineTo(5.5, 5)
      ..quadraticBezierTo(6, 14, 0, 26)
      ..quadraticBezierTo(-6, 14, -5.5, 5);
    c.drawPath(br, Paint()..color = C.v);
    c.restore();
    c.drawCircle(const Offset(128, 78), 3, Paint()..color = C.red);
    c.drawCircle(const Offset(134, 88), 2, Paint()..color = C.v);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _Tile extends StatelessWidget {
  final IconData ic;
  final String label, value;
  final Color bg, fg;
  final Color? valColor;
  final bool dot;
  final VoidCallback onTap;
  const _Tile(this.ic, this.label, this.value, this.bg, this.fg,
      {this.valColor, this.dot = false, required this.onTap});
  @override
  Widget build(BuildContext context) => Container(
        decoration: homeBox,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 13, 12, 19),
              child: Stack(children: [
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
                    child: Icon(ic, color: fg, size: 20),
                  ),
                  const Spacer(),
                  Text(label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 14.3, letterSpacing: -.1, color: C.ink, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 5),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(value,
                        style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: valColor ?? fg)),
                  ),
                ]),
                if (dot)
                  Positioned(
                      right: 0,
                      top: 0,
                      child: Container(
                          width: 8, height: 8, decoration: const BoxDecoration(color: C.red, shape: BoxShape.circle))),
              ]),
            ),
          ),
        ),
      );
}

/// One row that moves sideways: first the large C Bill box, then the six boxes of the month.
class _MonthRow extends StatefulWidget {
  final String title;
  final Widget month;
  final List<Widget> children;
  const _MonthRow({required this.title, required this.month, required this.children});
  @override
  State<_MonthRow> createState() => _MonthRowState();
}

class _MonthRowState extends State<_MonthRow> {
  final _sc = ScrollController();

  @override
  void dispose() {
    _sc.dispose();
    super.dispose();
  }

  /// 0 while the C Bill box stands there, 1 when the six boxes do.
  double get _over {
    if (!_sc.hasClients || !_sc.position.hasContentDimensions || _sc.position.maxScrollExtent <= 0) return 0;
    return (_sc.position.pixels / _sc.position.maxScrollExtent).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        SecTitle(widget.title,
            top: 6,
            // the month belongs to the six boxes: it comes only with them
            trailing: AnimatedBuilder(
              animation: _sc,
              child: widget.month,
              builder: (_, child) {
                final v = ((_over - .35) / .65).clamp(0.0, 1.0);
                return IgnorePointer(
                    ignoring: v < .6,
                    child: ExcludeSemantics(
                        excluding: v < .6,
                        child: Opacity(opacity: v, child: Transform.translate(offset: Offset(26 * (1 - v), 0), child: child))));
              },
            )),
        _row(),
      ]);

  Widget _row() => LayoutBuilder(builder: (_, c) {
        const g = 6.0, h = 134.0, side = 16.0; // goes to the edges of the phone, over the page's own margin
        final full = c.maxWidth + side * 2, w = (c.maxWidth - g * 2) / 3;
        return SizedBox(
          height: h * 2 + g + 10,
          child: OverflowBox(
            minWidth: full,
            maxWidth: full,
            child: Swing(
              child: SingleChildScrollView(
                controller: _sc,
                scrollDirection: Axis.horizontal,
                physics: const TwoStops(),
                padding: const EdgeInsets.fromLTRB(side, 0, side, 10),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  SizedBox(width: w * 2 + g - 34, height: h * 2 + g, child: const CBillHome()),
                  const SizedBox(width: g),
                  SizedBox(
                    width: c.maxWidth,
                    child: Wrap(spacing: g, runSpacing: g, children: [for (final x in widget.children) SizedBox(width: w - .01, height: h, child: x)]),
                  ),
                ]),
              ),
            ),
          ),
        );
      });
}

/* ---------------- TODAY CAROUSEL ---------------- */
class TodayCarousel extends StatefulWidget {
  const TodayCarousel({super.key});
  @override
  State<TodayCarousel> createState() => _TodayCarouselState();
}

class _TodayCarouselState extends State<TodayCarousel> {
  final pc = PageController(viewportFraction: .92);
  int page = 0;
  Timer? tm;

  @override
  void initState() {
    super.initState();
    tm = Timer.periodic(const Duration(milliseconds: 3600), (_) {
      if (!mounted || !pc.hasClients) return;
      final n = (page + 1) % 3;
      pc.animateToPage(n, duration: const Duration(milliseconds: 650), curve: Curves.easeInOutCubic);
    });
  }

  @override
  void dispose() {
    tm?.cancel();
    pc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = todayStr();
    final work = st.bills.where((b) => b.dDate == t && !b.done && !b.estimate).toList();
    final lateN = st.bills.where((b) => !b.done && !b.estimate && b.dDate.isNotEmpty && b.dDate.compareTo(t) < 0).length;
    final col = st.receivedIn(t);
    var colN = 0;
    for (final b in st.bills) {
      if (b.billDate == t && b.t.adv > 0) colN++;
      colN += b.pays.where((p) => p.d == t).length;
    }
    final od = st.bills.where((b) => b.t.bal > 0 && b.promise.isNotEmpty && b.promise.compareTo(t) <= 0).toList();
    final odSum = od.fold<double>(0, (s, b) => s + b.t.bal);
    final cards = [
      _SlideCard(
        colors: const [Color(0xFFFFB020), Color(0xFFF08A00)],
        icon: Icons.local_shipping_rounded,
        label: "Today's work",
        value: '${work.length} ${work.length == 1 ? 'delivery' : 'deliveries'}',
        sub: work.isEmpty
            ? (lateN > 0 ? '$lateN late order${lateN > 1 ? 's' : ''} pending' : 'No delivery due today')
            : work.map((b) => b.cName).take(3).join(', '),
        onTap: () {
          if (!todaySheet(context)) workSheet(context);
        },
      ),
      _SlideCard(
        colors: const [Color(0xFF16A34A), Color(0xFF0F7A3A)],
        icon: Icons.payments_rounded,
        label: 'Collected today',
        value: inr0(col),
        sub: colN == 0 ? 'No payment received yet today' : '$colN payment${colN > 1 ? 's' : ''} received',
        onTap: () => collectedSheet(context),
      ),
      _SlideCard(
        colors: const [Color(0xFFE23B42), Color(0xFFB01820)],
        icon: Icons.alarm_rounded,
        label: 'Payments to follow up',
        value: inr0(odSum),
        sub: od.isEmpty ? 'Nobody is due to pay today' : '${od.length} customer${od.length > 1 ? 's' : ''} promised by today',
        onTap: () {
          if (od.isEmpty) {
            toast(context, 'No follow-ups today');
          } else {
            paySheet(context, od.first);
          }
        },
      ),
    ];
    return Column(children: [
      SizedBox(
        height: 118,
        child: PageView.builder(
          controller: pc,
          padEnds: false,
          itemCount: cards.length,
          onPageChanged: (i) => setState(() => page = i),
          itemBuilder: (c, i) => AnimatedBuilder(
            animation: pc,
            builder: (c, child) {
              var d = 0.0;
              if (pc.hasClients && pc.position.haveDimensions) d = ((pc.page ?? 0) - i).abs().clamp(0.0, 1.0);
              return Transform.scale(scale: 1 - .05 * d, child: Opacity(opacity: 1 - .35 * d, child: child));
            },
            child: Padding(padding: const EdgeInsets.only(right: 10), child: cards[i]),
          ),
        ),
      ),
      const SizedBox(height: 8),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        for (var i = 0; i < cards.length; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            margin: const EdgeInsets.symmetric(horizontal: 3),
            width: page == i ? 18 : 6,
            height: 6,
            decoration: BoxDecoration(
                color: page == i ? C.nv : const Color(0xFFCBD5E1), borderRadius: BorderRadius.circular(3)),
          ),
      ]),
    ]);
  }
}

class _SlideCard extends StatelessWidget {
  final List<Color> colors;
  final IconData icon;
  final String label, value, sub;
  final VoidCallback onTap;
  const _SlideCard(
      {required this.colors, required this.icon, required this.label, required this.value, required this.sub, required this.onTap});
  @override
  Widget build(BuildContext context) => Material(
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Ink(
            decoration: BoxDecoration(
                gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: colors)),
            child: Stack(children: [
              Positioned(
                right: -18,
                bottom: -26,
                child: Icon(icon, size: 120, color: Colors.white.withValues(alpha: .13)),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: .2), borderRadius: BorderRadius.circular(14)),
                    child: Icon(icon, color: Colors.white, size: 24),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12.5, fontWeight: FontWeight.w500)),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(value,
                            style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800)),
                      ),
                      Text(sub,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white, fontSize: 12.5)),
                    ]),
                  ),
                  const Icon(Icons.chevron_right_rounded, color: Colors.white),
                ]),
              ),
            ]),
          ),
        ),
      );
}

/* ---------------- BILLS ---------------- */
class BillsTab extends StatefulWidget {
  const BillsTab({super.key});
  @override
  State<BillsTab> createState() => _BillsTabState();
}

class _BillsTabState extends State<BillsTab> {
  int yr = DateTime.now().year;
  String q = '';
  final Set<String> _shut = {};
  final Set<String> _opened = {};

  /// A bill that was left before it was saved.
  Widget _draft(Draft d) {
    final n = d.bill.items.where((i) => d.bill.useItem(i) && !i.empty).length;
    return Container(
      key: ValueKey(d.bill.id),
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFF5B400), width: 1.2),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const Expanded(child: Text('Unfinished bill', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600))),
          Text('Auto saved ${clock(d.at)}', style: const TextStyle(fontSize: 12, color: C.mute)),
        ]),
        const SizedBox(height: 5),
        Text(d.bill.cName.trim().isEmpty ? 'No name yet' : d.bill.cName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: C.ink)),
        const SizedBox(height: 2),
        Text('${n == 1 ? '1 item' : '$n items'}  ·  ${inr0(d.bill.t.grand)}', style: const TextStyle(fontSize: 14, color: C.mute)),
        const SizedBox(height: 13),
        Row(children: [
          Expanded(
            flex: 10,
            child: PrimaryBtn('Delete', outline: true, onTap: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (c) => AlertDialog(
                  title: const Text('Delete this unfinished bill?'),
                  content: const Text('What was typed in it will be gone.'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
                    FilledButton(
                        style: FilledButton.styleFrom(backgroundColor: C.red),
                        onPressed: () => Navigator.pop(c, true),
                        child: const Text('Delete')),
                  ],
                ),
              );
              if (ok != true) return;
              await st.dropDraft(d.bill.id);
              if (mounted) setState(() {});
            }),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 16,
            child: PrimaryBtn('Continue', onTap: () async {
              await openDraft(context, d);
              if (mounted) setState(() {});
            }),
          ),
        ]),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = todayStr();
    final cm = t.substring(0, 7);
    final qq = q.trim().toLowerCase();
    final yb = st.bills
        .where((b) =>
            b.billDate.startsWith('$yr') &&
            (qq.isEmpty || '${b.cName} ${b.cPhone} ${b.billNo}'.toLowerCase().contains(qq)))
        .toList();
    var yt = 0.0, yd = 0.0;
    for (final b in yb) {
      yt += b.t.grand;
      yd += b.t.bal;
    }
    final mt = st.bills.where((b) => b.billDate.startsWith(cm)).fold<double>(0, (s, b) => s + b.t.grand);
    final mr = st.receivedIn(cm);
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
        child: Stack(clipBehavior: Clip.none, children: [
          Positioned(
            left: -16,
            right: -16,
            top: -14,
            height: 14 + 28,
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF0C2468), Color(0xFF081A52)],
                ),
                borderRadius: BorderRadius.vertical(bottom: Radius.elliptical(1000, 12)),
              ),
            ),
          ),
          Column(children: [
                  Container(
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), boxShadow: const [BoxShadow(color: Color(0x1A000000), blurRadius: 10, offset: Offset(0, 3))]),
          child: TextField(
            onChanged: (v) => setState(() => q = v),
            autocorrect: false,
            enableSuggestions: false,
            decoration: InputDecoration(
              hintText: 'Search name, mobile or bill no.',
              prefixIcon: const Icon(Icons.search_rounded, color: C.mute),
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
            ),
          ),
        ),
          ]),
        ]),
      ),
      Expanded(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 2, 16, 30),
          children: [
            for (final d in st.drafts) _draft(d),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE6EBF3)),
              boxShadow: const [BoxShadow(color: Color(0x120B2A6B), blurRadius: 10, offset: Offset(0, 4))],
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(
                    child: Text('Total billed in $yr',
                        style: const TextStyle(fontSize: 12.5, color: Color(0xFF1B2434)))),
                Container(
                  height: 44,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  decoration: BoxDecoration(
                      color: const Color(0xFFF3F6FB), borderRadius: BorderRadius.circular(99)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    IconButton(
                        visualDensity: VisualDensity.compact,
                        onPressed: () => setState(() => yr--),
                        icon: const Icon(Icons.chevron_left_rounded, color: C.nv, size: 26)),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Text('$yr', style: const TextStyle(fontWeight: FontWeight.w700, color: C.ink, fontSize: 17)),
                    ),
                    IconButton(
                        visualDensity: VisualDensity.compact,
                        onPressed: () => setState(() => yr++),
                        icon: const Icon(Icons.chevron_right_rounded, color: C.nv, size: 26)),
                  ]),
                ),
              ]),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(inr0(yt), style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700, color: C.ink)),
              ),
              const Padding(
                  padding: EdgeInsets.only(top: 10, bottom: 10, right: 8), child: Divider(color: C.line, height: 1)),
              Row(children: [
                _hs('This month', inr0(mt), C.ink),
                _hs('Received', inr0(mr), const Color(0xFF0F7A3A)),
                _hs('Due in $yr', inr0(yd), const Color(0xFFB91C1C)),
              ]),
            ]),
          ),
            const SizedBox(height: 16),
        const _ListHead('Month wise Bills'),
        if (yb.isEmpty)
          Container(
            padding: const EdgeInsets.all(26),
            decoration: cardDeco(18),
            child: Text(qq.isEmpty ? 'No bills in $yr' : 'No bills found',
                textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700, color: C.ink)),
          ),
        for (var mi = 12; mi >= 1; mi--) ..._month(yb, mi, cm, qq.isNotEmpty),
          ],
        ),
      ),
    ]);
  }

  Widget _hs(String l, String v, Color c) => Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(l, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xFF1B2434), fontSize: 12)),
          const SizedBox(height: 2),
          FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(v, style: TextStyle(color: c, fontSize: 16, fontWeight: FontWeight.w700))),
        ]),
      );

  List<Widget> _month(List<Bill> yb, int mi, String cm, bool searching) {
    final key = '$yr-${mi.toString().padLeft(2, '0')}';
    final mb = st.sorted(yb.where((b) => b.billDate.startsWith(key)));
    if (mb.isEmpty) return [];
    var mt = 0.0, md = 0.0;
    for (final b in mb) {
      mt += b.t.grand;
      md += b.t.bal;
    }
    final mr = st.receivedIn(key);
    final open = searching || (key == cm ? !_shut.contains(key) : _opened.contains(key));
    final rows = <Widget>[];
    if (open) {
      var last = '';
      for (final b in mb) {
        if (b.billDate != last) {
          last = b.billDate;
          rows.add(Padding(
            padding: const EdgeInsets.fromLTRB(4, 6, 4, 8),
            child: Row(children: [
              Text('${nice(b.billDate)}${b.billDate == todayStr() ? ' · Today' : ''}',
                  style: const TextStyle(fontSize: 12.5, color: C.mute, fontWeight: FontWeight.w500)),
              const SizedBox(width: 8),
              const Expanded(child: Divider(color: C.line)),
            ]),
          ));
        }
        rows.add(Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Container(decoration: cardDeco(16), clipBehavior: Clip.antiAlias, child: BillRow(b, flat: true)),
        ));
      }
      rows.add(const SizedBox(height: 6));
    }
    return [
      GestureDetector(
        onTap: searching
            ? null
            : () => setState(() {
                  if (key == cm) {
                    _shut.contains(key) ? _shut.remove(key) : _shut.add(key);
                  } else {
                    _opened.contains(key) ? _opened.remove(key) : _opened.add(key);
                  }
                }),
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
          decoration: open
              ? BoxDecoration(
                  gradient: const LinearGradient(colors: [Color(0xFF0F2A78), Color(0xFF081A52)]),
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: const [BoxShadow(color: Color(0x220B2A6B), blurRadius: 10, offset: Offset(0, 4))])
              : cardDeco(18),
          child: Row(children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                  color: open ? Colors.white.withValues(alpha: .14) : const Color(0xFFEEF3FF),
                  borderRadius: BorderRadius.circular(12)),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text(monShort[mi - 1].toUpperCase(),
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: open ? Colors.white : C.nv)),
                Text('$yr', style: TextStyle(fontSize: 10, color: open ? const Color(0xFFC9D4F2) : C.mute)),
              ]),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(monFull[mi - 1],
                    style: TextStyle(fontWeight: FontWeight.w700, color: open ? Colors.white : C.nv, fontSize: 15.5)),
                const SizedBox(height: 2),
                Text.rich(TextSpan(
                    style: TextStyle(fontSize: 12, color: open ? const Color(0xFFC9D4F2) : C.mute),
                    children: [
                      TextSpan(text: '${mb.length} bill${mb.length > 1 ? 's' : ''} · '),
                      TextSpan(
                          text: 'Received ${inr0(mr)}',
                          style: TextStyle(color: open ? const Color(0xFF86EFAC) : C.ok, fontWeight: FontWeight.w600)),
                    ])),
              ]),
            ),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(inr0(mt),
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5, color: open ? Colors.white : C.ink)),
              Text(md > 0 ? 'Due ${inr0(md)}' : 'All paid',
                  style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: md > 0
                          ? (open ? const Color(0xFFFCA5A5) : const Color(0xFFB91C1C))
                          : (open ? const Color(0xFF86EFAC) : C.ok))),
            ]),
            const SizedBox(width: 4),
            Icon(open ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                color: open ? Colors.white : C.mute),
          ]),
        ),
      ),
      ...rows,
    ];
  }
}

/* ---------------- DUE ---------------- */
/// Like All bills: a year to change at the top, then each month in a box that opens to its bills.
class DueTab extends StatefulWidget {
  const DueTab({super.key});
  @override
  State<DueTab> createState() => _DueTabState();
}

class _DueTabState extends State<DueTab> {
  int yr = DateTime.now().year;
  String q = '';
  final _opened = <String>{}, _shut = <String>{};

  @override
  Widget build(BuildContext context) {
    final cm = todayStr().substring(0, 7);
    final all = st.bills.where((b) => b.t.bal > 0).toList();
    final qq = q.trim().toLowerCase();
    final due = all
        .where((b) => b.billDate.startsWith('$yr') && (qq.isEmpty || '${b.cName} ${b.cPhone} ${b.billNo}'.toLowerCase().contains(qq)))
        .toList();
    final tot = due.fold<double>(0, (s, b) => s + b.t.bal);
    final ppl = due.map((b) => b.custKey).toSet().length;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 30),
      children: [
        Stack(clipBehavior: Clip.none, children: [
          Positioned(
            left: -16,
            right: -16,
            top: -14,
            height: 14 + 28,
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF0C2468), Color(0xFF081A52)]),
                borderRadius: BorderRadius.vertical(bottom: Radius.elliptical(1000, 12)),
              ),
            ),
          ),
          // search, as on All bills
          Container(
            decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                boxShadow: const [BoxShadow(color: Color(0x1A000000), blurRadius: 10, offset: Offset(0, 3))]),
            child: TextField(
              onChanged: (v) => setState(() => q = v),
              autocorrect: false,
              enableSuggestions: false,
              decoration: InputDecoration(
                hintText: 'Search name, mobile or bill no.',
                prefixIcon: const Icon(Icons.search_rounded, color: C.mute),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
              ),
            ),
          ),
        ]),
        const SizedBox(height: 12),
        Stack(clipBehavior: Clip.none, children: [
          Positioned(
            left: -16,
            right: -16,
            top: -14,
            height: 0,
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF0C2468), Color(0xFF081A52)]),
                borderRadius: BorderRadius.vertical(bottom: Radius.elliptical(1000, 12)),
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(18, 12, 8, 16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFE8EDF5)),
              boxShadow: const [BoxShadow(color: Color(0x140B2A6B), blurRadius: 12, offset: Offset(0, 5))],
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(
                    child: Text('Balance to collect · $yr',
                        style: const TextStyle(color: Color(0xFF475569), fontSize: 13.5, fontWeight: FontWeight.w500))),
                // the year, as on All bills
                Container(
                  height: 44,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  decoration: BoxDecoration(color: const Color(0xFFF3F6FB), borderRadius: BorderRadius.circular(99)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    IconButton(
                        visualDensity: VisualDensity.compact,
                        onPressed: () => setState(() => yr--),
                        icon: const Icon(Icons.chevron_left_rounded, color: C.nv, size: 26)),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Text('$yr', style: const TextStyle(fontWeight: FontWeight.w700, color: C.ink, fontSize: 17)),
                    ),
                    IconButton(
                        visualDensity: VisualDensity.compact,
                        onPressed: () => setState(() => yr++),
                        icon: const Icon(Icons.chevron_right_rounded, color: C.nv, size: 26)),
                  ]),
                ),
              ]),
              const SizedBox(height: 2),
              Text(inrC(tot), style: const TextStyle(color: Color(0xFFB91C1C), fontSize: 28, fontWeight: FontWeight.w800)),
              const SizedBox(height: 2),
              Text(
                  due.isEmpty
                      ? 'Nothing pending in $yr'
                      : '$ppl ${ppl == 1 ? 'person' : 'people'} · ${due.length} bill${due.length > 1 ? 's' : ''}',
                  style: const TextStyle(color: Color(0xFF475569), fontSize: 13)),
            ]),
          ),
        ]),
        const SizedBox(height: 16),
        const _ListHead('Month wise Dues'),
        if (due.isEmpty)
          Container(
              padding: const EdgeInsets.all(26),
              decoration: cardDeco(18),
              child: Text(q.trim().isEmpty ? 'All clear — no money pending in $yr.' : 'No bills found',
                  textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w600, color: C.ink))),
        for (var mi = 12; mi >= 1; mi--) ..._month(due, mi, cm),
      ],
    );
  }

  List<Widget> _month(List<Bill> due, int mi, String cm) {
    final key = '$yr-${mi.toString().padLeft(2, '0')}';
    final mb = st.sorted(due.where((b) => b.billDate.startsWith(key)));
    if (mb.isEmpty) return [];
    final md = mb.fold<double>(0, (s, b) => s + b.t.bal);
    final ppl = mb.map((b) => b.custKey).toSet().length;
    final open = q.trim().isNotEmpty || (key == cm ? !_shut.contains(key) : _opened.contains(key));
    return [
      GestureDetector(
        onTap: () => setState(() {
          if (key == cm) {
            _shut.contains(key) ? _shut.remove(key) : _shut.add(key);
          } else {
            _opened.contains(key) ? _opened.remove(key) : _opened.add(key);
          }
        }),
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(12),
          decoration: open
              ? BoxDecoration(
                  gradient: const LinearGradient(colors: [Color(0xFF0F2A78), Color(0xFF081A52)]),
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: const [BoxShadow(color: Color(0x220B2A6B), blurRadius: 10, offset: Offset(0, 4))])
              : cardDeco(18),
          child: Row(children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                  color: open ? Colors.white.withValues(alpha: .14) : const Color(0xFFEEF3FF), borderRadius: BorderRadius.circular(12)),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text(monShort[mi - 1].toUpperCase(), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: open ? Colors.white : C.nv)),
                Text('$yr', style: TextStyle(fontSize: 10, color: open ? const Color(0xFFC9D4F2) : C.mute)),
              ]),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(monFull[mi - 1], style: TextStyle(fontWeight: FontWeight.w700, color: open ? Colors.white : C.nv, fontSize: 15.5)),
                const SizedBox(height: 2),
                Text('$ppl ${ppl == 1 ? 'person' : 'people'} · ${mb.length} bill${mb.length > 1 ? 's' : ''}',
                    style: TextStyle(fontSize: 12, color: open ? const Color(0xFFC9D4F2) : C.mute)),
              ]),
            ),
            Text(inrC(md),
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5, color: open ? const Color(0xFFFCA5A5) : const Color(0xFFB91C1C))),
            const SizedBox(width: 4),
            Icon(open ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded, color: open ? Colors.white : C.mute),
          ]),
        ),
      ),
      if (open) ...[
        for (final b in mb)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Container(decoration: cardDeco(16), clipBehavior: Clip.antiAlias, child: BillRow(b, due: true, flat: true, commas: true)),
          ),
        const SizedBox(height: 6),
      ],
    ];
  }
}

/* ---------------- PROFILE ---------------- */
class ProfileTab extends StatefulWidget {
  final VoidCallback onBack;
  const ProfileTab({super.key, required this.onBack});
  @override
  State<ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<ProfileTab> {
  final sh = st.shop;
  late final ow = TextEditingController(text: sh.owner),
      ad = TextEditingController(text: sh.addr),
      ph = TextEditingController(text: sh.phone),
      gs = TextEditingController(text: sh.gstin),
      ml = TextEditingController(text: sh.mail);
  bool dirty = false;
  bool busy = false;

  /// One detail: a white box on a soft light shadow, its name small inside it.
  Widget _f(String l, TextEditingController c, {TextInputType? kb, bool bold = false, bool multi = false, IconData? ic}) => Container(
        margin: const EdgeInsets.only(bottom: 7),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          boxShadow: const [BoxShadow(color: Color(0x1C0B2A6B), blurRadius: 9, offset: Offset(0, 2))],
        ),
        child: TextField(
          controller: c,
          keyboardType: multi ? TextInputType.multiline : kb,
          minLines: 1,
          maxLines: multi ? 4 : 1,
          onChanged: (_) => setState(() => dirty = true),
          style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500, color: C.ink, height: multi ? 1.4 : null),
          decoration: InputDecoration(
            labelText: l,
            floatingLabelBehavior: FloatingLabelBehavior.always,
            floatingLabelStyle: const TextStyle(fontSize: 13.5, color: Color(0xFF475569), fontWeight: FontWeight.w400),
            filled: false,
            contentPadding: const EdgeInsets.fromLTRB(12, 9, 14, 10),
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            prefixIcon: ic == null
                ? null
                : Padding(
                    padding: const EdgeInsets.fromLTRB(13, 9, 13, 9),
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(color: const Color(0xFFEAF0FF), borderRadius: BorderRadius.circular(12)),
                      child: Icon(ic, color: C.nv, size: 19),
                    ),
                  ),
            prefixIconConstraints: const BoxConstraints(minWidth: 62, minHeight: 56),
          ),
        ),
      );

  Future<void> _save() async {
    sh.owner = ow.text.trim();
    sh.addr = ad.text.trim();
    sh.phone = ph.text.trim();
    sh.gstin = gs.text.trim();
    sh.mail = ml.text.trim();
    await st.saveShop();
    if (!mounted) return;
    setState(() => dirty = false);
    toast(context, 'Shop details saved');
  }

  Future<void> _upload() async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1600);
    if (x == null) return;
    setState(() => busy = true);
    final bytes = await x.readAsBytes();
    final out = cleanSignature(bytes);
    if (!mounted) return;
    setState(() => busy = false);
    if (out == null) {
      toast(context, 'Could not find a signature in that photo');
      return;
    }
    sh.sig = out;
    await st.saveShop();
    if (mounted) toast(context, 'Signature saved');
  }

  Future<void> _photo() async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1400);
    if (x == null) return;
    final src = img.decodeImage(await x.readAsBytes());
    if (src == null) return;
    final side = min(src.width, src.height);
    final sq = img.copyCrop(src, x: (src.width - side) ~/ 2, y: (src.height - side) ~/ 3, width: side, height: side);
    sh.photo = Uint8List.fromList(img.encodeJpg(img.copyResize(sq, width: 400), quality: 88));
    await st.saveShop();
    if (mounted) toast(context, 'Profile photo saved');
  }

  /// Bank details for the bill, typed or pasted once.
  Future<void> _pay() async {
    var v = Store.i.shop.pay;
    final ok = await sheet<bool>(context,
        title: 'Payment details on bill',
        sub: 'Name, account number, IFSC, bank and branch, one on each line',
        children: [
          TextFormField(
            initialValue: v,
            onChanged: (x) => v = x,
            minLines: 5,
            maxLines: 7,
            autocorrect: false,
            enableSuggestions: false,
            keyboardType: TextInputType.multiline,
            decoration: const InputDecoration(
                labelText: 'Payment details', alignLabelWithHint: true, hintText: 'Name\nA/c No.\nIFSC code\nBank\nBranch'),
          ),
          const SizedBox(height: 14),
          Builder(builder: (c) => PrimaryBtn('Save', color: C.save, onTap: () => Navigator.pop(c, true))),
        ]);
    if (ok != true || !mounted) return;
    Store.i.shop.pay = v.trim();
    await Store.i.saveShop();
    if (!mounted) return;
    setState(() {});
    toast(context, 'Saved. It comes on every bill.');
  }

  Future<void> _backup() async {
    if (kIsWeb) {
      return XFile.fromData(utf8.encode(st.exportJson()), mimeType: 'application/json', name: 'Maniraj-backup-${todayStr()}.json')
          .saveTo('Maniraj-backup-${todayStr()}.json');
    }
    final dir = await getTemporaryDirectory();
    final f = File('${dir.path}/Maniraj-backup-${todayStr()}.json');
    await f.writeAsString(st.exportJson());
    await Share.shareXFiles([XFile(f.path, mimeType: 'application/json')],
        subject: 'Maniraj bills backup ${todayStr()}', text: 'Maniraj Flex Printing bills backup (${st.bills.length} bills)');
  }

  Future<void> _restore() async {
    try {
      final f = await openFile(acceptedTypeGroups: [
        const XTypeGroup(label: 'Backup', extensions: ['json'], mimeTypes: ['application/json', 'text/plain', '*/*'])
      ]);
      if (f == null) return;
      final n = await st.importJson(await f.readAsString());
      if (mounted) toast(context, '$n bills restored');
    } catch (_) {
      if (mounted) toast(context, 'That file is not a Maniraj backup');
    }
  }

  Future<void> _clear() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Clear all bills?'),
        content: Text('All ${st.bills.length} bills will be removed from the app. Take a backup first. '
            'You can undo this from Profile, More options, until you clear again.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(
              style: FilledButton.styleFrom(backgroundColor: C.red),
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Clear all')),
        ],
      ),
    );
    if (ok == true) {
      await st.clearAll();
      if (mounted) toast(context, 'All bills cleared');
    }
  }

  @override
  Widget build(BuildContext context) {
    final yr = '${DateTime.now().year}';
    final yb = st.bills.where((b) => b.billDate.startsWith(yr));
    final yamt = yb.fold<double>(0, (s, b) => s + b.t.grand);
    Widget box(String t, List<Widget> ch) => Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(14),
          decoration: cardDeco(24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(t, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: C.ink)),
            const SizedBox(height: 9),
            ...ch,
          ]),
        );
    Widget tile(IconData ic, String t, String sub, VoidCallback? on, {Color c = C.nv}) => ListTile(
          onTap: on,
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
          leading: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(color: c.withValues(alpha: .08), borderRadius: BorderRadius.circular(11)),
            child: Icon(ic, color: c, size: 20),
          ),
          title: Text(t, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: c == C.nv ? C.ink : c)),
          subtitle: Text(sub, style: const TextStyle(fontSize: 12, color: C.mute)),
          trailing: const Icon(Icons.chevron_right_rounded, color: Color(0xFF94A3B8)),
        );
    void more() => showModalBottomSheet<void>(
          context: context,
          backgroundColor: Colors.white,
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
          builder: (c) {
            void then(VoidCallback f) {
              Navigator.pop(c);
              f();
            }

            return SafeArea(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Padding(
                    padding: EdgeInsets.fromLTRB(18, 20, 18, 6),
                    child: Text('More options', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: C.ink))),
                tile(Icons.settings_backup_restore_rounded, 'Restore from backup', 'Bring bills back from a backup file', () => then(_restore)),
                if (st.hasCleared)
                  tile(Icons.undo_rounded, 'Undo last clear', 'Bring back the bills you cleared', () => then(() async {
                        final n = await st.undoClear();
                        if (context.mounted) toast(context, '$n bills brought back');
                      })),
                tile(Icons.delete_sweep_outlined, 'Clear all bills', st.bills.isEmpty ? 'No bills on this phone' : 'Remove every bill from this phone',
                    st.bills.isEmpty ? null : () => then(_clear),
                    c: C.red),
                const SizedBox(height: 12),
              ]),
            );
          },
        );
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        child: Stack(clipBehavior: Clip.none, children: [
          Positioned(
            left: -16,
            right: -16,
            top: -10,
            height: 10 + 56 + 60,
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF14358F), Color(0xFF0F2A78)],
                ),
                borderRadius: BorderRadius.vertical(bottom: Radius.elliptical(1000, 12)),
              ),
            ),
          ),
          Column(children: [
            SizedBox(
              height: 56,
              child: Row(children: [
                IconButton(
                  onPressed: widget.onBack,
                  icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                ),
                const SizedBox(width: 8),
                const Text('Profile', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: Colors.white)),
                const Spacer(),
                // always in sight, not only at the end of the page
                Material(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () => cloud.owner
                        ? signOutAsk(context)
                        : Navigator.push(context, MaterialPageRoute(builder: (_) => const LoginPage())),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 9, 15, 9),
                      child: Row(children: [
                        Icon(cloud.owner ? Icons.logout_rounded : Icons.login_rounded, size: 19, color: cloud.owner ? C.red : C.nv),
                        const SizedBox(width: 7),
                        Text(cloud.owner ? 'Logout' : 'Login',
                            style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: cloud.owner ? C.red : C.nv)),
                      ]),
                    ),
                  ),
                ),
              ]),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
              decoration: cardDeco(24),
              child: Column(children: [
                Row(children: [
                  Stack(clipBehavior: Clip.none, children: [
                    GestureDetector(onTap: _photo, child: const OwnerAvatar(size: 74, plain: true)),
                    Positioned(
                      right: -2,
                      bottom: -2,
                      child: GestureDetector(
                        onTap: _photo,
                        child: Container(
                          width: 26,
                          height: 26,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 4, offset: Offset(0, 1))],
                          ),
                          child: const Icon(Icons.add_rounded, color: C.nv, size: 20),
                        ),
                      ),
                    ),
                  ]),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(sh.owner,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: C.ink)),
                      const SizedBox(height: 2),
                      const Text('Owner · Maniraj Flex Printing', style: TextStyle(fontSize: 12, color: C.mute)),
                      const SizedBox(height: 4),
                      Text(sh.phone,
                          style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: C.ink, letterSpacing: .4)),
                    ]),
                  ),
                ]),
                const SizedBox(height: 12),
                const Divider(height: 1, color: C.line),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(
                    child: Column(children: [
                      Text('${yb.length}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Color(0xFF111827))),
                      const Text('Bills this year', style: TextStyle(fontSize: 12, color: C.mute)),
                    ]),
                  ),
                  Container(width: 1, height: 30, color: C.line),
                  Expanded(
                    child: Column(children: [
                      Text(inr0(yamt), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Color(0xFF111827))),
                      const Text('Billed this year', style: TextStyle(fontSize: 12, color: C.mute)),
                    ]),
                  ),
                ]),
              ]),
            ),
          ]),
        ]),
      ),
      Expanded(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 30),
          children: [
        box('Shop details', [
          _f('Proprietor', ow, ic: Icons.person_outline_rounded),
          _f('Address', ad, multi: true, ic: Icons.location_on_outlined),
          _f('Cell', ph, kb: TextInputType.phone, bold: true, ic: Icons.call_outlined),
          _f('GSTIN', gs, ic: Icons.receipt_long_outlined),
          _f('Email', ml, kb: TextInputType.emailAddress, ic: Icons.mail_outline_rounded),
          const SizedBox(height: 4),
          PrimaryBtn('Save details', onTap: _save, color: C.save),
          const SizedBox(height: 6),
          const Text('Printed at the top of every bill PDF.', style: TextStyle(fontSize: 11.5, color: C.mute)),
        ]),
        box('Owner signature', [
          Container(
            height: 110,
            alignment: Alignment.center,
            decoration: BoxDecoration(
                color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: C.line)),
            child: busy
                ? const CircularProgressIndicator(color: C.nv)
                : (sh.sig != null
                    ? Image.memory(sh.sig!, height: 84, fit: BoxFit.contain)
                    : Image.asset('assets/img/signature.png', height: 84, fit: BoxFit.contain)),
          ),
          const SizedBox(height: 10),
          PrimaryBtn('Upload signature photo', onTap: _upload, outline: true),
        ]),
        Container(
          margin: const EdgeInsets.only(bottom: 8),
          decoration: cardDeco(24),
          clipBehavior: Clip.antiAlias,
          child: Material(
            color: Colors.white,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(14, 14, 14, 4),
                child: Text('Backup & data', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: C.ink)),
              ),
              tile(Icons.account_balance_outlined, 'Payment details on bill',
                  st.shop.pay.trim().isEmpty ? 'Add your bank account once, it comes on every bill' : 'ON · comes on every bill', _pay),
              const Divider(height: 1, indent: 66, color: C.line),
              tile(Icons.record_voice_over_outlined, 'Voice language', 'Telugu or English',
                  () => voiceSheet(context)),
              const Divider(height: 1, indent: 66, color: C.line),
              tile(Icons.graphic_eq_rounded, 'Telugu voice', 'Piper voice on the phone · test it here',
                  () => piperSheet(context)),
              const Divider(height: 1, indent: 66, color: C.line),
              tile(Icons.mic_none_rounded, 'Recorded voice', 'Upload your own female voice recordings',
                  () => clipsSheet(context)),
              const Divider(height: 1, indent: 66, color: C.line),
              tile(Icons.cloud_upload_outlined, 'Backup all bills',
                  '${st.bills.length} bills · send the file to WhatsApp, Drive or Email', _backup),
              // only for an owner who wants the bills on the server too; the app itself needs no login
              const Divider(height: 1, indent: 66, color: C.line),
              tile(
                  cloud.owner ? Icons.cloud_done_outlined : Icons.cloud_outlined,
                  'Online backup',
                  cloud.owner
                      ? (cloud.saved == null ? 'On' : 'On · saved ${clock(cloud.saved!.millisecondsSinceEpoch)}')
                      : 'Off · bills are only on this phone',
                  () => cloud.owner
                      ? cloud.sync()
                      : Navigator.push(context, MaterialPageRoute(builder: (_) => const LoginPage()))),
              const Divider(height: 1, indent: 66, color: C.line),
              if (cloud.owner)
                tile(Icons.how_to_reg_outlined, 'Approve staff', cloud.waiting.isEmpty ? 'Nobody is waiting' : '${cloud.waiting.length} waiting for you',
                    () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ApprovalsPage()))),
              if (cloud.owner) const Divider(height: 1, indent: 66, color: C.line),
              if (cloud.owner)
                tile(Icons.password_rounded, 'Change password', 'Owner login password', () => changeOwnerPassword(context)),
              if (cloud.owner) const Divider(height: 1, indent: 66, color: C.line),
              if (cloud.owner)
                tile(Icons.person_remove_outlined, 'Clear all staff', 'Staff list, attendance, payments and staff logins',
                    () => clearAllStaff(context)),
              if (cloud.owner) const Divider(height: 1, indent: 66, color: C.line),
              if (cloud.owner)
                tile(Icons.lock_clock_outlined, 'Auto logout', AutoLock.i.mins == 0 ? 'Never' : 'After ${AutoLock.words(AutoLock.i.mins)} without use', () async {
                  await lockSheet(context);
                  if (mounted) setState(() {});
                }),
              if (cloud.owner) const Divider(height: 1, indent: 66, color: C.line),
              tile(Icons.system_update_rounded, 'App update', updater.ready ? 'New update ready · tap to update' : 'Version $kVersion · tap to check',
                  () => updater.tapped(context)),
              const Divider(height: 1, indent: 66, color: C.line),
              // what is seldom needed, and must not be pressed by mistake, is one step further inside
              tile(Icons.tune_rounded, 'More options', 'Restore, clear all bills', more),
            ]),
          ),
        ),
        if (cloud.owner)
          logoutBtn(context)
        else
        Container(
          decoration: cardDeco(24),
          clipBehavior: Clip.antiAlias,
          child: Material(
            color: Colors.white,
            child: tile(Icons.login_rounded, 'Login', 'To keep your bills on the server',
                    () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LoginPage()))),
          ),
        ),
        const SizedBox(height: 16),
        const Center(child: Text('Maniraj Flex Printing', style: TextStyle(fontSize: 11.5, color: C.mute))),
          ],
        ),
      ),
    ]);
  }
}

/// Turn a photo of a signature into a clean dark-blue PNG with transparent background.
Uint8List? cleanSignature(Uint8List bytes) {
  final src = img.decodeImage(bytes);
  if (src == null) return null;
  final sc = min(1.0, 900 / max(src.width, src.height));
  final im = sc < 1 ? img.copyResize(src, width: (src.width * sc).round()) : src;
  final w = im.width, h = im.height;
  final lum = List<double>.filled(w * h, 0);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final p = im.getPixel(x, y);
      lum[y * w + x] = (.3 * p.r + .59 * p.g + .11 * p.b).toDouble();
    }
  }
  final sorted = [...lum]..sort();
  final bg = sorted[(sorted.length * .6).floor()];
  final out = img.Image(width: w, height: h, numChannels: 4);
  var x0 = w, y0 = h, x1 = -1, y1 = -1;
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final a = ((bg - lum[y * w + x] - 22) / 60).clamp(0.0, 1.0);
      final al = (min(1.0, a * 1.4) * 255).round();
      out.setPixelRgba(x, y, 10, 40, 150, al);
      if (a > .25) {
        if (x < x0) x0 = x;
        if (x > x1) x1 = x;
        if (y < y0) y0 = y;
        if (y > y1) y1 = y;
      }
    }
  }
  if (x1 < 0) return null;
  const pad = 10;
  x0 = max(0, x0 - pad);
  y0 = max(0, y0 - pad);
  x1 = min(w - 1, x1 + pad);
  y1 = min(h - 1, y1 + pad);
  final cr = img.copyCrop(out, x: x0, y: y0, width: x1 - x0 + 1, height: y1 - y0 + 1);
  return Uint8List.fromList(img.encodePng(cr));
}


/// Telugu shop title with FLEX PRINTING fitted exactly to its width.
class _ShopTitle extends StatelessWidget {
  final double size;
  const _ShopTitle({this.size = 30});
  @override
  Widget build(BuildContext context) {
    final title = TextStyle(fontFamily: 'Ramabhadra', fontSize: size, color: C.ink, height: 1.05);
    final subSize = size * .34;
    final tp = TextPainter(text: TextSpan(text: 'మణిరాజ్', style: title), textDirection: TextDirection.ltr)..layout();
    final s0 = TextPainter(
        text: TextSpan(text: 'FLEX PRINTING', style: TextStyle(fontFamily: 'Inter', fontSize: subSize, fontWeight: FontWeight.w700)),
        textDirection: TextDirection.ltr)
      ..layout();
    final ls = ((tp.width - s0.width) / 12).clamp(0.0, 14.0);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Text('మణిరాజ్', style: title),
      SizedBox(height: size * .08),
      Text('FLEX PRINTING',
          style: TextStyle(fontSize: subSize, fontWeight: FontWeight.w700, color: Colors.black, letterSpacing: ls)),
    ]);
  }
}


class _Clock extends StatefulWidget {
  const _Clock();
  @override
  State<_Clock> createState() => _ClockState();
}

class _ClockState extends State<_Clock> {
  Timer? _t;
  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 15), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final n = DateTime.now();
    final h = n.hour % 12 == 0 ? 12 : n.hour % 12;
    final m = n.minute.toString().padLeft(2, '0');
    final g = n.hour < 12 ? 'Good morning' : (n.hour < 17 ? 'Good afternoon' : 'Good evening');
    return Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
        Text('$h:$m', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: C.ink, height: 1.1)),
        const SizedBox(width: 3),
        Text(n.hour < 12 ? 'AM' : 'PM', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: C.red)),
      ]),
      Text(g, style: const TextStyle(fontSize: 12, color: C.mute)),
    ]);
  }
}




class _MonthGlance extends StatelessWidget {
  final List<Bill> bills;
  final double received;
  final String label;
  const _MonthGlance({required this.bills, required this.received, required this.label});
  @override
  Widget build(BuildContext context) {
    var sq = 0.0;
    final ppl = <String>{};
    for (final b in bills) {
      for (final i in b.items) {
        sq += i.area;
      }
      if (b.cName.trim().isNotEmpty) ppl.add(b.custKey);
    }
    Widget cell(IconData ic, Color c, String v, String l) => Expanded(
          child: Column(children: [
            Icon(ic, size: 21, color: c),
            const SizedBox(height: 6),
            FittedBox(child: Text(v, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: C.ink))),
            const SizedBox(height: 2),
            Text(l, style: const TextStyle(fontSize: 11.5, color: C.mute)),
          ]),
        );
    Widget sep() => Container(width: 1, height: 46, color: C.line);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SecTitle(label),
      Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
        decoration: cardDeco(24),
        child: Row(children: [
          cell(Icons.square_foot_rounded, const Color(0xFF0E7490), trimNum(sq.roundToDouble()), 'Total sq.ft'),
          sep(),
          cell(Icons.receipt_outlined, C.v, '${bills.length}', 'Bills'),
          sep(),
          cell(Icons.person_outline_rounded, const Color(0xFF5B3FD1), '${ppl.length}', 'Customers'),
          sep(),
          cell(Icons.payments_outlined, C.ok, inr0(received), 'Received'),
        ]),
      ),
    ]);
  }
}


class _TodayMini extends StatelessWidget {
  const _TodayMini();
  @override
  Widget build(BuildContext context) {
    final t = todayStr();
    final got = st.receivedIn(t);
    final nb = st.bills.where((b) => b.billDate == t).length;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => collectedSheet(context),
      child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
        const Text('Today collected', style: TextStyle(fontSize: 11.5, color: C.mute)),
        Text(inr0(got), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: C.ok, height: 1.2)),
        Text('$nb new bill${nb == 1 ? '' : 's'} today', style: const TextStyle(fontSize: 11.5, color: C.mute)),
      ]),
    );
  }
}


class _WorkersCard extends StatefulWidget {
  const _WorkersCard();
  @override
  State<_WorkersCard> createState() => _WorkersCardState();
}

class _WorkersCardState extends State<_WorkersCard> {
  @override
  void initState() {
    super.initState();
    ws.load();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: ws,
        builder: (_, __) {
          final t = todayStr();
          final n = ws.list.length;
          final pr = ws.list.where((w) => w.att[t] == 'P' || w.att[t] == 'H').length;
          return Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              boxShadow: const [BoxShadow(color: Color(0x140B2A6B), blurRadius: 12, offset: Offset(0, 5))],
            ),
            child: Material(
              color: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18), side: const BorderSide(color: Color(0xFFE8EDF5))),
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const WorkersPage())),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(children: [
                  Row(children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(colors: [Color(0xFF2F63FF), C.nv]),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.badge_outlined, color: Colors.white, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text.rich(TextSpan(children: [
                        const TextSpan(text: 'Office Staff', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: C.ink)),
                        TextSpan(
                            text: '  ${monShort[int.parse(t.substring(5, 7)) - 1]}',
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: Color(0xFF1B2434))),
                      ])),
                    ),
                    if (n > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(color: const Color(0xFFE6F6EC), borderRadius: BorderRadius.circular(99)),
                        child: Text('Present $pr/$n',
                            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF0F7A3A))),
                      ),
                    const Icon(Icons.chevron_right_rounded, color: C.mute),
                  ]),
                  if (n == 0)
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Text('Add staff · attendance · salary',
                          style: TextStyle(fontSize: 13, color: Color(0xFF475569))),
                    )
                  else ...[
                    const SizedBox(height: 6),
                    for (final w in ws.list)
                      Builder(builder: (_) {
                        final mm = w.month(t.substring(0, 7));
                        final today = w.att[t];
                        Widget pill(String n, String l, Color c) => Container(
                              margin: const EdgeInsets.only(right: 6),
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                  color: c.withValues(alpha: .09), borderRadius: BorderRadius.circular(8)),
                              child: Text.rich(TextSpan(children: [
                                TextSpan(text: n, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: c)),
                                TextSpan(text: ' $l', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500, color: c)),
                              ])),
                            );
                        Widget stat(String v, String l, Color c, [int f = 2]) => Expanded(
                              flex: f,
                              child: Column(children: [
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(v, style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700, color: c)),
                                ),
                                const SizedBox(height: 2),
                                Text(l, style: const TextStyle(fontSize: 11.5, color: Color(0xFF1B2434))),
                              ]),
                            );
                        Widget sep() => Container(width: 1, height: 30, color: const Color(0xFFE2E8F0));
                        return Container(
                          margin: const EdgeInsets.only(top: 10),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: const Color(0xFFE6EBF3)),
                          ),
                          child: Column(children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
                              child: Row(children: [
                                WAvatar(w, size: 46),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Text(w.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: C.ink)),
                                    Text(w.role.isEmpty ? 'Staff' : w.role,
                                        style: const TextStyle(fontSize: 12.5, color: Color(0xFF1B2434))),
                                  ]),
                                ),
                                Column(children: [
                                  Container(
                                    width: 30,
                                    height: 30,
                                    decoration: BoxDecoration(
                                      color: today == 'P'
                                          ? const Color(0xFF16A34A)
                                          : today == 'A'
                                              ? const Color(0xFFDC2626)
                                              : today == 'H'
                                                  ? const Color(0xFFD97706)
                                                  : const Color(0xFFE2E8F0),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      today == 'P'
                                          ? Icons.check_rounded
                                          : today == 'A'
                                              ? Icons.close_rounded
                                              : today == 'H'
                                                  ? Icons.timelapse_rounded
                                                  : Icons.remove_rounded,
                                      size: 19,
                                      color: today == null ? const Color(0xFF94A3B8) : Colors.white,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  const Text('Today', style: TextStyle(fontSize: 10.5, color: Color(0xFF1B2434))),
                                ]),
                              ]),
                            ),
                            const Divider(height: 1, color: Color(0xFFE6EBF3)),
                            Container(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF7F9FD),
                                borderRadius:
                                    w.loanLeft > 0 ? null : const BorderRadius.vertical(bottom: Radius.circular(14)),
                              ),
                              child: Row(children: [
                                stat('${mm.p}', 'Came', const Color(0xFF0F7A3A)),
                                sep(),
                                stat('${mm.a}', 'Absent', const Color(0xFFDC2626)),
                                sep(),
                                stat('${mm.h}', 'Half', const Color(0xFFD97706)),
                                sep(),
                                stat(inr0(max(0, mm.left)), 'Balance', C.nv, 3),
                              ]),
                            ),
                            if (w.loanLeft > 0)
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(vertical: 6),
                                decoration: const BoxDecoration(
                                  color: Color(0xFFFEF2F2),
                                  borderRadius: BorderRadius.vertical(bottom: Radius.circular(14)),
                                ),
                                child: Text('Borrow left ${inr0(w.loanLeft)}',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFFB91C1C))),
                              ),
                          ]),
                        );
                      }),
                  ],
                ]),
                ),
              ),
            ),
          );
        },
      );
}


/* ---------------- MANAGE: STAFF + BUSINESS ---------------- */
class ManageBoxes extends StatefulWidget {
  const ManageBoxes({super.key});
  @override
  State<ManageBoxes> createState() => _ManageBoxesState();
}

class _ManageBoxesState extends State<ManageBoxes> {
  final _sc = ScrollController();
  int at = 0; // which half is in sight, for the dots

  @override
  void initState() {
    super.initState();
    ws.load();
    bz.load();
    _sc.addListener(() {
      final n = _sc.offset > _sc.position.maxScrollExtent / 2 ? 1 : 0;
      if (n != at) setState(() => at = n);
    });
  }

  @override
  void dispose() {
    _sc.dispose();
    super.dispose();
  }

  /// One box: its colour gets deep towards the bottom, the picture is on top and everything starts at the left.
  Widget _box(double w, Color a, Color b, IconData icon, String title, String sub, String v, String l, Widget Function() page) => Container(
        width: w,
        height: w / .7, // 700 × 1000
        decoration: BoxDecoration(
          gradient: LinearGradient(begin: const Alignment(-.14, -1), end: const Alignment(.14, 1), colors: [a, b], stops: const [.05, .88]),
          borderRadius: BorderRadius.circular(16),
          boxShadow: const [BoxShadow(color: Color(0x330B2A6B), blurRadius: 13, offset: Offset(0, 6))],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => page())),
              child: Stack(children: [
                Positioned(
                  right: -w * .2,
                  bottom: -w * .22,
                  child: Container(
                      width: w * .6, height: w * .6, decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0x17FFFFFF))),
                ),
                Positioned.fill(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(w * .1, w * .1, w * .1, w * .09),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.topLeft,
                      child: SizedBox(
                        width: w * .8,
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Container(
                            width: 62,
                            height: 62,
                            decoration: BoxDecoration(color: const Color(0x29FFFFFF), borderRadius: BorderRadius.circular(18)),
                            child: Icon(icon, color: Colors.white, size: 33),
                          ),
                          const SizedBox(height: 15),
                          FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(title,
                                  style: const TextStyle(fontSize: 19, height: 1.2, fontWeight: FontWeight.w600, letterSpacing: -.3, color: Colors.white))),
                          const SizedBox(height: 2),
                          FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(sub, style: const TextStyle(fontSize: 12.5, height: 1.3, fontWeight: FontWeight.w400, color: Color(0xF2FFFFFF)))),
                          const SizedBox(height: 16),
                          Stack(children: [
                            Container(height: 2, decoration: BoxDecoration(color: const Color(0x3DFFFFFF), borderRadius: BorderRadius.circular(2))),
                            Container(
                                width: 26, height: 2, decoration: BoxDecoration(color: const Color(0xB8FFFFFF), borderRadius: BorderRadius.circular(2))),
                          ]),
                          const SizedBox(height: 14),
                          FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(v, style: TextStyle(fontSize: 20.7, height: 1.2, fontWeight: FontWeight.w600, letterSpacing: -.3, color: Color.lerp(a, Colors.white, .76)))),
                          const SizedBox(height: 1),
                          Text(l, style: TextStyle(fontSize: 11.5, height: 1.3, fontWeight: FontWeight.w500, color: Color.lerp(a, Colors.white, .76))),
                        ]),
                      ),
                    ),
                  ),
                ),
              ]),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([ws, bz, Store.i]),
        builder: (_, __) {
          Future.microtask(bz.syncUsage); // what the bills used is taken from the stock
          final t = todayStr();
          final n = ws.list.length, came = ws.list.where((w) => w.att[t] == 'P' || w.att[t] == 'H').length;
          final jobs = openJobs().where((x) => x.left > 0).length;
          final month = Store.i.bills
              .where((b) => !b.estimate && b.billDate.startsWith(t.substring(0, 7)))
              .fold(0.0, (s, b) => s + b.t.grand);
          return LayoutBuilder(builder: (_, c) {
            const gap = 7.0, side = 16.0; // the row goes to the edges of the phone, over the page's own margin
            final full = c.maxWidth + side * 2, w = min(230.0, (full - side - gap * 2 - 33) / 2); // two whole ones and a bit of the third
            final l = [
              _box(w, const Color(0xFF2A55E0), const Color(0xFF030B2B), Icons.groups_outlined, 'Office Staff', 'Login, salary',
                  n == 0 ? '—' : '$came/$n', 'came today', () => const WorkersPage()),
              _box(w, const Color(0xFF7C3AED), const Color(0xFF1E0550), Icons.business_center_outlined, 'Business', 'Rent, stock, labour',
                  inrC(bizToPay()), 'to pay', () => const BusinessPage()),
              _box(w, const Color(0xFFE8640C), const Color(0xFFB23C05), Icons.print_outlined, 'Printing', 'Flex, size, pass', '$jobs',
                  'to print', () => const PrintingPage()),
              _box(w, const Color(0xFF0F8F63), const Color(0xFF07603F), Icons.receipt_long_outlined, 'Statement', 'Shop work, PDF',
                  inrC(month), 'this month', () => const StatementPage()),
            ];
            return Column(children: [
              SizedBox(
                height: w / .7 + 18,
                child: OverflowBox(
                  minWidth: full,
                  maxWidth: full,
                  child: Swing(
                    child: ListView.separated(
                      controller: _sc,
                      scrollDirection: Axis.horizontal,
                      physics: const TwoStops(),
                      padding: const EdgeInsets.fromLTRB(side, 0, side, 18),
                      itemCount: l.length,
                      separatorBuilder: (_, __) => const SizedBox(width: gap),
                      itemBuilder: (_, i) => l[i],
                    ),
                  ),
                ),
              ),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                for (var i = 0; i < 2; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    width: i == at ? 20 : 7,
                    height: 7,
                    decoration: BoxDecoration(color: i == at ? C.nv : const Color(0xFFC7D2E5), borderRadius: BorderRadius.circular(9)),
                  ),
              ]),
            ]);
          });
        },
      );
}


/// Everything about the staff goes: the list, attendance, payments and their logins. The owner stays.
Future<void> clearAllStaff(BuildContext context) async {
  final n = ws.list.length, m = cloud.members.length;
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('Clear all staff?'),
      content: Text('$n staff, all their attendance and payments, and $m staff logins will be deleted. This cannot be undone.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
        FilledButton(
            style: FilledButton.styleFrom(backgroundColor: C.red),
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Delete all')),
      ],
    ),
  );
  if (ok != true) return;
  var bad = 0;
  for (final mb in [...cloud.members]) {
    try {
      await cloud.removeMember(mb.id);
    } catch (_) {
      bad++;
    }
  }
  ws.list.clear();
  await ws.save();
  try {
    await cloud.sync();
  } catch (_) {}
  if (context.mounted) toast(context, bad == 0 ? 'All staff cleared' : 'Staff cleared · $bad logins need internet, try again');
}


/// The owner's own password: the old one, then the new one twice.
Future<void> changeOwnerPassword(BuildContext context) async {
  final old = TextEditingController(), nw = TextEditingController(), again = TextEditingController();
  String? err;
  var busy = false;
  await showDialog<void>(
    context: context,
    builder: (c) => StatefulBuilder(builder: (c, set) {
      Widget f(TextEditingController t, String l) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: TextField(
              controller: t,
              obscureText: true,
              decoration: InputDecoration(
                labelText: l,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          );
      Future<void> save() async {
        if (nw.text.length < 6) return set(() => err = 'New password must have 6 letters or more.');
        if (nw.text != again.text) return set(() => err = 'The two new passwords are not the same.');
        set(() {
          busy = true;
          err = null;
        });
        try {
          await cloud.ownerPassword(old.text, nw.text);
          if (c.mounted) Navigator.pop(c);
          if (context.mounted) toast(context, 'Password changed');
        } on CloudErr catch (e) {
          set(() {
            busy = false;
            err = e.status == 403 || e.status == 401 ? 'Old password is wrong.' : e.msg;
          });
        }
      }

      return AlertDialog(
        title: const Text('Change password'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          f(old, 'Old password'),
          f(nw, 'New password'),
          f(again, 'New password again'),
          if (err != null) Text(err!, style: const TextStyle(color: C.red, fontSize: 13)),
        ]),
        actions: [
          TextButton(onPressed: busy ? null : () => Navigator.pop(c), child: const Text('Cancel')),
          FilledButton(onPressed: busy ? null : save, child: Text(busy ? 'Saving…' : 'Save')),
        ],
      );
    }),
  );
}


/// A heading over a list: the words, then a thin line to the end.
class _ListHead extends StatelessWidget {
  final String t;
  const _ListHead(this.t);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(2, 6, 2, 12),
        child: Text(t, style: const TextStyle(fontSize: 17, height: 1.25, fontWeight: FontWeight.w600, letterSpacing: -.1, color: Color(0xFF0B1220))),
      );
}

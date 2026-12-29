import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'cloud.dart';
import 'data.dart';
import 'face.dart';
import 'lock.dart';
import 'login.dart';
import 'main.dart';
import 'printing.dart';
import 'trip.dart';
import 'ui.dart';
import 'workers.dart';

/* ---------------- THE LOOK: dark below, light above ---------------- */

const kAdv = Color(0xFF15803D), kBorrow = Color(0xFFD61F26);
const _soft = Color(0xFF475569);
const _box = Color(0xFFDDE4F0);

const topBlue = LinearGradient(
    begin: Alignment.bottomCenter,
    end: Alignment.topCenter,
    colors: [Color(0xFF061539), Color(0xFF0B2A6B), Color(0xFF1A44B4), Color(0xFF2F5BD8)],
    stops: [0, .38, .78, 1]);

/// A page with a blue top that the first white box sits on.
class BluePage extends StatelessWidget {
  final String? title, sub;
  final double high, over; // how far the first box goes up into the blue
  final bool back;
  final Widget? head; // instead of the title
  final bool wide; // the head uses the whole line, beside the menu
  final bool white; // login and face pages: everything on plain white
  final Widget? face; // a round picture on the edge of the first box
  final List<Widget> actions;
  final List<Widget> children;
  final Future<void> Function()? refresh;
  const BluePage(
      {super.key,
      this.title,
      this.sub,
      this.high = 134,
      this.over = 34,
      this.back = true,
      this.head,
      this.wide = false,
      this.white = false,
      this.face,
      this.actions = const [],
      this.refresh,
      required this.children});

  @override
  Widget build(BuildContext context) {
    final q = MediaQuery.of(context), top = q.padding.top + high;
    final body = SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: q.size.height),
        child: Stack(children: [
          if (!white) Container(height: top, decoration: const BoxDecoration(gradient: topBlue)),
          if (title != null || head != null)
            Positioned(
              left: wide ? 20 : 60,
              right: wide ? 52 : 60,
              top: q.padding.top,
              height: high - over - (face == null ? 0 : 50),
              child: Center(
                child: head ??
                    Column(mainAxisSize: MainAxisSize.min, children: [
                      if (sub != null)
                        Text(sub!, style: const TextStyle(fontSize: 13.5, color: Color(0xD9FFFFFF), height: 1.5)),
                      FittedBox(
                          child: Text(title!,
                              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: Colors.white))),
                    ]),
              ),
            ),
          if (back)
            Positioned(
              left: 6,
              top: q.padding.top + 6,
              child: IconButton(
                  onPressed: () => Navigator.maybePop(context),
                  icon: Icon(Icons.arrow_back_rounded, color: white ? C.nv : Colors.white)),
            ),
          Positioned(right: 6, top: q.padding.top + 6, child: Row(children: actions)),
          Padding(
            padding: EdgeInsets.fromLTRB(16, top - over, 16, 26 + q.padding.bottom),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
          ),
          if (face != null) Positioned(left: 0, right: 0, top: top - over - 50, child: Center(child: face!)),
        ]),
      ),
    );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: white
          ? darkIcons
          : darkIcons.copyWith(
              statusBarColor: Colors.transparent, statusBarIconBrightness: Brightness.light, statusBarBrightness: Brightness.dark),
      child: Scaffold(
        backgroundColor: white ? Colors.white : const Color(0xFFF6F8FD),
        body: Stack(fit: StackFit.expand, children: [
          refresh == null ? body : RefreshIndicator(color: C.nv, edgeOffset: q.padding.top, onRefresh: refresh!, child: body),
          // the phone's time and battery stay white on blue, also when the page is moved up
          Positioned(
              left: 0, right: 0, top: 0, height: q.padding.top, child: IgnorePointer(child: ColoredBox(color: white ? Colors.white : topBlue.colors.first))),
        ]),
      ),
    );
  }
}

class Panel extends StatelessWidget {
  final Widget child;
  final EdgeInsets pad;
  final double top;
  final Color? edge;
  final bool flat; // on a white page there is no box to be seen
  const Panel(
      {super.key,
      required this.child,
      this.pad = const EdgeInsets.fromLTRB(18, 18, 18, 18),
      this.top = 0,
      this.edge,
      this.flat = false});
  @override
  Widget build(BuildContext context) => Container(
        margin: EdgeInsets.only(top: top),
        padding: pad,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: edge == null ? null : Border.all(color: edge!, width: 1.6),
          boxShadow: flat ? null : const [BoxShadow(color: Color(0x1A0B2A6B), blurRadius: 24, offset: Offset(0, 8))],
        ),
        child: Material(color: Colors.transparent, child: child),
      );
}

/// The owner's or the staff's picture in a round frame.
Widget roundFace(bool staff, {double size = 100, bool frame = true}) => Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: frame ? Border.all(color: Colors.white, width: 5) : null,
        boxShadow: frame ? const [BoxShadow(color: Color(0x40071A45), blurRadius: 16, offset: Offset(0, 6))] : null,
      ),
      child: ClipOval(child: Image.asset(staff ? 'assets/img/av_staff.png' : 'assets/img/av_owner.png', fit: BoxFit.cover)),
    );

/// ✓ present, – half day, ✕ absent; an empty ring when nothing is known.
Widget markIcon(String? k, [double size = 24]) => k == null
    ? Container(
        width: size,
        height: size,
        decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0xFFD5DEEC), width: 1.6)))
    : Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: switch (k) { 'P' => const Color(0xFF16A34A), 'H' => const Color(0xFFF59E0B), _ => const Color(0xFFDC2626) }),
        child: Icon(switch (k) { 'P' => Icons.check_rounded, 'H' => Icons.remove_rounded, _ => Icons.close_rounded },
            size: size * .72, color: Colors.white),
      );

String halfNum(double v) => v == v.floorToDouble() ? '${v.toInt()}' : v < 1 ? '½' : '${v.floor()}½';
String monthName(String m) => monFull[int.parse(m.substring(5, 7)) - 1];

class DaysBoxes extends StatelessWidget {
  final WMonth m;
  const DaysBoxes(this.m, {super.key});
  @override
  Widget build(BuildContext context) => Row(children: [
        for (final (k, n, l) in [('P', m.p, 'Present'), ('H', m.h, 'Half day'), ('A', m.a, 'Absent')]) ...[
          if (k != 'P') const SizedBox(width: 11),
          Expanded(
            child: Container(
              padding: const EdgeInsets.fromLTRB(4, 13, 4, 11),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), border: Border.all(color: _box, width: 1.3)),
              child: Column(children: [
                markIcon(k, 26),
                const SizedBox(height: 6),
                Text('$n', style: const TextStyle(fontSize: 25, height: 1.15, fontWeight: FontWeight.w800, color: C.nv)),
                Text(l, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: Color(0xFF334155))),
              ]),
            ),
          ),
        ],
      ]);
}

/// Salary, advance, borrow and this month's cut, in four white boxes.
class MoneyTiles extends StatelessWidget {
  final Worker w;
  final String m;
  const MoneyTiles(this.w, this.m, {super.key});
  @override
  Widget build(BuildContext context) {
    final mm = w.month(m);
    Widget one(String l, double v, Color c) => Expanded(
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 10, 14),
            decoration: BoxDecoration(
                color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: _box, width: 1.3)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(l, style: const TextStyle(fontSize: 13, color: Color(0xFF334155))),
              const SizedBox(height: 3),
              FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(inrC(v), style: TextStyle(fontSize: 21.5, fontWeight: FontWeight.w800, color: c))),
            ]),
          ),
        );
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(children: [
        Row(children: [one('Salary', w.salary, C.nv), const SizedBox(width: 12), one('Advance taken', mm.adv, kAdv)]),
        const SizedBox(height: 12),
        Row(children: [one('Borrow left', w.loanLeft, kBorrow), const SizedBox(width: 12), one('Cut this month', mm.cut, C.nv)]),
      ]),
    );
  }
}

/// One line of money: name (and a small note), then the amount.
Widget moneyLine(String l, String v, {String note = '', Color c = C.nv, bool last = false}) => Container(
      padding: const EdgeInsets.symmetric(vertical: 11),
      decoration: last ? null : const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFE6EBF3)))),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(l, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: Color(0xFF334155))),
            if (note.isNotEmpty) Text(note, style: const TextStyle(fontSize: 12.5, color: Color(0xFF64748B))),
          ]),
        ),
        const SizedBox(width: 10),
        Text(v, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: c)),
      ]),
    );

Widget navyBar(String l, String v) => Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(color: C.nv, borderRadius: BorderRadius.circular(16)),
      child: Row(children: [
        Text(l, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: Colors.white)),
        const SizedBox(width: 12),
        Expanded(
          child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(v, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: Colors.white))),
        ),
      ]),
    );

/// How the month's salary was worked out; the same lines for the owner and the staff.
List<Widget> monthLines(Worker w, String m, {bool owner = false}) {
  final mm = w.month(m);
  final paid = w.tx.where((t) => t.kind == 'sal' && t.date.startsWith(m)).toList();
  return [
    moneyLine('Monthly salary', inrC(w.salary)),
    if (mm.byDays)
      moneyLine('Earned', inrC(mm.earned), note: '${halfNum(mm.worked)} days × ${inrC(mm.perDay)}')
    else ...[
      if (mm.base < w.salary - .5) moneyLine('This month', inrC(mm.base), note: 'From ${nice(w.from)}'),
      if (mm.missed > 0)
        moneyLine('Leave cut', '− ${inrC(mm.leaveCut)}',
            note: '${[
              if (mm.a > 0) '${mm.a} absent',
              if (mm.h > 0) '${mm.h} half day',
            ].join(' + ')} = ${halfNum(mm.missed)} × ${inrC(mm.perDay)}'),
    ],
    if (mm.od > 0) moneyLine('Extra OD', '+ ${inrC(mm.od)}', c: kAdv),
    if (mm.adv > 0) moneyLine('Advance taken', '− ${inrC(mm.adv)}', c: kAdv),
    if (mm.cut > 0) moneyLine('Borrow cut', '− ${inrC(mm.cut)}', c: kBorrow),
    for (final t in paid) moneyLine('Salary paid', '− ${inrC(t.amt)}', note: nice(t.on.isEmpty ? t.date : t.on)),
    navyBar(owner ? 'To give' : 'To get', inrC(max(0, mm.left))),
    Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Text(
          paid.isEmpty
              ? 'Not paid yet'
              : '${mm.left >= 1 ? 'Part paid' : 'Paid'} on ${nice(paid.last.on.isEmpty ? paid.last.date : paid.last.on)}',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 13.5, color: _soft)),
    ),
  ];
}

/// The month as a calendar with a mark on every day.
class MarkCalendar extends StatelessWidget {
  final Worker w;
  final String m;
  final void Function(String day)? onDay;
  const MarkCalendar(this.w, this.m, {super.key, this.onDay});
  @override
  Widget build(BuildContext context) {
    final y = int.parse(m.substring(0, 4)), mo = int.parse(m.substring(5, 7)), today = todayStr();
    final first = DateTime(y, mo, 1).weekday, n = DateTime(y, mo + 1, 0).day;
    Widget day(int d) {
      final key = ymd(DateTime(y, mo, d)), k = w.att[key], sun = DateTime(y, mo, d).weekday == 7;
      return GestureDetector(
        onTap: onDay == null ? null : () => onDay!(key),
        child: Container(
          height: 54,
          decoration: BoxDecoration(
            color: key == today ? const Color(0xFFEEF3FF) : const Color(0xFFF8FAFF),
            borderRadius: BorderRadius.circular(11),
            border: key == today ? Border.all(color: C.v, width: 1.4) : null,
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text('$d',
                style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: key.compareTo(today) > 0 || (sun && k == null) ? const Color(0xFFA3AEC0) : const Color(0xFF334155))),
            const SizedBox(height: 3),
            if (k != null)
              markIcon(k, 21)
            else
              SizedBox(
                  height: 21,
                  child: sun ? const Text('Sun', style: TextStyle(fontSize: 11, color: Color(0xFFA3AEC0))) : null),
          ]),
        ),
      );
    }

    return Column(children: [
      Row(children: [
        for (final d in const ['M', 'T', 'W', 'T', 'F', 'S', 'S'])
          Expanded(
              child: Center(
                  child: Text(d, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF64748B))))),
      ]),
      for (var r = 0; r * 7 < first - 1 + n; r++)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(children: [
            for (var c = 0; c < 7; c++) ...[
              if (c > 0) const SizedBox(width: 6),
              Expanded(child: r * 7 + c - first + 2 >= 1 && r * 7 + c - first + 2 <= n ? day(r * 7 + c - first + 2) : const SizedBox()),
            ],
          ]),
        ),
    ]);
  }
}

Widget panelTitle(String t, [Widget? right]) => Row(children: [
      Expanded(child: Text(t, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700, color: C.nv))),
      if (right != null) right,
    ]);

Widget blueChip(String t) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(color: const Color(0xFFEEF3FF), borderRadius: BorderRadius.circular(20)),
      child: Text(t, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: C.nv)),
    );

/* ---------------- STAFF: MONEY PAGES ---------------- */

class MonthPage extends StatelessWidget {
  final Worker w;
  final String m;
  const MonthPage(this.w, this.m, {super.key});
  @override
  Widget build(BuildContext context) {
    final adv = w.tx.where((t) => t.kind == 'adv' && t.date.startsWith(m)).toList()..sort((a, b) => a.date.compareTo(b.date));
    return BluePage(title: monthName(m), high: 142, children: [
      Panel(
          pad: const EdgeInsets.fromLTRB(18, 7, 18, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: monthLines(w, m))),
      if (adv.isNotEmpty)
        Panel(
          top: 14,
          pad: const EdgeInsets.fromLTRB(18, 16, 18, 6),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            panelTitle('Advances this month'),
            for (final t in adv) moneyLine(nice(t.date), inrC(t.amt), note: cleanNote(t.note), c: kAdv, last: t == adv.last),
          ]),
        ),
      Panel(
        top: 14,
        pad: const EdgeInsets.fromLTRB(14, 16, 14, 16),
        child: Column(children: [
          panelTitle('Days', blueChip('${halfNum(w.month(m).worked)} days')),
          const SizedBox(height: 12),
          MarkCalendar(w, m),
        ]),
      ),
    ]);
  }
}

/// "Festival · Cash" is written by the owner's page; the staff sees only what it was for.
String cleanNote(String n) => n.replaceAll(RegExp(r' · (UPI|Cash)$'), '');

class BorrowPage extends StatelessWidget {
  final Worker w;
  const BorrowPage(this.w, {super.key});
  @override
  Widget build(BuildContext context) => BluePage(title: 'Borrow', high: 142, children: [
        BorrowBox(w),
        ...borrowList(w, 14),
        Container(
          margin: const EdgeInsets.only(top: 14),
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(color: const Color(0xFFEEF2F8), borderRadius: BorderRadius.circular(18)),
          child: const Row(children: [
            Icon(Icons.lock_outline_rounded, size: 20, color: Color(0xFF64748B)),
            SizedBox(width: 12),
            Expanded(child: Text('Only the owner can change these.', style: TextStyle(fontSize: 13.5, color: Color(0xFF64748B)))),
          ]),
        ),
      ]);
}

class BorrowBox extends StatelessWidget {
  final Worker w;
  const BorrowBox(this.w, {super.key});
  @override
  Widget build(BuildContext context) {
    final got = w.sum('loan'), left = w.loanLeft;
    Widget one(String l, double v, [Color c = C.nv]) => Expanded(
          child: Column(children: [
            Text(l, style: const TextStyle(fontSize: 13, color: _soft)),
            const SizedBox(height: 2),
            FittedBox(child: Text(inrC(v), style: TextStyle(fontSize: 19.5, fontWeight: FontWeight.w800, color: c))),
          ]),
        );
    return Panel(
      child: Column(children: [
        Row(children: [one('Taken', got), one('Cut so far', got - left), one('Left', left, kBorrow)]),
        const SizedBox(height: 14),
        ClipRRect(
          borderRadius: BorderRadius.circular(9),
          child: LinearProgressIndicator(
              value: got <= 0 ? 0 : left / got, minHeight: 11, color: kBorrow, backgroundColor: const Color(0xFFE2E8F0)),
        ),
        const SizedBox(height: 12),
        Text(
            got <= 0
                ? 'No borrow taken'
                : left < 1
                    ? 'All of it is over'
                    : w.emi > 0
                        ? '${inrC(w.emi)} is cut every month · ${(left / w.emi).ceil()} ${(left / w.emi).ceil() == 1 ? 'month' : 'months'} more'
                        : 'The monthly cut is not fixed',
            style: const TextStyle(fontSize: 13.5, color: _soft)),
      ]),
    );
  }
}

List<Widget> borrowList(Worker w, double top) {
  final l = w.tx.where((t) => t.kind == 'loan' || t.kind == 'rep').toList()..sort((a, b) => a.date.compareTo(b.date));
  if (l.isEmpty) return const [];
  var left = 0.0;
  final rows = <(WTx, double)>[];
  for (final t in l) {
    left += t.kind == 'loan' ? t.amt : -t.amt;
    rows.add((t, max(0, left)));
  }
  return [
    Panel(
      top: top,
      pad: const EdgeInsets.fromLTRB(18, 16, 18, 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        panelTitle('Month by month'),
        for (final (t, x) in rows.reversed)
          t.kind == 'loan'
              ? moneyLine(nice(t.date), '+ ${inrC(t.amt)}', note: 'Borrow taken · left ${inrC(x)}', c: kBorrow, last: t == rows.first.$1)
              : moneyLine('${monthName(t.date)} ${t.date.substring(0, 4)}', '− ${inrC(t.amt)}',
                  note: 'Cut from salary · left ${inrC(x)}', last: t == rows.first.$1),
      ]),
    ),
  ];
}

class OldMonthsPage extends StatelessWidget {
  final Worker w;
  const OldMonthsPage(this.w, {super.key});
  @override
  Widget build(BuildContext context) {
    final now = todayStr().substring(0, 7);
    final l = <String>{for (final d in w.att.keys) d.substring(0, 7), for (final t in w.tx) t.date.substring(0, 7)}
        .where((m) => m.compareTo(now) < 0)
        .toList()
      ..sort((a, b) => b.compareTo(a));
    return BluePage(title: 'Old months', high: 142, children: [
      Panel(
        pad: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
        child: l.isEmpty
            ? const Padding(
                padding: EdgeInsets.symmetric(vertical: 26),
                child: Text('No old months yet', textAlign: TextAlign.center, style: TextStyle(fontSize: 15, color: _soft)))
            : Column(children: [
                for (final m in l)
                  _go(context, '${monthName(m)} ${m.substring(0, 4)}', () => MonthPage(w, m),
                      note: '${halfNum(w.month(m).worked)} days · paid ${inrC(w.month(m).paid)}', last: m == l.last),
              ]),
      ),
    ]);
  }
}

/// Leaves the account on this phone; always in sight, not only in the menu.
Widget logoutBtn(BuildContext context) => SizedBox(
      height: 52,
      child: OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
            foregroundColor: C.red,
            backgroundColor: Colors.white,
            side: const BorderSide(color: Color(0xFFF3C6C6), width: 1.4),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18))),
        onPressed: () => signOutAsk(context),
        icon: const Icon(Icons.logout_rounded, size: 21),
        label: const Text('Logout', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
      ),
    );

Widget _go(BuildContext context, String t, Widget Function() page, {String note = '', bool last = false}) => InkWell(
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => page())),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 13),
        decoration: last ? null : const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFE6EBF3)))),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: C.nv)),
              if (note.isNotEmpty) Text(note, style: const TextStyle(fontSize: 12.5, color: Color(0xFF64748B))),
            ]),
          ),
          const Icon(Icons.chevron_right_rounded, color: C.nv),
        ]),
      ),
    );

/* ---------------- EVERY DAY: FIRST THE FACE ---------------- */

String hello() {
  final h = DateTime.now().hour;
  return h < 12 ? 'Good morning' : h < 17 ? 'Good afternoon' : 'Good evening';
}

String longDay([DateTime? x]) {
  final d = x ?? DateTime.now();
  const w = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
  return '${w[d.weekday - 1]}, ${d.day} ${monFull[d.month - 1]}';
}

/// The first page of a day: a face scan, then the app opens.
class DayGate extends StatelessWidget {
  final bool staff, busy, register;
  final String name;
  final String? err;
  final VoidCallback onScan;
  final Widget below;
  final List<Widget> actions;
  final bool back;
  const DayGate(
      {super.key,
      this.back = false,
      required this.staff,
      required this.name,
      required this.onScan,
      required this.below,
      this.busy = false,
      this.register = false,
      this.err,
      this.actions = const []});
  @override
  Widget build(BuildContext context) => FacePage(
        back: back,
        label: register ? 'Face registration' : 'Attendance',
        title: longDay(),
        name: hello(),
        up: true,
        busy: busy,
        onScan: onScan,
        actions: actions,
        note: err == null && !register
            ? null
            : Column(children: [
                if (register)
                  const Text('Only once. The numbers of your face are saved on your server, only for attendance.',
                      textAlign: TextAlign.center, style: TextStyle(fontSize: 13, height: 1.4, color: _soft)),
                if (err != null) ErrLine(err!),
              ]),
        end: below,
      );
}

/// The owner's morning attendance (and the face registration before the first one), opened from the Attendance box on Home.
class OwnerGate extends StatefulWidget {
  const OwnerGate({super.key});
  @override
  State<OwnerGate> createState() => _OwnerGateState();
}

class _OwnerGateState extends State<OwnerGate> {
  Map? me;
  bool open = false, busy = false;
  String? err;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    try {
      final m = await cloud.api('GET', '/owner/me').timeout(const Duration(seconds: 6));
      if ((m['rec'] as Map)['in'] != null) {
        cloud.ownerDone(m['rec'] as Map);
        return _go(true);
      }
      if (mounted) setState(() => me = m);
    } catch (_) {
      if (mounted) toast(context, 'No internet');
      _go();
    }
  }

  Future<void> _go([bool done = false]) async {
    if (done) (await SharedPreferences.getInstance()).setString('owner_day', todayStr());
    if (!mounted || open) return;
    open = true;
    Navigator.pop(context);
  }

  Future<void> _send(Map<String, Object?> how) async {
    setState(() {
      busy = true;
      err = null;
    });
    try {
      final r = await cloud.api('POST', '/owner/att', {'kind': 'in', ...how});
      if (how['emb'] case final List<double> e) await AutoLock.i.keep(e);
      cloud.ownerDone(r['rec'] as Map);
      cloud.sync();
      if (!mounted) return;
      await Navigator.push(context,
          MaterialPageRoute(builder: (_) => DonePage(kind: 'in', name: ownerName(), staff: false, rec: r['rec'] as Map, pic: _pic)));
      await _go(true);
    } on CloudErr catch (e) {
      HapticFeedback.heavyImpact();
      if (e.status == 0) return _go();
      if (mounted) setState(() => err = e.msg);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Uint8List? _pic;
  Future<void> _scan() async {
    if (me!['face'] != true) {
      final s = await scanFace(context, register: true, title: 'Face registration', name: ownerName());
      if (s == null || !mounted) return;
      setState(() => busy = true);
      try {
        await cloud.api('POST', '/owner/face', {'emb': s.emb});
        me!['face'] = true;
        _pic = s.pic;
        await _send({'emb': s.emb.first});
      } on CloudErr catch (e) {
        if (mounted) setState(() => err = e.msg);
      } finally {
        if (mounted) setState(() => busy = false);
      }
      return;
    }
    final s = await scanFace(context, title: 'Morning attendance', name: ownerName());
    _pic = s?.pic;
    if (s != null && mounted) await _send({'emb': s.emb.first});
  }

  Future<void> _password() async {
    final c = TextEditingController();
    final pw = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        backgroundColor: Colors.white,
        title: const Text('Your password'),
        content: LoginField(c, 'Password', Icons.lock_outline_rounded, secret: true, onDone: () => Navigator.pop(d, c.text)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(d, c.text), child: const Text('Open')),
        ],
      ),
    );
    if (pw != null && pw.isNotEmpty && mounted) await _send({'password': pw});
  }

  @override
  Widget build(BuildContext context) {
    if (me == null) {
      return const Scaffold(backgroundColor: Colors.white, body: Center(child: CircularProgressIndicator(color: C.nv)));
    }
    return DayGate(
      back: true,
      staff: false,
      name: ownerName(),
      busy: busy,
      err: err,
      register: me!['face'] != true,
      onScan: _scan,
      below: TextButton(
          onPressed: busy ? null : _password,
          child: const Text('Use password', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: C.v))),
    );
  }
}

/// "P. Nagaraju" is greeted as Nagaraju.
String ownerName() {
  final n = Store.i.shop.owner.trim().split(RegExp(r'[\s.]+')).where((x) => x.length > 1).join(' ');
  return n.isEmpty ? 'Owner' : n;
}

/// Login or logout is saved: the time in big letters.
class DonePage extends StatefulWidget {
  final String kind, name;
  final bool staff;
  final Map rec;
  final Uint8List? pic; // the face of this scan
  const DonePage({super.key, required this.kind, required this.name, required this.rec, this.staff = true, this.pic});
  @override
  State<DonePage> createState() => _DonePageState();
}

class _DonePageState extends State<DonePage> {
  Timer? _t;
  @override
  void initState() {
    super.initState();
    _t = Timer(const Duration(seconds: 4), () {
      if (mounted && (ModalRoute.of(context)?.isCurrent ?? false)) Navigator.pop(context);
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final a = (widget.rec['in'] as num?)?.toInt(), b = (widget.rec['out'] as num?)?.toInt();
    final into = widget.kind == 'in', col = into ? const Color(0xFF16A34A) : C.v;
    final mins = a != null && b != null ? ((b - a) / 60000).round() : 0;
    return BluePage(
      back: false,
      white: true,
        high: 240,
      over: 146,
      head: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(longDay(), style: const TextStyle(fontSize: 14, color: Color(0xFF475569))),
          const SizedBox(height: 4),
          FittedBox(child: Text(widget.name, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: C.nv))),
        ]),
      children: [
          Panel(
                flat: true,
            pad: const EdgeInsets.fromLTRB(20, 34, 20, 20),
            child: Column(children: [
              TweenAnimationBuilder<double>(
                tween: Tween(begin: .4, end: 1),
                duration: const Duration(milliseconds: 700),
                curve: Curves.elasticOut,
                builder: (_, v, child) => Transform.scale(scale: v, child: child),
                child: widget.pic != null ? TickPhoto(widget.pic!, color: col, size: 196) : Container(
                  width: 128,
                  height: 128,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(shape: BoxShape.circle, color: col.withValues(alpha: .13)),
                  child: Container(
                      decoration: BoxDecoration(shape: BoxShape.circle, color: col),
                      child: const Icon(Icons.check_rounded, size: 66, color: Colors.white)),
                ),
              ),
              const SizedBox(height: 18),
              Text(into ? 'Morning attendance' : 'Evening attendance',
                  style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w800, color: C.nv, letterSpacing: -.3)),
              Text(clock((into ? a : b) ?? 0),
                  style: TextStyle(fontSize: 36, fontWeight: FontWeight.w800, color: col, letterSpacing: -.8)),
              const SizedBox(height: 14),
              InOut(a, b),
              if (!into)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(top: 12),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(color: const Color(0xFFEEF3FF), borderRadius: BorderRadius.circular(18)),
                  child: Column(children: [
                    const Text('Today', style: TextStyle(fontSize: 13, color: _soft)),
                    Text('${mins ~/ 60} h ${mins % 60} m · ${markOf(a, b) == 'H' ? 'Half day' : 'Full day'}',
                        style: const TextStyle(fontSize: 17.5, fontWeight: FontWeight.w700, color: C.nv)),
                  ]),
                ),
              const SizedBox(height: 18),
              BigBtn('OK', onTap: () => Navigator.pop(context)),
            ]),
          ),
      ],
    );
  }
}

class InOut extends StatelessWidget {
  final int? a, b;
  const InOut(this.a, this.b, {super.key});
  @override
  Widget build(BuildContext context) {
    Widget one(String l, int? ms, Color c) => Expanded(
          child: Column(children: [
            Text(l, style: const TextStyle(fontSize: 13, color: _soft)),
            const SizedBox(height: 2),
            Text(ms == null ? '--' : clock(ms),
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: ms == null ? const Color(0xFF94A3B8) : c)),
          ]),
        );
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 13),
      decoration: BoxDecoration(color: const Color(0xFFF3F6FC), borderRadius: BorderRadius.circular(18)),
      child: Row(children: [one('Morning', a, kAdv), one('Evening', b, C.v)]),
    );
  }
}

/* ---------------- STAFF HOME ---------------- */

class StaffHome extends StatefulWidget {
  const StaffHome({super.key});
  @override
  State<StaffHome> createState() => _StaffHomeState();
}

class _StaffHomeState extends State<StaffHome> with WidgetsBindingObserver {
  Map? me;
  Worker? w;
  String? err;
  bool busy = false;
  List<WTx> fresh = [];
  Timer? t;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    FaceNet.load().ignore(); // so that the scan opens at once
    _load();
    t = Timer.periodic(const Duration(seconds: 15), (_) {
      if (WidgetsBinding.instance.lifecycleState != AppLifecycleState.paused) _load();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) _load();
  }

  @override
  void dispose() {
    t?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final m = await cloud.api('GET', '/me');
      if (m['status'] == 'ok') Track.i.refresh();
      final x = m['money'] is Map ? Worker.fromJson(m['money'] as Map) : null;
      if (x != null) {
        _marks(x, m);
        await _news(x);
      }
      if (mounted) {
        setState(() {
          me = m;
          w = x;
          err = null;
        });
      }
    } on CloudErr catch (e) {
      if (e.status == 401) {
        await cloud.signOut();
        if (mounted) goStart(context);
        return;
      }
      if (mounted) setState(() => err = e.msg);
    }
  }

  /// The owner's phone may not have taken today's login yet: the marks here come from the server too.
  void _marks(Worker x, Map m) {
    ((m['days'] as Map?) ?? {}).forEach((d, r) {
      final a = ((r as Map)['in'] as num?)?.toInt(), b = (r['out'] as num?)?.toInt();
      if (a != null) x.att.putIfAbsent('$d', () => markOf(a, b));
    });
  }

  /// What the owner wrote since this phone last looked.
  Future<void> _news(Worker x) async {
    final sp = await SharedPreferences.getInstance(), key = 'seen_tx_${cloud.id}';
    final all = [for (final t in x.tx) jsonEncode(t.toJson())], was = sp.getStringList(key);
    if (was != null) {
      for (var i = 0; i < all.length; i++) {
        if (!was.contains(all[i])) fresh = [x.tx[i], ...fresh];
      }
      fresh = fresh.where((t) => all.contains(jsonEncode(t.toJson()))).toList();
    }
    if (was == null || was.length != all.length || fresh.isNotEmpty) await sp.setStringList(key, all);
  }

  Future<void> _mark(String kind) async {
    final s = await scanFace(context, title: kind == 'in' ? 'Morning attendance' : 'Evening attendance', name: '${me!['name']}');
    if (s == null || !mounted) return;
    setState(() {
      busy = true;
      err = null;
    });
    try {
      final r = await cloud.api('POST', '/att', {'kind': kind, 'emb': s.emb.first});
      await AutoLock.i.keep(s.emb.first);
      await _load();
      if (mounted) {
        await Navigator.push(
            context, MaterialPageRoute(builder: (_) => DonePage(kind: kind, name: '${me!['name']}', rec: r['rec'] as Map, pic: s.pic)));
      }
    } on CloudErr catch (e) {
      HapticFeedback.heavyImpact();
      _load();
      if (mounted) {
        setState(() => busy = false);
        if (await failSheet(context, e) && mounted) Future.microtask(() => _mark(kind));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _again() async {
    final s = await scanFace(context, register: true, title: 'Register again', name: '${me!['name']}');
    if (s == null || !mounted) return;
    setState(() => busy = true);
    try {
      await cloud.registerAgain(s.photos, s.emb);
      if (mounted) toast(context, 'Sent. The owner must say OK.');
      await _load();
    } on CloudErr catch (e) {
      if (mounted) setState(() => err = e.msg);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  /// The menu's dots are dark on the white page of somebody who waits for the owner.
  bool get _dark {
    final m = me;
    return m == null || m['status'] != 'ok';
  }

  List<Widget> get _menu => [
        PopupMenuButton<int>(
          color: Colors.white,
          iconColor: _dark ? C.nv : Colors.white,
          onSelected: (v) => v == 0 ? _again() : v == 2 ? lockSheet(context) : signOutAsk(context),
          itemBuilder: (_) => [
            if (me != null) const PopupMenuItem(value: 0, child: Text('Register face again')),
            const PopupMenuItem(value: 2, child: Text('Auto logout')),
            const PopupMenuItem(value: 1, child: Text('Logout')),
          ],
        ),
      ];

  @override
  Widget build(BuildContext context) {
    final m = me;
    if (m == null) {
      return Scaffold(
        backgroundColor: Colors.white,
        body: Center(
          child: err == null
              ? const CircularProgressIndicator(color: C.nv)
              : Padding(
                  padding: const EdgeInsets.all(30),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(err!, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, color: C.ink)),
                    const SizedBox(height: 18),
                    BigBtn('Try again', onTap: _load),
                    TextButton(onPressed: () => signOutAsk(context), child: const Text('Logout')),
                  ])),
        ),
      );
    }
    if (m['status'] != 'ok') return _wait(m);
    final rec = (((m['days'] as Map?) ?? {})[m['today']] as Map?) ?? {};
    return _home(m, rec);
  }

  Widget _wait(Map m) {
    final no = m['status'] == 'rejected';
    return BluePage(back: false, white: true, high: 126, actions: _menu, face: roundFace(true), refresh: _load, children: [
      Panel(
        flat: true,
        pad: const EdgeInsets.fromLTRB(20, 66, 20, 24),
        child: Column(children: [
          Text('${m['name']}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: C.nv)),
          Text('${m['email'] ?? ''}', style: const TextStyle(fontSize: 14, color: _soft)),
          const SizedBox(height: 26),
          Icon(no ? Icons.block_rounded : Icons.hourglass_top_rounded, size: 46, color: no ? kBorrow : const Color(0xFFF59E0B)),
          const SizedBox(height: 12),
          Text(no ? 'The owner did not accept this' : 'Waiting for owner OK',
              textAlign: TextAlign.center, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: C.ink)),
          const SizedBox(height: 8),
          Text(
              no
                  ? 'Talk to the owner. You can send new face photos from the menu at the top.'
                  : 'Tell the owner. This page opens by itself after the owner says OK.',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14, height: 1.5, color: _soft)),
          if (err != null) ErrLine(err!),
        ]),
      ),
      const SizedBox(height: 14),
      logoutBtn(context),
    ]);
  }

  Widget _home(Map m, Map rec) {
    final a = (rec['in'] as num?)?.toInt(), b = (rec['out'] as num?)?.toInt();
    final mo = '${m['today']}'.substring(0, 7), x = w, mm = x?.month(mo);
    return BluePage(
      back: false,
      high: 116,
      over: 38,
      wide: true,
      actions: _menu,
      refresh: _load,
      head: Row(children: [
        Expanded(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${m['name']}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 22, height: 1.25, fontWeight: FontWeight.w700, color: Colors.white)),
            Text([if ('${m['role'] ?? ''}'.isNotEmpty) '${m['role']}', monthName(mo)].join(' · '),
                maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13.5, color: Colors.white)),
          ]),
        ),
        if (mm != null) ...[
          const SizedBox(width: 10),
          Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
            const Text('Salary to get', style: TextStyle(fontSize: 13.5, color: Colors.white)),
            Text(inrC(max(0, mm.left)),
                style: const TextStyle(fontSize: 27, height: 1.2, fontWeight: FontWeight.w800, color: Colors.white, letterSpacing: -.6)),
          ]),
        ],
      ]),
      children: [
        for (final t in fresh.take(2))
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Panel(
              edge: C.v,
              pad: const EdgeInsets.fromLTRB(14, 13, 14, 13),
              child: Row(children: [
                const CircleAvatar(
                    radius: 20,
                    backgroundColor: C.nv,
                    child: Text('₹', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Colors.white))),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text.rich(
                        TextSpan(
                            text: switch (t.kind) {
                              'adv' => 'New advance ',
                              'loan' => 'New borrow ',
                              'rep' => 'Borrow cut ',
                              'od' => 'Extra OD ',
                              _ => 'Salary paid ',
                            },
                            children: [
                              TextSpan(
                                  text: inrC(t.amt),
                                  style: TextStyle(color: switch (t.kind) { 'loan' || 'rep' => kBorrow, _ => kAdv })),
                            ]),
                        style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: C.ink)),
                    Text([if (cleanNote(t.note).isNotEmpty) cleanNote(t.note), nice(t.on.isEmpty ? t.date : t.on)].join(' · '),
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, color: _soft)),
                  ]),
                ),
                blueChip('New'),
              ]),
            ),
          ),
        const TripBox(),
        Panel(
          pad: const EdgeInsets.fromLTRB(16, 16, 16, 16),
          child: Column(children: [
            panelTitle('Today', blueChip(b != null ? 'Both done' : a != null ? 'Morning done' : isSunday('${m['today']}') ? 'Holiday' : 'Not given')),
            const SizedBox(height: 12),
            InOut(a, b),
            if (err != null) ErrLine(err!),
            if (a == null && isSunday('${m['today']}')) ...[
              const SizedBox(height: 12),
              const Text('Sunday is a holiday', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: C.nv)),
              TextButton(
                  onPressed: busy ? null : () => _mark('in'),
                  child: const Text('Came to work today', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500, color: C.v))),
            ] else if (b == null) ...[
              const SizedBox(height: 14),
              BigBtn(a == null ? 'Attendance' : 'Evening attendance',
                  busy: busy, color: a == null ? kAdv : C.v, onTap: () => _mark(a == null ? 'in' : 'out')),
            ],
            if (m['again'] == true)
              const Padding(
                padding: EdgeInsets.only(top: 12),
                child: Text('Your new face photos are waiting for the owner. The old ones work until then.',
                    textAlign: TextAlign.center, style: TextStyle(fontSize: 13, height: 1.4, color: _soft)),
              ),
          ]),
        ),
        if (m['printer'] == true)
          Container(
            margin: const EdgeInsets.only(top: 14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              gradient: const LinearGradient(colors: [Color(0xFF061539), Color(0xFF0B2A6B), Color(0xFF1A44B4)]),
              boxShadow: const [BoxShadow(color: Color(0x400B2A6B), blurRadius: 16, offset: Offset(0, 6))],
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(22),
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const OperatorPage())),
                child: const Padding(
                  padding: EdgeInsets.fromLTRB(20, 34, 14, 34),
                  child: Row(children: [
                    DecoratedBox(
                      decoration: BoxDecoration(color: Color(0x24FFFFFF), borderRadius: BorderRadius.all(Radius.circular(20))),
                      child: SizedBox(width: 72, height: 72, child: Icon(Icons.print_rounded, size: 40, color: Colors.white)),
                    ),
                    SizedBox(width: 17),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Today printing',
                            style: TextStyle(fontSize: 22, height: 1.2, fontWeight: FontWeight.w700, color: Colors.white, letterSpacing: -.3)),
                        SizedBox(height: 4),
                        Text('Flex type, size, qty, pass', style: TextStyle(fontSize: 14.5, color: Color(0xFFDCE6FF))),
                      ]),
                    ),
                    Icon(Icons.chevron_right_rounded, color: Colors.white),
                  ]),
                ),
              ),
            ),
          ),
        if (x == null || mm == null)
          const Panel(
              top: 14,
              child: Text('Your salary details come here after the owner opens the app once.',
                  textAlign: TextAlign.center, style: TextStyle(fontSize: 14, height: 1.45, color: _soft)))
        else ...[
          Panel(
            top: 14,
            pad: const EdgeInsets.fromLTRB(16, 16, 16, 16),
            child: Column(children: [
              panelTitle('Days this month', blueChip('${halfNum(mm.worked)} days')),
              const SizedBox(height: 12),
              DaysBoxes(mm),
            ]),
          ),
          MoneyTiles(x, mo),
          Panel(
            top: 14,
            pad: const EdgeInsets.symmetric(horizontal: 18, vertical: 5),
            child: Column(children: [
              _go(context, 'This month details', () => MonthPage(x, mo)),
              _go(context, 'Borrow and cuts', () => BorrowPage(x)),
              _go(context, 'Old months', () => OldMonthsPage(x), last: true),
            ]),
          ),
        ],
        const SizedBox(height: 14),
        logoutBtn(context),
      ],
    );
  }
}

/* ---------------- OWNER: WHO CAME, AND WHEN ---------------- */

/// Minutes after the shop's time, or 0.
int lateBy(int? inMs) {
  if (inMs == null) return 0;
  final d = DateTime.fromMillisecondsSinceEpoch(inMs);
  return max(0, d.hour * 60 + d.minute - cloud.lateAt);
}

String _mins(int m) => m < 60 ? '$m min' : '${m ~/ 60} h${m % 60 == 0 ? '' : ' ${m % 60} m'}';

class AttRow extends StatelessWidget {
  final Widget pic;
  final String name, role;
  final int? a, b;
  final String? mark;
  final bool last, today;
  final VoidCallback? onTap;
  const AttRow(
      {super.key,
      required this.pic,
      required this.name,
      required this.role,
      required this.today,
      this.a,
      this.b,
      this.mark,
      this.last = false,
      this.onTap});
  @override
  Widget build(BuildContext context) {
    final late = lateBy(a);
    TextStyle s(Color c) => TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: c);
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: last ? null : const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFE6EBF3)))),
        child: Row(children: [
          pic,
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: C.ink)),
              Text(late > 0 ? 'Late ${_mins(late)}' : role,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.5, color: late > 0 ? const Color(0xFFB45309) : _soft)),
            ]),
          ),
          if (a != null) ...[
            SizedBox(width: 68, child: Text(clock(a!), textAlign: TextAlign.right, style: s(late > 0 ? const Color(0xFFB45309) : kAdv))),
            SizedBox(
                width: 68, child: Text(b == null ? '--' : clock(b!), textAlign: TextAlign.right, style: s(const Color(0xFF334155)))),
          ] else
            Text(switch (mark) { 'P' => 'Present', 'H' => 'Half day', 'A' when !today => 'Absent', _ => today ? 'Not come' : '--' },
                style: s(switch (mark) { 'P' => kAdv, 'H' => const Color(0xFFB45309), null when !today => _soft, _ => kBorrow })),
          const SizedBox(width: 9),
          markIcon(mark, 26),
        ]),
      ),
    );
  }
}

Widget _attHead() {
  const s = TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF64748B));
  return const Padding(
    padding: EdgeInsets.only(top: 8, bottom: 2),
    child: Row(children: [
      Expanded(child: Text('Name', style: s)),
      SizedBox(width: 68, child: Text('Login', textAlign: TextAlign.right, style: s)),
      SizedBox(width: 68, child: Text('Logout', textAlign: TextAlign.right, style: s)),
      SizedBox(width: 35),
    ]),
  );
}

List<Widget> _staffRows(BuildContext context, String d) => [
      for (final w in ws.list)
        AttRow(
          pic: WAvatar(w, size: 38),
          name: w.name.isEmpty ? 'No name' : w.name,
          role: w.role.isEmpty ? 'Staff' : w.role,
          a: w.came(d),
          b: w.went(d),
          mark: w.mark(d),
          today: d == todayStr(),
          last: w == ws.list.last,
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => WorkerPage(id: w.id))),
        ),
    ];

/// On the home page: who came today and at what time.
class StaffToday extends StatefulWidget {
  const StaffToday({super.key});
  @override
  State<StaffToday> createState() => _StaffTodayState();
}

class _StaffTodayState extends State<StaffToday> {
  bool open = false; // one small button; the names come when it is pressed

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([ws, cloud]),
        builder: (context, _) {
          if (ws.list.isEmpty) return const SizedBox();
          final t = todayStr(), n = ws.list.where((w) => const ['P', 'H'].contains(w.mark(t))).length;
          return Container(
            margin: const EdgeInsets.only(bottom: 14),
            decoration: cardDeco(22),
            clipBehavior: Clip.antiAlias,
            child: Material(
              color: Colors.transparent,
              child: Column(children: [
                InkWell(
                  onTap: () => setState(() => open = !open),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(13, 12, 14, 12),
                    child: Row(children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(color: const Color(0xFFE8EFFF), borderRadius: BorderRadius.circular(15)),
                        padding: const EdgeInsets.fromLTRB(7, 7, 7, 0),
                        alignment: Alignment.bottomCenter,
                        clipBehavior: Clip.antiAlias,
                        child: Image.asset('assets/img/k_man.png', fit: BoxFit.contain),
                      ),
                      const SizedBox(width: 13),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          const Text('Staff attendance', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: C.nv)),
                          Text('$n of ${ws.list.length} came today',
                              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: n == 0 ? _soft : kAdv)),
                        ]),
                      ),
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                            color: open ? const Color(0xFFDCE7FF) : const Color(0xFFF1F5FD),
                            borderRadius: BorderRadius.circular(11),
                            border: Border.all(color: const Color(0xFFD5DEEC))),
                        child: AnimatedRotation(
                            turns: open ? .5 : 0,
                            duration: const Duration(milliseconds: 220),
                            child: const Icon(Icons.keyboard_arrow_down_rounded, color: C.nv)),
                      ),
                    ]),
                  ),
                ),
                AnimatedSize(
                  duration: const Duration(milliseconds: 240),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.topCenter,
                  child: !open
                      ? const SizedBox(width: double.infinity)
                      : Container(
                          decoration: const BoxDecoration(border: Border(top: BorderSide(color: Color(0xFFE6EBF3)))),
                          padding: const EdgeInsets.fromLTRB(16, 2, 14, 2),
                          child: Column(children: [
                            _attHead(),
                            ..._staffRows(context, t),
                            TextButton(
                                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AttendancePage())),
                                child: const Text('See all', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: C.v))),
                          ]),
                        ),
                ),
              ]),
            ),
          );
        },
      );
}

/// The owner's evening attendance.
Future<void> ownerOut(BuildContext context) async {
  final s = await scanFace(context, title: 'Evening attendance', name: ownerName());
  if (s == null || !context.mounted) return;
  try {
    final r = await cloud.api('POST', '/owner/att', {'kind': 'out', 'emb': s.emb.first});
    cloud.ownerDone(r['rec'] as Map);
    cloud.sync();
    if (!context.mounted) return;
    await Navigator.push(context,
        MaterialPageRoute(builder: (_) => DonePage(kind: 'out', name: ownerName(), staff: false, rec: r['rec'] as Map, pic: s.pic)));
  } on CloudErr catch (e) {
    if (context.mounted) await failSheet(context, e);
  }
}

/// For the owner while his own attendance is open: in the morning, and again from four in the evening.
class AttendanceCard extends StatelessWidget {
  final bool big; // the large square one on the page after the login
  const AttendanceCard({super.key, this.big = false});

  static Map get _day => cloud.ownerDays[todayStr()] ?? const {};

  /// Is there something to give now? Never on a Sunday, and not before the server was asked.
  static bool get open =>
      cloud.owner &&
      cloud.knowsDays &&
      !isSunday(todayStr()) &&
      _day['out'] == null &&
      (_day['in'] == null || DateTime.now().hour >= 16);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: cloud,
        builder: (_, __) {
          if (!open) return const SizedBox.shrink();
          final morning = _day['in'] == null;
          void scan() => morning
              ? Navigator.push(context, MaterialPageRoute(builder: (_) => const OwnerGate()))
              : ownerOut(context);
          if (big) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: AspectRatio(
                aspectRatio: 1,
                child: Container(
                  decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(28),
                      boxShadow: const [
                        BoxShadow(color: Color(0x1F0B2A6B), blurRadius: 24, offset: Offset(0, 10)),
                        BoxShadow(color: Color(0x0F0B2A6B), blurRadius: 4, offset: Offset(0, 1)),
                      ]),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(28),
                      onTap: scan,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(22, 26, 22, 22),
                        child: Column(children: [
                          const Expanded(child: Center(child: FittedBox(child: ScanSign(size: 122)))),
                          const SizedBox(height: 14),
                          const Text('Attendance',
                              style: TextStyle(fontSize: 25, height: 1.2, fontWeight: FontWeight.w800, color: C.nv, letterSpacing: -.5)),
                          const SizedBox(height: 2),
                          Text(morning ? 'Morning' : 'Evening', style: const TextStyle(fontSize: 15.5, color: _soft)),
                          const SizedBox(height: 18),
                          BigBtn('Scan face', onTap: scan),
                        ]),
                      ),
                    ),
                  ),
                ),
              ),
            );
          }
          return Container(
            margin: const EdgeInsets.only(bottom: 14),
            decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(22),
                boxShadow: const [BoxShadow(color: Color(0x1A0B2A6B), blurRadius: 12, offset: Offset(0, 4))]),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(22),
                onTap: scan,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
                  child: Row(children: [
                    const ScanSign(size: 44),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Text('Attendance', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: C.nv)),
                        Text(morning ? 'Morning' : 'Evening', style: const TextStyle(fontSize: 13.5, color: _soft)),
                      ]),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                      decoration: BoxDecoration(color: C.nv, borderRadius: BorderRadius.circular(13)),
                      child: const Text('Scan', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: Colors.white)),
                    ),
                  ]),
                ),
              ),
            ),
          );
        },
      );
}

class AttendancePage extends StatefulWidget {
  const AttendancePage({super.key});
  @override
  State<AttendancePage> createState() => _AttendancePageState();
}

class _AttendancePageState extends State<AttendancePage> {
  String d = todayStr();
  bool week = false, busy = false;

  Future<void> _out() async {
    setState(() => busy = true);
    await ownerOut(context);
    if (mounted) setState(() => busy = false);
  }

  Future<void> _late() async {
    final v = await showTimePicker(
        context: context, helpText: 'Late after', initialTime: TimeOfDay(hour: cloud.lateAt ~/ 60, minute: cloud.lateAt % 60));
    if (v != null) await cloud.setLate(v.hour * 60 + v.minute);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([ws, cloud]),
        builder: (context, _) {
          final today = todayStr(), o = cloud.ownerDays[d] ?? const {};
          final a = (o['in'] as num?)?.toInt(), b = (o['out'] as num?)?.toInt();
          final mon = addDays(d, 1 - parseYmd(d).weekday), days = [for (var i = 0; i < 6; i++) addDays(mon, i)];
          final step = week ? 7 : 1, end = addDays(d, step).compareTo(week ? addDays(today, 6) : today) > 0;
          Widget seg(String l, bool v) => Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setState(() => week = v),
                  child: Container(
                    height: 38,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: week == v ? C.nv : null, borderRadius: BorderRadius.circular(13)),
                    child: Text(l,
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: week == v ? Colors.white : C.nv)),
                  ),
                ),
              );
          return BluePage(title: 'Attendance', high: 142, refresh: cloud.owner ? cloud.sync : null, children: [
            Panel(
              pad: const EdgeInsets.fromLTRB(8, 8, 8, 6),
              child: Column(children: [
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(color: const Color(0xFFEEF3FF), borderRadius: BorderRadius.circular(16)),
                  child: Row(children: [seg('Day', false), seg('Week', true)]),
                ),
                Row(children: [
                  IconButton(
                      onPressed: () => setState(() => d = addDays(d, -step)),
                      icon: const Icon(Icons.chevron_left_rounded, color: C.nv, size: 28)),
                  Expanded(
                      child: Text(
                          week ? '${nice(days.first)} - ${nice(days.last)}' : '${d == today ? 'Today, ' : ''}${nice(d)}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700, color: C.nv))),
                  IconButton(
                      onPressed: end ? null : () => setState(() => d = addDays(d, step)),
                      icon: Icon(Icons.chevron_right_rounded, color: end ? const Color(0xFFCBD5E1) : C.nv, size: 28)),
                ]),
              ]),
            ),
            if (week)
              Panel(
                top: 14,
                pad: const EdgeInsets.fromLTRB(14, 10, 12, 14),
                child: Column(children: [
                  Row(children: [
                    const Expanded(
                        child: Text('Name', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF64748B)))),
                    for (final x in days)
                      SizedBox(
                          width: 34,
                          child: Text('${parseYmd(x).day}',
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF64748B)))),
                  ]),
                  for (final w in ws.list)
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      decoration: const BoxDecoration(border: Border(top: BorderSide(color: Color(0xFFE6EBF3)))),
                      child: Row(children: [
                        Expanded(
                            child: Text(w.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: C.ink))),
                        for (final x in days)
                          SizedBox(
                              width: 34,
                              child: Center(child: x.compareTo(today) > 0 ? const SizedBox() : markIcon(w.mark(x), 24))),
                      ]),
                    ),
                  const SizedBox(height: 10),
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    for (final (k, l) in const [('P', 'Present'), ('H', 'Half'), ('A', 'Absent')]) ...[
                      markIcon(k, 17),
                      const SizedBox(width: 6),
                      Text(l, style: const TextStyle(fontSize: 12.5, color: _soft)),
                      const SizedBox(width: 14),
                    ],
                  ]),
                ]),
              )
            else ...[
              Panel(
                top: 14,
                pad: const EdgeInsets.fromLTRB(16, 6, 14, 6),
                child: Column(children: [
                  _attHead(),
                  if (cloud.owner && (a != null || d == today))
                    AttRow(
                        pic: roundFace(false, size: 38, frame: false),
                        name: ownerName(),
                        role: 'Owner',
                        today: d == today,
                        a: a,
                        b: b,
                        mark: a == null ? null : markOf(a, b),
                        last: ws.list.isEmpty),
                  ..._staffRows(context, d),
                ]),
              ),
              if (cloud.owner && d == today && a != null && b == null)
                Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: BigBtn('My logout with face', busy: busy, color: C.v, onTap: _out)),
              TextButton(
                  onPressed: _late,
                  child: Text('Late after ${clock(DateTime(2026, 1, 1, cloud.lateAt ~/ 60, cloud.lateAt % 60).millisecondsSinceEpoch)} · change',
                      style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: C.v))),
            ],
          ]);
        },
      );
}

/// Every day of a month with a login: when, until when, and the hours.
class TimesTable extends StatelessWidget {
  final Worker w;
  final List<String> days; // newest first
  const TimesTable(this.w, this.days, {super.key});
  @override
  Widget build(BuildContext context) {
    const names = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    Widget row(String d, String a, String b, String h, {Color c = const Color(0xFF334155), bool head = false, bool last = false}) {
      final s = TextStyle(
          fontSize: head ? 12.5 : 14,
          fontWeight: head ? FontWeight.w500 : FontWeight.w600,
          color: head ? const Color(0xFF64748B) : const Color(0xFF334155));
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: last ? null : const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFE6EBF3)))),
        child: Row(children: [
          Expanded(flex: 4, child: Text(d, style: head ? s : s.copyWith(color: C.ink))),
          Expanded(flex: 4, child: Text(a, textAlign: TextAlign.right, style: head ? s : s.copyWith(color: c))),
          Expanded(flex: 4, child: Text(b, textAlign: TextAlign.right, style: s)),
          Expanded(flex: 5, child: Text(h, textAlign: TextAlign.right, style: s)),
        ]),
      );
    }

    return Column(children: [
      panelTitle('Login and logout'),
      row('Day', 'Login', 'Logout', 'Hours', head: true),
      for (final d in days)
        () {
          final a = w.came(d)!, b = w.went(d), t = parseYmd(d), n = b == null ? 0 : ((b - a) / 60000).round();
          return row('${t.day} ${names[t.weekday - 1]}', clock(a), b == null ? '--' : clock(b),
              b == null ? '' : '${n ~/ 60} h ${n % 60} m',
              c: lateBy(a) > 0 ? const Color(0xFFB45309) : kAdv, last: d == days.last);
        }(),
    ]);
  }
}

/// The blue of the home page's top, from its upper to its lower edge.
const barBlue = [Color(0xFF0F2A78), Color(0xFF0D266F)];

/// The blue bar on top of a page that has a fixed part at the bottom.
AppBar blueBar(String t) => AppBar(
      title: Text(t, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w600, color: Colors.white)),
      foregroundColor: Colors.white,
      backgroundColor: barBlue.last,
      toolbarHeight: 66,
      elevation: 0,
      scrolledUnderElevation: 0,
      systemOverlayStyle: SystemUiOverlayStyle.light.copyWith(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: Colors.white,
          systemNavigationBarIconBrightness: Brightness.dark),
      flexibleSpace: const DecoratedBox(
          decoration: BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: barBlue)),
          child: SizedBox.expand()),
    );

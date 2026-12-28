import 'package:flutter/material.dart';

import 'data.dart';
import 'editor.dart';
import 'newbill.dart';
import 'ui.dart';

Store get st => Store.i;

/// Goes on with a bill that was left unfinished.
Future<void> openDraft(BuildContext context, Draft d) async {
  final b = d.bill.copy();
  // its number may have gone to another bill in the meantime
  if (d.isNew && st.bills.any((x) => x.id != b.id && x.billNo == b.billNo)) b.billNo = st.nextNo();
  await Navigator.of(context).push(MaterialPageRoute(builder: (_) => EditorPage(bill: b, isNew: d.isNew, draft: true)));
}

Future<void> openEditor(BuildContext context, {Bill? bill}) async {
  final isNew = bill == null;
  await Navigator.of(context).push(MaterialPageRoute(
    builder: (_) => isNew ? const NewBillPage() : EditorPage(bill: bill, isNew: false),
  ));
}

class BillRow extends StatelessWidget {
  final Bill b;
  final bool due;
  final VoidCallback? onTap;
  final bool flat, commas;
  const BillRow(this.b, {super.key, this.due = false, this.onTap, this.flat = false, this.commas = false});
  @override
  Widget build(BuildContext context) {
    final amt = commas ? inrC : inr0;
    final t = b.t;
    final today = todayStr();
    Widget chip;
    if (due) {
      final isLate = b.promise.isNotEmpty && b.promise.compareTo(today) < 0;
      chip = b.promise.isEmpty
          ? Chip2.due('Pay date not set')
          : isLate
              ? Chip2.overdue('Overdue · ${nice(b.promise)}')
              : Chip2.prom('Will pay ${nice(b.promise)}');
    } else {
      chip = b.done ? Chip2.paid('Completed') : Chip2.pend('Pending work');
    }
    final body = Row(children: [
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(b.cName.isEmpty ? 'No name' : b.cName,
              maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
          Text('Bill ${b.billNo} · ${nice(b.billDate)}${b.cPhone.isNotEmpty ? ' · ${b.cPhone}' : ''}',
              maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, color: C.mute)),
          chip,
        ]),
      ),
      const SizedBox(width: 8),
      Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Text(amt(due ? t.bal : t.grand),
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: due ? const Color(0xFFB91C1C) : C.ink)),
        if (due)
          Text('of ${amt(t.grand)}', style: const TextStyle(fontSize: 12, color: C.mute))
        else
          (t.bal > 0 ? Chip2.due('Due ${amt(t.bal)}') : Chip2.paid('Paid')),
      ]),
    ]);
    return Material(
      color: flat ? Colors.transparent : Colors.white,
      borderRadius: BorderRadius.circular(flat ? 0 : 16),
      child: InkWell(
        borderRadius: BorderRadius.circular(flat ? 0 : 16),
        onTap: onTap ?? () => (due ? paySheet(context, b) : billSheet(context, b)),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: flat ? null : cardDeco(16).copyWith(color: Colors.transparent),
          child: body,
        ),
      ),
    );
  }
}

Widget actBtn(String t, VoidCallback on, {Color? bg, Color? fg, bool outline = true, Widget? icon}) => Padding(
      padding: const EdgeInsets.only(top: 8),
      child: PrimaryBtn(t, onTap: on, color: bg, fg: fg, outline: outline, icon: icon),
    );

Future<void> billSheet(BuildContext context, Bill b) {
  final t = b.t;
  final cust = st.custBills(b);
  return sheet(context,
      title: b.cName.isEmpty ? 'No name' : b.cName,
      sub: 'Bill ${b.billNo} · ${fmtD(b.billDate)}',
      children: [
        Trio(t.grand, t.paid, t.bal),
        const SizedBox(height: 12),
        Material(
          color: const Color(0xFFF6F9FF),
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14), side: const BorderSide(color: Color(0xFFDBE5FB))),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () {
              Navigator.pop(context);
              custSheet(context, b);
            },
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(children: [
                Avatar(b.cName),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(b.cName, style: const TextStyle(fontWeight: FontWeight.w700)),
                    Text('${b.cPhone.isNotEmpty ? 'Mobile ${b.cPhone}' : 'No mobile'} · ${cust.length} bill${cust.length > 1 ? 's' : ''}',
                        style: const TextStyle(fontSize: 12.5, color: C.mute)),
                  ]),
                ),
                const Text('All bills ›', style: TextStyle(color: C.v, fontWeight: FontWeight.w700)),
              ]),
            ),
          ),
        ),
        const SizedBox(height: 6),
        actBtn('Edit bill / PDF', () {
          Navigator.pop(context);
          openEditor(context, bill: b);
        }, outline: false),
        if (t.bal > 0)
          actBtn('Add payment', () {
            Navigator.pop(context);
            paySheet(context, b);
          }),
        actBtn(b.done ? 'Mark as pending' : 'Mark work completed', () async {
          final nb = b.copy()..status = b.done ? 'Pending' : 'Completed';
          await st.put(nb);
          if (context.mounted) {
            Navigator.pop(context);
            toast(context, nb.done ? 'Marked completed' : 'Marked pending');
          }
        }),
        actBtn('Delete bill', () async {
          final ok = await showDialog<bool>(
            context: context,
            builder: (c) => AlertDialog(
              title: Text('Delete bill ${b.billNo}?'),
              content: const Text('This bill will be removed from the app.'),
              actions: [
                TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
                FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: C.red),
                    onPressed: () => Navigator.pop(c, true),
                    child: const Text('Delete')),
              ],
            ),
          );
          if (ok == true) {
            await st.remove(b.id);
            if (context.mounted) {
              Navigator.pop(context);
              toast(context, 'Bill deleted');
            }
          }
        }, fg: C.red),
      ]);
}

Future<void> paySheet(BuildContext context, Bill b) {
  final t = b.t;
  var promise = b.promise;
  final note = TextEditingController(text: b.notes);
  final amt = TextEditingController();
  final ph = b.phoneDigits;
  final msg =
      'Namaste ${b.cName}, Maniraj Flex Printing nundi. Bill No ${b.billNo} (${fmtD(b.billDate)}) balance ${inr(t.bal)} pending undi. Dayachesi chellinchandi. Thank you!';
  return sheet(context,
      title: b.cName.isEmpty ? 'No name' : b.cName,
      sub: 'Bill ${b.billNo} · ${fmtD(b.billDate)}${b.cPhone.isNotEmpty ? ' · ${b.cPhone}' : ''}',
      children: [
        Trio(t.grand, t.paid, t.bal),
        const SizedBox(height: 14),
        StatefulBuilder(
          builder: (c, set) => InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () async {
              final d = await showDatePicker(
                  context: c,
                  initialDate: promise.isEmpty ? DateTime.now() : parseYmd(promise),
                  firstDate: DateTime(2020),
                  lastDate: DateTime(2040));
              if (d != null) set(() => promise = ymd(d));
            },
            child: InputDecorator(
              decoration: const InputDecoration(
                  labelText: 'When will they pay?', suffixIcon: Icon(Icons.calendar_month_rounded, color: C.nv)),
              child: Text(promise.isEmpty ? 'Tap to choose date' : fmtD(promise),
                  style: TextStyle(fontSize: 16, color: promise.isEmpty ? C.mute : C.ink)),
            ),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
            controller: note,
            maxLines: 2,
            decoration: const InputDecoration(labelText: 'Details / notes', hintText: 'e.g. Will send by PhonePe on Sunday')),
        const SizedBox(height: 12),
        TextField(
            controller: amt,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [AmountFmt()],
            decoration: const InputDecoration(labelText: 'Amount received now (₹)', hintText: 'Leave empty if nothing')),
        if (b.pays.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('Earlier payments: ${b.pays.map((p) => '${inr0(p.a)} on ${nice(p.d)}').join(', ')}',
                style: const TextStyle(fontSize: 12.5, color: C.mute)),
          ),
        const SizedBox(height: 6),
        actBtn('Save', () async {
          final nb = b.copy()
            ..promise = promise
            ..notes = note.text;
          final a = numOf(amt.text);
          if (a > 0) nb.pays.add(Pay(a, todayStr()));
          await st.put(nb);
          if (context.mounted) {
            Navigator.pop(context);
            toast(context, a > 0 ? 'Payment saved' : 'Saved');
          }
        }, outline: false),
        if (ph.isNotEmpty)
          Row(children: [
            Expanded(
                child: actBtn('WhatsApp', () => openUrl('https://wa.me/${waNum(ph)}?text=${Uri.encodeComponent(msg)}'),
                    bg: const Color(0xFF25D366), fg: Colors.white, outline: false, icon: const WaIcon())),
            const SizedBox(width: 8),
            Expanded(child: actBtn('Call', () => openUrl('tel:$ph'))),
          ]),
        actBtn('Mark fully paid', () async {
          final nb = b.copy()
            ..pays.add(Pay(t.bal, todayStr()))
            ..promise = '';
          await st.put(nb);
          if (context.mounted) {
            Navigator.pop(context);
            toast(context, 'Marked fully paid');
          }
        }),
      ]);
}

Future<void> custSheet(BuildContext context, Bill b) {
  final l = st.custBills(b);
  var tot = 0.0, paid = 0.0, bal = 0.0;
  for (final x in l) {
    final t = x.t;
    tot += t.grand;
    bal += t.bal;
    paid += t.paid < t.grand ? t.paid : t.grand;
  }
  final ph = b.phoneDigits;
  return sheet(context,
      title: b.cName.isEmpty ? 'No name' : b.cName,
      sub: '${b.cPhone.isNotEmpty ? 'Mobile ${b.cPhone} · ' : ''}${l.length} bill${l.length > 1 ? 's' : ''}',
      children: [
        Trio(tot, paid, bal, l1: 'Business'),
        const SizedBox(height: 12),
        Container(
          decoration: cardDeco(16),
          clipBehavior: Clip.antiAlias,
          child: Column(children: [
            for (var i = 0; i < l.length; i++) ...[
              if (i > 0) const Divider(height: 1, color: C.line),
              BillRow(l[i], flat: true, onTap: () {
                Navigator.pop(context);
                billSheet(context, l[i]);
              }),
            ]
          ]),
        ),
        if (ph.isNotEmpty)
          Row(children: [
            Expanded(child: actBtn('Call', () => openUrl('tel:$ph'))),
            const SizedBox(width: 8),
            Expanded(
                child: actBtn('WhatsApp', () => openUrl('https://wa.me/${waNum(ph)}'),
                    bg: const Color(0xFF25D366), fg: Colors.white, outline: false, icon: const WaIcon())),
          ]),
      ]);
}

Widget _dlRow(String t, String s, Widget trailing) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(children: [
        Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t, style: const TextStyle(fontWeight: FontWeight.w700)),
          Text(s, style: const TextStyle(fontSize: 13, color: C.mute)),
        ])),
        trailing,
      ]),
    );

class _DoneBtn extends StatefulWidget {
  final Bill b;
  const _DoneBtn(this.b);
  @override
  State<_DoneBtn> createState() => _DoneBtnState();
}

class _DoneBtnState extends State<_DoneBtn> {
  bool done = false;
  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
        duration: const Duration(milliseconds: 200),
        child: done
            ? Chip2.paid('Completed')
            : OutlinedButton(
                onPressed: () async {
                  await st.put(widget.b.copy()..status = 'Completed');
                  setState(() => done = true);
                },
                style: OutlinedButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                child: const Text('Done', style: TextStyle(fontWeight: FontWeight.w700)),
              ),
      );
}

bool todaySheet(BuildContext context) {
  final t = todayStr();
  final td = st.bills.where((b) => b.dDate == t && !b.done).toList();
  final pay = st.bills.where((b) => b.promise == t && b.t.bal > 0).toList();
  if (td.isEmpty && pay.isEmpty) return false;
  sheet(context, title: "Today's reminder", sub: nice(t), children: [
    if (td.isNotEmpty) Text('DELIVER TODAY · ${td.length}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: C.v)),
    for (final b in td) _dlRow(b.cName, 'Bill ${b.billNo}${b.cPhone.isNotEmpty ? ' · ${b.cPhone}' : ''}', _DoneBtn(b)),
    if (pay.isNotEmpty) ...[
      const SizedBox(height: 10),
      Text('PROMISED TO PAY TODAY · ${pay.length}',
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: C.red)),
      for (final b in pay)
        _dlRow(b.cName, 'Balance ${inr0(b.t.bal)}${b.notes.isNotEmpty ? ' · ${b.notes}' : ''}',
            TextButton(
                onPressed: () {
                  Navigator.pop(context);
                  paySheet(context, b);
                },
                child: const Text('Open'))),
    ],
    actBtn('OK', () => Navigator.pop(context), outline: false),
  ]);
  return true;
}

/// Bills of one month (home page boxes). [money]: '' = bill total, 'paid' = received, 'bal' = balance.
void monthBillsSheet(BuildContext context, String title, String name, List<Bill> bills, {String money = ''}) {
  if (bills.isEmpty) {
    toast(context, 'Nothing here in $name');
    return;
  }
  double amt(Bill b) {
    final t = b.t;
    return money == 'paid' ? (t.paid < t.grand ? t.paid : t.grand) : (money == 'bal' ? t.bal : t.grand);
  }

  final l = [...bills]..sort((a, b) => b.billDate.compareTo(a.billDate));
  final tot = l.fold<double>(0, (s, b) => s + amt(b));
  final col = money == 'paid' ? C.ok : (money == 'bal' ? const Color(0xFFB91C1C) : C.nv);
  sheet(context, title: title, sub: '$name · ${l.length} bill${l.length > 1 ? 's' : ''} · ${inr0(tot)}', children: [
    for (final b in l)
      InkWell(
        onTap: () {
          Navigator.pop(context);
          billSheet(context, b);
        },
        child: _dlRow(b.cName.trim().isEmpty ? 'No name' : b.cName, 'Bill ${b.billNo} · ${nice(b.billDate)} · ${b.done ? 'Delivered' : 'Pending'}',
            Text(inr0(amt(b)), style: TextStyle(fontWeight: FontWeight.w700, color: col))),
      ),
  ]);
}

/// [month] 'yyyy-mm' keeps only that month's bills.
void workSheet(BuildContext context, {String month = '', String name = ''}) {
  final l = st.bills.where((b) => !b.done && b.billDate.startsWith(month)).toList()..sort((a, b) => a.dDate.compareTo(b.dDate));
  if (l.isEmpty) {
    toast(context, 'All work completed');
    return;
  }
  final today = todayStr();
  sheet(context, title: 'Work pending', sub: '${name.isEmpty ? '' : '$name · '}${l.length} order${l.length > 1 ? 's' : ''} to finish', children: [
    for (final b in l)
      _dlRow(
          b.cName,
          'Bill ${b.billNo} · ${b.dDate.compareTo(today) < 0 ? 'Late · ' : ''}Delivery ${nice(b.dDate)}${b.items.isNotEmpty && b.items.first.d.isNotEmpty ? ' · ${b.items.first.d}' : ''}',
          _DoneBtn(b)),
  ]);
}

void customersSheet(BuildContext context, {String month = '', String name = ''}) {
  final m = <String, Map<String, dynamic>>{};
  for (final b in st.bills) {
    if (b.cName.trim().isEmpty || !b.billDate.startsWith(month)) continue;
    final k = b.custKey;
    final c = m.putIfAbsent(k, () => {'b': b, 'n': 0, 'tot': 0.0, 'bal': 0.0});
    final t = b.t;
    c['n'] = (c['n'] as int) + 1;
    c['tot'] = (c['tot'] as double) + t.grand;
    c['bal'] = (c['bal'] as double) + t.bal;
  }
  final l = m.values.toList()..sort((a, b) => (b['tot'] as double).compareTo(a['tot'] as double));
  if (l.isEmpty) {
    toast(context, 'No customers yet');
    return;
  }
  sheet(context, title: 'Customers', sub: '${name.isEmpty ? '' : '$name · '}${l.length} customer${l.length > 1 ? 's' : ''} · sorted by business', children: [
    for (final c in l)
      InkWell(
        onTap: () {
          Navigator.pop(context);
          custSheet(context, c['b'] as Bill);
        },
        child: _dlRow(
          (c['b'] as Bill).cName,
          '${c['n']} bill${(c['n'] as int) > 1 ? 's' : ''}${(c['b'] as Bill).cPhone.isNotEmpty ? ' · ${(c['b'] as Bill).cPhone}' : ''}',
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(inr0(c['tot'] as double), style: const TextStyle(fontWeight: FontWeight.w700)),
            Text((c['bal'] as double) > 0 ? 'Due ${inr0(c['bal'] as double)}' : 'All paid',
                style: TextStyle(fontSize: 12.5, color: (c['bal'] as double) > 0 ? const Color(0xFFB91C1C) : C.ok)),
          ]),
        ),
      ),
  ]);
}

void collectedSheet(BuildContext context) {
  final t = todayStr();
  final r = <(Bill, String, double)>[];
  for (final b in st.bills) {
    final tt = b.t;
    if (b.billDate == t && tt.adv > 0) r.add((b, 'Advance', tt.adv < tt.grand ? tt.adv : tt.grand));
    for (final p in b.pays) {
      if (p.d == t) r.add((b, 'Payment', p.a));
    }
  }
  if (r.isEmpty) {
    toast(context, 'Nothing collected today yet');
    return;
  }
  final tot = r.fold<double>(0, (s, x) => s + x.$3);
  sheet(context, title: 'Collected today', sub: '${nice(t)} · ${inr0(tot)}', children: [
    for (final x in r)
      _dlRow(x.$1.cName, '${x.$2} · Bill ${x.$1.billNo}',
          Text(inr0(x.$3), style: const TextStyle(fontWeight: FontWeight.w700, color: C.ok))),
  ]);
}


/// Shown right after the splash: today's work, money collected today and follow-ups.
void todaySummary(BuildContext context) {
  final t = todayStr();
  final work = st.bills.where((b) => b.dDate == t && !b.done).toList();
  final lateW = st.bills.where((b) => !b.done && b.dDate.isNotEmpty && b.dDate.compareTo(t) < 0).toList();
  final pay = st.bills.where((b) => b.t.bal > 0 && b.promise.isNotEmpty && b.promise.compareTo(t) <= 0).toList();
  final col = st.receivedIn(t);
  Widget head(IconData ic, Color c, String l, String v) => Padding(
        padding: const EdgeInsets.only(top: 6, bottom: 2),
        child: Row(children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(color: c.withValues(alpha: .12), borderRadius: BorderRadius.circular(10)),
            child: Icon(ic, color: c, size: 19),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(l, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
          Text(v, style: TextStyle(fontWeight: FontWeight.w800, color: c, fontSize: 15)),
        ]),
      );
  sheet(context, title: "Today's summary", sub: '${weekDays[DateTime.now().weekday - 1]}, ${nice(t)}', children: [
    head(Icons.local_shipping_rounded, const Color(0xFFD97706), 'Deliver today', '${work.length}'),
    if (work.isEmpty)
      const Padding(
          padding: EdgeInsets.only(left: 44, bottom: 6),
          child: Text('No delivery due today', style: TextStyle(color: C.mute, fontSize: 13))),
    for (final b in work) _dlRow(b.cName, 'Bill ${b.billNo}${b.cPhone.isNotEmpty ? ' · ${b.cPhone}' : ''}', _DoneBtn(b)),
    if (lateW.isNotEmpty) ...[
      head(Icons.schedule_rounded, C.red, 'Late orders', '${lateW.length}'),
      for (final b in lateW.take(5))
        _dlRow(b.cName, 'Bill ${b.billNo} · was due ${nice(b.dDate)}', _DoneBtn(b)),
    ],
    const Divider(height: 22, color: C.line),
    head(Icons.payments_rounded, C.ok, 'Collected today', inr0(col)),
    const Divider(height: 22, color: C.line),
    head(Icons.alarm_rounded, C.v, 'Promised to pay', '${pay.length}'),
    if (pay.isEmpty)
      const Padding(
          padding: EdgeInsets.only(left: 44, bottom: 6),
          child: Text('No follow-ups today', style: TextStyle(color: C.mute, fontSize: 13))),
    for (final b in pay)
      _dlRow(b.cName, 'Balance ${inr0(b.t.bal)}${b.notes.isNotEmpty ? ' · ${b.notes}' : ''}',
          TextButton(
              onPressed: () {
                Navigator.pop(context);
                paySheet(context, b);
              },
              child: const Text('Open'))),
    actBtn('OK, go to home', () => Navigator.pop(context), outline: false),
  ]);
}

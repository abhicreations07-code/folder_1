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

Future<void> openEditor(BuildContext context, {Bill? bill, bool view = false}) async {
  final isNew = bill == null;
  await Navigator.of(context).push(MaterialPageRoute(
    builder: (_) => isNew ? const NewBillPage() : EditorPage(bill: bill, isNew: false, view: view),
  ));
}

class BillRow extends StatefulWidget {
  final Bill b;
  final bool due;
  final VoidCallback? onTap;
  final bool flat, commas;
  const BillRow(this.b, {super.key, this.due = false, this.onTap, this.flat = false, this.commas = false});
  @override
  State<BillRow> createState() => _BillRowState();
}

const _thin = BorderSide(color: Color(0xFFCBD5E6)); // the line between the parts of a bill

class _BillRowState extends State<BillRow> {
  bool open = false; // the arrow shows the work and the money

  @override
  Widget build(BuildContext context) {
    final b = widget.b, due = widget.due, onTap = widget.onTap, flat = widget.flat, commas = widget.commas;
    final amt = commas ? inrC : inr0;
    final t = b.t;
    final today = todayStr();
    Widget? chip; // when the balance comes, on the Due page
    if (due) {
      final isLate = b.promise.isNotEmpty && b.promise.compareTo(today) < 0;
      chip = b.promise.isEmpty
          ? Chip2.due('Pay date not set')
          : isLate
              ? Chip2.overdue('Overdue · ${nice(b.promise)}')
              : Chip2.prom('Will pay ${nice(b.promise)}');
    }
    final body = Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // a small person before the name; the lines below begin right under it
          Row(children: [
            Image.asset('assets/img/nav_user.png', width: 16, height: 16, color: C.nv, filterQuality: FilterQuality.medium),
            const SizedBox(width: 8),
            Expanded(
              child: Text(b.cName.isEmpty ? 'No name' : b.cName,
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16.5, letterSpacing: -.2, color: C.ink)),
            ),
          ]),
          // each line has a look of its own: the name strong, the number blue, the date light
          const SizedBox(height: 5),
          Text('Bill No : ${b.billNo}',
              maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: C.v)),
          if (b.billDate.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text('Date : ${longDate(b.billDate)}',
                maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w400, color: C.ink)),
          ],
          if (chip != null) ...[const SizedBox(height: 2), chip],
        ]),
      ),
      const SizedBox(width: 8),
      Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Text(amt(due ? t.bal : t.grand),
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16.5, letterSpacing: -.2, color: due ? const Color(0xFFB91C1C) : C.ink)),
        if (due)
          Text('of ${amt(t.grand)}', style: const TextStyle(fontSize: 12, color: C.mute))
        else
          (t.bal > 0 ? Chip2.due('Due ${amt(t.bal)}') : Chip2.paid('Paid')),
        // under the amount: opens and closes this one
        Semantics(
        button: true,
        label: open ? 'Close' : 'Details',
        child: InkResponse(
          key: ValueKey('open ${b.id}'),
          radius: 24,
          onTap: () => setState(() => open = !open),
          child: SizedBox(
            width: 40,
            height: 30,
            child: Align(
              alignment: Alignment.centerRight,
              child: AnimatedRotation(
                  turns: open ? .5 : 0,
                  duration: const Duration(milliseconds: 220),
                  child: const Icon(Icons.keyboard_arrow_down_rounded, size: 29, color: C.nv)),
            ),
          ),
        ),
      ),
      ]),
    ]);
    Widget line(String l, String v, Color c, [String day = '']) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(children: [
            // the signs and the amounts stand exactly under each other
            SizedBox(width: 72, child: Text(l, style: const TextStyle(fontSize: 14, color: C.ink))),
            const SizedBox(width: 16, child: Text(':', style: TextStyle(fontSize: 14, color: C.ink))),
            Expanded(
                child: Text(v,
                    style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: c, fontFeatures: const [FontFeature.tabularFigures()]))),
            if (day.isNotEmpty) Text(day, style: const TextStyle(fontSize: 13, color: C.ink)),
          ]),
        );
    Widget btn(IconData ic, String l, Color c, bool full, VoidCallback f) => Expanded(
          child: SizedBox(
            height: 42,
            child: TextButton.icon(
              style: TextButton.styleFrom(
                  backgroundColor: full ? c : Colors.white,
                  foregroundColor: full ? Colors.white : c,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  side: BorderSide(color: full ? c : const Color(0xFFCBD5E6)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
              onPressed: f,
              icon: Icon(ic, size: 18),
              label: FittedBox(child: Text(l, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600))),
            ),
          ),
        );
    const red = Color(0xFFB91C1C);
    final isLate = b.promise.isNotEmpty && b.promise.compareTo(today) < 0;
    final inside = Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.only(top: 8, bottom: 3),
      decoration: const BoxDecoration(border: Border(top: _thin)),
      child: Column(children: [
        line('Work', b.done ? 'Completed' : 'Pending', b.done ? C.ok : const Color(0xFF8A5A00)),
        line('Total', amt(t.grand), C.ink),
        line('Advance', amt(numOf(b.adv)), numOf(b.adv) > 0 ? C.ok : C.ink, numOf(b.adv) > 0 ? nice(b.billDate) : ''),
        // every amount that was given in between, with its day
        for (final p in b.pays) line('Paid', amt(p.a), C.ok, p.m.isEmpty ? nice(p.d) : '${p.m} · ${nice(p.d)}'),
        line('Balance', amt(t.bal > 0 ? t.bal : 0), t.bal > 0 ? red : C.ok,
            t.bal <= 0 ? 'Fully paid' : b.promise.isEmpty ? '' : '${nice(b.promise)}${isLate ? ' (late)' : ''}'),
        const SizedBox(height: 8),
        Row(children: [
          btn(Icons.edit_outlined, 'Edit', C.nv, false, () => openEditor(context, bill: b)),
        ]),
      ]),
    );
    // the number calls, and the bill opens as it is printed; the rest of the box still shows the details
    Widget act(IconData ic, String l, Color c, Color bg, VoidCallback f) => Material(
          color: bg,
          borderRadius: BorderRadius.circular(11),
          child: InkWell(
            borderRadius: BorderRadius.circular(11),
            onTap: f,
            child: Container(
              height: 40,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(ic, size: 18, color: c),
                const SizedBox(width: 7),
                Flexible(
                    child: Text(l,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: C.ink))),
              ]),
            ),
          ),
        );
    final phone = b.cPhone.trim();
    final more = Container(
      margin: const EdgeInsets.only(top: 11),
      padding: const EdgeInsets.only(top: 11),
      decoration: const BoxDecoration(border: Border(top: _thin)),
      child: Row(children: [
        Expanded(
          child: phone.isEmpty
              // no number on the bill yet: the same round button, grey, and a tap adds it
              ? Align(
                  alignment: Alignment.centerLeft,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(99),
                    onTap: () => openEditor(context, bill: b),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Container(
                        width: 30,
                        height: 30,
                        decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFE2E8F0)),
                        child: const Icon(Icons.call_outlined, size: 16, color: Color(0xFF64748B)),
                      ),
                      const SizedBox(width: 10),
                      const Text('Add mobile', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: Color(0xFF64748B))),
                    ]),
                  ))
              : Align(
                  alignment: Alignment.centerLeft,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(99),
                    onTap: () => openUrl('tel:$phone'),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      // the round green call button
                      Container(
                        width: 30,
                        height: 30,
                        decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF16A34A)),
                        child: const Icon(Icons.call_outlined, size: 16, color: Colors.white),
                      ),
                      const SizedBox(width: 10),
                      Flexible(
                        child: Text(phone,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: C.ink)),
                      ),
                      const SizedBox(width: 8),
                    ]),
                  )),
        ),
        const SizedBox(width: 8),
        act(Icons.receipt_long_outlined, 'View bill', C.nv, const Color(0xFFE6EEFF), () => openEditor(context, bill: b, view: true)),
      ]),
    );
    return Material(
      color: flat ? Colors.transparent : Colors.white,
      borderRadius: BorderRadius.circular(flat ? 0 : 16),
      child: InkWell(
        borderRadius: BorderRadius.circular(flat ? 0 : 16),
        onTap: onTap ?? () => (due ? paySheet(context, b) : billSheet(context, b)),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: flat ? null : cardDeco(16).copyWith(color: Colors.transparent),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            body,
            // closed: only the name, the number and the amount. The arrow opens the call, the paid amount and the details
            AnimatedSize(
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: open
                  ? Column(mainAxisSize: MainAxisSize.min, children: [
                      more,
                      if (t.bal > 0)
                        Padding(padding: const EdgeInsets.only(top: 10), child: PaidBar(t.bal, amt(t.bal), () => paySheet(context, b))),
                      inside,
                    ])
                  : const SizedBox(width: double.infinity),
            ),
          ]),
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
        if (payLines(b).isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: PayDates(b)),
        const SizedBox(height: 6),
        actBtn('Edit bill / PDF', () {
          Navigator.pop(context);
          openEditor(context, bill: b);
        }, outline: false),
        if (t.bal > 0)
          actBtn('Paid amount', () {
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
          final ok = await askDeleteBill(context, b.billNo);
          if (ok) {
            await st.remove(b.id);
            if (context.mounted) {
              Navigator.pop(context);
              toast(context, 'Bill deleted');
            }
          }
        }, fg: C.red),
      ]);
}

Future<String?> _askBalance(BuildContext context, String now) async {
  final d = await showDatePicker(
      context: context,
      helpText: 'When will the balance be paid?',
      initialDate: now.isEmpty ? DateTime.now() : parseYmd(now),
      firstDate: DateTime(2020),
      lastDate: DateTime(2040));
  return d == null ? null : ymd(d);
}

/// Every amount that came, with its day. The advance came with the bill.
List<(String, double, String)> payLines(Bill b) => [
      if (numOf(b.adv) > 0) ('Advance', numOf(b.adv), b.billDate),
      for (final p in b.pays) (p.m.isEmpty ? 'Paid' : 'Paid · ${p.m}', p.a, p.d),
    ];

/// What was given and when, and when the rest comes.
class PayDates extends StatelessWidget {
  final Bill b;
  final bool commas;
  const PayDates(this.b, {super.key, this.commas = false});
  @override
  Widget build(BuildContext context) {
    final bal = b.t.bal, late = b.promise.isNotEmpty && b.promise.compareTo(todayStr()) < 0;
    Widget one(String l, String amount, String day, Color c) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 2.5),
          child: Row(children: [
            Expanded(child: Text(day.isEmpty ? l : '$l · $day', style: const TextStyle(fontSize: 13.5, color: C.ink))),
            Text(amount, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: c)),
          ]),
        );
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 7, 12, 7),
      decoration: BoxDecoration(color: const Color(0xFFF6F8FC), borderRadius: BorderRadius.circular(12)),
      child: Column(children: [
        for (final (l, a, d) in payLines(b)) one(l, (commas ? inrC : inr0)(a), nice(d), C.ok),
        if (bal > 0)
          one('Balance', (commas ? inrC : inr0)(bal), b.promise.isEmpty ? 'date not set' : '${nice(b.promise)}${late ? ' (late)' : ''}', const Color(0xFFB91C1C)),
      ]),
    );
  }
}

Future<void> paySheet(BuildContext context, Bill b) {
  final t = b.t;
  var how = 'Cash', promise = b.promise, got = todayStr(); // how it was given, when the balance comes, and when this amount came
  final amt = TextEditingController();
  final ph = b.phoneDigits;
  final msg =
      'Namaste ${b.cName}, Maniraj Flex Printing nundi. Bill No ${b.billNo} (${fmtD(b.billDate)}) balance ${inr(t.bal)} pending undi. Dayachesi chellinchandi. Thank you!';
  return sheet(context,
      title: b.cName.isEmpty ? 'No name' : b.cName,
      sub: 'Bill ${b.billNo} · ${fmtD(b.billDate)}${b.cPhone.isNotEmpty ? ' · ${b.cPhone}' : ''}',
      children: [
        // a tap on the amounts puts the whole due into the paid box
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            final v = t.bal == t.bal.roundToDouble() ? t.bal.toStringAsFixed(0) : t.bal.toStringAsFixed(2);
            amt.value = TextEditingValue(text: v, selection: TextSelection(baseOffset: 0, extentOffset: v.length));
          },
          child: Trio(t.grand, t.paid, t.bal),
        ),
        const SizedBox(height: 14),
        StatefulBuilder(builder: (c, set) {
          Widget date(String l, String v, String empty, VoidCallback f) => Material(
                color: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: Color(0xFFE2E8F0))),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: f,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 9, 10, 10),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(l, style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
                      const SizedBox(height: 3),
                      Row(children: [
                        Expanded(
                          child: Text(v.isEmpty ? empty : fmtD(v),
                              maxLines: 1,
                              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: v.isEmpty ? const Color(0xFF94A3B8) : C.ink)),
                        ),
                        const Icon(Icons.calendar_month_rounded, size: 19, color: Color(0xFF163A9E)),
                      ]),
                    ]),
                  ),
                ),
              );
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            // the amount, big and clear, with the rupee sign in front
            TextField(
                controller: amt,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [AmountFmt()],
                onTap: () => amt.selection = TextSelection(baseOffset: 0, extentOffset: amt.text.length),
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: C.ink),
                decoration: InputDecoration(
                  hintText: 'Paid amount',
                  hintStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w500, color: Color(0xFF94A3B8)),
                  prefixIcon: const Padding(
                      padding: EdgeInsets.only(left: 16, right: 8),
                      child: Text('₹', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w600, color: Color(0xFF163A9E)))),
                  prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
                  contentPadding: const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
                  enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: Color(0xFF163A9E), width: 1.4)),
                  focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: Color(0xFF163A9E), width: 1.8)),
                )),
            const SizedBox(height: 12),
            PayWays(const ['Cash', 'PhonePe'], how, (x) => set(() => how = x)),
            const SizedBox(height: 12),
            // the two days side by side
            Row(children: [
              Expanded(
                child: date('Received on', got, '', () async {
                  final d = await showDatePicker(
                      context: c, initialDate: parseYmd(got), firstDate: DateTime(2020), lastDate: DateTime.now());
                  if (d != null) set(() => got = ymd(d));
                }),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: date('Balance on', promise, 'Choose date', () async {
                  final d = await _askBalance(c, promise);
                  if (d != null) set(() => promise = d);
                }),
              ),
            ]),
            const SizedBox(height: 14),
            // the whole due in one tap, just above Save
            Material(
              color: const Color(0xFFEEF3FC),
              borderRadius: BorderRadius.circular(14),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () {
                  final v = t.bal == t.bal.roundToDouble() ? t.bal.toStringAsFixed(0) : t.bal.toStringAsFixed(2);
                  amt.value = TextEditingValue(text: v, selection: TextSelection(baseOffset: 0, extentOffset: v.length));
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                  child: Row(children: [
                    const Icon(Icons.check_rounded, size: 20, color: Color(0xFF163A9E)),
                    const SizedBox(width: 10),
                    const Expanded(
                        child: Text('Full payment', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Color(0xFF163A9E)))),
                    Text(inr(t.bal), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Color(0xFF163A9E))),
                  ]),
                ),
              ),
            ),
          ]);
        }),
        if (payLines(b).isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: PayDates(b)),
        const SizedBox(height: 6),
        actBtn('Save', () async {
          final a = numOf(amt.text);
          // only a part was given: the day for the rest is asked, if it was not chosen yet
          if (a > 0 && t.bal - a > .5 && promise.isEmpty) promise = await _askBalance(context, '') ?? '';
          final nb = b.copy()..promise = a > 0 && t.bal - a <= .5 ? '' : promise;
          if (a > 0) nb.pays.add(Pay(a, got, how));
          await st.put(nb);
          if (context.mounted) {
            Navigator.pop(context);
            a > 0 && t.bal - a <= .5 ? donePop(context, 'Paid\nDue ₹0') : toast(context, a > 0 ? 'Payment saved' : 'Saved');
          }
        }, bg: const Color(0xFF163A9E), outline: false),
        if (ph.isNotEmpty)
          Row(children: [
            // WhatsApp in its own green with its own sign
            Expanded(
                child: actBtn('WhatsApp', () => openUrl('https://wa.me/${waNum(ph)}?text=${Uri.encodeComponent(msg)}'),
                    bg: const Color(0xFF15924A), // a deep WhatsApp green
                    fg: Colors.white,
                    outline: false,
                    icon: Image.asset('assets/img/wa_white.png', width: 22, height: 22))),
            const SizedBox(width: 8),
            Expanded(
                child: actBtn('Call', () => openUrl('tel:$ph'), icon: const Icon(Icons.call_rounded, size: 20, color: Color(0xFF163A9E)))),
          ]),
        actBtn('Mark fully paid', icon: const Icon(Icons.check_rounded, size: 20, color: Color(0xFF163A9E)), () async {
          final nb = b.copy()
            ..pays.add(Pay(t.bal, got, how))
            ..promise = '';
          await st.put(nb);
          if (context.mounted) {
            Navigator.pop(context);
            donePop(context, 'Paid\nDue ₹0');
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
        Padding(
          padding: const EdgeInsets.fromLTRB(2, 18, 2, 10),
          child: Text('All bills (${l.length})', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: C.ink, letterSpacing: -.3)),
        ),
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

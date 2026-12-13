import 'package:flutter/material.dart';

import '../data.dart';
import '../ui.dart';

/// family: who earned how much this month, and what must be paid each month
class FamilyTab extends StatefulWidget {
  const FamilyTab({super.key});
  @override
  State<FamilyTab> createState() => _FamilyTabState();
}

const kBillCats = ['rent', 'emi', 'school', 'chit', 'power', 'other'];
String billCatName(String c) => switch (c) {
      'rent' => t('అద్దె', 'Rent'),
      'emi' => 'EMI',
      'school' => t('స్కూల్ ఫీజు', 'School fee'),
      'chit' => t('చిట్టీ', 'Chit'),
      'power' => t('కరెంట్ / బిల్లులు', 'Bills'),
      _ => t('ఇతర', 'Other'),
    };
IconData billCatIcon(String c) => switch (c) {
      'rent' => Icons.home_rounded,
      'emi' => Icons.account_balance_rounded,
      'school' => Icons.school_rounded,
      'chit' => Icons.groups_rounded,
      'power' => Icons.bolt_rounded,
      _ => Icons.receipt_rounded,
    };

class _FamilyTabState extends State<FamilyTab> {
  String _month = monthKey(DateTime.now());

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Store.I,
      builder: (context, _) {
        final s = Store.I;
        final income = s.incomeIn(_month);
        final bills = s.billsIn(_month);
        final billTotal = s.billsTotal(_month);
        final paid = s.billsPaid(_month);
        final left = income - billTotal;
        final who = <String>{...s.members, ...s.incomes.where((i) => i.month == _month).map((i) => i.who)}.where((w) => w.isNotEmpty).toList();
        return Scaffold(
          backgroundColor: C.bg,
          appBar: TopBar(t('కుటుంబ లెక్కలు', 'Family budget'), sub: t('సంపాదన & నెల చెల్లింపులు', 'Income & monthly payments')),
          body: ListView(padding: const EdgeInsets.only(bottom: 40), children: [
            MonthBar(month: _month, onChanged: (m) => setState(() => _month = m)),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: GlassCard(
                gradient: kHeroGrad,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(t('ఈ నెల మిగిలేది', 'Left this month'), style: const TextStyle(color: C.sub, fontSize: 13)),
                  const SizedBox(height: 4),
                  Text(money(left, sign: true), style: TextStyle(color: left >= 0 ? C.green : C.red, fontSize: 30, fontWeight: FontWeight.w700, letterSpacing: -.5)),
                  const SizedBox(height: 14),
                  Row(children: [
                    _Mini(t('సంపాదన', 'Income'), income, C.green),
                    _Mini(t('కట్టాల్సినవి', 'To pay'), billTotal, C.gold),
                    _Mini(t('కట్టేసినవి', 'Paid'), paid, C.blue),
                  ]),
                  if (billTotal > 0) ...[
                    const SizedBox(height: 14),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: (paid / billTotal).clamp(0, 1).toDouble(),
                        minHeight: 7,
                        backgroundColor: Colors.white.withOpacity(.08),
                        valueColor: const AlwaysStoppedAnimation(C.gold),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(t('${money(billTotal - paid)} ఇంకా కట్టాలి', '${money(billTotal - paid)} still to pay'), style: const TextStyle(color: C.sub, fontSize: 12)),
                  ],
                ]),
              ),
            ),
            SectionLabel(
              t('ఎవరు ఎంత సంపాదించారు', 'Who earned how much'),
              trailing: _AddBtn(t('సంపాదన', 'Income'), () => incomeSheet(context, _month)),
            ),
            if (who.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                child: Text(t('కుటుంబంలో ఎవరు ఎంత సంపాదించారో రాయండి', 'Write how much each family member earned'), style: const TextStyle(color: C.dim, fontSize: 13)),
              )
            else
              for (final w in who) _IncomeRow(w, _month),
            SectionLabel(
              t('నెల నెలా కట్టాల్సినవి', 'Monthly payments'),
              trailing: _AddBtn(t('చెల్లింపు', 'Payment'), () => billSheet(context)),
            ),
            if (bills.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                child: Text(t('అద్దె, EMI, స్కూల్ ఫీజు, చిట్టీ… జోడించండి. తేదీకి గుర్తు చేస్తాం.', 'Add rent, EMI, school fee, chit… we remind you on the date.'),
                    style: const TextStyle(color: C.dim, fontSize: 13, height: 1.4)),
              )
            else
              for (final b in bills) _BillRow(b, _month),
          ]),
        );
      },
    );
  }
}

class _Mini extends StatelessWidget {
  final String label;
  final double v;
  final Color c;
  const _Mini(this.label, this.v, this.c);
  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: const TextStyle(color: C.sub, fontSize: 11.5)),
        const SizedBox(height: 3),
        FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(money(v), style: TextStyle(color: c, fontSize: 15, fontWeight: FontWeight.w700))),
      ]),
    );
  }
}

class _AddBtn extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _AddBtn(this.label, this.onTap);
  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 6, 12, 6),
        decoration: BoxDecoration(color: C.gold.withOpacity(.12), borderRadius: BorderRadius.circular(20), border: Border.all(color: C.gold.withOpacity(.4))),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.add_rounded, size: 16, color: C.gold),
          const SizedBox(width: 4),
          Text(label, style: const TextStyle(color: C.gold, fontSize: 12.5, fontWeight: FontWeight.w600)),
        ]),
      ),
    );
  }
}

class _IncomeRow extends StatelessWidget {
  final String who, month;
  const _IncomeRow(this.who, this.month);
  @override
  Widget build(BuildContext context) {
    final items = Store.I.incomes.where((i) => i.month == month && i.who == who).toList();
    final total = items.fold(0.0, (s, i) => s + i.amount);
    return Pressable(
      onTap: () => incomeSheet(context, month, who: who),
      onLongPress: items.isEmpty
          ? null
          : () async {
              final last = items.last;
              if (await confirm(context, t('చివరి ఎంట్రీ తొలగించాలా?', 'Delete the last entry?'), '$who • ${money(last.amount)}')) Store.I.deleteIncome(last.id);
            },
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
        decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(16)),
        child: Row(children: [
          Avatar(who, size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(who, style: const TextStyle(color: C.text, fontSize: 15, fontWeight: FontWeight.w600)),
              Text(items.isEmpty ? t('ఈ నెల ఇంకా రాయలేదు', 'Not written this month') : items.map((i) => i.note.isEmpty ? money(i.amount) : '${i.note} ${money(i.amount)}').join('  •  '),
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.dim, fontSize: 12)),
            ]),
          ),
          Text(money(total), style: TextStyle(color: total > 0 ? C.green : C.dim, fontSize: 15.5, fontWeight: FontWeight.w700)),
        ]),
      ),
    );
  }
}

class _BillRow extends StatelessWidget {
  final Bill b;
  final String month;
  const _BillRow(this.b, this.month);
  @override
  Widget build(BuildContext context) {
    final paid = b.paid.contains(month);
    final now = DateTime.now();
    final overdue = !paid && monthKey(now) == month && now.day > b.dueDay;
    final emiNo = b.months == null ? null : monthsBetween(monthKey(b.start), month) + 1;
    return Pressable(
      onTap: () => Store.I.togglePaid(b, month),
      onLongPress: () async {
        final v = await showModalBottomSheet<String>(
          context: context,
          backgroundColor: C.card,
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
          builder: (c) => SafeArea(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              ListTile(leading: const Icon(Icons.edit_rounded, color: C.text), title: Text(t('మార్చు', 'Edit'), style: const TextStyle(color: C.text)), onTap: () => Navigator.pop(c, 'edit')),
              ListTile(leading: const Icon(Icons.delete_rounded, color: C.red), title: Text(t('తొలగించు', 'Delete'), style: const TextStyle(color: C.red)), onTap: () => Navigator.pop(c, 'del')),
            ]),
          ),
        );
        if (!context.mounted) return;
        if (v == 'edit') billSheet(context, edit: b);
        if (v == 'del' && await confirm(context, t('ఈ చెల్లింపు తొలగించాలా?', 'Delete this payment?'), b.name)) Store.I.deleteBill(b.id);
      },
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
        decoration: BoxDecoration(
          color: C.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: overdue ? C.red.withOpacity(.5) : Colors.white.withOpacity(.05)),
        ),
        child: Row(children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(shape: BoxShape.circle, color: (paid ? C.green : C.gold).withOpacity(.14)),
            child: Icon(billCatIcon(b.cat), size: 20, color: paid ? C.green : C.gold),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(b.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: C.text, fontSize: 15, fontWeight: FontWeight.w600, decoration: paid ? TextDecoration.lineThrough : null, decorationColor: C.sub)),
              Text(
                  [
                    t('${b.dueDay}వ తేదీ', 'Due ${b.dueDay}'),
                    if (emiNo != null) t('$emiNo/${b.months} వ నెల', '$emiNo of ${b.months}'),
                    if (overdue) t('గడువు దాటింది', 'Overdue'),
                  ].join('  •  '),
                  style: TextStyle(color: overdue ? C.red : C.dim, fontSize: 12)),
            ]),
          ),
          Text(money(b.amount), style: TextStyle(color: paid ? C.sub : C.text, fontSize: 15, fontWeight: FontWeight.w700)),
          const SizedBox(width: 10),
          AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: paid ? C.green : Colors.transparent,
              border: Border.all(color: paid ? C.green : C.line, width: 2),
            ),
            child: paid ? const Icon(Icons.check_rounded, size: 16, color: Colors.white) : null,
          ),
        ]),
      ),
    );
  }
}

Future<void> incomeSheet(BuildContext context, String month, {String? who}) async {
  final name = TextEditingController(text: who ?? '');
  final amt = TextEditingController();
  final note = TextEditingController();
  final members = Store.I.members;
  await sheet(context, (c) {
    return StatefulBuilder(builder: (c, set) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(t('సంపాదన రాయండి', 'Add income'), style: const TextStyle(color: C.text, fontSize: 20, fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        Text(monthName(month), style: const TextStyle(color: C.sub, fontSize: 13)),
        const SizedBox(height: 16),
        if (members.isNotEmpty) ...[
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final m in members)
              ChoiceChip(
                label: Text(m),
                selected: name.text == m,
                onSelected: (_) => set(() => name.text = m),
                selectedColor: C.gold,
                backgroundColor: C.bg2,
                labelStyle: TextStyle(color: name.text == m ? const Color(0xFF231703) : C.text, fontWeight: FontWeight.w600),
                side: const BorderSide(color: C.line),
                showCheckmark: false,
              ),
          ]),
          const SizedBox(height: 12),
        ],
        Field(name, t('ఎవరు (ఉదా: నాన్న, అమ్మ)', 'Who (e.g. Father)'), icon: Icons.person_rounded),
        const SizedBox(height: 12),
        Field(amt, t('ఎంత', 'Amount'), keyboard: const TextInputType.numberWithOptions(decimal: true), big: true, prefix: '₹ ', formatters: [amountFormatter], autofocus: who != null),
        const SizedBox(height: 12),
        Field(note, t('ఎక్కడ నుంచి (ఉదా: జీతం, పంట)', 'From (e.g. salary, crop)'), icon: Icons.edit_note_rounded),
        const SizedBox(height: 20),
        BigButton(
          label: t('సేవ్', 'Save'),
          icon: Icons.check_rounded,
          onTap: () {
            final a = double.tryParse(amt.text) ?? 0;
            if (a <= 0 || name.text.trim().isEmpty) return;
            final now = DateTime.now();
            Store.I.addIncome(Income(
                id: newId(), who: name.text.trim(), amount: a, month: month, note: note.text.trim(), date: monthKey(now) == month ? now : monthStart(month).add(const Duration(hours: 12))));
            Navigator.pop(c);
          },
        ),
      ]);
    });
  });
}

Future<void> billSheet(BuildContext context, {Bill? edit}) async {
  final name = TextEditingController(text: edit?.name ?? '');
  final amt = TextEditingController(text: edit == null ? '' : edit.amount.toStringAsFixed(edit.amount % 1 == 0 ? 0 : 2));
  final months = TextEditingController(text: edit?.months?.toString() ?? '');
  var cat = edit?.cat ?? 'rent';
  var day = edit?.dueDay ?? 5;
  await sheet(context, (c) {
    return StatefulBuilder(builder: (c, set) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(edit == null ? t('నెల చెల్లింపు జోడించు', 'Add monthly payment') : t('చెల్లింపు మార్చు', 'Edit payment'),
            style: const TextStyle(color: C.text, fontSize: 20, fontWeight: FontWeight.w700)),
        const SizedBox(height: 16),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final k in kBillCats)
            ChoiceChip(
              avatar: Icon(billCatIcon(k), size: 16, color: cat == k ? const Color(0xFF231703) : C.sub),
              label: Text(billCatName(k)),
              selected: cat == k,
              onSelected: (_) => set(() {
                cat = k;
                if (name.text.trim().isEmpty || kBillCats.map(billCatName).contains(name.text.trim())) name.text = billCatName(k);
              }),
              selectedColor: C.gold,
              backgroundColor: C.bg2,
              labelStyle: TextStyle(color: cat == k ? const Color(0xFF231703) : C.text, fontWeight: FontWeight.w600),
              side: const BorderSide(color: C.line),
              showCheckmark: false,
            ),
        ]),
        const SizedBox(height: 14),
        Field(name, t('పేరు (ఉదా: ఇంటి అద్దె)', 'Name (e.g. House rent)'), icon: Icons.label_rounded),
        const SizedBox(height: 12),
        Field(amt, t('నెలకు ఎంత', 'Amount per month'), keyboard: const TextInputType.numberWithOptions(decimal: true), big: true, prefix: '₹ ', formatters: [amountFormatter]),
        const SizedBox(height: 12),
        Field(months, t('ఎన్ని నెలలు? (EMI కి; ఖాళీ = ప్రతి నెల)', 'How many months? (EMI; empty = every month)'), icon: Icons.repeat_rounded, keyboard: TextInputType.number, formatters: [digitsOnly]),
        const SizedBox(height: 14),
        Text(t('ప్రతి నెల ఏ తేదీకి కట్టాలి', 'Due day each month'), style: const TextStyle(color: C.sub, fontSize: 13)),
        const SizedBox(height: 8),
        SizedBox(
          height: 42,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: 28,
            separatorBuilder: (_, __) => const SizedBox(width: 6),
            itemBuilder: (_, i) {
              final on = day == i + 1;
              return GestureDetector(
                onTap: () => set(() => day = i + 1),
                child: Container(
                  width: 42,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(gradient: on ? kGoldGrad : null, color: on ? null : C.bg2, borderRadius: BorderRadius.circular(10), border: Border.all(color: on ? Colors.transparent : C.line)),
                  child: Text('${i + 1}', style: TextStyle(color: on ? const Color(0xFF231703) : C.text, fontWeight: FontWeight.w600)),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 20),
        BigButton(
          label: t('సేవ్', 'Save'),
          icon: Icons.check_rounded,
          onTap: () {
            final a = double.tryParse(amt.text) ?? 0;
            if (a <= 0 || name.text.trim().isEmpty) return;
            final m = int.tryParse(months.text);
            if (edit != null) {
              edit
                ..name = name.text.trim()
                ..amount = a
                ..cat = cat
                ..dueDay = day
                ..months = (m == null || m <= 0) ? null : m;
              Store.I.save();
            } else {
              Store.I.addBill(Bill(id: newId(), name: name.text.trim(), amount: a, cat: cat, dueDay: day, months: (m == null || m <= 0) ? null : m, start: DateTime.now()));
            }
            Navigator.pop(c);
          },
        ),
      ]);
    });
  });
}

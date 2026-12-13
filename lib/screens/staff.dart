import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data.dart';
import '../statement.dart';
import '../ui.dart';

/// employees and their monthly salary book
class StaffTab extends StatefulWidget {
  const StaffTab({super.key});
  @override
  State<StaffTab> createState() => _StaffTabState();
}

class _StaffTabState extends State<StaffTab> {
  String _month = monthKey(DateTime.now());

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Store.I,
      builder: (context, _) {
        final s = Store.I;
        var total = 0.0, due = 0.0;
        for (final x in s.staff) {
          total += x.salary;
          final d = s.staffDue(x, _month);
          if (d > 0) due += d;
        }
        return Scaffold(
          backgroundColor: C.bg,
          appBar: TopBar(t('సిబ్బంది జీతాలు', 'Staff salary'), sub: t('${s.staff.length} మంది', '${s.staff.length} staff')),
          floatingActionButton: FloatingActionButton.extended(
            backgroundColor: C.gold,
            foregroundColor: const Color(0xFF231703),
            onPressed: () => staffSheet(context),
            icon: const Icon(Icons.badge_rounded),
            label: Text(t('సిబ్బందిని జోడించు', 'Add staff'), style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
          body: ListView(padding: const EdgeInsets.only(bottom: 110), children: [
            MonthBar(month: _month, onChanged: (m) => setState(() => _month = m)),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: TwoTotals(leftLabel: t('మొత్తం జీతాలు', 'Total salaries'), left: total, rightLabel: t('ఇంకా ఇవ్వాల్సింది', 'Still to pay'), right: due),
            ),
            if (s.staff.isEmpty)
              EmptyNote(icon: Icons.groups_2_rounded, title: t('ఇంకా సిబ్బంది లేరు', 'No staff yet'), sub: t('ఉద్యోగిని జోడించి జీతం, కట్, అడ్వాన్స్ లెక్క రాయండి', 'Add an employee to track salary, cuts and advances'))
            else
              for (final x in s.staff) _StaffRow(x, _month),
          ]),
        );
      },
    );
  }
}

class _StaffRow extends StatelessWidget {
  final Staff x;
  final String month;
  const _StaffRow(this.x, this.month);
  @override
  Widget build(BuildContext context) {
    final due = Store.I.staffDue(x, month);
    final paidAll = due <= 0;
    return Pressable(
      onTap: () => go(context, StaffPage(x.id, month: month)),
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
        padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
        decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.white.withOpacity(.05))),
        child: Row(children: [
          Avatar(x.name),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(x.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.text, fontSize: 15.5, fontWeight: FontWeight.w600)),
              const SizedBox(height: 3),
              Text('${x.role.isEmpty ? '' : '${x.role} • '}${t('జీతం', 'Salary')} ${money(x.salary)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.dim, fontSize: 12)),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(paidAll ? t('ఇచ్చేశారు', 'Paid') : money(due), style: TextStyle(color: paidAll ? C.green : C.gold, fontSize: 15.5, fontWeight: FontWeight.w700)),
            const SizedBox(height: 2),
            Text(paidAll ? '✓' : t('${x.payDay}వ తేదీ', 'Due on ${x.payDay}'), style: const TextStyle(color: C.dim, fontSize: 11.5)),
          ]),
        ]),
      ),
    );
  }
}

Future<void> staffSheet(BuildContext context, {Staff? edit}) async {
  final name = TextEditingController(text: edit?.name ?? '');
  final phone = TextEditingController(text: edit?.phone ?? '');
  final role = TextEditingController(text: edit?.role ?? '');
  final sal = TextEditingController(text: edit == null || edit.salary == 0 ? '' : edit.salary.toStringAsFixed(0));
  var day = edit?.payDay ?? 1;
  await sheet(context, (c) {
    return StatefulBuilder(builder: (c, set) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(edit == null ? t('కొత్త ఉద్యోగి', 'New employee') : t('వివరాలు మార్చండి', 'Edit details'),
            style: const TextStyle(color: C.text, fontSize: 20, fontWeight: FontWeight.w700)),
        const SizedBox(height: 18),
        Field(name, t('పేరు', 'Name'), icon: Icons.person_rounded, autofocus: edit == null),
        const SizedBox(height: 12),
        Field(role, t('పని (ఉదా: డ్రైవర్)', 'Role (e.g. Driver)'), icon: Icons.work_rounded),
        const SizedBox(height: 12),
        Field(sal, t('నెల జీతం', 'Monthly salary'), keyboard: TextInputType.number, prefix: '₹ ', formatters: [amountFormatter]),
        const SizedBox(height: 12),
        Field(phone, t('ఫోన్ (ఐచ్ఛికం)', 'Phone (optional)'), icon: Icons.phone_rounded, keyboard: TextInputType.phone, formatters: [digitsOnly]),
        const SizedBox(height: 14),
        Text(t('జీతం ఇచ్చే తేదీ', 'Salary day of month'), style: const TextStyle(color: C.sub, fontSize: 13)),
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
          label: t('సేవ్ చేయండి', 'Save'),
          icon: Icons.check_rounded,
          onTap: () {
            if (name.text.trim().isEmpty) return;
            final s = double.tryParse(sal.text) ?? 0;
            if (edit != null) {
              edit
                ..name = name.text.trim()
                ..role = role.text.trim()
                ..phone = phone.text.trim()
                ..salary = s
                ..payDay = day;
              Store.I.save();
            } else {
              Store.I.addStaff(Staff(id: newId(), name: name.text.trim(), role: role.text.trim(), phone: phone.text.trim(), salary: s, payDay: day));
            }
            Navigator.pop(c);
          },
        ),
      ]);
    });
  });
}

class StaffPage extends StatefulWidget {
  final String id;
  final String month;
  const StaffPage(this.id, {super.key, required this.month});
  @override
  State<StaffPage> createState() => _StaffPageState();
}

class _StaffPageState extends State<StaffPage> {
  late String _month = widget.month;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Store.I,
      builder: (context, _) {
        final x = Store.I.staffBy(widget.id);
        if (x == null) return const Scaffold(backgroundColor: C.bg);
        double sum(String k) => Store.I.staffSum(x.id, _month, k);
        final due = Store.I.staffDue(x, _month);
        final list = Store.I.staffEntriesOf(x.id, _month);
        return Scaffold(
          backgroundColor: C.bg,
          appBar: TopBar(x.name, back: true, sub: x.role, actions: [
            if (x.phone.isNotEmpty) IconButton(onPressed: () => launchUrl(Uri.parse('tel:${x.phone}')), icon: const Icon(Icons.call_rounded, color: C.text)),
            PopupMenuButton<String>(
              color: C.card2,
              icon: const Icon(Icons.more_vert_rounded, color: C.text),
              onSelected: (v) async {
                if (v == 'edit') staffSheet(context, edit: x);
                if (v == 'del' && await confirm(context, t('ఈ ఉద్యోగిని తొలగించాలా?', 'Remove this employee?'), t('అన్ని జీతం లెక్కలు కూడా పోతాయి.', 'All salary records will be removed too.'))) {
                  Store.I.deleteStaff(x.id);
                  if (context.mounted) Navigator.pop(context);
                }
              },
              itemBuilder: (_) => [
                PopupMenuItem(value: 'edit', child: Text(t('వివరాలు మార్చు', 'Edit'), style: const TextStyle(color: C.text))),
                PopupMenuItem(value: 'del', child: Text(t('తొలగించు', 'Remove'), style: const TextStyle(color: C.red))),
              ],
            ),
          ]),
          body: ListView(padding: const EdgeInsets.only(bottom: 30), children: [
            MonthBar(month: _month, onChanged: (m) => setState(() => _month = m)),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: GlassCard(
                gradient: kHeroGrad,
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
                child: Column(children: [
                  SumLine(t('నెల జీతం', 'Monthly salary'), x.salary),
                  SumLine(t('బోనస్ / అదనం', 'Bonus / extra'), sum('bonus'), color: C.green, prefix: '+ '),
                  SumLine(t('కట్', 'Cuts'), sum('cut'), color: C.red, prefix: '− '),
                  SumLine(t('అడ్వాన్స్', 'Advance'), sum('advance'), color: C.red, prefix: '− '),
                  SumLine(t('ఇప్పటికే ఇచ్చింది', 'Already paid'), sum('paid'), color: C.red, prefix: '− '),
                  const Divider(color: C.line, height: 20),
                  SumLine(due >= 0 ? t('ఇంకా ఇవ్వాల్సింది', 'Still to pay') : t('ఎక్కువ ఇచ్చారు', 'Paid extra'), due.abs(), color: due > 0 ? C.gold : C.green, bold: true),
                ]),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: Row(children: [
                _Chip(Icons.add_circle_outline_rounded, t('బోనస్', 'Bonus'), C.green, () => staffEntrySheet(context, x, 'bonus', _month)),
                _Chip(Icons.content_cut_rounded, t('కట్', 'Cut'), C.red, () => staffEntrySheet(context, x, 'cut', _month)),
                _Chip(Icons.payments_outlined, t('అడ్వాన్స్', 'Advance'), C.violet, () => staffEntrySheet(context, x, 'advance', _month)),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Row(children: [
                Expanded(
                  child: BigButton(
                    label: due > 0 ? '${t('జీతం ఇవ్వండి', 'Pay salary')}  ${money(due)}' : t('జీతం ఇవ్వండి', 'Pay salary'),
                    icon: Icons.account_balance_wallet_rounded,
                    onTap: () => staffEntrySheet(context, x, 'paid', _month, suggest: due > 0 ? due : null),
                  ),
                ),
                const SizedBox(width: 10),
                Pressable(
                  onTap: () => go(context, StatementPage(staffId: x.id, month: _month)),
                  child: Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(color: C.card2, borderRadius: BorderRadius.circular(14), border: Border.all(color: C.line)),
                    child: const Icon(Icons.receipt_long_rounded, color: C.text),
                  ),
                ),
              ]),
            ),
            SectionLabel(t('ఈ నెల లెక్కలు', 'This month')),
            if (list.isEmpty)
              Padding(
                padding: const EdgeInsets.all(20),
                child: Text(t('ఈ నెలలో ఇంకా ఏమీ రాయలేదు', 'Nothing written for this month yet'), textAlign: TextAlign.center, style: const TextStyle(color: C.dim)),
              )
            else
              for (final e in list)
                Pressable(
                  onLongPress: () async {
                    if (await confirm(context, t('ఇది తొలగించాలా?', 'Delete this?'), '${kindName(e.kind)} • ${money(e.amount)}')) Store.I.deleteStaffEntry(e.id);
                  },
                  child: Container(
                    margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                    decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(14)),
                    child: Row(children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(shape: BoxShape.circle, color: _kindColor(e.kind).withOpacity(.15)),
                        child: Icon(_kindIcon(e.kind), size: 18, color: _kindColor(e.kind)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(kindName(e.kind), style: const TextStyle(color: C.text, fontSize: 14.5, fontWeight: FontWeight.w600)),
                          Text('${dateStr(e.date)}${e.note.isEmpty ? '' : ' • ${e.note}'}', style: const TextStyle(color: C.dim, fontSize: 12)),
                        ]),
                      ),
                      Text('${e.kind == 'bonus' ? '+' : '−'} ${money(e.amount)}', style: TextStyle(color: _kindColor(e.kind), fontSize: 15, fontWeight: FontWeight.w700)),
                    ]),
                  ),
                ),
          ]),
        );
      },
    );
  }
}

Color _kindColor(String k) => switch (k) { 'bonus' => C.green, 'cut' => C.red, 'advance' => C.violet, _ => C.gold };
IconData _kindIcon(String k) => switch (k) {
      'bonus' => Icons.add_rounded,
      'cut' => Icons.content_cut_rounded,
      'advance' => Icons.payments_outlined,
      _ => Icons.account_balance_wallet_rounded,
    };

class _Chip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  const _Chip(this.icon, this.label, this.color, this.onTap);
  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Pressable(
          onTap: onTap,
          child: Container(
            height: 48,
            decoration: BoxDecoration(color: color.withOpacity(.1), borderRadius: BorderRadius.circular(14), border: Border.all(color: color.withOpacity(.35))),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 6),
              Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: color, fontSize: 13.5, fontWeight: FontWeight.w600))),
            ]),
          ),
        ),
      ),
    );
  }
}

Future<void> staffEntrySheet(BuildContext context, Staff x, String kind, String month, {double? suggest}) async {
  final amt = TextEditingController(text: suggest == null ? '' : suggest.toStringAsFixed(suggest % 1 == 0 ? 0 : 2));
  final note = TextEditingController();
  await sheet(context, (c) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('${kindName(kind)} — ${x.name}', style: const TextStyle(color: C.text, fontSize: 19, fontWeight: FontWeight.w700)),
      const SizedBox(height: 4),
      Text(monthName(month), style: const TextStyle(color: C.sub, fontSize: 13)),
      const SizedBox(height: 18),
      Field(amt, t('మొత్తం', 'Amount'), keyboard: const TextInputType.numberWithOptions(decimal: true), autofocus: true, big: true, prefix: '₹ ', formatters: [amountFormatter]),
      const SizedBox(height: 12),
      Field(note, kind == 'cut' ? t('ఎందుకు కట్ (ఉదా: 2 రోజులు సెలవు)', 'Reason (e.g. 2 days leave)') : t('వివరణ (ఐచ్ఛికం)', 'Note (optional)'), icon: Icons.edit_note_rounded),
      const SizedBox(height: 20),
      BigButton(
        label: t('సేవ్', 'Save'),
        icon: Icons.check_rounded,
        onTap: () {
          final a = double.tryParse(amt.text) ?? 0;
          if (a <= 0) return;
          final now = DateTime.now();
          final inMonth = monthKey(now) == month ? now : monthStart(month).add(const Duration(hours: 12));
          Store.I.addStaffEntry(StaffEntry(id: newId(), staffId: x.id, kind: kind, amount: a, month: month, note: note.text.trim(), date: inMonth));
          Navigator.pop(c);
        },
      ),
    ]);
  });
}

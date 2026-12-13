import 'package:flutter/material.dart';

import '../data.dart';
import '../ui.dart';

/// daily cash in / cash out
class CashbookPage extends StatelessWidget {
  const CashbookPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Store.I,
      builder: (context, _) {
        final s = Store.I;
        final (inT, outT) = s.cashOn(DateTime.now());
        final list = [...s.cash]..sort((a, b) => b.date.compareTo(a.date));
        // group by day
        final groups = <String, List<Cash>>{};
        for (final c in list) {
          groups.putIfAbsent('${c.date.year}-${c.date.month}-${c.date.day}', () => []).add(c);
        }
        return Scaffold(
          backgroundColor: C.bg,
          appBar: TopBar(t('క్యాష్ బుక్', 'Cashbook'), back: true, sub: t('రోజువారీ వచ్చింది / పోయింది', 'Daily cash in / out')),
          body: Column(children: [
            Expanded(
              child: ListView(padding: const EdgeInsets.only(bottom: 20), children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                  child: GlassCard(
                    gradient: kHeroGrad,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(t('చేతిలో ఉన్న డబ్బు', 'Cash in hand'), style: const TextStyle(color: C.sub, fontSize: 13)),
                      const SizedBox(height: 4),
                      Text(money(s.cashBalance(), sign: true), style: const TextStyle(color: C.text, fontSize: 30, fontWeight: FontWeight.w700, letterSpacing: -.5)),
                      const SizedBox(height: 12),
                      Row(children: [
                        Expanded(child: SumLine(t('ఈరోజు వచ్చింది', 'In today'), inT, color: C.green)),
                        const SizedBox(width: 16),
                        Expanded(child: SumLine(t('ఈరోజు పోయింది', 'Out today'), outT, color: C.red)),
                      ]),
                    ]),
                  ),
                ),
                if (list.isEmpty)
                  EmptyNote(icon: Icons.account_balance_wallet_rounded, title: t('ఇంకా ఎంట్రీలు లేవు', 'No entries yet'), sub: t('కింద "వచ్చింది" లేదా "పోయింది" నొక్కండి', 'Tap "Cash in" or "Cash out" below'))
                else
                  for (final g in groups.entries) ...[
                    _DayHead(g.value.first.date, g.value),
                    for (final c in g.value) _CashRow(c),
                  ],
              ]),
            ),
            SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                decoration: const BoxDecoration(color: C.bg2, border: Border(top: BorderSide(color: C.line))),
                child: Row(children: [
                  Expanded(
                      child: BigButton(
                          label: t('పోయింది', 'Cash out'),
                          icon: Icons.remove_rounded,
                          gradient: gradOf(const Color(0xFFF0566A), const Color(0xFFB91C3B)),
                          fg: Colors.white,
                          onTap: () => cashSheet(context, 'out'))),
                  const SizedBox(width: 12),
                  Expanded(
                      child: BigButton(
                          label: t('వచ్చింది', 'Cash in'),
                          icon: Icons.add_rounded,
                          gradient: gradOf(const Color(0xFF22C55E), const Color(0xFF15803D)),
                          fg: Colors.white,
                          onTap: () => cashSheet(context, 'in'))),
                ]),
              ),
            ),
          ]),
        );
      },
    );
  }
}

class _DayHead extends StatelessWidget {
  final DateTime d;
  final List<Cash> items;
  const _DayHead(this.d, this.items);
  @override
  Widget build(BuildContext context) {
    var net = 0.0;
    for (final c in items) {
      net += c.type == 'in' ? c.amount : -c.amount;
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 6),
      child: Row(children: [
        Expanded(child: Text(agoStr(d) == t('ఈరోజు', 'Today') || agoStr(d) == t('నిన్న', 'Yesterday') ? '${agoStr(d)} • ${dateStr(d)}' : dateStr(d), style: const TextStyle(color: C.sub, fontSize: 12.5, fontWeight: FontWeight.w600))),
        Text(money(net, sign: true), style: TextStyle(color: net >= 0 ? C.green : C.red, fontSize: 12.5, fontWeight: FontWeight.w600)),
      ]),
    );
  }
}

class _CashRow extends StatelessWidget {
  final Cash c;
  const _CashRow(this.c);
  @override
  Widget build(BuildContext context) {
    final inn = c.type == 'in';
    return Pressable(
      onLongPress: () async {
        if (await confirm(context, t('ఇది తొలగించాలా?', 'Delete this?'), money(c.amount))) Store.I.deleteCash(c.id);
      },
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
        decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(14)),
        child: Row(children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(shape: BoxShape.circle, color: (inn ? C.green : C.red).withOpacity(.14)),
            child: Icon(inn ? Icons.south_west_rounded : Icons.north_east_rounded, size: 18, color: inn ? C.green : C.red),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(c.note.isEmpty ? (inn ? t('వచ్చింది', 'Cash in') : t('పోయింది', 'Cash out')) : c.note,
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.text, fontSize: 14.5, fontWeight: FontWeight.w500)),
              Text(timeStr(c.date), style: const TextStyle(color: C.dim, fontSize: 12)),
            ]),
          ),
          Text('${inn ? '+' : '−'} ${money(c.amount)}', style: TextStyle(color: inn ? C.green : C.red, fontSize: 15, fontWeight: FontWeight.w700)),
        ]),
      ),
    );
  }
}

Future<void> cashSheet(BuildContext context, String type) async {
  final amt = TextEditingController();
  final note = TextEditingController();
  var date = DateTime.now();
  final inn = type == 'in';
  await sheet(context, (c) {
    return StatefulBuilder(builder: (c, set) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(inn ? t('డబ్బు వచ్చింది', 'Cash in') : t('డబ్బు పోయింది', 'Cash out'), style: const TextStyle(color: C.text, fontSize: 20, fontWeight: FontWeight.w700)),
        const SizedBox(height: 18),
        Field(amt, t('మొత్తం', 'Amount'), keyboard: const TextInputType.numberWithOptions(decimal: true), autofocus: true, big: true, prefix: '₹ ', formatters: [amountFormatter]),
        const SizedBox(height: 12),
        Field(note, t('దేనికి (ఉదా: అమ్మకం, టీ, పెట్రోల్)', 'For what (e.g. sale, tea, petrol)'), icon: Icons.edit_note_rounded),
        const SizedBox(height: 12),
        Pressable(
          onTap: () async {
            final d = await pickDate(c, date, last: DateTime.now());
            if (d != null) set(() => date = DateTime(d.year, d.month, d.day, DateTime.now().hour, DateTime.now().minute));
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
            decoration: BoxDecoration(color: C.bg2, borderRadius: BorderRadius.circular(14), border: Border.all(color: C.line)),
            child: Row(children: [
              const Icon(Icons.event_rounded, color: C.sub, size: 20),
              const SizedBox(width: 12),
              Text(dateStr(date), style: const TextStyle(color: C.text, fontSize: 15)),
              const Spacer(),
              const Icon(Icons.expand_more_rounded, color: C.sub),
            ]),
          ),
        ),
        const SizedBox(height: 20),
        BigButton(
          label: t('సేవ్', 'Save'),
          icon: Icons.check_rounded,
          gradient: inn ? gradOf(const Color(0xFF22C55E), const Color(0xFF15803D)) : gradOf(const Color(0xFFF0566A), const Color(0xFFB91C3B)),
          fg: Colors.white,
          onTap: () {
            final a = double.tryParse(amt.text) ?? 0;
            if (a <= 0) return;
            Store.I.addCash(Cash(id: newId(), type: type, amount: a, note: note.text.trim(), date: date));
            Navigator.pop(c);
          },
        ),
      ]);
    });
  });
}

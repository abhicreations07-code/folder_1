import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data.dart';
import '../statement.dart';
import '../ui.dart';

/// Customers / Suppliers ledger
class KhataTab extends StatefulWidget {
  const KhataTab({super.key});
  @override
  State<KhataTab> createState() => _KhataTabState();
}

class _KhataTabState extends State<KhataTab> {
  String _kind = 'c';
  String _q = '';

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Store.I,
      builder: (context, _) {
        final s = Store.I;
        final (get, give) = s.totals(_kind);
        final list = s.parties.where((p) => p.kind == _kind && (_q.isEmpty || p.name.toLowerCase().contains(_q.toLowerCase()) || p.phone.contains(_q))).toList()
          ..sort((a, b) => (s.lastActivity(b.id) ?? b.created).compareTo(s.lastActivity(a.id) ?? a.created));
        return Scaffold(
          backgroundColor: C.bg,
          appBar: TopBar(t('ఖాతా పుస్తకం', 'Khata Book'), sub: s.business.isEmpty ? t('కస్టమర్లు & సప్లయర్లు', 'Customers & suppliers') : s.business),
          floatingActionButton: FloatingActionButton.extended(
            backgroundColor: C.gold,
            foregroundColor: const Color(0xFF231703),
            onPressed: () => addPartySheet(context, _kind),
            icon: const Icon(Icons.person_add_alt_1_rounded),
            label: Text(_kind == 'c' ? t('కస్టమర్ జోడించు', 'Add customer') : t('సప్లయర్ జోడించు', 'Add supplier'),
                style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
          body: ListView(padding: const EdgeInsets.only(bottom: 110), children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              child: _Segment(
                value: _kind,
                items: {'c': t('కస్టమర్లు', 'Customers'), 's': t('సప్లయర్లు', 'Suppliers')},
                onChanged: (v) => setState(() => _kind = v),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: TwoTotals(leftLabel: t('మీకు రావాల్సింది', 'You will get'), left: get, rightLabel: t('మీరు ఇవ్వాల్సింది', 'You will give'), right: give),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
              child: TextField(
                onChanged: (v) => setState(() => _q = v.trim()),
                cursorColor: C.gold,
                style: const TextStyle(color: C.text),
                decoration: InputDecoration(
                  hintText: t('పేరు లేదా నంబర్ వెతకండి', 'Search name or number'),
                  hintStyle: const TextStyle(color: C.dim),
                  prefixIcon: const Icon(Icons.search_rounded, color: C.sub),
                  filled: true,
                  fillColor: C.card,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: C.line)),
                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: C.gold)),
                ),
              ),
            ),
            if (list.isEmpty)
              EmptyNote(
                icon: _kind == 'c' ? Icons.people_alt_rounded : Icons.local_shipping_rounded,
                title: _q.isNotEmpty ? t('ఎవరూ దొరకలేదు', 'No match') : (_kind == 'c' ? t('ఇంకా కస్టమర్లు లేరు', 'No customers yet') : t('ఇంకా సప్లయర్లు లేరు', 'No suppliers yet')),
                sub: _q.isNotEmpty ? '' : t('కింద బటన్ నొక్కి మొదటి ఖాతా తెరవండి', 'Tap the button below to open the first account'),
              )
            else
              for (final p in list) _PartyRow(p),
          ]),
        );
      },
    );
  }
}

class _Segment extends StatelessWidget {
  final String value;
  final Map<String, String> items;
  final ValueChanged<String> onChanged;
  const _Segment({required this.value, required this.items, required this.onChanged});
  @override
  Widget build(BuildContext context) {
    return Container(
      height: 46,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(14), border: Border.all(color: C.line)),
      child: Row(children: [
        for (final e in items.entries)
          Expanded(
            child: GestureDetector(
              onTap: () => onChanged(e.key),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  gradient: e.key == value ? kGoldGrad : null,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(e.value,
                    style: TextStyle(color: e.key == value ? const Color(0xFF231703) : C.sub, fontSize: 14, fontWeight: FontWeight.w600)),
              ),
            ),
          ),
      ]),
    );
  }
}

class _PartyRow extends StatelessWidget {
  final Party p;
  const _PartyRow(this.p);
  @override
  Widget build(BuildContext context) {
    final b = Store.I.balance(p.id);
    return Pressable(
      onTap: () => go(context, PartyPage(p.id)),
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
        decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.white.withOpacity(.05))),
        child: Row(children: [
          Avatar(p.name),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.text, fontSize: 15.5, fontWeight: FontWeight.w600)),
              const SizedBox(height: 3),
              Text(agoStr(Store.I.lastActivity(p.id)), style: const TextStyle(color: C.dim, fontSize: 12)),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(money(b.abs()), style: TextStyle(color: b == 0 ? C.sub : (b > 0 ? C.green : C.red), fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 2),
            Text(b == 0 ? t('సరిపోయింది', 'Settled') : (b > 0 ? t('రావాలి', 'You\'ll get') : t('ఇవ్వాలి', 'You\'ll give')),
                style: const TextStyle(color: C.dim, fontSize: 11.5)),
          ]),
        ]),
      ),
    );
  }
}

Future<void> addPartySheet(BuildContext context, String kind, {Party? edit}) async {
  final name = TextEditingController(text: edit?.name ?? '');
  final phone = TextEditingController(text: edit?.phone ?? '');
  await sheet(context, (c) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(edit != null ? t('వివరాలు మార్చండి', 'Edit details') : (kind == 'c' ? t('కొత్త కస్టమర్', 'New customer') : t('కొత్త సప్లయర్', 'New supplier')),
          style: const TextStyle(color: C.text, fontSize: 20, fontWeight: FontWeight.w700)),
      const SizedBox(height: 18),
      Field(name, t('పేరు', 'Name'), icon: Icons.person_rounded, autofocus: true),
      const SizedBox(height: 12),
      Field(phone, t('ఫోన్ నంబర్ (ఐచ్ఛికం)', 'Phone number (optional)'), icon: Icons.phone_rounded, keyboard: TextInputType.phone, formatters: [digitsOnly]),
      const SizedBox(height: 20),
      BigButton(
        label: t('సేవ్ చేయండి', 'Save'),
        icon: Icons.check_rounded,
        onTap: () {
          if (name.text.trim().isEmpty) return;
          if (edit != null) {
            edit.name = name.text.trim();
            edit.phone = phone.text.trim();
            Store.I.save();
          } else {
            Store.I.addParty(name.text, phone.text, kind);
          }
          Navigator.pop(c);
        },
      ),
    ]);
  });
}

/// one customer / supplier — Khatabook-like ledger
class PartyPage extends StatelessWidget {
  final String id;
  const PartyPage(this.id, {super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Store.I,
      builder: (context, _) {
        final p = Store.I.party(id);
        if (p == null) return const Scaffold(backgroundColor: C.bg);
        final b = Store.I.balance(id);
        final list = Store.I.entriesOf(id);
        return Scaffold(
          backgroundColor: C.bg,
          appBar: TopBar(p.name, back: true, sub: p.phone.isEmpty ? null : '+91 ${p.phone}', actions: [
            PopupMenuButton<String>(
              color: C.card2,
              icon: const Icon(Icons.more_vert_rounded, color: C.text),
              onSelected: (v) async {
                if (v == 'edit') addPartySheet(context, p.kind, edit: p);
                if (v == 'del' && await confirm(context, t('ఈ ఖాతా తొలగించాలా?', 'Delete this account?'), t('అన్ని లావాదేవీలు కూడా పోతాయి.', 'All its entries will be removed too.'))) {
                  Store.I.deleteParty(id);
                  if (context.mounted) Navigator.pop(context);
                }
              },
              itemBuilder: (_) => [
                PopupMenuItem(value: 'edit', child: Text(t('వివరాలు మార్చు', 'Edit'), style: const TextStyle(color: C.text))),
                PopupMenuItem(value: 'del', child: Text(t('ఖాతా తొలగించు', 'Delete account'), style: const TextStyle(color: C.red))),
              ],
            ),
          ]),
          body: Column(children: [
            Expanded(
              child: ListView(padding: const EdgeInsets.only(bottom: 20), children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                  child: GlassCard(
                    gradient: b >= 0 ? gradOf(const Color(0xFF123B2C), const Color(0xFF0E1F2A)) : gradOf(const Color(0xFF3E1526), const Color(0xFF1B1428)),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(b == 0 ? t('ఖాతా సరిపోయింది', 'All settled') : (b > 0 ? t('మీకు రావాల్సింది', 'You will get') : t('మీరు ఇవ్వాల్సింది', 'You will give')),
                          style: const TextStyle(color: C.sub, fontSize: 13)),
                      const SizedBox(height: 6),
                      Text(money(b.abs()), style: TextStyle(color: b == 0 ? C.text : (b > 0 ? C.green : C.red), fontSize: 32, fontWeight: FontWeight.w700, letterSpacing: -.6)),
                      const SizedBox(height: 14),
                      Row(children: [
                        _Act(Icons.calendar_month_rounded, p.due == null ? t('గుర్తు తేదీ', 'Due date') : dateShort(p.due!), () async {
                          final d = await pickDate(context, p.due ?? DateTime.now().add(const Duration(days: 7)));
                          if (d != null) {
                            p.due = d;
                            Store.I.save();
                          }
                        }, on: p.due != null),
                        _Act(Icons.chat_rounded, 'WhatsApp', () => _remind(context, p, b, whatsapp: true)),
                        _Act(Icons.sms_rounded, 'SMS', () => _remind(context, p, b, whatsapp: false)),
                        _Act(Icons.picture_as_pdf_rounded, t('రిపోర్ట్', 'Report'), () => go(context, StatementPage(partyId: id))),
                        if (p.phone.isNotEmpty) _Act(Icons.call_rounded, t('కాల్', 'Call'), () => launchUrl(Uri.parse('tel:${p.phone}'))),
                      ]),
                    ]),
                  ),
                ),
                if (list.isEmpty)
                  EmptyNote(icon: Icons.receipt_long_rounded, title: t('ఇంకా లావాదేవీలు లేవు', 'No entries yet'), sub: t('కింద "ఇచ్చాను" లేదా "తీసుకున్నాను" నొక్కండి', 'Tap "You gave" or "You got" below'))
                else ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 18, 18, 6),
                    child: Row(children: [
                      Expanded(child: Text(t('లావాదేవీలు', 'Entries'), style: const TextStyle(color: C.sub, fontSize: 12.5, fontWeight: FontWeight.w600))),
                      SizedBox(width: 88, child: Text(t('ఇచ్చాను', 'You gave'), textAlign: TextAlign.right, style: const TextStyle(color: C.sub, fontSize: 12.5, fontWeight: FontWeight.w600))),
                      SizedBox(width: 88, child: Text(t('తీసుకున్నా', 'You got'), textAlign: TextAlign.right, style: const TextStyle(color: C.sub, fontSize: 12.5, fontWeight: FontWeight.w600))),
                    ]),
                  ),
                  for (final e in list) _EntryRow(e, runningAfter(list, e)),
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
                      label: t('ఇచ్చాను ₹', 'You gave ₹'),
                      gradient: gradOf(const Color(0xFFF0566A), const Color(0xFFB91C3B)),
                      fg: Colors.white,
                      onTap: () => entrySheet(context, p, 'gave'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: BigButton(
                      label: t('తీసుకున్నాను ₹', 'You got ₹'),
                      gradient: gradOf(const Color(0xFF22C55E), const Color(0xFF15803D)),
                      fg: Colors.white,
                      onTap: () => entrySheet(context, p, 'got'),
                    ),
                  ),
                ]),
              ),
            ),
          ]),
        );
      },
    );
  }

  /// balance right after this entry (list is newest first)
  static double runningAfter(List<Entry> newestFirst, Entry e) {
    var b = 0.0;
    for (final x in newestFirst.reversed) {
      b += x.type == 'gave' ? x.amount : -x.amount;
      if (x.id == e.id) break;
    }
    return b;
  }

  static Future<void> _remind(BuildContext context, Party p, double b, {required bool whatsapp}) async {
    final biz = Store.I.business.isEmpty ? '' : ' — ${Store.I.business}';
    final msg = b > 0
        ? t('నమస్తే ${p.name} గారు, మీ బాకీ ${money(b)} ఉంది. దయచేసి వీలైనంత త్వరగా చెల్లించండి. ధన్యవాదాలు$biz',
            'Hello ${p.name}, your pending balance is ${money(b)}. Kindly pay at the earliest. Thank you$biz')
        : t('నమస్తే ${p.name} గారు, మీకు ఇవ్వాల్సిన మొత్తం ${money(-b)}. త్వరలో చెల్లిస్తాను$biz', 'Hello ${p.name}, I owe you ${money(-b)}. Will pay soon$biz');
    final phone = p.phone.replaceAll(RegExp(r'\D'), '');
    final Uri uri;
    if (whatsapp) {
      uri = Uri.parse('https://wa.me/${phone.isEmpty ? '' : (phone.length == 10 ? '91$phone' : phone)}?text=${Uri.encodeComponent(msg)}');
    } else {
      uri = Uri.parse('sms:$phone?body=${Uri.encodeComponent(msg)}');
    }
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) toast(context, t('యాప్ తెరవలేకపోయాం', 'Could not open the app'));
  }
}

class _Act extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool on;
  const _Act(this.icon, this.label, this.onTap, {this.on = false});
  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Pressable(
        onTap: onTap,
        child: Column(children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: on ? C.gold.withOpacity(.18) : Colors.white.withOpacity(.07),
              border: Border.all(color: on ? C.gold.withOpacity(.6) : Colors.white.withOpacity(.08)),
            ),
            child: Icon(icon, size: 20, color: on ? C.gold : C.text),
          ),
          const SizedBox(height: 6),
          Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: on ? C.gold : C.sub, fontSize: 11.5)),
        ]),
      ),
    );
  }
}

class _EntryRow extends StatelessWidget {
  final Entry e;
  final double after;
  const _EntryRow(this.e, this.after);
  @override
  Widget build(BuildContext context) {
    final gave = e.type == 'gave';
    return Pressable(
      onLongPress: () async {
        if (await confirm(context, t('ఈ లావాదేవీ తొలగించాలా?', 'Delete this entry?'), '${money(e.amount)} • ${dateStr(e.date)}')) Store.I.deleteEntry(e.id);
      },
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 6, 16, 0),
        padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
        decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(14)),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${dateStr(e.date)} • ${timeStr(e.date)}', style: const TextStyle(color: C.text, fontSize: 13, fontWeight: FontWeight.w500)),
              const SizedBox(height: 3),
              Text('${t('బాకీ', 'Bal.')} ${money(after.abs())}', style: TextStyle(color: after >= 0 ? C.green.withOpacity(.75) : C.red.withOpacity(.75), fontSize: 11.5)),
              if (e.note.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(e.note, style: const TextStyle(color: C.sub, fontSize: 12.5)),
              ],
            ]),
          ),
          SizedBox(
            width: 88,
            child: Text(gave ? money(e.amount) : '', textAlign: TextAlign.right, style: const TextStyle(color: C.red, fontSize: 14.5, fontWeight: FontWeight.w700)),
          ),
          SizedBox(
            width: 88,
            child: Text(gave ? '' : money(e.amount), textAlign: TextAlign.right, style: const TextStyle(color: C.green, fontSize: 14.5, fontWeight: FontWeight.w700)),
          ),
        ]),
      ),
    );
  }
}

/// amount + note + date sheet for gave / got
Future<void> entrySheet(BuildContext context, Party p, String type) async {
  final amt = TextEditingController();
  final note = TextEditingController();
  var date = DateTime.now();
  final gave = type == 'gave';
  await sheet(context, (c) {
    return StatefulBuilder(builder: (c, set) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Avatar(p.name, size: 36),
          const SizedBox(width: 10),
          Expanded(
            child: Text(gave ? t('${p.name} కి ఇచ్చారు', 'You gave to ${p.name}') : t('${p.name} నుంచి తీసుకున్నారు', 'You got from ${p.name}'),
                style: const TextStyle(color: C.text, fontSize: 17, fontWeight: FontWeight.w600)),
          ),
        ]),
        const SizedBox(height: 18),
        Field(amt, t('మొత్తం', 'Amount'), keyboard: const TextInputType.numberWithOptions(decimal: true), autofocus: true, big: true, prefix: '₹ ', formatters: [amountFormatter]),
        const SizedBox(height: 12),
        Field(note, t('వివరణ (ఐచ్ఛికం)', 'Note (optional)'), icon: Icons.edit_note_rounded),
        const SizedBox(height: 12),
        Pressable(
          onTap: () async {
            final d = await pickDate(c, date, last: DateTime.now().add(const Duration(days: 365)));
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
          gradient: gave ? gradOf(const Color(0xFFF0566A), const Color(0xFFB91C3B)) : gradOf(const Color(0xFF22C55E), const Color(0xFF15803D)),
          fg: Colors.white,
          onTap: () {
            final a = double.tryParse(amt.text) ?? 0;
            if (a <= 0) return;
            Store.I.addEntry(Entry(id: newId(), partyId: p.id, type: type, amount: a, note: note.text.trim(), date: date));
            Navigator.pop(c);
          },
        ),
      ]);
    });
  });
}

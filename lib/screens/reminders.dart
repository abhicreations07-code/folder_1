import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data.dart';
import '../ui.dart';
import 'home.dart';

class RemindersPage extends StatelessWidget {
  const RemindersPage({super.key});
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Store.I,
      builder: (context, _) {
        final rem = Store.I.reminders();
        final over = rem.where((r) => r.days < 0).toList();
        final today = rem.where((r) => r.days == 0).toList();
        final soon = rem.where((r) => r.days > 0).toList();
        return Scaffold(
          backgroundColor: C.bg,
          appBar: TopBar(t('గుర్తు చేయాల్సినవి', 'Reminders'), back: true, sub: t('${rem.length} ఉన్నాయి', '${rem.length} pending')),
          body: rem.isEmpty
              ? EmptyNote(
                  icon: Icons.notifications_active_rounded,
                  title: t('ఏ గుర్తులు లేవు', 'No reminders'),
                  sub: t('కస్టమర్ ఖాతాలో "గుర్తు తేదీ" పెట్టండి, జీతం తేదీ, నెల చెల్లింపులు ఇక్కడ వస్తాయి.',
                      'Set a due date in a customer account; salary days and monthly payments appear here too.'))
              : ListView(padding: const EdgeInsets.only(bottom: 30), children: [
                  if (over.isNotEmpty) ...[SectionLabel(t('గడువు దాటినవి', 'Overdue')), for (final r in over) ReminderRow(r)],
                  if (today.isNotEmpty) ...[SectionLabel(t('ఈరోజు', 'Today')), for (final r in today) ReminderRow(r)],
                  if (soon.isNotEmpty) ...[SectionLabel(t('రాబోయేవి', 'Upcoming')), for (final r in soon) ReminderRow(r)],
                ]),
        );
      },
    );
  }
}

class ReminderRow extends StatelessWidget {
  final Reminder r;
  const ReminderRow(this.r, {super.key});

  @override
  Widget build(BuildContext context) {
    final (icon, color, what) = switch (r.what) {
      'collect' => (Icons.call_received_rounded, C.green, t('వసూలు చేయాలి', 'Collect')),
      'pay' => (Icons.call_made_rounded, C.red, t('చెల్లించాలి', 'Pay')),
      'salary' => (Icons.badge_rounded, C.gold, t('జీతం ఇవ్వాలి', 'Salary due')),
      _ => (Icons.receipt_long_rounded, C.violet, t('కట్టాలి', 'Bill due')),
    };
    final when = r.days < 0 ? t('${-r.days} రోజులు ఆలస్యం', '${-r.days} days late') : (r.days == 0 ? t('ఈరోజు', 'Today') : (r.days == 1 ? t('రేపు', 'Tomorrow') : dateShort(r.date)));
    final party = r.kind == 'party' ? Store.I.party(r.id) : null;
    return Pressable(
      onTap: () => openReminder(context, r),
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
        decoration: BoxDecoration(
          color: C.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: r.days < 0 ? C.red.withOpacity(.45) : Colors.white.withOpacity(.05)),
        ),
        child: Row(children: [
          Container(width: 40, height: 40, decoration: BoxDecoration(shape: BoxShape.circle, color: color.withOpacity(.14)), child: Icon(icon, size: 20, color: color)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(r.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.text, fontSize: 15, fontWeight: FontWeight.w600)),
              const SizedBox(height: 2),
              Text('$what  •  $when', style: TextStyle(color: r.days < 0 ? C.red : C.dim, fontSize: 12)),
            ]),
          ),
          Text(money(r.amount), style: TextStyle(color: color, fontSize: 15, fontWeight: FontWeight.w700)),
          if (party != null && r.what == 'collect') ...[
            const SizedBox(width: 6),
            IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: () {
                final msg = t('నమస్తే ${party.name} గారు, మీ బాకీ ${money(r.amount)} ఉంది. దయచేసి చెల్లించండి. ధన్యవాదాలు',
                    'Hello ${party.name}, your pending balance is ${money(r.amount)}. Kindly pay. Thank you');
                final ph = party.phone.replaceAll(RegExp(r'\D'), '');
                launchUrl(Uri.parse('https://wa.me/${ph.length == 10 ? '91$ph' : ph}?text=${Uri.encodeComponent(msg)}'), mode: LaunchMode.externalApplication);
              },
              icon: const Icon(Icons.send_rounded, color: C.green, size: 20),
            ),
          ],
          if (r.kind == 'bill') ...[
            const SizedBox(width: 6),
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: t('కట్టేశాను', 'Mark paid'),
              onPressed: () {
                for (final b in Store.I.bills) {
                  if (b.id == r.id) Store.I.togglePaid(b, monthKey(DateTime.now()));
                }
                toast(context, t('కట్టినట్టు గుర్తు పెట్టాం', 'Marked as paid'));
              },
              icon: const Icon(Icons.check_circle_outline_rounded, color: C.green, size: 22),
            ),
          ],
        ]),
      ),
    );
  }
}

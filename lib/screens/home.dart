import 'package:flutter/material.dart';

import '../data.dart';
import '../ui.dart';
import 'cashbook.dart';
import 'khata.dart';
import 'more.dart';
import 'reminders.dart';
import 'staff.dart';

class HomeTab extends StatelessWidget {
  final void Function(int tab) goTab;
  const HomeTab({super.key, required this.goTab});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Store.I,
      builder: (context, _) {
        final s = Store.I;
        final (cg, cv) = s.totals('c');
        final (sg, sv) = s.totals('s');
        final get = cg + sg, give = cv + sv;
        final rem = s.reminders();
        final urgent = rem.where((r) => r.days <= 3).toList();
        final mk = monthKey(DateTime.now());
        var staffDue = 0.0;
        for (final x in s.staff) {
          final d = s.staffDue(x, mk);
          if (d > 0) staffDue += d;
        }
        final hour = DateTime.now().hour;
        final hello = hour < 12 ? t('శుభోదయం', 'Good morning') : (hour < 17 ? t('నమస్కారం', 'Good afternoon') : t('శుభ సాయంత్రం', 'Good evening'));
        return Scaffold(
          backgroundColor: C.bg,
          body: ListView(padding: EdgeInsets.only(top: MediaQuery.of(context).padding.top + 10, bottom: 30), children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 6, 12, 0),
              child: Row(children: [
                Container(
                  width: 42,
                  height: 42,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(gradient: kGoldGrad, borderRadius: BorderRadius.circular(12)),
                  child: const Text('₹', style: TextStyle(color: Color(0xFF231703), fontSize: 22, fontWeight: FontWeight.w800)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('$hello${s.owner.isEmpty ? '' : ', ${s.owner}'}', style: const TextStyle(color: C.sub, fontSize: 12.5)),
                    Text(s.business.isEmpty ? t('మన ఖాతా', 'Mana Khata') : s.business,
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.text, fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: -.4)),
                  ]),
                ),
                IconButton(
                  onPressed: () => go(context, const RemindersPage()),
                  icon: Badge(
                    isLabelVisible: urgent.isNotEmpty,
                    backgroundColor: C.red,
                    label: Text('${urgent.length}'),
                    child: const Icon(Icons.notifications_rounded, color: C.text),
                  ),
                ),
              ]),
            ),
            // hero
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
              child: Container(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF263C73), Color(0xFF142042), Color(0xFF0F1830)]),
                  border: Border.all(color: Colors.white.withOpacity(.08)),
                  boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 30, offset: Offset(0, 16), spreadRadius: -12)],
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Text(t('మొత్తం ఖాతా', 'Net position'), style: const TextStyle(color: Color(0xFFB9C4DE), fontSize: 13)),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(color: Colors.white.withOpacity(.08), borderRadius: BorderRadius.circular(20)),
                      child: Text(dateStr(DateTime.now()), style: const TextStyle(color: Color(0xFFB9C4DE), fontSize: 11.5)),
                    ),
                  ]),
                  const SizedBox(height: 8),
                  Text(money(get - give, sign: true), style: const TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.w700, letterSpacing: -.8)),
                  const SizedBox(height: 16),
                  Row(children: [
                    _HeroPart(Icons.south_west_rounded, t('రావాల్సింది', 'To get'), get, C.green),
                    const SizedBox(width: 10),
                    _HeroPart(Icons.north_east_rounded, t('ఇవ్వాల్సింది', 'To give'), give, C.red),
                  ]),
                ]),
              ),
            ),
            // quick tiles
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 14, 12, 0),
              child: Row(children: [
                _Tile(Icons.menu_book_rounded, t('ఖాతాలు', 'Khata'), '${s.parties.length}', const [Color(0xFF5B8CFF), Color(0xFF3A5BD9)], () => goTab(1)),
                _Tile(Icons.account_balance_wallet_rounded, t('క్యాష్ బుక్', 'Cashbook'), money(s.cashBalance()), const [Color(0xFF34D399), Color(0xFF0F9D6E)],
                    () => go(context, const CashbookPage())),
                _Tile(Icons.badge_rounded, t('జీతాలు', 'Salary'), money(staffDue), const [Color(0xFFF7C76B), Color(0xFFD38E1C)], () => goTab(2)),
                _Tile(Icons.family_restroom_rounded, t('కుటుంబం', 'Family'), money(s.incomeIn(mk) - s.billsTotal(mk), sign: true),
                    const [Color(0xFFB79CFF), Color(0xFF7B5CE6)], () => goTab(3)),
              ]),
            ),
            SectionLabel(
              t('గుర్తు చేయాల్సినవి', 'Reminders'),
              trailing: rem.isEmpty
                  ? null
                  : TextButton(onPressed: () => go(context, const RemindersPage()), child: Text(t('అన్నీ చూడు', 'See all'), style: const TextStyle(color: C.gold))),
            ),
            if (rem.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: GlassCard(
                  child: Row(children: [
                    const Icon(Icons.verified_rounded, color: C.green),
                    const SizedBox(width: 12),
                    Expanded(child: Text(t('అన్నీ సరిగ్గా ఉన్నాయి. ఏ బాకీ గుర్తు లేదు.', 'All clear. Nothing due right now.'), style: const TextStyle(color: C.sub))),
                  ]),
                ),
              )
            else
              for (final r in rem.take(5)) ReminderRow(r),
            SectionLabel(t('ఇటీవలి ఖాతాలు', 'Recent accounts'),
                trailing: TextButton(onPressed: () => goTab(1), child: Text(t('అన్నీ', 'All'), style: const TextStyle(color: C.gold)))),
            ..._recent(context),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Pressable(
                onTap: () => go(context, const MorePage()),
                child: GlassCard(
                  color: C.card,
                  child: Row(children: [
                    const Icon(Icons.shield_rounded, color: C.gold),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(t('మీ డేటా మీ ఫోన్‌లోనే ఉంటుంది. అప్పుడప్పుడు Backup తీసుకోండి.', 'Your data stays on this phone. Take a backup now and then.'),
                          style: const TextStyle(color: C.sub, fontSize: 13, height: 1.35)),
                    ),
                    const Icon(Icons.chevron_right_rounded, color: C.sub),
                  ]),
                ),
              ),
            ),
          ]),
        );
      },
    );
  }

  List<Widget> _recent(BuildContext context) {
    final s = Store.I;
    final list = [...s.parties]..sort((a, b) => (s.lastActivity(b.id) ?? b.created).compareTo(s.lastActivity(a.id) ?? a.created));
    if (list.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: BigButton(label: t('మొదటి కస్టమర్‌ని జోడించండి', 'Add your first customer'), icon: Icons.person_add_alt_1_rounded, onTap: () => addPartySheet(context, 'c')),
        ),
      ];
    }
    return [
      SizedBox(
        height: 104,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: list.length > 10 ? 10 : list.length,
          separatorBuilder: (_, __) => const SizedBox(width: 10),
          itemBuilder: (_, i) {
            final p = list[i];
            final b = s.balance(p.id);
            return Pressable(
              onTap: () => go(context, PartyPage(p.id)),
              child: Container(
                width: 96,
                padding: const EdgeInsets.fromLTRB(8, 12, 8, 10),
                decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(16)),
                child: Column(children: [
                  Avatar(p.name, size: 38),
                  const SizedBox(height: 6),
                  Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.text, fontSize: 12.5, fontWeight: FontWeight.w600)),
                  Text(money(b.abs()), maxLines: 1, style: TextStyle(color: b == 0 ? C.dim : (b > 0 ? C.green : C.red), fontSize: 11.5, fontWeight: FontWeight.w600)),
                ]),
              ),
            );
          },
        ),
      ),
    ];
  }
}

class _HeroPart extends StatelessWidget {
  final IconData icon;
  final String label;
  final double v;
  final Color c;
  const _HeroPart(this.icon, this.label, this.v, this.c);
  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: BoxDecoration(color: Colors.white.withOpacity(.06), borderRadius: BorderRadius.circular(14)),
        child: Row(children: [
          Container(width: 30, height: 30, decoration: BoxDecoration(shape: BoxShape.circle, color: c.withOpacity(.16)), child: Icon(icon, size: 16, color: c)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: const TextStyle(color: Color(0xFFB9C4DE), fontSize: 11.5)),
              FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(money(v), style: TextStyle(color: c, fontSize: 15.5, fontWeight: FontWeight.w700))),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  final IconData icon;
  final String label, value;
  final List<Color> cols;
  final VoidCallback onTap;
  const _Tile(this.icon, this.label, this.value, this.cols, this.onTap);
  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Pressable(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.fromLTRB(8, 12, 8, 10),
            decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.white.withOpacity(.05))),
            child: Column(children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: cols)),
                child: Icon(icon, color: Colors.white, size: 21),
              ),
              const SizedBox(height: 8),
              Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.text, fontSize: 12, fontWeight: FontWeight.w600)),
              const SizedBox(height: 2),
              FittedBox(fit: BoxFit.scaleDown, child: Text(value, maxLines: 1, style: const TextStyle(color: C.sub, fontSize: 11))),
            ]),
          ),
        ),
      ),
    );
  }
}

/// opens the right page for a reminder
void openReminder(BuildContext context, Reminder r) {
  switch (r.kind) {
    case 'party':
      go(context, PartyPage(r.id));
    case 'staff':
      go(context, StaffPage(r.id, month: monthKey(DateTime.now())));
    default:
      break;
  }
}

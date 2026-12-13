import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../data.dart';
import '../ui.dart';
import 'cashbook.dart';
import 'reminders.dart';

class MorePage extends StatelessWidget {
  final bool asTab;
  const MorePage({super.key, this.asTab = false});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Store.I,
      builder: (context, _) {
        final s = Store.I;
        return Scaffold(
          backgroundColor: C.bg,
          appBar: TopBar(t('మరిన్ని', 'More'), back: !asTab),
          body: ListView(padding: const EdgeInsets.only(bottom: 40), children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              child: Pressable(
                onTap: () => _profile(context),
                child: GlassCard(
                  gradient: kHeroGrad,
                  child: Row(children: [
                    Avatar(s.business.isEmpty ? 'M' : s.business, size: 52),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(s.business.isEmpty ? t('మీ వ్యాపారం పేరు', 'Your business name') : s.business,
                            style: const TextStyle(color: C.text, fontSize: 17, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 2),
                        Text(s.owner.isEmpty ? t('పేరు పెట్టడానికి నొక్కండి', 'Tap to set your name') : s.owner, style: const TextStyle(color: C.sub, fontSize: 13)),
                      ]),
                    ),
                    const Icon(Icons.edit_rounded, color: C.gold, size: 20),
                  ]),
                ),
              ),
            ),
            SectionLabel(t('భాష', 'Language')),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Container(
                height: 50,
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(14), border: Border.all(color: C.line)),
                child: Row(children: [
                  for (final te in [true, false])
                    Expanded(
                      child: GestureDetector(
                        onTap: () => s.setTelugu(te),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(gradient: s.telugu == te ? kGoldGrad : null, borderRadius: BorderRadius.circular(10)),
                          child: Text(te ? 'తెలుగు' : 'English',
                              style: TextStyle(color: s.telugu == te ? const Color(0xFF231703) : C.sub, fontSize: 15, fontWeight: FontWeight.w600)),
                        ),
                      ),
                    ),
                ]),
              ),
            ),
            SectionLabel(t('పుస్తకాలు', 'Books')),
            _Item(Icons.account_balance_wallet_rounded, t('క్యాష్ బుక్', 'Cashbook'), t('రోజువారీ వచ్చింది / పోయింది', 'Daily cash in / out'), () => go(context, const CashbookPage())),
            _Item(Icons.notifications_active_rounded, t('గుర్తు చేయాల్సినవి', 'Reminders'), t('బాకీలు, జీతాలు, నెల చెల్లింపులు', 'Dues, salaries, monthly payments'), () => go(context, const RemindersPage())),
            SectionLabel(t('డేటా భద్రత', 'Data safety')),
            _Item(Icons.cloud_upload_rounded, t('Backup తీసుకోండి', 'Take a backup'), t('ఫైల్‌ని WhatsApp / Drive కి పంపుకోండి', 'Send the file to WhatsApp / Drive'), () => _backup(context)),
            _Item(Icons.settings_backup_restore_rounded, t('Backup నుంచి తెచ్చుకోండి', 'Restore from backup'), t('కొత్త ఫోన్‌లో పాత డేటా', 'Old data on a new phone'), () => _restore(context)),
            const SizedBox(height: 26),
            Center(child: Text('Mana Khata  •  ${t('మీ డేటా మీ ఫోన్‌లోనే', 'Your data stays on your phone')}', style: const TextStyle(color: C.dim, fontSize: 12))),
          ]),
        );
      },
    );
  }

  static Future<void> _profile(BuildContext context) async {
    final b = TextEditingController(text: Store.I.business);
    final o = TextEditingController(text: Store.I.owner);
    await sheet(context, (c) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(t('మీ వివరాలు', 'Your details'), style: const TextStyle(color: C.text, fontSize: 20, fontWeight: FontWeight.w700)),
        const SizedBox(height: 18),
        Field(b, t('వ్యాపారం / షాప్ పేరు', 'Business / shop name'), icon: Icons.storefront_rounded, autofocus: true),
        const SizedBox(height: 12),
        Field(o, t('మీ పేరు', 'Your name'), icon: Icons.person_rounded),
        const SizedBox(height: 20),
        BigButton(
          label: t('సేవ్', 'Save'),
          icon: Icons.check_rounded,
          onTap: () {
            Store.I.business = b.text.trim();
            Store.I.owner = o.text.trim();
            Store.I.save();
            Navigator.pop(c);
          },
        ),
      ]);
    });
  }

  static Future<void> _backup(BuildContext context) async {
    try {
      final dir = await getTemporaryDirectory();
      final d = DateTime.now();
      final f = File('${dir.path}/ManaKhata_backup_${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}.json');
      await f.writeAsString(Store.I.backup());
      await Share.shareXFiles([XFile(f.path)], text: t('మన ఖాతా backup', 'Mana Khata backup'));
    } catch (_) {
      if (context.mounted) toast(context, t('Backup తీయలేకపోయాం', 'Could not create backup'));
    }
  }

  static Future<void> _restore(BuildContext context) async {
    final ok0 = await confirm(context, t('Backup నుంచి తెచ్చుకోవాలా?', 'Restore from backup?'),
        t('ఇప్పుడు ఫోన్‌లో ఉన్న డేటా స్థానంలో backup ఫైల్‌లోని డేటా వస్తుంది.', 'The data in the backup file will replace what is on this phone now.'),
        yes: t('ఫైల్ ఎంచుకోండి', 'Choose file'));
    if (!ok0) return;
    try {
      final x = await openFile();
      if (x == null) return;
      final ok = Store.I.restore(await x.readAsString());
      if (context.mounted) toast(context, ok ? t('డేటా తిరిగి వచ్చింది ✓', 'Data restored ✓') : t('ఇది మన ఖాతా backup ఫైల్ కాదు', 'This is not a Mana Khata backup'));
    } catch (_) {
      if (context.mounted) toast(context, t('ఫైల్ చదవలేకపోయాం', 'Could not read the file'));
    }
  }
}

class _Item extends StatelessWidget {
  final IconData icon;
  final String title, sub;
  final VoidCallback onTap;
  const _Item(this.icon, this.title, this.sub, this.onTap);
  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        padding: const EdgeInsets.fromLTRB(14, 13, 12, 13),
        decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(16)),
        child: Row(children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: C.gold.withOpacity(.12), borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, color: C.gold, size: 21),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(color: C.text, fontSize: 15, fontWeight: FontWeight.w600)),
              Text(sub, style: const TextStyle(color: C.dim, fontSize: 12)),
            ]),
          ),
          const Icon(Icons.chevron_right_rounded, color: C.sub),
        ]),
      ),
    );
  }
}

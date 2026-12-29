import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'avatar.dart';
import 'clips.dart';
import 'data.dart';
import 'sheets.dart';
import 'ui.dart';
import 'voicecall.dart';

const _teDays = ['సోమవారం', 'మంగళవారం', 'బుధవారం', 'గురువారం', 'శుక్రవారం', 'శనివారం', 'ఆదివారం'];

const _teMonths = ['జనవరి', 'ఫిబ్రవరి', 'మార్చి', 'ఏప్రిల్', 'మే', 'జూన్', 'జూలై', 'ఆగస్టు', 'సెప్టెంబర్', 'అక్టోబర్', 'నవంబర్', 'డిసెంబర్'];

/// 3 జనవరి
String _teDay(String s) {
  final d = parseYmd(s);
  return '${d.day} ${_teMonths[d.month - 1]}';
}

class _Line {
  final IconData ic;
  final Color c;
  final List<InlineSpan> show;
  final String say;
  final List<P> parts; // empty: only shown, not read aloud
  final String phone, head; // a call button at the end; [head]: a heading over the names
  _Line(this.ic, this.c, this.show, this.say, this.parts, {this.phone = '', this.head = ''});
}

String _rs(double v) => '${v.round()} రూపాయలు';

/// Bills with a balance, the promised days first.
List<Bill> dueBills() => st.bills.where((b) => !b.estimate && b.t.bal > 0).toList()
  ..sort((a, b) => (a.promise.isEmpty ? '9999' : a.promise).compareTo(b.promise.isEmpty ? '9999' : b.promise));

bool get voiceIsEnglish => voiceLang == 'en';

List<_Line> _lines() {
  final t = todayStr();
  final work = st.bills.where((b) => b.dDate == t && !b.done && !b.estimate).toList();
  final lateW = st.bills.where((b) => !b.done && !b.estimate && b.dDate.isNotEmpty && b.dDate.compareTo(t) < 0).toList();
  final pay = st.bills.where((b) => b.t.bal > 0 && b.promise == t).toList();
  const bold = TextStyle(fontWeight: FontWeight.w700);
  String nm(Bill b) => b.cName.trim().isEmpty ? 'కస్టమర్' : b.cName.trim();
  final l = <_Line>[];
  if (work.isEmpty) {
    l.add(_Line(Icons.local_shipping_outlined, const Color(0xFFA16207), [const TextSpan(text: 'ఈరోజు డెలివరీలు ఏమీ లేవు')],
        'ఈరోజు డెలివరీలు ఏమీ లేవు.', [const P('ఈరోజు డెలివరీలు ఏమీ లేవు.', 'no_delivery', 'No deliveries today.')]));
  } else {
    l.add(_Line(Icons.local_shipping_outlined, const Color(0xFFA16207), [
      const TextSpan(text: 'ఈరోజు మీరు '),
      TextSpan(text: '${work.length} డెలివరీలు', style: bold),
      const TextSpan(text: ' ఇవ్వాలి'),
    ], 'ఈరోజు మీరు ${work.length} డెలివరీలు ఇవ్వాలి.', [P('ఈరోజు మీరు ${work.length} డెలివరీలు ఇవ్వాలి.', 'deliveries', 'You have ${work.length} deliveries today.')]));
    for (final b in work) {
      final bal = b.t.bal;
      l.add(_Line(Icons.flag_outlined, C.v, [
        TextSpan(text: nm(b), style: bold),
        const TextSpan(text: ' గారికి బోర్డు ఇవ్వాలి'),
        if (bal > 0) ...[
          const TextSpan(text: '\n'),
          TextSpan(text: inr0(bal), style: bold.copyWith(color: const Color(0xFFB91C1C))),
          const TextSpan(text: ' రావాలి'),
        ],
      ], '${nm(b)} గారికి బోర్డు ఇవ్వాలి.', [
        P(nm(b)),
        const P('గారికి బోర్డు ఇవ్వాలి.', 'give_board', 'board to be delivered.'),
        if (bal > 0) P('${_rs(bal)} రావాలి.', null, '${bal.round()} rupees to collect.'),
      ], phone: b.cPhone));
    }
  }
  if (lateW.isNotEmpty) {
    l.add(_Line(Icons.schedule_rounded, C.red, [
      TextSpan(text: '${lateW.length} ఆర్డర్లు', style: bold),
      const TextSpan(text: ' ఆలస్యం అయ్యాయి'),
    ], '${lateW.length} ఆర్డర్లు ఆలస్యం అయ్యాయి.', [P('${lateW.length} ఆర్డర్లు ఆలస్యం అయ్యాయి.', 'late', '${lateW.length} orders are late.')]));
    for (final b in lateW.take(40)) {
      l.add(_Line(Icons.flag_outlined, C.red, [TextSpan(text: nm(b), style: bold), TextSpan(text: '\nతేదీ : ${_teDay(b.dDate)}')], '', const [], phone: b.cPhone));
    }
  }
  if (pay.isEmpty) {
    l.add(_Line(Icons.currency_rupee_rounded, C.ok, [const TextSpan(text: 'ఈరోజు డబ్బులు ఇస్తామన్న వాళ్ళు ఎవరూ లేరు')],
        'ఈరోజు డబ్బులు ఇస్తామన్న వాళ్ళు ఎవరూ లేరు.', [const P('ఈరోజు డబ్బులు ఇస్తామన్న వాళ్ళు ఎవరూ లేరు.', 'no_pay', 'Nobody promised to pay today.')]));
  } else {
    for (final b in pay) {
      l.add(_Line(Icons.currency_rupee_rounded, C.ok, [
        TextSpan(text: nm(b), style: bold),
        const TextSpan(text: ' గారు ఈరోజు '),
        TextSpan(text: inr0(b.t.bal), style: bold),
        const TextSpan(text: ' ఇస్తామన్నారు'),
      ], '${nm(b)} గారు ఈరోజు ${_rs(b.t.bal)} ఇస్తామన్నారు.', [
        P(nm(b)),
        P('గారు ఈరోజు ${_rs(b.t.bal)} ఇస్తామన్నారు.', null, 'promised to pay ${b.t.bal.round()} rupees today.'),
      ], phone: b.cPhone));
    }
  }
  // everybody else who still has to pay: the name, the amount and the day that was said
  final due = dueBills().where((b) => b.promise != t).toList();
  if (due.isNotEmpty) {
    final sum = due.fold(0.0, (s, b) => s + b.t.bal);
    l.add(_Line(Icons.account_balance_wallet_outlined, const Color(0xFFB91C1C), [
      const TextSpan(text: 'డబ్బులు రావాల్సిన బిల్లులు '),
      TextSpan(text: '${due.length}', style: bold),
      TextSpan(text: ' · ${inr0(sum)}', style: bold.copyWith(color: const Color(0xFFB91C1C))),
    ], '', [P('${due.length} బిల్లుల డబ్బులు రావాలి.', null, '${due.length} bills have a balance.')]));
    for (final b in due.take(60)) {
      l.add(_Line(Icons.person_outline_rounded, const Color(0xFFB91C1C), [
        TextSpan(text: nm(b), style: bold),
        // the amount and the day stand under the name, not beside it
        const TextSpan(text: '\nరావాల్సింది : '),
        TextSpan(text: inrC(b.t.bal), style: bold.copyWith(color: const Color(0xFFB91C1C))),
        if (b.promise.isNotEmpty) TextSpan(text: '\nతేదీ : ${_teDay(b.promise)}'),
      ], '', const [], phone: b.cPhone));
    }
  }
  return l;
}

Future<void> welcomePopup(BuildContext context, {bool speak = true}) => showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'welcome',
      barrierColor: const Color(0x8C0A142D),
      transitionDuration: const Duration(milliseconds: 320),
      pageBuilder: (_, __, ___) => _Welcome(speak),
      transitionBuilder: (_, a, __, child) => FadeTransition(
        opacity: a,
        child: ScaleTransition(scale: Tween(begin: .92, end: 1.0).animate(CurvedAnimation(parent: a, curve: Curves.easeOutBack)), child: child),
      ),
    );

class _Welcome extends StatefulWidget {
  final bool speak;
  const _Welcome(this.speak);
  @override
  State<_Welcome> createState() => _WelcomeState();
}

class _WelcomeState extends State<_Welcome> with SingleTickerProviderStateMixin {
  final tts = FlutterTts();
  late final List<_Line> lines = _lines();
  late final AnimationController wave = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat();
  int cur = -1; // -1 = greeting
  bool talking = false, alive = true;

  @override
  void initState() {
    super.initState();
    widget.speak ? _run() : cur = lines.length;
  }

  Future<void> _setup() => setupTts(tts);

  Future<void> _run() async {
    await _setup();
    if (!alive) return;
    setState(() {
      talking = true;
      cur = -1;
    });
    try {
      await playParts([const P('హాయ్ మణిరాజ్, వెల్కమ్.', 'hi', 'Hi Maniraj, welcome.')], tts, alive: () => alive);
      for (var i = 0; i < lines.length && alive; i++) {
        if (lines[i].parts.isEmpty) continue;
        setState(() => cur = i);
        await playParts(lines[i].parts, tts, alive: () => alive);
      }
    } catch (_) {}
    if (alive) {
      setState(() {
        talking = false;
        cur = lines.length;
      });
    }
  }

  Future<void> _replay() async {
    await tts.stop();
    await stopClips();
    _run();
  }

  @override
  void dispose() {
    alive = false;
    tts.stop();
    stopClips();
    wave.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final n = DateTime.now();
    return Center(
      child: Material(
        color: Colors.transparent,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 18),
          constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * .82, maxWidth: 480),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(26),
            boxShadow: const [BoxShadow(color: Color(0x40081A52), blurRadius: 30, offset: Offset(0, 14))],
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            // header
            Container(
              padding: const EdgeInsets.fromLTRB(18, 20, 14, 20),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF0F2A78), Color(0xFF081A52)]),
              ),
              child: Row(children: [
                const OwnerAvatar(size: 60),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('Hi Maniraj',
                        style: TextStyle(fontSize: 22, height: 1.2, fontWeight: FontWeight.w700, letterSpacing: -.4, color: Colors.white)),
                    const Text('Welcome',
                        style: TextStyle(fontSize: 16, height: 1.3, fontWeight: FontWeight.w500, color: Color(0xFFFFD98A))),
                    const SizedBox(height: 5),
                    const Text('FLEX & OFFSET',
                        style: TextStyle(
                            fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFFDCE6FF), letterSpacing: 3)),
                    const SizedBox(height: 4),
                    Text('${_teDays[n.weekday - 1]}, ${n.day} ${_teMonths[n.month - 1]} ${n.year}',
                        style: const TextStyle(fontSize: 13, color: Color(0xFFC9D4F2))),
                  ]),
                ),
                GestureDetector(
                  onTap: talking ? null : _replay,
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(color: Colors.white.withValues(alpha: .14), shape: BoxShape.circle),
                    child: talking
                        ? AnimatedBuilder(
                            animation: wave,
                            builder: (_, __) => Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                              for (var i = 0; i < 4; i++)
                                Container(
                                  width: 3,
                                  margin: const EdgeInsets.symmetric(horizontal: 1.5),
                                  height: 6 + 14 * (.5 + .5 * sin(wave.value * 2 * pi + i * 1.3)).abs(),
                                  decoration:
                                      BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(2)),
                                ),
                            ]),
                          )
                        : const Icon(Icons.replay_rounded, color: Colors.white, size: 22),
                  ),
                ),
              ]),
            ),
            // today summary
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
              child: Row(children: [
                const Text('ఈరోజు', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Color(0xFF111827))),
                const SizedBox(width: 8),
                Expanded(child: Container(height: 1, color: const Color(0xFFE6EBF3))),
              ]),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(12, 6, 12, 4),
                child: Column(children: [
                  for (var i = 0; i < lines.length; i++) _row(i),
                ]),
              ),
            ),
            if (dueBills().any((b) => b.cPhone.trim().isNotEmpty))
              Listener(
                onPointerDown: (_) {
                  alive = false; // the reminder is quiet while a name is asked
                  tts.stop();
                  stopClips();
                },
                child: Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 0), child: CallBox(dueBills(), te: true)),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
              child: SizedBox(
                width: double.infinity,
                height: 52,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    gradient: const LinearGradient(colors: [Color(0xFF1D4ED8), Color(0xFF0B2A6B)]),
                    boxShadow: const [BoxShadow(color: Color(0x330B2A6B), blurRadius: 12, offset: Offset(0, 5))],
                  ),
                  child: TextButton(
                    style: TextButton.styleFrom(
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                    onPressed: () => Navigator.pop(context),
                    child: const Text('సరే, హోమ్ పేజీకి', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                  ),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _row(int i) {
    final l = lines[i];
    final now = i == cur;
    final done = i < cur;
    final on = now || done || l.parts.isEmpty;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(10, 10, 12, 10),
      decoration: BoxDecoration(
        color: now ? l.c.withValues(alpha: .08) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: now ? l.c.withValues(alpha: .45) : const Color(0xFFE6EBF3)),
      ),
      child: Row(crossAxisAlignment: l.phone.trim().isEmpty ? CrossAxisAlignment.center : CrossAxisAlignment.start, children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: on ? l.c.withValues(alpha: .12) : const Color(0xFFF1F4F8),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(l.ic, size: 20, color: on ? l.c : const Color(0xFF94A3B8)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text.rich(TextSpan(children: l.show),
              style: TextStyle(
                  fontSize: 15,
                  height: 1.35,
                  color: on ? const Color(0xFF111827) : const Color(0xFF94A3B8),
                  fontWeight: now ? FontWeight.w600 : FontWeight.w500)),
            // and the call under them, with the number
            if (l.phone.trim().isNotEmpty)
              InkWell(
                borderRadius: BorderRadius.circular(99),
                onTap: () => openUrl('tel:${l.phone.trim()}'),
                child: Padding(
                  padding: const EdgeInsets.only(top: 7, right: 10),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Container(
                      width: 30,
                      height: 30,
                      decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF16A34A)),
                      child: const Icon(Icons.call_outlined, size: 16, color: Colors.white),
                    ),
                    const SizedBox(width: 9),
                    Text(l.phone.trim(), style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: C.ink)),
                  ]),
                ),
              ),
          ]),
        ),
        if (now) Icon(Icons.volume_up_rounded, size: 18, color: l.c),
        if (l.phone.trim().isEmpty && done)
          const Icon(Icons.check_rounded, size: 18, color: Color(0xFF15803D)),
      ]),
    );
  }
}

Future<void> setupTts(FlutterTts tts) async {
    try {
      try {
        final engines = await tts.getEngines;
        if (engines is List && engines.contains('com.google.android.tts')) {
          await tts.setEngine('com.google.android.tts');
        }
      } catch (_) {}
      await tts.awaitSpeakCompletion(true);
      try {
        final sp = await SharedPreferences.getInstance();
        // 29 Dec 2026: he wants Telugu; an older choice of English is set back once
        if (sp.getBool('voice_te') != true) {
          await sp.setBool('voice_te', true);
          await sp.setString('voice_lang', 'te');
          await sp.remove('tts_voice_te-IN');
        }
        voiceLang = sp.getString('voice_lang') ?? 'te';
      } catch (_) {}
      var lang = voiceLang == 'en' ? 'en-IN' : 'te-IN';
      final ok = await tts.isLanguageAvailable(lang);
      if (ok != true) lang = 'en-IN';
      await tts.setLanguage(lang);
      try {
        final vs = await tts.getVoices;
        if (vs is List) {
          final mine = vs
              .whereType<Map>()
              .where((v) => '${v['locale']}'.toLowerCase().replaceAll('_', '-') == lang.toLowerCase())
              .toList();
          int score(Map v) {
            final n = '${v['name']}'.toLowerCase();
            final g = '${v['gender'] ?? ''}'.toLowerCase();
            var sc = 0;
            if (g.contains('female') || n.contains('female')) sc += 100;
            if (g == 'male' || n.contains('-male') || n.endsWith('male') && !n.contains('female')) sc -= 100;
            if ('${v['network_required']}' == '1' || '${v['network_required']}' == 'true') sc += 15; // Google's online voices sound more like a person
            final q = int.tryParse('${v['quality'] ?? ''}') ?? 0;
            sc += q ~/ 50;
            return sc;
          }
          mine.sort((a, b) => score(b).compareTo(score(a)));
          if (mine.isNotEmpty) {
            await tts.setVoice({'name': '${mine.first['name']}', 'locale': '${mine.first['locale']}'});
          }
        }
      } catch (_) {}
      try {
        final sp = await SharedPreferences.getInstance();
        final sv = sp.getString('tts_voice_$lang');
        if (sv != null && sv.contains('|')) {
          final p = sv.split('|');
          await tts.setVoice({'name': p[0], 'locale': p[1]});
        }
      } catch (_) {}
      await tts.setSpeechRate(.48);
      await tts.setPitch(1.04);
      await tts.setVolume(1);
    } catch (_) {}
  }


final _voice = FlutterTts();
bool _voiceReady = false;

/// Speak a Telugu sentence (used for delivery-time reminders).
Future<void> speakParts(List<P> parts) async {
  if (!_voiceReady) {
    await setupTts(_voice);
    _voiceReady = true;
  }
  await playParts(parts, _voice);
}

Future<void> speakTe(String text) async {
  if (!_voiceReady) {
    await setupTts(_voice);
    _voiceReady = true;
  }
  try {
    await _voice.speak(text);
  } catch (_) {}
}


/// Telugu (and Indian English) voices on this phone.
Future<List<Map<String, String>>> phoneVoices() async {
  final t = FlutterTts();
  try {
    final engines = await t.getEngines;
    if (engines is List && engines.contains('com.google.android.tts')) await t.setEngine('com.google.android.tts');
  } catch (_) {}
  final out = <Map<String, String>>[];
  try {
    final vs = await t.getVoices;
    if (vs is List) {
      for (final v in vs.whereType<Map>()) {
        final loc = '${v['locale']}'.toLowerCase().replaceAll('_', '-');
        if (loc == 'te-in' || loc == 'en-in') out.add({'name': '${v['name']}', 'locale': '${v['locale']}'});
      }
    }
  } catch (_) {}
  out.sort((a, b) => (a['locale']!.toLowerCase().startsWith('te') ? 0 : 1)
      .compareTo(b['locale']!.toLowerCase().startsWith('te') ? 0 : 1));
  return out;
}

Future<void> testVoice(Map<String, String> v) async {
  await _voice.stop();
  if (!_voiceReady) {
    await setupTts(_voice);
    _voiceReady = true;
  }
  await _voice.setVoice({'name': v['name']!, 'locale': v['locale']!});
  final te = v['locale']!.toLowerCase().startsWith('te');
  await _voice.speak(te ? 'హాయ్ మణిరాజ్, ఈరోజు మీరు రెండు డెలివరీలు ఇవ్వాలి.' : 'Hi Maniraj, today you have two deliveries.');
}

Future<void> saveVoice(Map<String, String> v) async {
  final sp = await SharedPreferences.getInstance();
  await sp.setString('tts_voice', '${v['name']}|${v['locale']}');
}

Future<String?> savedVoice() async => (await SharedPreferences.getInstance()).getString('tts_voice')?.split('|').first;

Future<void> voiceSheet(BuildContext context) async {
  final sp = await SharedPreferences.getInstance();
  var sel = sp.getString('voice_lang') ?? 'te';
  if (!context.mounted) return;
  await showModalBottomSheet(
    context: context,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (c) => StatefulBuilder(
      builder: (c, set) {
        Widget opt(String k, String title, String sample) => Container(
              margin: const EdgeInsets.fromLTRB(16, 6, 16, 6),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: sel == k ? C.v : const Color(0xFFD5DCE6), width: sel == k ? 1.6 : 1),
              ),
              child: ListTile(
                onTap: () async {
                  await sp.setString('voice_lang', k);
                  voiceLang = k;
                  _voiceReady = false;
                  set(() => sel = k);
                  speakTe(sample);
                },
                leading: Icon(sel == k ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                    color: sel == k ? C.v : C.mute),
                title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
                trailing: IconButton(
                  icon: const Icon(Icons.play_circle_outline_rounded, color: C.v, size: 30),
                  onPressed: () async {
                    await sp.setString('voice_lang', k);
                    voiceLang = k;
                    _voiceReady = false;
                    set(() => sel = k);
                    speakTe(sample);
                  },
                ),
              ),
            );
        return SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(18, 18, 18, 6),
              child: Text('Voice language', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Color(0xFF111827))),
            ),
            opt('te', 'Telugu', 'హాయ్ మణిరాజ్, ఈరోజు మీరు రెండు డెలివరీలు ఇవ్వాలి.'),
            opt('en', 'English', 'Hi Maniraj, you have two deliveries today.'),
            const SizedBox(height: 12),
          ]),
        );
      },
    ),
  );
}

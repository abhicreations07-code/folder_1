import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'data.dart';
import 'ui.dart';
import 'welcome.dart';

/// "Who should I call?": the app asks, a name is said, and the phone's dial page opens with that number.

/// How a name sounds, so that "Raavi", "Ravi" and "ravee" are the same.
String soundOf(String s) {
  var x = s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9\u0C00-\u0C7F ]'), ' ');
  for (final (a, b) in const [
    ('ksh', 'ks'), ('sh', 's'), ('th', 't'), ('dh', 'd'), ('bh', 'b'), ('ph', 'f'), ('kh', 'k'), ('gh', 'g'), ('ch', 'c'), ('jh', 'j'), //
    ('oo', 'u'), ('ee', 'i'), ('ea', 'i'), ('aa', 'a'), ('ou', 'o'), ('au', 'o'), ('w', 'v'), ('z', 'j'), ('q', 'k'), ('x', 'ks')
  ]) {
    x = x.replaceAll(a, b);
  }
  x = x.replaceAllMapped(RegExp(r'(.)\1+'), (m) => m[1]!);
  return x.trim();
}

double _near(String a, String b) {
  if (a.isEmpty || b.isEmpty) return 0;
  var row = List.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    final next = [i];
    for (var j = 1; j <= b.length; j++) {
      next.add(min(min(next[j - 1], row[j]) + 1, row[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1)));
    }
    row = next;
  }
  return 1 - row.last / max(a.length, b.length);
}

const _fill = {'cal', 'kal', 'call', 'ceyi', 'ceyandi', 'ceyali', 'ki', 'ku', 'garu', 'gari', 'gariki', 'to', 'please', 'fon', 'dial', 'the', 'one', 'cey'};

/// How well what was said fits a name: 1 is the same.
double fits(String said, String name) {
  final n = soundOf(name).split(' ').where((w) => w.length > 1).toList();
  final w = soundOf(said).split(' ').where((w) => w.length > 1 && !_fill.contains(w)).toList();
  if (n.isEmpty || w.isEmpty) return 0;
  var sum = 0.0;
  for (final x in w) {
    var best = 0.0;
    // "raviki" is Ravi with the Telugu ending
    for (final y in [x, if (x.length > 4 && (x.endsWith('ki') || x.endsWith('ku'))) x.substring(0, x.length - 2)]) {
      for (final z in n) {
        best = max(best, _near(y, z));
      }
      best = max(best, _near(y, n.join()));
    }
    sum += best;
  }
  return sum / w.length;
}

/// The customers a said name can mean, the best first; one line for each customer.
List<Bill> whoIs(List<String> said, List<Bill> from) {
  final seen = <String>{}, all = <(Bill, double)>[];
  for (final b in from) {
    if (b.cPhone.trim().isEmpty || b.cName.trim().isEmpty || !seen.add(b.custKey)) continue;
    final s = said.fold(0.0, (m, x) => max(m, fits(x, b.cName)));
    if (s >= .7) all.add((b, s));
  }
  all.sort((a, b) => b.$2.compareTo(a.$2));
  return [for (final (b, s) in all) if (all.first.$2 - s < .12) b];
}

const _ch = MethodChannel('maniraj/files');

/// Rings the number at once; without the phone's permission yet, the dialer opens with it.
Future<void> callNow(String n) async {
  n = n.trim();
  try {
    if (await _ch.invokeMethod<bool>('call', {'n': n}) == true) return;
  } catch (_) {}
  await openUrl('tel:$n');
}

Future<void> askWhoToCall(BuildContext context, List<Bill> from) async {
  final l = from.where((b) => b.cPhone.trim().isNotEmpty).toList();
  if (l.isEmpty) return toast(context, 'No mobile numbers in these bills');
  try {
    await speakTe(voiceIsEnglish ? 'Who should I call? Say the name.' : 'ఎవరికి కాల్ చేయాలో పేరు చెప్పండి. నేను కాల్ చేస్తాను.')
        .timeout(const Duration(seconds: 9), onTimeout: () {});
  } catch (_) {}
  if (!context.mounted) return;
  List<String> said;
  try {
    final te = l.where((b) => RegExp(r'[\u0C00-\u0C7F]').hasMatch(b.cName)).length > l.length / 2;
    final r = await _ch.invokeMethod<List<dynamic>>('listen', {'lang': te ? 'te-IN' : 'en-IN', 'prompt': 'Who should I call?'});
    if (r == null) return; // closed without a word
    said = [for (final x in r) '$x'];
  } catch (_) {
    if (context.mounted) _choose(context, 'Choose the name', l);
    return;
  }
  if (!context.mounted) return;
  final hit = whoIs(said, l);
  if (hit.length == 1) return callNow(hit.first.cPhone);
  _choose(context, hit.isEmpty ? '"${said.firstOrNull ?? ''}" is not in the list' : 'Which one?', hit.isEmpty ? l : hit);
}

void _choose(BuildContext context, String title, List<Bill> l) {
  final seen = <String>{};
  sheet<void>(context, title: title, children: [
    for (final b in l)
      if (seen.add(b.custKey))
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const CircleAvatar(backgroundColor: Color(0xFFECF8F0), child: Icon(Icons.call_rounded, color: Color(0xFF16A34A))),
          title: Text(b.cName, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: C.ink)),
          subtitle: Text(b.cPhone, style: const TextStyle(fontSize: 14, color: C.ink)),
          trailing: b.t.bal > 0
              ? Text(inr0(b.t.bal), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Color(0xFFB91C1C)))
              : null,
          onTap: () {
            Navigator.pop(context);
            callNow(b.cPhone);
          },
        ),
  ]);
}

/// The box that asks. On the due bills and in the morning reminder.
class CallBox extends StatelessWidget {
  final List<Bill> from;
  final bool te; // in Telugu, as everything in the reminder
  const CallBox(this.from, {super.key, this.te = false});
  @override
  Widget build(BuildContext context) => Container(
        height: 50, // as high as the blue button of the reminder
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          color: const Color(0xFF11824A), // one plain green
          boxShadow: const [BoxShadow(color: Color(0x33075E31), blurRadius: 12, offset: Offset(0, 5))],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => askWhoToCall(context, from),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 11, 0),
              child: Row(children: [
                const Icon(Icons.mic_rounded, size: 26, color: Colors.white),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(te ? 'ఎవరికి కాల్ చేయాలి?' : 'Who should I call?',
                        style: const TextStyle(fontSize: 15.5, height: 1.25, fontWeight: FontWeight.w600, color: Colors.white)),
                    Text(te ? 'పేరు చెప్పండి' : 'Say the name', style: const TextStyle(fontSize: 12, height: 1.25, color: Colors.white)),
                  ]),
                ),
                // the round call button
                Container(
                  width: 34,
                  height: 34,
                  decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white),
                  child: const Icon(Icons.call_rounded, size: 19, color: Color(0xFF11824A)),
                ),
              ]),
            ),
          ),
        ),
      );
}

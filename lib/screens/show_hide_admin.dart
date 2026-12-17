import 'package:flutter/material.dart';

import '../cloud.dart';
import '../data.dart';
import '../ui.dart';

/// Admin: ఏ box / భాగం app లో కనిపించాలో — switch off చేస్తే అందరికీ కనిపించదు, on చేస్తే మళ్ళీ వస్తుంది
class ShowHideAdmin extends StatelessWidget {
  const ShowHideAdmin({super.key});

  static List<(String, String)> _home() => [
        ('hub0', 'Audio'),
        for (var c = 1; c <= 5; c++) ('hub$c', 'Class $c'),
        ('mm', 'మంచి మాటలు'),
        ('gk', 'GK'),
        ('spk', 'Spoken English'),
        ('tb', 'Tables'),
      ];

  static List<(String, String)> _cls(int c) => [
        ('c$c|bn', 'Banners'),
        if (c == 1) ('c$c|rd', 'Readiness'),
        ('c$c|sub', 'Subjects'),
        if (c >= 3) ('c$c|wb', 'Work Books'),
        ('c$c|ss', 'Songs & Stories'),
        ('c$c|lib', 'Library'),
      ];

  Future<void> _set(BuildContext context, String key, bool show) async {
    if (!Cloud.ready || !Cloud.admin) {
      toast(context, 'Admin login, internet అవసరం', ok: false);
      return;
    }
    final before = Set<String>.from(Store.I.hidden);
    // వెంటనే screen మీద మారుతుంది; server లో save కాకపోతే వెనక్కి
    final next = Set<String>.from(before);
    show ? next.remove(key) : next.add(key);
    Store.I.applyHidden({for (final k in next) k: true});
    try {
      await Cloud.setHidden(key, !show);
    } catch (_) {
      Store.I.applyHidden({for (final k in before) k: true});
      if (context.mounted) toast(context, 'Save కాలేదు — internet చూడండి', ok: false);
    }
  }

  Widget _group(BuildContext context, String title, List<(String, String)> items) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(14, 12, 6, 6),
      decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(14)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: TextStyle(color: C.text, fontSize: 15, fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        for (final (k, name) in items)
          Row(children: [
            Expanded(child: Text(name, style: TextStyle(color: Store.I.shown(k) ? C.text : C.sub, fontSize: 14))),
            Text(Store.I.shown(k) ? 'ON' : 'OFF', style: TextStyle(color: Store.I.shown(k) ? const Color(0xFF22C55E) : C.sub, fontSize: 11, fontWeight: FontWeight.w700)),
            Switch(value: Store.I.shown(k), activeColor: Colors.white, activeTrackColor: const Color(0xFF22C55E), onChanged: (v) => _set(context, k, v)),
          ]),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const PageHead('Show / Hide'),
      body: ListenableBuilder(
        listenable: Store.I,
        builder: (context, _) => ListView(padding: const EdgeInsets.fromLTRB(14, 6, 14, 30), children: [
          Text('OFF చేస్తే ఆ box / భాగం app లో ఎవరికీ కనిపించదు. ON చేస్తే మళ్ళీ వస్తుంది.', style: TextStyle(color: C.sub, fontSize: 12)),
          const SizedBox(height: 12),
          _group(context, 'Home page', _home()),
          for (var c = 1; c <= 5; c++) _group(context, 'Class $c', _cls(c)),
        ]),
      ),
    );
  }
}

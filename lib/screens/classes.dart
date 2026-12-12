import 'package:flutter/material.dart';

import '../data.dart';
import '../ui.dart';
import 'lists.dart';

/// అన్ని తరగతులు: ప్రతి తరగతికి 3 విభాగాలు
class ClassesTab extends StatelessWidget {
  const ClassesTab({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const PageHead('Classes', back: false, groove: true),
      body: ListenableBuilder(
        listenable: Store.I,
        builder: (context, _) => PullRefresh(
          child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(top: 4, bottom: 24),
          children: [
            for (var c = 1; c <= 5; c++) _ClassCard(c),
            const _SpecialCard(),
          ],
        ),
        ),
      ),
    );
  }
}

class _ClassCard extends StatelessWidget {
  final int c;
  const _ClassCard(this.c);

  static const _grads = [
    [Color(0xFF34B9B5), Color(0xFF0D4656)],
    [Color(0xFFF2A541), Color(0xFFA9431F)],
    [Color(0xFF6F7CF0), Color(0xFF28277F)],
    [Color(0xFF5CC27F), Color(0xFF1A5F41)],
    [Color(0xFFEE7A8E), Color(0xFF83243F)],
  ];

  @override
  Widget build(BuildContext context) {
    final g = _grads[c - 1];
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 10, 14, 4),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      decoration: BoxDecoration(
        color: C.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: C.soft2),
        boxShadow: [BoxShadow(color: C.light ? const Color(0x1F0F1E3C) : const Color(0x66000000), blurRadius: 18, offset: const Offset(0, 10), spreadRadius: -10)],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: g),
            ),
            alignment: Alignment.center,
            child: Text('$c', style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(kClassNames[c - 1], style: TextStyle(color: C.text, fontSize: 18, fontWeight: FontWeight.w700)),
              Text('${Store.I.countFor(c)} songs', style: TextStyle(color: C.sub, fontSize: 12.5)),
            ]),
          ),
          if (Store.I.cls == c)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(color: const Color(0x33E8A33D), borderRadius: BorderRadius.circular(99)),
              child: const Text('On Home', style: TextStyle(color: C.gold, fontSize: 11.5, fontWeight: FontWeight.w600)),
            ),
        ]),
        const SizedBox(height: 14),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // ప్రతి class కింద పద్యాలు వద్దు — పద్యాలు విడిగా Home లోని 📖 box లో
          for (var i = 0; i < kSecs.length; i++) if (kSecs[i].id != 'pa') ...[
            if (i > 0) const SizedBox(width: 12),
            Expanded(child: SecTile(kSecs[i], count: Store.I.songs(c, kSecs[i].id).length, onTap: () => openSec(context, c, kSecs[i].id))),
          ],
        ]),
      ]),
    );
  }
}

/// Special Songs — Classes లో చివర విడిగా
class _SpecialCard extends StatelessWidget {
  const _SpecialCard();

  @override
  Widget build(BuildContext context) {
    final all = classPicks(0);
    void open() => Navigator.push(context, slideRoute(PicksGridPage(title: 'Special Songs', picks: classPicks(0))));
    return Pressable(
      onTap: open,
      child: Container(
        margin: const EdgeInsets.fromLTRB(14, 10, 14, 4),
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
        decoration: BoxDecoration(
          color: C.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: C.soft2),
          boxShadow: [BoxShadow(color: C.light ? const Color(0x1F0F1E3C) : const Color(0x66000000), blurRadius: 18, offset: const Offset(0, 10), spreadRadius: -10)],
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFF3B23A), Color(0xFF9A4A10)]),
              ),
              child: const Text('★', style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Special Songs', style: TextStyle(color: C.text, fontSize: 18, fontWeight: FontWeight.w700)),
                Text('${all.length} songs', style: TextStyle(color: C.sub, fontSize: 12.5)),
              ]),
            ),
            Icon(Icons.chevron_right_rounded, color: C.sub),
          ]),
          if (all.isNotEmpty) ...[
            const SizedBox(height: 14),
            Row(children: [
              for (var i = 0; i < 4; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: i < all.length
                      ? SongTile(all[i].song, emojiSize: 26, onTap: () => openPlayer(context, 'Special Songs', all, i))
                      : const SizedBox(),
                ),
              ],
            ]),
          ],
        ]),
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../data.dart';
import '../main.dart';
import '../ui.dart';
import 'player.dart';

/// ఒక పాట ప్లే చేయడానికి — ఏ తరగతి, ఏ విభాగం, ఏ పాట
class Pick {
  final int cls;
  final String sec;
  final Song song;
  const Pick(this.cls, this.sec, this.song);
  String get ref => '${libKey(cls, sec)}#${song.id}';
}

List<Pick> picksOf(int cls, String sec) => [for (final s in Store.I.songs(cls, sec)) Pick(cls, sec, s)];

/// ఒక తరగతిలోని అన్ని పాటలు (పాటలు → Rhymes → పద్యాలు)
List<Pick> classPicks(int cls) => [for (final s in kSecs) ...picksOf(cls, s.id)];

void openSec(BuildContext context, int cls, String sec) => Navigator.push(context, slideRoute(SongListPage(cls: cls, sec: sec)));

void openPlayer(BuildContext context, String title, List<Pick> list, int start) =>
    Navigator.push(context, slideRoute(PlayerPage(title: title, list: list, start: start)));

/// ఒక విభాగం లోపల అన్ని పాటలు (700 × 1000 బాక్సులు)
class SongListPage extends StatelessWidget {
  final int cls;
  final String sec;
  const SongListPage({super.key, required this.cls, required this.sec});

  @override
  Widget build(BuildContext context) {
    final s = secOf(sec);
    return Scaffold(
      appBar: PageHead('${clsName(cls)} - ${kSecShort[sec]}'),
      bottomNavigationBar: const BottomBar(),
      body: ListenableBuilder(
        listenable: Store.I,
        builder: (context, _) {
          final list = picksOf(cls, sec);
          if (list.isEmpty) return const EmptyNote('No songs yet.\nAdd songs in Admin.');
          return ListView(
            padding: const EdgeInsets.only(top: 6, bottom: 24),
            children: [
              _PlayAll(onTap: () => openPlayer(context, s.name, list, 0), count: list.length),
              Grid3(children: [
                for (var i = 0; i < list.length; i++)
                  SongTile(list[i].song, liked: Store.I.liked(list[i].ref), onTap: () => openPlayer(context, s.name, list, i)),
              ]),
            ],
          );
        },
      ),
    );
  }
}

class _PlayAll extends StatelessWidget {
  final VoidCallback onTap;
  final int count;
  const _PlayAll({required this.onTap, required this.count});
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
      child: Row(children: [
        Pressable(
          onTap: onTap,
          child: Container(
            height: 40,
            padding: const EdgeInsets.only(left: 14, right: 20),
            decoration: BoxDecoration(color: C.sel, borderRadius: BorderRadius.circular(10)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.play_arrow_rounded, size: 22, color: C.onSel),
              SizedBox(width: 4),
              Text('Play all', style: TextStyle(color: C.onSel, fontSize: 14.5, fontWeight: FontWeight.w700)),
            ]),
          ),
        ),
        const Spacer(),
        Text('$count songs', style: TextStyle(color: C.sub, fontSize: 13)),
      ]),
    );
  }
}

class EmptyNote extends StatelessWidget {
  final String text;
  const EmptyNote(this.text, {super.key});
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(30),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.music_note_rounded, size: 46, color: C.light ? const Color(0xFFC3CADA) : const Color(0xFF3A4566)),
          const SizedBox(height: 12),
          Text(text, textAlign: TextAlign.center, style: TextStyle(color: C.sub, fontSize: 14, height: 1.5)),
        ]),
      ),
    );
  }
}

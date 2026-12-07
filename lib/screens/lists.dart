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
      backgroundColor: C.bg,
      appBar: PageHead('${clsName(cls)} - ${kSecShort[sec]}'),
      bottomNavigationBar: const BottomBar(),
      body: ListenableBuilder(
        listenable: Store.I,
        builder: (context, _) {
          final list = picksOf(cls, sec);
          if (list.isEmpty) return const EmptyNote('No songs yet.\nAdd songs in Admin.');
          return LayoutBuilder(builder: (context, cons) {
            const gap = 8.0;
            final tw = (cons.maxWidth - 28 - gap * 2) / 3;
            final th = tw / kThumbAspect + 44; // బొమ్మ + కింద పేరు
            return GridView.builder(
              physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, mainAxisSpacing: 6, crossAxisSpacing: gap, childAspectRatio: tw / th),
              itemCount: list.length,
              itemBuilder: (_, i) => SongCard(list[i], onTap: () => openPlayer(context, s.name, list, i)),
            );
          });
        },
      ),
    );
  }
}

/// ఏ జాబితా అయినా — వరుసకు 3, కింద పేరు
class PicksGridPage extends StatelessWidget {
  final String title;
  final List<Pick> picks;
  const PicksGridPage({super.key, required this.title, required this.picks});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: C.bg,
      appBar: PageHead(title),
      bottomNavigationBar: const BottomBar(),
      body: picks.isEmpty
          ? const EmptyNote('No songs yet.\nAdd songs in Admin.')
          : LayoutBuilder(builder: (context, cons) {
              const gap = 8.0;
              final tw = (cons.maxWidth - 28 - gap * 2) / 3;
              final th = tw / kThumbAspect + 44;
              return GridView.builder(
                physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, mainAxisSpacing: 6, crossAxisSpacing: gap, childAspectRatio: tw / th),
                itemCount: picks.length,
                itemBuilder: (_, i) => SongCard(picks[i], onTap: () => openPlayer(context, title, picks, i)),
              );
            }),
    );
  }
}

/// బొమ్మ + కింద పేరు (See all పేజీ)
class SongCard extends StatelessWidget {
  final Pick pick;
  final VoidCallback onTap;
  const SongCard(this.pick, {super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final t = pick.song.title;
    final te = t.runes.any((c) => c >= 0x0C00 && c <= 0x0C7F);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SongTile(pick.song, liked: Store.I.liked(pick.ref), inTitle: false, onTap: onTap),
      const SizedBox(height: 5),
      Text(t,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: te ? kRam : null,
            color: C.text,
            fontSize: te ? 13 : 12.5,
            fontWeight: te ? FontWeight.w400 : FontWeight.w600,
            height: 1.25,
          )),
    ]);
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

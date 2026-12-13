import 'package:flutter/material.dart';

import '../data.dart';
import '../main.dart';
import '../ui.dart';
import 'player.dart';
import 'reels.dart';

void openAudioList(BuildContext context, int i) =>
    Navigator.push(context, slideRoute(AudioListPage(section: Catalog.audio[i])));

void openSection(BuildContext context, Section s) =>
    Navigator.push(context, slideRoute(SectionPage(section: s)));

void openSections(BuildContext context, String title, List<Section> list) =>
    Navigator.push(context, slideRoute(SectionsPage(title: title, sections: list)));

/// ఒక విభాగం లోపల 9 బాక్సులు → నొక్కితే Reels లాగా
class SectionPage extends StatelessWidget {
  final Section section;
  const SectionPage({super.key, required this.section});

  @override
  Widget build(BuildContext context) {
    final items = section.items.take(9).toList();
    return Scaffold(
      appBar: PageHead(section.name, blackTop: false),
      bottomNavigationBar: const BottomBar(),
      body: ListenableBuilder(
        listenable: Store.I,
        builder: (context, _) => RefreshIndicator(
          color: C.deepBlue,
          backgroundColor: Colors.white,
          onRefresh: () => Future.delayed(const Duration(milliseconds: 600)),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(top: 6, bottom: 24),
            children: [
              Grid3(children: [
                for (var i = 0; i < items.length; i++)
                  Tile(
                    itemKey: items[i].key,
                    title: items[i].title,
                    color: items[i].color,
                    emoji: items[i].emoji,
                    glyph: items[i].glyph,
                    lock: items[i].lock && !Store.I.premium,
                    play: !items[i].lock,
                    onTap: () => Navigator.push(context, slideRoute(ReelsViewer(title: section.name, items: items, start: i))),
                  ),
              ]),
            ],
          ),
        ),
      ),
    );
  }
}

/// view all — ఒకే పేజీలో అన్ని విభాగాలు
class SectionsPage extends StatelessWidget {
  final String title;
  final List<Section> sections;
  const SectionsPage({super.key, required this.title, required this.sections});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: PageHead(title, blackTop: false),
      bottomNavigationBar: const BottomBar(),
      body: ListView(
        padding: const EdgeInsets.only(top: 4, bottom: 24),
        children: [
          Grid3(children: [
            for (final s in sections)
              Tile(
                itemKey: s.key,
                title: s.name,
                color: s.color,
                emoji: s.emoji,
                lock: s.lock && !Store.I.premium,
                play: !s.lock,
                emojiSize: 46,
                onTap: () => openSection(context, s),
              ),
          ]),
        ],
      ),
    );
  }
}

/// MP3 విభాగం: 9 పాటల బాక్సులు → నొక్కితే Audio Player
class AudioListPage extends StatelessWidget {
  final Section section;
  const AudioListPage({super.key, required this.section});

  @override
  Widget build(BuildContext context) {
    final items = section.items.take(9).toList();
    return Scaffold(
      appBar: PageHead(section.name, blackTop: false),
      bottomNavigationBar: const BottomBar(),
      body: ListenableBuilder(
        listenable: Store.I,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.only(top: 6, bottom: 24),
          children: [
            Grid3(children: [
              for (var i = 0; i < items.length; i++)
                Tile(
                  itemKey: items[i].key,
                  title: items[i].title,
                  color: items[i].color,
                  emoji: items[i].emoji,
                  glyph: items[i].glyph,
                  onTap: () => Navigator.push(context, playerRoute(PlayerPage(section: section, start: i))),
                ),
            ]),
          ],
        ),
      ),
    );
  }
}

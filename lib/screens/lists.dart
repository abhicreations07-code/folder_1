import 'package:flutter/material.dart';

import '../data.dart';
import '../main.dart';
import '../ui.dart';
import 'pdf_view.dart';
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

  /// Library: PDF ఉంటే PDF slides, లేకపోతే video reels
  void _openLib(BuildContext context, List<Item> items, int i) {
    final it = items[i];
    final pdf = Store.I.pdf(it.key);
    if (pdf != null) {
      Navigator.push(context, slideRoute(PdfViewer(title: Store.I.titleOf(it), path: pdf)));
      return;
    }
    final vids = [for (final x in items) if (Store.I.media(x.key) != null) x];
    final at = vids.indexWhere((x) => x.key == it.key);
    if (at >= 0) {
      Navigator.push(context, slideRoute(ReelsViewer(title: section.name, items: vids, start: at)));
    } else {
      toast(context, 'ఇది త్వరలో వస్తుంది');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (Catalog.isLibrary(section)) return _library(context);
    final items = Store.I.itemsOf(section);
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
  Widget _library(BuildContext context) {
    return Scaffold(
      appBar: PageHead(section.name, blackTop: false),
      bottomNavigationBar: const BottomBar(),
      body: ListenableBuilder(
        listenable: Store.I,
        builder: (context, _) {
          final all = Store.I.itemsOf(section);
          final ready = [for (final it in all) if (hasLibContent(it)) it];
          final items = ready.isEmpty ? all : ready; // ఏదీ upload చేయకపోతే అన్నీ చూపించు
          return ListView(
            padding: const EdgeInsets.only(top: 6, bottom: 24),
            children: [
              Grid3(children: [
                for (var i = 0; i < items.length; i++)
                  Builder(builder: (context) {
                    final it = items[i];
                    final isPdf = Store.I.pdf(it.key) != null;
                    final isVid = !isPdf && Store.I.media(it.key) != null;
                    final pg = Store.I.pages(it.key);
                    return Tile(
                      itemKey: it.key,
                      title: Store.I.titleOf(it),
                      color: it.color,
                      emoji: it.emoji,
                      glyph: it.glyph,
                      tag: isPdf ? (pg > 0 ? '$pg pages' : 'PDF') : (isVid ? 'వీడియో' : null),
                      play: isVid,
                      onTap: () => _openLib(context, items, i),
                    );
                  }),
              ]),
            ],
          );
        },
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
    final items = Store.I.itemsOf(section);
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

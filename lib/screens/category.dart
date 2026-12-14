import 'package:flutter/material.dart';

import '../data.dart';
import '../ui.dart';
import 'lists.dart';

class CategoryTab extends StatelessWidget {
  const CategoryTab({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const PageHead('Category', back: false, groove: true),
      body: ListenableBuilder(
        listenable: Store.I,
        builder: (context, _) => RefreshIndicator(
          color: C.deepBlue,
          backgroundColor: Colors.white,
          onRefresh: () => Future.delayed(const Duration(milliseconds: 600)),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(top: 2, bottom: 24),
            children: [
              _head('MP3 పాటలు', top: 10),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(children: [
                  for (var i = 0; i < Catalog.audio.length; i++) ...[
                    if (i > 0) const SizedBox(width: 5),
                    Expanded(child: Mp3Tile(Catalog.audio[i], onTap: () => openAudioList(context, i))),
                  ],
                ]),
              ),
              _sec(context, 'Pre Primary 1', Catalog.pp1, null),
              _sec(context, 'Pre Primary 2', [...Catalog.pp2, ...Catalog.extraVideos], null),
              _sec(context, 'Sing & Dance', Catalog.videos, 'వీడియో'),
              _sec(context, 'Library', Catalog.library, 'PDF'),
            ],
          ),
        ),
      ),
    );
  }

  Widget _head(String t, {double top = 20}) => Padding(
        padding: EdgeInsets.fromLTRB(14, top, 14, 10),
        child: Text(t, style: const TextStyle(color: C.text, fontSize: 17, fontWeight: FontWeight.w700)),
      );

  Widget _sec(BuildContext context, String title, List<Section> list, String? tag) {
    final cols = list.length == 4 ? 4 : 3;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _head(title),
      Grid3(cols: cols, children: [
        for (final s in list)
          Tile(
            itemKey: s.key,
            title: s.name,
            color: s.color,
            emoji: s.emoji,
            tag: tag,
            lock: s.lock && !Store.I.premium,
            play: !s.lock,
            emojiSize: cols == 4 ? 30 : 44,
            onTap: () => openSection(context, s),
          ),
      ]),
    ]);
  }
}

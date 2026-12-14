import 'package:flutter/material.dart';

import '../data.dart';
import '../main.dart';
import '../ui.dart';
import 'player.dart';
import 'reels.dart';

/// Profile → Downloads: యాప్‌లో సేవ్ చేసిన పాటలు, వీడియోలు
class DownloadsPage extends StatefulWidget {
  const DownloadsPage({super.key});
  @override
  State<DownloadsPage> createState() => _DownloadsPageState();
}

class _DownloadsPageState extends State<DownloadsPage> {
  int _tab = 0; // 0 వీడియోలు, 1 పాటలు

  /// key → (విభాగం, స్థానం, పాటా?)
  static final Map<String, (Section, int, bool)> _where = () {
    final m = <String, (Section, int, bool)>{};
    for (final s in Catalog.audio) {
      for (var i = 0; i < s.items.length; i++) m[s.items[i].key] = (s, i, true);
    }
    for (final s in [...Catalog.videos, ...Catalog.extraVideos, ...Catalog.pp1, ...Catalog.pp2, ...Catalog.library]) {
      for (var i = 0; i < s.items.length; i++) m[s.items[i].key] = (s, i, false);
    }
    return m;
  }();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const PageHead('Downloads', blackTop: false),
      bottomNavigationBar: const BottomBar(),
      body: ListenableBuilder(
        listenable: Store.I,
        builder: (context, _) {
          final all = [for (final k in Store.I.downloads) if (Store.I.downloaded(k) && _where[k] != null) k];
          final videos = [for (final k in all) if (!_where[k]!.$3) k];
          final songs = [for (final k in all) if (_where[k]!.$3) k];
          final list = _tab == 0 ? videos : songs;
          return Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 6),
              child: Container(
                height: 44,
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(22), border: Border.all(color: Colors.white10)),
                child: Row(children: [
                  _seg(0, Icons.smart_display_rounded, 'వీడియోలు', videos.length),
                  _seg(1, Icons.music_note_rounded, 'పాటలు', songs.length),
                ]),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 2, 18, 8),
              child: Row(children: const [
                Icon(Icons.offline_pin_rounded, size: 15, color: Color(0xFF3FD48F)),
                SizedBox(width: 6),
                Expanded(child: Text('ఇవి యాప్‌లోనే ఉంటాయి — Internet లేకపోయినా play అవుతాయి', style: TextStyle(color: C.sub, fontSize: 12))),
              ]),
            ),
            Expanded(child: list.isEmpty ? _empty() : _list(list)),
          ]);
        },
      ),
    );
  }

  Widget _seg(int i, IconData ic, String t, int n) {
    final on = _tab == i;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _tab = i),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          decoration: BoxDecoration(color: on ? Colors.white : Colors.transparent, borderRadius: BorderRadius.circular(18)),
          alignment: Alignment.center,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(ic, size: 17, color: on ? C.bg : C.sub),
            const SizedBox(width: 6),
            Text('$t ($n)', style: TextStyle(color: on ? C.bg : C.sub, fontSize: 13.5, fontWeight: FontWeight.w700)),
          ]),
        ),
      ),
    );
  }

  Widget _empty() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(30),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 90,
            height: 90,
            decoration: BoxDecoration(color: C.card, shape: BoxShape.circle, border: Border.all(color: Colors.white10)),
            child: const Icon(Icons.download_rounded, size: 42, color: C.sub),
          ),
          const SizedBox(height: 16),
          Text(_tab == 0 ? 'ఇంకా వీడియోలు download చేయలేదు' : 'ఇంకా పాటలు download చేయలేదు',
              textAlign: TextAlign.center, style: const TextStyle(color: C.text, fontSize: 16, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Text(_tab == 0 ? 'Reels / వీడియోల్లో ⬇️ Download నొక్కండి' : 'MP3 player పైన ⬇️ నొక్కండి',
              textAlign: TextAlign.center, style: const TextStyle(color: C.sub, fontSize: 13)),
        ]),
      ),
    );
  }

  Widget _list(List<String> keys) {
    return ListView(
      padding: const EdgeInsets.only(top: 2, bottom: 24),
      children: [
        Grid3(children: [
          for (var n = 0; n < keys.length; n++) _tile(keys, n),
        ]),
        const Padding(
          padding: EdgeInsets.only(top: 14),
          child: Center(child: Text('తీసేయాలంటే బాక్సుని కాసేపు నొక్కి పట్టండి', style: TextStyle(color: C.dim, fontSize: 11.5))),
        ),
      ],
    );
  }

  Widget _tile(List<String> keys, int n) {
    final (s, i, _) = _where[keys[n]]!;
    final it = s.items[i];
    return GestureDetector(
      onLongPress: () => _askRemove(it),
      child: Tile(
        itemKey: it.key,
        title: it.title,
        color: it.color,
        emoji: it.emoji,
        glyph: it.glyph,
        tag: '✓ Offline',
        onTap: () => _open(keys, n),
      ),
    );
  }

  Future<void> _askRemove(Item it) async {
    final rm = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: C.card,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(height: 10),
          Container(width: 38, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2))),
          ListTile(
            leading: SizedBox(width: 34, height: 48, child: ThumbBox(itemKey: it.key, color: it.color, emoji: it.emoji, glyph: it.glyph, emojiSize: 16, radius: 5)),
            title: Text(it.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.text, fontWeight: FontWeight.w600)),
            subtitle: const Text('Offline లో ఉంది', style: TextStyle(color: Color(0xFF3FD48F), fontSize: 12.5)),
          ),
          ListTile(
            leading: const Icon(Icons.delete_outline_rounded, color: C.red),
            title: const Text('Downloads నుంచి తీసేయండి', style: TextStyle(color: C.text)),
            onTap: () => Navigator.pop(c, true),
          ),
          const SizedBox(height: 6),
        ]),
      ),
    );
    if (rm == true) Store.I.removeDownload(it.key);
  }

  void _open(List<String> keys, int n) {
    final (s, i, audio) = _where[keys[n]]!;
    if (audio) {
      Navigator.push(context, playerRoute(PlayerPage(section: s, start: i)));
    } else {
      final items = [for (final k in keys) _where[k]!.$1.items[_where[k]!.$2]];
      Navigator.push(context, slideRoute(ReelsViewer(title: 'Downloads', items: items, start: n)));
    }
  }
}

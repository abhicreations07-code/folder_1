import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';

import '../audio.dart';
import '../data.dart';
import 'pdf_view.dart';
import '../ui.dart';

/// Admin Panel — చిన్నారి లాగా: పైన విభాగాల chips, చిన్న sizes వరుస, ఒక్కో పాట చిన్న వరుస (▶ విని చూడడం, ▼ తెరిస్తే buttons)
class AdminPage extends StatefulWidget {
  const AdminPage({super.key});
  @override
  State<AdminPage> createState() => _AdminPageState();
}

class _Grp {
  final String label;
  final Section s;
  final Kind kind;
  const _Grp(this.label, this.s, this.kind);
}

class _AdminPageState extends State<AdminPage> {
  int _mode = 0; // 0 Audio, 1 Videos, 2 Banners, 3 Notes
  int _ga = 0, _gv = 0, _gp = 0;
  final Set<String> _open = {};
  final _ap = Audio();
  String? _playing;

  static final List<_Grp> _audioGroups = [
    for (final s in Catalog.audio) _Grp(s.name, s, Kind.audio),
  ];
  static final List<_Grp> _videoGroups = [
    for (final s in Catalog.videos) _Grp('Sing & Dance · ${s.name}', s, Kind.video),
    for (final s in Catalog.extraVideos) _Grp('${s.name} videos', s, Kind.video),
    for (final s in Catalog.pp1) _Grp('PP1 ${s.name}', s, Kind.video),
    for (final s in Catalog.pp2) _Grp('PP2 ${s.name}', s, Kind.video),
  ];
  static final List<_Grp> _pdfGroups = [
    for (final s in Catalog.stories) _Grp('కథలు · ${s.name}', s, Kind.pdf),
    for (final s in Catalog.dict) _Grp('Dictionary · ${s.name}', s, Kind.pdf),
    for (final s in Catalog.spoken) _Grp(s.name, s, Kind.pdf),
  ];

  @override
  void initState() {
    super.initState();
    _ap.onPlayerComplete.listen((_) {
      if (mounted) setState(() => _playing = null);
    });
  }

  @override
  void dispose() {
    _ap.dispose();
    super.dispose();
  }

  Future<void> _preview(Item it) async {
    final f = Store.I.media(it.key);
    if (f == null) return;
    if (_playing == it.key) {
      await _ap.stop();
      setState(() => _playing = null);
      return;
    }
    await _ap.stop();
    setState(() => _playing = it.key);
    try {
      await _ap.playSrc(f);
    } catch (_) {
      if (mounted) setState(() => _playing = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    return Scaffold(
      backgroundColor: C.bg,
      body: ListenableBuilder(
        listenable: Store.I,
        builder: (context, _) => Column(children: [
          SizedBox(height: top),
          // పై వరుస: వెనక్కి + Admin Panel + మోడ్ pills
          SizedBox(
            height: 56,
            child: Row(children: [
              IconButton(icon: const Icon(Icons.arrow_back_rounded, color: Colors.white), onPressed: () => Navigator.maybePop(context)),
              const Expanded(child: Text('Admin Panel', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600, letterSpacing: -.2))),
              for (final (i, t) in [(0, 'Audio'), (1, 'Videos'), (4, 'PDF'), (2, 'Banners'), (3, 'Notes')])
                GestureDetector(
                  onTap: () => setState(() => _mode = i),
                  child: Container(
                    margin: const EdgeInsets.only(right: 6),
                    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                    decoration: BoxDecoration(
                      color: _mode == i ? C.gold.withOpacity(.16) : Colors.transparent,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: _mode == i ? C.gold.withOpacity(.6) : Colors.white12),
                    ),
                    child: Text(t, style: TextStyle(color: _mode == i ? C.gold : C.sub, fontSize: 11.5, fontWeight: FontWeight.w600)),
                  ),
                ),
              const SizedBox(width: 6),
            ]),
          ),
          Expanded(child: (_mode <= 1 || _mode == 4) ? _songs(_mode) : (_mode == 2 ? _banners() : const _Notes())),
        ]),
      ),
    );
  }

  // ───────── పాటలు / వీడియోలు ─────────
  Widget _songs(int m) {
    final _groups = m == 1 ? _videoGroups : (m == 4 ? _pdfGroups : _audioGroups);
    final _g = (m == 1 ? _gv : (m == 4 ? _gp : _ga)).clamp(0, _groups.length - 1);
    final g = _groups[_g];
    final items = Store.I.itemsOf(g.s);
    // పైన అన్నీ (chips, sizes) కలిసి scroll; కింద బాక్సులు — పట్టుకుని పైకి/కిందకి, పక్కకి swipe చేస్తే వేరే విభాగానికి
    return ReorderableListView.builder(
      buildDefaultDragHandles: false,
      padding: const EdgeInsets.only(bottom: 40),
      itemCount: items.length,
      onReorder: (a, b) => Store.I.reorder(g.s, a, b),
      itemBuilder: (_, i) {
        final it = items[i];
        return Padding(
          key: ValueKey(it.key),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: ReorderableDelayedDragStartListener(
            index: i,
            child: Dismissible(
              key: ValueKey('sw${it.key}'),
              direction: DismissDirection.horizontal,
              confirmDismiss: (_) async {
                await _moveSheet(it, g);
                return false;
              },
              background: _swipeBg(Alignment.centerLeft),
              secondaryBackground: _swipeBg(Alignment.centerRight),
              child: _row(it, g.kind, dragIndex: i),
            ),
          ),
        );
      },
      header: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SizedBox(
        height: 44,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          itemCount: _groups.length,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (_, i) {
            final on = i == _g;
            final x = _groups[i];
            final n = Store.I.itemsOf(x.s).where((it) => Store.I.media(it.key) != null || Store.I.pdf(it.key) != null).length;
            return GestureDetector(
              onTap: () => setState(() => m == 1 ? _gv = i : (m == 4 ? _gp = i : _ga = i)),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: on ? const Color(0xFF1F7A4D) : C.card,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: on ? const Color(0xFF34C77B) : Colors.white12),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(x.label, maxLines: 1, style: TextStyle(color: on ? Colors.white : C.sub, fontSize: 11.5, fontWeight: FontWeight.w500)),
                  const SizedBox(width: 7),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(color: Colors.black26, borderRadius: BorderRadius.circular(10)),
                    child: Text('$n', style: TextStyle(color: on ? Colors.white : C.sub, fontSize: 11.5, fontWeight: FontWeight.w700)),
                  ),
                ]),
              ),
            );
          },
        ),
      ),
      const SizedBox(height: 10),
      SizedBox(
        height: 32,
        child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 14), children: [
          for (final (n, sz, a) in [('Thumbnail', '700 × 1000', .7), if (g.kind == Kind.audio) ('Music Flow', '1080 × 2340', .46), if (g.kind == Kind.pdf) ('PDF page', '1080 × 2080', .52), if (g.kind != Kind.pdf) ('Banner', '1080 × 1080', 1.0), (g.kind == Kind.audio ? 'MP3' : 'MP4', 'file', 1.0)])
            Container(
              margin: const EdgeInsets.only(right: 6),
              padding: const EdgeInsets.symmetric(horizontal: 10),
              alignment: Alignment.center,
              decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.white12)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Container(width: 10 * a, height: 10, decoration: BoxDecoration(color: C.gold.withOpacity(.85), borderRadius: BorderRadius.circular(1.5))),
                const SizedBox(width: 6),
                Text('$n ', style: const TextStyle(color: C.sub, fontSize: 11.5, fontWeight: FontWeight.w600)),
                Text(sz, style: const TextStyle(color: C.gold, fontSize: 11.5, fontWeight: FontWeight.w800)),
              ]),
            ),
        ]),
      ),
      const Padding(
        padding: EdgeInsets.fromLTRB(16, 8, 16, 6),
        child: Text('Tap to open · ▶ to check · Hold & drag to reorder · Swipe to move', maxLines: 1, style: TextStyle(color: C.dim, fontSize: 10)),
      ),
      // విభాగం బయటి బాక్సు బొమ్మ
      Padding(padding: const EdgeInsets.symmetric(horizontal: 14), child: _row(Item(key: g.s.key, title: '${g.s.name} — బయటి బాక్సు', color: g.s.color, emoji: g.s.emoji), g.kind, outer: true)),
      ]),
    );
  }

  Widget _swipeBg(Alignment a) => Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 18),
        alignment: a,
        decoration: BoxDecoration(color: C.gold.withOpacity(.18), borderRadius: BorderRadius.circular(14)),
        child: const Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.drive_file_move_outline, color: C.gold, size: 20),
          SizedBox(width: 6),
          Text('Move', style: TextStyle(color: C.gold, fontWeight: FontWeight.w600, fontSize: 12.5)),
        ]),
      );

  /// పక్కకి swipe చేస్తే — ఏ విభాగానికి మార్చాలో ఎంచుకోవడం (audio → audio, video → video)
  Future<void> _moveSheet(Item it, _Grp from) async {
    final list = from.kind == Kind.audio ? _audioGroups : (from.kind == Kind.pdf ? _pdfGroups : _videoGroups);
    final to = await showModalBottomSheet<_Grp>(
      context: context,
      backgroundColor: C.card,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Move "${it.title}"', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.text, fontSize: 16, fontWeight: FontWeight.w600)),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final x in list)
                if (x.s.key != from.s.key)
                  ActionChip(
                    label: Text(x.label),
                    labelStyle: const TextStyle(color: C.text, fontSize: 12.5),
                    backgroundColor: C.bg,
                    side: const BorderSide(color: Colors.white24),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                    onPressed: () => Navigator.pop(c, x),
                  ),
            ]),
          ]),
        ),
      ),
    );
    if (to == null) return;
    Store.I.moveTo(it, to.s);
    if (mounted) toast(context, 'Moved to ${to.label}');
  }

  Widget _row(Item it, Kind kind, {bool outer = false, int? dragIndex}) {
    final open = _open.contains(it.key);
    final hasPdf = Store.I.pdf(it.key) != null;
    final has = Store.I.media(it.key) != null || (kind == Kind.pdf && hasPdf);
    final playing = _playing == it.key;
    final thumb = Store.I.thumb(it.key) != null;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: C.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: open ? C.gold.withOpacity(.5) : Colors.white10),
      ),
      child: Column(children: [
        InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => setState(() => open ? _open.remove(it.key) : _open.add(it.key)),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 4, 8),
            child: Row(children: [
              SizedBox(width: 40, child: AspectRatio(aspectRatio: 7 / 10, child: ThumbBox(itemKey: it.key, color: it.color, emoji: it.emoji, glyph: it.glyph, emojiSize: 16, radius: 6))),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(Store.I.titleOf(it), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.text, fontSize: 12.5, fontWeight: FontWeight.w500)),
                  const SizedBox(height: 3),
                  if (!outer)
                    Row(children: [
                      Icon(has ? Icons.graphic_eq_rounded : Icons.error_outline_rounded, size: 13, color: has ? const Color(0xFF3FD48F) : C.gold),
                      const SizedBox(width: 4),
                      Text(kind == Kind.pdf ? (has ? [if (hasPdf) 'PDF ${Store.I.pages(it.key)}p', if (Store.I.media(it.key) != null) 'Video'].join(' · ') + ' ready' : 'No PDF / video yet') : has ? (kind == Kind.audio ? 'MP3 ready' : 'Video ready') : (kind == Kind.audio ? 'No MP3 yet' : 'No video yet'),
                          style: TextStyle(color: has ? const Color(0xFF3FD48F) : C.gold, fontSize: 10.5, fontWeight: FontWeight.w500)),
                    ])
                  else
                    Text(thumb ? 'Thumbnail ready' : 'No thumbnail', style: TextStyle(color: thumb ? const Color(0xFF3FD48F) : C.gold, fontSize: 11.5, fontWeight: FontWeight.w600)),
                ]),
              ),
              if (has)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: () => kind == Kind.audio ? _preview(it) : (kind == Kind.pdf && hasPdf ? Navigator.push(context, slideRoute(PdfViewer(title: Store.I.titleOf(it), path: Store.I.pdf(it.key)!))) : _videoPreview(it)),
                  icon: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: playing ? C.gold : Colors.white10),
                    child: Icon(playing ? Icons.stop_rounded : Icons.play_arrow_rounded, size: 21, color: playing ? const Color(0xFF2A1604) : C.text),
                  ),
                ),
              AnimatedRotation(turns: open ? .5 : 0, duration: const Duration(milliseconds: 220), child: const Icon(Icons.keyboard_arrow_down_rounded, size: 26, color: C.sub)),
              if (dragIndex != null)
                ReorderableDragStartListener(index: dragIndex, child: const Padding(padding: EdgeInsets.fromLTRB(6, 8, 6, 8), child: Icon(Icons.drag_indicator_rounded, color: C.dim)))
              else
                const SizedBox(width: 4),
            ]),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          alignment: Alignment.topCenter,
          child: !open
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 10),
                  child: Row(children: [
                    _act(Icons.image_outlined, 'Thumbnail', thumb, () async {
                      final p = await _pickImage(1100);
                      if (p != null) Store.I.setMeta(it.key, 'thumb', p);
                    }, onClear: thumb ? () => Store.I.setMeta(it.key, 'thumb', null) : null),
                    if (!outer && kind == Kind.pdf) ...[
                      const SizedBox(width: 8),
                      _act(Icons.picture_as_pdf_rounded, 'PDF', hasPdf, () async {
                        final x = await openFile(acceptedTypeGroups: [const XTypeGroup(label: 'pdf', mimeTypes: ['application/pdf'], extensions: ['pdf'])]);
                        if (x == null) return;
                        if (mounted) toast(context, 'PDF సేవ్ అవుతోంది…');
                        final p = await Store.I.keepXFile(x);
                        final (cover, n) = await pdfCover(p);
                        Store.I.setMeta(it.key, 'pages', '$n');
                        if (cover != null && Store.I.thumb(it.key) == null) Store.I.setMeta(it.key, 'thumb', cover);
                        Store.I.setMeta(it.key, 'pdf', p);
                        if (mounted) toast(context, 'PDF సేవ్ అయింది ✓  ($n pages)');
                      }, onClear: hasPdf ? () => Store.I.setMeta(it.key, 'pdf', null) : null),
                      const SizedBox(width: 8),
                      _act(Icons.edit_rounded, 'Name', false, () => _rename(it)),
                    ],
                    if (!outer && kind == Kind.audio) ...[
                      const SizedBox(width: 8),
                      _act(Icons.smartphone_rounded, 'Reels', Store.I.reel(it.key) != null, () async {
                        final p = await _pickImage(1440);
                        if (p != null) Store.I.setMeta(it.key, 'reel', p);
                      }, onClear: Store.I.reel(it.key) != null ? () => Store.I.setMeta(it.key, 'reel', null) : null),
                    ],
                    if (!outer) ...[
                      const SizedBox(width: 8),
                      _act(kind == Kind.audio ? Icons.library_music_rounded : Icons.movie_rounded, kind == Kind.audio ? 'MP3' : 'Video', Store.I.media(it.key) != null, () async {
                        toast(context, 'ఫైల్ ఎంచుకోండి…');
                        final p = await _pickFile(kind == Kind.pdf ? Kind.video : kind);
                        if (p != null) {
                          Store.I.setMeta(it.key, 'media', p);
                          if (mounted) toast(context, 'సేవ్ అయింది ✓');
                        }
                      }, onClear: Store.I.media(it.key) != null ? () => Store.I.setMeta(it.key, 'media', null) : null),
                    ],
                  ]),
                ),
        ),
      ]),
    );
  }

  Future<void> _rename(Item it) async {
    final c = TextEditingController(text: Store.I.titleOf(it));
    final t = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        backgroundColor: C.card,
        title: const Text('Name', style: TextStyle(color: C.text, fontSize: 16)),
        content: TextField(controller: c, autofocus: true, style: const TextStyle(color: C.text), decoration: const InputDecoration(hintText: 'Title')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(d, c.text.trim()), child: const Text('Save')),
        ],
      ),
    );
    if (t != null) Store.I.setMeta(it.key, 'title', t.isEmpty ? null : t);
  }

  /// video ని అక్కడే చూసి check చేయడం
  Future<void> _videoPreview(Item it) async {
    final f = Store.I.media(it.key);
    if (f == null) return;
    await _ap.stop();
    if (mounted) setState(() => _playing = null);
    if (!mounted) return;
    await showDialog<void>(context: context, builder: (_) => _VideoPreview(path: f, title: it.title));
  }

  Widget _act(IconData ic, String label, bool done, VoidCallback onTap, {VoidCallback? onClear}) {
    return Expanded(
      child: Pressable(
        onTap: onTap,
        onLongPress: onClear,
        child: Container(
          height: 54,
          decoration: BoxDecoration(
            color: done ? const Color(0x1F3FD48F) : C.bg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: done ? const Color(0x663FD48F) : Colors.white12),
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(done ? Icons.check_circle_rounded : ic, size: 19, color: done ? const Color(0xFF3FD48F) : C.text),
            const SizedBox(height: 3),
            Text(label, style: TextStyle(color: done ? const Color(0xFF3FD48F) : C.sub, fontSize: 10.5, fontWeight: FontWeight.w500)),
          ]),
        ),
      ),
    );
  }

  // ───────── Banners ─────────
  Widget _banners() {
    return Stack(children: [
      ListView(padding: const EdgeInsets.fromLTRB(14, 4, 14, 100), children: [
        const Padding(
          padding: EdgeInsets.only(bottom: 10),
          child: Text('Banner size 1080 × 1080 · switch తో ఆన్ / ఆఫ్ · 🗑 తో తీసేయండి', style: TextStyle(color: C.dim, fontSize: 11)),
        ),
        for (var i = 0; i < Store.I.bannerCount; i++) _bannerCard(i),
      ]),
      Positioned(
        right: 16,
        bottom: 16 + MediaQuery.of(context).padding.bottom,
        child: FloatingActionButton.extended(
          backgroundColor: C.gold,
          foregroundColor: const Color(0xFF2A1604),
          onPressed: _addBanner,
          icon: const Icon(Icons.add_rounded),
          label: const Text('Add banner', style: TextStyle(fontWeight: FontWeight.w700)),
        ),
      ),
    ]);
  }

  /// ఉన్న పాటలు / videos లోంచి ఒకటి ఎంచుకుంటే — దానితో కొత్త banner
  Future<void> _addBanner() async {
    final it = await showModalBottomSheet<Item>(
      context: context,
      isScrollControlled: true,
      backgroundColor: C.card,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (c) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: .75,
        maxChildSize: .95,
        builder: (_, sc) => ListView(controller: sc, padding: const EdgeInsets.fromLTRB(8, 14, 8, 24), children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(10, 0, 10, 8),
            child: Text('Add banner — choose a song / video', style: TextStyle(color: C.text, fontSize: 16, fontWeight: FontWeight.w600)),
          ),
          for (final g in [..._audioGroups, ..._videoGroups]) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 12, 10, 4),
              child: Text(g.label, style: const TextStyle(color: C.gold, fontSize: 12, fontWeight: FontWeight.w600)),
            ),
            for (final x in Store.I.itemsOf(g.s))
              ListTile(
                dense: true,
                leading: SizedBox(width: 30, height: 42, child: ThumbBox(itemKey: x.key, color: x.color, emoji: x.emoji, glyph: x.glyph, emojiSize: 14, radius: 4)),
                title: Text(x.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.text, fontSize: 13.5)),
                onTap: () => Navigator.pop(c, x),
              ),
          ],
        ]),
      ),
    );
    if (it == null) return;
    Store.I.addBanner(it);
    if (mounted) toast(context, 'Banner added ✓');
  }

  Widget _bannerCard(int i) {
    final b = Store.I.banners[i];
    final asset = b['asset'] as String?;
    final it = b['item'] == null ? null : Store.I.itemByKey(b['item'] as String);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(14), border: Border.all(color: Colors.white10)),
      child: Column(children: [
        ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
          child: AspectRatio(
            aspectRatio: 1000 / 1080,
            child: () {
              final c = Store.I.bannerImg['$i'] as String?;
              if (c != null && File(c).existsSync()) return Image.file(File(c), fit: BoxFit.cover, alignment: Alignment.topCenter);
              if (asset != null) return Image.asset(asset, fit: BoxFit.cover, alignment: Alignment.topCenter);
              if (it != null) return ThumbBox(itemKey: it.key, color: it.color, emoji: it.emoji, glyph: it.glyph, emojiSize: 90, radius: 0);
              return const ColoredBox(color: C.bg);
            }(),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 6, 4),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${i + 1}. ${b['title'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.text, fontSize: 12.5, fontWeight: FontWeight.w500)),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              IconButton(
                tooltip: 'బొమ్మ మార్చండి',
                icon: const Icon(Icons.image_outlined, color: C.text),
                onPressed: () async {
                  final p = await _pickImage(1440);
                  if (p == null) return;
                  Store.I.bannerImg['$i'] = p;
                  Store.I.save();
                },
              ),
              if (Store.I.bannerImg['$i'] != null)
                IconButton(
                  tooltip: 'అసలు బొమ్మ',
                  icon: const Icon(Icons.restore_rounded, color: C.sub),
                  onPressed: () {
                    Store.I.bannerImg.remove('$i');
                    Store.I.save();
                  },
                ),
              IconButton(
                tooltip: 'Delete',
                icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFE5534B)),
                onPressed: () async {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (d) => AlertDialog(
                      backgroundColor: C.card,
                      title: const Text('Delete this banner?', style: TextStyle(color: C.text, fontSize: 16)),
                      content: Text('${b['title'] ?? ''}', style: const TextStyle(color: C.sub)),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
                        TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('Delete', style: TextStyle(color: Color(0xFFE5534B)))),
                      ],
                    ),
                  );
                  if (ok == true) Store.I.removeBanner(i);
                },
              ),
              Switch(
                value: Store.I.bannerOn[i],
                activeColor: C.gold,
                onChanged: (v) {
                  Store.I.bannerOn[i] = v;
                  Store.I.save();
                },
              ),
            ]),
          ]),
        ),
      ]),
    );
  }
}

Future<String?> _pickImage(int maxW) async {
  final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: maxW.toDouble(), imageQuality: 92);
  if (x == null) return null;
  return Store.I.keepFile(x.path);
}

enum Kind { audio, video, pdf }

Future<String?> _pickFile(Kind kind) async {
  final group = kind == Kind.audio
      ? const XTypeGroup(label: 'audio', mimeTypes: ['audio/*'], extensions: ['mp3', 'm4a', 'aac', 'wav', 'ogg'])
      : const XTypeGroup(label: 'video', mimeTypes: ['video/*'], extensions: ['mp4', 'mkv', 'webm', '3gp', 'mov']);
  final XFile? x = await openFile(acceptedTypeGroups: [group]);
  if (x == null) return null;
  return Store.I.keepXFile(x);
}

class _Hint extends StatelessWidget {
  final String t;
  const _Hint(this.t);
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: const Color(0x1A4C7BEA), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0x334C7BEA))),
      child: Text(t, style: const TextStyle(color: Color(0xFFCFE0FF), fontSize: 12.5, height: 1.4)),
    );
  }
}


/// Admin: Notifications పంపడం / తీసేయడం
class _Notes extends StatefulWidget {
  const _Notes();
  @override
  State<_Notes> createState() => _NotesState();
}

class _NotesState extends State<_Notes> {
  final _t = TextEditingController();
  final _b = TextEditingController();

  @override
  void dispose() {
    _t.dispose();
    _b.dispose();
    super.dispose();
  }

  InputDecoration _dec(String h) => InputDecoration(
        hintText: h,
        hintStyle: const TextStyle(color: C.dim),
        filled: true,
        fillColor: C.card,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Colors.white12)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Colors.white12)),
      );

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        const _Hint('ఇక్కడ రాసినది యాప్ పైన గంట (🔔) లో కనిపిస్తుంది.'),
        TextField(controller: _t, style: const TextStyle(color: C.text), decoration: _dec('శీర్షిక (Title)')),
        const SizedBox(height: 10),
        TextField(controller: _b, minLines: 2, maxLines: 4, style: const TextStyle(color: C.text), decoration: _dec('వివరం')),
        const SizedBox(height: 10),
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: C.blue, minimumSize: const Size.fromHeight(46), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
          icon: const Icon(Icons.send_rounded, size: 18),
          label: const Text('Notification పెట్టండి'),
          onPressed: () {
            if (_t.text.trim().isEmpty) return;
            Store.I.addNote(_t.text.trim(), _b.text.trim());
            _t.clear();
            _b.clear();
            FocusScope.of(context).unfocus();
            toast(context, 'Notification పెట్టబడింది');
          },
        ),
        const SizedBox(height: 18),
        for (final n in Store.I.notes)
          Card(
            color: C.card,
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              title: Text(n['title'] as String? ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.text, fontSize: 12.5, fontWeight: FontWeight.w500)),
              subtitle: Text(n['body'] as String? ?? '', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.sub, fontSize: 12.5)),
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline_rounded, color: C.sub),
                onPressed: () => Store.I.removeNote(n['id'] as String),
              ),
            ),
          ),
      ],
    );
  }
}


class _VideoPreview extends StatefulWidget {
  final String path, title;
  const _VideoPreview({required this.path, required this.title});
  @override
  State<_VideoPreview> createState() => _VideoPreviewState();
}

class _VideoPreviewState extends State<_VideoPreview> {
  late final VideoPlayerController _vc = VideoPlayerController.file(File(widget.path));

  @override
  void initState() {
    super.initState();
    _vc.initialize().then((_) {
      if (!mounted) return;
      _vc.play();
      setState(() {});
    });
    _vc.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _vc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: C.card,
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 40),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            Expanded(child: Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.text, fontSize: 14, fontWeight: FontWeight.w500))),
            IconButton(visualDensity: VisualDensity.compact, onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded, color: C.sub)),
          ]),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: _vc.value.isInitialized
                ? GestureDetector(
                    onTap: () => _vc.value.isPlaying ? _vc.pause() : _vc.play(),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * .6),
                      child: AspectRatio(aspectRatio: _vc.value.aspectRatio, child: VideoPlayer(_vc)),
                    ),
                  )
                : const SizedBox(height: 200, child: Center(child: CircularProgressIndicator(color: C.gold))),
          ),
          if (_vc.value.isInitialized) ...[
            const SizedBox(height: 8),
            VideoProgressIndicator(_vc, allowScrubbing: true, padding: EdgeInsets.zero, colors: const VideoProgressColors(playedColor: C.gold, bufferedColor: Colors.white24, backgroundColor: Colors.white12)),
          ],
        ]),
      ),
    );
  }
}

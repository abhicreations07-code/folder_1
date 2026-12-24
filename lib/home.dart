import 'package:flutter/material.dart';

import 'editor.dart';
import 'engine.dart';
import 'formats.dart';
import 'homeart.dart';
import 'makers.dart';
import 'library.dart';
import 'models.dart';
import 'photos.dart';
import 'sound.dart';
import 'state.dart';
import 'ui.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  List<Project> l = Store.all();

  Future<void> _open(Project p, {bool sync = false}) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => EditorPage(p, sync: sync)));
    if (mounted) setState(() => l = Store.all());
  }

  String _date() {
    final d = DateTime.now();
    const mon = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${d.day} ${mon[d.month - 1]} ${d.hour % 12 == 0 ? 12 : d.hour % 12}:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'AM' : 'PM'}';
  }

  /// Ordinary editing: the size is asked first, except for reels.
  Future<void> _new({Fmt? size}) async {
    final f = size ?? await Navigator.of(context).push<Fmt>(MaterialPageRoute(builder: (_) => const NewVideoPage()));
    if (f == null) return;
    final m = await Engine.pick('media');
    if (m.isEmpty) return;
    final p = Project(name: '${size == null ? 'Video' : 'Reel'} ${_date()}');
    f.ratio.isEmpty ? p.sizeFrom(m.first) : p.ratio = f.ratio;
    p.clips = [
      for (final x in m) Shot.fromJson({...x, 'id': newId(), if (size != null) 'fit': (x['h'] as num) > (x['w'] as num) ? 'fill' : 'fit'}),
    ];
    Store.save(p);
    if (mounted) await _open(p);
  }

  void _go(Widget page) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));

  void _reels() => choose(context, 'New reel', [
        (Icons.record_voice_over_rounded, 'Film with a song', 'The song plays while you film. Lips and song are matched by themselves.', _film),
        (Icons.video_library_rounded, 'Choose videos', 'From your gallery', () => _new(size: formats[1])),
      ]);

  Future<void> _film() async {
    final l = await Navigator.of(context).push<List<Map>>(MaterialPageRoute(builder: (_) => const MusicPage()));
    if (l == null || l.isEmpty || !mounted) return;
    final s = l.first;
    final from = (s['inMs'] ?? 0) as num, to = (s['outMs'] ?? s['srcMs']) as num;
    try {
      Engine.hear(s['uri'], from.toInt(), to.toInt());
      final m = await Engine.film();
      Engine.hearStop();
      if (m == null) return;
      final p = Project(name: 'Reel ${_date()}')..clips = [Shot.fromJson({...m, 'id': newId(), 'fit': (m['h'] as num) > (m['w'] as num) ? 'fill' : 'fit'})];
      final a = Audio.fromJson({'uri': s['uri'], 'name': s['name'], 'srcMs': s['srcMs'], 'inMs': from, 'outMs': to});
      if (a.durMs > p.durMs) a.outMs = a.inMs + p.durMs;
      p.audio = [a];
      Store.save(p);
      if (mounted) await _open(p, sync: true);
    } catch (_) {
      Engine.hearStop();
      if (mounted) toast(context, 'The camera could not be opened.');
    }
  }

  Future<void> _maker(Widget page) async {
    final p = await Navigator.of(context).push<Project>(MaterialPageRoute(builder: (_) => page));
    if (p != null && mounted) await _open(p);
  }

  /// The video editor: a scene that is being cut, and the gold name on it.
  Widget _hero(Animation<double> t) {
    final top = MediaQuery.of(context).padding.top;
    return SizedBox(
      height: 372 + top,
      child: Stack(fit: StackFit.expand, children: [
        RepaintBoundary(child: CustomPaint(painter: ScenePaint(t))),
        const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment(0, -0.35), end: Alignment.bottomCenter, colors: [Color(0x000A0B0E), Color(0xB30A0B0E), K.bg], stops: [0, 0.62, 1]))),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.end, children: [
            GoldTitle('ProCut', 62, t),
            const SizedBox(height: 4),
            const Text('Video editor', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: Color(0xF2FFFFFF), shadows: [Shadow(blurRadius: 8)])),
            const SizedBox(height: 18),
            RepaintBoundary(child: SizedBox(height: 34, width: double.infinity, child: CustomPaint(painter: StripPaint(t)))),
            const SizedBox(height: 18),
            SizedBox(width: double.infinity, child: Gold(Icons.add_rounded, 'New video', _new)),
          ]),
        ),
      ]),
    );
  }

  Widget _boxes(Animation<double> t) {
    Widget row(double h, List<(int, Widget)> l) => SizedBox(
          height: h,
          child: Row(children: [
            for (var i = 0; i < l.length; i++) ...[if (i > 0) const SizedBox(width: 10), Expanded(flex: l[i].$1, child: l[i].$2)],
          ]),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const _Head('Made for you'),
      row(188, [
        (6, HomeBox('Photo slideshow', 'Photos in, movie out', 'slides', const [Color(0xFF6A4DFF), Color(0xFF2A1486)], t, () => _maker(const SlidesPage()), big: true)),
        (5, HomeBox('Reels', 'Lips match the song', 'reels', const [Color(0xFFFF2E74), Color(0xFF7A0F6B)], t, _reels, big: true)),
      ]),
      const _Head('Invitations'),
      row(150, [
        (1, HomeBox('Wedding', 'Invitation', 'petals', const [Color(0xFF8A0F1E), Color(0xFF4A0610)], t, () => _maker(const InvitePage()), photo: 'assets/bg/wed1.jpg')),
        (1, HomeBox('Birthday', 'Invitation', 'confetti', const [Color(0xFFB12A8E), Color(0xFF5E1A6E)], t, () => _maker(const InvitePage(kind: 'birthday')), photo: 'assets/bg/bday1.jpg')),
        (1, HomeBox('Housewarming', 'Invitation', 'petals', const [Color(0xFFE8890C), Color(0xFF9A3412)], t, () => _maker(const InvitePage(kind: 'home')), photo: 'assets/bg/home1.jpg')),
      ]),
      const _Head('Sound and photos'),
      row(136, [
        (1, HomeBox('Audio studio', 'Record, clean, MP3', 'audio', const [Color(0xFF2468FF), Color(0xFF0E2A80)], t, () => _go(const SoundsPage(ring: false)))),
        (1, HomeBox('Ringtones', 'Cut from any song', 'ring', const [Color(0xFF18A566), Color(0xFF07452D)], t, () => _go(const SoundsPage(ring: true)))),
        (1, HomeBox('Photo size', 'Fewer MB', 'photo', const [Color(0xFF0E8F9E), Color(0xFF06424E)], t, () => _go(const PhotosPage()))),
      ]),
      const _Head('Slideshow styles'),
      SizedBox(
        height: 158,
        child: ListView(scrollDirection: Axis.horizontal, children: [for (final x in looks) GestureDetector(onTap: () => _maker(SlidesPage(look: x.id)), child: LookCard(x, false))]),
      ),
    ]);
  }

  void _menu(Project p) => showModalBottomSheet(
        context: context,
        backgroundColor: K.panel,
        showDragHandle: true,
        builder: (c) => SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ListTile(
              leading: const Icon(Icons.edit_rounded),
              title: const Text('Rename'),
              onTap: () {
                Navigator.pop(c);
                _rename(p);
              },
            ),
            ListTile(
              leading: const Icon(Icons.copy_rounded),
              title: const Text('Make a copy'),
              onTap: () {
                Navigator.pop(c);
                Store.save(Project.fromJson({...p.toJson(), 'id': newId(), 'name': '${p.name} copy'}));
                setState(() => l = Store.all());
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline_rounded, color: K.red),
              title: const Text('Delete', style: TextStyle(color: K.red)),
              onTap: () {
                Navigator.pop(c);
                _delete(p);
              },
            ),
          ]),
        ),
      );

  Future<void> _delete(Project p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: K.panel,
        title: const Text('Delete this project?'),
        content: const Text('Your original videos and exported videos stay in the Gallery.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Keep')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete', style: TextStyle(color: K.red))),
        ],
      ),
    );
    if (ok != true) return;
    Store.delete(p);
    setState(() => l = Store.all());
  }

  Future<void> _rename(Project p) async {
    final t = TextEditingController(text: p.name);
    final n = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: K.panel,
        title: const Text('Project name'),
        content: TextField(controller: t, autofocus: true, onSubmitted: (v) => Navigator.pop(c, v)),
        actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')), TextButton(onPressed: () => Navigator.pop(c, t.text), child: const Text('Save'))],
      ),
    );
    if (n == null || n.trim().isEmpty) return;
    p.name = n.trim();
    Store.save(p);
    setState(() => l = Store.all());
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: HomeClock((_, t) => SafeArea(
          top: false,
          child: CustomScrollView(slivers: [
            SliverToBoxAdapter(child: _hero(t)),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  _boxes(t),
                  const _Head('My projects'),
                ]),
              ),
            ),
            if (l.isEmpty)
              const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.symmetric(horizontal: 20), child: Text('Your videos are kept here while you work on them.', style: TextStyle(color: K.dim))))
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 30),
                sliver: SliverGrid(
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 220, mainAxisExtent: 210, crossAxisSpacing: 10, mainAxisSpacing: 14),
                  delegate: SliverChildBuilderDelegate(childCount: l.length, (_, i) {
                    final p = l[i];
                    return GestureDetector(
                      onTap: () => _open(p),
                      onLongPress: () => _menu(p),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: Stack(fit: StackFit.expand, children: [
                              ColoredBox(
                                color: K.card,
                                child: p.clips.isEmpty
                                    ? const Icon(Icons.movie_rounded, color: K.dim)
                                    : ListenableBuilder(
                                        listenable: Thumbs.changed,
                                        builder: (_, __) {
                                          final c = p.clips.first;
                                          final im = Thumbs.get(c.uri, c.image, c.image ? 0 : (c.inMs ~/ 1000) * 1000, 420);
                                          return im == null ? const SizedBox() : RawImage(image: im, fit: BoxFit.cover);
                                        },
                                      ),
                              ),
                              Align(
                                alignment: Alignment.bottomLeft,
                                child: Container(
                                  margin: const EdgeInsets.all(8),
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                  decoration: BoxDecoration(color: const Color(0xAA000000), borderRadius: BorderRadius.circular(8)),
                                  child: Text(mmss(p.durMs), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                                ),
                              ),
                            ]),
                          ),
                        ),
                        Row(children: [
                          Expanded(child: Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w500))),
                          IconButton(onPressed: () => _menu(p), icon: const Icon(Icons.more_vert_rounded, size: 20, color: K.dim), tooltip: 'More'),
                        ]),
                      ]),
                    );
                  }),
                ),
              ),
          ]),
        )),
      );
}

class _Head extends StatelessWidget {
  final String text;
  const _Head(this.text);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(2, 26, 0, 12),
        child: Text(text, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700, letterSpacing: -0.3)),
      );
}

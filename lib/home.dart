import 'package:flutter/material.dart';

import 'editor.dart';
import 'engine.dart';
import 'formats.dart';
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

  Widget _box(String t, String sub, IconData i, List<Color> c, VoidCallback tap, {bool big = false}) => Material(
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: c)),
          child: InkWell(
            onTap: tap,
            child: Stack(children: [
              Positioned(right: -14, top: -12, child: Icon(i, size: big ? 104 : 78, color: const Color(0x2BFFFFFF))),
              Padding(
                padding: const EdgeInsets.all(14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(i, size: big ? 32 : 27, color: Colors.white),
                  const Spacer(),
                  Text(t, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.white, fontSize: big ? 19 : 15.5, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xD9FFFFFF), fontSize: 12)),
                ]),
              ),
            ]),
          ),
        ),
      );

  Widget _boxes() {
    Widget row(double h, List<Widget> l) => SizedBox(
          height: h,
          child: Row(children: [
            for (var i = 0; i < l.length; i++) ...[if (i > 0) const SizedBox(width: 10), Expanded(child: l[i])],
          ]),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      row(136, [
        _box('Video editing', 'Any size, all tools', Icons.movie_edit, const [Color(0xFFFFA51F), Color(0xFFE8590C)], _new, big: true),
        _box('Photo slideshow', 'Made by itself', Icons.auto_awesome_motion_rounded, const [Color(0xFF7B61FF), Color(0xFF4326C9)], () => _maker(const SlidesPage()), big: true),
      ]),
      const SizedBox(height: 10),
      row(112, [
        _box('Reels', '9:16', Icons.play_circle_outline_rounded, const [Color(0xFFFF3D77), Color(0xFFB5179E)], _reels),
        _box('Wedding', 'Invitation', Icons.favorite_rounded, const [Color(0xFFC2182B), Color(0xFF6E0A16)], () => _maker(const InvitePage())),
        _box('Birthday', 'Invitation', Icons.cake_rounded, const [Color(0xFF13A8A8), Color(0xFF0B6E8A)], () => _maker(const InvitePage(kind: 'birthday'))),
      ]),
      const SizedBox(height: 10),
      row(112, [
        _box('Audio studio', 'Record, clean, MP3', Icons.mic_rounded, const [Color(0xFF2F6BFF), Color(0xFF1B3FA8)], () => _go(const SoundsPage(ring: false))),
        _box('Ringtones', 'Made by itself', Icons.ring_volume_rounded, const [Color(0xFF1E9E62), Color(0xFF0C6340)], () => _go(const SoundsPage(ring: true))),
        _box('Photo size', 'Fewer MB, same look', Icons.photo_size_select_large_rounded, const [Color(0xFF8A4DFF), Color(0xFF5B21B6)], () => _go(const PhotosPage())),
      ]),
      const SizedBox(height: 26),
      const Text('Slideshow styles', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
      const SizedBox(height: 12),
      SizedBox(
        height: 158,
        child: ListView(scrollDirection: Axis.horizontal, children: [
          for (final x in looks) GestureDetector(onTap: () => _maker(SlidesPage(look: x.id)), child: LookCard(x, false)),
          SizedBox(width: 116, child: _box('Housewarming', 'Invitation', Icons.home_rounded, const [Color(0xFFE8890C), Color(0xFF9A3412)], () => _maker(const InvitePage(kind: 'home')))),
        ]),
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
        body: SafeArea(
          child: CustomScrollView(slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.asset('assets/icon.png', width: 38, height: 38)),
                    const SizedBox(width: 11),
                    const Text('ProCut', style: TextStyle(fontSize: 25, fontWeight: FontWeight.w700, letterSpacing: -0.4)),
                  ]),
                  const SizedBox(height: 22),
                  _boxes(),
                  const SizedBox(height: 28),
                  const Text('My projects', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 12),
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
        ),
      );
}

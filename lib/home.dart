import 'package:flutter/material.dart';

import 'editor.dart';
import 'engine.dart';
import 'formats.dart';
import 'models.dart';
import 'state.dart';
import 'ui.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  List<Project> l = Store.all();

  Future<void> _open(Project p) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => EditorPage(p)));
    if (mounted) setState(() => l = Store.all());
  }

  Future<void> _new() async {
    final f = await Navigator.of(context).push<Fmt>(MaterialPageRoute(builder: (_) => const NewVideoPage()));
    if (f == null) return;
    final m = await Engine.pick('media');
    if (m.isEmpty) return;
    final d = DateTime.now();
    const mon = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final p = Project(name: '${d.day} ${mon[d.month - 1]} ${d.hour % 12 == 0 ? 12 : d.hour % 12}:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'AM' : 'PM'}');
    f.ratio.isEmpty ? p.sizeFrom(m.first) : p.ratio = f.ratio;
    p.clips = [for (final x in m) Shot.fromJson({...x, 'id': newId()})];
    Store.save(p);
    if (mounted) await _open(p);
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
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.asset('assets/icon.png', width: 38, height: 38)),
                    const SizedBox(width: 11),
                    const Text('ProCut', style: TextStyle(fontSize: 25, fontWeight: FontWeight.w700, letterSpacing: -0.4)),
                  ]),
                  const SizedBox(height: 22),
                  Material(
                    borderRadius: BorderRadius.circular(22),
                    clipBehavior: Clip.antiAlias,
                    child: Ink(
                      height: 148,
                      decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFFFD36B), Color(0xFFFFB02E), Color(0xFFFF8A3D)])),
                      child: InkWell(
                        onTap: _new,
                        child: const Padding(
                          padding: EdgeInsets.all(22),
                          child: Row(children: [
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.end, children: [
                                Text('New video', style: TextStyle(color: K.ink, fontSize: 27, fontWeight: FontWeight.w700)),
                                SizedBox(height: 3),
                                Text('Pick videos and photos', style: TextStyle(color: Color(0xCC1B1300), fontSize: 14.5, fontWeight: FontWeight.w500)),
                              ]),
                            ),
                            Icon(Icons.add_circle_rounded, color: K.ink, size: 58),
                          ]),
                        ),
                      ),
                    ),
                  ),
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

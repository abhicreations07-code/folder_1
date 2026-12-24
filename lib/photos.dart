import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'engine.dart';
import 'ui.dart';

String kb(num b) => b >= 1024 * 1024 ? '${(b / 1024 / 1024).toStringAsFixed(b >= 10 * 1024 * 1024 ? 1 : 2)} MB' : '${(b / 1024).round()} KB';

/// Photos with fewer MB that look the same, or in a new size.
class PhotosPage extends StatefulWidget {
  const PhotosPage({super.key});
  @override
  State<PhotosPage> createState() => PhotosPageState();
}

class PhotosPageState extends State<PhotosPage> {
  final l = <Map>[]; // the photo; 'was': bytes; 'out': the result
  int want = 0; // KB, 0: as small as it goes while it looks the same
  String size = 'Same', kind = 'jpg';
  int cw = 0, ch = 0;
  bool busy = false;
  int _run = 0;

  Future<void> _add() async {
    add(await Engine.pick('photos'));
  }

  Future<void> add(List<Map> m) async {
    for (final x in m) {
      if (x['type'] == 'image') l.add({...x, 'was': await Engine.picSize(x['uri'])});
    }
    if (mounted) setState(() {});
    await work();
  }

  (int, int) dims(Map m) {
    final w = (m['w'] as num).toInt(), h = (m['h'] as num).toInt();
    double k = 1;
    switch (size) {
      case 'Same':
        return (0, 0);
      case '75%':
        k = 0.75;
      case '50%':
        k = 0.5;
      case '25%':
        k = 0.25;
      case 'Custom':
        if (cw > 0 && ch > 0) return (cw, ch);
        k = cw > 0 ? cw / w : ch / h;
      default:
        k = int.parse(size) / math.max(w, h);
    }
    if (k >= 1 && size != 'Custom') return (0, 0);
    return (math.max(1, (w * k).round()), math.max(1, (h * k).round()));
  }

  /// Every photo again with the settings of now; a newer choice stops the older run.
  Future<void> work() async {
    final me = ++_run;
    setState(() => busy = true);
    for (final m in l) {
      m.remove('out');
    }
    for (final m in [...l]) {
      if (me != _run || !mounted) return;
      final (w, h) = dims(m);
      try {
        final r = await Engine.pic(m['uri'], w, h, want * 1024, kind);
        if (me == _run) m['out'] = r;
      } catch (_) {
        m['bad'] = true;
      }
      if (mounted) setState(() {});
    }
    if (me == _run && mounted) setState(() => busy = false);
  }

  List<Map> get done => [for (final m in l) if (m['out'] != null) m];

  Future<List<String>> _save() async {
    final o = <String>[];
    for (final m in done) {
      final r = m['out'] as Map;
      m['saved'] ??= <String, String>{};
      final s = m['saved'] as Map;
      var n = '${m['name']}';
      final i = n.lastIndexOf('.');
      if (i > 0) n = n.substring(0, i);
      s[r['path']] ??= await Engine.picSave(r['path'], '${n}_small');
      o.add(s[r['path']]);
    }
    return o;
  }

  Future<void> save() async {
    try {
      final n = (await _save()).length;
      if (mounted) toast(context, '$n ${n == 1 ? 'photo' : 'photos'} saved in Gallery, folder ProCut.');
    } catch (_) {
      if (mounted) toast(context, 'Could not save. Check that the phone has free space.');
    }
  }

  Future<void> _share() async {
    try {
      final u = await _save();
      if (u.isNotEmpty) await Engine.shareAll(u, 'image/*');
    } catch (_) {
      if (mounted) toast(context, 'Could not share these photos.');
    }
  }

  Future<List<int>?> _ask(String title, List<(String, int)> f) async {
    final c = [for (final x in f) TextEditingController(text: x.$2 > 0 ? '${x.$2}' : '')];
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        backgroundColor: K.panel,
        title: Text(title),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          for (var i = 0; i < f.length; i++) TextField(controller: c[i], autofocus: i == 0, keyboardType: TextInputType.number, inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(5)], decoration: InputDecoration(labelText: f[i].$1)),
        ]),
        actions: [TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')), TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('Use'))],
      ),
    );
    return ok == true ? [for (final x in c) int.tryParse(x.text) ?? 0] : null;
  }

  @override
  Widget build(BuildContext context) {
    final was = done.fold<num>(0, (s, m) => s + (m['was'] as num)), now = done.fold<num>(0, (s, m) => s + ((m['out'] as Map)['bytes'] as num));
    Widget head(String t) => Padding(padding: const EdgeInsets.fromLTRB(0, 14, 0, 8), child: Text(t, style: const TextStyle(color: K.dim, fontSize: 13)));
    Widget strip(List<Widget> w) => SizedBox(height: 38, child: ListView(scrollDirection: Axis.horizontal, children: w));
    void pick(void Function() f) {
      setState(f);
      work();
    }

    return Scaffold(
      appBar: AppBar(
        backgroundColor: K.bg,
        title: const Text('Photo size', style: TextStyle(fontWeight: FontWeight.w600)),
        actions: [if (l.isNotEmpty) TextButton.icon(onPressed: _add, icon: const Icon(Icons.add_rounded, color: K.gold), label: const Text('Add', style: TextStyle(color: K.gold)))],
      ),
      body: SafeArea(
        child: l.isEmpty
            ? Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.photo_size_select_large_rounded, size: 64, color: K.dim),
                  const SizedBox(height: 16),
                  const Text('Fewer MB, and the photo looks the same', style: TextStyle(color: K.dim)),
                  const SizedBox(height: 20),
                  SizedBox(width: 230, child: Gold(Icons.add_photo_alternate_rounded, 'Choose photos', _add)),
                ]),
              )
            : Column(children: [
                Expanded(
                  child: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), children: [
                    head('File size'),
                    strip([
                      Pill('Same look', want == 0, () => pick(() => want = 0)),
                      for (final (n, k) in const [('2 MB', 2048), ('1 MB', 1024), ('500 KB', 500), ('200 KB', 200), ('100 KB', 100), ('50 KB', 50), ('20 KB', 20)]) Pill(n, want == k, () => pick(() => want = k)),
                      Pill('Custom', want > 0 && !const [2048, 1024, 500, 200, 100, 50, 20].contains(want), () async {
                        final r = await _ask('Largest size', [('KB', want)]);
                        if (r != null && r[0] > 0) pick(() => want = math.max(5, r[0]));
                      }),
                    ]),
                    head('Width and height'),
                    strip([
                      for (final s in ['Same', '75%', '50%', '25%', '1920', '1080', '720']) Pill(s, size == s, () => pick(() => size = s)),
                      Pill(size == 'Custom' ? [if (cw > 0) cw else 'auto', if (ch > 0) ch else 'auto'].join(' × ') : 'Custom', size == 'Custom', () async {
                        final r = await _ask('Width and height', [('Width, or empty', cw), ('Height, or empty', ch)]);
                        if (r != null && (r[0] > 0 || r[1] > 0)) {
                          pick(() {
                            cw = math.min(r[0], 12000);
                            ch = math.min(r[1], 12000);
                            size = 'Custom';
                          });
                        }
                      }),
                    ]),
                    head('Format'),
                    strip([for (final (k, n) in const [('jpg', 'JPG'), ('webp', 'WebP, smallest'), ('png', 'PNG, full quality')]) Pill(n, kind == k, () => pick(() => kind = k))]),
                    const SizedBox(height: 16),
                    for (final m in l) _row(m),
                  ]),
                ),
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  color: K.panel,
                  child: Column(children: [
                    if (busy)
                      Text('Working ${done.length + 1} of ${l.length}', style: const TextStyle(color: K.dim))
                    else
                      Text('${kb(was)}  →  ${kb(now)}${was > now ? '   ${(100 - now * 100 / math.max(1, was)).round()}% smaller' : ''}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 10),
                    Row(children: [
                      Expanded(child: Gold(Icons.download_rounded, 'Save to Gallery', busy || done.isEmpty ? null : save)),
                      const SizedBox(width: 10),
                      SizedBox(
                        height: 54,
                        child: FilledButton.icon(onPressed: busy || done.isEmpty ? null : _share, style: FilledButton.styleFrom(backgroundColor: K.card, foregroundColor: K.text, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))), icon: const Icon(Icons.share_rounded), label: const Text('Share')),
                      ),
                    ]),
                  ]),
                ),
              ]),
      ),
    );
  }

  Widget _row(Map m) {
    final o = m['out'] as Map?;
    return GestureDetector(
      onTap: o == null ? null : () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ComparePage(m))),
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 5),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: K.panel, borderRadius: BorderRadius.circular(16)),
        child: Row(children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(
              width: 64,
              height: 64,
              child: ListenableBuilder(
                listenable: Thumbs.changed,
                builder: (_, __) {
                  final im = Thumbs.get(m['uri'], true, 0, 220);
                  return im == null ? const ColoredBox(color: K.card) : RawImage(image: im, fit: BoxFit.cover);
                },
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${m['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              Text(o == null ? (m['bad'] == true ? 'Could not read this photo' : kb(m['was'] as num)) : '${kb(m['was'] as num)}  →  ${kb(o['bytes'] as num)}', style: TextStyle(color: o == null ? K.dim : K.gold, fontWeight: FontWeight.w600)),
              const SizedBox(height: 2),
              Text(o == null ? '${m['w']} × ${m['h']}' : '${o['w']} × ${o['h']}${(o['like'] as num) < 0.9 ? '   some detail is lost' : ''}', style: const TextStyle(color: K.dim, fontSize: 12)),
            ]),
          ),
          if (o == null && m['bad'] != true) const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: K.gold)),
          IconButton(
            tooltip: 'Remove',
            onPressed: () => setState(() => l.remove(m)),
            icon: const Icon(Icons.close_rounded, size: 20, color: K.dim),
          ),
        ]),
      ),
    );
  }
}

/// The new photo at full size; hold to see the one before.
class ComparePage extends StatefulWidget {
  final Map m;
  const ComparePage(this.m, {super.key});
  @override
  State<ComparePage> createState() => _ComparePageState();
}

class _ComparePageState extends State<ComparePage> {
  bool old = false;
  @override
  Widget build(BuildContext context) {
    final o = widget.m['out'] as Map;
    return Scaffold(
      appBar: AppBar(backgroundColor: K.bg, title: Text(old ? 'Before   ${kb(widget.m['was'] as num)}' : 'After   ${kb(o['bytes'] as num)}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600))),
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: InteractiveViewer(
              maxScale: 8,
              child: Center(
                child: ListenableBuilder(
                  listenable: Thumbs.changed,
                  builder: (_, __) {
                    final im = Thumbs.get(widget.m['uri'], true, 0, 2400);
                    return AspectRatio(
                      aspectRatio: (o['w'] as num) / (o['h'] as num),
                      child: old ? (im == null ? const SizedBox() : RawImage(image: im, fit: BoxFit.fill)) : Image.file(File(o['path']), fit: BoxFit.fill, gaplessPlayback: true),
                    );
                  },
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Listener(
              onPointerDown: (_) => setState(() => old = true),
              onPointerUp: (_) => setState(() => old = false),
              onPointerCancel: (_) => setState(() => old = false),
              child: Container(
                height: 54,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: old ? K.gold : K.card, borderRadius: BorderRadius.circular(16)),
                child: Text('Hold to see the original', style: TextStyle(color: old ? K.ink : K.text, fontWeight: FontWeight.w600)),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

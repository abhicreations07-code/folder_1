import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'engine.dart';
import 'models.dart';
import 'sfx.dart';
import 'tunes.dart';
import 'ui.dart';

/// The person's own sounds, kept for every project, and the favourites.
class Library {
  static File get _f => File('${Engine.dir}/library.json');
  static List<Map> mine = [];
  static Set<String> loved = {};
  static List<Map> rings = []; // finished ringtones: path, name, ms
  static List<Map> takes = []; // finished recordings and studio work
  static bool _read = false;

  static void load() {
    if (_read) return;
    _read = true;
    try {
      final j = jsonDecode(_f.readAsStringSync());
      mine = [for (final m in j['mine']) m as Map];
      loved = {for (final x in j['loved']) x as String};
      rings = [for (final m in j['rings'] ?? []) m as Map];
      takes = [for (final m in j['takes'] ?? []) m as Map];
    } catch (_) {}
  }

  static void keep() => _save();
  static void _save() => _f.writeAsStringSync(jsonEncode({'mine': mine, 'loved': loved.toList(), 'rings': rings, 'takes': takes}));

  static void add(Map m) {
    load();
    mine.removeWhere((x) => x['uri'] == m['uri']);
    mine.insert(0, {'uri': m['uri'], 'name': m['name'], 'srcMs': m['srcMs'], 'type': m['type'], 'hasAudio': true});
    _save();
  }

  static void remove(String uri) {
    mine.removeWhere((x) => x['uri'] == uri);
    _save();
  }

  static void love(String id) {
    loved.contains(id) ? loved.remove(id) : loved.add(id);
    _save();
  }

  /// A file inside the app that the video engine can open.
  static Future<String> file(String asset) async {
    final f = File('${Engine.dir}/media/${asset.split('/').last}');
    final b = await rootBundle.load(asset);
    if (!f.existsSync() || f.lengthSync() != b.lengthInBytes) {
      f.parent.createSync(recursive: true);
      f.writeAsBytesSync(b.buffer.asUint8List(b.offsetInBytes, b.lengthInBytes));
    }
    return Uri.file(f.path).toString();
  }

  static Future<Map> tune(String id) async {
    final fx = sfx.any((t) => t.id == id);
    final t = (fx ? sfx : tunes).firstWhere((t) => t.id == id);
    return {'uri': await file('assets/${fx ? 'sfx' : 'music'}/$id.m4a'), 'name': t.name, 'srcMs': t.ms, 'type': 'audio', 'hasAudio': true, 'sfx': fx};
  }
}

/// Choose music: own files, ready tunes, sound effects. Returns the chosen sound with its cut.
class MusicPage extends StatefulWidget {
  const MusicPage({super.key});
  @override
  State<MusicPage> createState() => _MusicPageState();
}

class _MusicPageState extends State<MusicPage> {
  late String tab = Library.mine.isEmpty ? 'All' : 'My music';
  String playing = '';
  late final StreamSubscription sub;

  @override
  void initState() {
    super.initState();
    Library.load();
    if (Library.mine.isNotEmpty) tab = 'My music';
    sub = Engine.events.listen((e) {
      if (e['ev'] == 'hearEnd' && mounted) setState(() => playing = '');
    });
  }

  @override
  void dispose() {
    sub.cancel();
    Engine.hearStop();
    super.dispose();
  }

  Future<void> _hear(String id, Future<Map> Function() m) async {
    if (playing == id) {
      Engine.hearStop();
      return setState(() => playing = '');
    }
    setState(() => playing = id);
    final x = await m();
    if (mounted && playing == id) Engine.hear(x['uri'], 0, x['srcMs']);
  }

  Future<void> _use(Map m, {bool trim = false}) async {
    Engine.hearStop();
    setState(() => playing = '');
    if (trim) {
      final r = await Navigator.of(context).push<Map>(MaterialPageRoute(builder: (_) => TrimPage(m)));
      if (r == null) return;
      m = r;
    }
    if (mounted) Navigator.of(context).pop([m]);
  }

  Future<void> _import() async {
    final l = (await Engine.pick('audio')).where((m) => m['hasAudio'] != false).toList();
    if (l.isEmpty || !mounted) return;
    for (final m in l.reversed) {
      Library.add(m);
    }
    setState(() => tab = 'My music');
    if (l.length == 1) await _use(l.first, trim: true);
  }

  @override
  Widget build(BuildContext context) {
    final groups = ['My music', '❤ Favourites', 'All', ...{for (final t in tunes) t.group}, 'Sound effects'];
    final rows = <Widget>[];
    void tune(Tune t) => rows.add(_row(t.id, t.name, '${t.group}   ${mmss(t.ms)}', () => Library.tune(t.id)));
    switch (tab) {
      case 'My music':
        for (final m in Library.mine) {
          rows.add(_row(m['uri'], m['name'], mmss(m['srcMs'] as num), () async => m, mine: true));
        }
      case '❤ Favourites':
        for (final t in [...tunes, ...sfx]) {
          if (Library.loved.contains(t.id)) tune(t);
        }
        for (final m in Library.mine) {
          if (Library.loved.contains(m['uri'])) rows.add(_row(m['uri'], m['name'], mmss(m['srcMs'] as num), () async => m, mine: true));
        }
      case 'Sound effects':
        sfx.forEach(tune);
      default:
        for (final t in tunes) {
          if (tab == 'All' || t.group == tab) tune(t);
        }
    }
    return Scaffold(
      appBar: AppBar(backgroundColor: K.bg, title: const Text('Music', style: TextStyle(fontWeight: FontWeight.w600))),
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton.icon(
                onPressed: _import,
                style: FilledButton.styleFrom(backgroundColor: K.gold, foregroundColor: K.ink, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                icon: const Icon(Icons.upload_rounded),
                label: const Text('Upload from phone', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              ),
            ),
          ),
          SizedBox(
            height: 40,
            child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 14), children: [for (final g in groups) Pill(g, tab == g, () => setState(() => tab = g))]),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: rows.isEmpty
                ? Center(child: Text(tab == 'My music' ? 'Sounds you upload or record are kept here.' : 'Tap the heart on a tune you like.', style: const TextStyle(color: K.dim)))
                : ListView(padding: const EdgeInsets.fromLTRB(10, 0, 10, 20), children: rows),
          ),
        ]),
      ),
    );
  }

  Widget _row(String id, String name, String sub, Future<Map> Function() m, {bool mine = false}) {
    final on = playing == id, love = Library.loved.contains(id);
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(color: on ? const Color(0xFF2C2C30) : K.panel, borderRadius: BorderRadius.circular(14)),
      child: Row(children: [
        IconButton(iconSize: 40, onPressed: () => _hear(id, m), tooltip: on ? 'Stop' : 'Listen', icon: Icon(on ? Icons.pause_circle_filled_rounded : Icons.play_circle_fill_rounded, color: K.gold)),
        Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _hear(id, m),
            onLongPress: !mine
                ? null
                : () async {
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (c) => AlertDialog(
                        backgroundColor: K.panel,
                        title: const Text('Remove from My music?'),
                        content: const Text('The file stays on your phone.'),
                        actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Keep')), TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Remove', style: TextStyle(color: K.red)))],
                      ),
                    );
                    if (ok == true) setState(() => Library.remove(id));
                  },
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600)),
              const SizedBox(height: 2),
              Text(sub, style: const TextStyle(fontSize: 12, color: K.dim)),
            ]),
          ),
        ),
        IconButton(tooltip: 'Favourite', onPressed: () => setState(() => Library.love(id)), icon: Icon(love ? Icons.favorite_rounded : Icons.favorite_border_rounded, color: love ? K.red : K.dim, size: 22)),
        IconButton(tooltip: 'Trim', onPressed: () async => _use(await m(), trim: true), icon: const Icon(Icons.content_cut_rounded, size: 20)),
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: IconButton.filled(tooltip: 'Add', style: IconButton.styleFrom(backgroundColor: K.gold, foregroundColor: K.ink), onPressed: () async => _use(await m()), icon: const Icon(Icons.add_rounded)),
        ),
      ]),
    );
  }
}

/// Keep only a part of a sound: drag the two gold edges, or the middle.
class TrimPage extends StatefulWidget {
  final Map m;
  const TrimPage(this.m, {super.key});
  @override
  State<TrimPage> createState() => _TrimPageState();
}

class _TrimPageState extends State<TrimPage> {
  late final int len = (widget.m['srcMs'] as num).toInt();
  late double a = 0, b = len.toDouble();
  bool on = false;
  late final StreamSubscription sub = Engine.events.listen((e) {
    if (e['ev'] == 'hearEnd' && mounted) setState(() => on = false);
  });
  int grab = 0;

  @override
  void initState() {
    super.initState();
    sub;
  }

  @override
  void dispose() {
    sub.cancel();
    Engine.hearStop();
    super.dispose();
  }

  void _play() {
    on ? Engine.hearStop() : Engine.hear(widget.m['uri'], a.round(), b.round());
    setState(() => on = !on);
  }

  void _nudge(bool left, double d) => setState(() {
        left ? a = (a + d).clamp(0, b - 500) : b = (b + d).clamp(a + 500, len.toDouble());
        _stop();
      });
  void _stop() {
    if (on) Engine.hearStop();
    on = false;
  }

  @override
  Widget build(BuildContext context) {
    Widget side(String t, double v, bool left) => Column(children: [
          Text(t, style: const TextStyle(color: K.dim, fontSize: 12.5)),
          const SizedBox(height: 4),
          Row(children: [
            IconButton(tooltip: 'Earlier', onPressed: () => _nudge(left, -100), icon: const Icon(Icons.remove_rounded)),
            Text('${mmss(v)}.${(v % 1000 ~/ 100)}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, fontFeatures: [FontFeature.tabularFigures()])),
            IconButton(tooltip: 'Later', onPressed: () => _nudge(left, 100), icon: const Icon(Icons.add_rounded)),
          ]),
        ]);
    return Scaffold(
      appBar: AppBar(backgroundColor: K.bg, title: const Text('Trim audio', style: TextStyle(fontWeight: FontWeight.w600))),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(children: [
            Text('${widget.m['name']}', maxLines: 2, textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
            const Spacer(),
            LayoutBuilder(builder: (c, box) {
              final w = box.maxWidth;
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onHorizontalDragStart: (d) {
                  final x = d.localPosition.dx, xa = a / len * w, xb = b / len * w;
                  grab = (x - xa).abs() < 34 && (x - xa).abs() <= (x - xb).abs() ? 1 : ((x - xb).abs() < 34 ? 2 : (x > xa && x < xb ? 3 : 0));
                  _stop();
                },
                onHorizontalDragUpdate: (d) => setState(() {
                  final m = d.delta.dx / w * len;
                  if (grab == 1) a = (a + m).clamp(0, b - 500);
                  if (grab == 2) b = (b + m).clamp(a + 500, len.toDouble());
                  if (grab == 3) {
                    final k = m.clamp(-a, len - b);
                    a += k;
                    b += k;
                  }
                }),
                child: ListenableBuilder(listenable: Thumbs.changed, builder: (_, __) => CustomPaint(size: Size(w, 150), painter: _Cut(Waves.get(widget.m['uri']), a / len, b / len))),
              );
            }),
            const SizedBox(height: 18),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [side('Start', a, true), side('End', b, false)]),
            const SizedBox(height: 10),
            Text('Length  ${mmss(b - a)}', style: const TextStyle(color: K.gold, fontWeight: FontWeight.w600)),
            const Spacer(),
            Row(children: [
              Expanded(child: SizedBox(height: 54, child: OutlinedButton.icon(onPressed: _play, icon: Icon(on ? Icons.pause_rounded : Icons.play_arrow_rounded), label: Text(on ? 'Stop' : 'Listen')))),
              const SizedBox(width: 12),
              Expanded(
                child: SizedBox(
                  height: 54,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: K.gold, foregroundColor: K.ink),
                    onPressed: () => Navigator.of(context).pop({...widget.m, 'inMs': a.round(), 'outMs': b.round()}),
                    icon: const Icon(Icons.check_rounded),
                    label: const Text('Use this', style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ),
              ),
            ]),
          ]),
        ),
      ),
    );
  }
}

class _Cut extends CustomPainter {
  final Uint8List? w;
  final double a, b;
  _Cut(this.w, this.a, this.b);
  @override
  void paint(Canvas c, Size s) {
    c.drawRRect(RRect.fromRectAndRadius(Offset.zero & s, const Radius.circular(14)), Paint()..color = K.panel);
    final p = Paint()
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    for (var x = 3.0; x < s.width; x += 4.5) {
      var m = 12;
      if (w != null && w!.isNotEmpty) {
        final i = (x / s.width * w!.length).floor(), n = math.max(1, (4.5 / s.width * w!.length).ceil());
        m = 0;
        for (var k = i; k < math.min(w!.length, i + n); k++) {
          m = math.max(m, w![k]);
        }
      }
      final h = math.max(2.0, m / 255 * s.height * 0.42), f = x / s.width;
      p.color = f >= a && f <= b ? const Color(0xFF43D6C5) : const Color(0xFF3A3F4C);
      c.drawLine(Offset(x, s.height / 2 - h), Offset(x, s.height / 2 + h), p);
    }
    final r = Rect.fromLTRB(a * s.width, 0, b * s.width, s.height);
    c.drawRRect(
        RRect.fromRectAndRadius(r.deflate(1.5), const Radius.circular(12)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = K.gold);
    for (final x in [r.left + 7, r.right - 7]) {
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(x, s.height / 2), width: 14, height: s.height), const Radius.circular(7)), Paint()..color = K.gold);
      c.drawLine(
          Offset(x, s.height * 0.4),
          Offset(x, s.height * 0.6),
          Paint()
            ..color = K.ink
            ..strokeWidth = 2.5);
    }
  }

  @override
  bool shouldRepaint(_Cut o) => true;
}

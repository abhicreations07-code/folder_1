import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'engine.dart';
import 'library.dart';
import 'models.dart';
import 'ui.dart';

String _base(String n) {
  final i = n.lastIndexOf('.');
  final s = (i > 0 ? n.substring(0, i) : n).replaceAll(RegExp(r'[\\/:*?"<>|\n]'), ' ').trim();
  return s.isEmpty ? 'Sound' : (s.length > 60 ? s.substring(0, 60) : s);
}

String _t(num ms) => '${mmss(ms)}.${(ms % 1000 ~/ 100)}';

/// The start page of the audio studio and of the ringtone maker, with everything made so far.
class SoundsPage extends StatefulWidget {
  final bool ring;
  const SoundsPage({super.key, required this.ring});
  @override
  State<SoundsPage> createState() => SoundsPageState();
}

class SoundsPageState extends State<SoundsPage> {
  String on = '', busy = '';
  int secs = 30;
  late final StreamSubscription sub;
  List<Map> get list => widget.ring ? Library.rings : Library.takes;

  @override
  void initState() {
    super.initState();
    Library.load();
    list.removeWhere((m) => !File(m['path']).existsSync());
    sub = Engine.events.listen((e) {
      if (e['ev'] == 'hearEnd' && mounted) setState(() => on = '');
    });
  }

  @override
  void dispose() {
    sub.cancel();
    Engine.hearStop();
    super.dispose();
  }

  void _quiet() {
    Engine.hearStop();
    setState(() => on = '');
  }

  Future<void> _source(void Function(Map) f) => choose(context, 'Choose a song', [
        (Icons.folder_open_rounded, 'From phone', 'Any song or video', () async {
          final l = await Engine.pick('audio');
          final m = l.where((m) => m['hasAudio'] != false).firstOrNull;
          if (m != null && mounted) {
            Library.add(m);
            f(m);
          }
        }),
        (Icons.library_music_rounded, 'From ProCut', 'My music and ready tunes', () async {
          final l = await Navigator.of(context).push<List<Map>>(MaterialPageRoute(builder: (_) => const MusicPage()));
          if (l != null && l.isNotEmpty && mounted) f(l.first);
        }),
      ]);

  /// Finds the parts that suit a ringtone, cuts them all and keeps them.
  Future<int> auto(Map m) async {
    _quiet();
    setState(() => busy = 'Listening to the song');
    var n = 0;
    try {
      final l = await Engine.sParts(m['uri'], secs * 1000, 6);
      final name = _base('${m['name']}');
      final dir = Directory('${Engine.dir}/rings')..createSync(recursive: true);
      for (final x in l) {
        if (!mounted) break;
        setState(() => busy = 'Making ringtone ${n + 1} of ${l.length}');
        final path = '${dir.path}/${newId()}.mp3';
        await Engine.sSave({'uri': m['uri'], 'segs': [[x['from'], x['to'], false]], 'fadeIn': 40, 'fadeOut': 1200, 'even': true}, path, 256);
        n++;
        Library.rings.insert(n - 1, {'path': path, 'name': l.length == 1 ? name : '$name $n', 'ms': (x['to'] as num) - (x['from'] as num), 'note': 'from ${mmss(x['from'] as num)}', 'src': m['uri'], 'srcMs': m['srcMs'], 'from': x['from'], 'to': x['to']});
        Library.keep();
      }
      if (mounted) toast(context, n == 1 ? '1 ringtone made.' : '$n ringtones made.');
    } catch (e) {
      debugPrint('auto ring $e');
      if (mounted) toast(context, 'This file could not be read.');
    }
    if (mounted) setState(() => busy = '');
    return n;
  }

  Future<void> _edit(Map m, {String preset = '', List<num>? cut}) async {
    _quiet();
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => StudioPage(m, ring: widget.ring, preset: preset, cut: cut)));
    if (mounted) setState(() {});
  }

  Future<void> _record() async {
    _quiet();
    final m = await Navigator.of(context).push<Map>(MaterialPageRoute(builder: (_) => const RecordPage()));
    if (m != null && mounted) await _edit(m, preset: widget.ring ? 'Studio voice' : (m['bed'] != null ? 'Singer' : 'Studio voice'));
  }

  void _menu(Map m) {
    final f = File(m['path']);
    choose(context, '${m['name']}', [
      if (widget.ring) ...ringActions(context, f, '${m['name']}', m),
      if (!widget.ring) (Icons.download_rounded, 'Save to phone', 'Music folder', () => toPhone(context, f, '${m['name']}', 'music')),
      (Icons.share_rounded, 'Share', 'WhatsApp and others', () => shareSound(context, f, '${m['name']}', widget.ring ? 'ring' : 'music')),
      (Icons.tune_rounded, 'Edit', 'Cut again, volume, effects', () async {
        if (m['src'] != null) {
          await _edit({'uri': m['src'], 'name': m['name'], 'srcMs': m['srcMs']}, cut: [m['from'], m['to']]);
        } else {
          await _edit({'uri': Uri.file(f.path).toString(), 'name': m['name'], 'srcMs': m['ms']});
        }
      }),
      (Icons.delete_outline_rounded, 'Delete', '', () {
        _quiet();
        if (f.existsSync()) f.deleteSync();
        setState(() => list.remove(m));
        Library.keep();
      }),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final ring = widget.ring;
    return Scaffold(
      appBar: AppBar(backgroundColor: K.bg, title: Text(ring ? 'Ringtone maker' : 'Audio studio', style: const TextStyle(fontWeight: FontWeight.w600))),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 30), children: [
          if (busy.isNotEmpty)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(color: K.panel, borderRadius: BorderRadius.circular(18)),
              child: Column(children: [Text(busy, style: const TextStyle(fontWeight: FontWeight.w600)), const SizedBox(height: 14), const LinearProgressIndicator(color: K.gold, backgroundColor: K.line)]),
            )
          else if (ring) ...[
            Gold(Icons.auto_awesome_rounded, 'Make ringtones from a song', () => _source(auto)),
            const SizedBox(height: 10),
            Row(children: [const Text('Length', style: TextStyle(color: K.dim)), const SizedBox(width: 14), for (final s in [15, 20, 30, 40]) Pill('$s s', secs == s, () => setState(() => secs = s))]),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(child: _side(Icons.content_cut_rounded, 'Cut by hand', () => _source((m) => _edit(m)))),
              const SizedBox(width: 10),
              Expanded(child: _side(Icons.mic_rounded, 'Record voice', _record)),
            ]),
          ] else ...[
            Gold(Icons.mic_rounded, 'Record', _record),
            const SizedBox(height: 10),
            _side(Icons.folder_open_rounded, 'Open a sound or video', () => _source((m) => _edit(m))),
          ],
          const SizedBox(height: 26),
          Text(ring ? 'My ringtones' : 'My recordings', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          if (list.isEmpty)
            Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(ring ? 'Choose a song. Its best parts are found and cut, and kept here.' : 'Sounds you finish are kept here.', style: const TextStyle(color: K.dim, height: 1.4))),
          for (final m in list)
            Container(
              margin: const EdgeInsets.symmetric(vertical: 4),
              decoration: BoxDecoration(color: on == m['path'] ? const Color(0xFF2A2415) : K.panel, borderRadius: BorderRadius.circular(14)),
              child: Row(children: [
                IconButton(
                  iconSize: 40,
                  tooltip: on == m['path'] ? 'Stop' : 'Listen',
                  onPressed: () {
                    if (on == m['path']) return _quiet();
                    Engine.hear(Uri.file(m['path']).toString(), 0, (m['ms'] as num).toInt());
                    setState(() => on = m['path']);
                  },
                  icon: Icon(on == m['path'] ? Icons.pause_circle_filled_rounded : Icons.play_circle_fill_rounded, color: K.gold),
                ),
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _menu(m),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${m['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 2),
                      Text([mmss(m['ms'] as num), '${m['path']}'.split('.').last.toUpperCase(), if (m['note'] != null) m['note']].join('   '), style: const TextStyle(fontSize: 12, color: K.dim)),
                    ]),
                  ),
                ),
                if (ring)
                  TextButton(
                    onPressed: () => choose(context, '${m['name']}', ringActions(context, File(m['path']), '${m['name']}', m)),
                    style: TextButton.styleFrom(foregroundColor: K.gold, minimumSize: const Size(56, 48)),
                    child: const Text('Set', style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                IconButton(onPressed: () => _menu(m), tooltip: 'More', icon: const Icon(Icons.more_vert_rounded, color: K.dim)),
              ]),
            ),
        ]),
      ),
    );
  }

  Widget _side(IconData i, String t, VoidCallback f) => SizedBox(
        height: 52,
        width: double.infinity,
        child: FilledButton.icon(
          onPressed: f,
          style: FilledButton.styleFrom(backgroundColor: K.card, foregroundColor: K.text, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)), padding: const EdgeInsets.symmetric(horizontal: 10)),
          icon: Icon(i, size: 20, color: K.gold),
          label: Text(t, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
        ),
      );
}

// ---- what can be done with a finished sound ----

/// The copy in the phone's own folders; made once for each place.
Future<String?> toPhone(BuildContext c, File f, String name, String place, {bool say = true}) async {
  try {
    final u = await Engine.sPhone(f.path, _base('$name.x'), place);
    if (say && c.mounted) toast(c, place == 'music' ? 'Saved in Music, folder ProCut.' : 'Saved in your phone\'s ringtones.');
    return u;
  } catch (_) {
    if (c.mounted) toast(c, 'Could not save. Check that the phone has free space.');
    return null;
  }
}

Future<void> shareSound(BuildContext c, File f, String name, String place) async {
  final u = await toPhone(c, f, name, place, say: false);
  if (u != null) await Engine.shareAll([u], 'audio/*');
}

Future<bool> setRing(BuildContext c, File f, String name, String place) async {
  if (!await Engine.sCanSet()) {
    if (!c.mounted) return false;
    final ok = await showDialog<bool>(
      context: c,
      builder: (d) => AlertDialog(
        backgroundColor: K.panel,
        title: const Text('Allow ProCut to set ringtones'),
        content: const Text('Turn on "Allow modifying system settings" on the next page, then come back.'),
        actions: [TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Not now')), TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('Open settings'))],
      ),
    );
    if (ok != true) return false;
    await Engine.sAskSet();
    // back from the settings page
    await Future.delayed(const Duration(seconds: 1));
    while (WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      await Future.delayed(const Duration(milliseconds: 300));
    }
    if (!await Engine.sCanSet()) {
      if (c.mounted) toast(c, 'Not allowed yet, so the ringtone was not changed.');
      return false;
    }
  }
  if (!c.mounted) return false;
  final u = await toPhone(c, f, name, place, say: false);
  if (u == null) return false;
  try {
    await Engine.sSetRing(u, place);
    if (c.mounted) toast(c, switch (place) { 'note' => 'Set as notification sound.', 'alarm' => 'Set as alarm sound.', _ => 'Set as your ringtone.' });
    return true;
  } catch (_) {
    if (c.mounted) toast(c, 'The phone did not accept it. It is saved in your ringtones; choose it in phone settings.');
    return false;
  }
}

List<(IconData, String, String, VoidCallback)> ringActions(BuildContext c, File f, String name, Map m) => [
      (Icons.ring_volume_rounded, 'Set as ringtone', 'For all calls', () => setRing(c, f, name, 'ring')),
      (Icons.person_rounded, 'For one person', 'Only when that contact calls', () async {
        final u = await toPhone(c, f, name, 'ring', say: false);
        if (u == null) return;
        try {
          final who = await Engine.sPerson(u);
          if (who != null && c.mounted) toast(c, 'Set for $who.');
        } catch (_) {
          if (c.mounted) toast(c, 'This contact could not be changed.');
        }
      }),
      (Icons.notifications_rounded, 'Set as notification', '', () => setRing(c, f, name, 'note')),
      (Icons.alarm_rounded, 'Set as alarm', '', () => setRing(c, f, name, 'alarm')),
      (Icons.download_rounded, 'Save to phone', 'Ringtones folder', () => toPhone(c, f, name, 'ring')),
    ];

// ---- recorder ----

class RecordPage extends StatefulWidget {
  const RecordPage({super.key});
  @override
  State<RecordPage> createState() => RecordPageState();
}

class RecordPageState extends State<RecordPage> {
  final bars = <double>[];
  String step = 'idle', mic = '';
  int ms = 0;
  double level = 0, hold = 0;
  Map? song;
  late final StreamSubscription sub;

  @override
  void initState() {
    super.initState();
    Engine.mic().then((m) {
      if (mounted) setState(() => mic = m);
    }).catchError((_) {});
    sub = Engine.events.listen((e) {
      if (e['ev'] != 'recLevel' || !mounted) return;
      setState(() {
        ms = (e['ms'] as num).toInt();
        level = (e['v'] as num).toDouble();
        hold = math.max(level, hold * 0.96);
        if (step == 'on') bars.add(level);
      });
    });
  }

  @override
  void dispose() {
    sub.cancel();
    if (step != 'idle' && step != 'done') Engine.sRecStop();
    Engine.hearStop();
    super.dispose();
  }

  Future<void> go() async {
    if (step == 'idle') {
      if (!await Engine.sRec()) {
        if (mounted) toast(context, 'Allow the microphone to record.');
        return;
      }
      if (song != null) Engine.hear(song!['uri'], ((song!['inMs'] ?? 0) as num).toInt(), ((song!['outMs'] ?? song!['srcMs']) as num).toInt());
      if (mounted) setState(() => step = 'on');
    } else {
      final p = step == 'on';
      Engine.sRecPause(p);
      setState(() => step = p ? 'pause' : 'on');
    }
  }

  Future<void> stop() async {
    setState(() => step = 'done');
    Engine.hearStop();
    final u = await Engine.sRecStop();
    final m = u == null ? null : await Engine.probe(u);
    if (!mounted) return;
    if (m == null) {
      setState(() => step = 'idle');
      return toast(context, 'Too short. Record again.');
    }
    final d = DateTime.now();
    final v = <String, dynamic>{...m, 'name': 'Recording ${d.day}-${d.month} ${d.hour}.${d.minute.toString().padLeft(2, '0')}'};
    Library.add(v);
    if (song != null) {
      v['bed'] = song!['uri'];
      v['bedName'] = song!['name'];
      num at = (song!['inMs'] ?? 0) as num;
      // when the microphone heard the song, its exact place is known
      try {
        final r = await Engine.sSync(v['uri'], 0, (v['srcMs'] as num).toInt(), song!['uri']);
        if (r != null && (r['sure'] as num) >= 8 && (r['songMs'] as num) >= 0) at = r['songMs'] as num;
      } catch (_) {}
      v['bedAt'] = at;
    }
    if (mounted) Navigator.of(context).pop(v);
  }

  @override
  Widget build(BuildContext context) {
    final on = step == 'on';
    return Scaffold(
      appBar: AppBar(backgroundColor: K.bg, title: const Text('Record', style: TextStyle(fontWeight: FontWeight.w600))),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 26),
          child: Column(children: [
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Icon(Icons.mic_external_on_rounded, size: 17, color: K.dim),
              const SizedBox(width: 7),
              Flexible(child: Text('$mic   48 kHz', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: K.dim, fontSize: 13))),
            ]),
            const Spacer(),
            Text(_t(ms), style: const TextStyle(fontSize: 54, fontWeight: FontWeight.w700, fontFeatures: [FontFeature.tabularFigures()])),
            const SizedBox(height: 24),
            SizedBox(height: 150, width: double.infinity, child: CustomPaint(painter: _Bars(bars, bars.length))),
            const SizedBox(height: 20),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(value: math.sqrt(level.clamp(0, 1)), minHeight: 10, backgroundColor: K.card, color: hold > 0.97 ? K.red : hold > 0.75 ? K.gold : K.teal),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 20,
              child: Text(step == 'idle' || step == 'done' ? '' : hold > 0.97 ? 'Too loud. Move back a little.' : hold < 0.03 ? 'Very quiet. Come closer.' : 'Good level', style: TextStyle(color: hold > 0.97 ? K.red : K.dim)),
            ),
            const Spacer(),
            if (step == 'idle')
              TextButton.icon(
                onPressed: () async {
                  final l = await Navigator.of(context).push<List<Map>>(MaterialPageRoute(builder: (_) => const MusicPage()));
                  if (l != null && l.isNotEmpty && mounted) setState(() => song = l.first);
                },
                icon: const Icon(Icons.music_note_rounded, color: K.gold),
                label: Text(song == null ? 'Sing with music (use earphones)' : '${song!['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: K.text)),
              )
            else
              const SizedBox(height: 48),
            const SizedBox(height: 14),
            if (step == 'done')
              const SizedBox(height: 84, child: Center(child: CircularProgressIndicator(color: K.gold)))
            else
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Semantics(
                  button: true,
                  label: step == 'idle' ? 'Record' : on ? 'Pause' : 'Go on',
                  child: GestureDetector(
                    onTap: go,
                    child: Container(
                      width: 84,
                      height: 84,
                      decoration: BoxDecoration(shape: BoxShape.circle, color: step == 'idle' ? K.red : K.card, border: Border.all(color: const Color(0x44FFFFFF), width: 4)),
                      child: Icon(step == 'idle' ? Icons.mic_rounded : on ? Icons.pause_rounded : Icons.fiber_manual_record_rounded, size: 40, color: step == 'pause' ? K.red : Colors.white),
                    ),
                  ),
                ),
                if (step != 'idle') ...[const SizedBox(width: 26), SizedBox(width: 150, child: Gold(Icons.check_rounded, 'Finish', stop))],
              ]),
          ]),
        ),
      ),
    );
  }
}

class _Bars extends CustomPainter {
  final List<double> l;
  final int n;
  _Bars(this.l, this.n);
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()
      ..color = K.gold
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    final k = (s.width / 5).floor(), from = math.max(0, n - k);
    c.drawLine(Offset(0, s.height / 2), Offset(s.width, s.height / 2), Paint()..color = K.line);
    for (var i = from; i < n; i++) {
      final h = math.max(1.5, math.sqrt(l[i].clamp(0, 1)) * s.height * 0.48), x = s.width - (n - i) * 5.0 + 2;
      c.drawLine(Offset(x, s.height / 2 - h), Offset(x, s.height / 2 + h), p);
    }
  }

  @override
  bool shouldRepaint(_Bars o) => o.n != n;
}

// ---- studio ----

/// One-tap sounds: name, icon, settings.
const presets = <(String, IconData, Map<String, Object>)>[
  ('Original', Icons.restore_rounded, {}),
  ('Studio voice', Icons.mic_external_on_rounded, {'nr': 0.8, 'gate': 0.22, 'low': true, 'eq': [0, 0, 0, -2.5, -1.0, 0, 1.5, 3.0, 2.5, 1.0], 'press': 0.45, 'room': 0.04, 'roomSize': 0.2, 'even': true}),
  ('Podcast', Icons.podcasts_rounded, {'nr': 0.9, 'gate': 0.4, 'low': true, 'eq': [0, 0, 2.5, -2.0, -1.5, 0, 1.5, 2.5, 1.0, 0], 'press': 0.65, 'even': true}),
  ('Singer', Icons.music_note_rounded, {'nr': 0.6, 'gate': 0.12, 'low': true, 'eq': [0, 0, 0, -1.5, -1.0, 0, 1.0, 3.0, 3.0, 2.0], 'press': 0.5, 'room': 0.24, 'roomSize': 0.6, 'echo': 0.1, 'echoMs': 320, 'even': true}),
  ('Noise off', Icons.noise_aware_rounded, {'nr': 1.0, 'gate': 0.35, 'low': true}),
  ('Loud', Icons.volume_up_rounded, {'press': 0.75, 'even': true, 'gain': 1.25}),
  ('Bass', Icons.speaker_rounded, {'eq': [6, 7, 5, 1.5, 0, 0, 0, 1, 1.5, 1], 'gain': 0.85, 'even': true}),
  ('Hall', Icons.account_balance_rounded, {'room': 0.55, 'roomSize': 0.85}),
  ('Echo', Icons.surround_sound_rounded, {'echo': 0.5, 'echoMs': 340}),
  ('Announcer', Icons.campaign_rounded, {'nr': 0.7, 'low': true, 'pitch': -1.5, 'eq': [0, 2, 4, 0, -1, 0, 2, 3, 1, 0], 'press': 0.7, 'room': 0.2, 'roomSize': 0.75, 'echo': 0.18, 'echoMs': 240, 'even': true}),
  ('Radio', Icons.radio_rounded, {'voice': 5}),
  ('Deep', Icons.south_rounded, {'pitch': -5.0}),
  ('Chipmunk', Icons.north_rounded, {'pitch': 7.0}),
  ('8D', Icons.spatial_audio_rounded, {'voice': 10}),
];

const _eqs = <(String, List<num>)>[
  ('Flat', [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]),
  ('Bass', [6, 7, 5, 1.5, 0, 0, 0, 1, 1.5, 1]),
  ('Voice', [-6, -4, -2, -2, 0, 2, 3, 4, 2, 0]),
  ('Bright', [0, 0, 0, 0, 0, 1, 2, 4, 5, 5]),
  ('Pop', [1, 3, 3, 1, -1, -1, 1, 2, 3, 3]),
  ('Folk drums', [4, 5, 3, -1, -1, 1, 2, 3, 2, 1]),
  ('Soft', [0, 1, 1, 0, 0, 0, -1, -3, -4, -5]),
];

class StudioPage extends StatefulWidget {
  final Map m;
  final bool ring;
  final String preset;
  final List<num>? cut;
  const StudioPage(this.m, {super.key, this.ring = false, this.preset = '', this.cut});
  @override
  State<StudioPage> createState() => StudioPageState();
}

class StudioPageState extends State<StudioPage> {
  Uint8List? wave; // one value for 10 ms
  String error = '';
  double len = 0; // the opened sound, ms
  List<List<num>> segs = []; // from, to, backwards (1)
  Map<String, dynamic> p = {};
  double a = 0, b = 0, head = 0; // on the edited sound, before speed
  double v0 = 0, v1 = 1; // the part of it that is on the screen
  bool on = false;
  String tab = 'Sounds', bedName = '';
  final undo = <String>[], redo = <String>[];
  late final StreamSubscription sub;

  double get total => segs.fold(0.0, (s, x) => s + (x[1] - x[0]));
  double get speed => ((p['speed'] ?? 1) as num).toDouble();
  double d(String k, [double x = 0]) => ((p[k] ?? x) as num).toDouble();

  @override
  void initState() {
    super.initState();
    sub = Engine.events.listen((e) {
      if (!mounted) return;
      if (e['ev'] == 'studioPos' && on) setState(() => head = ((widget.ring ? a : 0) + (e['ms'] as num) * speed).clamp(0, total));
      if (e['ev'] == 'studioEnd') setState(() => on = false);
      if (e['ev'] == 'studioError') {
        setState(() => on = false);
        toast(context, 'This sound could not be played.');
      }
    });
    _open();
  }

  Future<void> _open() async {
    try {
      final r = await Engine.sOpen(widget.m['uri']);
      if (!mounted) return;
      wave = r['wave'];
      len = (r['ms'] as num).toDouble();
      segs = [[0, len, 0]];
      a = ((widget.cut?[0] ?? widget.m['inMs'] ?? 0) as num).toDouble().clamp(0, math.max(0, len - 300));
      b = ((widget.cut?[1] ?? widget.m['outMs'] ?? (widget.ring ? math.min(len, 30000) : len)) as num).toDouble().clamp(a + math.min(300, len - a), len);
      head = a;
      v1 = len;
      if (widget.ring) p = {'fadeIn': 40, 'fadeOut': 1000, 'even': true};
      if (widget.preset.isNotEmpty) p = {...presets.firstWhere((x) => x.$1 == widget.preset).$3};
      if (widget.m['bed'] != null) {
        p.addAll({'bed': widget.m['bed'], 'bedVol': 0.55, 'bedAt': widget.m['bedAt'] ?? 0, 'duck': 0.15});
        bedName = '${widget.m['bedName']}';
      }
      setState(() {});
    } catch (e) {
      if (mounted) setState(() => error = 'This file has no sound that can be read.');
    }
  }

  @override
  void dispose() {
    sub.cancel();
    Engine.sStop();
    super.dispose();
  }

  // ---- the sound sent to the engine ----
  List<List<Object>> _cut(double x, double y) {
    final o = <List<Object>>[];
    var at = 0.0;
    for (final s in segs) {
      final l = (s[1] - s[0]).toDouble(), f = math.max(x, at) - at, t = math.min(y, at + l) - at;
      if (t > f) o.add(s[2] == 1 ? [s[1] - t, s[1] - f, true] : [s[0] + f, s[0] + t, false]);
      at += l;
    }
    return o;
  }

  Map<String, dynamic> get json => {...p, 'uri': widget.m['uri'], 'segs': widget.ring ? _cut(a, b) : _cut(0, total)};

  void _mark() {
    undo.add(jsonEncode({'s': segs, 'p': p, 'a': a, 'b': b}));
    if (undo.length > 60) undo.removeAt(0);
    redo.clear();
  }

  void _back(List<String> from, List<String> to) {
    if (from.isEmpty) return;
    to.add(jsonEncode({'s': segs, 'p': p, 'a': a, 'b': b}));
    final j = jsonDecode(from.removeLast());
    stop();
    setState(() {
      segs = [for (final x in j['s']) [for (final y in x) y as num]];
      p = Map<String, dynamic>.from(j['p']);
      a = (j['a'] as num).toDouble();
      b = (j['b'] as num).toDouble();
      _fit();
    });
  }

  void _fit() {
    head = head.clamp(0, total);
    v0 = v0.clamp(0, math.max(0, total - 200));
    v1 = v1.clamp(v0 + math.min(200, total), math.max(200, total));
  }

  /// A setting changed; while it plays, it is heard at once.
  void put(String k, Object? x, {bool mark = true}) {
    if (mark) _mark();
    setState(() => x == null ? p.remove(k) : p[k] = x);
    if (on) Engine.sSet(json);
  }

  void preset(Map<String, Object> m) {
    _mark();
    setState(() {
      final keep = {for (final k in ['bed', 'bedVol', 'bedAt', 'duck', 'fadeIn', 'fadeOut']) if (p[k] != null) k: p[k]};
      p = {...m, ...keep};
      if (widget.ring) p['even'] = true;
    });
    if (on) Engine.sSet(json);
  }

  void stop() {
    if (on) Engine.sStop();
    on = false;
  }

  void toggle() {
    if (on) {
      Engine.sStop();
      setState(() => on = false);
      return;
    }
    var h = head;
    if (widget.ring) {
      if (h < a || h > b - 60) h = a;
      Engine.sPlay(json, (h - a) / speed);
    } else {
      if (h > total - 60) h = 0;
      Engine.sPlay(json, h / speed);
    }
    setState(() {
      head = h;
      on = true;
    });
  }

  // ---- cutting ----
  void _segs(List<List<Object>> l, double na, double nb, double nh) {
    _mark();
    stop();
    setState(() {
      segs = [for (final s in l) [s[0] as num, s[1] as num, s[2] == true ? 1 : 0]];
      a = na.clamp(0, math.max(0, total - 100));
      b = nb.clamp(math.min(total, a + 100), total);
      head = nh;
      v0 = 0;
      v1 = total;
      _fit();
    });
  }

  void keep() => _segs(_cut(a, b), 0, b - a, 0);
  void cutOut() {
    if (b - a > total - 300) return toast(context, 'Choose a smaller part to remove.');
    final l = [..._cut(0, a), ..._cut(b, total)];
    _segs(l, 0, total, a);
  }

  void twice() => _segs([..._cut(0, b), ..._cut(a, b), ..._cut(b, total)], b, b + (b - a), b);
  void flip() => _segs([..._cut(0, a), for (final s in _cut(a, b).reversed) [s[0], s[1], s[2] != true], ..._cut(b, total)], a, b, a);
  void toFront() => _segs([..._cut(a, b), ..._cut(0, a), ..._cut(b, total)], 0, b - a, 0);

  @override
  Widget build(BuildContext context) {
    final ready = wave != null;
    return Scaffold(
      resizeToAvoidBottomInset: false,
      appBar: AppBar(
        backgroundColor: K.bg,
        title: Text(_base('${widget.m['name']}'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
        actions: [
          IconButton(tooltip: 'Undo', onPressed: undo.isEmpty ? null : () => _back(undo, redo), icon: const Icon(Icons.undo_rounded)),
          IconButton(tooltip: 'Redo', onPressed: redo.isEmpty ? null : () => _back(redo, undo), icon: const Icon(Icons.redo_rounded)),
          Padding(
            padding: const EdgeInsets.only(right: 12, left: 4),
            child: FilledButton(
              onPressed: ready ? save : null,
              style: FilledButton.styleFrom(backgroundColor: K.gold, foregroundColor: K.ink, minimumSize: const Size(72, 40)),
              child: const Text('Save', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: !ready
            ? Center(child: error.isEmpty ? const CircularProgressIndicator(color: K.gold) : Text(error, style: const TextStyle(color: K.dim)))
            : Column(children: [
                Expanded(child: Padding(padding: const EdgeInsets.fromLTRB(14, 6, 14, 0), child: _wave())),
                _times(),
                _transport(),
                SizedBox(
                  height: 40,
                  child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 14), children: [
                    for (final t in ['Sounds', 'Cut', 'Volume', 'Noise', 'Equaliser', 'Echo', 'Voice', 'Speed', 'Music']) Pill(t, tab == t, () => setState(() => tab = t)),
                  ]),
                ),
                SizedBox(height: 236, child: _panel()),
              ]),
      ),
    );
  }

  int grab = 0;
  double pinch = 0, z0 = 0, z1 = 0, zx = 0;

  Widget _wave() => LayoutBuilder(builder: (c, box) {
        final w = box.maxWidth;
        double x(double ms) => (ms - v0) / (v1 - v0) * w;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (e) {
            final t = v0 + e.localPosition.dx / w * (v1 - v0);
            final was = on;
            stop();
            setState(() => head = t.clamp(widget.ring ? a : 0, widget.ring ? b : total));
            if (was) toggle();
          },
          onScaleStart: (e) {
            final px = e.localFocalPoint.dx, da = (px - x(a)).abs(), db = (px - x(b)).abs();
            grab = e.pointerCount > 1 ? 0 : da < 30 && da <= db ? 1 : db < 30 ? 2 : 3;
            if (grab == 1 || grab == 2) {
              stop();
              _mark();
            }
            z0 = v0;
            z1 = v1;
            zx = px;
          },
          onScaleUpdate: (e) => setState(() {
            final px = e.localFocalPoint.dx;
            if (e.pointerCount > 1 || (e.scale - 1).abs() > 0.01) {
              // two fingers: closer or further, around the fingers
              final span = ((z1 - z0) / e.scale).clamp(math.min(400.0, total), total), mid = z0 + zx / w * (z1 - z0);
              v0 = (mid - px / w * span).clamp(0, total - span);
              v1 = v0 + span;
              grab = 0;
            } else if (grab == 1 || grab == 2) {
              final t = v0 + px / w * (v1 - v0);
              grab == 1 ? a = t.clamp(0, b - 100) : b = t.clamp(a + 100, total);
              head = grab == 1 ? a : math.max(a, b - 2500);
              HapticFeedback.selectionClick();
            } else if (grab == 3) {
              final m = e.focalPointDelta.dx / w * (v1 - v0), k = (-m).clamp(-v0, total - v1);
              v0 += k;
              v1 += k;
            }
          }),
          child: CustomPaint(size: Size(w, box.maxHeight), painter: _Studio(wave!, segs, v0, v1, a, b, head, total, widget.ring)),
        );
      });

  void _zoom(double k) => setState(() {
        final span = ((v1 - v0) * k).clamp(math.min(400.0, total), total), mid = k < 1 ? head.clamp(v0, v1) : (v0 + v1) / 2;
        v0 = (mid - span / 2).clamp(0, total - span);
        v1 = v0 + span;
      });

  Widget _times() {
    Widget side(String t, double v, void Function(double) f) => Row(mainAxisSize: MainAxisSize.min, children: [
          IconButton(tooltip: '$t earlier', visualDensity: VisualDensity.compact, onPressed: () => f(-50), icon: const Icon(Icons.remove_rounded, size: 20)),
          Column(mainAxisSize: MainAxisSize.min, children: [
            Text(t, style: const TextStyle(color: K.dim, fontSize: 11)),
            Text('${mmss(v)}.${(v % 1000 ~/ 10).toString().padLeft(2, '0')}', style: const TextStyle(fontWeight: FontWeight.w700, fontFeatures: [FontFeature.tabularFigures()])),
          ]),
          IconButton(tooltip: '$t later', visualDensity: VisualDensity.compact, onPressed: () => f(50), icon: const Icon(Icons.add_rounded, size: 20)),
        ]);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        side('Start', a, (x) => setState(() => a = (a + x).clamp(0, b - 100))),
        Column(mainAxisSize: MainAxisSize.min, children: [
          Text(widget.ring ? 'Ringtone' : 'Chosen', style: const TextStyle(color: K.dim, fontSize: 11)),
          Text(_t((b - a) / speed), style: const TextStyle(color: K.gold, fontWeight: FontWeight.w700)),
        ]),
        side('End', b, (x) => setState(() => b = (b + x).clamp(a + 100, total))),
      ]),
    );
  }

  Widget _transport() => Padding(
        padding: const EdgeInsets.fromLTRB(8, 2, 8, 8),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          IconButton(tooltip: 'Zoom out', onPressed: v1 - v0 >= total ? null : () => _zoom(2), icon: const Icon(Icons.zoom_out_rounded)),
          TextButton(onPressed: () => setState(() => a = math.min(head, b - 100)), child: const Text('Start here', style: TextStyle(color: K.text, fontWeight: FontWeight.w600))),
          IconButton.filled(tooltip: on ? 'Stop' : 'Listen', onPressed: toggle, iconSize: 34, style: IconButton.styleFrom(backgroundColor: K.gold, foregroundColor: K.ink, minimumSize: const Size(60, 60)), icon: Icon(on ? Icons.pause_rounded : Icons.play_arrow_rounded)),
          TextButton(onPressed: () => setState(() => b = math.max(head, a + 100)), child: const Text('End here', style: TextStyle(color: K.text, fontWeight: FontWeight.w600))),
          IconButton(tooltip: 'Zoom in', onPressed: () => _zoom(0.5), icon: const Icon(Icons.zoom_in_rounded)),
        ]),
      );

  Widget _bar(String t, String k, double lo, double hi, double def, String Function(double) show) => Bar(t, d(k, def), lo, hi, show(d(k, def)), mid: def, onStart: _mark, onChanged: (x) => put(k, x, mark: false), onEnd: () {});
  String _pc(double x) => '${(x * 100).round()}%';

  Widget _switch(String t, String k) => SwitchListTile(dense: true, contentPadding: EdgeInsets.zero, value: p[k] == true, activeThumbColor: K.gold, onChanged: (x) => put(k, x), title: Text(t, style: const TextStyle(fontSize: 14)));

  Widget _panel() {
    final l = <Widget>[];
    switch (tab) {
      case 'Sounds':
        return GridView.count(crossAxisCount: 4, padding: const EdgeInsets.fromLTRB(14, 12, 14, 8), mainAxisSpacing: 8, crossAxisSpacing: 8, childAspectRatio: 1.12, children: [
          for (final (n, i, m) in presets)
            Material(
              color: K.panel,
              borderRadius: BorderRadius.circular(14),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => preset(m),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(i, color: K.gold, size: 25), const SizedBox(height: 6), Text(n, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12))]),
              ),
            ),
        ]);
      case 'Cut':
        return Padding(
          padding: const EdgeInsets.only(top: 14),
          child: Wrap(alignment: WrapAlignment.center, spacing: 14, runSpacing: 12, children: [
            SizedBox(height: 74, child: Tool(Icons.crop_rounded, 'Keep this', keep)),
            SizedBox(height: 74, child: Tool(Icons.content_cut_rounded, 'Remove this', cutOut)),
            SizedBox(height: 74, child: Tool(Icons.copy_rounded, 'Play twice', twice)),
            SizedBox(height: 74, child: Tool(Icons.first_page_rounded, 'To the front', toFront)),
            SizedBox(height: 74, child: Tool(Icons.swap_horiz_rounded, 'Reverse', flip)),
            SizedBox(
              height: 74,
              child: Tool(Icons.select_all_rounded, 'Choose all', () => setState(() {
                    a = 0;
                    b = total;
                  })),
            ),
          ]),
        );
      case 'Volume':
        l.addAll([
          _bar('Volume', 'gain', 0, 3, 1, _pc),
          _bar('Fade in', 'fadeIn', 0, 6000, 0, (x) => '${(x / 1000).toStringAsFixed(1)} s'),
          _bar('Fade out', 'fadeOut', 0, 6000, 0, (x) => '${(x / 1000).toStringAsFixed(1)} s'),
          _bar('Even out', 'press', 0, 1, 0, _pc),
          _switch('Bring to full loudness', 'even'),
        ]);
      case 'Noise':
        l.addAll([
          _bar('Noise', 'nr', 0, 1, 0, _pc),
          _bar('Silence gaps', 'gate', 0, 1, 0, _pc),
          _switch('Remove rumble and hum below 85 Hz', 'low'),
        ]);
      case 'Equaliser':
        final e = [for (final x in (p['eq'] ?? _eqs[0].$2)) (x as num).toDouble()];
        const hz = ['31', '62', '125', '250', '500', '1k', '2k', '4k', '8k', '16k'];
        return Column(children: [
          const SizedBox(height: 10),
          SizedBox(height: 36, child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 14), children: [for (final (n, v) in _eqs) Pill(n, jsonEncode(v.map((x) => x.toDouble()).toList()) == jsonEncode(e), () => put('eq', [...v]))])),
          Expanded(
            child: Row(children: [
              const SizedBox(width: 6),
              for (var i = 0; i < 10; i++)
                Expanded(
                  child: Column(children: [
                    const SizedBox(height: 8),
                    Text(e[i].abs() < 0.05 ? '0' : e[i].toStringAsFixed(0), style: const TextStyle(fontSize: 11, color: K.dim)),
                    Expanded(
                      child: RotatedBox(
                        quarterTurns: 3,
                        child: Slider(
                          value: e[i].clamp(-12, 12),
                          min: -12,
                          max: 12,
                          onChangeStart: (_) => _mark(),
                          onChanged: (x) {
                            e[i] = x.abs() < 0.6 ? 0 : x;
                            put('eq', e, mark: false);
                          },
                        ),
                      ),
                    ),
                    Text(hz[i], style: const TextStyle(fontSize: 11, color: K.dim)),
                    const SizedBox(height: 6),
                  ]),
                ),
              const SizedBox(width: 6),
            ]),
          ),
        ]);
      case 'Echo':
        l.addAll([
          _bar('Echo', 'echo', 0, 1, 0, _pc),
          _bar('Gap', 'echoMs', 60, 900, 280, (x) => '${x.round()} ms'),
          _bar('Room', 'room', 0, 1, 0, _pc),
          _bar('Room size', 'roomSize', 0, 1, 0.5, _pc),
        ]);
      case 'Voice':
        l.addAll([
          Wrap(runSpacing: 8, children: [for (final (n, i) in const [('None', 0), ('Bass', 3), ('Clear voice', 4), ('Radio', 5), ('Robot', 8), ('Underwater', 9), ('8D', 10)]) Pill(n, (p['voice'] ?? 0) == i, () => put('voice', i))]),
          const SizedBox(height: 8),
          _bar('Left right', 'pan', -1, 1, 0, (x) => x.abs() < 0.02 ? 'Middle' : '${x < 0 ? 'L' : 'R'} ${(x.abs() * 100).round()}'),
          _bar('Width', 'wide', 0, 2, 1, _pc),
        ]);
      case 'Speed':
        l.addAll([
          _bar('Speed', 'speed', 0.5, 2, 1, (x) => '${x.toStringAsFixed(2)}×'),
          _bar('Pitch', 'pitch', -12, 12, 0, (x) => '${x > 0 ? '+' : ''}${x.toStringAsFixed(1)}'),
          const Text('Speed does not change the voice. Pitch does not change the length.', style: TextStyle(color: K.dim, fontSize: 12.5)),
        ]);
      case 'Music':
        l.addAll([
          Row(children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () async {
                  final x = await Navigator.of(context).push<List<Map>>(MaterialPageRoute(builder: (_) => const MusicPage()));
                  if (x == null || x.isEmpty || !mounted) return;
                  _mark();
                  stop();
                  setState(() {
                    p.addAll({'bed': x.first['uri'], 'bedAt': x.first['inMs'] ?? 0, 'bedVol': d('bedVol', 0.35), 'duck': d('duck', 0.5)});
                    bedName = '${x.first['name']}';
                  });
                },
                icon: const Icon(Icons.library_music_rounded, color: K.gold),
                label: Text(p['bed'] == null ? 'Add music under the voice' : (bedName.isEmpty ? 'Change music' : bedName), maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
            ),
            if (p['bed'] != null)
              IconButton(
                tooltip: 'Remove music',
                onPressed: () {
                  stop();
                  put('bed', null);
                },
                icon: const Icon(Icons.close_rounded),
              ),
          ]),
          if (p['bed'] != null) ...[
            _bar('Music', 'bedVol', 0, 1.5, 0.35, _pc),
            _bar('Step back', 'duck', 0, 1, 0.5, _pc),
            Row(children: [
              const Expanded(child: Text('Move music', style: TextStyle(color: K.dim, fontSize: 13))),
              for (final x in [-100, -20, 20, 100]) TextButton(onPressed: () => put('bedAt', math.max(0.0, d('bedAt') - x)), child: Text('${x > 0 ? '+' : ''}$x ms')),
            ]),
          ],
        ]);
    }
    return ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 8), children: l);
  }

  Future<void> save() async {
    stop();
    setState(() {});
    final r = await showModalBottomSheet<Map>(
      context: context,
      backgroundColor: K.panel,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => SaveSheet(json, _base('${widget.m['name']}'), ((widget.ring ? b - a : total) / speed), widget.ring, from: a, to: b, src: segs.length == 1 && segs[0][2] == 0 && segs[0][0] == 0 ? widget.m : null),
    );
    if (r != null && mounted) setState(() {});
  }
}

class _Studio extends CustomPainter {
  final Uint8List w;
  final List<List<num>> segs;
  final double v0, v1, a, b, head, total;
  final bool ring;
  _Studio(this.w, this.segs, this.v0, this.v1, this.a, this.b, this.head, this.total, this.ring);
  @override
  void paint(Canvas c, Size s) {
    c.drawRRect(RRect.fromRectAndRadius(Offset.zero & s, const Radius.circular(16)), Paint()..color = K.panel);
    double x(double ms) => (ms - v0) / (v1 - v0) * s.width;
    c.save();
    c.clipRRect(RRect.fromRectAndRadius(Offset.zero & s, const Radius.circular(16)));
    c.drawRect(Rect.fromLTRB(x(a), 0, x(b), s.height), Paint()..color = const Color(0x1AFFC247));
    final p = Paint()
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    final per = (v1 - v0) / s.width * 3, mid = s.height / 2;
    for (var px = 1.5; px < s.width; px += 3) {
      final ms = v0 + px / s.width * (v1 - v0);
      // where this moment is in the opened sound
      var at = 0.0;
      double? src;
      for (final g in segs) {
        final l = (g[1] - g[0]).toDouble();
        if (ms < at + l) {
          src = g[2] == 1 ? g[1] - (ms - at) : g[0] + (ms - at);
          break;
        }
        at += l;
      }
      if (src == null) continue;
      final i = (src / 10).floor(), n = math.max(1, (per / 10).ceil());
      var m = 0;
      for (var k = math.max(0, i); k < math.min(w.length, i + n); k++) {
        if (w[k] > m) m = w[k];
      }
      final h = math.max(1.2, m / 255 * s.height * 0.45);
      p.color = ms >= a && ms <= b ? const Color(0xFF43D6C5) : const Color(0xFF3F4553);
      c.drawLine(Offset(px, mid - h), Offset(px, mid + h), p);
    }
    var at = 0.0;
    for (final g in segs) {
      if (at > 0) c.drawLine(Offset(x(at), 0), Offset(x(at), s.height), Paint()..color = const Color(0x55FFFFFF));
      at += g[1] - g[0];
    }
    for (final (e, left) in [(a, true), (b, false)]) {
      final q = x(e).clamp(0.0, s.width);
      if (e < v0 - 1 || e > v1 + 1) continue;
      final g = Paint()..color = K.gold;
      c.drawRect(Rect.fromLTWH(left ? q : q - 3, 0, 3, s.height), g);
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(left ? q : q - 16, mid - 26, 16, 52), const Radius.circular(6)), g);
      c.drawLine(Offset(left ? q + 8 : q - 8, mid - 9), Offset(left ? q + 8 : q - 8, mid + 9), Paint()..color = K.ink..strokeWidth = 2.5);
    }
    if (head >= v0 && head <= v1) c.drawRect(Rect.fromLTWH(x(head) - 1, 0, 2, s.height), Paint()..color = Colors.white);
    c.restore();
  }

  @override
  bool shouldRepaint(_Studio o) => true;
}

/// Name, format, kbps; then what to do with it.
class SaveSheet extends StatefulWidget {
  final Map<String, dynamic> json;
  final String name;
  final double ms;
  final bool ring;
  final double from, to;
  final Map? src;
  const SaveSheet(this.json, this.name, this.ms, this.ring, {super.key, this.from = 0, this.to = 0, this.src});
  @override
  State<SaveSheet> createState() => SaveSheetState();
}

class SaveSheetState extends State<SaveSheet> {
  late final name = TextEditingController(text: widget.name);
  String kind = 'mp3', step = 'ask';
  int kbps = 320, pct = 0;
  File? file;
  late final StreamSubscription sub;

  @override
  void initState() {
    super.initState();
    sub = Engine.events.listen((e) {
      if (e['ev'] == 'studioSave' && mounted) setState(() => pct = (e['p'] as num).toInt());
    });
  }

  @override
  void dispose() {
    sub.cancel();
    name.dispose();
    super.dispose();
  }

  Future<void> go() async {
    FocusScope.of(context).unfocus();
    setState(() => step = 'work');
    try {
      final dir = Directory('${Engine.dir}/${widget.ring ? 'rings' : 'takes'}')..createSync(recursive: true);
      final f = File('${dir.path}/${newId()}.$kind');
      await Engine.sSave(widget.json, f.path, kbps);
      final n = _base('${name.text}.x');
      final plain = widget.src != null && widget.ring;
      (widget.ring ? Library.rings : Library.takes).insert(0, {
        'path': f.path, 'name': n, 'ms': widget.ms.round(), 'note': kind == 'wav' ? null : '$kbps kbps',
        if (plain) ...{'src': widget.src!['uri'], 'srcMs': widget.src!['srcMs'], 'from': widget.from, 'to': widget.to},
      });
      Library.keep();
      if (!widget.ring) Library.add({'uri': Uri.file(f.path).toString(), 'name': n, 'srcMs': widget.ms.round(), 'type': 'audio'});
      if (!mounted) return;
      setState(() {
        file = f;
        step = 'done';
      });
      if (!widget.ring) await toPhone(context, f, n, 'music', say: false);
    } catch (e) {
      debugPrint('save sound $e');
      if (!mounted) return;
      setState(() => step = 'ask');
      Navigator.of(context).pop();
      toast(context, 'Could not save. Check that the phone has free space.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final mb = widget.ms / 1000 * (kind == 'wav' ? 1500 : kbps) / 8 / 1024;
    final nav = Navigator.of(context), page = nav.context;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (step == 'ask') ...[
              TextField(controller: name, style: const TextStyle(fontSize: 17), decoration: const InputDecoration(labelText: 'Name')),
              const SizedBox(height: 18),
              const Text('Format', style: TextStyle(color: K.dim, fontSize: 13)),
              const SizedBox(height: 8),
              Row(children: [for (final (k, n) in const [('mp3', 'MP3'), ('m4a', 'M4A'), ('wav', 'WAV')]) Pill(n, kind == k, () => setState(() => kind = k))]),
              const SizedBox(height: 16),
              if (kind != 'wav') ...[
                const Text('Quality (kbps)', style: TextStyle(color: K.dim, fontSize: 13)),
                const SizedBox(height: 8),
                Wrap(runSpacing: 8, children: [for (final k in [96, 128, 160, 192, 256, 320]) Pill('$k', kbps == k, () => setState(() => kbps = k))]),
              ] else
                const Text('Full quality, nothing is left out. The file is large.', style: TextStyle(color: K.dim)),
              const SizedBox(height: 14),
              Text('${mmss(widget.ms)}   about ${mb.toStringAsFixed(1)} MB', style: const TextStyle(color: K.dim)),
              const SizedBox(height: 16),
              SizedBox(width: double.infinity, child: Gold(Icons.check_rounded, 'Save', go)),
            ] else if (step == 'work') ...[
              Text('Saving $pct%', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
              const SizedBox(height: 14),
              LinearProgressIndicator(value: pct / 100, color: K.gold, backgroundColor: K.line),
              const SizedBox(height: 24),
            ] else ...[
              Row(children: [
                const Icon(Icons.check_circle_rounded, color: K.gold),
                const SizedBox(width: 10),
                Expanded(child: Text(widget.ring ? 'Kept in My ringtones' : 'Saved in Music, folder ProCut', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16))),
              ]),
              const SizedBox(height: 10),
              for (final (i, t, _, f) in [
                if (widget.ring) ...ringActions(page, file!, name.text, const {}),
                (Icons.share_rounded, 'Share', '', () => shareSound(page, file!, name.text, widget.ring ? 'ring' : 'music')),
              ])
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(i, color: K.gold),
                  title: Text(t),
                  onTap: () {
                    nav.pop({'ok': true});
                    f();
                  },
                ),
              ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.close_rounded, color: K.dim), title: const Text('Close'), onTap: () => nav.pop({'ok': true})),
            ],
          ]),
        ),
      ),
    );
  }
}

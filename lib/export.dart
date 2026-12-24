import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'engine.dart';
import 'models.dart';
import 'overs.dart';
import 'sound.dart';
import 'ui.dart';

/// Video bits per second for a size, speed and quality.
int bitrateFor(int w, int h, int fps, double quality, bool hevc) {
  final px = w * h;
  // 720p 6, 1080p 12, 2K 20, 4K 42 Mbit/s at 30 frames
  final base = 6e6 * math.pow(px / (1280 * 720), 0.886);
  final f = fps <= 24 ? 0.85 : (fps > 30 ? 1.5 : 1.0);
  return (base * f * quality * (hevc ? 0.62 : 1)).round();
}

double mbFor(int bitrate, int ms) => (bitrate + 192000) / 8 * ms / 1000 / 1e6;

class ExportPage extends StatefulWidget {
  final Project p;
  const ExportPage(this.p, {super.key});
  @override
  State<ExportPage> createState() => ExportPageState();
}

class ExportPageState extends State<ExportPage> {
  late int size = own ?? 1080;
  /// A typed size is offered exactly as typed.
  late final int? own = widget.p.exact == null ? null : math.min(widget.p.exact!.$1, widget.p.exact!.$2);
  int fps = 30, q = 1;
  bool hevc = false;
  Map? caps;
  String step = 'choose'; // choose, work, done, failed
  int pct = 0;
  Map res = {};
  late final StreamSubscription sub;
  static const qs = [('Small file', 0.55), ('Best balance', 1.0), ('Highest', 1.7)];

  @override
  void initState() {
    super.initState();
    Engine.caps().then((c) {
      if (mounted) setState(() => caps = c);
    });
    sub = Engine.events.listen((e) {
      if (!mounted) return;
      switch (e['ev']) {
        case 'progress':
          setState(() => pct = math.max(pct, e['p']));
        case 'exported':
          Engine.exportDone();
          setState(() {
            res = e;
            step = 'done';
          });
        case 'exportError':
          Engine.exportDone();
          setState(() {
            res = e;
            step = 'failed';
          });
      }
    });
  }

  @override
  void dispose() {
    sub.cancel();
    super.dispose();
  }

  int get _max => caps == null ? 2160 : math.max<int>(caps!['h264'], caps!['h265']);
  bool _hevc(int s) => hevc && (caps?['h265'] ?? 0) >= s || (caps != null && caps!['h264'] < s && caps!['h265'] >= s);

  Future<void> start() async {
    final (w, h) = widget.p.canvas(size);
    final hv = _hevc(size);
    final b = bitrateFor(w, h, fps, qs[q].$2, hv);
    final mb = mbFor(b, widget.p.durMs);
    if (caps != null && (caps!['free'] as int) / 1e6 < mb * 2.2 + 100) {
      toast(context, 'Not enough free space on the phone. About ${(mb * 2.2).round()} MB is needed.');
      return;
    }
    setState(() {
      step = 'work';
      pct = 0;
    });
    try {
      final j = widget.p.engine(size);
      j['overlays'] = await exportOvers(widget.p, size, fps);
      final d = DateTime.now();
      String z(int v) => v.toString().padLeft(2, '0');
      await Engine.export(j, fps, b, hv, 'ProCut_${d.year}${z(d.month)}${z(d.day)}_${z(d.hour)}${z(d.minute)}${z(d.second)}');
    } catch (e) {
      if (mounted) {
        setState(() {
          res = {'msg': '$e'};
          step = 'failed';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: step != 'work',
        onPopInvokedWithResult: (did, _) {
          if (!did) toast(context, 'Please wait, or press Cancel.');
        },
        child: Scaffold(
          appBar: AppBar(backgroundColor: K.bg, title: const Text('Export', style: TextStyle(fontWeight: FontWeight.w600)), automaticallyImplyLeading: step != 'work'),
          body: SafeArea(child: AnimatedSwitcher(duration: const Duration(milliseconds: 220), child: switch (step) { 'choose' => _choose(), 'work' => _work(), 'done' => _done(), _ => _failed() })),
        ),
      );

  Widget _row(String t, Widget c) => Padding(
        padding: const EdgeInsets.only(bottom: 22),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t, style: const TextStyle(color: K.dim, fontSize: 13.5)), const SizedBox(height: 10), c]),
      );

  Widget _opt(String a, String b, bool on, VoidCallback? tap) => Expanded(
        child: GestureDetector(
          onTap: tap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            height: 62,
            margin: const EdgeInsets.symmetric(horizontal: 3),
            decoration: BoxDecoration(color: on ? K.gold : K.card, borderRadius: BorderRadius.circular(14)),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Text(a, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5, color: tap == null ? K.dim.withValues(alpha: 0.4) : (on ? K.ink : K.text))),
              const SizedBox(height: 2),
              Text(b, style: TextStyle(fontSize: 11, color: tap == null ? K.dim.withValues(alpha: 0.4) : (on ? K.ink : K.dim))),
            ]),
          ),
        ),
      );

  Widget _choose() {
    final (w, h) = widget.p.canvas(size);
    final b = bitrateFor(w, h, fps, qs[q].$2, _hevc(size));
    final mb = mbFor(b, widget.p.durMs);
    return ListView(key: const ValueKey('c'), padding: const EdgeInsets.fromLTRB(16, 10, 16, 16), children: [
      _row(
        'Quality of the picture',
        Row(children: [
          if (own != null && !const [720, 1080, 1440, 2160].contains(own)) _opt('Yours', '${widget.p.exact!.$1}×${widget.p.exact!.$2}', size == own, () => setState(() => size = own!)),
          for (final (s, n, l) in const [(720, '720p', 'HD'), (1080, '1080p', 'Full HD'), (1440, '2K', 'Sharp'), (2160, '4K', 'Ultra HD')])
            _opt(n, s > _max ? 'not on phone' : l, size == s, s > _max ? null : () => setState(() => size = s)),
        ]),
      ),
      _row('Frames in a second', Row(children: [for (final (f, l) in const [(24, 'Cinema'), (30, 'Normal'), (60, 'Smooth')]) _opt('$f', l, fps == f, () => setState(() => fps = f))])),
      _row('File size', Row(children: [for (var i = 0; i < 3; i++) _opt(qs[i].$1.split(' ').first, qs[i].$1.contains(' ') ? qs[i].$1.split(' ').last : 'quality', q == i, () => setState(() => q = i))])),
      if ((caps?['h265'] ?? 0) >= size)
        SwitchListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 4),
          value: _hevc(size),
          onChanged: (v) => setState(() => hevc = v),
          activeThumbColor: K.gold,
          title: const Text('Smaller MB, same quality (H.265)'),
          subtitle: const Text('Very old phones may not play it', style: TextStyle(color: K.dim, fontSize: 12.5)),
        ),
      const SizedBox(height: 14),
      Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(color: K.panel, borderRadius: BorderRadius.circular(18)),
        child: Row(children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('About', style: TextStyle(color: K.dim)), Text(mb >= 1000 ? '${(mb / 1000).toStringAsFixed(1)} GB' : '${mb < 10 ? mb.toStringAsFixed(1) : mb.round()} MB', style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w700))])),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [Text('$w × $h', style: const TextStyle(fontWeight: FontWeight.w600)), const SizedBox(height: 4), Text(mmss(widget.p.durMs), style: const TextStyle(color: K.dim))]),
        ]),
      ),
      const SizedBox(height: 18),
      SizedBox(
        height: 56,
        child: FilledButton(
          onPressed: start,
          style: FilledButton.styleFrom(backgroundColor: K.gold, foregroundColor: K.ink, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
          child: const Text('Save to Gallery', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        ),
      ),
    ]);
  }

  Widget _work() => Center(
        key: const ValueKey('w'),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          SizedBox(
            width: 170,
            height: 170,
            child: Stack(fit: StackFit.expand, children: [
              CircularProgressIndicator(value: pct == 0 ? null : pct / 100, strokeWidth: 9, strokeCap: StrokeCap.round, backgroundColor: K.card, color: K.gold),
              Center(child: Text('$pct%', style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w700))),
            ]),
          ),
          const SizedBox(height: 28),
          const Text('Making your video', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          const Text('Keep the app open.', style: TextStyle(color: K.dim)),
          const SizedBox(height: 26),
          OutlinedButton(
            onPressed: () {
              Engine.cancelExport();
              setState(() => step = 'choose');
            },
            child: const Text('Cancel'),
          ),
        ]),
      );

  Widget _done() => Center(
        key: const ValueKey('d'),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.check_circle_rounded, color: K.gold, size: 84),
            const SizedBox(height: 18),
            const Text('Saved to Gallery', style: TextStyle(fontSize: 23, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Text('${widget.p.canvas(size).$1} × ${widget.p.canvas(size).$2}   •   ${((res['bytes'] as num) / 1e6).toStringAsFixed(1)} MB   •   Movies/ProCut', style: const TextStyle(color: K.dim)),
            const SizedBox(height: 30),
            Row(children: [
              Expanded(child: SizedBox(height: 54, child: OutlinedButton.icon(onPressed: () => Engine.view(res['uri']), icon: const Icon(Icons.play_arrow_rounded), label: const Text('Play')))),
              const SizedBox(width: 12),
              Expanded(
                child: SizedBox(
                  height: 54,
                  child: FilledButton.icon(style: FilledButton.styleFrom(backgroundColor: K.gold, foregroundColor: K.ink), onPressed: () => Engine.share(res['uri']), icon: const Icon(Icons.share_rounded), label: const Text('Share')),
                ),
              ),
            ]),
            const SizedBox(height: 14),
            TextButton.icon(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => StudioPage({'uri': res['uri'], 'name': widget.p.name, 'srcMs': widget.p.durMs}))),
              icon: const Icon(Icons.graphic_eq_rounded, color: K.gold),
              label: const Text('Save only the sound (MP3, M4A, WAV)', style: TextStyle(color: K.text)),
            ),
          ]),
        ),
      );

  Widget _failed() => Center(
        key: const ValueKey('f'),
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.error_outline_rounded, color: K.red, size: 64),
            const SizedBox(height: 14),
            const Text('The video was not saved', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            const Text('Try 1080p or 720p. Check that the original videos are still in the Gallery.', textAlign: TextAlign.center, style: TextStyle(color: K.dim)),
            const SizedBox(height: 8),
            Text('${res['msg'] ?? ''}', maxLines: 3, textAlign: TextAlign.center, style: const TextStyle(color: K.dim, fontSize: 11)),
            const SizedBox(height: 20),
            FilledButton(style: FilledButton.styleFrom(backgroundColor: K.gold, foregroundColor: K.ink), onPressed: () => setState(() => step = 'choose'), child: const Text('Try again')),
          ]),
        ),
      );
}

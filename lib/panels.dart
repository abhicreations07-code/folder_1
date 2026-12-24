import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'engine.dart';
import 'formats.dart';
import 'library.dart';
import 'looks.dart';
import 'models.dart';
import 'overs.dart';
import 'state.dart';
import 'transitions.dart';
import 'ui.dart';

const _titles = {
  'transition': 'Transition', 'filter': 'Filters', 'adjust': 'Adjust', 'effect': 'Effects', 'speed': 'Speed', 'volume': 'Volume', 'sound': 'Sound effects', 'noise': 'Remove noise', 'fade': 'Fade in and out', 'key': 'Green screen', 'clipanim': 'Animation',
  'place': 'Position', 'ratio': 'Video size', 'background': 'Background', 'text': 'Text', 'sticker': 'Stickers', 'overanim': 'Animation', 'opacity': 'Opacity', 'voice': 'Record voice',
};

/// The sheet over the timeline.
class Panel extends StatelessWidget {
  final Ed ed;
  const Panel(this.ed, {super.key});

  @override
  Widget build(BuildContext context) {
    // Looks go to every video, on every row. Transitions and backgrounds exist only on the main row.
    final all = ed.clip != null &&
        (const {'filter', 'adjust', 'effect', 'volume'}.contains(ed.panel) && ed.p.clips.length + ed.p.layers.length > 1 ||
            const {'transition', 'background'}.contains(ed.panel) && ed.layer == null && ed.p.clips.length > 1);
    return Container(
      decoration: const BoxDecoration(color: K.panel, borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
      child: Column(children: [
        SizedBox(
          height: 48,
          child: Row(children: [
            const SizedBox(width: 18),
            Text(_titles[ed.panel] ?? '', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            const Spacer(),
            if (all)
              FilledButton.icon(
                key: const ValueKey('all'),
                style: FilledButton.styleFrom(backgroundColor: K.card, foregroundColor: K.gold, minimumSize: const Size(0, 38), padding: const EdgeInsets.symmetric(horizontal: 14)),
                onPressed: () {
                  _applyAll();
                  toast(context, 'Applied to all videos');
                },
                icon: const Icon(Icons.done_all_rounded, size: 18),
                label: const Text('Apply to all'),
              ),
            IconButton(onPressed: () => ed.open(''), icon: const Icon(Icons.check_rounded, color: K.gold), tooltip: 'Done'),
            const SizedBox(width: 6),
          ]),
        ),
        const Divider(height: 1, color: K.line),
        Expanded(child: _body()),
      ]),
    );
  }

  void _applyAll() {
    final c = ed.clip!;
    ed.edit(() {
      final main = ed.p.clips.length;
      final every = [...ed.p.clips, ...ed.p.layers];
      for (var i = 0; i < every.length; i++) {
        final x = every[i];
        if (x.id == c.id) continue;
        if (i >= main && (ed.panel == 'transition' || ed.panel == 'background')) continue;
        switch (ed.panel) {
          case 'transition':
            if (i == 0) continue;
            x.tr = c.tr;
            x.trMs = c.trMs;
          case 'filter':
            x.filter = c.filter;
            x.fi = c.fi;
          case 'adjust':
            x.adj = [...c.adj];
          case 'volume':
            x.volume = c.volume;
            x.mute = c.mute;
          case 'effect':
            x.fx = c.fx;
            x.fxi = c.fxi;
          case 'background':
            x.bg = c.bg;
            x.bgCol = [...c.bgCol];
        }
      }
    });
  }

  Widget _body() {
    final c = ed.clip, a = ed.audio, o = ed.over;
    switch (ed.panel) {
      case 'transition' when c != null:
        return _Transitions(ed, c);
      case 'filter' when c != null:
        return _Filters(ed, c);
      case 'effect' when c != null:
        return _Effects(ed, c);
      case 'adjust' when c != null:
        return _Adjust(ed, c);
      case 'speed' when c != null || a != null:
        return _speed(c, a);
      case 'volume' when c != null || a != null:
        return _volume(c, a);
      case 'fade' when c != null:
        return _fade(c);
      case 'noise' when c != null || a != null:
        return _noise(c, a);
      case 'key' when c != null:
        return _Key(ed, c, key: ValueKey(c.id));
      case 'sound' when c != null || a != null:
        return _sound(c, a);
      case 'clipanim' when c != null:
        return _ClipAnim(ed, c);
      case 'place' when c != null:
        return _place(c);
      case 'background' when c != null:
        return _background(c);
      case 'ratio':
        return _ratio();
      case 'text' when o != null:
        return TextPanel(ed, o, key: ValueKey(o.id));
      case 'overanim' when o != null:
        return _OverAnim(ed, o);
      case 'opacity' when o != null:
        return Padding(
          padding: const EdgeInsets.all(18),
          child: Bar('Opacity', o.alpha, 0.05, 1, '${(o.alpha * 100).round()}%', onStart: ed.begin, onEnd: ed.commit, onChanged: (v) {
            o.alpha = v;
            ed.live();
          }),
        );
      case 'opacity' when c != null:
        return Padding(
          padding: const EdgeInsets.all(18),
          child: Bar('Opacity', c.alpha, 0.05, 1, '${(c.alpha * 100).round()}%', onStart: ed.begin, onEnd: ed.commit, onChanged: (v) {
            c.alpha = v;
            ed.live();
          }),
        );
      case 'sticker':
        return _Stickers(ed);
      case 'voice':
        return _Voice(ed);
    }
    return const SizedBox();
  }

  Widget _speed(Shot? c, Audio? a) {
    final v = c?.speed ?? a!.speed;
    // Slider is even in both directions: 0.1x .. 1x .. 10x
    final s = math.log(v) / math.ln10;
    void set(double x) => c != null ? c.speed = x : a!.speed = x;
    String f(double x) => x.toStringAsFixed(x < 1 ? 2 : 1).replaceAll(RegExp(r'\.?0+$'), '');
    return ListView(padding: const EdgeInsets.fromLTRB(18, 14, 18, 14), children: [
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [for (final x in [0.25, 0.5, 0.75, 1.0, 1.5, 2.0, 3.0, 5.0]) Pill('${f(x)}x', (v - x).abs() < 0.01, () => ed.edit(() => set(x)))]),
      ),
      const SizedBox(height: 10),
      Bar('Speed', s, -1, 1, '${f(v)}x', mid: 0, onStart: ed.begin, onEnd: ed.commit, onChanged: (x) {
        var n = math.pow(10, x).toDouble();
        if ((n - 1).abs() < 0.06) n = 1;
        final r = (n * 20).round() / 20;
        set(math.max(0.1, r));
        ed.refresh();
      }),
      const SizedBox(height: 6),
      Text('Length: ${((c?.durMs ?? a!.durMs) / 1000).toStringAsFixed(1)}s', style: const TextStyle(color: K.dim)),
    ]);
  }

  Widget _volume(Shot? c, Audio? a) {
    final v = c?.volume ?? a!.volume;
    final dur = c?.durMs ?? a!.durMs;
    final top = math.min(5000, dur ~/ 2).toDouble();
    void vol(double x) {
      x = ((x * 100).round() / 100).clamp(0.0, 3.0);
      c != null ? c.volume = x : a!.volume = x;
      if (c != null && x > 0) c.mute = false;
    }

    Widget fade(String n, int x, void Function(int) set) => Bar(n, x.toDouble(), 0, math.max(1, top), '${(x / 1000).toStringAsFixed(1)}s', onStart: ed.begin, onEnd: ed.commit, onChanged: (q) {
          set((q / 100).round() * 100);
          ed.refresh();
        });
    return ListView(padding: const EdgeInsets.fromLTRB(18, 10, 18, 14), children: [
      if (c != null && !c.hasAudio) const Padding(padding: EdgeInsets.all(8), child: Text('This clip has no sound.', style: TextStyle(color: K.dim))),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        IconButton.filled(style: IconButton.styleFrom(backgroundColor: K.card, foregroundColor: K.text, minimumSize: const Size(52, 46)), tooltip: 'Less', onPressed: () => ed.edit(() => vol(v - 0.1)), icon: const Icon(Icons.remove_rounded)),
        SizedBox(width: 130, child: Text('${(v * 100).round()}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 38, fontWeight: FontWeight.w700, color: K.gold, fontFeatures: [FontFeature.tabularFigures()]))),
        IconButton.filled(style: IconButton.styleFrom(backgroundColor: K.card, foregroundColor: K.text, minimumSize: const Size(52, 46)), tooltip: 'More', onPressed: () => ed.edit(() => vol(v + 0.1)), icon: const Icon(Icons.add_rounded)),
      ]),
      const SizedBox(height: 8),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [for (final n in [0, 25, 50, 75, 100, 125, 150, 200, 250, 300]) Pill('$n', (v * 100).round() == n, () => ed.edit(() => vol(n / 100)))]),
      ),
      const SizedBox(height: 6),
      Bar('Volume', v, 0, 3, '${(v * 100).round()}', mid: 1, onStart: ed.begin, onEnd: ed.commit, onChanged: (x) {
        if ((x - 1).abs() < 0.03) x = 1;
        vol(x);
        ed.refresh();
      }),
      fade('Fade in', c?.fadeIn ?? a!.fadeIn, (x) => c != null ? c.fadeIn = x : a!.fadeIn = x),
      fade('Fade out', c?.fadeOut ?? a!.fadeOut, (x) => c != null ? c.fadeOut = x : a!.fadeOut = x),
    ]);
  }

  Widget _fade(Shot c) {
    final top = math.max(0.5, math.min(4.0, c.durMs / 2000));
    Widget one(String n, double v, void Function(double) set) => Bar(n, v, 0, top, '${v.toStringAsFixed(1)}s', onStart: ed.begin, onEnd: ed.commit, onChanged: (x) {
          set(x < 0.08 ? 0 : (x * 10).round() / 10);
          ed.live();
        });
    return ListView(padding: const EdgeInsets.fromLTRB(18, 10, 18, 14), children: [
      const Text('Picture', style: TextStyle(color: K.gold, fontWeight: FontWeight.w600)),
      one('Fade in', c.ain == 1 ? c.aind : 0, (x) {
        c.ain = x == 0 ? 0 : 1;
        if (x > 0) c.aind = x;
      }),
      one('Fade out', c.aout == 1 ? c.aoutd : 0, (x) {
        c.aout = x == 0 ? 0 : 1;
        if (x > 0) c.aoutd = x;
      }),
      if (!c.image && c.hasAudio) ...[
        const Text('Sound', style: TextStyle(color: K.gold, fontWeight: FontWeight.w600)),
        one('Fade in', c.fadeIn / 1000, (x) => c.fadeIn = (x * 1000).round()),
        one('Fade out', c.fadeOut / 1000, (x) => c.fadeOut = (x * 1000).round()),
      ],
    ]);
  }

  Widget _noise(Shot? c, Audio? a) {
    final v = c?.nr ?? a!.nr;
    void set(double x) => c != null ? c.nr = x : a!.nr = x;
    return ListView(padding: const EdgeInsets.fromLTRB(18, 16, 18, 14), children: [
      Row(children: [for (final (n, x) in const [('Off', 0.0), ('Light', 0.35), ('Medium', 0.65), ('Strong', 1.0)]) Pill(n, (v - x).abs() < 0.01, () => ed.edit(() => set(x)))]),
      const SizedBox(height: 12),
      Bar('Strength', v, 0, 1, '${(v * 100).round()}', mid: 0, onStart: ed.begin, onEnd: ed.commit, onChanged: (x) {
        set(x < 0.03 ? 0 : x);
        ed.refresh();
      }),
      const SizedBox(height: 6),
      const Text('For fan, wind and hiss behind a voice. It needs about one second to learn the noise.', style: TextStyle(color: K.dim, fontSize: 12.5)),
    ]);
  }

  Widget _sound(Shot? c, Audio? a) {
    const icons = [Icons.block_rounded, Icons.repeat_rounded, Icons.stadium_rounded, Icons.speaker_rounded, Icons.record_voice_over_rounded, Icons.radio_rounded, Icons.man_rounded, Icons.pets_rounded, Icons.smart_toy_rounded, Icons.waves_rounded, Icons.threed_rotation_rounded];
    final v = c?.snd ?? a!.snd;
    return GridView(
      padding: const EdgeInsets.all(14),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 100, mainAxisExtent: 78, crossAxisSpacing: 8, mainAxisSpacing: 8),
      children: [
        for (var i = 0; i < sounds.length; i++)
          GestureDetector(
            onTap: () {
              ed.edit(() => c != null ? c.snd = i : a!.snd = i);
              // play a little so the effect is heard at once
              final s = c != null ? ed.clipStart : a!.startMs, e = c != null ? s + c.durMs : a!.endMs;
              if (ed.t.value < s || ed.t.value > e - 800) ed.seek(s.toDouble());
              Future.delayed(const Duration(milliseconds: 350), () {
                if (!ed.playing.value && ed.panel == 'sound') ed.toggle();
              });
            },
            child: Container(
              decoration: BoxDecoration(color: v == i ? K.gold : K.card, borderRadius: BorderRadius.circular(14)),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(icons[i], color: v == i ? K.ink : K.text),
                const SizedBox(height: 6),
                Text(sounds[i], maxLines: 1, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: v == i ? K.ink : K.text)),
              ]),
            ),
          ),
      ],
    );
  }

  Widget _place(Shot c) => ListView(padding: const EdgeInsets.fromLTRB(18, 12, 18, 14), children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            if (ed.layer == null) Pill('Fit', c.fit == 'fit', () => ed.edit(() => c.fit = 'fit')),
            if (ed.layer == null) Pill('Fill', c.fit == 'fill', () => ed.edit(() => c.fit = 'fill')),
            Pill('Rotate 90°', false, () => ed.edit(() => c.rot90 = (c.rot90 + 1) % 4)),
            Pill('Flip', c.mx, () => ed.edit(() => c.mx = !c.mx)),
            Pill('Flip up/down', c.my, () => ed.edit(() => c.my = !c.my)),
            Pill('Reset', false, () => ed.edit(() {
                  c.zoom = 1;
                  c.ang = c.ox = c.oy = 0;
                  c.rot90 = 0;
                  c.mx = c.my = false;
                })),
          ]),
        ),
        const SizedBox(height: 8),
        Bar('Zoom', c.zoom, 0.2, 4, '${(c.zoom * 100).round()}%', mid: 1, onStart: ed.begin, onEnd: ed.commit, onChanged: (v) {
          c.zoom = (v - 1).abs() < 0.03 ? 1 : v;
          ed.live();
        }),
        Bar('Rotate', c.ang, -180, 180, '${c.ang.round()}°', mid: 0, onStart: ed.begin, onEnd: ed.commit, onChanged: (v) {
          c.ang = v.abs() < 2 ? 0 : v;
          ed.live();
        }),
        const Text('You can also move and pinch the video above with your fingers.', style: TextStyle(color: K.dim, fontSize: 12.5)),
      ]);

  Widget _background(Shot c) => ListView(padding: const EdgeInsets.fromLTRB(18, 14, 18, 14), children: [
        Row(children: [
          Pill('Blur', c.bg == 1, () => ed.edit(() => c.bg = 1)),
          Pill('Colour', c.bg == 0, () => ed.edit(() => c.bg = 0)),
        ]),
        const SizedBox(height: 16),
        Colours(null, (v) => ed.edit(() {
              final k = Color(v);
              c.bg = 0;
              c.bgCol = [k.r, k.g, k.b];
            })),
      ]);

  Widget _ratio() => FormatGrid(ratio: ed.p.ratio, onPick: (f) => ed.edit(() => f.ratio.isEmpty ? ed.p.sizeFrom({'w': ed.p.clips.first.w, 'h': ed.p.clips.first.h}) : ed.p.ratio = f.ratio));
}

class Colours extends StatelessWidget {
  final int? on;
  final ValueChanged<int> pick;
  const Colours(this.on, this.pick, {super.key});
  @override
  Widget build(BuildContext context) => Wrap(spacing: 4, runSpacing: 4, children: [
        for (final c in textColors)
          GestureDetector(
            onTap: () => pick(c),
            child: Container(
              width: 42,
              height: 42,
              padding: const EdgeInsets.all(5),
              child: Container(
                decoration: BoxDecoration(color: Color(c), shape: BoxShape.circle, border: Border.all(color: on == c ? K.gold : const Color(0x44FFFFFF), width: on == c ? 3 : 1)),
              ),
            ),
          ),
      ]);
}

/// A picture tile with a name.
class _Tile extends StatelessWidget {
  final String? img;
  final String name;
  final bool on;
  final VoidCallback tap;
  const _Tile(this.img, this.name, this.on, this.tap);
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: tap,
        child: SizedBox(
          width: 74,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 66,
              height: 66,
              foregroundDecoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: on ? K.gold : Colors.transparent, width: 2.5)),
              decoration: BoxDecoration(color: K.card, borderRadius: BorderRadius.circular(12)),
              child: img == null
                  ? const Icon(Icons.block_rounded, color: K.dim)
                  : ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.asset('assets/th/$img.webp', fit: BoxFit.cover, gaplessPlayback: true)),
            ),
            const SizedBox(height: 5),
            Text(name, maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, height: 1.15, color: on ? K.gold : const Color(0xFFB9BBC2))),
          ]),
        ),
      );
}

/// Group names on top, tiles below, one or two sliders at the bottom.
class _Shelf extends StatefulWidget {
  final List<String> groups;
  final String start;
  final List<Widget> Function(String group) tiles;
  final List<Widget> bars;
  const _Shelf({required this.groups, required this.start, required this.tiles, required this.bars});
  @override
  State<_Shelf> createState() => _ShelfState();
}

class _ShelfState extends State<_Shelf> {
  late String g = widget.start;
  @override
  Widget build(BuildContext context) => Column(children: [
        SizedBox(
          height: 44,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 10), children: [
            for (final x in widget.groups)
              TextButton(
                onPressed: () => setState(() => g = x),
                style: TextButton.styleFrom(foregroundColor: x == g ? K.gold : K.dim, minimumSize: const Size(52, 44), padding: const EdgeInsets.symmetric(horizontal: 12)),
                child: Text(x, style: TextStyle(fontWeight: x == g ? FontWeight.w700 : FontWeight.w500)),
              ),
          ]),
        ),
        Expanded(
          child: GridView(
            key: ValueKey(g),
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 82, mainAxisExtent: 106, crossAxisSpacing: 2),
            children: widget.tiles(g),
          ),
        ),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 18), child: Column(children: widget.bars)),
        const SizedBox(height: 6),
      ]);
}

List<String> _groups(Iterable<String> l) => l.toSet().toList();

/// Green screen.
class _Key extends StatefulWidget {
  final Ed ed;
  final Shot c;
  const _Key(this.ed, this.c, {super.key});
  @override
  State<_Key> createState() => _KeyState();
}

class _KeyState extends State<_Key> {
  Ed get ed => widget.ed;
  Shot get c => ed.clip ?? widget.c;

  @override
  void initState() {
    super.initState();
    if (!c.key) WidgetsBinding.instance.addPostFrameCallback((_) => _auto());
  }

  /// Finds the colour behind the person: the most common strong colour along the edges of the picture.
  Future<void> _auto() async {
    final at = c.image ? 0 : c.inMs + (c.outMs - c.inMs) ~/ 3;
    final b = await Engine.thumbBytes(c.uri, c.image, at, 160);
    var col = [0.0, 0.8, 0.2];
    if (b != null) {
      final im = (await (await ui.instantiateImageCodec(b)).getNextFrame()).image;
      final d = (await im.toByteData())!;
      final n = <int, List<double>>{};
      for (var y = 0; y < im.height; y += 2) {
        for (var x = 0; x < im.width; x += 2) {
          if (y > im.height * 0.25 && x > im.width * 0.14 && x < im.width * 0.86) continue;
          final i = (y * im.width + x) * 4;
          final r = d.getUint8(i) / 255, g = d.getUint8(i + 1) / 255, bl = d.getUint8(i + 2) / 255;
          final hi = math.max(r, math.max(g, bl)), lo = math.min(r, math.min(g, bl));
          if (hi - lo < 0.18) continue;
          final h = HSVColor.fromColor(Color.from(alpha: 1, red: r, green: g, blue: bl)).hue ~/ 24;
          final e = n.putIfAbsent(h, () => [0, 0, 0, 0]);
          e[0] += r;
          e[1] += g;
          e[2] += bl;
          e[3]++;
        }
      }
      if (n.isNotEmpty) {
        final e = n.values.reduce((a, b) => a[3] >= b[3] ? a : b);
        col = [e[0] / e[3], e[1] / e[3], e[2] / e[3]];
      }
    }
    if (!mounted) return;
    ed.edit(() {
      c.key = true;
      c.keyCol = col;
    });
  }

  @override
  Widget build(BuildContext context) {
    Widget bar(String n, int i) => Bar(n, c.keySet[i], 0, 1, '${(c.keySet[i] * 100).round()}', mid: const [0.6, 0.35, 0.9][i], onStart: ed.begin, onEnd: ed.commit, onChanged: (v) {
          c.keySet[i] = v;
          ed.live();
        });
    Widget dot(List<double> k, String name) => Tooltip(
          message: name,
          child: GestureDetector(
            onTap: () => ed.edit(() {
              c.key = true;
              c.keyCol = [...k];
            }),
            child: Container(
              width: 38,
              height: 38,
              margin: const EdgeInsets.only(right: 10),
              decoration: BoxDecoration(shape: BoxShape.circle, color: Color.from(alpha: 1, red: k[0], green: k[1], blue: k[2]), border: Border.all(color: Colors.white54, width: 1.5)),
            ),
          ),
        );
    return ListView(padding: const EdgeInsets.fromLTRB(18, 12, 18, 12), children: [
      Row(children: [
        Pill('Off', !c.key, () => ed.edit(() => c.key = false)),
        Pill('Auto', false, _auto),
        dot(const [0.0, 0.85, 0.25], 'Green'),
        dot(const [0.05, 0.25, 0.9], 'Blue'),
        const Spacer(),
        if (c.key) Container(width: 46, height: 30, decoration: BoxDecoration(color: Color.from(alpha: 1, red: c.keyCol[0], green: c.keyCol[1], blue: c.keyCol[2]), borderRadius: BorderRadius.circular(8), border: Border.all(color: K.gold, width: 1.5))),
      ]),
      const SizedBox(height: 8),
      if (c.key) ...[bar('Strength', 0), bar('Soft edge', 1), bar('Clean edge', 2)],
      if (ed.layer == null) const Text('To put a person over another video, add the green screen video with "Add layer".', style: TextStyle(color: K.dim, fontSize: 12.5)),
    ]);
  }
}

class _Transitions extends StatelessWidget {
  final Ed ed;
  final Shot c;
  const _Transitions(this.ed, this.c);
  void _play() {
    final at = ed.p.startOf(ed.clipIndex);
    ed.seek(math.max(0, at - 500));
    Future.delayed(const Duration(milliseconds: 420), () {
      if (!ed.playing.value && ed.panel == 'transition') ed.toggle();
      Future.delayed(Duration(milliseconds: 1300 + c.trMs), () {
        if (ed.playing.value && ed.panel == 'transition') Engine.pause();
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    if (ed.clipIndex == 0) return const Center(child: Text('A transition goes between two clips.\nSelect the second clip.', textAlign: TextAlign.center, style: TextStyle(color: K.dim)));
    final prev = ed.p.clips[ed.clipIndex - 1];
    final top = math.max(300, math.min(2000, (math.min(c.durMs, prev.durMs) * 0.8).round())).toDouble();
    return _Shelf(
      groups: _groups(transitions.map((e) => e.group)),
      start: transitions.where((e) => e.id == c.tr).firstOrNull?.group ?? transitions.first.group,
      tiles: (g) => [
        _Tile(null, 'None', c.tr.isEmpty, () => ed.edit(() => c.tr = '')),
        for (final t in transitions.where((e) => e.group == g))
          _Tile('t_${t.id}', t.name, c.tr == t.id, () {
            ed.edit(() {
              c.tr = t.id;
              if (c.trMs == 0) c.trMs = math.min(700, top.round());
            });
            _play();
          }),
      ],
      bars: [
        if (c.tr.isNotEmpty)
          Bar('Time', c.trMs.toDouble(), 200, top, '${(c.trMs / 1000).toStringAsFixed(1)}s', onStart: ed.begin, onEnd: () {
            ed.commit();
            _play();
          }, onChanged: (v) {
            c.trMs = (v / 100).round() * 100;
            ed.refresh();
          }),
      ],
    );
  }
}

class _Filters extends StatelessWidget {
  final Ed ed;
  final Shot c;
  const _Filters(this.ed, this.c);
  @override
  Widget build(BuildContext context) => _Shelf(
        groups: _groups(filters.map((e) => e.group)),
        start: filters.where((e) => e.id == c.filter).firstOrNull?.group ?? filters.first.group,
        tiles: (g) => [
          _Tile('none', 'None', c.filter.isEmpty, () => ed.edit(() => c.filter = '')),
          for (final f in filters.where((e) => e.group == g)) _Tile('f_${f.id}', f.name, c.filter == f.id, () => ed.edit(() => c.filter = f.id)),
        ],
        bars: [
          if (c.filter.isNotEmpty)
            Bar('Strength', c.fi, 0, 1, '${(c.fi * 100).round()}', onStart: ed.begin, onEnd: ed.commit, onChanged: (v) {
              c.fi = v;
              ed.live();
            }),
        ],
      );
}

class _Effects extends StatelessWidget {
  final Ed ed;
  final Shot c;
  const _Effects(this.ed, this.c);
  @override
  Widget build(BuildContext context) => _Shelf(
        groups: _groups(effects.map((e) => e.group)),
        start: effects.where((e) => e.id == c.fx).firstOrNull?.group ?? effects.first.group,
        tiles: (g) => [
          _Tile('none', 'None', c.fx == 0, () => ed.edit(() => c.fx = 0)),
          for (final f in effects.where((e) => e.group == g)) _Tile('e_${f.id}', f.name, c.fx == f.id, () => ed.edit(() => c.fx = f.id)),
        ],
        bars: [
          if (c.fx > 0 && !const {8, 10, 11, 12}.contains(c.fx))
            Bar('Strength', c.fxi, 0.05, 1, '${(c.fxi * 100).round()}', onStart: ed.begin, onEnd: ed.commit, onChanged: (v) {
              c.fxi = v;
              ed.live();
            }),
        ],
      );
}

class _Adjust extends StatefulWidget {
  final Ed ed;
  final Shot c;
  const _Adjust(this.ed, this.c);
  @override
  State<_Adjust> createState() => _AdjustState();
}

class _AdjustState extends State<_Adjust> {
  static const l = <(String, IconData, int, bool)>[
    ('Brightness', Icons.light_mode_rounded, 0, true), ('Contrast', Icons.contrast_rounded, 1, true), ('Saturation', Icons.palette_rounded, 2, true), ('Vibrance', Icons.colorize_rounded, 17, true),
    ('Exposure', Icons.exposure_rounded, 3, true), ('Brilliance', Icons.flare_rounded, 12, true), ('Highlights', Icons.wb_sunny_outlined, 6, true), ('Shadows', Icons.nights_stay_rounded, 7, true),
    ('Whites', Icons.circle_outlined, 13, true), ('Blacks', Icons.circle, 14, true), ('Warmth', Icons.thermostat_rounded, 4, true), ('Tint', Icons.water_drop_rounded, 5, true), ('Hue', Icons.color_lens_rounded, 11, true),
    ('Sharpen', Icons.change_history_rounded, 8, false), ('Clarity', Icons.hdr_strong_rounded, 15, true), ('Texture', Icons.texture_rounded, 43, true), ('Dehaze', Icons.foggy, 42, true), ('Grain', Icons.grain_rounded, 16, false), ('Fade', Icons.blur_linear_rounded, 10, false), ('Vignette', Icons.vignette_rounded, 9, false),
  ];
  static const colours = [0xFFFF4B4B, 0xFFFF9A3D, 0xFFFFE04A, 0xFF4CD964, 0xFF35D6E0, 0xFF4C7DFF, 0xFF9B5CFF, 0xFFFF4FC3];
  int i = 0, h = 0;
  String tab = 'Adjust';
  bool get hsl => tab == 'HSL';
  bool busy = false;

  Future<void> _auto(bool all) async {
    setState(() => busy = true);
    await autoAdjust(widget.ed, all ? [...widget.ed.p.clips, ...widget.ed.p.layers] : [widget.c]);
    if (mounted) setState(() => busy = false);
  }

  Widget _bar(String name, int k, bool both) {
    final c = widget.c, ed = widget.ed;
    return Bar(name, c.adj[k], both ? -1 : 0, 1, '${c.adj[k] > 0 && both ? '+' : ''}${(c.adj[k] * 100).round()}', mid: 0, onStart: ed.begin, onEnd: ed.commit, onChanged: (v) {
      c.adj[k] = v.abs() < 0.02 ? 0 : v;
      ed.live();
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c, ed = widget.ed;
    return Column(children: [
      const SizedBox(height: 8),
      SizedBox(
        height: 38,
        child: Row(children: [
          const SizedBox(width: 14),
          Expanded(
            child: ListView(scrollDirection: Axis.horizontal, children: [
              for (final x in const ['Adjust', 'HSL', 'Curve', 'Grading']) Pill(x, tab == x, () => setState(() => tab = x)),
            ]),
          ),
          if (busy)
            const Padding(padding: EdgeInsets.symmetric(horizontal: 14), child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5)))
          else ...[
            TextButton.icon(onPressed: () => _auto(false), icon: const Icon(Icons.auto_awesome_rounded, size: 18), label: const Text('Auto')),
            if (ed.p.clips.length + ed.p.layers.length > 1) TextButton(onPressed: () => _auto(true), child: const Text('Auto all')),
          ],
          IconButton(tooltip: 'Reset', onPressed: () => ed.edit(() => c.adj = List.filled(53, 0.0, growable: true)), icon: const Icon(Icons.restart_alt_rounded)),
          const SizedBox(width: 6),
        ]),
      ),
      if (tab == 'Curve')
        Expanded(child: _Curve(ed, c))
      else if (tab == 'Grading')
        Expanded(
          child: ListView(padding: const EdgeInsets.fromLTRB(18, 10, 18, 8), children: [
            for (final (n, k) in const [('Shadows', 44), ('Highlights', 46)]) ...[
              Text(n, style: const TextStyle(color: K.gold, fontWeight: FontWeight.w600)),
              _Hue(c.adj[k], (v) {
                c.adj[k] = v;
                if (c.adj[k + 1] == 0) c.adj[k + 1] = 0.35;
                ed.live();
              }, ed.begin, ed.commit),
              _bar('Amount', k + 1, false),
            ],
          ]),
        )
      else if (!hsl) ...[
        const SizedBox(height: 8),
        SizedBox(
          height: 88,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 8), children: [
            for (var n = 0; n < l.length; n++)
              Semantics(
                button: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setState(() => i = n),
                  child: SizedBox(
                    width: 74,
                    child: Column(children: [
                      Container(
                        width: 52,
                        height: 52,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(shape: BoxShape.circle, color: K.card, border: Border.all(color: n == i ? K.gold : K.line, width: n == i ? 2 : 1)),
                        // a changed one shows its number in place of the picture
                        child: c.adj[l[n].$3] == 0
                            ? Icon(l[n].$2, size: 22, color: n == i ? K.gold : K.text)
                            : Text('${(c.adj[l[n].$3] * 100).round()}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: K.gold)),
                      ),
                      const SizedBox(height: 6),
                      Text(l[n].$1, maxLines: 1, style: TextStyle(fontSize: 11.5, color: n == i ? K.gold : const Color(0xFFCBD0DB))),
                    ]),
                  ),
                ),
              ),
          ]),
        ),
        const SizedBox(height: 6),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 18), child: _bar(l[i].$1, l[i].$3, l[i].$4)),
      ] else ...[
        const SizedBox(height: 6),
        SizedBox(
          height: 48,
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            for (var n = 0; n < 8; n++)
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => setState(() => h = n),
                child: SizedBox(
                  width: 42,
                  height: 48,
                  child: Center(
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(color: Color(colours[n]), shape: BoxShape.circle, border: Border.all(color: n == h ? Colors.white : Colors.transparent, width: 3)),
                      child: c.adj.sublist(18 + n * 3, 21 + n * 3).any((v) => v != 0) ? const Icon(Icons.check_rounded, size: 17, color: Colors.black) : null,
                    ),
                  ),
                ),
              ),
          ]),
        ),
        Expanded(
          child: ListView(padding: const EdgeInsets.symmetric(horizontal: 18), children: [_bar('Hue', 18 + h * 3, true), _bar('Saturation', 19 + h * 3, true), _bar('Light', 20 + h * 3, true)]),
        ),
      ],
    ]);
  }
}

/// Colour strip.
class _Hue extends StatelessWidget {
  final double v;
  final ValueChanged<double> set;
  final VoidCallback start, end;
  const _Hue(this.v, this.set, this.start, this.end);
  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (_, b) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) {
            start();
            set((d.localPosition.dx / b.maxWidth).clamp(0.0, 0.999));
            end();
          },
          onHorizontalDragStart: (_) => start(),
          onHorizontalDragUpdate: (d) => set((d.localPosition.dx / b.maxWidth).clamp(0.0, 0.999)),
          onHorizontalDragEnd: (_) => end(),
          child: SizedBox(
            height: 40,
            child: Stack(alignment: Alignment.centerLeft, children: [
              Container(height: 14, decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), gradient: LinearGradient(colors: [for (var i = 0; i <= 12; i++) HSVColor.fromAHSV(1, i * 30 % 360, 0.85, 1).toColor()]))),
              Positioned(
                left: v * (b.maxWidth - 24),
                child: Container(width: 24, height: 24, decoration: BoxDecoration(shape: BoxShape.circle, color: HSVColor.fromAHSV(1, v * 360 % 360, 0.85, 1).toColor(), border: Border.all(color: Colors.white, width: 3))),
              ),
            ]),
          ),
        ),
      );
}

/// Light curve with five points: dark on the left, bright on the right.
class _Curve extends StatefulWidget {
  final Ed ed;
  final Shot c;
  const _Curve(this.ed, this.c);
  @override
  State<_Curve> createState() => _CurveState();
}

class _CurveState extends State<_Curve> {
  int at = 2;
  @override
  Widget build(BuildContext context) {
    final a = widget.c.adj, ed = widget.ed;
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 12),
      child: Row(children: [
        Expanded(
          child: LayoutBuilder(
            builder: (_, b) => GestureDetector(
              onPanDown: (d) => setState(() => at = (d.localPosition.dx / b.maxWidth * 4).round().clamp(0, 4)),
              onPanStart: (_) => ed.begin(),
              onPanUpdate: (d) => setState(() {
                a[48 + at] = (a[48 + at] - d.delta.dy / b.maxHeight * 4).clamp(-1.0, 1.0);
                ed.live();
              }),
              onPanEnd: (_) => ed.commit(),
              child: CustomPaint(size: Size.infinite, painter: _CurvePaint(a.sublist(48, 53), at)),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(const ['Blacks', 'Darks', 'Middle', 'Lights', 'Whites'][at], style: const TextStyle(color: K.dim, fontSize: 12.5)),
          Text('${(a[48 + at] * 100).round()}', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700, color: K.gold)),
          TextButton(
            onPressed: () => ed.edit(() {
              const s = [-0.12, -0.32, 0.0, 0.32, 0.10];
              for (var i = 0; i < 5; i++) {
                a[48 + i] = s[i];
              }
            }),
            child: const Text('S curve'),
          ),
        ]),
      ]),
    );
  }
}

class _CurvePaint extends CustomPainter {
  final List<double> p;
  final int at;
  _CurvePaint(this.p, this.at);
  double f(double x) {
    var y = x;
    for (var i = 0; i < 5; i++) {
      final t = (1 - (x - i / 4).abs() * 4).clamp(0.0, 1.0);
      y += t * t * (3 - 2 * t) * p[i] * 0.25;
    }
    return y.clamp(0.0, 1.0);
  }

  @override
  void paint(Canvas c, Size s) {
    c.drawRRect(RRect.fromRectAndRadius(Offset.zero & s, const Radius.circular(12)), Paint()..color = K.card);
    final g = Paint()..color = K.line;
    for (var i = 1; i < 4; i++) {
      c.drawLine(Offset(s.width * i / 4, 0), Offset(s.width * i / 4, s.height), g);
      c.drawLine(Offset(0, s.height * i / 4), Offset(s.width, s.height * i / 4), g);
    }
    c.drawLine(Offset(0, s.height), Offset(s.width, 0), g);
    final l = Path()..moveTo(0, s.height * (1 - f(0)));
    for (var i = 1; i <= 60; i++) {
      l.lineTo(s.width * i / 60, s.height * (1 - f(i / 60)));
    }
    c.drawPath(
        l,
        Paint()
          ..color = K.gold
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5);
    for (var i = 0; i < 5; i++) {
      final o = Offset((s.width * i / 4).clamp(8, s.width - 8), s.height * (1 - f(i / 4)));
      c.drawCircle(o, i == at ? 9 : 6, Paint()..color = i == at ? K.gold : Colors.white);
    }
  }

  @override
  bool shouldRepaint(_CurvePaint o) => true;
}

/// Looks at each video and sets light, contrast and colours that suit it.
Future<void> autoAdjust(Ed ed, List<Shot> l) async {
  final done = <Shot, Map<int, double>>{};
  for (final c in l) {
    final hist = List.filled(256, 0);
    var n = 0, sat = 0.0, gr = 0.0, gg = 0.0, gb = 0.0, gn = 0;
    for (final f in c.image ? const [0.0] : const [0.15, 0.5, 0.85]) {
      final b = await Engine.thumbBytes(c.uri, c.image, c.image ? 0 : (c.inMs + (c.outMs - c.inMs) * f).round(), 160);
      if (b == null) continue;
      final im = (await (await ui.instantiateImageCodec(b)).getNextFrame()).image;
      final d = (await im.toByteData())!;
      for (var i = 0; i + 3 < d.lengthInBytes; i += 8) {
        final r = d.getUint8(i), g = d.getUint8(i + 1), bl = d.getUint8(i + 2);
        hist[(0.2126 * r + 0.7152 * g + 0.0722 * bl).round().clamp(0, 255)]++;
        n++;
        final hi = math.max(r, math.max(g, bl)), lo = math.min(r, math.min(g, bl)), s = hi == 0 ? 0.0 : (hi - lo) / hi;
        sat += s;
        // nearly grey places show the colour of the light
        if (s < 0.28 && hi > 50 && hi < 245) {
          gr += r;
          gg += g;
          gb += bl;
          gn++;
        }
      }
      im.dispose();
    }
    if (n == 0) continue;
    double at(double part) {
      var s = 0;
      for (var i = 0; i < 256; i++) {
        s += hist[i];
        if (s >= n * part) return i / 255;
      }
      return 1;
    }

    final mid = at(0.5), dark = at(0.02), light = at(0.98), low = at(0.12);
    sat /= n;
    double r2(double v) => (v * 100).round() / 100;
    final ev = (math.log(0.46 / math.max(0.06, mid)) / math.ln2 * 0.55).clamp(-0.5, 0.7);
    final m = <int, double>{
      3: r2(ev / 1.1),
      1: r2(((0.86 / math.max(0.2, light - dark) - 1) * 0.5).clamp(0.04, 0.32)),
      6: light > 0.96 ? -0.28 : 0,
      7: low < 0.10 ? 0.24 : 0.08,
      42: dark > 0.14 ? r2(math.min(0.5, (dark - 0.10) * 2)) : 0,
      17: r2(sat < 0.22 ? 0.36 : (sat < 0.4 ? 0.24 : 0.10)),
      15: 0.16,
      8: 0.14,
    };
    if (gn > n * 0.03) {
      final a = (gr + gg + gb) / gn / 3 / 255;
      m[4] = r2((-(gr - gb) / gn / 255 / math.max(0.25, a) * 0.9).clamp(-0.32, 0.32));
      m[5] = r2(((gg - (gr + gb) / 2) / gn / 255 / math.max(0.25, a) * 1.6).clamp(-0.25, 0.25));
    }
    done[c] = m;
  }
  if (done.isEmpty) return;
  ed.edit(() {
    done.forEach((c, m) => m.forEach((k, v) => c.adj[k] = v));
  });
}

class _ClipAnim extends StatefulWidget {
  final Ed ed;
  final Shot c;
  const _ClipAnim(this.ed, this.c);
  @override
  State<_ClipAnim> createState() => _ClipAnimState();
}

class _ClipAnimState extends State<_ClipAnim> {
  bool out = false;
  static const n = ['None', 'Fade', 'Zoom out', 'Zoom in', 'From left', 'From right', 'From top', 'From bottom', 'Spin', 'Bounce'];
  bool slow = false;
  static const moves = ['None', 'Closer', 'Away', 'To left', 'To right', 'Up', 'Turn'];
  @override
  Widget build(BuildContext context) {
    final c = widget.c, ed = widget.ed;
    final v = out ? c.aout : c.ain, d = out ? c.aoutd : c.aind;
    final tabs = Row(children: [
      Pill('Start', !out && !slow, () => setState(() => out = slow = false)),
      Pill('End', out && !slow, () => setState(() {
            out = true;
            slow = false;
          })),
      Pill('Cinematic move', slow, () => setState(() => slow = true)),
    ]);
    if (slow) {
      return ListView(padding: const EdgeInsets.fromLTRB(18, 12, 18, 12), children: [
        tabs,
        const SizedBox(height: 14),
        Wrap(runSpacing: 8, children: [for (var i = 0; i < moves.length; i++) Pill(moves[i], c.move == i, () => ed.edit(() => c.move = i))]),
        const SizedBox(height: 10),
        const Text('The picture moves slowly for its whole length.', style: TextStyle(color: K.dim, fontSize: 12.5)),
      ]);
    }
    return ListView(padding: const EdgeInsets.fromLTRB(18, 12, 18, 12), children: [
      tabs,
      const SizedBox(height: 14),
      Wrap(runSpacing: 8, children: [
        for (var i = 0; i < n.length; i++)
          Pill(n[i], v == i, () {
            ed.edit(() => out ? c.aout = i : c.ain = i);
            final s = ed.clipStart;
            ed.seek(out ? math.max(s, s + c.durMs - 1200).toDouble() : s.toDouble());
            Future.delayed(const Duration(milliseconds: 300), () {
              if (!ed.playing.value && ed.panel == 'clipanim') ed.toggle();
            });
          }),
      ]),
      if (v > 0)
        Bar('Time', d, 0.1, math.max(0.2, math.min(3, c.durMs / 2000)), '${d.toStringAsFixed(1)}s', onStart: ed.begin, onEnd: ed.commit, onChanged: (x) {
          out ? c.aoutd = x : c.aind = x;
          ed.live();
        }),
    ]);
  }
}

class _OverAnim extends StatefulWidget {
  final Ed ed;
  final Over o;
  const _OverAnim(this.ed, this.o);
  @override
  State<_OverAnim> createState() => _OverAnimState();
}

class _OverAnimState extends State<_OverAnim> {
  int k = 0;
  @override
  Widget build(BuildContext context) {
    final o = widget.o, ed = widget.ed;
    final names = [inAnims, outAnims, loopAnims][k];
    final v = [o.ain, o.aout, o.loop, o.deco][k];
    void show() {
      ed.seek(math.max(o.startMs, k == 1 ? o.endMs - 1800 : o.startMs).toDouble());
      Future.delayed(const Duration(milliseconds: 300), () {
        if (!ed.playing.value && ed.panel == 'overanim') ed.toggle();
      });
    }

    Widget pill(int i, String n) => Pill(n, v == i, () {
          ed.edit(() => switch (k) { 0 => o.ain = i, 1 => o.aout = i, 2 => o.loop = i, _ => o.deco = i });
          show();
        });
    final text = o.kind == 'text';
    return ListView(padding: const EdgeInsets.fromLTRB(18, 12, 18, 12), children: [
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [for (var i = 0; i < (text ? 4 : 3); i++) Pill(['Start', 'End', 'Repeat', 'Light and particles'][i], k == i, () => setState(() => k = i))]),
      ),
      const SizedBox(height: 14),
      if (k < 2 && text) ...[
        const Text('Letter by letter', style: TextStyle(color: K.gold, fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        Wrap(runSpacing: 8, children: [for (final (i, n) in letterAnims) pill(i, n)]),
        const SizedBox(height: 12),
        const Text('Whole text', style: TextStyle(color: K.gold, fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
      ],
      if (k < 3) Wrap(runSpacing: 8, children: [for (var i = 0; i < names.length; i++) pill(i, names[i])]),
      if (k == 3) ...[
        Wrap(runSpacing: 8, children: [for (var i = 0; i < decos.length; i++) pill(i, decos[i])]),
        const SizedBox(height: 12),
        if (o.deco > 0) Colours(o.decoColor, (c) => ed.edit(() => o.decoColor = c)),
      ],
    ]);
  }
}

class TextPanel extends StatefulWidget {
  final Ed ed;
  final Over o;
  const TextPanel(this.ed, this.o, {super.key});
  @override
  State<TextPanel> createState() => _TextPanelState();
}

class _TextPanelState extends State<TextPanel> {
  late final t = TextEditingController(text: widget.o.text);
  String tab = 'Cinema';
  Ed get ed => widget.ed;
  Over get o => ed.over ?? widget.o;

  @override
  void initState() {
    super.initState();
    ed.begin();
    t.selection = TextSelection(baseOffset: 0, extentOffset: o.text == 'Your text' ? t.text.length : 0);
  }

  @override
  void dispose() {
    t.dispose();
    final e = ed;
    WidgetsBinding.instance.addPostFrameCallback((_) => e.commit());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
          child: TextField(
            controller: t,
            minLines: 1,
            maxLines: 2,
            style: const TextStyle(fontSize: 16),
            decoration: InputDecoration(
              hintText: 'Type here / ఇక్కడ రాయండి',
              filled: true,
              fillColor: K.card,
              isDense: true,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              suffixIcon: IconButton(icon: const Icon(Icons.keyboard_hide_rounded), tooltip: 'Close keyboard', onPressed: () => FocusScope.of(context).unfocus()),
            ),
            onChanged: (v) {
              o.text = v;
              ed.live();
            },
          ),
        ),
        SizedBox(
          height: 40,
          child: Row(children: [
            const SizedBox(width: 6),
            for (final x in ['Cinema', 'Font', 'Style', 'Colour', 'Outline'])
              TextButton(
                onPressed: () {
                  FocusScope.of(context).unfocus();
                  setState(() => tab = x);
                },
                style: TextButton.styleFrom(foregroundColor: x == tab ? K.gold : K.dim),
                child: Text(x, style: TextStyle(fontWeight: x == tab ? FontWeight.w700 : FontWeight.w500)),
              ),
            const Spacer(),
            IconButton(
              tooltip: 'Align',
              icon: Icon([Icons.format_align_left_rounded, Icons.format_align_center_rounded, Icons.format_align_right_rounded][o.align], color: K.dim),
              onPressed: () {
                o.align = (o.align + 1) % 3;
                ed.live();
              },
            ),
          ]),
        ),
        Expanded(child: _tab()),
      ]);

  Widget _tab() {
    void live(void Function() f) {
      f();
      ed.live();
    }

    switch (tab) {
      case 'Cinema':
        return GridView(
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 130, mainAxisExtent: 66, crossAxisSpacing: 8, mainAxisSpacing: 8),
          children: [
            for (final (n, f, s, a) in cinema)
              GestureDetector(
                onTap: () => live(() {
                  o.font = f;
                  o.ain = a;
                  applyStyle(o, s);
                }),
                child: Container(
                  alignment: Alignment.center,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF34302C), Color(0xFF131110)]),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: o.font == f && o.color == s['color'] ? K.gold : Colors.transparent, width: 2),
                  ),
                  child: FittedBox(fit: BoxFit.scaleDown, child: _word(n, f, s)),
                ),
              ),
          ],
        );
      case 'Font':
        return GridView(
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 130, mainAxisExtent: 50, crossAxisSpacing: 8, mainAxisSpacing: 8),
          children: [
            for (final (f, n) in fonts)
              GestureDetector(
                onTap: () => live(() => o.font = f),
                child: Container(
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: K.card, borderRadius: BorderRadius.circular(10), border: Border.all(color: o.font == f ? K.gold : Colors.transparent, width: 2)),
                  child: Text(n, maxLines: 1, style: TextStyle(fontFamily: f, fontSize: 18)),
                ),
              ),
          ],
        );
      case 'Style':
        return GridView(
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 90, mainAxisExtent: 64, crossAxisSpacing: 8, mainAxisSpacing: 8),
          children: [
            for (final s in textStyles)
              GestureDetector(
                onTap: () => live(() => applyStyle(o, s)),
                child: Container(
                  decoration: BoxDecoration(color: const Color(0xFF343947), borderRadius: BorderRadius.circular(10)),
                  child: Center(child: _sample(s)),
                ),
              ),
          ],
        );
      case 'Colour':
        return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 10), children: [
          Colours(o.color, (v) => live(() {
                o.color = v;
                o.color2 = 0;
              })),
          const SizedBox(height: 10),
          const Text('Box behind the text', style: TextStyle(color: K.dim, fontSize: 13)),
          Bar('Box', o.boxA, 0, 1, '${(o.boxA * 100).round()}', onStart: () {}, onEnd: () {}, onChanged: (v) => live(() => o.boxA = v < 0.03 ? 0 : v)),
          if (o.boxA > 0) Colours(o.boxColor, (v) => live(() => o.boxColor = v)),
        ]);
      default:
        return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 10), children: [
          Bar('Outline', o.stroke, 0, 0.25, '${(o.stroke * 400).round()}', onStart: () {}, onEnd: () {}, onChanged: (v) => live(() => o.stroke = v < 0.008 ? 0 : v)),
          if (o.stroke > 0) Colours(o.strokeColor, (v) => live(() => o.strokeColor = v)),
          const SizedBox(height: 6),
          Row(children: [
            Pill('Shadow', o.shadow, () => live(() => o.shadow = !o.shadow)),
            Pill('Glow', o.glow != 0, () => live(() => o.glow = o.glow == 0 ? 0xFFFF2E93 : 0)),
          ]),
          const SizedBox(height: 8),
          if (o.glow != 0) Colours(o.glow, (v) => live(() => o.glow = v)),
          Bar('Size', o.scale, 0.2, 5, '${(o.scale * 100).round()}%', mid: 1, onStart: () {}, onEnd: () {}, onChanged: (v) => live(() => o.scale = v)),
        ]);
    }
  }

  Widget _word(String n, String f, Map<String, dynamic> s) {
    // plain letters: fourteen real titles with their soft shadows would make a small phone wait
    final a = Color(s['color']), b = Color(s['color2'] ?? s['color']);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: ShaderMask(
        blendMode: BlendMode.srcIn,
        shaderCallback: (r) => LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [a, b]).createShader(r),
        child: Text(n, maxLines: 1, style: TextStyle(fontFamily: f, fontFamilyFallback: const ['NotoTelugu'], fontSize: 25, height: 1.3, color: Colors.white)),
      ),
    );
  }

  Widget _sample(Map<String, dynamic> s) {
    final x = Over.fromJson({'text': 'Aa', 'font': 'Outfit'});
    applyStyle(x, s);
    final a = OverArt(x, 340);
    return SizedBox(width: a.size.width, height: a.size.height, child: CustomPaint(painter: OverPaint(a)));
  }
}

class _Stickers extends StatelessWidget {
  final Ed ed;
  const _Stickers(this.ed);
  static const l =
      '😀 😂 🤣 😍 🥰 😎 🤩 😘 😇 🤔 😴 😭 😡 🤯 🥳 😱 🙏 👍 👎 👏 🙌 💪 👌 ✌️ 🤝 👋 👉 👈 👆 👇 ❤️ 🧡 💛 💚 💙 💜 🖤 💔 💕 💯 🔥 ✨ ⭐ 🌟 ⚡ 💥 💫 🎉 🎊 🎁 🎂 🎈 🏆 🥇 👑 💎 🌹 🌸 🌺 🌻 🍀 🌴 🌙 ☀️ 🌈 ☁️ ❄️ 🌊 🦋 🐦 🐘 🦁 🐅 🐄 🐓 🐕 🐈 🍛 🍕 🍔 🍦 ☕ 🥭 🍌 🥥 🌶️ 🚗 🏍️ 🚜 ✈️ 🚀 🏠 📷 🎬 🎵 🎤 🎧 📱 💻 💰 💸 🛒 📢 🔔 ✅ ❌ ❓ ❗ ➡️ ⬅️ ⬆️ ⬇️ 📍 ⏰ 🇮🇳 🪔 🕉️ 🛕 🎆 🎇 🏏 ⚽';
  @override
  Widget build(BuildContext context) {
    final e = l.split(' ');
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 2),
        child: SizedBox(
          width: double.infinity,
          height: 44,
          child: FilledButton.tonalIcon(
            style: FilledButton.styleFrom(backgroundColor: K.card, foregroundColor: K.text),
            onPressed: () => addPhoto(ed),
            icon: const Icon(Icons.add_photo_alternate_rounded),
            label: const Text('Photo or logo from phone'),
          ),
        ),
      ),
      Expanded(
        child: GridView.builder(
          padding: const EdgeInsets.all(12),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 58, mainAxisExtent: 52),
          itemCount: e.length,
          itemBuilder: (_, i) => InkResponse(
            onTap: () {
              ed.addOver({'kind': 'emoji', 'text': e[i], 'shadow': false, 'y': 0.35});
              ed.open('');
            },
            child: Center(child: Text(e[i], style: const TextStyle(fontSize: 31))),
          ),
        ),
      ),
    ]);
  }
}

Future<void> addPhoto(Ed ed) async {
  final l = await Engine.pick('photo');
  if (l.isEmpty) return;
  final m = l.first;
  ed.addOver({'kind': 'photo', 'uri': m['uri'], 'aspect': (m['w'] as num) / math.max(1, m['h'] as num), 'shadow': false});
  ed.open('');
}

class _Voice extends StatefulWidget {
  final Ed ed;
  const _Voice(this.ed);
  @override
  State<_Voice> createState() => _VoiceState();
}

class _VoiceState extends State<_Voice> {
  bool on = false, busy = false;
  int from = 0;
  final w = Stopwatch();
  Timer? tick;
  Ed get ed => widget.ed;

  Future<void> _go() async {
    if (busy) return;
    busy = true;
    if (!on) {
      from = ed.t.value.round();
      if (ed.playing.value) await Engine.pause();
      final ok = await Engine.recStart();
      if (!mounted) return;
      if (!ok) {
        toast(context, 'Allow the microphone to record your voice.');
      } else {
        w
          ..reset()
          ..start();
        tick = Timer.periodic(const Duration(milliseconds: 100), (_) => setState(() {}));
        setState(() => on = true);
      }
    } else {
      await _stop();
      ed.open('');
    }
    busy = false;
  }

  Future<void> _stop() async {
    tick?.cancel();
    w.stop();
    on = false;
    final u = await Engine.recStop();
    if (u == null) return;
    final m = await Engine.probe(u);
    if (m == null) return;
    ed.t.value = from.toDouble();
    final v = {...m, 'name': 'Voice ${mmss(m['srcMs'] as num)}'};
    Library.add(v);
    ed.addAudio([v], kind: 'voice');
  }

  @override
  void dispose() {
    if (on) _stop();
    tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Text(on ? mmss(w.elapsedMilliseconds) : 'Tap to start', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: on ? K.red : K.text)),
        const SizedBox(height: 16),
        Semantics(
          button: true,
          label: on ? 'Stop' : 'Record',
          child: GestureDetector(
            onTap: _go,
            child: Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 4)),
              alignment: Alignment.center,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: on ? 32 : 64,
                height: on ? 32 : 64,
                decoration: BoxDecoration(color: K.red, borderRadius: BorderRadius.circular(on ? 8 : 34)),
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        const Text('It is added at the playhead.', style: TextStyle(color: K.dim)),
      ]);
}

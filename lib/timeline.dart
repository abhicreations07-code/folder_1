import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'engine.dart';
import 'models.dart';
import 'state.dart';
import 'ui.dart';

const _ruler = 24.0, _main = 60.0, _lane = 32.0, _film = 46.0, _gap = 6.0, _edge = 20.0;

/// Time runs under a fixed playhead: drag to move, pinch to zoom.
class Timeline extends StatefulWidget {
  final Ed ed;
  final VoidCallback onAdd;
  const Timeline(this.ed, {super.key, required this.onAdd});
  @override
  State<Timeline> createState() => _TimelineState();
}

class _TimelineState extends State<Timeline> with SingleTickerProviderStateMixin {
  Ed get ed => widget.ed;
  double pps = 64; // pixels for one second
  double vy = 0, _pps0 = 64;
  double width = 400;
  late final AnimationController _fling = AnimationController.unbounded(vsync: this)..addListener(_onFling);

  // reorder
  int? _from;
  int _to = 0;
  double _finger = 0;
  // label shown while trimming or moving
  String? _tip;
  double? _snapAt;

  /// Room before 0:00, so the first handle can be touched too.
  static const pad = 60.0;
  double at(num ms) => px(ms) + pad;
  double px(num ms) => ms * pps / 1000;
  double ms(double x) => x * 1000 / pps;

  int _win = 0;

  /// Rebuild when another screenful comes into view, so only nearby pictures are drawn.
  void _moved() {
    final w = (px(ed.t.value) / math.max(1, width)).floor();
    if (w != _win && mounted) setState(() => _win = w);
  }

  (double, double) _near(double left) => ((_win - 0.6) * width - left, (_win + 1.6) * width - left);

  @override
  void initState() {
    super.initState();
    ed.t.addListener(_moved);
  }

  @override
  void dispose() {
    ed.t.removeListener(_moved);
    _fling.dispose();
    super.dispose();
  }

  void _onFling() {
    final m = ms(_fling.value);
    if (m <= 0 || m >= ed.p.durMs) _fling.stop();
    ed.seek(m);
  }

  /// Puts items that overlap on separate lanes.
  List<List<T>> lanes<T>(List<T> l, int Function(T) s, int Function(T) e) {
    final out = <List<T>>[];
    for (final x in [...l]..sort((a, b) => s(a) - s(b))) {
      final f = out.where((r) => e(r.last) <= s(x)).firstOrNull;
      f == null ? out.add([x]) : f.add(x);
    }
    return out;
  }

  /// The chosen bar is drawn last, so its handles stay above its neighbours.
  List<T> _lastOn<T>(List<T> l, String Function(T) id) => [...l.where((x) => id(x) != ed.selId), ...l.where((x) => id(x) == ed.selId)];

  double _snap(double start, double len, String id) {
    final marks = <double>[0, ed.t.value];
    var t = 0;
    for (final c in ed.p.clips) {
      marks.add((t += c.durMs).toDouble());
    }
    for (final a in ed.p.audio) {
      if (a.id != id) marks.addAll([a.startMs.toDouble(), a.endMs.toDouble()]);
    }
    for (final o in ed.p.overs) {
      if (o.id != id) marks.addAll([o.startMs.toDouble(), o.endMs.toDouble()]);
    }
    for (final l in ed.p.layers) {
      if (l.id != id) marks.addAll([l.startMs.toDouble(), l.endMs.toDouble()]);
    }
    double? best;
    var d = ms(16), at = 0.0;
    for (final m in marks) {
      for (final e in len == 0 ? [0.0] : [0.0, len]) {
        if ((start + e - m).abs() < d) {
          d = (start + e - m).abs();
          best = m - e;
          at = m;
        }
      }
    }
    if (best != null && _snapAt != at) HapticFeedback.selectionClick();
    _snapAt = best == null ? null : at;
    return best ?? start;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        width = box.maxWidth;
        final overL = lanes(ed.p.overs, (o) => o.startMs, (o) => o.endMs);
        final audL = lanes(ed.p.audio, (a) => a.startMs, (a) => a.endMs);
        final oy = _ruler + 6.0;
        final my = oy + overL.length * (_lane + _gap) + (overL.isEmpty ? 10 : 4);
        final layL = lanes(ed.p.layers, (l) => l.startMs, (l) => l.endMs);
        // the sound that belongs to the main videos lies right under them until it is unlinked
        final linked = ed.p.clips.any((c) => !c.image && c.hasAudio && !c.mute);
        final sy = my + _main + 3;
        final ly = my + _main + (linked ? 34 : 8);
        final ay = ly + layL.length * (_film + _gap) + 2;
        final full = ay + math.max(1, audL.length) * (_lane + _gap) + 16;
        final free = math.max(0.0, full - box.maxHeight);
        vy = vy.clamp(0, free);
        final lead = full < box.maxHeight ? math.min(26.0, (box.maxHeight - full) / 2) : 0.0;
        return ClipRect(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => ed.select(Sel.none),
            onScaleStart: (d) {
              _fling.stop();
              _pps0 = pps;
              ed.dragStart();
            },
            onScaleUpdate: (d) {
              if (d.pointerCount > 1) {
                setState(() => pps = (_pps0 * d.scale).clamp(8, 420));
              } else {
                ed.seek(ed.t.value - ms(d.focalPointDelta.dx));
                if (d.focalPointDelta.dy.abs() > d.focalPointDelta.dx.abs()) setState(() => vy = (vy - d.focalPointDelta.dy).clamp(0, free));
              }
            },
            onScaleEnd: (d) {
              ed.dragEnd();
              final v = -d.velocity.pixelsPerSecond.dx;
              if (v.abs() > 250 && d.pointerCount == 0) _fling.animateWith(ClampingScrollSimulation(position: px(ed.t.value), velocity: v));
            },
            child: Stack(children: [
              // The content box really moves (not only its picture), so every clip can be touched wherever it is.
              Positioned.fill(
                child: ValueListenableBuilder<double>(
                  valueListenable: ed.t,
                  builder: (_, t, child) => Stack(clipBehavior: Clip.none, children: [
                    Positioned(left: _from != null ? 0 : width / 2 - px(t) - pad, top: 0, bottom: 0, width: px(ed.p.durMs) + width + 400 + pad, child: child!),
                  ]),
                  child: RepaintBoundary(
                    child: AnimatedBuilder(
                      animation: ed,
                      builder: (_, __) => SizedBox.expand(
                        child: SizedBox(
                          child: Stack(clipBehavior: Clip.none, children: [
                            if (_from == null) Positioned(key: const ValueKey('ruler'), left: -width, top: 0, right: 0, height: _ruler, child: CustomPaint(painter: _Ruler(pps, ed.p.durMs, width + pad))),
                            Positioned(
                              key: const ValueKey('rows'),
                              left: 0,
                              right: 0,
                              top: lead - vy,
                              height: full,
                              child: Stack(clipBehavior: Clip.none, children: [
                                if (_from == null) ...[
                                  for (var l = 0; l < overL.length; l++)
                                    for (final o in _lastOn(overL[l], (x) => x.id)) ..._bar(o.id, Sel.over, o.startMs, o.endMs, oy + l * (_lane + _gap), _overBody(o), over: o),
                                  if (linked) ..._linked(sy),
                                  for (var l = 0; l < layL.length; l++)
                                    for (final c in _lastOn(layL[l], (x) => x.id)) ..._bar(c.id, Sel.layer, c.startMs, c.endMs, ly + l * (_film + _gap), _face(c, false, at: c.startMs), layer: c),
                                  for (var l = 0; l < audL.length; l++)
                                    for (final a in _lastOn(audL[l], (x) => x.id)) ..._bar(a.id, Sel.audio, a.startMs, a.endMs, ay + l * (_lane + _gap), _audioBody(a), audio: a),
                                ],
                                ..._clips(my),
                                // the place where two edges stick together
                                if (_snapAt != null) Positioned(key: const ValueKey('snap'), left: this.at(_snapAt!) - 1, top: 0, bottom: 0, width: 2, child: const ColoredBox(color: Color(0xFF35D6E0))),
                              ]),
                            ),
                          ]),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              // playhead
              if (_from == null)
                IgnorePointer(
                  child: Center(
                    child: Container(width: 2, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(2), boxShadow: const [BoxShadow(color: Color(0x99000000), blurRadius: 4)])),
                  ),
                ),
              // what each row is; stays at the left while the time moves
              if (_from == null)
                Positioned.fill(
                  child: IgnorePointer(
                    child: Stack(children: [
                      for (var l = 0; l < overL.length; l++) _name(lead - vy + oy + l * (_lane + _gap), _lane, _overName(overL[l]), overL[l].every((o) => o.kind == 'text') ? Icons.title_rounded : Icons.emoji_emotions_rounded, K.violet),
                      _name(lead - vy + my, _main, layL.isEmpty ? 'Video' : 'Video 1', Icons.movie_rounded, K.gold),
                      if (linked) _name(lead - vy + sy, 26, 'Sound', Icons.link_rounded, const Color(0xFF5CC8E8)),
                      for (var l = 0; l < layL.length; l++) _name(lead - vy + ly + l * (_film + _gap), _film, layL[l].every((c) => c.image) ? 'Photo ${l + 2}' : 'Video ${l + 2}', layL[l].every((c) => c.image) ? Icons.image_rounded : Icons.movie_rounded, K.gold),
                      for (var l = 0; l < audL.length; l++)
                        _name(lead - vy + ay + l * (_lane + _gap), _lane, '${audL[l].every((a) => a.kind == 'voice') ? 'Voice' : 'Audio'} ${l + 1}', audL[l].every((a) => a.kind == 'voice') ? Icons.mic_rounded : Icons.music_note_rounded, const Color(0xFF43D6C5)),
                      if (audL.isEmpty) _name(lead - vy + ay, _lane, 'Audio', Icons.music_note_rounded, K.dim),
                    ]),
                  ),
                ),
              if (_tip != null)
                Align(
                  alignment: Alignment.topCenter,
                  child: Container(
                    margin: const EdgeInsets.only(top: 2),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(color: K.gold, borderRadius: BorderRadius.circular(12)),
                    child: Text(_tip!, style: const TextStyle(color: K.ink, fontWeight: FontWeight.w700, fontSize: 12)),
                  ),
                ),
              if (_from == null)
                Positioned(
                  right: 10,
                  top: lead - vy + my + (_main - 44) / 2,
                  child: Material(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    elevation: 6,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: widget.onAdd,
                      child: const SizedBox(width: 44, height: 44, child: Icon(Icons.add_rounded, color: Colors.black, size: 28, semanticLabel: 'Add video or photo')),
                    ),
                  ),
                ),
            ]),
          ),
        );
      });

  String _overName(List<Over> l) => l.every((o) => o.kind == 'text') ? 'Text' : (l.every((o) => o.kind == 'photo') ? 'Photo' : (l.any((o) => o.kind == 'text') ? 'Text' : 'Sticker'));

  Widget _name(double top, double h, String text, IconData icon, Color c) => Positioned(
        left: 0,
        top: top,
        height: h,
        width: 54,
        child: Container(
          decoration: const BoxDecoration(
            color: Color(0xF2151517),
            borderRadius: BorderRadius.horizontal(right: Radius.circular(9)),
            boxShadow: [BoxShadow(color: Color(0x88000000), blurRadius: 6)],
          ),
          alignment: Alignment.center,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (h > 28) Icon(icon, size: h > 40 ? 17 : 13, color: c),
            if (h > 28) const SizedBox(height: 1),
            Text(text, maxLines: 1, softWrap: false, style: const TextStyle(fontSize: 10.5, height: 1.1, fontWeight: FontWeight.w600)),
          ]),
        ),
      );

  List<Widget> _linked(double y) {
    final out = <Widget>[];
    var t = 0;
    for (final c in ed.p.clips) {
      final s = t;
      t += c.durMs;
      if (c.image || !c.hasAudio || c.mute) continue;
      final a = Audio.fromJson({'uri': c.uri, 'srcMs': c.srcMs, 'startMs': s, 'inMs': c.inMs, 'outMs': c.outMs, 'speed': c.speed, 'volume': c.volume});
      out.add(Positioned(
        key: ValueKey('s${c.id}'),
        left: at(s) + 1,
        top: y,
        width: math.max(4, px(c.durMs) - 2),
        height: 26,
        child: GestureDetector(
          onTap: () => ed.select(Sel.clip, c.id),
          child: Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(color: const Color(0xFF17363F), borderRadius: BorderRadius.circular(7), border: Border.all(color: ed.selId == c.id ? K.gold : Colors.transparent, width: 1.5)),
            child: Stack(fit: StackFit.expand, children: [
              CustomPaint(painter: _Wave(a, pps, _near(px(s)))),
              const Align(alignment: Alignment.topLeft, child: Padding(padding: EdgeInsets.fromLTRB(5, 2, 0, 0), child: Icon(Icons.link_rounded, size: 12, semanticLabel: 'Linked sound'))),
            ]),
          ),
        ),
      ));
    }
    return out;
  }

  // ---- main track ----
  List<Widget> _clips(double y) {
    final p = ed.p;
    final out = <Widget>[];
    if (_from != null) {
      // Reorder: every clip is a square, the held one follows the finger.
      const s = 62.0;
      final order = [for (var i = 0; i < p.clips.length; i++) i]..removeAt(_from!);
      order.insert(_to, _from!);
      final base = (width - p.clips.length * s) / 2;
      final left = p.clips.length * s > width ? -(_finger / width) * (p.clips.length * s - width) : base;
      for (var k = 0; k < order.length; k++) {
        final i = order[k];
        if (i == _from) continue;
        out.add(AnimatedPositioned(
          key: ValueKey('r${p.clips[i].id}'),
          duration: const Duration(milliseconds: 160),
          left: left + k * s + 3,
          top: y + 2,
          width: s - 6,
          height: s - 6,
          child: _face(p.clips[i], false, square: true),
        ));
      }
      out.add(_clipBox(
        _from!,
        _finger - 34,
        y - 10,
        68,
        68,
        DecoratedBox(decoration: const BoxDecoration(boxShadow: [BoxShadow(color: Colors.black87, blurRadius: 16)]), child: _face(p.clips[_from!], true, square: true)),
      ));
      return out;
    }
    final grips = <Widget>[];
    var t = 0;
    for (var i = 0; i < p.clips.length; i++) {
      final c = p.clips[i];
      final start = t;
      final on = ed.sel == Sel.clip && ed.selId == c.id;
      out.add(_clipBox(i, at(t) + (i == 0 ? 0 : 1), y, math.max(4, px(c.durMs) - (i == 0 ? 1 : 2)), _main, _face(c, on, at: start)));
      t += c.durMs;
      if (on) {
        final e = t;
        grips.add(_handle('cl', at(start), y, _main, true, (d) => _trimClip(c, d, true)));
        grips.add(_handle('cr', at(e), y, _main, false, (d) => _trimClip(c, d, false)));
      }
    }
    out.addAll(grips); // above the next clip, so they can always be held
    // transition buttons sit on the cuts
    t = 0;
    for (var i = 0; i < p.clips.length - 1; i++) {
      t += p.clips[i].durMs;
      final n = p.clips[i + 1];
      if (px(math.min(p.clips[i].durMs, n.durMs)) < 34) continue;
      if (ed.sel == Sel.clip && (ed.selId == n.id || ed.selId == p.clips[i].id) && ed.panel != 'transition') continue;
      final has = n.tr.isNotEmpty;
      out.add(Positioned(
        key: ValueKey('t${n.id}'),
        left: at(t) - 20,
        top: y + (_main - 40) / 2,
        width: 40,
        height: 40,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            ed.select(Sel.clip, n.id);
            ed.open('transition');
          },
          child: Center(
            child: Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(color: has ? K.gold : Colors.white, borderRadius: BorderRadius.circular(8), boxShadow: const [BoxShadow(color: Color(0x88000000), blurRadius: 5)]),
              child: Icon(has ? Icons.auto_awesome_motion_rounded : Icons.swap_horiz_rounded, size: 17, color: Colors.black, semanticLabel: 'Transition'),
            ),
          ),
        ),
      ));
    }
    return out;
  }

  /// One clip with its gestures. The held clip keeps this same box while it is dragged, so the finger is never lost.
  Widget _clipBox(int i, double left, double top, double w, double h, Widget face) {
    final c = ed.p.clips[i];
    return Positioned(
        key: ValueKey(c.id),
        left: left,
        top: top,
        width: w,
        height: h,
        child: GestureDetector(
          onTap: () => ed.sel == Sel.clip && ed.selId == c.id ? ed.select(Sel.none) : ed.select(Sel.clip, c.id),
          onLongPressStart: ed.p.clips.length < 2
              ? null
              : (d) {
                  HapticFeedback.mediumImpact();
                  setState(() {
                    _from = _to = i;
                    _finger = (context.findRenderObject() as RenderBox).globalToLocal(d.globalPosition).dx;
                  });
                },
          onLongPressMoveUpdate: (d) => setState(() {
            _finger = (context.findRenderObject() as RenderBox).globalToLocal(d.globalPosition).dx.clamp(0, width);
            const s = 62.0;
            final n = ed.p.clips.length;
            final left = n * s > width ? -(_finger / width) * (n * s - width) : (width - n * s) / 2;
            final to = ((_finger - left) / s).floor().clamp(0, n - 1);
            if (to != _to) HapticFeedback.selectionClick();
            _to = to;
          }),
          onLongPressEnd: (_) {
            final f = _from, to = _to;
            setState(() => _from = null);
            if (f != null) ed.moveClip(f, to);
          },
          child: face,
        ),
      );
  }

  Widget _face(Shot c, bool on, {bool square = false, int at = 0}) => Container(
        foregroundDecoration: BoxDecoration(borderRadius: BorderRadius.circular(8), border: on ? Border.all(color: Colors.white, width: 2.5) : null),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Stack(fit: StackFit.expand, children: [
            CustomPaint(painter: _Film(c, pps, square, square ? (0, 1000) : _near(px(at)))),
            if (!square && px(c.durMs) > 46)
              Align(
                alignment: Alignment.topLeft,
                child: Container(
                  margin: const EdgeInsets.all(4),
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                  decoration: BoxDecoration(color: const Color(0xAA000000), borderRadius: BorderRadius.circular(5)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Text('${(c.durMs / 1000).toStringAsFixed(1)}s', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600)),
                    if (c.speed != 1 && px(c.durMs) > 90) Text('  ${_sp(c.speed)}x', style: const TextStyle(fontSize: 10, color: K.gold, fontWeight: FontWeight.w700)),
                    if (c.mute && px(c.durMs) > 110) const Padding(padding: EdgeInsets.only(left: 4), child: Icon(Icons.volume_off_rounded, size: 11)),
                    if (c.fx > 0 && px(c.durMs) > 130) const Padding(padding: EdgeInsets.only(left: 4), child: Icon(Icons.auto_fix_high_rounded, size: 11, color: K.gold)),
                  ]),
                ),
              ),
          ]),
        ),
      );

  Widget _handle(String key, double x, double y, double h, bool left, void Function(double) move) => Positioned(
        key: ValueKey(key),
        left: left ? x - _edge - 6 : x - 6,
        top: y,
        width: _edge + 12,
        height: h,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {},
          onHorizontalDragStart: (_) {
            ed.begin();
            if (ed.playing.value) Engine.pause();
            _acc = null;
          },
          onHorizontalDragUpdate: (d) => setState(() => move(ms(d.delta.dx))),
          onHorizontalDragEnd: (_) => _endDrag(),
          onHorizontalDragCancel: _endDrag,
          child: Align(
            alignment: left ? const Alignment(0.35, 0) : const Alignment(-0.35, 0),
            child: Container(
              width: 16,
              decoration: BoxDecoration(
                color: K.gold,
                borderRadius: BorderRadius.horizontal(left: Radius.circular(left ? 8 : 2), right: Radius.circular(left ? 2 : 8)),
              ),
              child: Center(child: Container(width: 2.5, height: h * 0.32, decoration: BoxDecoration(color: K.ink, borderRadius: BorderRadius.circular(2)))),
            ),
          ),
        ),
      );

  double _held = 0; // how far the held bar has already moved
  double? _acc; // un-snapped position while dragging

  Shot? _moved1; // the layer that was just moved

  /// Like a magnet: a small gap or overlap beside another video is closed when the finger is lifted.
  void _stick(Shot c) {
    for (final o in ed.p.layers) {
      if (o.id == c.id) continue;
      if ((c.startMs - o.endMs).abs() < 450) {
        c.startMs = o.endMs;
        break;
      }
      if ((c.endMs - o.startMs).abs() < 450 && o.startMs - c.durMs >= 0) {
        c.startMs = o.startMs - c.durMs;
        break;
      }
    }
    HapticFeedback.lightImpact();
  }

  void _endDrag() {
    if (_moved1 != null) _stick(_moved1!);
    _moved1 = null;
    setState(() => _tip = null);
    _snapAt = null;
    _acc = null;
    ed.t.value = ed.t.value.clamp(0, ed.p.durMs.toDouble());
    ed.commit();
    ed.seek(ed.t.value);
  }

  void _trimClip(Shot c, double d, bool left) {
    final k = c.image ? 1.0 : c.speed;
    final before = c.durMs;
    if (left) {
      if (c.image) {
        c.outMs = (c.outMs - d).round().clamp(300, 600000);
      } else {
        _acc = (_acc ?? c.inMs.toDouble()) + d * k;
        c.inMs = _acc!.round().clamp(0, c.outMs - (200 * k).round());
      }
      ed.t.value -= before - c.durMs; // the right side stays still under the finger
    } else if (c.image) {
      c.outMs = (c.outMs + d).round().clamp(300, 600000);
    } else {
      _acc = (_acc ?? c.outMs.toDouble()) + d * k;
      c.outMs = _acc!.round().clamp(c.inMs + (200 * k).round(), c.srcMs);
    }
    _tip = '${(c.durMs / 1000).toStringAsFixed(1)}s';
    ed.refresh();
  }

  // ---- text and sound bars ----
  List<Widget> _bar(String id, Sel kind, int s, int e, double y, Widget body, {Over? over, Audio? audio, Shot? layer}) {
    final h = layer != null ? _film : _lane;
    final on = ed.sel == kind && ed.selId == id;
    void start() {
      ed.begin();
      _acc = s.toDouble();
      if (ed.playing.value) Engine.pause();
    }

    void move(double x) {
      _acc = _acc! + ms(x);
      final len = (over != null ? over.endMs - over.startMs : layer?.durMs ?? audio!.durMs).toDouble();
      final v = math.max(0.0, _snap(_acc!, len, id)).round();
      setState(() {
        if (over != null) {
          over.startMs = v;
          over.endMs = v + len.round();
        } else if (layer != null) {
          _moved1 = layer;
          layer.startMs = math.min(v, math.max(0, ed.p.durMs - 200));
        } else {
          audio!.startMs = math.min(v, math.max(0, ed.p.durMs - 200));
        }
        _tip = '${(v / 1000).toStringAsFixed(1)}s';
      });
      ed.refresh();
    }

    return [
      Positioned(
        key: ValueKey(id),
        left: at(s),
        top: y,
        width: math.max(6, px(e - s)),
        height: h,
        child: GestureDetector(
          onTap: () => ed.select(kind, id),
          onDoubleTap: over?.kind == 'text'
              ? () {
                  ed.select(kind, id);
                  ed.open('text');
                }
              : null,
          onLongPressStart: (_) {
            HapticFeedback.mediumImpact();
            ed.select(kind, id);
            _held = 0;
            start();
          },
          onLongPressMoveUpdate: (d) {
            move(d.offsetFromOrigin.dx - _held);
            _held = d.offsetFromOrigin.dx;
          },
          onLongPressEnd: (_) => _endDrag(),
          onHorizontalDragStart: on ? (_) => start() : null,
          onHorizontalDragUpdate: on ? (d) => move(d.delta.dx) : null,
          onHorizontalDragEnd: on ? (_) => _endDrag() : null,
          child: Container(
            foregroundDecoration: BoxDecoration(borderRadius: BorderRadius.circular(8), border: on ? Border.all(color: K.gold, width: 2) : null),
            child: ClipRRect(borderRadius: BorderRadius.circular(8), child: body),
          ),
        ),
      ),
      if (on) _handle('bl', at(s), y, h, true, (d) => _trimBar(d, true, over, audio, layer)),
      if (on) _handle('br', at(e), y, h, false, (d) => _trimBar(d, false, over, audio, layer)),
    ];
  }

  void _trimBar(double d, bool left, Over? o, Audio? a, Shot? c) {
    if (c != null) {
      _acc = (_acc ?? (left ? c.startMs : c.endMs).toDouble()) + d;
      final v = _snap(_acc!, 0, c.id).round();
      if (c.image) {
        if (left) {
          final e = c.endMs;
          c.startMs = v.clamp(0, e - 200);
          c.outMs = c.inMs + e - c.startMs;
        } else {
          c.outMs = c.inMs + math.max(200, v - c.startMs);
        }
      } else if (left) {
        final e = c.endMs;
        c.inMs = (c.inMs + (v - c.startMs) * c.speed).round().clamp(0, c.outMs - (200 * c.speed).round());
        if (c.durMs > e) c.inMs = c.outMs - (e * c.speed).round();
        c.startMs = math.max(0, e - c.durMs);
      } else {
        c.outMs = (c.inMs + (v - c.startMs) * c.speed).round().clamp(c.inMs + (200 * c.speed).round(), c.srcMs);
      }
      _tip = '${(c.durMs / 1000).toStringAsFixed(1)}s';
      ed.refresh();
      return;
    }
    if (o != null) {
      _acc = (_acc ?? (left ? o.startMs : o.endMs).toDouble()) + d;
      final v = _snap(_acc!, 0, o.id).round();
      if (left) {
        o.startMs = v.clamp(0, o.endMs - 200);
      } else {
        o.endMs = math.max(o.startMs + 200, v);
      }
      _tip = '${((o.endMs - o.startMs) / 1000).toStringAsFixed(1)}s';
    } else if (a != null) {
      _acc = (_acc ?? (left ? a.startMs : a.endMs).toDouble()) + d;
      final v = _snap(_acc!, 0, a.id).round();
      if (left) {
        final n = (a.inMs + (v - a.startMs) * a.speed).round().clamp(0, a.outMs - 200);
        a.startMs = math.max(0, a.startMs + ((n - a.inMs) / a.speed).round());
        a.inMs = n;
      } else {
        a.outMs = (a.inMs + (v - a.startMs) * a.speed).round().clamp(a.inMs + 200, a.srcMs);
      }
      _tip = '${(a.durMs / 1000).toStringAsFixed(1)}s';
    }
    ed.refresh();
  }

  Widget _overBody(Over o) => Container(
        color: o.kind == 'text' ? K.violet : (o.kind == 'photo' ? const Color(0xFF3E7BFA) : const Color(0xFFD9588B)),
        padding: const EdgeInsets.symmetric(horizontal: 9),
        alignment: Alignment.centerLeft,
        child: Text(o.kind == 'photo' ? 'Photo' : o.text.replaceAll('\n', ' '), maxLines: 1, overflow: TextOverflow.clip, softWrap: false, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
      );

  Widget _audioBody(Audio a) => Container(
        color: a.kind == 'voice' ? const Color(0xFF1C3F86) : const Color(0xFF16514D),
        child: Stack(fit: StackFit.expand, children: [
          CustomPaint(painter: _Wave(a, pps, _near(px(a.startMs)))),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 2, 6, 0),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(a.kind == 'voice' ? Icons.mic_rounded : (a.kind == 'sfx' ? Icons.bolt_rounded : Icons.music_note_rounded), size: 12),
              const SizedBox(width: 3),
              Expanded(child: Text('${a.volume == 1 ? '' : '${(a.volume * 100).round()}  '}${a.snd == 0 ? '' : '${sounds[a.snd]}  '}${a.name}', maxLines: 1, overflow: TextOverflow.clip, softWrap: false, style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w500))),
            ]),
          ),
        ]),
      );
}

String _sp(double v) => v.toStringAsFixed(v == v.roundToDouble() ? 0 : (v * 10 == (v * 10).roundToDouble() ? 1 : 2));

class _Ruler extends CustomPainter {
  final double pps, shift;
  final int dur;
  _Ruler(this.pps, this.dur, this.shift);
  @override
  void paint(Canvas c, Size s) {
    const steps = [0.5, 1.0, 2.0, 5.0, 10.0, 15.0, 30.0, 60.0];
    final st = steps.firstWhere((x) => x * pps >= 58, orElse: () => 60);
    final end = dur / 1000 + 30;
    for (var t = 0.0; t <= end; t += st) {
      final x = shift + t * pps;
      final tp = TextPainter(
        text: TextSpan(text: st < 1 && t % 1 != 0 ? '${t.toStringAsFixed(1)}s' : mmss(t * 1000), style: const TextStyle(fontFamily: 'Outfit', color: K.dim, fontSize: 10)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(c, Offset(x - tp.width / 2, 5));
      c.drawCircle(Offset(x + st * pps / 2, 12), 1.2, Paint()..color = K.line);
    }
  }

  @override
  bool shouldRepaint(_Ruler o) => o.pps != pps || o.dur != dur;
}

/// Frames of the clip, side by side.
class _Film extends CustomPainter {
  final Shot c;
  final double pps;
  final bool square;
  final (double, double) near;
  final (int, int, double) _k;
  _Film(this.c, this.pps, this.square, this.near)
      : _k = (c.inMs, c.outMs, c.speed),
        super(repaint: Thumbs.changed);
  @override
  void paint(Canvas cv, Size s) {
    cv.drawRect(Offset.zero & s, Paint()..color = K.card);
    final tw = square ? s.width : s.height;
    // Step is a power of two so the same pictures are used again while zooming.
    final want = c.image ? 1000.0 : tw * 1000 / pps * c.speed;
    final step = math.max(250, math.pow(2, (math.log(want) / math.ln2).round())).toInt();
    final first = math.max(0, (near.$1 / tw).floor()), last = math.min((s.width / tw).ceil(), (near.$2 / tw).ceil());
    ui.Image? last0;
    for (var i = first; i < last; i++) {
      final m = c.image || square ? c.inMs : c.inMs + (i * tw * 1000 / pps * c.speed).round();
      final img = last0 = Thumbs.get(c.uri, c.image, c.image ? 0 : (m ~/ step) * step) ?? last0 ?? Thumbs.any(c.uri);
      final r = Rect.fromLTWH(i * tw, 0, tw, s.height);
      if (img == null) continue;
      final sz = math.min(img.width / r.width, img.height / r.height);
      final src = Rect.fromCenter(center: Offset(img.width / 2, img.height / 2), width: r.width * sz, height: r.height * sz);
      cv.drawImageRect(img, src, r, Paint()..filterQuality = FilterQuality.medium);
    }
  }

  @override
  bool shouldRepaint(_Film o) => o._k != _k || o.near != near || o.pps != pps || o.c != c;
}

class _Wave extends CustomPainter {
  final Audio a;
  final double pps;
  final (double, double) near;
  _Wave(this.a, this.pps, this.near) : super(repaint: Thumbs.changed);
  @override
  void paint(Canvas cv, Size s) {
    final w = Waves.get(a.uri);
    if (w == null) return;
    final p = Paint()
      ..color = a.kind == 'voice' ? const Color(0xFF7FA8FF) : const Color(0xFF43D6C5)
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    for (var x = math.max(1.0, (near.$1 / 3).floor() * 3.0 + 1); x < math.min(s.width, near.$2); x += 3) {
      final i = ((a.inMs + x * 1000 / pps * a.speed) / 50).floor();
      if (i < 0 || i >= w.length) continue;
      final h = (w[i] / 255 * math.min(1.3, a.volume) * 15).clamp(0.8, 16.0);
      cv.drawLine(Offset(x, s.height - 2 - h), Offset(x, s.height - 2), p);
    }
  }

  @override
  bool shouldRepaint(_Wave o) => true;
}

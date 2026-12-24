import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'engine.dart';
import 'models.dart';
import 'overs.dart';
import 'state.dart';
import 'ui.dart';

/// The video, with text and stickers that can be moved by finger.
class Preview extends StatefulWidget {
  final Ed ed;
  const Preview(this.ed, {super.key});
  @override
  State<Preview> createState() => _PreviewState();
}

class _PreviewState extends State<Preview> {
  Ed get ed => widget.ed;
  Size view = Size.zero;
  bool gx = false, gy = false; // centre guides
  String mode = '';
  double s0 = 1, r0 = 0, x = 0, y = 0, a0 = 0, d0 = 1;

  Offset _in(Offset p) => p;

  String? _hit(Offset at) {
    for (final o in ed.p.overs.reversed) {
      if (ed.t.value < o.startMs || ed.t.value > o.endMs) continue;
      final z = OverArt(o, view.width).size;
      final c = Offset(o.x * view.width, o.y * view.height);
      final d = at - c;
      final q = Offset(d.dx * math.cos(-o.rot) - d.dy * math.sin(-o.rot), d.dx * math.sin(-o.rot) + d.dy * math.cos(-o.rot));
      if (q.dx.abs() < math.max(24, z.width / 2) && q.dy.abs() < math.max(24, z.height / 2)) return o.id;
    }
    return null;
  }

  /// Size of a layer on the screen.
  Size _size(Shot c) {
    final turned = c.rot90 % 2 != 0;
    final a = (turned ? c.h / math.max(1, c.w) : c.w / math.max(1, c.h));
    final z = view.width / view.height > a ? Size(view.height * a, view.height) : Size(view.width, view.width / a);
    return z * c.zoom;
  }

  String? _hitLayer(Offset at) {
    for (final l in ed.p.layers.reversed) {
      if (ed.t.value < l.startMs || ed.t.value > l.endMs) continue;
      final z = _size(l), r = -l.ang * math.pi / 180;
      final d = at - Offset((l.ox + 0.5) * view.width, (l.oy + 0.5) * view.height);
      final q = Offset(d.dx * math.cos(r) - d.dy * math.sin(r), d.dx * math.sin(r) + d.dy * math.cos(r));
      if (q.dx.abs() < z.width / 2 && q.dy.abs() < z.height / 2) return l.id;
    }
    return null;
  }

  double _centre(double v, bool horizontal) {
    final near = (v - 0.5).abs() < 0.018;
    final was = horizontal ? gx : gy;
    if (near && !was) HapticFeedback.selectionClick();
    horizontal ? gx = near : gy = near;
    return near ? 0.5 : v;
  }

  void _start(ScaleStartDetails d) {
    final id = _hit(_in(d.localFocalPoint));
    if (id != null) {
      if (ed.selId != id) ed.select(Sel.over, id);
    } else if (d.pointerCount == 1) {
      final l = _hitLayer(d.localFocalPoint);
      if (l != null && ed.selId != l) ed.select(Sel.layer, l);
    }
    final o = ed.over;
    final c = ed.clip;
    if (o != null) {
      mode = 'over';
      s0 = o.scale;
      r0 = o.rot;
      x = o.x;
      y = o.y;
    } else if (c != null) {
      mode = 'clip';
      s0 = c.zoom;
      r0 = c.ang;
      x = c.ox;
      y = c.oy;
    } else {
      mode = '';
      return;
    }
    ed.begin();
  }

  void _update(ScaleUpdateDetails d) {
    if (mode.isEmpty) return;
    x += d.focalPointDelta.dx / view.width;
    y += d.focalPointDelta.dy / view.height;
    if (mode == 'over') {
      final o = ed.over;
      if (o == null) return;
      o.x = _centre(x.clamp(0.0, 1.0), true);
      o.y = _centre(y.clamp(0.0, 1.0), false);
      if (d.pointerCount > 1) {
        o.scale = (s0 * d.scale).clamp(0.2, 6);
        o.rot = _flat(r0 + d.rotation);
      }
      ed.refresh();
    } else {
      final c = ed.clip;
      if (c == null) return;
      c.ox = _centre(x + 0.5, true) - 0.5;
      c.oy = _centre(y + 0.5, false) - 0.5;
      if (d.pointerCount > 1) {
        c.zoom = (s0 * d.scale).clamp(0.2, 8);
        c.ang = _flat((r0 + d.rotation * 180 / math.pi) * math.pi / 180) * 180 / math.pi;
      }
      ed.live();
    }
  }

  double _flat(double r) {
    final n = (r / (math.pi / 2)).round() * (math.pi / 2);
    return (r - n).abs() < 0.045 ? n : r;
  }

  void _end() {
    if (mode.isEmpty) return;
    mode = '';
    setState(() => gx = gy = false);
    ed.commit();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final a = ed.p.aspect;
        view = box.maxWidth / box.maxHeight > a ? Size(box.maxHeight * a, box.maxHeight) : Size(box.maxWidth, box.maxWidth / a);
        return Center(
          child: SizedBox(
            width: view.width,
            height: view.height,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (d) {
                final id = _hit(d.localPosition);
                if (id != null) {
                  ed.selId == id && ed.over?.kind == 'text' ? ed.open('text') : ed.select(Sel.over, id);
                } else if (_hitLayer(d.localPosition) case final String l when l != ed.selId) {
                  ed.select(Sel.layer, l);
                } else if (ed.sel != Sel.none) {
                  ed.select(Sel.none);
                } else {
                  ed.toggle();
                }
              },
              onScaleStart: _start,
              onScaleUpdate: _update,
              onScaleEnd: (_) => _end(),
              child: Stack(clipBehavior: Clip.none, children: [
                Positioned.fill(
                  child: ClipRect(
                    child: ColoredBox(
                      color: Colors.black,
                      child: ed.textureId == null ? null : Texture(textureId: ed.textureId!),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: ClipRect(
                    child: ValueListenableBuilder<double>(
                      valueListenable: ed.t,
                      builder: (_, t, __) => ListenableBuilder(
                        listenable: Thumbs.changed,
                        builder: (_, __) => Stack(children: [
                          for (final o in ed.p.overs)
                            if (t >= o.startMs && t < o.endMs || (ed.selId == o.id && !ed.playing.value)) _over(o, t),
                        ]),
                      ),
                    ),
                  ),
                ),
                if (gx) Positioned(left: view.width / 2 - 0.5, top: 0, bottom: 0, child: Container(width: 1, color: K.gold)),
                if (gy) Positioned(top: view.height / 2 - 0.5, left: 0, right: 0, child: Container(height: 1, color: K.gold)),
                if (ed.sel == Sel.clip && ed.clip != null && ed.panel != 'transition')
                  Positioned.fill(child: IgnorePointer(child: DecoratedBox(decoration: BoxDecoration(border: Border.all(color: K.gold, width: 1.5))))),
                if (ed.over != null) ..._box(),
                if (ed.layer != null) ..._layerBox(ed.layer!),
              ]),
            ),
          ),
        );
      });

  Widget _over(Over o, double t) {
    final art = OverArt(o, view.width, photo: o.kind == 'photo' ? Photos.get(o.uri) : null);
    final still = ed.selId == o.id && !ed.playing.value && ed.panel != 'text';
    final q = still || t < o.startMs || t > o.endMs ? [o.alpha, 1.0, 0.0, 0.0, 0.0] : poseOf(o, t - o.startMs);
    return Positioned(
      left: (o.x + q[2]) * view.width - art.size.width / 2,
      top: o.y * view.height + q[3] * view.width - art.size.height / 2,
      width: art.size.width,
      height: art.size.height,
      child: IgnorePointer(
        child: Opacity(
          opacity: q[0],
          child: Transform.rotate(angle: o.rot + q[4], child: Transform.scale(scale: q[1], child: CustomPaint(painter: OverPaint(art)))),
        ),
      ),
    );
  }

  List<Widget> _box() {
    final o = ed.over!;
    final z = OverArt(o, view.width).size;
    final c = Offset(o.x * view.width, o.y * view.height);
    Offset turn(double dx, double dy) => c + Offset(dx * math.cos(o.rot) - dy * math.sin(o.rot), dx * math.sin(o.rot) + dy * math.cos(o.rot));
    final hw = z.width / 2 + 4, hh = z.height / 2 + 4;
    Widget knob(Offset at, IconData i, String label, {VoidCallback? tap, bool drag = false}) => Positioned(
          left: at.dx.clamp(0.0, view.width) - 20,
          top: at.dy.clamp(0.0, view.height) - 20,
          width: 40,
          height: 40,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: tap,
            onPanStart: !drag
                ? null
                : (d) {
                    ed.begin();
                    final v = turn(hw, hh) - c;
                    d0 = v.distance;
                    a0 = v.direction - o.rot;
                    s0 = o.scale;
                    _knob = v;
                  },
            onPanUpdate: !drag
                ? null
                : (d) {
                    _knob += d.delta;
                    o.scale = (s0 * _knob.distance / math.max(1, d0)).clamp(0.2, 6);
                    o.rot = _flat(_knob.direction - a0);
                    ed.refresh();
                  },
            onPanEnd: !drag ? null : (_) => ed.commit(),
            child: Center(
              child: Container(
                width: 24,
                height: 24,
                decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle, boxShadow: [BoxShadow(color: Color(0x88000000), blurRadius: 4)]),
                child: Icon(i, size: 15, color: Colors.black, semanticLabel: label),
              ),
            ),
          ),
        );
    return [
      Positioned(
        left: c.dx - hw,
        top: c.dy - hh,
        width: hw * 2,
        height: hh * 2,
        child: IgnorePointer(
          child: Transform.rotate(
            angle: o.rot,
            child: DecoratedBox(decoration: BoxDecoration(border: Border.all(color: Colors.white, width: 1.3), borderRadius: BorderRadius.circular(4))),
          ),
        ),
      ),
      knob(turn(-hw, -hh), Icons.close_rounded, 'Delete', tap: ed.remove),
      if (o.kind == 'text') knob(turn(hw, -hh), Icons.edit_rounded, 'Edit', tap: () => ed.open('text')),
      knob(turn(-hw, hh), Icons.copy_rounded, 'Copy', tap: ed.duplicate),
      knob(turn(hw, hh), Icons.open_in_full_rounded, 'Resize', drag: true),
    ];
  }

  /// Frame of the chosen layer: delete, copy, and one corner to resize and turn it.
  List<Widget> _layerBox(Shot l) {
    final z = _size(l), r = l.ang * math.pi / 180;
    final c = Offset((l.ox + 0.5) * view.width, (l.oy + 0.5) * view.height);
    Offset turn(double dx, double dy) => c + Offset(dx * math.cos(r) - dy * math.sin(r), dx * math.sin(r) + dy * math.cos(r));
    final hw = z.width / 2, hh = z.height / 2;
    Widget knob(Offset at, IconData i, String label, {VoidCallback? tap, bool drag = false}) => Positioned(
          left: at.dx.clamp(0.0, view.width) - 20,
          top: at.dy.clamp(0.0, view.height) - 20,
          width: 40,
          height: 40,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: tap,
            onPanStart: !drag
                ? null
                : (_) {
                    ed.begin();
                    _knob = turn(hw, hh) - c;
                    d0 = _knob.distance;
                    a0 = _knob.direction - r;
                    s0 = l.zoom;
                  },
            onPanUpdate: !drag
                ? null
                : (d) {
                    _knob += d.delta;
                    l.zoom = (s0 * _knob.distance / math.max(1, d0)).clamp(0.1, 4);
                    l.ang = _flat(_knob.direction - a0) * 180 / math.pi;
                    ed.live();
                  },
            onPanEnd: !drag ? null : (_) => ed.commit(),
            child: Center(
              child: Container(
                width: 24,
                height: 24,
                decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle, boxShadow: [BoxShadow(color: Color(0x88000000), blurRadius: 4)]),
                child: Icon(i, size: 15, color: Colors.black, semanticLabel: label),
              ),
            ),
          ),
        );
    return [
      Positioned(
        left: c.dx - hw,
        top: c.dy - hh,
        width: z.width,
        height: z.height,
        child: IgnorePointer(child: Transform.rotate(angle: r, child: DecoratedBox(decoration: BoxDecoration(border: Border.all(color: K.gold, width: 2))))),
      ),
      knob(turn(-hw, -hh), Icons.close_rounded, 'Delete', tap: ed.remove),
      knob(turn(-hw, hh), Icons.copy_rounded, 'Copy', tap: ed.duplicate),
      knob(turn(hw, hh), Icons.open_in_full_rounded, 'Resize', drag: true),
    ];
  }

  Offset _knob = Offset.zero;
}

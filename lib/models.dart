import 'dart:convert';
import 'dart:math' as math;

import 'looks.dart';

final _r = math.Random();
String newId() => DateTime.now().microsecondsSinceEpoch.toRadixString(36) + _r.nextInt(1296).toRadixString(36);

double _d(Object? v, [double or = 0]) => (v as num?)?.toDouble() ?? or;
int _i(Object? v, [int or = 0]) => (v as num?)?.toInt() ?? or;

/// One video or photo on the main track, or (with [startMs]) a video lying over it.
class Shot {
  String id, uri, type, mime, name;
  int srcMs, w, h, inMs, outMs, startMs, snd;
  bool hasAudio, mute, mx, my, key;
  double speed, volume, zoom, ox, oy, ang, fi, fxi, aind, aoutd, alpha, nr;
  String fit, filter, tr;
  int rot90, bg, fx, ain, aout, trMs, fadeIn, fadeOut, move;
  List<double> bgCol, adj, keyCol, keySet; // key: green screen colour, and strength / softness / edge cleaning

  Shot.fromJson(Map m)
      : id = m['id'] ?? newId(),
        uri = m['uri'],
        type = m['type'],
        mime = m['mime'] ?? '',
        name = m['name'] ?? '',
        srcMs = _i(m['srcMs']),
        w = _i(m['w'], 1),
        h = _i(m['h'], 1),
        inMs = _i(m['inMs']),
        outMs = _i(m['outMs'], _i(m['srcMs'])),
        startMs = _i(m['startMs']),
        snd = _i(m['snd']),
        nr = _d(m['nr']),
        key = m['key'] ?? false,
        keyCol = [for (final x in (m['keyCol'] ?? [0.0, 0.8, 0.2])) _d(x)],
        keySet = [for (final x in (m['keySet'] ?? [0.6, 0.35, 0.9])) _d(x)],
        alpha = _d(m['alpha'], 1),
        hasAudio = m['hasAudio'] ?? false,
        mute = m['mute'] ?? false,
        mx = m['mx'] ?? false,
        my = m['my'] ?? false,
        speed = _d(m['speed'], 1),
        volume = _d(m['volume'], 1),
        zoom = _d(m['zoom'], 1),
        ox = _d(m['ox']),
        oy = _d(m['oy']),
        ang = _d(m['ang']),
        fi = _d(m['fi'], 0.85),
        fxi = _d(m['fxi'], 0.7),
        aind = _d(m['aind'], 0.5),
        aoutd = _d(m['aoutd'], 0.5),
        fit = m['fit'] ?? 'fit',
        filter = m['filter'] ?? '',
        tr = m['tr'] ?? '',
        rot90 = _i(m['rot90']),
        bg = _i(m['bg'], 1),
        fx = _i(m['fx']),
        ain = _i(m['ain']),
        aout = _i(m['aout']),
        move = _i(m['move']),
        trMs = _i(m['trMs']),
        fadeIn = _i(m['fadeIn']),
        fadeOut = _i(m['fadeOut']),
        bgCol = [for (final x in (m['bgCol'] ?? [0, 0, 0])) _d(x)],
        adj = [for (var i = 0; i < 53; i++) i < ((m['adj'] as List?)?.length ?? 0) ? _d(m['adj'][i]) : 0.0];

  int get endMs => startMs + durMs;
  bool get image => type == 'image';
  int get durMs => image ? outMs - inMs : ((outMs - inMs) / speed).round();

  Map<String, dynamic> toJson() => {
        'id': id, 'uri': uri, 'type': type, 'mime': mime, 'name': name, 'srcMs': srcMs, 'w': w, 'h': h, 'inMs': inMs, 'outMs': outMs,
        'hasAudio': hasAudio, 'mute': mute, 'mx': mx, 'my': my, 'speed': speed, 'volume': volume, 'zoom': zoom, 'ox': ox, 'oy': oy, 'ang': ang,
        'fi': fi, 'fxi': fxi, 'aind': aind, 'aoutd': aoutd, 'fit': fit, 'filter': filter, 'tr': tr, 'rot90': rot90, 'bg': bg, 'fx': fx,
        'ain': ain, 'aout': aout, 'move': move, 'trMs': trMs, 'fadeIn': fadeIn, 'fadeOut': fadeOut, 'bgCol': bgCol, 'adj': adj, 'startMs': startMs, 'alpha': alpha, 'snd': snd, 'nr': nr, 'key': key, 'keyCol': keyCol, 'keySet': keySet,
      };

  /// What the engine needs. [canTr] is false for the first clip.
  Map<String, dynamic> engine(bool canTr) {
    final f = filters.where((x) => x.id == filter).toList();
    return {
      ...toJson(),
      'fadeInMs': fadeIn,
      'fadeOutMs': fadeOut,
      'flt': f.isEmpty ? List.filled(16, 0) : f.first.v,
      'lut': f.isNotEmpty && f.first.table ? f.first.id : '',
      'fi': f.isEmpty ? 0 : fi,
      'tr': canTr ? tr : '',
      'trMs': canTr && tr.isNotEmpty ? math.min(trMs, (durMs * 0.8).round()) : 0,
    };
  }

  /// If this text changes the preview must be rebuilt; anything else is only a look.
  String get structure => jsonEncode([id, uri, inMs, outMs, speed, volume, mute, snd, nr, fadeIn, fadeOut, tr.isEmpty ? 0 : trMs]);
}

/// A song, a sound taken from a video, or a recorded voice.
class Audio {
  String id, uri, name, kind;
  int srcMs, startMs, inMs, outMs, fadeIn, fadeOut, snd;
  double speed, volume, nr;

  Audio.fromJson(Map m)
      : id = m['id'] ?? newId(),
        uri = m['uri'],
        name = m['name'] ?? 'Audio',
        kind = m['kind'] ?? 'music',
        srcMs = _i(m['srcMs']),
        startMs = _i(m['startMs']),
        inMs = _i(m['inMs']),
        outMs = _i(m['outMs'], _i(m['srcMs'])),
        fadeIn = _i(m['fadeIn']),
        fadeOut = _i(m['fadeOut']),
        snd = _i(m['snd']),
        nr = _d(m['nr']),
        speed = _d(m['speed'], 1),
        volume = _d(m['volume'], 1);

  int get durMs => ((outMs - inMs) / speed).round();
  int get endMs => startMs + durMs;

  Map<String, dynamic> toJson() => {
        'id': id, 'uri': uri, 'name': name, 'kind': kind, 'srcMs': srcMs, 'startMs': startMs, 'inMs': inMs, 'outMs': outMs,
        'fadeIn': fadeIn, 'fadeOut': fadeOut, 'speed': speed, 'volume': volume, 'snd': snd, 'nr': nr,
      };
  Map<String, dynamic> engine() => {...toJson(), 'fadeInMs': fadeIn, 'fadeOutMs': fadeOut};
}

/// Text, sticker or photo on top of the video.
class Over {
  String id, kind, text, font, uri;
  double x, y, scale, rot, aspect, stroke, boxA, alpha;
  int startMs, endMs, color, color2, strokeColor, boxColor, glow, ain, aout, loop, align, deco, decoColor, frame;
  bool shadow;

  Over.fromJson(Map m)
      : id = m['id'] ?? newId(),
        kind = m['kind'] ?? 'text',
        text = m['text'] ?? '',
        font = m['font'] ?? 'Ramabhadra',
        uri = m['uri'] ?? '',
        x = _d(m['x'], 0.5),
        y = _d(m['y'], 0.5),
        scale = _d(m['scale'], 1),
        rot = _d(m['rot']),
        aspect = _d(m['aspect'], 1),
        stroke = _d(m['stroke']),
        boxA = _d(m['boxA']),
        alpha = _d(m['alpha'], 1),
        startMs = _i(m['startMs']),
        endMs = _i(m['endMs'], 3000),
        color = _i(m['color'], 0xFFFFFFFF),
        color2 = _i(m['color2']),
        strokeColor = _i(m['strokeColor'], 0xFF000000),
        boxColor = _i(m['boxColor'], 0xFF000000),
        glow = _i(m['glow']),
        ain = _i(m['ain'], 2),
        aout = _i(m['aout'], 1),
        loop = _i(m['loop']),
        deco = _i(m['deco']),
        frame = _i(m['frame']),
        decoColor = _i(m['decoColor'], 0xFFFFC247),
        align = _i(m['align'], 1),
        shadow = m['shadow'] ?? true;

  Map<String, dynamic> toJson() => {
        'id': id, 'kind': kind, 'text': text, 'font': font, 'uri': uri, 'x': x, 'y': y, 'scale': scale, 'rot': rot, 'aspect': aspect,
        'stroke': stroke, 'boxA': boxA, 'alpha': alpha, 'startMs': startMs, 'endMs': endMs, 'color': color, 'color2': color2,
        'strokeColor': strokeColor, 'boxColor': boxColor, 'glow': glow, 'ain': ain, 'aout': aout, 'loop': loop, 'deco': deco, 'frame': frame, 'decoColor': decoColor, 'align': align, 'shadow': shadow,
      };
}

/// Sound effects; the place in the list is the number the engine knows.
const sounds = ['None', 'Echo', 'Hall', 'Bass', 'Clear voice', 'Radio', 'Deep voice', 'Chipmunk', 'Robot', 'Underwater', '8D'];

const ratios = <String, double>{'9:16': 9 / 16, '16:9': 16 / 9, '1:1': 1, '4:5': 4 / 5, '3:4': 3 / 4, '4:3': 4 / 3, '2.35:1': 2.35};

class Project {
  String id, name, ratio;
  int updated;
  List<Shot> clips;
  List<Audio> audio;
  List<Over> overs;
  List<Shot> layers; // videos over the main video, the last one on top

  Project({String? name})
      : id = newId(),
        name = name ?? 'Project',
        ratio = '9:16',
        updated = DateTime.now().millisecondsSinceEpoch,
        clips = [],
        audio = [],
        overs = [],
        layers = [];

  Project.fromJson(Map m)
      : id = m['id'],
        name = m['name'] ?? 'Project',
        ratio = m['ratio'] ?? '9:16',
        updated = _i(m['updated']),
        clips = [for (final c in m['clips'] ?? []) Shot.fromJson(c)],
        audio = [for (final c in m['audio'] ?? []) Audio.fromJson(c)],
        overs = [for (final c in m['overs'] ?? []) Over.fromJson(c)],
        layers = [for (final c in m['layers'] ?? []) Shot.fromJson(c)];

  Map<String, dynamic> toJson() => {
        'id': id, 'name': name, 'ratio': ratio, 'updated': updated,
        'clips': [for (final c in clips) c.toJson()], 'audio': [for (final c in audio) c.toJson()], 'overs': [for (final c in overs) c.toJson()],
        'layers': [for (final c in layers) c.toJson()],
      };

  int get durMs => clips.fold(0, (a, c) => a + c.durMs);
  /// Typed or original size, such as 1000x700.
  (int, int)? get exact {
    final p = ratio.split('x').map(int.tryParse).toList();
    return p.length == 2 && (p[0] ?? 0) > 0 && (p[1] ?? 0) > 0 ? (p[0]!, p[1]!) : null;
  }

  double get aspect => ratios[ratio] ?? (exact == null ? 9 / 16 : exact!.$1 / exact!.$2);

  /// Takes the shape of a video: a known one when it matches, else its exact size.
  void sizeFrom(Map m) {
    final w = _i(m['w'], 1080), h = _i(m['h'], 1920);
    if (w < 2 || h < 2) return;
    ratio = ratios.entries.where((r) => (r.value / (w / h) - 1).abs() < 0.012).firstOrNull?.key ?? '${w ~/ 2 * 2}x${h ~/ 2 * 2}';
  }

  int startOf(int i) {
    var t = 0;
    for (var k = 0; k < i; k++) {
      t += clips[k].durMs;
    }
    return t;
  }

  /// The clip under [ms].
  int clipAt(int ms) {
    var t = 0;
    for (var i = 0; i < clips.length; i++) {
      t += clips[i].durMs;
      if (ms < t) return i;
    }
    return clips.length - 1;
  }

  /// Canvas for a "720p / 1080p / 4K" size: [short] is the short side.
  (int, int) canvas(int short) {
    final a = aspect;
    int even(double v) => (v / 2).round() * 2;
    if (exact == null && a > 1.8) return (even(short * 16 / 9), even(short * 16 / 9 / a));
    return a >= 1 ? (even(short * a), short) : (short, even(short / a));
  }

  Map<String, dynamic> engine(int short) {
    final (w, h) = canvas(short);
    return {
      'w': w, 'h': h,
      'clips': [for (var i = 0; i < clips.length; i++) clips[i].engine(i > 0)],
      'audio': [for (final a in audio) a.engine()],
      'layers': [for (final l in layers) {...l.engine(false), 'layer': true}],
    };
  }

  String get structure => jsonEncode([ratio, [for (final c in clips) c.structure], [for (final a in audio) a.engine()], [for (final l in layers) [l.structure, l.startMs, l.rot90]]]);
}

String mmss(num ms) {
  final s = math.max(0, ms ~/ 1000);
  return '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';
}

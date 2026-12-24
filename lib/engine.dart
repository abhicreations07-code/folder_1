import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// The bridge to the native video engine (Media3).
class Engine {
  static const _ch = MethodChannel('procut');
  static final _ev = StreamController<Map>.broadcast();
  static Stream<Map> get events => _ev.stream;
  static late String dir;

  static Future<void> init() async {
    _ch.setMethodCallHandler((c) async {
      if (c.method == 'event') _ev.add(c.arguments as Map);
    });
    dir = await _ch.invokeMethod('dir');
  }

  static Future<int> texture(int w, int h) async => (await _ch.invokeMethod<int>('texture', {'w': w, 'h': h}))!;
  static Future<void> load(Map p, int at) => _ch.invokeMethod('load', {'json': jsonEncode(p), 'at': at});
  static Future<void> looks(Map p) => _ch.invokeMethod('looks', {'json': jsonEncode(p)});
  static Future<void> play() => _ch.invokeMethod('play');
  static Future<void> pause() => _ch.invokeMethod('pause');
  static Future<void> seek(int ms) => _ch.invokeMethod('seek', ms);
  static Future<void> scrub(bool on) => _ch.invokeMethod('scrub', on);
  static Future<void> close() => _ch.invokeMethod('close');
  static Future<Map> caps() async => (await _ch.invokeMethod<Map>('caps'))!;
  static Future<void> export(Map p, int fps, int bitrate, bool hevc, String name) =>
      _ch.invokeMethod('export', {'json': jsonEncode(p), 'fps': fps, 'bitrate': bitrate, 'hevc': hevc, 'name': name});
  static Future<void> exportDone() => _ch.invokeMethod('exportDone');
  static Future<void> cancelExport() => _ch.invokeMethod('cancelExport');
  static Future<List<Map>> pick(String kind) async => [for (final m in await _ch.invokeMethod<List>('pick', kind) ?? []) m as Map];
  static Future<Map?> probe(String uri) => _ch.invokeMethod<Map>('probe', uri);
  static Future<String?> freeze(String uri, int ms) => _ch.invokeMethod<String>('freeze', {'uri': uri, 'ms': ms});
  static Future<void> hear(String uri, int from, int to) => _ch.invokeMethod('hear', {'uri': uri, 'from': from, 'to': to});
  static Future<void> hearStop() => _ch.invokeMethod('hearStop');
  static Future<bool> recStart() async => await _ch.invokeMethod<bool>('recStart') ?? false;
  static Future<String?> recStop() => _ch.invokeMethod<String>('recStop');
  static Future<Map> sOpen(String uri) async => (await _ch.invokeMethod<Map>('sOpen', uri))!;
  static Future<void> sPlay(Map j, num at) => _ch.invokeMethod('sPlay', {'json': jsonEncode(j), 'at': at.round()});
  static Future<void> sSet(Map j) => _ch.invokeMethod('sSet', jsonEncode(j));
  static Future<void> sStop() => _ch.invokeMethod('sStop');
  static Future<List<Map>> sParts(String uri, int len, int most) async => [for (final m in (await _ch.invokeMethod<List>('sParts', {'uri': uri, 'len': len, 'most': most}))!) m as Map];
  static Future<Map?> sSync(String video, int from, int to, String song) => _ch.invokeMethod<Map>('sSync', {'video': video, 'from': from, 'to': to, 'song': song});
  static Future<int> sSave(Map j, String path, int kbps) async => (await _ch.invokeMethod<int>('sSave', {'json': jsonEncode(j), 'path': path, 'kbps': kbps}))!;
  static Future<String> sPhone(String path, String name, String place) async => (await _ch.invokeMethod<String>('sPhone', {'path': path, 'name': name, 'place': place}))!;
  static Future<bool> sCanSet() async => (await _ch.invokeMethod<bool>('sCanSet'))!;
  static Future<void> sAskSet() => _ch.invokeMethod('sAskSet');
  static Future<void> sSetRing(String uri, String place) => _ch.invokeMethod('sSetRing', {'uri': uri, 'place': place});
  static Future<String?> sPerson(String uri) => _ch.invokeMethod<String>('sPerson', uri);
  static Future<String> mic() async => (await _ch.invokeMethod<String>('mic'))!;
  static Future<bool> sRec() async => await _ch.invokeMethod<bool>('sRec') ?? false;
  static Future<void> sRecPause(bool on) => _ch.invokeMethod('sRecPause', on);
  static Future<String?> sRecStop() => _ch.invokeMethod<String>('sRecStop');
  static Future<Map?> film() => _ch.invokeMethod<Map>('film');
  static Future<Map> pic(String uri, int w, int h, int want, String kind) async => (await _ch.invokeMethod<Map>('pic', {'uri': uri, 'w': w, 'h': h, 'want': want, 'kind': kind}))!;
  static Future<int> picSize(String uri) async => (await _ch.invokeMethod<int>('picSize', uri))!;
  static Future<String> picSave(String path, String name) async => (await _ch.invokeMethod<String>('picSave', {'path': path, 'name': name}))!;
  static Future<void> shareAll(List<String> uris, String type) => _ch.invokeMethod('shareAll', {'uris': uris, 'type': type});
  static Future<void> share(String uri) => _ch.invokeMethod('share', uri);
  static Future<void> view(String uri) => _ch.invokeMethod('view', uri);
  static Future<Uint8List?> thumbBytes(String uri, bool image, int ms, int size) =>
      _ch.invokeMethod<Uint8List>('thumb', {'uri': uri, 'image': image, 'ms': ms, 'size': size});
  static Future<Uint8List?> waveBytes(String uri) => _ch.invokeMethod<Uint8List>('wave', uri);
}

/// Timeline pictures, loaded in the background and kept in memory.
class Thumbs {
  static final _map = LinkedHashMap<String, ui.Image?>();
  static final changed = Signal();
  static final _queue = <(String, String, bool, int, int)>[];
  static bool _busy = false;

  static ui.Image? get(String uri, bool image, int ms, [int size = 160]) {
    final k = '$uri@$ms@$size';
    if (_map.containsKey(k)) {
      final v = _map.remove(k);
      return _map[k] = v;
    }
    _map[k] = null;
    _queue.add((k, uri, image, ms, size));
    _run();
    return null;
  }

  /// Any picture of this file that is already here, so a clip is never empty while the right one loads.
  static final _any = <String, ui.Image>{};
  static ui.Image? any(String uri) => _any[uri];

  static Future<void> _run() async {
    if (_busy) return;
    _busy = true;
    while (_queue.isNotEmpty) {
      final (k, uri, image, ms, size) = _queue.removeLast();
      try {
        final b = await Engine.thumbBytes(uri, image, ms, size);
        if (b != null) {
          final c = await ui.instantiateImageCodec(b);
          final im = (await c.getNextFrame()).image;
          _map[k] = im;
          _any.putIfAbsent(uri, () => im);
          changed.fire();
        }
      } catch (_) {}
      while (_map.length > 500) {
        _map.remove(_map.keys.first);
      }
    }
    _busy = false;
  }
}

class Waves {
  static final _map = <String, Uint8List?>{};
  static Uint8List? get(String uri) {
    if (!_map.containsKey(uri)) {
      _map[uri] = null;
      Engine.waveBytes(uri).then((b) {
        _map[uri] = b;
        Thumbs.changed.fire();
      }).catchError((_) {});
    }
    return _map[uri];
  }
}

class Signal extends ChangeNotifier {
  void fire() => notifyListeners();
}

import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'package:archive/archive_io.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path_provider/path_provider.dart';
import 'package:sherpa_onnx/sherpa_onnx.dart' as so;

/// Piper Telugu voices that speak on the phone itself, without internet:
/// maya (female) and venkatesh (male). Fetched once (about 130 MB) and kept.
const _rel = 'https://github.com/abhicreations07-code/folder_1/releases/download/piper-voices';

Directory? _root;
bool _fetching = false;

Future<Directory> _base() async =>
    _root ??= Directory('${(await getApplicationDocumentsDirectory()).path}/piper');

bool _ready(Directory b, String v) =>
    File('${b.path}/$v/model.onnx').existsSync() &&
    File('${b.path}/$v/tokens.txt').existsSync() &&
    Directory('${b.path}/espeak-ng-data').existsSync() &&
    File('${b.path}/ok').existsSync();

Future<void> _get(String url, File to) async {
  final c = HttpClient()..connectionTimeout = const Duration(seconds: 15);
  try {
    final r = await (await c.getUrl(Uri.parse(url))).close();
    if (r.statusCode != 200) throw 'http ${r.statusCode}';
    final part = File('${to.path}.part');
    final s = part.openWrite();
    await r.pipe(s);
    await part.rename(to.path);
  } finally {
    c.close(force: true);
  }
}

/// Fetch the voices once, quietly, at the app's start. Until they are here the other voices speak.
Future<void> preparePiper() async {
  if (kIsWeb || _fetching) return;
  final b = await _base();
  if (_ready(b, 'maya') && _ready(b, 'venkatesh')) return;
  _fetching = true;
  try {
    if (!b.existsSync()) b.createSync(recursive: true);
    for (final n in ['espeak-ng-data', 'piper-maya', 'piper-venkatesh']) {
      final z = File('${b.path}/$n.zip');
      if (!z.existsSync()) await _get('$_rel/$n.zip', z);
      final dest = n.startsWith('piper-') ? '${b.path}/${n.substring(6)}' : b.path;
      await Isolate.run(() => extractFileToDisk(z.path, dest));
      z.deleteSync();
    }
    File('${b.path}/ok').writeAsStringSync('1');
  } catch (_) {
    // tried again at the next opening
  } finally {
    _fetching = false;
  }
}

// ---- one helper isolate keeps both voices loaded ----
SendPort? _to;
Completer<SendPort>? _starting;

Future<SendPort> _worker(String base) async {
  if (_to != null) return _to!;
  if (_starting != null) return _starting!.future;
  _starting = Completer<SendPort>();
  final rp = ReceivePort();
  await Isolate.spawn(_main, [rp.sendPort, base]);
  _to = await rp.first as SendPort;
  _starting!.complete(_to);
  return _to!;
}

void _main(List a) {
  final back = a[0] as SendPort;
  final base = a[1] as String;
  so.initBindings();
  final tts = <bool, so.OfflineTts>{};
  so.OfflineTts load(bool male) => tts[male] ??= so.OfflineTts(so.OfflineTtsConfig(
        model: so.OfflineTtsModelConfig(
          vits: so.OfflineTtsVitsModelConfig(
            model: '$base/${male ? 'venkatesh' : 'maya'}/model.onnx',
            tokens: '$base/${male ? 'venkatesh' : 'maya'}/tokens.txt',
            dataDir: '$base/espeak-ng-data',
            noiseScale: .45,
            noiseScaleW: .6,
            lengthScale: 1.0,
          ),
          numThreads: 4,
          debug: false,
          provider: 'cpu',
        ),
      ));
  final rp = ReceivePort();
  back.send(rp.sendPort);
  rp.listen((m) {
    final l = m as List;
    final reply = l[3] as SendPort;
    try {
      final male = l[1] as bool;
      // a younger, brighter voice: said a little slower, then played a little higher;
      // the higher playback brings the pace back to normal.
      final k = male ? 1.05 : 1.09;
      final au = load(male).generate(text: l[0] as String, sid: 0, speed: 1 / (1.06 * k));
      so.writeWave(filename: l[2] as String, samples: au.samples, sampleRate: (au.sampleRate * k).round());
      reply.send(true);
    } catch (_) {
      reply.send(false);
    }
  });
}

int _fnv(String s) {
  var h = 0x811c9dc5;
  for (final c in s.codeUnits) {
    h = ((h ^ c) * 0x01000193) & 0xFFFFFFFF;
  }
  return h;
}

/// The Telugu sentence in the Piper voice, made on the phone and kept; null when the voices are not here yet.
Future<File?> piperSpeech(String t, {bool male = false}) async {
  if (kIsWeb || t.trim().isEmpty) return null;
  try {
    final b = await _base();
    final v = male ? 'venkatesh' : 'maya';
    if (!_ready(b, v)) {
      unawaited(preparePiper());
      return null;
    }
    final d = Directory('${b.path}/said');
    if (!d.existsSync()) d.createSync();
    final f = File('${d.path}/v2$v-${_fnv(t).toRadixString(16)}-${t.length}.wav');
    if (f.existsSync() && f.lengthSync() > 100) return f;
    final w = await _worker(b.path);
    final rp = ReceivePort();
    w.send([t, male, f.path, rp.sendPort]);
    final ok = await rp.first.timeout(const Duration(seconds: 20)) as bool;
    rp.close();
    return ok && f.existsSync() ? f : null;
  } catch (_) {
    return null;
  }
}

import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'package:archive/archive_io.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'clips.dart' show playFile;
import 'te_names.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sherpa_onnx/sherpa_onnx.dart' as so;

/// Piper Telugu voices that speak on the phone itself, without internet:
/// maya (female) and venkatesh (male). Fetched once (about 130 MB) and kept.
const _rel = 'https://github.com/abhicreations07-code/folder_1/releases/download/piper-voices2';

Directory? _root;
bool _fetching = false;

/// what the Piper voice is doing now, shown in Profile → Telugu voice
final piperState = ValueNotifier<String>('');

Future<Directory> _base() async =>
    _root ??= Directory('${(await getApplicationDocumentsDirectory()).path}/piper2');

bool _ready(Directory b, String v) =>
    File('${b.path}/$v/model.onnx').existsSync() &&
    File('${b.path}/$v/tokens.txt').existsSync() &&
    Directory('${b.path}/espeak-ng-data').existsSync() &&
    File('${b.path}/ok').existsSync();

Future<void> _get(String url, File to, String label) async {
  final c = HttpClient()..connectionTimeout = const Duration(seconds: 15);
  try {
    final r = await (await c.getUrl(Uri.parse(url))).close();
    if (r.statusCode != 200) throw 'download ${r.statusCode}';
    final part = File('${to.path}.part');
    final s = part.openWrite();
    final all = r.contentLength;
    var got = 0, shown = -1;
    await for (final b in r) {
      s.add(b);
      got += b.length;
      final pc = all > 0 ? got * 100 ~/ all : -1;
      if (pc != shown && (pc - shown >= 2 || pc == 100)) {
        shown = pc;
        piperState.value = 'Downloading $label ${pc >= 0 ? '$pc%' : '${got >> 20} MB'}';
      }
    }
    await s.close();
    if (all > 0 && got != all) throw 'download cut ($got of $all)';
    await part.rename(to.path);
  } finally {
    c.close(force: true);
  }
}

/// Fetch the voices once, quietly, at the app's start. Until they are here the other voices speak.
Future<void> preparePiper() async {
  if (kIsWeb || _fetching) return;
  final b = await _base();
  if (_ready(b, 'maya') && _ready(b, 'venkatesh')) {
    if (piperState.value.isEmpty) piperState.value = 'Ready';
    return;
  }
  _fetching = true;
  try {
    if (!b.existsSync()) b.createSync(recursive: true);
    const labels = {'espeak-ng-data': 'sounds', 'piper-maya': 'female voice', 'piper-venkatesh': 'male voice'};
    for (final n in ['espeak-ng-data', 'piper-maya', 'piper-venkatesh']) {
      final done = n.startsWith('piper-')
          ? File('${b.path}/${n.substring(6)}/model.onnx').existsSync()
          : Directory('${b.path}/espeak-ng-data').existsSync();
      if (done) continue;
      final z = File('${b.path}/$n.zip');
      if (!z.existsSync()) await _get('$_rel/$n.zip', z, labels[n]!);
      piperState.value = 'Setting up ${labels[n]}…';
      final dest = n.startsWith('piper-') ? '${b.path}/${n.substring(6)}' : b.path;
      final zp = z.path;
      await Isolate.run(() async {
        final a = ZipDecoder().decodeBytes(File(zp).readAsBytesSync());
        for (final e in a.files) {
          if (!e.isFile) continue;
          final o = File('$dest/${e.name}');
          o.parent.createSync(recursive: true);
          o.writeAsBytesSync(e.content as List<int>);
        }
      });
      z.deleteSync();
    }
    File('${b.path}/ok').writeAsStringSync('1');
    piperState.value = 'Ready';
  } catch (e) {
    piperState.value = 'Not ready: $e';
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
  final err = ReceivePort();
  err.listen((e) => piperState.value = 'Voice error: ${(e as List).first}');
  await Isolate.spawn(_main, [rp.sendPort, base], onError: err.sendPort);
  _to = await rp.first.timeout(const Duration(seconds: 20)) as SendPort;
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
      final src = au.samples;
      final n = (src.length / k).floor();
      final out = Float32List(n);
      for (var i = 0; i < n; i++) {
        final x = i * k;
        final j = x.floor();
        final f = x - j;
        final a0 = src[j];
        final a1 = j + 1 < src.length ? src[j + 1] : a0;
        out[i] = a0 + (a1 - a0) * f;
      }
      so.writeWave(filename: l[2] as String, samples: out, sampleRate: au.sampleRate);
      reply.send('ok');
    } catch (e) {
      reply.send('$e');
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
/// Guard: the voice is used in the popup only after a test in Profile played well,
/// and it is switched off by itself if it ever closed the app.
Future<File?> piperSpeech(String t, {bool male = false, bool test = false}) async {
  if (kIsWeb || t.trim().isEmpty) return null;
  t = teluguNames(t); // English-typed names said in Telugu
  try {
    final b = await _base();
    final trying = File('${b.path}/trying'), off = File('${b.path}/off'), works = File('${b.path}/works');
    if (_to == null && trying.existsSync()) {
      trying.deleteSync();
      off.writeAsStringSync('1');
    }
    if (off.existsSync()) {
      piperState.value = 'Voice stopped: it closed the app last time. Press Download again to retry.';
      return null;
    }
    if (!test && !works.existsSync()) {
      if (_ready(b, 'maya') && _ready(b, 'venkatesh')) piperState.value = 'Ready · press Female or Male once to switch it on';
      unawaited(preparePiper());
      return null;
    }
    final v = male ? 'venkatesh' : 'maya';
    if (!_ready(b, v)) {
      unawaited(preparePiper());
      return null;
    }
    final d = Directory('${b.path}/said');
    if (!d.existsSync()) d.createSync();
    final f = File('${d.path}/v5$v-${_fnv(t).toRadixString(16)}-${t.length}.wav');
    if (f.existsSync() && f.lengthSync() > 100) return f;
    if (!works.existsSync()) trying.writeAsStringSync('1');
    final w = await _worker(b.path);
    final rp = ReceivePort();
    w.send([t, male, f.path, rp.sendPort]);
    final r = await rp.first.timeout(const Duration(seconds: 25)) as String;
    rp.close();
    if (r == 'ok') {
      if (trying.existsSync()) trying.deleteSync();
      works.writeAsStringSync('1');
      piperState.value = 'Ready · on';
    } else {
      piperState.value = 'Voice error: $r';
    }
    return r == 'ok' && f.existsSync() ? f : null;
  } catch (e) {
    piperState.value = 'Voice error: $e';
    _to = null;
    _starting = null;
    return null;
  }
}

/// Profile → Telugu voice → Download again
Future<void> piperRefetch() async {
  final b = await _base();
  try {
    if (b.existsSync()) b.deleteSync(recursive: true);
  } catch (_) {}
  _to = null;
  _starting = null;
  piperState.value = '';
  await preparePiper();
}

/// Profile → Telugu voice: shows whether the voice is here, and plays a test
Future<void> piperSheet(BuildContext context) async {
  unawaited(preparePiper());
  var busy = false;
  await showModalBottomSheet(
    context: context,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (c) => StatefulBuilder(
      builder: (c, set) {
        Future<void> test(bool male) async {
          if (busy) return;
          set(() => busy = true);
          final f = await piperSpeech(male ? 'నమస్తే అభిషేక్ గారు, పన్నెండు వందల ఇరవై రూపాయలు రావాలి.' : 'ఈరోజు మీరు ముగ్గురికి డెలివరీ ఇవ్వాలి.', male: male, test: true);
          if (f != null) await playFile(f);
          set(() => busy = false);
        }

        Widget btn(String t, IconData i, VoidCallback? on) => Expanded(
              child: OutlinedButton.icon(
                onPressed: on,
                icon: Icon(i, size: 20),
                label: Text(t),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF163A9E),
                  minimumSize: const Size(0, 46),
                  side: const BorderSide(color: Color(0xFFC9D5EE)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            );
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Telugu voice (Piper)', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Color(0xFF111827))),
              const SizedBox(height: 4),
              const Text('Works on the phone without internet. Downloaded once (about 125 MB).',
                  style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B))),
              const SizedBox(height: 14),
              ValueListenableBuilder<String>(
                valueListenable: piperState,
                builder: (_, v, __) {
                  final ok = v.startsWith('Ready');
                  final bad = v.startsWith('Not') || v.startsWith('Voice error');
                  return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Icon(ok ? Icons.check_circle_rounded : bad ? Icons.error_outline_rounded : Icons.downloading_rounded,
                        color: ok ? const Color(0xFF15924A) : bad ? const Color(0xFFB91C1C) : const Color(0xFF163A9E)),
                    const SizedBox(width: 10),
                    Expanded(child: SelectableText(v.isEmpty ? 'Starting…' : v, style: const TextStyle(fontSize: 14.5, color: Color(0xFF1F2937)))),
                  ]);
                },
              ),
              const SizedBox(height: 16),
              Row(children: [
                btn('Female', Icons.play_arrow_rounded, busy ? null : () => test(false)),
                const SizedBox(width: 10),
                btn('Male', Icons.play_arrow_rounded, busy ? null : () => test(true)),
              ]),
              const SizedBox(height: 10),
              Row(children: [btn('Download again', Icons.refresh_rounded, busy ? null : () => piperRefetch())]),
            ]),
          ),
        );
      },
    ),
  );
}

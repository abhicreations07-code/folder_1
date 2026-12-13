import 'dart:async';

import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:just_audio/just_audio.dart';

import 'data.dart';

/// పాటలు streaming లో — మొత్తం download అయ్యేవరకు ఆగకుండా, కొంచెం load అవగానే play అయి
/// మిగతాది play అవుతూనే load అవుతుంది (YouTube / Spotify లాగా). ఒకసారి విన్న పాట phone cache నుంచి వెంటనే.
class Audio {
  final _p = AudioPlayer(
    audioLoadConfiguration: const AudioLoadConfiguration(
      androidLoadControl: AndroidLoadControl(
        minBufferDuration: Duration(seconds: 15),
        maxBufferDuration: Duration(seconds: 120),
        bufferForPlaybackDuration: Duration(milliseconds: 600), // ఇంత load అవగానే play
        bufferForPlaybackAfterRebufferDuration: Duration(milliseconds: 1500),
      ),
    ),
  );
  final _done = StreamController<void>.broadcast();
  StreamSubscription? _st;

  Audio() {
    _st = _p.playerStateStream.listen((s) {
      if (s.processingState == ProcessingState.completed) _done.add(null);
    });
  }

  Stream<Duration> get onPositionChanged => _p.positionStream;
  Stream<Duration> get onDurationChanged => _p.durationStream.where((d) => d != null).map((d) => d!);
  Stream<void> get onPlayerComplete => _done.stream;
  Stream<bool> get onBuffering =>
      _p.playerStateStream.map((s) => s.processingState == ProcessingState.loading || s.processingState == ProcessingState.buffering).distinct();

  /// server link అయితే: cache లో ఉంటే అక్కడి నుంచి, లేకపోతే stream
  Future<void> playSrc(String src) async {
    try {
      if (Song.isUrl(src)) {
        final hit = await DefaultCacheManager().getFileFromCache(src);
        if (hit != null && await hit.file.exists()) {
          await _p.setFilePath(hit.file.path, preload: false);
        } else {
          await _p.setUrl(src, preload: false);
        }
      } else {
        await _p.setFilePath(src, preload: false);
      }
      unawaited(_p.play());
    } catch (_) {}
  }

  /// తర్వాతి పాట ముందే phone cache లోకి — swipe చేయగానే వెంటనే play
  static void prefetch(String? src) {
    if (src == null || !Song.isUrl(src)) return;
    () async {
      try {
        final h = await DefaultCacheManager().getFileFromCache(src);
        if (h == null) await DefaultCacheManager().downloadFile(src);
      } catch (_) {}
    }();
  }

  Future<void> seek(Duration d) => _p.seek(d);
  Future<void> pause() => _p.pause();
  Future<void> resume() async => unawaited(_p.play());
  Future<void> stop() => _p.stop();
  void dispose() {
    _st?.cancel();
    _done.close();
    _p.dispose();
  }
}

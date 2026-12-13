import 'dart:async';

import 'package:audioplayers/audioplayers.dart' as ap;
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:just_audio/just_audio.dart';


/// పాటలు streaming లో — కొంచెం load అవగానే play, మిగతాది play అవుతూనే load (ExoPlayer).
/// ఏ కారణం చేతనైనా అది పనిచేయకపోతే వెంటనే పాత player తో play — పాట ఎప్పుడూ ఆగదు.
class Audio {
  final _j = AudioPlayer();
  final _b = ap.AudioPlayer();
  bool _useB = false;
  final _pos = StreamController<Duration>.broadcast();
  final _dur = StreamController<Duration>.broadcast();
  final _done = StreamController<void>.broadcast();
  final _buf = StreamController<bool>.broadcast();
  final _subs = <StreamSubscription>[];
  static String? lastError;

  Audio() {
    _subs.add(_j.positionStream.listen((p) => _useB ? null : _pos.add(p)));
    _subs.add(_j.durationStream.listen((d) => (_useB || d == null) ? null : _dur.add(d)));
    _subs.add(_j.playerStateStream.listen((s) {
      if (_useB) return;
      if (s.processingState == ProcessingState.completed) _done.add(null);
      _buf.add(s.playing && (s.processingState == ProcessingState.loading || s.processingState == ProcessingState.buffering));
    }, onError: (_) {}));
    _subs.add(_j.playbackEventStream.listen((_) {}, onError: (Object e, StackTrace _) {
      lastError = '$e';
    }));
    _subs.add(_b.onPositionChanged.listen((p) => _useB ? _pos.add(p) : null));
    _subs.add(_b.onDurationChanged.listen((d) => _useB ? _dur.add(d) : null));
    _subs.add(_b.onPlayerComplete.listen((_) => _useB ? _done.add(null) : null));
  }

  Stream<Duration> get onPositionChanged => _pos.stream;
  Stream<Duration> get onDurationChanged => _dur.stream;
  Stream<void> get onPlayerComplete => _done.stream;
  Stream<bool> get onBuffering => _buf.stream.distinct();

  Future<void> playSrc(String src) async {
    await stop();
    String path = src;
    bool local = !_isUrl(src);
    if (!local) {
      try {
        final hit = await DefaultCacheManager().getFileFromCache(src);
        if (hit != null && await hit.file.exists()) {
          path = hit.file.path;
          local = true;
        }
      } catch (_) {}
    }
    try {
      _useB = false;
      _buf.add(true);
      if (local) {
        await _j.setFilePath(path).timeout(const Duration(seconds: 12));
      } else {
        await _j.setUrl(path).timeout(const Duration(seconds: 12));
      }
      unawaited(_j.play());
    } catch (e) {
      lastError = '$e';
      // backup player
      _useB = true;
      _buf.add(false);
      try {
        await _j.stop();
      } catch (_) {}
      await _b.play(local ? ap.DeviceFileSource(path) : ap.UrlSource(path));
    }
  }

  /// తర్వాతి పాట ముందే phone cache లోకి — swipe చేయగానే వెంటనే play
  static void prefetch(String? src) {
    if (src == null || !_isUrl(src)) return;
    () async {
      try {
        final h = await DefaultCacheManager().getFileFromCache(src);
        if (h == null) await DefaultCacheManager().downloadFile(src);
      } catch (_) {}
    }();
  }

  Future<void> seek(Duration d) => _useB ? _b.seek(d) : _j.seek(d);
  Future<void> pause() => _useB ? _b.pause() : _j.pause();
  Future<void> resume() async => _useB ? await _b.resume() : unawaited(_j.play());
  Future<void> stop() async {
    try {
      await _j.stop();
    } catch (_) {}
    try {
      await _b.stop();
    } catch (_) {}
  }

  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    _j.dispose();
    _b.dispose();
    _pos.close();
    _dur.close();
    _done.close();
    _buf.close();
  }
}

bool _isUrl(String? s) => s != null && (s.startsWith('http://') || s.startsWith('https://'));

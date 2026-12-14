import 'dart:async';

import 'package:audioplayers/audioplayers.dart' as ap;
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:just_audio/just_audio.dart';


/// పాటలు streaming లో — కొంచెం load అవగానే play, మిగతాది play అవుతూనే load (ExoPlayer).
/// ఏ కారణం చేతనైనా అది పనిచేయకపోతే వెంటనే పాత player తో play — పాట ఎప్పుడూ ఆగదు.
class Audio {
  final _j = AudioPlayer(
    audioLoadConfiguration: const AudioLoadConfiguration(
      androidLoadControl: AndroidLoadControl(
        minBufferDuration: Duration(seconds: 20),
        maxBufferDuration: Duration(seconds: 120),
        bufferForPlaybackDuration: Duration(milliseconds: 700), // ఇంత load అవగానే play
        bufferForPlaybackAfterRebufferDuration: Duration(seconds: 2),
        backBufferDuration: Duration(seconds: 120), // వెనక్కి జరిపితే మళ్ళీ load లేకుండా
      ),
    ),
  );
  // MP3 లో ముందుకు / వెనక్కి జరిపినప్పుడు మొదటి నుంచి చదవకుండా నేరుగా ఆ చోటికి
  static const _opts = ProgressiveAudioSourceOptions(
    androidExtractorOptions: AndroidExtractorOptions(
      constantBitrateSeekingEnabled: true,
      constantBitrateSeekingAlwaysEnabled: true,
      mp3Flags: AndroidExtractorOptions.flagMp3EnableIndexSeeking,
    ),
  );
  Timer? _dog;
  int _req = 0;
  ProcessingState? _lastPs; // వేగంగా swipe చేసినప్పుడు — చివరి పాట మాత్రమే play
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
      // పాట అయిపోయినప్పుడు ఒక్కసారే — తర్వాతి పాట రెండుసార్లు దాటకుండా
      if (s.processingState == ProcessingState.completed && _lastPs != ProcessingState.completed) _done.add(null);
      _lastPs = s.processingState;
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
    final my = ++_req;
    await stop();
    if (my != _req) return;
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
      // play అవుతూనే మొత్తం పాట phone లోకి — తర్వాత ఎక్కడికి జరిపినా, మళ్ళీ విన్నా వెంటనే
      if (!local) prefetch(src);
    }
    if (my != _req) return; // ఈ లోపు వేరే పాటకి వెళ్ళారు
    try {
      _useB = false;
      _buf.add(true);
      final uri = local ? Uri.file(path) : Uri.parse(path);
      final load = _j.setAudioSource(ProgressiveAudioSource(uri, options: _opts));
      unawaited(_j.play()); // load అవుతూనే play కి సిద్ధం — ఆలస్యం లేదు
      await load.timeout(const Duration(seconds: 12));
      if (my != _req) return;
      // 7 సెకన్లలో పాట కదలకపోతే — పాత player తో
      _dog?.cancel();
      _dog = Timer(const Duration(seconds: 7), () {
        if (!_useB && _j.playing && _j.position == Duration.zero) _backup(local, path);
      });
    } catch (e) {
      lastError = '$e';
      if (my != _req) return;
      await _backup(local, path);
    }
  }

  Future<void> _backup(bool local, String path) async {
    _useB = true;
    _buf.add(false);
    try {
      await _j.stop();
    } catch (_) {}
    try {
      await _b.play(local ? ap.DeviceFileSource(path) : ap.UrlSource(path));
    } catch (_) {}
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
    _dog?.cancel();
    try {
      await _j.stop();
    } catch (_) {}
    try {
      await _b.stop();
    } catch (_) {}
  }

  void dispose() {
    _dog?.cancel();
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

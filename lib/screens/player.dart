import 'dart:async';

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../audio.dart';
import '../cloud.dart';
import '../data.dart';
import '../main.dart';
import '../ui.dart';
import 'learn.dart';
import 'lists.dart';

/// Premium Audio Player
class PlayerPage extends StatefulWidget {
  final String title;
  final List<Pick> list;
  final int start;
  final int startMs; // Listen Together: host ఉన్న చోటి నుంచి
  final bool startPlaying;
  const PlayerPage({super.key, required this.title, required this.list, required this.start, this.startMs = 0, this.startPlaying = true});
  @override
  State<PlayerPage> createState() => _PlayerPageState();

  static _PlayerPageState? _active;

  /// Listen Together: host చెప్పినట్టు — తెరిచి ఉన్న player కి. పాట ఈ జాబితాలో లేకపోతే false.
  static Future<bool> applyRemote(String ref, bool playing, int posMs) async {
    final a = _active;
    if (a == null || !a.mounted) return false;
    return a._remote(ref, playing, posMs);
  }
}

class _PlayerPageState extends State<PlayerPage> {
  final _ap = Audio();
  final _sug = ScrollController();
  late int _idx = widget.start.clamp(0, widget.list.length - 1).toInt();
  late PageController _pc = PageController(initialPage: _idx);
  PageController? _fc; // Music Flow (reels) కోసం
  int _mode = 0; // 0 Song, 1 Video, 2 Music Flow
  bool get _flow => _mode == 2;
  final List<PageController> _old = [];
  bool _auto = false; // button తో మారుస్తున్నప్పుడు swipe గా లెక్కించకూడదు
  bool _playing = false;
  bool _paused = false; // user ఆపితేనే Music Flow లో ▶
  bool _dragging = false; // time line ని వేలితో లాగుతున్నప్పుడు
  bool _buf = false; // పాట load అవుతోంది
  bool _loop = false;
  Duration _pos = Duration.zero;
  Duration _dur = Duration.zero;
  final List<StreamSubscription> _subs = [];

  // బొమ్మ రంగు నుంచి background — ప్రతి పాటకి ఆటోమేటిక్‌గా
  static final Map<String, List<Color>> _toneCache = {};
  static final Map<String, double> _aspects = {}; // upload చేసిన బొమ్మ వెడల్పు / ఎత్తు

  double _aspOf(Song s) {
    final p = s.coverImage;
    return p == null ? 1.0 : (_aspects[p] ?? 1.0);
  }

  /// బొమ్మ అసలు సైజు (crop చేయకుండా అదే ఆకారంలో చూపడానికి)
  Future<void> _loadAspect(Song s) async {
    final p = s.coverImage;
    if (p == null || _aspects.containsKey(p)) return;
    try {
      final buf = await ui.ImmutableBuffer.fromUint8List(await (await _local(p)).readAsBytes());
      final d = await ui.ImageDescriptor.encoded(buf);
      if (d.width > 0 && d.height > 0) _aspects[p] = d.width / d.height;
      d.dispose();
      buf.dispose();
    } catch (_) {
      _aspects[p] = 1.0;
    }
    if (mounted) setState(() {});
  }
  Color _tone = const Color(0xFF2B3A6B);
  Color _tone2 = const Color(0xFF1F6B6B);

  /// thumbnail లో ఎక్కువగా కనిపించే రెండు రంగులు (అంచుల్లో ఉండే background కి ఎక్కువ బరువు)
  static List<Color> _dominant(ByteData bd, int w, int h, {int y0 = 0, int? y1}) {
    const bins = 24;
    final sum = List.generate(bins, (_) => [0.0, 0.0, 0.0, 0.0]); // r, g, b, weight
    for (var y = y0; y < (y1 ?? h); y++) {
      for (var x = 0; x < w; x++) {
        final i = (y * w + x) * 4;
        final c = Color.fromARGB(255, bd.getUint8(i), bd.getUint8(i + 1), bd.getUint8(i + 2));
        final hsl = HSLColor.fromColor(c);
        if (hsl.saturation < .18 || hsl.lightness < .08 || hsl.lightness > .93) continue; // నలుపు / తెలుపు / బూడిద వదిలేయి
        // ఎక్కువ కనిపించే రంగు — ఎన్ని pixels ఉన్నాయో దానికే ఎక్కువ బరువు
        final wgt = .55 + .45 * hsl.saturation;
        final b = (hsl.hue / 360 * bins).floor() % bins;
        sum[b][0] += c.red * wgt;
        sum[b][1] += c.green * wgt;
        sum[b][2] += c.blue * wgt;
        sum[b][3] += wgt;
      }
    }
    // పక్క bins కలిపి చూడు — ఒకే రంగు రెండు bins లో పడినా సరే
    double score(int b) => sum[b][3] + .5 * sum[(b + 1) % bins][3] + .5 * sum[(b + bins - 1) % bins][3];
    final order = List.generate(bins, (i) => i)..sort((a, b) => score(b).compareTo(score(a)));
    Color col(int b) {
      final n = [b, (b + 1) % bins, (b + bins - 1) % bins];
      double r = 0, g = 0, bl = 0, wt = 0;
      for (final k in n) {
        final f = k == b ? 1.0 : .5;
        r += sum[k][0] * f;
        g += sum[k][1] * f;
        bl += sum[k][2] * f;
        wt += sum[k][3] * f;
      }
      return Color.fromARGB(255, (r / wt).round(), (g / wt).round(), (bl / wt).round());
    }
    if (score(order[0]) <= 0) return [];
    final first = col(order[0]);
    // రెండో రంగు: మొదటి దానికి కనీసం 3 bins దూరం, కొంచెమైనా ఉంటే
    for (final b in order.skip(1)) {
      final d = (b - order[0]).abs();
      if (d >= 3 && d <= bins - 3 && score(b) > score(order[0]) * .18) return [first, col(b)];
    }
    return [first];
  }

  Future<void> _loadTone(Song s) async {
    final p = s.image ?? s.coverImage; // thumbnail రంగే
    final base = (kPal[s.color] ?? kPal['teal']!)[0];
    var cs = <Color>[base];
    if (p != null) {
      final hit = _toneCache[p];
      if (hit != null) {
        cs = hit;
      } else {
        try {
          final bytes = await (await _local(p)).readAsBytes();
          final codec = await ui.instantiateImageCodec(bytes, targetWidth: 40, targetHeight: 40);
          final fr = await codec.getNextFrame();
          final bd = await fr.image.toByteData(format: ui.ImageByteFormat.rawRgba);
          if (bd != null) {
            // బొమ్మను పైన / కింద రెండు భాగాలుగా — పై భాగం రంగు పైన, కింది భాగం రంగు కింద
            final iw = fr.image.width, ih = fr.image.height;
            final t = _dominant(bd, iw, ih, y1: ih ~/ 2);
            final b = _dominant(bd, iw, ih, y0: ih ~/ 2);
            if (t.isNotEmpty || b.isNotEmpty) cs = [t.isNotEmpty ? t[0] : b[0], b.isNotEmpty ? b[0] : t[0]];
          }
        } catch (_) {}
        _toneCache[p] = cs;
      }
    }
    if (mounted) {
      setState(() {
        _tone = cs[0];
        _tone2 = cs.length > 1 ? cs[1] : cs[0];
      });
    }
  }

  Color _shade(double light, {double maxSat = .78, bool second = false}) {
    final h = HSLColor.fromColor(second ? _tone2 : _tone);
    return h.withLightness(light).withSaturation(h.saturation.clamp(.35, maxSat)).toColor();
  }

  List<Pick> get _items => widget.list;
  Pick get _cur => _items[_idx];

  @override
  void initState() {
    super.initState();
    Cloud.loadViews();
    PlayerPage._active = this;
    _subs.add(_ap.onPositionChanged.listen((p) => (mounted && !_dragging) ? setState(() => _pos = p) : null));
    _subs.add(_ap.onDurationChanged.listen((d) => mounted ? setState(() => _dur = d) : null));
    _subs.add(_ap.onBuffering.listen((b) => mounted ? setState(() => _buf = b) : null));
    _subs.add(_ap.onPlayerComplete.listen((_) {
      _flushTime();
      _loop ? _play(_idx) : _step(1);
    }));
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _play(_idx);
      if (widget.startMs > 0 && _cur.song.hasAudio) await _ap.seek(Duration(milliseconds: widget.startMs));
      if (!_cur.song.hasAudio && _cur.song.hasVideo && mounted) {
        _openVideo(); // MP3 లేకపోతే నేరుగా video
        return;
      }
      if (!widget.startPlaying && _playing) {
        await _ap.pause();
        if (mounted) setState(() {
          _playing = false;
          _paused = true;
        });
      }
    });
  }

  bool get _isHost => Store.I.room != null && Store.I.roomHost && Cloud.ready;

  /// Host: room లో అందరికీ ఇప్పటి స్థితి
  void _pub() {
    if (!_isHost) return;
    Cloud.publish(Store.I.room!, songRef: _cur.ref, playing: _playing, posMs: _pos.inMilliseconds);
  }

  Future<bool> _remote(String ref, bool playing, int posMs) async {
    final i = _items.indexWhere((p) => p.ref == ref);
    if (i < 0) return false;
    if (_mode == 1 && playing) {
      _resume = false; // host పాట మొదలుపెట్టాడు — video ఆపి పాటకి
      _vAt = _vPicks.indexWhere((p) => p.ref == _cur.ref).clamp(0, _vPicks.length).toInt();
      _setMode(0);
    }
    if (i != _idx) await _play(i, remote: true);
    if (!mounted || !_cur.song.hasAudio) return true;
    if ((_pos.inMilliseconds - posMs).abs() > 700) {
      if (mounted) setState(() => _pos = Duration(milliseconds: posMs));
      await _ap.seek(Duration(milliseconds: posMs));
    }
    if (playing != _playing) {
      playing ? await _ap.resume() : await _ap.pause();
      if (mounted) setState(() {
        _playing = playing;
        _paused = !playing;
      });
    }
    return true;
  }

  @override
  void dispose() {
    if (_mode != 0) _edge(false);
    _flushTime();
    if (PlayerPage._active == this) PlayerPage._active = null;
    for (final s in _subs) {
      s.cancel();
    }
    _ap.dispose();
    _sug.dispose();
    _pc.dispose();
    _fc?.dispose();
    for (final c in _old) {
      c.dispose();
    }
    super.dispose();
  }

  final Set<String> _viewed = {};
  Future<void> _play(int i, {bool fromSwipe = false, bool remote = false}) async {
    if (i >= 0 && i < _items.length && _viewed.add(_items[i].ref)) Cloud.addView(_items[i].ref);
    if (!fromSwipe && _pc.hasClients && (_pc.page ?? _idx).round() != i) {
      _auto = true;
      _pc.animateToPage(i, duration: const Duration(milliseconds: 420), curve: Curves.easeOutCubic).whenComplete(() => _auto = false);
    }
    final fc = _fc;
    if (!fromSwipe && _flow && fc != null && fc.hasClients && (fc.page ?? _idx).round() != i) {
      _auto = true;
      fc.animateToPage(i, duration: const Duration(milliseconds: 420), curve: Curves.easeOutCubic).whenComplete(() => _auto = false);
    }
    _flushTime();
    // screen మారగానే వెంటనే ఆ పాటే — పాత పాట ఆపడం playSrc లోనే
    setState(() {
      _idx = i;
      _paused = !_items[i].song.hasAudio;
      _pos = Duration.zero;
      _dur = Duration.zero;
    });
    final s = _cur.song;
    _loadTone(s);
    for (final j in [i, i - 1, i + 1, i + 2]) {
      if (j >= 0 && j < _items.length) {
        _loadAspect(_items[j].song);
        // పక్క పాటల బొమ్మలు ముందే — swipe చేయగానే బొమ్మ వెంటనే
        warmImage(context, _items[j].song.reelImage, width: (MediaQuery.of(context).size.width * MediaQuery.of(context).devicePixelRatio).round());
        warmImage(context, _items[j].song.coverImage);
      }
    }
    // తర్వాతి పాట ముందే phone లోకి — next / swipe చేయగానే వెంటనే play
    if (i + 1 < _items.length) Audio.prefetch(_items[i + 1].song.media);
    if (s.hasAudio) {
      Store.I.played(_cur.ref);
      await _ap.playSrc(s.media!);
      if (!mounted || _idx != i) return; // ఈ లోపు వేరే పాటకి swipe చేశారు
      if (_mode == 1) {
        // పాట load అయ్యేలోపే Video నొక్కారు — పాట వెనుక వినిపించకూడదు
        _resume = true;
        await _ap.pause();
        return;
      }
      setState(() => _playing = true);
      Cloud.logPlay(id: s.id, title: s.title, cls: _cur.cls, sec: _cur.sec);
      _since = DateTime.now();
      _timing = _cur;
    } else {
      await _ap.stop();
      if (mounted) setState(() => _playing = false);
    }
    if (!remote) _pub();
    _scrollToCur();
  }

  void _scrollToCur() {
    if (!_sug.hasClients) return;
    final w = (MediaQuery.of(context).size.width - 28 - 3 * 6) / 4;
    final target = (_idx * (w + 6)).clamp(0.0, _sug.position.maxScrollExtent);
    _sug.animateTo(target, duration: const Duration(milliseconds: 300), curve: Curves.easeOutCubic);
  }

  void _step(int d) => _play((_idx + d + _items.length) % _items.length);

  Future<void> _toggle() async {
    if (!_cur.song.hasAudio) {
      toast(context, 'No MP3 for this song yet');
      return;
    }
    if (_playing) {
      await _ap.pause();
      _flushTime();
    } else {
      await _ap.resume();
      _since = DateTime.now();
      _timing = _cur;
    }
    setState(() {
      _playing = !_playing;
      _paused = !_playing;
    });
    _pub();
  }

  // ఎంత సేపు విన్నారు — Admin Stats కోసం
  DateTime? _since;
  Pick? _timing;
  void _flushTime() {
    final s = _since, p = _timing;
    _since = null;
    if (s == null || p == null) return;
    Cloud.logTime(id: p.song.id, cls: p.cls, secs: DateTime.now().difference(s).inSeconds);
  }

  String _t(Duration d) => '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  // ───────── Song | Video | Music Flow ─────────
  List<Pick> _vPicks = const []; // Music Flow లాగా — ఈ జాబితాలోని పాటలన్నీ, అదే వరుసలో
  List<Lesson> _vids = const [];
  int _vStart = 0, _vAt = 0;
  bool _resume = false; // video కి వెళ్ళేముందు పాట play అవుతోందా

  /// Video, Music Flow — phone కింది బటన్ల వెనుక వరకు screen మొత్తం
  static void _edge(bool on) => on
      ? SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge)
      : SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual, overlays: SystemUiOverlay.values);

  void _setMode(int m) {
    if (m == _mode) return;
    if (m == 1) return _openVideo();
    final from = _mode;
    _edge(m != 0);
    var idx = _idx;
    if (from == 1 && _vPicks.isNotEmpty) {
      idx = _vAt.clamp(0, _items.length - 1).toInt();
    }
    final moved = idx != _idx;
    setState(() {
      _idx = idx;
      if (m == 2) {
        if (_fc != null) _old.add(_fc!);
        _fc = PageController(initialPage: idx);
      } else {
        _old.add(_pc);
        _pc = PageController(initialPage: idx);
      }
      _mode = m;
    });
    if (from != 1) return;
    // Video లో వేరే పాటకి వెళ్ళి ఉంటే ఆ పాటే; లేకపోతే ఆపిన చోటి నుంచే
    if (moved) {
      _play(idx);
    } else if (_resume && !_playing && _cur.song.hasAudio) {
      _toggle();
    }
  }

  void _openVideo() {
    _resume = _playing;
    if (_playing) _toggle(); // పాట, video రెండూ ఒకేసారి వినిపించకూడదు
    _vPicks = _items;
    _vids = [
      for (final p in _vPicks)
        Lesson(id: p.ref, cls: p.cls, grp: 'song', subj: p.sec, title: p.song.title, thumb: p.song.reelImage, video: p.song.hasVideo ? p.song.video : null),
    ];
    _vStart = _vAt = _idx;
    _edge(true);
    setState(() => _mode = 1);
  }

  /// Video — మిగతా reels లాగానే screen మొత్తం, పైకి swipe చేస్తే తర్వాతి పాట video
  Widget _videoView() => VideoReels(
        key: const ValueKey('video'),
        items: _vids,
        start: _vStart,
        header: _topBar(() => _setMode(0)),
        onIndex: (i) => _vAt = i,
      );

  /// పై వరుస — మూడు చోట్లా ఒకే చోట, మార్చినప్పుడు కదలదు
  Widget _topBar(VoidCallback back) => SizedBox(
        height: 48,
        child: Row(children: [
          Padding(
            padding: const EdgeInsets.only(left: 10),
            child: Pressable(
              onTap: back,
              // box లేకుండా — arrow మాత్రమే
              child: const SizedBox(width: 40, height: 40, child: Icon(Icons.arrow_back_rounded, size: 26, color: Colors.white, shadows: [Shadow(color: Color(0x66000000), blurRadius: 8)])),
            ),
          ),
          Expanded(child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: _modePill()))),
          const SizedBox(width: 50),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _mode == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _mode != 0) _setMode(0);
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: const SystemUiOverlayStyle(statusBarColor: Colors.transparent, statusBarIconBrightness: Brightness.light, statusBarBrightness: Brightness.dark, systemNavigationBarColor: Colors.transparent, systemNavigationBarDividerColor: Colors.transparent, systemNavigationBarIconBrightness: Brightness.light, systemNavigationBarContrastEnforced: false),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 320),
          switchInCurve: Curves.easeOut,
          switchOutCurve: Curves.easeIn,
          child: _mode == 1 ? _videoView() : (_flow ? _flowView(context) : _songView(context)),
        ),
      ),
    );
  }

  /// పైన Song | Video | Music Flow
  Widget _modePill() {
    Widget seg(int m, String t, IconData ic) {
      final on = _mode == m;
      final col = on ? const Color(0xFF10162A) : Colors.white;
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _setMode(m),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          height: 23,
          padding: const EdgeInsets.symmetric(horizontal: 8.5),
          decoration: BoxDecoration(color: on ? Colors.white : const Color(0x00FFFFFF), borderRadius: BorderRadius.circular(16)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(ic, size: 11, color: col),
            const SizedBox(width: 3.5),
            Text(t, style: TextStyle(color: col, fontSize: 9.3, height: 1.2, fontWeight: FontWeight.w600)),
          ]),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(2.5),
      decoration: BoxDecoration(color: _mode == 0 ? const Color(0x26FFFFFF) : const Color(0x59000000), borderRadius: BorderRadius.circular(19)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        seg(0, 'Song', Icons.music_note_rounded),
        seg(1, 'Video', Icons.smart_display_rounded),
        seg(2, 'Music Flow', Icons.graphic_eq_rounded),
      ]),
    );
  }

  /// Music Flow — reels లాగా పైకి swipe చేస్తే తర్వాతి పాట
  Widget _flowView(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    final bottom = MediaQuery.of(context).padding.bottom;
    return Scaffold(
      key: const ValueKey('flow'),
      backgroundColor: Colors.black,
      body: Stack(children: [
        PageView.builder(
          controller: _fc,
          scrollDirection: Axis.vertical,
          physics: const ReelPhysics(parent: ClampingScrollPhysics()),
          itemCount: _items.length,
          onPageChanged: (i) {
            if (!_auto && i != _idx) _play(i, fromSwipe: true);
          },
          itemBuilder: (_, i) => _reel(i, bottom),
        ),
        // పైన నీడ — కదలదు
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          height: top + 110,
          child: const IgnorePointer(child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x99000000), Color(0x00000000)])))),
        ),
        Positioned(top: top + 4, left: 0, right: 0, child: _topBar(() => _setMode(0))),
      ]),
    );
  }

  Widget _reel(int i, double bottom) {
    final s = _items[i].song;
    final isCur = i == _idx;
    final liked = Store.I.liked(_items[i].ref);
    final frac = (!isCur || _dur.inMilliseconds == 0) ? 0.0 : (_pos.inMilliseconds / _dur.inMilliseconds).clamp(0.0, 1.0);
    // Upload చేసిన thumbnail — అసలు ఆకారంలోనే, వెనుక అదే బొమ్మ మసకగా
    final img = s.reelImage; // admin లో పెట్టిన reels బొమ్మ (లేకపోతే thumbnail)
    // వెనుక మసక: home లో ఇప్పటికే load అయిన చిన్న thumbnail — తెరవగానే వెంటనే రంగు కనిపిస్తుంది
    final small = s.image ?? s.coverImage;
    final art = (small ?? img) != null ? pathImage((small ?? img)!, cacheWidth: 240, fade: false) : SongArt(s, emojiSize: 120, radius: 0, cover: true);
    final px = (MediaQuery.of(context).size.width * MediaQuery.of(context).devicePixelRatio).round();
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: isCur ? _toggle : null,
      child: Stack(fit: StackFit.expand, children: [
        ImageFiltered(imageFilter: ui.ImageFilter.blur(sigmaX: 28, sigmaY: 28), child: Opacity(opacity: .55, child: art)),
        // Video లాగే — పైన time వెనుక నుంచి కింది బటన్ల వెనుక వరకు నిండుగా
        img != null ? SizedBox.expand(child: pathImage(img, fit: BoxFit.cover, fade: false, cacheWidth: px, clearPlaceholder: true)) : art,
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              // అంచు దగ్గర నలుపు లేదు — scroll లో రెండు బొమ్మల మధ్య నల్ల పట్టీ కనిపించదు
              colors: [Color(0x00000000), Color(0x99000000), Color(0x00000000)],
              stops: [.55, .88, 1],
            ),
          ),
        ),
        Center(
          child: AnimatedOpacity(
            opacity: isCur && (_paused || _buf) ? 1 : 0,
            duration: const Duration(milliseconds: 250),
            child: Container(
              width: 68,
              height: 68,
              decoration: const BoxDecoration(color: Color(0x59000000), shape: BoxShape.circle),
              child: isCur && _buf
                  ? const Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                  : const Icon(Icons.play_arrow_rounded, size: 42, color: Colors.white),
            ),
          ),
        ),
        // కుడివైపు — చిన్న icons ఒకదాని కింద ఒకటి (Instagram లాగా)
        Positioned(
          right: 8,
          bottom: bottom + 112,
          child: Column(children: [
            ValueListenableBuilder<int>(
              valueListenable: Cloud.viewsTick,
              builder: (_, __, ___) => _side(Icons.visibility_outlined, _fmtViews(Cloud.views[_items[i].ref] ?? 0), Colors.white, () {}),
            ),
            _side(liked ? Icons.favorite_rounded : Icons.favorite_border_rounded, 'Like', liked ? const Color(0xFFFF4D6A) : Colors.white,
                () => setState(() => Store.I.toggleLike(_items[i].ref))),
            _side(Icons.share_outlined, 'Share', Colors.white, isCur ? _share : null),
            _side(Icons.download_rounded, 'Save', Colors.white, isCur ? _download : null),
            _side(_muted ? Icons.volume_off_rounded : Icons.volume_up_rounded, 'Sound', Colors.white, () {
              setState(() => _muted = !_muted);
              _ap.setVolume(_muted ? 0 : 1);
            }),
          ]),
        ),
        Positioned(
          left: 14,
          right: 14,
          bottom: bottom + 14,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            // Instagram లాగా: రంగుల round లో Chinnari logo, పక్కన తెలుగు title, కింద దగ్గరగా subtitle
            Padding(
              padding: const EdgeInsets.only(right: 58),
              // వెనకాల blur box (frosted glass)
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: BackdropFilter(
                  filter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(7, 7, 14, 7),
                    decoration: BoxDecoration(
                      color: const Color(0x2E000000),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: const Color(0x26FFFFFF)),
                    ),
              child: Row(children: [
                Container(
                  width: 50,
                  height: 50,
                  padding: const EdgeInsets.all(2.5),
                  decoration: const BoxDecoration(shape: BoxShape.circle, gradient: SweepGradient(colors: [Color(0xFFFEDA75), Color(0xFFFA7E1E), Color(0xFFD62976), Color(0xFF962FBF), Color(0xFF4F5BD5), Color(0xFFFEDA75)])),
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.black),
                    child: Container(
                      decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white),
                      alignment: Alignment.center,
                      child: Image.asset('assets/icons/logo_full.png', width: 32, errorBuilder: (_, __, ___) => const SizedBox.shrink()),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  // రెండు lines icon మధ్యలో, మధ్య చిన్న gap
                  child: SizedBox(
                    height: 50,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                    MarqueeText(s.title, key: ValueKey('r${s.id}'), style: const TextStyle(fontFamily: kRam, color: Colors.white, fontSize: 19, height: 1.2, shadows: [Shadow(color: Colors.black54, blurRadius: 8)])),
                    const SizedBox(height: 3),
                    Text(s.subtitle.isNotEmpty ? s.subtitle : '${clsName(_items[i].cls)}  ·  ${kSecShort[_items[i].sec]}',
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xCCFFFFFF), fontSize: 12, height: 1.15, shadows: [Shadow(color: Colors.black54, blurRadius: 6)])),
                  ]),
                  ),
                ),
              ]),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            SeekBar(
              value: frac,
              thick: 3,
              enabled: isCur && _dur > Duration.zero,
              onStart: () => setState(() => _dragging = true),
              onChanged: (v) => setState(() => _pos = Duration(milliseconds: (v * _dur.inMilliseconds).round())),
              onEnd: (v) async {
                final p = Duration(milliseconds: (v * _dur.inMilliseconds).round());
                setState(() {
                  _pos = p;
                  _dragging = false;
                });
                _pub();
                await _ap.seek(p);
              },
            ),
            Row(children: [
              Text(isCur ? _mmss(_pos) : '0:00', style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w500, shadows: [Shadow(color: Colors.black87, blurRadius: 6)])),
              const Spacer(),
              Text(isCur && _dur > Duration.zero ? _mmss(_dur) : '', style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w500, shadows: [Shadow(color: Colors.black87, blurRadius: 6)])),
            ]),
          ]),
        ),
      ]),
    );
  }

  bool _muted = false;

  String _fmtViews(int n) {
    if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(n >= 10000000 ? 0 : 1)}M';
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(n >= 10000 ? 0 : 1)}K';
    return '$n';
  }

  // Music Flow కుడివైపు చిన్న icon + పేరు
  Widget _side(IconData ic, String t, Color col, VoidCallback? f) => GestureDetector(
        onTap: f,
        behavior: HitTestBehavior.opaque,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 0, 4, 15),
          child: Column(children: [
            Icon(ic, size: 22, color: f == null ? col.withOpacity(.5) : col, shadows: const [Shadow(color: Colors.black54, blurRadius: 8)]),
            const SizedBox(height: 3),
            Text(t, style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w500, shadows: [Shadow(color: Colors.black54, blurRadius: 6)])),
          ]),
        ),
      );

  String _mmss(Duration d) => '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  Widget _songView(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    final top = MediaQuery.of(context).padding.top;
    final artW = (w * .85).roundToDouble(); // reference లాగా — రెండు వైపులా సమాన margin
    final s = _cur.song;
    final frac = _dur.inMilliseconds == 0 ? 0.0 : (_pos.inMilliseconds / _dur.inMilliseconds).clamp(0.0, 1.0);
    final liked = Store.I.liked(_cur.ref);
    // కింద phone navigation bar కూడా player కింది రంగే — నల్లగా కాదు
    final navCol = C.bg;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: kWhiteBars.copyWith(
        systemNavigationBarColor: navCol,
        systemNavigationBarDividerColor: navCol,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
      key: const ValueKey('song'),
      body: AnimatedContainer(
        duration: const Duration(milliseconds: 600),
        curve: Curves.easeOut,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            // బొమ్మ పై భాగపు రంగు పైన → కింది భాగపు రంగు మధ్యలో → కింద app రంగులో కలిసిపోతుంది (brown / నలుపు కాదు)
            colors: [
              Color.lerp(_shade(.34, maxSat: .72), C.bg, .15)!,
              Color.lerp(_shade(.28, maxSat: .7, second: true), C.bg, .35)!,
              Color.lerp(_shade(.24, maxSat: .65, second: true), C.bg, .7)!,
              C.bg,
            ],
            stops: const [0, .42, .74, 1],
          ),
        ),
        // వెనుక — పాట బొమ్మే, బాగా blur చేసి; కిందకి మెల్లగా నలుపు (brown కాదు)
        child: Stack(children: [
          ListView(
          padding: EdgeInsets.only(top: top + 4, bottom: 28),
          children: [
            // పై వరుస: వెనక్కి + Song | Video | Music Flow
            _topBar(() => Navigator.maybePop(context)),
            const SizedBox(height: 40),
            // Cover — పక్కకి swipe చేస్తే తర్వాతి / ముందు పాట
            SizedBox(
              height: artW,
              child: PageView.builder(
                controller: _pc,
                physics: const PageScrollPhysics(),
                itemCount: _items.length,
                onPageChanged: (i) {
                  if (!_auto && i != _idx) _play(i, fromSwipe: true);
                },
                itemBuilder: (_, i) => Padding(
                  padding: EdgeInsets.symmetric(horizontal: (w - artW) / 2),
                  child: LayoutBuilder(builder: (context, box) {
                    // చతురస్రం స్థలం; బొమ్మ దాని ఆకారంలోనే (కత్తిరించకుండా) సరిపోతుంది
                    final a = _aspOf(_items[i].song);
                    final side = box.maxWidth;
                    final bw = a >= 1 ? side : side * a;
                    final bh = a >= 1 ? side / a : side;
                    return Center(
                      child: SizedBox(
                        width: bw,
                        height: bh,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: const [BoxShadow(color: Color(0x99000000), blurRadius: 36, offset: Offset(0, 20), spreadRadius: -14)],
                          ),
                          child: SongArt(_items[i].song, emojiSize: 90, radius: 12, cover: true),
                        ),
                      ),
                    );
                  }),
                ),
              ),
            ),
            const SizedBox(height: 44),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: (w - artW) / 2),
              child: Column(children: [
                // ఎడమవైపు title, కుడివైపు icons
                Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      MarqueeText(s.title, key: ValueKey('t${s.id}'), style: const TextStyle(fontFamily: kRam, color: Colors.white, fontSize: 22, height: 1.25)),
                      const SizedBox(height: 2),
                      Text(s.subtitle.isNotEmpty ? s.subtitle : '${clsName(_cur.cls)}  •  ${kSecShort[_cur.sec]}',
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xCCFFFFFF), fontSize: 13.5)),
                    ]),
                  ),
                  const SizedBox(width: 10),
                  _icon(Icons.download_rounded, const Color(0xFF0A0F1E), _download),
                  _icon(Icons.share_rounded, const Color(0xFF0A0F1E), _share),
                  _icon(liked ? Icons.favorite_rounded : Icons.favorite_border_rounded, liked ? const Color(0xFFE53958) : const Color(0xFF0A0F1E),
                      () => setState(() => Store.I.toggleLike(_cur.ref))),
                ]),
                const SizedBox(height: 20),
                SeekBar(
                  value: frac,
                  thick: 7,
                  enabled: s.hasAudio && _dur > Duration.zero,
                  onStart: () => setState(() => _dragging = true),
                  onChanged: (v) => setState(() => _pos = Duration(milliseconds: (v * _dur.inMilliseconds).round())),
                  onEnd: (v) async {
                    final p = Duration(milliseconds: (v * _dur.inMilliseconds).round());
                    setState(() {
                      _pos = p;
                      _dragging = false;
                    });
                    _pub();
                    await _ap.seek(p);
                  },
                ),
                const SizedBox(height: 2),
                Row(children: [
                  Text(_t(_pos), style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
                  const Spacer(),
                  Text(_t(_dur), style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
                ]),
                const SizedBox(height: 16),
                // అన్ని players లాగా: ముందు పాట  ▶  తర్వాతి పాట
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  _skip(Icons.skip_previous_rounded, 'Previous', () => _step(-1)),
                  const SizedBox(width: 30),
                  Pressable(
                    onTap: _toggle,
                    child: Container(
                      width: 74,
                      height: 74,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 200),
                        child: Icon(_playing ? Icons.pause_rounded : Icons.play_arrow_rounded, key: ValueKey(_playing), size: 44, color: const Color(0xFF0A0F1E), semanticLabel: _playing ? 'Pause' : 'Play'),
                      ),
                    ),
                  ),
                  const SizedBox(width: 30),
                  _skip(Icons.skip_next_rounded, 'Next', () => _step(1)),
                ]),
              ]),
            ),
            if (!s.hasAudio)
              const Padding(
                padding: EdgeInsets.only(top: 12),
                child: Center(child: Text('Add the MP3 for this song in Admin', style: TextStyle(color: Color(0xB3FFFFFF), fontSize: 12))),
              ),
          ],
        ),
        ]),
      ),
    ),
    );
  }

  /// ముందు / తర్వాతి పాట — box లేకుండా icon మాత్రమే, నొక్కే చోటు పెద్దది
  Widget _skip(IconData ic, String name, VoidCallback onTap) => Pressable(
        onTap: onTap,
        child: SizedBox(width: 64, height: 64, child: Icon(ic, size: 46, color: Colors.white, semanticLabel: name)),
      );

  /// కుడివైపు చిన్న icons: like, share, download
  Widget _icon(IconData ic, Color c, VoidCallback onTap) {
    return Pressable(
      onTap: onTap,
      child: Container(
        width: 42,
        height: 42,
        margin: const EdgeInsets.only(left: 6),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
        child: Icon(ic, size: 21, color: c),
      ),
    );
  }

  /// server link అయితే phone cache నుంచి (ఒక్కసారే download), లేకపోతే అదే file
  static Future<File> _local(String p) async => Song.isUrl(p) ? await DefaultCacheManager().getSingleFile(p) : File(p);

  static String _ext(String p) {
    final path = Song.isUrl(p) ? Uri.decodeComponent(Uri.parse(p).path) : p;
    final i = path.lastIndexOf('.');
    return (i >= 0 && path.length - i <= 5) ? path.substring(i) : '.mp3';
  }

  Future<void> _share() async {
    final s = _cur.song;
    try {
      if (s.hasAudio) {
        final f = await _local(s.media!);
        await Share.shareXFiles([XFile(f.path)], text: '${s.title} — Chinnari');
      } else {
        await Share.share('${s.title} — Chinnari app');
      }
    } catch (_) {
      if (mounted) toast(context, 'Could not share. Check internet.');
    }
  }

  Future<void> _download() async {
    final s = _cur.song;
    if (!s.hasAudio) {
      toast(context, 'No MP3 for this song yet');
      return;
    }
    try {
      final dir = await getDownloadsDirectory() ?? await getExternalStorageDirectory() ?? await getApplicationDocumentsDirectory();
      if (Song.isUrl(s.media) && mounted) toast(context, 'Downloading…');
      final ext = _ext(s.media!);
      final name = s.title.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
      await (await _local(s.media!)).copy('${dir.path}/$name$ext');
      Store.I.addDownload(_cur.ref);
      if (mounted) toast(context, 'Downloaded ✓');
    } catch (_) {
      if (mounted) toast(context, 'Download failed');
    }
  }



}

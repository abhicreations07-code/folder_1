import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../audio.dart';
import '../data.dart';
import '../ui.dart';

/// Audio Player — చిన్నారి లాగానే: పెద్ద చతురస్ర cover, బొమ్మ రంగుల gradient, తెల్లని slider, పెద్ద controls
class PlayerPage extends StatefulWidget {
  final Section section;
  final int start;
  const PlayerPage({super.key, required this.section, required this.start});
  @override
  State<PlayerPage> createState() => _PlayerPageState();
}

class _PlayerPageState extends State<PlayerPage> {
  final _ap = Audio();
  late int _idx = widget.start;
  late final PageController _pc = PageController(initialPage: widget.start);
  bool _auto = false; // code తో page మారుస్తున్నప్పుడు
  bool _playing = false;
  Duration _pos = Duration.zero;
  Duration _dur = const Duration(seconds: 48);
  Timer? _sim; // ఫైల్ లేనప్పుడు demo progress
  final List<StreamSubscription> _subs = [];

  static final Map<String, List<Color>> _toneCache = {};
  Color _tone = const Color(0xFF2B3A6B);
  Color _tone2 = const Color(0xFF1F6B6B);

  List<Item> get _items => Store.I.itemsOf(widget.section);
  Item get _cur => _items[_idx];

  @override
  void initState() {
    super.initState();
    _subs.add(_ap.onPositionChanged.listen((p) => mounted ? setState(() => _pos = p) : null));
    _subs.add(_ap.onDurationChanged.listen((d) => mounted ? setState(() => _dur = d) : null));
    _subs.add(_ap.onPlayerComplete.listen((_) => _step(1)));
    WidgetsBinding.instance.addPostFrameCallback((_) => _play(_idx));
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    _sim?.cancel();
    _ap.dispose();
    _pc.dispose();
    super.dispose();
  }

  Future<void> _play(int i, {bool fromSwipe = false}) async {
    _sim?.cancel();
    await _ap.stop();
    if (!mounted) return;
    setState(() {
      _idx = i;
      _pos = Duration.zero;
      _dur = const Duration(seconds: 48);
      _playing = true;
    });
    if (!fromSwipe && _pc.hasClients && (_pc.page?.round() ?? i) != i) {
      _auto = true;
      _pc.animateToPage(i, duration: const Duration(milliseconds: 350), curve: Curves.easeOutCubic).whenComplete(() => _auto = false);
    }
    _loadTone(_cur);
    // పక్క పాటల బొమ్మలు ముందే — swipe చేయగానే వెంటనే కనిపిస్తాయి
    for (final j in [i - 1, i + 1, i + 2]) {
      if (j >= 0 && j < _items.length) warmThumb(context, _items[j].key);
    }
    Store.I.addView(_cur.key);
    final f = Store.I.media(_cur.key);
    if (f != null) {
      await _ap.playSrc(f);
    } else {
      _sim = Timer.periodic(const Duration(milliseconds: 250), (_) {
        if (!_playing || !mounted) return;
        setState(() => _pos += const Duration(milliseconds: 250));
        if (_pos >= _dur) _step(1);
      });
    }
  }

  void _step(int d) => _play((_idx + d + _items.length) % _items.length);

  Future<void> _toggle() async {
    final hasFile = Store.I.media(_cur.key) != null;
    if (_playing) {
      if (hasFile) await _ap.pause();
      setState(() => _playing = false);
    } else {
      if (hasFile) await _ap.resume();
      setState(() => _playing = true);
    }
  }

  Future<void> _seek(int sec) async {
    var p = _pos + Duration(seconds: sec);
    if (p < Duration.zero) p = Duration.zero;
    if (p > _dur) p = _dur - const Duration(milliseconds: 300);
    if (Store.I.media(_cur.key) != null) await _ap.seek(p);
    setState(() => _pos = p);
  }

  String _t(Duration d) => '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  // ───────── బొమ్మ రంగులు: పై సగం రంగు పైన, కింది సగం రంగు కింద ─────────
  static List<Color> _dominant(ByteData bd, int w, int h, {int y0 = 0, int? y1}) {
    const bins = 24;
    final sum = List.generate(bins, (_) => [0.0, 0.0, 0.0, 0.0]);
    for (var y = y0; y < (y1 ?? h); y++) {
      for (var x = 0; x < w; x++) {
        final i = (y * w + x) * 4;
        final c = Color.fromARGB(255, bd.getUint8(i), bd.getUint8(i + 1), bd.getUint8(i + 2));
        final hsl = HSLColor.fromColor(c);
        if (hsl.saturation < .18 || hsl.lightness < .08 || hsl.lightness > .93) continue;
        final wgt = .55 + .45 * hsl.saturation;
        final b = (hsl.hue / 360 * bins).floor() % bins;
        sum[b][0] += c.red * wgt;
        sum[b][1] += c.green * wgt;
        sum[b][2] += c.blue * wgt;
        sum[b][3] += wgt;
      }
    }
    double score(int b) => sum[b][3] + .5 * sum[(b + 1) % bins][3] + .5 * sum[(b + bins - 1) % bins][3];
    var best = 0;
    for (var b = 1; b < bins; b++) {
      if (score(b) > score(best)) best = b;
    }
    if (score(best) <= 0) return [];
    double r = 0, g = 0, bl = 0, wt = 0;
    for (final k in [best, (best + 1) % bins, (best + bins - 1) % bins]) {
      final f = k == best ? 1.0 : .5;
      r += sum[k][0] * f;
      g += sum[k][1] * f;
      bl += sum[k][2] * f;
      wt += sum[k][3] * f;
    }
    return [Color.fromARGB(255, (r / wt).round(), (g / wt).round(), (bl / wt).round())];
  }

  Future<void> _loadTone(Item it) async {
    final pal = kPal[it.color] ?? kPal['teal']!;
    var cs = <Color>[pal[0], pal[1]];
    final p = Store.I.thumb(it.key);
    if (p != null) {
      final hit = _toneCache[p];
      if (hit != null) {
        cs = hit;
      } else {
        try {
          final codec = await ui.instantiateImageCodec(await File(p).readAsBytes(), targetWidth: 40, targetHeight: 40);
          final fr = await codec.getNextFrame();
          final bd = await fr.image.toByteData(format: ui.ImageByteFormat.rawRgba);
          if (bd != null) {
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

  Future<void> _share() async {
    final f = Store.I.media(_cur.key);
    try {
      if (f != null) {
        await Share.shareXFiles([XFile(f)], text: '${_cur.title} — Bujji Badi');
      } else {
        await Share.share('${_cur.title} — Bujji Badi app');
      }
    } catch (_) {}
  }

  void _download() {
    final ok = Store.I.download(_cur.key);
    toast(context, ok ? 'Downloaded ✓' : 'MP3 ఫైల్ ఇంకా లేదు');
  }

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    final top = MediaQuery.of(context).padding.top;
    final artW = (w * .85).roundToDouble();
    final it = _cur;
    final frac = _dur.inMilliseconds == 0 ? 0.0 : (_pos.inMilliseconds / _dur.inMilliseconds).clamp(0.0, 1.0);
    final liked = Store.I.liked(it.key);
    final hasFile = Store.I.media(it.key) != null;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        systemNavigationBarColor: C.bg,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
        body: AnimatedContainer(
          duration: const Duration(milliseconds: 600),
          curve: Curves.easeOut,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              // బొమ్మ పై భాగపు రంగు పైన → కింది భాగపు రంగు మధ్యలో → కింద app రంగులో కలిసిపోతుంది
              colors: [
                Color.lerp(_shade(.34, maxSat: .72), C.bg, .15)!,
                Color.lerp(_shade(.28, maxSat: .7, second: true), C.bg, .35)!,
                Color.lerp(_shade(.24, maxSat: .65, second: true), C.bg, .7)!,
                C.bg,
              ],
              stops: const [0, .42, .74, 1],
            ),
          ),
          child: ListView(
            padding: EdgeInsets.only(top: top + 4, bottom: 28),
            children: [
              SizedBox(
                height: 48,
                child: Row(children: [
                  Padding(
                    padding: const EdgeInsets.only(left: 10),
                    child: Pressable(
                      onTap: () => Navigator.maybePop(context),
                      child: const SizedBox(width: 40, height: 40, child: Icon(Icons.arrow_back_rounded, size: 26, color: Colors.white)),
                    ),
                  ),
                  Expanded(
                    child: Center(
                      child: Text(widget.section.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600)),
                    ),
                  ),
                  const SizedBox(width: 50),
                ]),
              ),
              const SizedBox(height: 40),
              // Cover — పక్కకి swipe చేస్తే తర్వాతి / ముందు పాట
              SizedBox(
                height: artW,
                child: PageView.builder(
                  controller: _pc,
                  itemCount: _items.length,
                  onPageChanged: (i) {
                    if (!_auto && i != _idx) _play(i, fromSwipe: true);
                  },
                  itemBuilder: (_, i) => Padding(
                    padding: EdgeInsets.symmetric(horizontal: (w - artW) / 2),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: const [BoxShadow(color: Color(0x99000000), blurRadius: 36, offset: Offset(0, 20), spreadRadius: -14)],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: ThumbBox(
                          itemKey: _items[i].key,
                          color: _items[i].color,
                          emoji: _items[i].emoji,
                          glyph: _items[i].glyph,
                          emojiSize: 90,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 44),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: (w - artW) / 2),
                child: Column(children: [
                  Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(it.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w600, height: 1.25)),
                        const SizedBox(height: 2),
                        Text(widget.section.label.isNotEmpty ? '${widget.section.name}  •  ${widget.section.label}' : widget.section.name,
                            maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xCCFFFFFF), fontSize: 13.5)),
                      ]),
                    ),
                    const SizedBox(width: 10),
                    _icon(Icons.download_rounded, const Color(0xFF0A0F1E), _download),
                    _icon(Icons.share_rounded, const Color(0xFF0A0F1E), _share),
                    _icon(liked ? Icons.favorite_rounded : Icons.favorite_border_rounded, liked ? const Color(0xFFE53958) : const Color(0xFF0A0F1E),
                        () => setState(() => Store.I.toggleLike(it.key))),
                  ]),
                  const SizedBox(height: 20),
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      trackHeight: 7,
                      activeTrackColor: Colors.white,
                      inactiveTrackColor: const Color(0x66FFFFFF),
                      thumbColor: Colors.white,
                      overlayShape: SliderComponentShape.noOverlay,
                      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
                      trackShape: const RoundedRectSliderTrackShape(),
                    ),
                    child: Slider(
                      value: frac,
                      onChanged: (v) {
                        final p = Duration(milliseconds: (v * _dur.inMilliseconds).round());
                        if (hasFile) _ap.seek(p);
                        setState(() => _pos = p);
                      },
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(children: [
                    Text(_t(_pos), style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
                    const Spacer(),
                    Text(_t(_dur), style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
                  ]),
                  const SizedBox(height: 16),
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    _ctl(_seekIcon(-10), const Color(0x29FFFFFF), () => _seek(-10)),
                    const SizedBox(width: 14),
                    _ctl(
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 200),
                        child: Icon(_playing ? Icons.pause_rounded : Icons.play_arrow_rounded, key: ValueKey(_playing), size: 40, color: const Color(0xFF0A0F1E)),
                      ),
                      Colors.white,
                      _toggle,
                    ),
                    const SizedBox(width: 14),
                    _ctl(_seekIcon(10), const Color(0x29FFFFFF), () => _seek(10)),
                  ]),
                ]),
              ),
              if (!hasFile)
                const Padding(
                  padding: EdgeInsets.only(top: 12),
                  child: Center(child: Text('MP3 ఫైల్ Admin Panel లో జోడించండి', style: TextStyle(color: Color(0xB3FFFFFF), fontSize: 12))),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _ctl(Widget child, Color bg, VoidCallback onTap) {
    return Pressable(
      onTap: onTap,
      child: Container(
        width: 84,
        height: 76,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(22)),
        child: child,
      ),
    );
  }

  Widget _seekIcon(int sec) {
    return Stack(alignment: Alignment.center, children: [
      Icon(sec < 0 ? Icons.replay_rounded : Icons.rotate_right_rounded, size: 38, color: Colors.white),
      const Padding(
        padding: EdgeInsets.only(top: 3),
        child: Text('10', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800)),
      ),
    ]);
  }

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
}

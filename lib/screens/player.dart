import 'dart:async';

import 'dart:io';
import 'dart:ui' as ui;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../data.dart';
import '../main.dart';
import '../ui.dart';
import 'lists.dart';

/// Premium Audio Player
class PlayerPage extends StatefulWidget {
  final String title;
  final List<Pick> list;
  final int start;
  const PlayerPage({super.key, required this.title, required this.list, required this.start});
  @override
  State<PlayerPage> createState() => _PlayerPageState();
}

class _PlayerPageState extends State<PlayerPage> {
  final _ap = AudioPlayer();
  final _sug = ScrollController();
  late int _idx = widget.start.clamp(0, widget.list.length - 1).toInt();
  late final PageController _pc = PageController(initialPage: _idx);
  bool _auto = false; // button తో మారుస్తున్నప్పుడు swipe గా లెక్కించకూడదు
  bool _playing = false;
  bool _loop = false;
  Duration _pos = Duration.zero;
  Duration _dur = Duration.zero;
  final List<StreamSubscription> _subs = [];

  // బొమ్మ రంగు నుంచి background — ప్రతి పాటకి ఆటోమేటిక్‌గా
  static final Map<String, Color> _toneCache = {};
  Color _tone = const Color(0xFF2B3A6B);

  Future<void> _loadTone(Song s) async {
    final p = s.coverImage;
    Color c = (kPal[s.color] ?? kPal['teal']!)[0];
    if (p != null) {
      final hit = _toneCache[p];
      if (hit != null) {
        c = hit;
      } else {
        try {
          final bytes = await File(p).readAsBytes();
          final codec = await ui.instantiateImageCodec(bytes, targetWidth: 28, targetHeight: 28);
          final fr = await codec.getNextFrame();
          final bd = await fr.image.toByteData(format: ui.ImageByteFormat.rawRgba);
          if (bd != null) {
            double r = 0, g = 0, b = 0, wsum = 0;
            for (var i = 0; i + 3 < bd.lengthInBytes; i += 4) {
              final pr = bd.getUint8(i), pg = bd.getUint8(i + 1), pb = bd.getUint8(i + 2);
              final mx = [pr, pg, pb].reduce((a, b) => a > b ? a : b);
              final mn = [pr, pg, pb].reduce((a, b) => a < b ? a : b);
              final wgt = (mx - mn) / 255.0 + .04; // రంగు ఎక్కువ ఉన్న pixels కి ఎక్కువ బరువు
              r += pr * wgt;
              g += pg * wgt;
              b += pb * wgt;
              wsum += wgt;
            }
            if (wsum > 0) c = Color.fromARGB(255, (r / wsum).round(), (g / wsum).round(), (b / wsum).round());
          }
        } catch (_) {}
        _toneCache[p] = c;
      }
    }
    if (mounted) setState(() => _tone = c);
  }

  Color _shade(double light, {double maxSat = .78}) {
    final h = HSLColor.fromColor(_tone);
    return h.withLightness(light).withSaturation(h.saturation.clamp(.25, maxSat)).toColor();
  }

  List<Pick> get _items => widget.list;
  Pick get _cur => _items[_idx];

  @override
  void initState() {
    super.initState();
    _subs.add(_ap.onPositionChanged.listen((p) => mounted ? setState(() => _pos = p) : null));
    _subs.add(_ap.onDurationChanged.listen((d) => mounted ? setState(() => _dur = d) : null));
    _subs.add(_ap.onPlayerComplete.listen((_) => _loop ? _play(_idx) : _step(1)));
    WidgetsBinding.instance.addPostFrameCallback((_) => _play(_idx));
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    _ap.dispose();
    _sug.dispose();
    _pc.dispose();
    super.dispose();
  }

  Future<void> _play(int i, {bool fromSwipe = false}) async {
    if (!fromSwipe && _pc.hasClients && (_pc.page ?? _idx).round() != i) {
      _auto = true;
      _pc.animateToPage(i, duration: const Duration(milliseconds: 420), curve: Curves.easeOutCubic).whenComplete(() => _auto = false);
    }
    await _ap.stop();
    setState(() {
      _idx = i;
      _pos = Duration.zero;
      _dur = Duration.zero;
    });
    final s = _cur.song;
    _loadTone(s);
    if (s.hasAudio) {
      Store.I.played(_cur.ref);
      await _ap.play(DeviceFileSource(s.media!));
      setState(() => _playing = true);
    } else {
      setState(() => _playing = false);
    }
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
    } else {
      await _ap.resume();
    }
    setState(() => _playing = !_playing);
  }

  Future<void> _seek(int sec) async {
    if (!_cur.song.hasAudio || _dur == Duration.zero) return;
    var p = _pos + Duration(seconds: sec);
    if (p < Duration.zero) p = Duration.zero;
    if (p > _dur) p = _dur - const Duration(milliseconds: 300);
    await _ap.seek(p);
    setState(() => _pos = p);
  }

  String _t(Duration d) => '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    final top = MediaQuery.of(context).padding.top;
    final artW = w - 40;
    final s = _cur.song;
    final frac = _dur.inMilliseconds == 0 ? 0.0 : (_pos.inMilliseconds / _dur.inMilliseconds).clamp(0.0, 1.0);
    final sw = (w - 28 - 3 * 6) / 4;
    final liked = Store.I.liked(_cur.ref);
    return Scaffold(
      bottomNavigationBar: const BottomBar(),
      body: AnimatedContainer(
        duration: const Duration(milliseconds: 600),
        curve: Curves.easeOut,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [_shade(.34), _shade(.20), _shade(.07, maxSat: .55)],
            stops: const [0, .45, 1],
          ),
        ),
        child: ListView(
          padding: EdgeInsets.only(top: top + 4, bottom: 22),
          children: [
            // పై వరుస: వెనక్కి + పేరు
            SizedBox(
              height: 48,
              child: Row(children: [
                IconButton(icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 30, color: Colors.white), onPressed: () => Navigator.maybePop(context)),
                Expanded(
                  child: Text(widget.title,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white70, fontSize: 13.5, fontWeight: FontWeight.w600, letterSpacing: .3)),
                ),
                const SizedBox(width: 48),
              ]),
            ),
            const SizedBox(height: 18),
            // Cover — పక్కకి swipe చేస్తే తర్వాతి / ముందు పాట
            SizedBox(
              height: artW / kCoverAspect,
              child: PageView.builder(
                controller: _pc,
                physics: const PageScrollPhysics(),
                itemCount: _items.length,
                onPageChanged: (i) {
                  if (!_auto && i != _idx) _play(i, fromSwipe: true);
                },
                itemBuilder: (_, i) => Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: const [BoxShadow(color: Color(0x99000000), blurRadius: 36, offset: Offset(0, 20), spreadRadius: -14)],
                    ),
                    child: SongArt(_items[i].song, emojiSize: 90, radius: 12, cover: true),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 26),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(children: [
                // ఎడమవైపు title, కుడివైపు icons
                Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(s.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontFamily: kRam, color: Colors.white, fontSize: 22, height: 1.25)),
                      const SizedBox(height: 2),
                      Text(s.subtitle.isNotEmpty ? s.subtitle : 'Class ${_cur.cls}  •  ${kSecShort[_cur.sec]}',
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xCCFFFFFF), fontSize: 13.5)),
                    ]),
                  ),
                  const SizedBox(width: 10),
                  _icon(Icons.download_rounded, C.bg, _download),
                  _icon(Icons.share_rounded, C.bg, _share),
                  _icon(liked ? Icons.favorite_rounded : Icons.favorite_border_rounded, liked ? const Color(0xFFE53958) : C.bg,
                      () => setState(() => Store.I.toggleLike(_cur.ref))),
                ]),
                const SizedBox(height: 20),
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 7,
                    activeTrackColor: Colors.white,
                    inactiveTrackColor: const Color(0x40FFFFFF),
                    thumbColor: Colors.white,
                    overlayShape: SliderComponentShape.noOverlay,
                    thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
                    trackShape: const RoundedRectSliderTrackShape(),
                  ),
                  child: Slider(
                    value: frac,
                    onChanged: (v) {
                      if (!s.hasAudio || _dur == Duration.zero) return;
                      final p = Duration(milliseconds: (v * _dur.inMilliseconds).round());
                      _ap.seek(p);
                      setState(() => _pos = p);
                    },
                  ),
                ),
                const SizedBox(height: 10),
                Row(children: [
                  Text(_t(_pos), style: const TextStyle(color: Color(0xCCFFFFFF), fontSize: 12)),
                  const Spacer(),
                  Text(_t(_dur), style: const TextStyle(color: Color(0xCCFFFFFF), fontSize: 12)),
                ]),
                const SizedBox(height: 16),
                // -10  ▶  +10 — పెద్ద గుండ్రని చతురస్రాలు
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  _ctl(_seekIcon(-10), const Color(0x29FFFFFF), () => _seek(-10)),
                  const SizedBox(width: 14),
                  _ctl(
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      child: Icon(_playing ? Icons.pause_rounded : Icons.play_arrow_rounded, key: ValueKey(_playing), size: 40, color: C.bg),
                    ),
                    Colors.white,
                    _toggle,
                  ),
                  const SizedBox(width: 14),
                  _ctl(_seekIcon(10), const Color(0x29FFFFFF), () => _seek(10)),
                ]),
              ]),
            ),
            if (!s.hasAudio)
              const Padding(
                padding: EdgeInsets.only(top: 12),
                child: Center(child: Text('Add the MP3 for this song in Admin', style: TextStyle(color: Color(0xB3FFFFFF), fontSize: 12))),
              ),
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 24, 20, 10),
              child: Text('Suggestions', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600)),
            ),
            SizedBox(
              height: sw / kThumbAspect,
              child: ListView.separated(
                controller: _sug,
                scrollDirection: Axis.horizontal,
                physics: const ClampingScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                itemCount: _items.length,
                separatorBuilder: (_, __) => const SizedBox(width: 6),
                itemBuilder: (_, i) => SizedBox(width: sw, child: SongTile(_items[i].song, emojiSize: 30, active: i == _idx, onTap: () => _play(i))),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// పెద్ద control బటన్ (గుండ్రని చతురస్రం)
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

  Future<void> _share() async {
    final s = _cur.song;
    if (s.hasAudio) {
      await Share.shareXFiles([XFile(s.media!)], text: '${s.title} — Chinnari');
    } else {
      await Share.share('${s.title} — Chinnari app');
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
      final ext = s.media!.contains('.') ? s.media!.substring(s.media!.lastIndexOf('.')) : '.mp3';
      final name = s.title.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
      await File(s.media!).copy('${dir.path}/$name$ext');
      if (mounted) toast(context, 'Downloaded ✓');
    } catch (_) {
      if (mounted) toast(context, 'Download failed');
    }
  }



}

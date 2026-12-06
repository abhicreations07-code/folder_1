import 'dart:async';

import 'dart:io';
import 'dart:ui' show ImageFilter;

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
    final w = (MediaQuery.of(context).size.width - 28 - 3 * 8) / 3.6;
    final target = (_idx * (w + 8)).clamp(0.0, _sug.position.maxScrollExtent);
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
    final artW = w - 28;  // cover వెడల్పు
    final s = _cur.song;
    final pc = (kPal[s.color] ?? kPal['teal']!);
    final frac = _dur.inMilliseconds == 0 ? 0.0 : (_pos.inMilliseconds / _dur.inMilliseconds).clamp(0.0, 1.0);
    final sw = (w - 28 - 3 * 8) / 3.6;
    final liked = Store.I.liked(_cur.ref);
    return Scaffold(
      appBar: PageHead(widget.title),
      bottomNavigationBar: const BottomBar(),
      body: Stack(children: [
        // వెనుక: అదే బొమ్మ పెద్దగా, blur + fade
        Positioned(
          top: -40,
          left: -60,
          right: -60,
          height: (w - 28) / kCoverAspect + 260,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 500),
            child: KeyedSubtree(
              key: ValueKey('bg${_cur.ref}'),
              child: ShaderMask(
                shaderCallback: (r) => const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.white, Colors.white, Colors.transparent],
                  stops: [0, .45, 1],
                ).createShader(r),
                blendMode: BlendMode.dstIn,
                child: Opacity(
                  opacity: .55,
                  child: ImageFiltered(
                    imageFilter: ImageFilter.blur(sigmaX: 34, sigmaY: 34, tileMode: TileMode.decal),
                    child: s.coverImage != null
                        ? Image.file(File(s.coverImage!), fit: BoxFit.cover, width: double.infinity, height: double.infinity)
                        : DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(colors: pc))),
                  ),
                ),
              ),
            ),
          ),
        ),
        ListView(
          padding: const EdgeInsets.only(top: 8, bottom: 20),
          children: [
            // Cover — పక్కకి slide చేస్తే తర్వాతి / ముందు పాట
            SizedBox(
              height: artW / kCoverAspect,
              child: PageView.builder(
                controller: _pc,
                physics: const BouncingScrollPhysics(),
                itemCount: _items.length,
                onPageChanged: (i) {
                  if (!_auto && i != _idx) _play(i, fromSwipe: true);
                },
                itemBuilder: (_, i) => Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: const [BoxShadow(color: Colors.black87, blurRadius: 40, offset: Offset(0, 22), spreadRadius: -18)],
                    ),
                    child: SongArt(_items[i].song, emojiSize: 72, radius: 16, cover: true),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(children: [
                // ఎడమవైపు title, కుడివైపు చిన్న icons
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(s.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontFamily: kRam, color: C.text, fontSize: 21, height: 1.25)),
                      const SizedBox(height: 2),
                      Text(s.subtitle.isNotEmpty ? s.subtitle : 'Class ${_cur.cls}  •  ${kSecShort[_cur.sec]}',
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.sub, fontSize: 12.5)),
                    ]),
                  ),
                  const SizedBox(width: 8),
                  _icon(liked ? Icons.favorite_rounded : Icons.favorite_border_rounded, liked ? const Color(0xFFFF6B8A) : C.text,
                      () => setState(() => Store.I.toggleLike(_cur.ref))),
                  _icon(Icons.share_rounded, C.text, _share),
                  _icon(Icons.download_rounded, C.text, _download),
                ]),
                const SizedBox(height: 10),
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 4,
                    activeTrackColor: C.gold,
                    inactiveTrackColor: Colors.white24,
                    thumbColor: Colors.white,
                    overlayShape: SliderComponentShape.noOverlay,
                    thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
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
                const SizedBox(height: 8),
                Row(children: [
                  Text(_t(_pos), style: const TextStyle(color: C.sub, fontSize: 11)),
                  const Spacer(),
                  Text('${_idx + 1} / ${_items.length}', style: const TextStyle(color: C.sub, fontSize: 11)),
                  const Spacer(),
                  Text(_t(_dur), style: const TextStyle(color: C.sub, fontSize: 11)),
                ]),
                const SizedBox(height: 6),
                Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                  _small(_loop ? Icons.repeat_one_rounded : Icons.repeat_rounded, _loop ? C.gold : C.sub, () => setState(() => _loop = !_loop)),
                  _small(Icons.skip_previous_rounded, C.text, () => _step(-1), size: 34),
                  Pressable(
                    onTap: _toggle,
                    child: Container(
                      width: 64,
                      height: 64,
                      decoration: const BoxDecoration(
                          color: Colors.white, shape: BoxShape.circle, boxShadow: [BoxShadow(color: Colors.black54, blurRadius: 26, offset: Offset(0, 12), spreadRadius: -8)]),
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 220),
                        child: Icon(_playing ? Icons.pause_rounded : Icons.play_arrow_rounded, key: ValueKey(_playing), size: 36, color: C.bg),
                      ),
                    ),
                  ),
                  _small(Icons.skip_next_rounded, C.text, () => _step(1), size: 34),
                  _seekBtn(),
                ]),
              ]),
            ),
            if (!s.hasAudio)
              const Padding(
                padding: EdgeInsets.only(top: 12),
                child: Center(child: Text('Add the MP3 for this song in Admin', style: TextStyle(color: C.dim, fontSize: 12))),
              ),
            const RowHeader('Suggestions'),
            SizedBox(
              height: sw / kThumbAspect,
              child: ListView.separated(
                controller: _sug,
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                itemCount: _items.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) => SizedBox(width: sw, child: SongTile(_items[i].song, emojiSize: 34, active: i == _idx, onTap: () => _play(i))),
              ),
            ),
          ],
        ),
      ]),
    );
  }

  /// కుడివైపు చిన్న icons: like, share, download
  Widget _icon(IconData ic, Color c, VoidCallback onTap) {
    return Pressable(
      onTap: onTap,
      child: Container(
        width: 36,
        height: 36,
        margin: const EdgeInsets.only(left: 4),
        decoration: BoxDecoration(color: const Color(0x14FFFFFF), borderRadius: BorderRadius.circular(10)),
        child: Icon(ic, size: 19, color: c),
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

  Widget _small(IconData ic, Color c, VoidCallback onTap, {double size = 26}) {
    return Pressable(onTap: onTap, child: SizedBox(width: 46, height: 46, child: Icon(ic, size: size, color: c)));
  }

  Widget _seekBtn() {
    return Pressable(
      onTap: () => _seek(10),
      child: const SizedBox(
        width: 46,
        height: 46,
        child: Stack(alignment: Alignment.center, children: [
          Icon(Icons.rotate_right_rounded, size: 36, color: C.sub),
          Padding(padding: EdgeInsets.only(top: 2), child: Text('10', style: TextStyle(color: C.sub, fontSize: 9.5, fontWeight: FontWeight.w700))),
        ]),
      ),
    );
  }
}

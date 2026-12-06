import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';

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
    super.dispose();
  }

  Future<void> _play(int i) async {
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
      toast(context, 'ఈ పాటకు MP3 ఇంకా జోడించలేదు');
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
    final artW = w - 28;
    final s = _cur.song;
    final pc = (kPal[s.color] ?? kPal['teal']!);
    final frac = _dur.inMilliseconds == 0 ? 0.0 : (_pos.inMilliseconds / _dur.inMilliseconds).clamp(0.0, 1.0);
    final sw = (w - 28 - 3 * 8) / 3.6;
    final liked = Store.I.liked(_cur.ref);
    return Scaffold(
      appBar: PageHead(widget.title, actions: [
        IconButton(
          icon: AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
            child: Icon(liked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                key: ValueKey(liked), color: liked ? const Color(0xFFFF6B8A) : C.text, size: 25),
          ),
          onPressed: () => setState(() => Store.I.toggleLike(_cur.ref)),
        ),
        const SizedBox(width: 4),
      ]),
      bottomNavigationBar: const BottomBar(),
      body: Stack(children: [
        Positioned(
          top: -60,
          left: -40,
          right: -40,
          height: 440,
          child: DecoratedBox(
            decoration: BoxDecoration(gradient: RadialGradient(colors: [pc[0].withOpacity(.32), pc[1].withOpacity(.12), Colors.transparent], stops: const [0, .45, 1])),
          ),
        ),
        ListView(
          padding: const EdgeInsets.only(top: 8, bottom: 20),
          children: [
            GestureDetector(
              onHorizontalDragEnd: (d) {
                final v = d.primaryVelocity ?? 0;
                if (v < -200) _step(1);
                if (v > 200) _step(-1);
              },
              child: Center(
              child: SizedBox(
                width: artW,
                child: AspectRatio(
                  aspectRatio: kCoverAspect, // 5 × 3.3 cover
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: const [BoxShadow(color: Colors.black87, blurRadius: 40, offset: Offset(0, 22), spreadRadius: -18)],
                    ),
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 420),
                      switchInCurve: Curves.easeOutCubic,
                      child: SongArt(s, key: ValueKey(_cur.ref), emojiSize: 72, radius: 24, cover: true),
                    ),
                  ),
                ),
              ),
            ),
            ),
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22),
              child: Column(children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(color: const Color(0x26E8A33D), borderRadius: BorderRadius.circular(99)),
                  child: Text('Class ${_cur.cls}  •  ${kSecShort[_cur.sec]}',
                      style: const TextStyle(color: C.gold, fontSize: 11.5, fontWeight: FontWeight.w600, letterSpacing: .3)),
                ),
                const SizedBox(height: 6),
                Text(s.title,
                    maxLines: 2,
                    textAlign: TextAlign.center,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontFamily: kRam, color: C.text, fontSize: 25, height: 1.25)),
                if (s.subtitle.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(s.subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.sub, fontSize: 13)),
                  ),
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
                child: Center(child: Text('ఈ పాటకు MP3 Admin లో జోడించండి', style: TextStyle(color: C.dim, fontSize: 12))),
              ),
            const RowHeader('మీకు నచ్చే పాటలు'),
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

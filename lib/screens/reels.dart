import 'dart:io';

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:video_player/video_player.dart';

import '../data.dart';
import '../main.dart';
import '../ui.dart';
import 'premium.dart';

/// కింద Reels tab
class ReelsTab extends StatefulWidget {
  const ReelsTab({super.key});
  @override
  State<ReelsTab> createState() => ReelsTabState();
}

class ReelsTabState extends State<ReelsTab> {
  bool _active = false;
  void setActive(bool v) => setState(() => _active = v);

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    return Stack(children: [
      ReelsFeed(items: Catalog.reelsFeed, start: 0, active: _active),
      Positioned(left: 0, right: 0, top: 0, height: top, child: const ColoredBox(color: Colors.black)),
      Positioned(
        top: top + 10,
        left: 14,
        child: const Text('Reels', style: TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w700, shadows: [Shadow(color: Colors.black54, blurRadius: 8)])),
      ),
    ]);
  }
}

/// బాక్సు నొక్కినప్పుడు వచ్చే Reels పేజీ
class ReelsViewer extends StatelessWidget {
  final String title;
  final List<Item> items;
  final int start;
  const ReelsViewer({super.key, required this.title, required this.items, required this.start});

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    return Scaffold(
      backgroundColor: Colors.black,
      // Reels tab లాగానే కింద navigation bar
      bottomNavigationBar: const BottomBar(),
      body: Stack(children: [
        ReelsFeed(items: items, start: start, active: true),
        Positioned(left: 0, right: 0, top: 0, height: top, child: const ColoredBox(color: Colors.black)),
        Positioned(
          top: top + 4,
          left: 4,
          right: 14,
          child: Row(children: [
            IconButton(icon: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 23), onPressed: () => Navigator.maybePop(context)),
            Expanded(
              child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w600, shadows: [Shadow(color: Colors.black54, blurRadius: 8)])),
            ),
          ]),
        ),
      ]),
    );
  }
}

class ReelsFeed extends StatefulWidget {
  final List<Item> items;
  final int start;
  final bool active;
  const ReelsFeed({super.key, required this.items, required this.start, required this.active});
  @override
  State<ReelsFeed> createState() => _ReelsFeedState();
}

class _ReelsFeedState extends State<ReelsFeed> {
  late final PageController _pc = PageController(initialPage: widget.start);
  late int _cur = widget.start;
  bool _muted = false;

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // YouTube Shorts / Instagram లాగా: పక్క video ముందే సిద్ధం (allowImplicitScrolling), swipe మెత్తగా
    return PageView.builder(
      controller: _pc,
      scrollDirection: Axis.vertical,
      allowImplicitScrolling: true,
      physics: const PageScrollPhysics(parent: ClampingScrollPhysics()),
      itemCount: widget.items.length,
      onPageChanged: (i) {
        setState(() => _cur = i);
        for (final j in [i + 1, i + 2, i - 1]) {
          if (j >= 0 && j < widget.items.length) warmThumb(context, widget.items[j].key);
        }
      },
      itemBuilder: (_, i) => ReelPage(
        item: widget.items[i],
        playing: widget.active && i == _cur,
        muted: _muted,
        onMute: () => setState(() => _muted = !_muted),
      ),
    );
  }
}

class ReelPage extends StatefulWidget {
  final Item item;
  final bool playing;
  final bool muted;
  final VoidCallback onMute;
  const ReelPage({super.key, required this.item, required this.playing, required this.muted, required this.onMute});
  @override
  State<ReelPage> createState() => _ReelPageState();
}

class _ReelPageState extends State<ReelPage> {
  VideoPlayerController? _vc;
  bool _counted = false;

  bool get _locked => widget.item.lock && !Store.I.premium;

  @override
  void initState() {
    super.initState();
    final f = Store.I.media(widget.item.key);
    if (f != null && !_locked) {
      _vc = VideoPlayerController.file(File(f))
        ..setLooping(true)
        ..initialize().then((_) {
          if (!mounted) return;
          _sync();
          setState(() {});
        });
      _vc!.addListener(() {
        if (mounted) setState(() {});
      });
    }
    _sync();
  }

  @override
  void didUpdateWidget(covariant ReelPage old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    if (widget.playing && !_counted) {
      _counted = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => Store.I.addView(widget.item.key));
    }
    final v = _vc;
    if (v == null || !v.value.isInitialized) return;
    v.setVolume(widget.muted ? 0 : 1);
    if (widget.playing && !v.value.isPlaying) v.play();
    if (!widget.playing && v.value.isPlaying) v.pause();
  }

  @override
  void dispose() {
    _vc?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final it = widget.item;
    final v = _vc;
    final liked = Store.I.liked(it.key);
    final bottomPad = 46.0; // కింద time line కి చోటు
    return GestureDetector(
      onTap: () {
        if (v == null || !v.value.isInitialized) return;
        v.value.isPlaying ? v.pause() : v.play();
      },
      child: Stack(fit: StackFit.expand, children: [
        // ముందు బొమ్మ; video నడవడం మొదలయ్యాకే దాని మీదకి — నల్లగా కనిపించదు
        ThumbBox(itemKey: it.key, color: it.color, emoji: it.emoji, glyph: it.glyph, emojiSize: 130, radius: 0),
        if (v != null && v.value.isInitialized && (v.value.isPlaying || v.value.position > Duration.zero))
          ColoredBox(
            color: Colors.black,
            // నిలువు video (reels) పూర్తి screen; అడ్డం video పూర్తిగా కనిపించేలా (కత్తిరించకుండా) — YouTube లాగా
            child: v.value.aspectRatio < .8
                ? FittedBox(fit: BoxFit.cover, clipBehavior: Clip.hardEdge, child: SizedBox(width: v.value.size.width, height: v.value.size.height, child: VideoPlayer(v)))
                : Center(child: AspectRatio(aspectRatio: v.value.aspectRatio, child: VideoPlayer(v))),
          ),
        if (_locked) Container(color: Colors.black.withOpacity(.45)),
        // చిన్నారి లాగా — పైన, కింద మెత్తని నీడ
        const IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x8C000000), Color(0x00000000), Color(0x00000000), Color(0xA6000000), Color(0xF0000000)],
                stops: [0, .16, .52, .80, 1],
              ),
            ),
          ),
        ),
        if (v == null && !_locked)
          Align(
            alignment: const Alignment(0, .45),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(color: Colors.black.withOpacity(.45), borderRadius: BorderRadius.circular(8)),
              child: const Text('వీడియో త్వరలో వస్తుంది', style: TextStyle(color: Colors.white, fontSize: 12)),
            ),
          ),
        if (_locked)
          Center(
            child: Pressable(
              onTap: () => Navigator.push(context, slideRoute(const PremiumPage())),
              child: Container(
                height: 48,
                padding: const EdgeInsets.symmetric(horizontal: 24),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  gradient: const LinearGradient(colors: [C.deepBlue, C.deepBlue2]),
                  boxShadow: const [BoxShadow(color: Color(0xD92B55C4), blurRadius: 28, offset: Offset(0, 12), spreadRadius: -10)],
                ),
                child: const Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.lock_outline_rounded, color: Colors.white, size: 16),
                  SizedBox(width: 8),
                  Text('Get Premium', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600)),
                ]),
              ),
            ),
          ),
        // కుడివైపు గుర్తులు
        Positioned(
          right: 10,
          bottom: bottomPad + 6,
          child: Column(children: [
            _side(Icons.remove_red_eye_outlined, '${Store.I.viewsOf(it.key)} views', null),
            _side(liked ? Icons.favorite_rounded : Icons.favorite_border_rounded, 'Like', () => setState(() => Store.I.toggleLike(it.key)),
                color: liked ? const Color(0xFFFF4D6D) : Colors.white),
            _side(Icons.reply_rounded, 'Share', () => Share.share('${it.title} — బుజ్జి బడి యాప్‌లో చూడండి'), flip: true),
            DownloadButton(key: ValueKey('dl${it.key}'), itemKey: it.key),
            _side(widget.muted ? Icons.volume_off_rounded : Icons.volume_up_rounded, 'Sound', widget.onMute),
          ]),
        ),
        // ఎడమవైపు పేరు
        Positioned(
          left: 14,
          right: 80,
          bottom: bottomPad + 8,
          child: Row(children: [
            Container(
              width: 42,
              height: 42,
              padding: const EdgeInsets.all(2),
              decoration: const BoxDecoration(shape: BoxShape.circle, gradient: SweepGradient(colors: [Color(0xFFF5B54A), Color(0xFFE4677A), Color(0xFF7C6BF0), Color(0xFF2EC4B6), Color(0xFFF5B54A)])),
              child: Container(
                decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF141B33)),
                alignment: Alignment.center,
                child: Text(it.glyph, style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700)),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(it.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w600, shadows: [Shadow(color: Colors.black54, blurRadius: 6)])),
                const SizedBox(height: 1),
                Text(it.sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xCCFFFFFF), fontSize: 12.5, fontWeight: FontWeight.w400)),
              ]),
            ),
          ]),
        ),
        // Time line — చిన్నారి లాగా స్పష్టంగా: గీత + చుక్క + సమయం
        if (v != null && v.value.isInitialized)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 6), child: _Timeline(v)),
          ),
        if (v != null && v.value.isInitialized && !v.value.isPlaying)
          Center(
            child: Container(
              width: 68,
              height: 68,
              decoration: const BoxDecoration(color: Color(0x59000000), shape: BoxShape.circle),
              child: const Icon(Icons.play_arrow_rounded, size: 42, color: Colors.white),
            ),
          ),
      ]),
    );
  }

  Widget _side(IconData ic, String label, VoidCallback? onTap, {Color color = Colors.white, bool flip = false}) {
    return GestureDetector(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.only(top: 16),
        child: Column(children: [
          // చిన్నారి లాగా — గుండ్రం లేకుండా చిన్న icon మాత్రమే
          Transform.flip(flipX: flip, child: Icon(ic, size: 25, color: color, shadows: const [Shadow(color: Colors.black54, blurRadius: 8)])),
          const SizedBox(height: 3),
          Text(label, style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w400, shadows: [Shadow(color: Colors.black54, blurRadius: 6)])),
        ]),
      ),
    );
  }
}

/// చిన్నారి Music Flow లాగా time line — పూర్తి గీత, తెల్లని భాగం, చుక్క, రెండు వైపులా సమయం; తాకి జరపొచ్చు
class _Timeline extends StatelessWidget {
  final VideoPlayerController v;
  const _Timeline(this.v);
  static String _t(Duration d) => '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<VideoPlayerValue>(
      valueListenable: v,
      builder: (_, val, __) {
        final total = val.duration.inMilliseconds;
        final frac = total == 0 ? 0.0 : (val.position.inMilliseconds / total).clamp(0.0, 1.0);
        return Column(mainAxisSize: MainAxisSize.min, children: [
          LayoutBuilder(builder: (_, c) {
            final w = c.maxWidth;
            void seekAt(double x) => v.seekTo(Duration(milliseconds: (total * (x / w).clamp(0.0, 1.0)).round()));
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) => seekAt(d.localPosition.dx),
              onHorizontalDragUpdate: (d) => seekAt(d.localPosition.dx),
              child: SizedBox(
                height: 18,
                child: Stack(clipBehavior: Clip.none, alignment: Alignment.centerLeft, children: [
                  Container(height: 4, decoration: BoxDecoration(color: const Color(0x59FFFFFF), borderRadius: BorderRadius.circular(3))),
                  Container(width: w * frac, height: 4, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(3))),
                  Positioned(
                    left: (w * frac - 6).clamp(0.0, w - 12),
                    child: Container(width: 12, height: 12, decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle, boxShadow: [BoxShadow(color: Colors.black38, blurRadius: 4)])),
                  ),
                ]),
              ),
            );
          }),
          Row(children: [
            Text(_t(val.position), style: const TextStyle(color: Color(0xD9FFFFFF), fontSize: 11.5, fontWeight: FontWeight.w500)),
            const Spacer(),
            Text(_t(val.duration), style: const TextStyle(color: Color(0xD9FFFFFF), fontSize: 11.5, fontWeight: FontWeight.w500)),
          ]),
        ]);
      },
    );
  }
}

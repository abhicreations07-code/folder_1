import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:share_plus/share_plus.dart';
import 'package:pdfx/pdfx.dart';
import 'package:video_player/video_player.dart';

import '../data.dart';
import '../ui.dart';
import 'lists.dart';

// ═════════════════════ మొదటి page: Audio + Class 1–5 ═════════════════════

class HubPage extends StatefulWidget {
  const HubPage({super.key});
  @override
  State<HubPage> createState() => _HubPageState();
}

class _HubPageState extends State<HubPage> {
  late final PageController _pc = PageController(viewportFraction: .64);
  double _page = 0;

  static const _imgs = ['assets/banners/b1.jpg', 'assets/banners/b2.jpg', 'assets/banners/b3.jpg', 'assets/banners/b4.jpg'];

  @override
  void initState() {
    super.initState();
    _pc.addListener(() => setState(() => _page = _pc.page ?? 0));
  }

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  void _open(int i) {
    if (i == 0) {
      Navigator.pop(context); // Audio = చిన్నారి పాటల app
      return;
    }
    Navigator.push(context, slideRoute(ClassPage(cls: i)));
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final boxW = size.width * .60;
    final boxH = boxW * 10 / 7;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) SystemNavigator.pop(); // ఇక్కడ back నొక్కితే app మూసివేయి
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: const SystemUiOverlayStyle(statusBarColor: Colors.transparent, statusBarIconBrightness: Brightness.light, systemNavigationBarColor: Color(0xFF070B18)),
        child: Scaffold(
          backgroundColor: const Color(0xFF070B18),
          body: Container(
            decoration: const BoxDecoration(
              gradient: RadialGradient(center: Alignment(0, -.72), radius: 1.05, colors: [Color(0xFF22397A), Color(0xFF0D1532), Color(0xFF070B18)], stops: [0, .5, 1]),
            ),
            child: SafeArea(
              child: Column(children: [
                const Spacer(flex: 3),
                // పైన logo, కింద మసకగా English పేరు
                Stack(alignment: Alignment.center, children: [
                  Container(width: 210, height: 80, decoration: const BoxDecoration(shape: BoxShape.circle, boxShadow: [BoxShadow(color: Color(0x404C7BEA), blurRadius: 60, spreadRadius: 10)])),
                  Image.asset('assets/icons/logo_full.png', height: 76, errorBuilder: (_, __, ___) => const Text('చిన్నారి', style: TextStyle(fontSize: 34, color: Colors.white))),
                ]),
                const SizedBox(height: 4),
                const Text('CHINNARI', style: TextStyle(color: Color(0xFF5E6880), fontSize: 10.5, letterSpacing: 6, fontWeight: FontWeight.w500)),
                const SizedBox(height: 14),
                Container(width: 120, height: 1, decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0x00F7D58A), Color(0x88F7D58A), Color(0x00F7D58A)]))),
                const Spacer(flex: 2),
                SizedBox(
                  height: boxH + 30,
                  child: PageView.builder(
                    controller: _pc,
                    padEnds: false,
                    itemCount: 6,
                    itemBuilder: (_, i) {
                      final d = (i - _page).abs().clamp(0.0, 1.0);
                      return Padding(
                        padding: EdgeInsets.only(left: i == 0 ? 22 : 7, right: 7, top: 6, bottom: 24),
                        child: GestureDetector(
                          onTap: () => _open(i),
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(kRadius * 2),
                              border: Border.all(color: const Color(0x33FFFFFF)),
                              boxShadow: [
                                const BoxShadow(color: Color(0xAA000000), blurRadius: 30, offset: Offset(0, 18)),
                                if (d < .5) const BoxShadow(color: Color(0x334C7BEA), blurRadius: 36),
                              ],
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(kRadius * 2),
                              child: Stack(fit: StackFit.expand, children: [
                                Image.asset(_imgs[i % _imgs.length], fit: BoxFit.cover),
                                const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x00000000), Color(0x00000000), Color(0xBB000000)], stops: [0, .6, 1]))),
                                Positioned(
                                  left: 14,
                                  bottom: 14,
                                  child: Row(children: [
                                    Icon(i == 0 ? Icons.headphones_rounded : Icons.school_rounded, color: Colors.white, size: 16),
                                    const SizedBox(width: 6),
                                    Text(i == 0 ? 'Audio' : 'Class $i', style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600, shadows: [Shadow(color: Colors.black54, blurRadius: 8)])),
                                  ]),
                                ),
                                // పక్క boxes మసకగా
                                IgnorePointer(child: ColoredBox(color: Color.fromRGBO(0, 0, 0, .45 * d))),
                              ]),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  for (var i = 0; i < 6; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      width: _page.round() == i ? 20 : 6,
                      height: 6,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(3),
                        gradient: _page.round() == i ? const LinearGradient(colors: [Color(0xFFF7D58A), Color(0xFFD98E1F)]) : null,
                        color: _page.round() == i ? null : const Color(0x2EFFFFFF),
                      ),
                    ),
                ]),
                const SizedBox(height: 22),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), border: Border.all(color: const Color(0x14FFFFFF)), color: const Color(0x08FFFFFF)),
                  child: const Text('←  Swipe to explore  →', style: TextStyle(color: Color(0xFF9AA3B2), fontSize: 11.5)),
                ),
                const Spacer(flex: 3),
                const Text('Made with ♥ for little learners', style: TextStyle(color: Color(0xFF4E5872), fontSize: 11)),
                const SizedBox(height: 14),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

// ═════════════════════ తరగతి page ═════════════════════

class ClassPage extends StatelessWidget {
  final int cls;
  const ClassPage({super.key, required this.cls});

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    final boxW = (w - 28 - 10) / 3; // చిన్నారి లాగా: పక్కల 14, మధ్య 5
    final scrollW = (w - 14 - 15) / 3.1;
    Widget row(String grp, List<Subj> subs) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(children: [
            for (var i = 0; i < subs.length; i++) ...[
              if (i > 0) const SizedBox(width: 5),
              SizedBox(
                width: boxW,
                child: _SubjBox(
                  s: subs[i],
                  count: Store.I.lessonsOf(cls, grp, subs[i].id).where((l) => l.ready).length,
                  onTap: () => Navigator.push(context, slideRoute(LessonsPage(cls: cls, grp: grp, subj: subs[i]))),
                ),
              ),
            ],
          ]),
        );
    // పాటలు · Rhymes · కథలు · Stories — ఒకే వరుస
    final fun = <(Subj, VoidCallback)>[
      (const Subj('te', 'పాటలు', '🎤', 'teal'), () => Navigator.push(context, slideRoute(SongListPage(cls: cls, sec: 'te')))),
      (const Subj('en', 'Rhymes', '🎸', 'blue'), () => Navigator.push(context, slideRoute(SongListPage(cls: cls, sec: 'en')))),
      (kStorySubjects[0], () => Navigator.push(context, slideRoute(LessonsPage(cls: cls, grp: 'st', subj: kStorySubjects[0])))),
      (kStorySubjects[1], () => Navigator.push(context, slideRoute(LessonsPage(cls: cls, grp: 'st', subj: kStorySubjects[1])))),
    ];
    return Scaffold(
      appBar: PageHead('Class $cls'),
      body: ListenableBuilder(
        listenable: Store.I,
        builder: (context, _) => ListView(padding: const EdgeInsets.only(bottom: 30), children: [
          RowHeader('పాటలు & కథలు', top: 10),
          SizedBox(
            height: scrollW * 10 / 7,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              itemCount: fun.length,
              separatorBuilder: (_, __) => const SizedBox(width: 5),
              itemBuilder: (_, i) => SizedBox(width: scrollW, child: _SubjBox(s: fun[i].$1, count: 0, onTap: fun[i].$2)),
            ),
          ),
          RowHeader(cls == 1 ? 'Class 1 Subjects' : 'Subjects'),
          row('sub', kSubjects),
          if (cls <= 2) ...[const RowHeader('Picture Dictionary'), row('pd', kDictSubjects)],
          if (cls == 1) ...[const RowHeader('Readiness'), row('rd', kSubjects)], // చివర
        ]),
      ),
    );
  }
}

class _SubjBox extends StatelessWidget {
  final Subj s;
  final int count;
  final VoidCallback onTap;
  const _SubjBox({required this.s, required this.count, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final g = kPal[s.color] ?? kPal['teal']!;
    return GestureDetector(
      onTap: onTap,
      child: AspectRatio(
        aspectRatio: 7 / 10,
        child: Container(
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(kRadius), gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: g)),
          child: Stack(children: [
            Center(child: Padding(padding: const EdgeInsets.only(bottom: 20), child: Text(s.emoji, style: const TextStyle(fontSize: 40)))),
            Positioned(left: 0, right: 0, bottom: 12, child: Text(s.name, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 14.5, fontWeight: FontWeight.w600))),
            if (count > 0)
              Positioned(
                top: 6,
                right: 6,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(color: const Color(0x55000000), borderRadius: BorderRadius.circular(8)),
                  child: Text('$count', style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w700)),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}

// ═════════════════════ ఒక subject లోని పాఠాలు — line కి 3 ═════════════════════

class LessonsPage extends StatelessWidget {
  final int cls;
  final String grp;
  final Subj subj;
  const LessonsPage({super.key, required this.cls, required this.grp, required this.subj});

  @override
  Widget build(BuildContext context) {
    final title = grp == 'rd' ? 'Readiness · ${subj.name}' : (grp == 'pd' ? 'Picture Dictionary · ${subj.name}' : subj.name);
    return Scaffold(
      appBar: PageHead(title),
      body: ListenableBuilder(
        listenable: Store.I,
        builder: (context, _) {
          final items = Store.I.lessonsOf(cls, grp, subj.id).where((l) => l.ready).toList();
          if (items.isEmpty) {
            return Center(child: Text('త్వరలో వస్తాయి', style: TextStyle(color: C.sub, fontSize: 15)));
          }
          return GridView.builder(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 30),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, mainAxisSpacing: 5, crossAxisSpacing: 5, childAspectRatio: 7 / 10),
            itemCount: items.length,
            itemBuilder: (_, i) => _LessonTile(l: items[i], color: subj.color, onTap: () => openLesson(context, items, i)),
          );
        },
      ),
    );
  }
}

class _LessonTile extends StatelessWidget {
  final Lesson l;
  final String color;
  final VoidCallback onTap;
  const _LessonTile({required this.l, required this.color, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final g = kPal[color] ?? kPal['teal']!;
    final hasImg = Song.isUrl(l.thumb);
    return GestureDetector(
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(kRadius),
        child: hasImg
            // upload చేసిన బొమ్మ మీద ఏమీ రాదు
            ? pathImage(l.thumb!, cacheWidth: 400)
            : Container(
                decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: g)),
                padding: const EdgeInsets.all(8),
                alignment: Alignment.center,
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(l.hasPdf ? Icons.menu_book_rounded : Icons.play_circle_fill_rounded, color: Colors.white, size: 34),
                  const SizedBox(height: 10),
                  Text(l.title, maxLines: 3, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w500)),
                ]),
              ),
      ),
    );
  }
}

/// పాఠం నొక్కితే: PDF ఉంటే PDF slides, లేకపోతే video reels
void openLesson(BuildContext context, List<Lesson> items, int i) {
  final l = items[i];
  if (l.hasPdf) {
    Navigator.push(context, slideRoute(PdfLessonView(title: l.title, url: l.pdf!)));
    return;
  }
  final vids = items.where((x) => x.hasVideo).toList();
  final at = vids.indexWhere((x) => x.id == l.id);
  if (at >= 0) Navigator.push(context, slideRoute(VideoReels(items: vids, start: at)));
}

// ═════════════════════ PDF — video లాగా screen మొత్తం, పక్కకి slide ═════════════════════

class PdfLessonView extends StatefulWidget {
  final String title;
  final String url;
  const PdfLessonView({super.key, required this.title, required this.url});
  @override
  State<PdfLessonView> createState() => _PdfLessonViewState();
}

class _PdfLessonViewState extends State<PdfLessonView> {
  PdfDocument? _doc;
  int _n = 0;
  String? _err;
  final Map<int, Future<PdfPageImage?>> _cache = {};

  @override
  void initState() {
    super.initState();
    _open();
  }

  Future<void> _open() async {
    try {
      final f = Song.isUrl(widget.url) ? await DefaultCacheManager().getSingleFile(widget.url) : File(widget.url);
      final d = await PdfDocument.openFile(f.path);
      if (!mounted) return;
      setState(() {
        _doc = d;
        _n = d.pagesCount;
      });
    } catch (_) {
      if (mounted) setState(() => _err = 'PDF తెరవడం కుదరలేదు');
    }
  }

  Future<PdfPageImage?> _page(int i) => _cache[i] ??= () async {
        final p = await _doc!.getPage(i + 1);
        final w = MediaQuery.of(context).size.width * MediaQuery.of(context).devicePixelRatio;
        final scale = (w / p.width).clamp(1.0, 4.0);
        final img = await p.render(width: p.width * scale, height: p.height * scale, format: PdfPageImageFormat.jpeg, backgroundColor: '#FFFFFF', quality: 92);
        await p.close();
        return img;
      }();

  @override
  void dispose() {
    _doc?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(statusBarColor: Colors.transparent, statusBarIconBrightness: Brightness.light, systemNavigationBarColor: Colors.black),
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(children: [
          if (_err != null)
            Center(child: Text(_err!, style: const TextStyle(color: Colors.white70)))
          else if (_doc == null)
            const Center(child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5))
          else
            PageView.builder(
              allowImplicitScrolling: true,
              itemCount: _n,
              onPageChanged: (i) {
                if (i + 1 < _n) _page(i + 1); // తర్వాతి page ముందే
              },
              itemBuilder: (_, i) => Padding(
                padding: EdgeInsets.only(top: top),
                child: FutureBuilder<PdfPageImage?>(
                  future: _page(i),
                  builder: (_, snap) {
                    final img = snap.data;
                    if (img == null) return const Center(child: CircularProgressIndicator(color: Colors.white54, strokeWidth: 2));
                    return InteractiveViewer(maxScale: 4, child: SizedBox.expand(child: Image.memory(img.bytes, fit: BoxFit.contain, gaplessPlayback: true)));
                  },
                ),
              ),
            ),
          Positioned(top: top + 8, left: 10, child: _backBtn(context)),
        ]),
      ),
    );
  }
}

Widget _backBtn(BuildContext context) => GestureDetector(
      onTap: () => Navigator.maybePop(context),
      child: Container(
        width: 38,
        height: 38,
        decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0x59000000)),
        child: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 22),
      ),
    );

// ═════════════════════ Videos — reels లాగా పైకి swipe ═════════════════════

class VideoReels extends StatefulWidget {
  final List<Lesson> items;
  final int start;
  const VideoReels({super.key, required this.items, required this.start});
  @override
  State<VideoReels> createState() => _VideoReelsState();
}

class _VideoReelsState extends State<VideoReels> {
  late final PageController _pc = PageController(initialPage: widget.start);
  late int _cur = widget.start;

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(statusBarColor: Colors.transparent, statusBarIconBrightness: Brightness.light, systemNavigationBarColor: Colors.black),
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(children: [
          PageView.builder(
            controller: _pc,
            scrollDirection: Axis.vertical,
            allowImplicitScrolling: true,
            itemCount: widget.items.length,
            onPageChanged: (i) => setState(() => _cur = i),
            itemBuilder: (_, i) => _VideoPage(
              l: widget.items[i],
              active: i == _cur,
              onDone: () {
                if (i + 1 < widget.items.length) _pc.nextPage(duration: const Duration(milliseconds: 380), curve: Curves.easeOutCubic);
              },
            ),
          ),
          Positioned(top: top + 8, left: 10, child: _backBtn(context)),
        ]),
      ),
    );
  }
}

class _VideoPage extends StatefulWidget {
  final Lesson l;
  final bool active;
  final VoidCallback onDone;
  const _VideoPage({required this.l, required this.active, required this.onDone});
  @override
  State<_VideoPage> createState() => _VideoPageState();
}

class _VideoPageState extends State<_VideoPage> {
  VideoPlayerController? _v;
  bool _ready = false, _ended = false;
  double? _drag;

  @override
  void initState() {
    super.initState();
    final c = VideoPlayerController.networkUrl(Uri.parse(widget.l.video!));
    _v = c;
    c.initialize().then((_) {
      if (!mounted) return;
      setState(() => _ready = true);
      if (widget.active) c.play();
    }).catchError((_) {});
    c.addListener(() {
      final v = c.value;
      if (v.isInitialized && v.duration > Duration.zero && !v.isPlaying && v.position >= v.duration - const Duration(milliseconds: 300) && !_ended) {
        _ended = true;
        widget.onDone();
      }
    });
  }

  @override
  void didUpdateWidget(covariant _VideoPage old) {
    super.didUpdateWidget(old);
    final c = _v;
    if (c == null || !_ready) return;
    if (widget.active && !old.active) {
      _ended = false;
      c.seekTo(Duration.zero);
      c.play();
    } else if (!widget.active && old.active) {
      c.pause();
    }
  }

  @override
  void dispose() {
    _v?.dispose();
    super.dispose();
  }

  String _t(Duration d) => '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  Widget _side(IconData ic, String t, Color col, VoidCallback f) => GestureDetector(
        onTap: f,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: Column(children: [
            Icon(ic, size: 27, color: col, shadows: const [Shadow(color: Colors.black54, blurRadius: 8)]),
            const SizedBox(height: 3),
            Text(t, style: const TextStyle(color: Colors.white, fontSize: 10.5, shadows: [Shadow(color: Colors.black54, blurRadius: 6)])),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final c = _v!;
    final bottom = MediaQuery.of(context).padding.bottom;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        if (!_ready) return;
        c.value.isPlaying ? c.pause() : c.play();
        setState(() {});
      },
      child: Stack(fit: StackFit.expand, children: [
        // thumbnail — video మొదలయ్యే వరకు
        if (Song.isUrl(widget.l.thumb)) ImageFiltered(imageFilter: ui.ImageFilter.blur(sigmaX: 20, sigmaY: 20), child: pathImage(widget.l.thumb!, cacheWidth: 300)),
        if (_ready)
          LayoutBuilder(builder: (_, box) {
            final asp = c.value.aspectRatio;
            final vertical = asp < 1;
            return Center(
              child: vertical
                  ? SizedBox.expand(child: FittedBox(fit: BoxFit.cover, clipBehavior: Clip.hardEdge, child: SizedBox(width: c.value.size.width, height: c.value.size.height, child: VideoPlayer(c))))
                  : AspectRatio(aspectRatio: asp, child: VideoPlayer(c)),
            );
          })
        else
          const Center(child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5)),
        const IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x99000000), Color(0x00000000), Color(0x00000000), Color(0xCC000000)], stops: [0, .15, .7, 1])),
          ),
        ),
        if (_ready)
          ValueListenableBuilder<VideoPlayerValue>(
            valueListenable: c,
            builder: (_, v, __) => Center(
              child: AnimatedOpacity(
                opacity: v.isPlaying ? 0 : 1,
                duration: const Duration(milliseconds: 200),
                child: Container(width: 66, height: 66, decoration: const BoxDecoration(color: Color(0x59000000), shape: BoxShape.circle), child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 42)),
              ),
            ),
          ),
        // కుడివైపు icons — Bujji Badi reels లాగా
        Positioned(
          right: 10,
          bottom: bottom + 110,
          child: Column(children: [
            _side(Store.I.liked('L|${widget.l.id}') ? Icons.favorite_rounded : Icons.favorite_border_rounded, 'Like', Store.I.liked('L|${widget.l.id}') ? const Color(0xFFFF4D6A) : Colors.white, () => setState(() => Store.I.toggleLike('L|${widget.l.id}'))),
            _side(Icons.download_rounded, 'Save', Colors.white, () async {
              toast(context, 'Saving…');
              try {
                await DefaultCacheManager().downloadFile(widget.l.video!);
                if (mounted) toast(context, 'Saved ✓ — internet లేకుండా చూడొచ్చు');
              } catch (_) {
                if (mounted) toast(context, 'Save కాలేదు', ok: false);
              }
            }),
            _side(Icons.share_rounded, 'Share', Colors.white, () => Share.share('${widget.l.title} — Chinnari app')),
          ]),
        ),
        Positioned(
          left: 18,
          right: 18,
          bottom: bottom + 18,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(widget.l.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            if (_ready)
              ValueListenableBuilder<VideoPlayerValue>(
                valueListenable: c,
                builder: (_, v, __) {
                  final total = v.duration.inMilliseconds;
                  final frac = _drag ?? (total == 0 ? 0.0 : (v.position.inMilliseconds / total).clamp(0.0, 1.0));
                  return Column(mainAxisSize: MainAxisSize.min, children: [
                    SeekBar(
                      value: frac,
                      thick: 4,
                      enabled: total > 0,
                      onChanged: (x) => setState(() => _drag = x),
                      onEnd: (x) async {
                        await c.seekTo(Duration(milliseconds: (total * x).round()));
                        if (mounted) setState(() => _drag = null);
                      },
                    ),
                    Row(children: [
                      Text(_t(Duration(milliseconds: (total * frac).round())), style: const TextStyle(color: Color(0xD9FFFFFF), fontSize: 11.5)),
                      const Spacer(),
                      Text(_t(v.duration), style: const TextStyle(color: Color(0xD9FFFFFF), fontSize: 11.5)),
                    ]),
                  ]);
                },
              ),
          ]),
        ),
      ]),
    );
  }
}

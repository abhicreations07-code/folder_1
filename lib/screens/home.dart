import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import '../data.dart';
import '../ui.dart';
import 'lists.dart';
import 'player.dart';
import 'reels.dart';
import 'premium.dart';
import 'search.dart';
import 'downloads.dart';

class HomeTab extends StatefulWidget {
  const HomeTab({super.key});
  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  /// బ్యానర్ కింద నుంచి Pre Primary 1 వరకు ఉన్న భాగం
  final _firstKey = GlobalKey();
  double? _firstH;

  void _measure() {
    final box = _firstKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final h = box.size.height;
    if (_firstH == null || (h - _firstH!).abs() > .5) setState(() => _firstH = h);
  }

  @override
  void initState() {
    super.initState();
    Store.I.addListener(_r);
  }

  void _r() => mounted ? setState(() {}) : null;

  @override
  void dispose() {
    Store.I.removeListener(_r);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    final w = MediaQuery.of(context).size.width;
    final rowW = (w - 28 - 10) / 3;
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
    return LayoutBuilder(builder: (context, box) {
    // తెరవగానే Pre Primary 1 వరకు సరిగ్గా కనిపించాలి; మిగతావి scroll లో
    double? bannerH;
    if (_firstH != null && box.maxHeight.isFinite) {
      bannerH = (box.maxHeight - _firstH! - 14).clamp(w * .55 + top, w * 1.35 + top);
    }
    return ColoredBox(
      color: C.bg,
      child: RefreshIndicator(
        color: C.deepBlue,
        backgroundColor: Colors.white,
        edgeOffset: top,
        displacement: top + 30,
        onRefresh: () async {
          await Future.delayed(const Duration(milliseconds: 700));
          Store.I.touch();
        },
        child: ListView(
          padding: EdgeInsets.zero,
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            BannerCarousel(top: top, height: bannerH),
            Column(key: _firstKey, mainAxisSize: MainAxisSize.min, children: [
              // పై 4 MP3 బాక్సులు
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
                child: Row(children: [
                  for (var i = 0; i < Catalog.audio.length; i++) ...[
                    if (i > 0) const SizedBox(width: 9), // చిన్నారి class boxes లాగా
                    Expanded(child: Mp3Tile(Catalog.audio[i], onTap: () => openAudioList(context, i))),
                  ],
                ]),
              ),
              RowHeader('Pre Primary 1', top: 12), // మధ్య గీత లేదు — boxes కొంచెం పైకి
              _row3(context, Catalog.pp1, rowW, (i) => openSection(context, Catalog.pp1[i])),
            ]),
            RowHeader('Pre Primary 2'),
            _pp2Row(context, (w - 14 - 15) / 3.1),
            RowHeader('Library', onAll: () => openSections(context, 'Library', Catalog.library)),
            LibraryRow(width: (w - 14 - 15) / 3.1),
            RowHeader('Sing & Dance', onAll: () => openSections(context, 'Sing & Dance', Catalog.videos)),
            _scrollRow(context, Catalog.videos, (w - 14 - 15) / 3.1, 'వీడియో'),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
    });
  }

  Widget _row3(BuildContext context, List<Section> list, double w, void Function(int) onTap) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(children: [
        for (var i = 0; i < list.length && i < 3; i++) ...[
          if (i > 0) const SizedBox(width: 5),
          SizedBox(
            width: w,
            child: Tile(
              itemKey: list[i].key,
              title: list[i].name,
              color: list[i].color,
              emoji: list[i].emoji,
              lock: list[i].lock && !Store.I.premium,
              play: !list[i].lock,
              emojiSize: 46,
              onTap: () => onTap(i),
            ),
          ),
        ],
      ]),
    );
  }

  /// Pre Primary 2 — 3 boxes, పక్కనే Spoken English, GK వీడియోలు
  Widget _pp2Row(BuildContext context, double w) {
    final list = [...Catalog.pp2, ...Catalog.extraVideos];
    return SizedBox(
      height: w * 10 / 7,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        itemCount: list.length,
        separatorBuilder: (_, __) => const SizedBox(width: 5),
        itemBuilder: (_, i) {
          final s = list[i];
          final vid = i >= Catalog.pp2.length;
          return SizedBox(
            width: w,
            child: Tile(
              itemKey: s.key,
              title: s.name,
              color: s.color,
              emoji: s.emoji,
              tag: vid ? 'వీడియో' : null,
              lock: s.lock && !Store.I.premium,
              play: !s.lock,
              emojiSize: 46,
              onTap: () => openSection(context, s),
            ),
          );
        },
      ),
    );
  }

  Widget _scrollRow(BuildContext context, List<Section> list, double w, String? tag) {
    return SizedBox(
      height: w * 10 / 7,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        itemCount: list.length,
        separatorBuilder: (_, __) => const SizedBox(width: 5),
        itemBuilder: (_, i) => SizedBox(
          width: w,
          child: Tile(
            itemKey: list[i].key,
            title: list[i].name,
            color: list[i].color,
            emoji: list[i].emoji,
            tag: tag,
            emojiSize: 46,
            onTap: () => openSection(context, list[i]),
          ),
        ),
      ),
    );
  }
}

/// పైన బ్యానర్లు — దానంతట అదే మారుతాయి
class BannerCarousel extends StatefulWidget {
  /// పైన time line ఎత్తు
  final double top;
  /// పాత parameter — ఇప్పుడు వాడం (card సైజు వెడల్పు నుంచే)
  final double? height;
  const BannerCarousel({super.key, this.top = 0, this.height});
  @override
  State<BannerCarousel> createState() => _BannerCarouselState();
}

/// చిన్నారి లాంటి carousel: మధ్యలో పెద్ద card, రెండు వైపులా సన్నని ముక్కలు, కింద ముదురు fade + తెల్లని పేరు
class _BannerCarouselState extends State<BannerCarousel> {
  static const _base = 1000;
  final _pc = PageController(initialPage: _base);
  Timer? _t;

  List<int> get _on => [for (var i = 0; i < Store.I.bannerCount; i++) if (Store.I.bannerOn[i]) i];

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  void _startTimer() {
    _t?.cancel();
    _t = Timer.periodic(const Duration(seconds: 4), (_) {
      if (_on.length < 2 || !_pc.hasClients) return;
      _pc.nextPage(duration: const Duration(milliseconds: 650), curve: Curves.easeInOutCubic);
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    _pc.dispose();
    super.dispose();
  }

  /// banner నొక్కితే: పాత banners — వాటి విభాగం; కొత్తగా add చేసినవి — ఆ పాట / video నేరుగా
  void _open(int idx) {
    final b = Store.I.banners[idx];
    final go = b['go'] as String?;
    if (go != null) {
      final p = go.split(':');
      final n = int.tryParse(p.length > 1 ? p[1] : '0') ?? 0;
      if (p[0] == 'audio') openAudioList(context, n);
      if (p[0] == 'story' && n < Catalog.stories.length) openSection(context, Catalog.stories[n]);
      return;
    }
    final key = b['item'] as String?;
    final sec = key == null ? null : Store.I.sectionOf(key);
    if (key == null || sec == null) return;
    final items = Store.I.itemsOf(sec);
    final i = items.indexWhere((x) => x.key == key).clamp(0, items.length - 1);
    if (Catalog.isAudio(sec)) {
      Navigator.push(context, playerRoute(PlayerPage(section: sec, start: i)));
    } else {
      Navigator.push(context, slideRoute(ReelsViewer(title: sec.name, items: items, start: i)));
    }
  }

  /// బ్యానర్ పేరు కింద చిన్న వివరం (ఏ విభాగం)
  String _subOf(int idx) {
    final b = Store.I.banners[idx];
    final go = b['go'] as String?;
    if (go != null) {
      final p = go.split(':');
      final n = int.tryParse(p.length > 1 ? p[1] : '0') ?? 0;
      if (p[0] == 'audio' && n < Catalog.audio.length) {
        final a = Catalog.audio[n];
        return '${a.name}  •  ${a.label}';
      }
      if (p[0] == 'story' && n < Catalog.stories.length) return '${Catalog.stories[n].name}  •  కథ';
    }
    final key = b['item'] as String?;
    final sec = key == null ? null : Store.I.sectionOf(key);
    return sec?.name ?? 'బుజ్జి బడి';
  }

  static bool _isTelugu(String t) => t.runes.any((c) => c >= 0x0C00 && c <= 0x0C7F);

  Widget _content(int idx, double bigW) {
    final b = Store.I.banners[idx];
    final title = (b['title'] as String?) ?? '';
    final custom = Store.I.bannerImg['$idx'] as String?;
    final asset = b['asset'] as String?;
    final it = b['item'] == null ? null : Store.I.itemByKey(b['item'] as String);
    final Widget img = (custom != null && File(custom).existsSync())
        ? Image.file(File(custom), fit: BoxFit.cover, gaplessPlayback: true)
        : asset != null
            ? Image.asset(asset, fit: BoxFit.cover, gaplessPlayback: true)
            : it != null
                ? ThumbBox(itemKey: it.key, color: it.color, emoji: it.emoji, glyph: it.glyph, emojiSize: 110, radius: 0)
                : const ColoredBox(color: C.card);
    final te = _isTelugu(title);
    return SizedBox(
      width: bigW,
      child: Stack(fit: StackFit.expand, children: [
        img,
        const Align(
          alignment: Alignment(0, .62),
          child: Icon(Icons.play_arrow_rounded, size: 54, color: Colors.white, shadows: [Shadow(color: Colors.black54, blurRadius: 14)]),
        ),
        // కింద ముదురు fade — తెల్లని పేరు స్పష్టంగా
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x00000000), Color(0x00000000), Color(0x59000000), Color(0xB3000000), Color(0xE0000000)],
              stops: [0, .5, .70, .86, 1],
            ),
          ),
        ),
        Positioned(
          left: 14,
          right: 14,
          bottom: 13,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontFamily: te ? 'Ramabhadra' : null, color: Colors.white, fontSize: te ? 19 : 17, fontWeight: te ? FontWeight.w400 : FontWeight.w700, height: 1.25)),
            const SizedBox(height: 1),
            Text(_subOf(idx), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xBFFFFFFF), fontSize: 12.5)),
          ]),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    final on = _on;
    final small = w * .093;
    final gap = w * .022;
    final big = w - small * 2 - gap * 2;
    // తెరవగానే Pre Primary 1 boxes పూర్తిగా కనిపించేలా — banner ఎత్తు మిగిలిన చోటుకి సరిపోతుంది
    final h = big * 1.10;
    final lefts = [-small - gap, 0.0, small + gap, small + gap * 2 + big, w + gap];
    final rights = [-gap, small, small + gap + big, w, w + gap + small];
    double lerpAt(List<double> xs, double t) {
      final u = (t + 2).clamp(0.0, 4.0);
      final i = u.floor().clamp(0, 3);
      final f = u - i;
      return xs[i] + (xs[i + 1] - xs[i]) * f;
    }

    return Column(children: [
      SizedBox(height: widget.top),
      const _TopBar(),
      if (on.isNotEmpty)
        SizedBox(
          height: h,
          child: Stack(children: [
            Positioned.fill(
              child: AnimatedBuilder(
                animation: _pc,
                builder: (_, __) {
                  final v = (_pc.hasClients && _pc.position.haveDimensions) ? (_pc.page ?? _base.toDouble()) : _base.toDouble();
                  final first = v.floor() - 2;
                  final kids = <Widget>[];
                  for (var p = first; p <= first + 5; p++) {
                    final t = p - v;
                    if (t <= -2 || t >= 2) continue;
                    final l = lerpAt(lefts, t), r = lerpAt(rights, t);
                    final cw = r - l;
                    if (cw <= 0.5) continue;
                    final idx = on[((p % on.length) + on.length) % on.length];
                    kids.add(Positioned(
                      left: l,
                      width: cw,
                      top: 0,
                      bottom: 0,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(cw < 40 ? 8 : 12),
                        child: Stack(fit: StackFit.expand, children: [
                          OverflowBox(minWidth: big, maxWidth: big, alignment: Alignment.center, child: _content(idx, big)),
                          IgnorePointer(child: ColoredBox(color: Color.fromRGBO(0, 0, 0, .12 * t.abs().clamp(0.0, 1.0)))),
                        ]),
                      ),
                    ));
                  }
                  return Stack(clipBehavior: Clip.none, children: kids);
                },
              ),
            ),
            Positioned.fill(
              child: NotificationListener<ScrollStartNotification>(
                onNotification: (n) {
                  if (n.dragDetails != null) _startTimer();
                  return false;
                },
                child: PageView.builder(
                  controller: _pc,
                  physics: const PageScrollPhysics(parent: ClampingScrollPhysics()),
                  itemBuilder: (_, p) => GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapUp: (d) {
                      final x = d.localPosition.dx;
                      if (x < small + gap / 2) {
                        _pc.previousPage(duration: const Duration(milliseconds: 500), curve: Curves.easeOutCubic);
                        _startTimer();
                      } else if (x > small + gap * 1.5 + big) {
                        _pc.nextPage(duration: const Duration(milliseconds: 500), curve: Curves.easeOutCubic);
                        _startTimer();
                      } else {
                        _open(on[((p % on.length) + on.length) % on.length]);
                      }
                    },
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
            ),
          ]),
        ),
    ]);
  }
}

/// హోమ్ పైభాగం: యాప్ పేరు + search + notification
class _TopBar extends StatelessWidget {
  const _TopBar();
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 50,
      child: Padding(
        padding: const EdgeInsets.only(left: 18, right: 6),
        child: Row(children: [
          const Text('Bujji Badi', style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w700, letterSpacing: -.4)),
          const Spacer(),
          IconButton(
            icon: const Icon(Icons.file_download_outlined, size: 27, color: Colors.white, shadows: [Shadow(color: Colors.black54, blurRadius: 8)]),
            onPressed: () => Navigator.push(context, slideRoute(const DownloadsPage())),
          ),
          ListenableBuilder(
            listenable: Store.I,
            builder: (context, _) => IconButton(
              icon: Stack(clipBehavior: Clip.none, children: [
                const Icon(Icons.notifications_none_rounded, size: 27, color: Colors.white, shadows: [Shadow(color: Colors.black54, blurRadius: 8)]),
                if (Store.I.unreadNotes > 0)
                  Positioned(
                    right: 1,
                    top: 1,
                    child: Container(width: 9, height: 9, decoration: BoxDecoration(color: C.red, shape: BoxShape.circle, border: Border.all(color: Colors.black, width: 1.5))),
                  ),
              ]),
              onPressed: () => Navigator.push(context, slideRoute(const NotificationsPage())),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Library — ఒకే row, పైన tabs: కథలు | Picture Dictionary | Spoken English (home పొడవు తగ్గుతుంది)
class LibraryRow extends StatefulWidget {
  final double width;
  const LibraryRow({super.key, required this.width});
  @override
  State<LibraryRow> createState() => _LibraryRowState();
}

class _LibraryRowState extends State<LibraryRow> {
  int _t = 0;
  static const _tabs = [('కథలు', Icons.auto_stories_rounded), ('Picture Dictionary', Icons.photo_library_rounded), ('Spoken English', Icons.record_voice_over_rounded)];

  List<Section> get _list => [Catalog.stories, Catalog.dict, Catalog.spoken][_t];

  @override
  Widget build(BuildContext context) {
    final w = widget.width;
    final list = _list;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      SizedBox(
        height: 34,
        child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 14), children: [
          for (var i = 0; i < _tabs.length; i++)
            GestureDetector(
              onTap: () => setState(() => _t = i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                margin: const EdgeInsets.only(right: 7),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(17),
                  gradient: _t == i ? const LinearGradient(colors: [Color(0xFF4C7BEA), Color(0xFF2B55C4)]) : null,
                  color: _t == i ? null : const Color(0x12FFFFFF),
                  border: Border.all(color: _t == i ? const Color(0x558FB0FF) : const Color(0x14FFFFFF)),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(_tabs[i].$2, size: 15, color: _t == i ? Colors.white : const Color(0xFF9AA3B2)),
                  const SizedBox(width: 6),
                  Text(_tabs[i].$1, style: TextStyle(color: _t == i ? Colors.white : const Color(0xFF9AA3B2), fontSize: 12.5, fontWeight: FontWeight.w600)),
                ]),
              ),
            ),
        ]),
      ),
      const SizedBox(height: 9),
      AnimatedSwitcher(
        duration: const Duration(milliseconds: 260),
        transitionBuilder: (c, a) => FadeTransition(opacity: a, child: SlideTransition(position: Tween(begin: const Offset(.04, 0), end: Offset.zero).animate(a), child: c)),
        child: SizedBox(
          key: ValueKey(_t),
          height: w * 10 / 7,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            itemCount: list.length,
            separatorBuilder: (_, __) => const SizedBox(width: 5),
            itemBuilder: (_, i) => SizedBox(
              width: w,
              child: Tile(
                itemKey: list[i].key,
                title: list[i].name,
                color: list[i].color,
                emoji: list[i].emoji,
                tag: 'PDF',
                play: false,
                emojiSize: 46,
                onTap: () => openSection(context, list[i]),
              ),
            ),
          ),
        ),
      ),
    ]);
  }
}

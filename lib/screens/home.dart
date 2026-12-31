import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../data.dart';
import '../main.dart' show shellKey;
import '../deck.dart';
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
    _sc.addListener(() => _shade.value = (_sc.offset / 90).clamp(0.0, 1.0));
  }

  void _r() => mounted ? setState(() {}) : null;

  @override
  void dispose() {
    Store.I.removeListener(_r);
    _sc.dispose();
    _shade.dispose();
    super.dispose();
  }

  int _box = 0; // ఏ box ఎంచుకున్నారు
  final _sc = ScrollController();
  final _shade = ValueNotifier<double>(0); // scroll అయితే పైన bar కి నీడ

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    final w = MediaQuery.of(context).size.width;
    final boxes = Catalog.home5;
    final sec = boxes[_box.clamp(0, boxes.length - 1)].$3;
    final tileW = (w - 14 - 3 * 5) / 3.1; // Chinnari లాగా: 3 పూర్తిగా, 4వది కొంచెం
    return ColoredBox(
      color: C.bg,
      child: RefreshIndicator(
        color: C.deepBlue,
        backgroundColor: Colors.white,
        edgeOffset: top + 58,
        displacement: 30,
        onRefresh: () async {
          await Future.delayed(const Duration(milliseconds: 700));
          Store.I.touch();
        },
        child: ListView(
          controller: _sc,
          padding: EdgeInsets.only(top: top + 58),
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            const BannerCarousel(top: 0),
            const SizedBox(height: 18),
            // Chinnari తరగతి boxes లాగా — పెద్ద అక్షరం, కింద పేరు
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(children: [
                for (var i = 0; i < boxes.length; i++) ...[
                  if (i > 0) const SizedBox(width: 9),
                  Expanded(child: _pick(i, boxes[i].$1, boxes[i].$2)),
                ],
              ]),
            ),
            const SizedBox(height: 10), // Chinnari లాగా boxes కింద gap
            // box మారితే మెత్తగా fade
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              layoutBuilder: (cur, prev) => Stack(alignment: Alignment.topCenter, children: [...prev, if (cur != null) cur]),
              child: Column(
                key: ValueKey(_box),
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  RowHeader(sec.name, top: 12, onAll: () => openAudioList(context, Catalog.audio.indexOf(sec))),
                  _grid2(context, sec, tileW),
                ],
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    ).withHeader(_header(context, top));
  }

  // Chinnari లాగా పైన: Bujji Badi పేరు, కుడివైపు icons; scroll అయినా అక్కడే
  Widget _header(BuildContext context, double top) {
    Widget round(IconData ic, VoidCallback onTap) => Pressable(
          onTap: onTap,
          child: SizedBox(width: 38, height: 38, child: Icon(ic, size: 23, color: C.text)),
        );
    return ValueListenableBuilder<double>(
      valueListenable: _shade,
      builder: (_, v, child) => Container(
        padding: EdgeInsets.fromLTRB(16, top + 12, 12, 8),
        decoration: BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [
            Color.lerp(C.bg, const Color(0xFF0E1630), v)!,
            Color.lerp(C.bg, const Color(0xF20A0F1E), v)!,
          ]),
          border: Border(bottom: BorderSide(color: Color.fromRGBO(255, 255, 255, .07 * v))),
          boxShadow: [BoxShadow(color: Color.fromRGBO(0, 0, 0, .45 * v), blurRadius: 18, offset: const Offset(0, 6))],
        ),
        child: child,
      ),
      child: Row(children: [
        const Text('Bujji Badi', style: TextStyle(color: C.text, fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: 0)),
        const Spacer(),
        round(Icons.download_rounded, () => Navigator.push(context, slideRoute(const DownloadsPage()))),
        ListenableBuilder(
          listenable: Store.I,
          builder: (context, _) => Stack(clipBehavior: Clip.none, children: [
            round(Icons.notifications_rounded, () => Navigator.push(context, slideRoute(const NotificationsPage()))),
            if (Store.I.unreadNotes > 0)
              Positioned(right: 8, top: 8, child: Container(width: 8, height: 8, decoration: const BoxDecoration(color: C.red, shape: BoxShape.circle))),
          ]),
        ),
        round(Icons.share_rounded, () => Share.share('Bujji Badi — Telugu songs, rhymes, padyalu and stories for little kids.')),
        const SizedBox(width: 2),
        Pressable(
          onTap: () => shellKey.currentState?.goTab(context, 3),
          child: Container(
            width: 31,
            height: 31,
            margin: const EdgeInsets.only(left: 6),
            padding: const EdgeInsets.all(1.5),
            decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: [Color(0x99E8A33D), Color(0x99E53958)])),
            child: Container(
              decoration: const BoxDecoration(shape: BoxShape.circle, color: C.card2),
              child: Icon(Icons.person_rounded, size: 17, color: C.text.withOpacity(.7)),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _pick(int i, String big, String label) {
    final on = i == _box;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() => _box = i),
      child: AspectRatio(
        aspectRatio: 1,
        child: Container(
          decoration: BoxDecoration(
            color: on ? Colors.white : const Color(0xFF1C2333),
            gradient: on ? null : LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [const Color(0xFF1C2333), Color.lerp(const Color(0xFF1C2333), Colors.black, .18)!]),
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: on ? Colors.white : const Color(0x14FFFFFF), width: 1.2),
            boxShadow: [BoxShadow(color: on ? const Color(0x33000000) : const Color(0x59000000), blurRadius: 12, offset: const Offset(0, 4))],
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(big,
                  style: TextStyle(
                      color: on ? const Color(0xFF0A0F1E) : const Color(0xFFF2F4F8),
                      fontSize: big.length > 2 ? 19 : 24, // ABC కొంచెం చిన్నగా
                      fontWeight: FontWeight.w800,
                      height: 1.0)),
            ),
            const SizedBox(height: 5),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(label,
                  maxLines: 1,
                  style: TextStyle(color: on ? const Color(0xBF0A0F1E) : const Color(0xFF9AA3B2), fontSize: 11.5, fontWeight: FontWeight.w600, height: 1.0)),
            ),
          ]),
        ),
      ),
    );
  }

  /// రెండు వరుసలు — రెండూ కలిసి పక్కకి swipe; పైన 1 2 3…, కింద తర్వాతివి
  Widget _grid2(BuildContext context, Section sec, double w) {
    final items = Store.I.itemsOf(sec);
    final h = w * 10 / 7;
    if (items.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Text('ఇంకా ఏమీ లేవు — Admin లో upload చేయండి', style: TextStyle(color: Color(0xFF9AA3B2), fontSize: 12.5)),
      );
    }
    final cols = (items.length + 1) ~/ 2;
    Widget tile(int i) => SizedBox(
          width: w,
          height: h,
          child: Tile(
            itemKey: items[i].key,
            title: items[i].title,
            color: items[i].color,
            emoji: items[i].emoji,
            glyph: items[i].glyph,
            onTap: () => Navigator.push(context, playerRoute(PlayerPage(section: sec, start: i))),
          ),
        );
    return SizedBox(
      height: h * 2 + 5,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const ClampingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        itemCount: cols,
        separatorBuilder: (_, __) => const SizedBox(width: 5),
        itemBuilder: (_, k) => Column(children: [
          tile(k),
          const SizedBox(height: 5),
          k + cols < items.length ? tile(k + cols) : SizedBox(width: w, height: h),
        ]),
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
          bottom: 8, // title కొంచెం కిందికి
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontFamily: te ? 'Ramabhadra' : null, color: Colors.white, fontSize: te ? 16.5 : 15, fontWeight: te ? FontWeight.w400 : FontWeight.w700, height: 1.25)),
            const SizedBox(height: 1),
            Text(_subOf(idx), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xBFFFFFFF), fontSize: 12.5)),
          ]),
        ),
      ]),
    );
  }

  bool _isVideo(int idx) {
    final b = Store.I.banners[idx];
    final go = b['go'] as String?;
    if (go != null) return go.startsWith('story');
    final key = b['item'] as String?;
    final sec = key == null ? null : Store.I.sectionOf(key);
    return sec != null && !Catalog.isAudio(sec);
  }

  ImageProvider? _imgOf(int idx) {
    final b = Store.I.banners[idx];
    final custom = Store.I.bannerImg['$idx'] as String?;
    final asset = b['asset'] as String?;
    if (custom != null && File(custom).existsSync()) return FileImage(File(custom));
    if (asset != null) return AssetImage(asset);
    final it = b['item'] == null ? null : Store.I.itemByKey(b['item'] as String);
    final t = it == null ? null : Store.I.thumb(it.key);
    if (t != null && File(t).existsSync()) return FileImage(File(t));
    return null;
  }

  // Chinnari లాంటి banners: ముందు పెద్ద card, వెనుక పేర్చిన cards, కింద Hotstar లాంటి fade, Listen Now బటన్
  @override
  Widget build(BuildContext context) {
    final on = _on;
    if (on.isEmpty) return SizedBox(height: widget.top);
    return Padding(
      padding: EdgeInsets.only(top: widget.top + 6),
      child: BannerDeck(
        key: ValueKey(on.join(',')),
        bg: C.bg,
        items: [
          for (final i in on)
            DeckItem(
              image: _imgOf(i),
              title: (Store.I.banners[i]['title'] as String?) ?? '',
              sub: _subOf(i),
              button: _isVideo(i) ? 'Watch Now' : 'Listen Now',
              icon: _isVideo(i) ? Icons.play_arrow_rounded : Icons.headphones_rounded,
              titleSize: 27,
              onTap: () => _open(i),
            ),
        ],
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar();
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 50,
      child: Padding(
        padding: const EdgeInsets.only(left: 18, right: 6),
        child: Row(children: [
          const Text('Bujji Badi', style: TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w700, letterSpacing: -.4)),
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


extension _WithHeader on Widget {
  /// పేజీ మీద పైన bar నిలిచి ఉండేలా
  Widget withHeader(Widget header) => Stack(children: [this, Positioned(top: 0, left: 0, right: 0, child: header)]);
}

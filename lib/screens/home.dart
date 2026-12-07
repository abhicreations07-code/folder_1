import 'dart:async';

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../cloud.dart';
import '../data.dart';
import '../main.dart';
import '../ui.dart';
import 'extras.dart';
import 'lists.dart';
import 'together.dart';

class HomeTab extends StatefulWidget {
  const HomeTab({super.key});
  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  final _sc = ScrollController();
  final _shade = ValueNotifier<double>(0); // header వెనుక రంగు — scroll తో పెరుగుతుంది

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

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    final w = MediaQuery.of(context).size.width;
    // వరుసకు 3 పూర్తిగా + 4వది కొంచెం కనిపించేలా (కొంచెం పెద్ద బాక్సులు)
    final tileW = (w - 14 - 3 * 9) / 3.1; // 3 పూర్తిగా + 4వది ~10% మాత్రమే, బాక్సుల మధ్య దూరం
    final recent = [for (final r in Store.I.recent.take(12)) _pickFromRef(r)].whereType<Pick>().toList();
    final cls = Store.I.cls; // 0 = Special Songs
    final special = classPicks(0);
    return ColoredBox(
      color: C.bg,
      child: Stack(children: [
      ListView(
        controller: _sc,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.only(top: top + 58 + 6), // banner కొంచెం కిందకి
        children: [
          // banner పైన సన్నని లేత గీత
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
            child: Container(height: 1, color: C.light ? const Color(0x14000000) : const Color(0x1AFFFFFF)),
          ),
          const BannerCarousel(),
          const SizedBox(height: 22), // 1 2 3 4 5 కూడా కొంచెం కిందకి
          // పైన 1 2 3 4 5 — నొక్కిన తరగతి పాటలే కింద
          ClassPicker(value: cls, onChanged: Store.I.setClass, special: true),
          const DiamondDivider(),
          // తరగతి మారితే మెత్తగా fade మాత్రమే — కదలిక లేదు
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            switchInCurve: Curves.easeOut,
            switchOutCurve: Curves.easeIn,
            layoutBuilder: (cur, prev) => Stack(alignment: Alignment.topCenter, children: [...prev, if (cur != null) cur]),
            child: Column(
              key: ValueKey(cls),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: cls == 0
                  ? _specialGrid(context, special, (w - 28 - 18) / 3)
                  : [
                      for (final s in kSecs) ...[
                        RowHeader('Class $cls - ${kSecShort[s.id]}', onAll: () => openSec(context, cls, s.id)),
                        _classRow(context, cls, s.id, tileW),
                      ],
                    ],
            ),
          ),
          if (recent.isNotEmpty) ...[
            RowHeader('Recently played', onAll: () => Navigator.push(context, slideRoute(const HistoryPage()))),
            _row(context, 'Recently played', recent, tileW),
          ],
          const SizedBox(height: 24),
        ],
      ),
      // పైన Chinnari — scroll అయినా అక్కడే ఆగి ఉంటుంది
      Positioned(top: 0, left: 0, right: 0, child: _header(context, top)),
      ]),
    );
  }

  Widget _header(BuildContext context, double top) {
    return ValueListenableBuilder<double>(
      valueListenable: _shade,
      builder: (_, v, child) => Container(
        padding: EdgeInsets.fromLTRB(16, top + 4, 12, 8),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color.lerp(C.bg, C.light ? const Color(0xFFFFFFFF) : const Color(0xFF0E1630), v)!,
              Color.lerp(C.bg, C.light ? const Color(0xF2FFFFFF) : const Color(0xF20A0F1E), v)!,
            ],
          ),
          border: Border(bottom: BorderSide(color: C.light ? Color.fromRGBO(15, 30, 60, .08 * v) : Color.fromRGBO(255, 255, 255, .07 * v))),
          boxShadow: [BoxShadow(color: Color.fromRGBO(0, 0, 0, (C.light ? .08 : .45) * v), blurRadius: 18, offset: const Offset(0, 6))],
        ),
        child: child,
      ),
      child: Row(children: [
        // పేరు మీద 2 సెకన్లు నొక్కితే — Admin key (యజమానికి మాత్రమే)
        GestureDetector(
          onLongPress: () => _adminKey(context),
          child: Text('Chinnari', style: TextStyle(color: C.text, fontSize: 21, fontWeight: FontWeight.w700, letterSpacing: .2)),
        ),
        const Spacer(),
        _round(Icons.history_rounded, () => Navigator.push(context, slideRoute(const HistoryPage()))),
        _round(Icons.download_rounded, () => Navigator.push(context, slideRoute(const DownloadsPage()))),
        _round(Icons.groups_rounded, () => Navigator.push(context, slideRoute(const TogetherPage()))),
        _round(Icons.share_rounded, () => Share.share('Chinnari — Telugu songs, rhymes and padyalu for kids, Class 1 to 5.')),
        const SizedBox(width: 2),
        Pressable(
          onTap: () => Navigator.push(context, slideRoute(const ProfilePage())),
          child: Container(
            width: 36,
            height: 36,
            margin: const EdgeInsets.only(left: 6),
            padding: const EdgeInsets.all(2),
            decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: [Color(0xFFE8A33D), Color(0xFFE53958)])),
            child: Container(
              decoration: BoxDecoration(shape: BoxShape.circle, color: C.card2),
              child: Icon(Icons.person_rounded, size: 20, color: C.icon),
            ),
          ),
        ),
      ]),
    );
  }

  Future<void> _adminKey(BuildContext context) async {
    if (!Cloud.ready) return;
    if (Cloud.admin) {
      shellKey.currentState?.goTab(context, 4);
      return;
    }
    final t = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        backgroundColor: C.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('Admin key', style: TextStyle(color: C.text, fontSize: 18, fontWeight: FontWeight.w700)),
        content: TextField(
          controller: t,
          autofocus: true,
          obscureText: true,
          style: TextStyle(color: C.text, letterSpacing: 2),
          decoration: const InputDecoration(hintText: 'Enter admin key'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('Open', style: TextStyle(color: C.gold))),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final good = await Cloud.claimAdmin(t.text);
    if (!context.mounted) return;
    if (good) {
      toast(context, 'Admin unlocked ✓');
      shellKey.currentState?.goTab(context, 4);
    } else {
      toast(context, 'Wrong admin key');
    }
  }

  /// కుడివైపు చిన్న గుండ్రని icon
  Widget _round(IconData ic, VoidCallback onTap) {
    return Pressable(
      onTap: onTap,
      child: Container(
        width: 34,
        height: 34,
        margin: const EdgeInsets.only(left: 5),
        decoration: BoxDecoration(shape: BoxShape.circle, color: C.soft),
        child: Icon(ic, size: 18, color: C.icon),
      ),
    );
  }

  /// ★ ప్రత్యేక box నొక్కితే — అన్ని పాటలు, వరుసకు 3, అదే బాక్సులు
  List<Widget> _specialGrid(BuildContext context, List<Pick> all, double w) {
    return [
      const RowHeader('Special Songs'),
      if (all.isEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
          child: Text('No songs yet.\nAdd them in Admin → ★', textAlign: TextAlign.center, style: TextStyle(color: C.sub, fontSize: 13.5, height: 1.4)),
        )
      else
        // వరుసకు 3 — రెండు వైపులా సమాన margin, కుడి వైపు ఖాళీ లేదు
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Wrap(spacing: 9, runSpacing: 9, children: [
            for (var i = 0; i < all.length; i++)
              SizedBox(
                width: w,
                height: w / kThumbAspect,
                child: SongTile(all[i].song, liked: Store.I.liked(all[i].ref), onTap: () => openPlayer(context, 'Special Songs', all, i)),
              ),
          ]),
        ),
    ];
  }

  /// ఒక తరగతి వరుస: నొక్కితే నేరుగా player — Suggestions లో అదే తరగతి పాటలన్నీ
  Widget _classRow(BuildContext context, int c, String sec, double w) {
    final own = picksOf(c, sec);
    if (own.isEmpty) return _row(context, '', own, w);
    final all = classPicks(c);
    final offset = all.indexWhere((p) => p.sec == sec);
    return SizedBox(
      height: w / kThumbAspect,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const ClampingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        itemCount: own.length,
        separatorBuilder: (_, __) => const SizedBox(width: 9),
        itemBuilder: (_, i) => SizedBox(
          width: w,
          child: SongTile(own[i].song, liked: Store.I.liked(own[i].ref), onTap: () => openPlayer(context, 'Class $c', all, offset + i)),
        ),
      ),
    );
  }

  Pick? _pickFromRef(String ref) {
    final m = RegExp(r'^c(\d)\|(\w+)#').firstMatch(ref);
    final s = Store.I.find(ref);
    if (m == null || s == null) return null;
    return Pick(int.parse(m.group(1)!), m.group(2)!, s);
  }

  Widget _row(BuildContext context, String title, List<Pick> list, double w) {
    if (list.isEmpty) {
      return Padding(
        padding: EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Text('No songs yet — add them in Admin', style: TextStyle(color: C.dim, fontSize: 12.5)),
      );
    }
    return SizedBox(
      height: w / kThumbAspect,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const ClampingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        itemCount: list.length,
        separatorBuilder: (_, __) => const SizedBox(width: 9),
        itemBuilder: (_, i) => SizedBox(
          width: w,
          child: SongTile(list[i].song, liked: Store.I.liked(list[i].ref), onTap: () => openPlayer(context, title, list, i)),
        ),
      ),
    );
  }
}

/// పైన బ్యానర్లు — మధ్యలో పెద్ద card, పక్కన చిన్నగా కనిపిస్తాయి, దానంతట అదే జరుగుతుంది
class BannerCarousel extends StatefulWidget {
  const BannerCarousel({super.key});
  @override
  State<BannerCarousel> createState() => _BannerCarouselState();
}

/// Reference video లాంటి carousel: మధ్యలో పెద్ద card, రెండు వైపులా సన్నని ముక్కలు.
/// కదిలేటప్పుడు card చిన్న ముక్కగా కుంచించుకుపోతుంది (mask), image మధ్యలోనే ఉంటుంది.
class _BannerCarouselState extends State<BannerCarousel> {
  static const _base = 1000; // అటు ఇటు ఎంతైనా swipe
  final _pc = PageController(initialPage: _base);
  Timer? _t;

  List<int> get _on => [for (var i = 0; i < kBanners.length; i++) if (Store.I.bannerOn[i]) i];

  void _rb() => mounted ? setState(() {}) : null;

  @override
  void initState() {
    super.initState();
    Store.I.addListener(_rb);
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
    Store.I.removeListener(_rb);
    _t?.cancel();
    _pc.dispose();
    super.dispose();
  }

  void _open(BannerData b) {
    for (var c = 1; c <= 5; c++) {
      final all = classPicks(c);
      final i = all.indexWhere((p) => p.song.title == b.title);
      if (i >= 0) {
        openPlayer(context, 'Class $c', all, i);
        return;
      }
    }
    final all = classPicks(Store.I.cls);
    if (all.isNotEmpty) openPlayer(context, clsName(Store.I.cls), all, all.indexWhere((p) => p.sec == b.sec).clamp(0, all.length - 1).toInt());
  }

  int _clsOf(BannerData b) {
    for (var c = 1; c <= 5; c++) {
      if (classPicks(c).any((p) => p.song.title == b.title)) return c;
    }
    return Store.I.cls;
  }

  static bool _isTelugu(String t) => t.runes.any((c) => c >= 0x0C00 && c <= 0x0C7F);

  /// card లోపలి భాగం — ఎప్పుడూ పెద్ద card సైజులోనే గీస్తాం, బయట mask మాత్రమే మారుతుంది
  Widget _content(int idx, double bigW) {
    final b = kBanners[idx];
    final custom = Store.I.bannerImg['$idx'] as String?;
    final img = Song.ok(custom) ? pathImage(custom!, cacheWidth: 1000) : Image.asset(b.asset, fit: BoxFit.cover, gaplessPlayback: true);
    final title = Store.I.bTitle(idx);
    final te = _isTelugu(title);
    final sub = Store.I.bSub(idx).isNotEmpty ? Store.I.bSub(idx) : 'Class ${_clsOf(b)}  •  ${kSecShort[b.sec]}';
    return SizedBox(
      width: bigW,
      child: Stack(fit: StackFit.expand, children: [
        img,
        // మధ్యలో play గుర్తు
        const Align(
          alignment: Alignment(0, .62),
          child: Icon(Icons.play_arrow_rounded, size: 54, color: Colors.white, shadows: [Shadow(color: Colors.black54, blurRadius: 14)]),
        ),
        // కింద మెత్తని fade — title చక్కగా కనిపించడానికి
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x00000000), Color(0x00000000), Color(0x8C000000), Color(0xE0000000)],
              stops: [0, .52, .80, 1],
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
                style: TextStyle(
                  fontFamily: te ? kRam : null,
                  color: Colors.white,
                  fontSize: te ? 19 : 17,
                  fontWeight: te ? FontWeight.w400 : FontWeight.w700,
                  height: 1.25,
                )),
            const SizedBox(height: 1),
            Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xBFFFFFFF), fontSize: 12.5)),
          ]),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    final on = _on;
    // Echo Music లాంటి banner: మధ్యలో పెద్ద card (~77%), రెండు వైపులా ~9% పక్క cards, మధ్య ~2% gap
    const pad = 0.0;
    final W = w - pad * 2;
    final small = W * .093;
    final gap = W * .022;
    final big = W - small * 2 - gap * 2;
    final h = big * 1.10; // కొంచెం పొడవైన card

    // t = item - page.  t:-2..-1 బయటి నుంచి ఎడమ ముక్కకి, -1..0 ఎడమ→పెద్ద, 0..1 పెద్ద→కుడి, 1..2 కుడి→బయటికి
    final lefts = [-small - gap, 0.0, small + gap, small + gap * 2 + big, W + gap];
    final rights = [-gap, small, small + gap + big, W, W + gap + small];
    double lerpAt(List<double> xs, double t) {
      final u = (t + 2).clamp(0.0, 4.0);
      final i = u.floor().clamp(0, 3);
      final f = u - i;
      return xs[i] + (xs[i + 1] - xs[i]) * f;
    }

    return Column(children: [
      if (on.isNotEmpty)
        SizedBox(
          height: h,
          child: Stack(children: [
            // గీసే భాగం
            Positioned.fill(
              left: pad,
              right: pad,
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
                        borderRadius: BorderRadius.circular(cw < 40 ? 12 : 18),
                        child: Stack(fit: StackFit.expand, children: [
                          OverflowBox(
                            minWidth: big,
                            maxWidth: big,
                            alignment: Alignment.center,
                            child: _content(idx, big),
                          ),
                          // పక్క banners కొంచెం dull గా
                          IgnorePointer(child: ColoredBox(color: Color.fromRGBO(0, 0, 0, .12 * t.abs().clamp(0.0, 1.0)))),
                        ]),
                      ),
                    ));
                  }
                  return Stack(clipBehavior: Clip.none, children: kids);
                },
              ),
            ),
            // swipe + tap కోసం కనిపించని పొర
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
                      final x = d.localPosition.dx - pad;
                      if (x < small + gap / 2) {
                        _pc.previousPage(duration: const Duration(milliseconds: 500), curve: Curves.easeOutCubic);
                        _startTimer();
                      } else if (x > small + gap * 1.5 + big) {
                        _pc.nextPage(duration: const Duration(milliseconds: 500), curve: Curves.easeOutCubic);
                        _startTimer();
                      } else {
                        _open(kBanners[on[((p % on.length) + on.length) % on.length]]);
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

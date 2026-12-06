import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import '../data.dart';
import '../ui.dart';
import 'lists.dart';

class HomeTab extends StatefulWidget {
  const HomeTab({super.key});
  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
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
    final tileW = (w - 28 - 16) / 3.2;
    final recent = [for (final r in Store.I.recent) _pickFromRef(r)].whereType<Pick>().toList();
    return ColoredBox(
      color: C.bg,
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          const BannerCarousel(),
          const SizedBox(height: 14),
          // పైన 1 2 3 4 5 — నొక్కిన తరగతి పాటలే కింద
          ClassPicker(value: Store.I.cls, onChanged: Store.I.setClass),
          const DiamondDivider(),
          // తరగతి మారితే మెత్తగా fade మాత్రమే — కదలిక లేదు
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            switchInCurve: Curves.easeOut,
            switchOutCurve: Curves.easeIn,
            layoutBuilder: (cur, prev) => Stack(alignment: Alignment.topCenter, children: [...prev, if (cur != null) cur]),
            child: Column(
              key: ValueKey(Store.I.cls),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final s in kSecs) ...[
                  RowHeader('Class ${Store.I.cls} - ${kSecShort[s.id]}'),
                  _classRow(context, Store.I.cls, s.id, tileW),
                ],
              ],
            ),
          ),
          if (recent.isNotEmpty) ...[
            const RowHeader('Recently played'),
            _row(context, 'Recently played', recent, tileW),
          ],
          const SizedBox(height: 24),
        ],
      ),
    );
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
        separatorBuilder: (_, __) => const SizedBox(width: 5),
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
      return const Padding(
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
        separatorBuilder: (_, __) => const SizedBox(width: 5),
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

class _BannerCarouselState extends State<BannerCarousel> {
  static const _base = 1000; // అటు ఇటు ఎంతైనా swipe
  final _pc = PageController(viewportFraction: .80, initialPage: _base);
  int _page = _base;
  Timer? _t;

  List<int> get _on => [for (var i = 0; i < kBanners.length; i++) if (Store.I.bannerOn[i]) i];

  void _rb() => mounted ? setState(() {}) : null;

  @override
  void initState() {
    super.initState();
    Store.I.addListener(_rb);
    _t = Timer.periodic(const Duration(seconds: 4), (_) {
      if (_on.length < 2 || !_pc.hasClients) return;
      _pc.nextPage(duration: const Duration(milliseconds: 700), curve: Curves.easeInOutCubic);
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
    if (all.isNotEmpty) openPlayer(context, 'Class ${Store.I.cls}', all, all.indexWhere((p) => p.sec == b.sec).clamp(0, all.length - 1).toInt());
  }

  int _clsOf(BannerData b) {
    for (var c = 1; c <= 5; c++) {
      if (classPicks(c).any((p) => p.song.title == b.title)) return c;
    }
    return Store.I.cls;
  }

  static bool _isTelugu(String t) => t.runes.any((c) => c >= 0x0C00 && c <= 0x0C7F);

  /// చిన్న Play / Subscribe — ఒకే సైజు
  Widget _btn(IconData ic, String label, Color bg, Color fg, VoidCallback onTap) {
    return Pressable(
      onTap: onTap,
      child: Container(
        height: 30,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(ic, size: 16, color: fg),
          const SizedBox(width: 4),
          Text(label, style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w700)),
        ]),
      ),
    );
  }

  Widget _card(int idx, double scale) {
    final b = kBanners[idx];
    final custom = Store.I.bannerImg['$idx'] as String?;
    final img = (custom != null && File(custom).existsSync())
        ? Image.file(File(custom), fit: BoxFit.cover)
        : Image.asset(b.asset, fit: BoxFit.cover);
    final title = Store.I.bTitle(idx);
    final te = _isTelugu(title);
    final sub = Store.I.bSub(idx).isNotEmpty ? Store.I.bSub(idx) : 'Class ${_clsOf(b)}  •  ${kSecShort[b.sec]}';
    return Transform.scale(
      scale: scale,
      child: GestureDetector(
        onTap: () => _open(b),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 5),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            boxShadow: const [BoxShadow(color: Color(0x99000000), blurRadius: 22, offset: Offset(0, 12), spreadRadius: -10)],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Stack(fit: StackFit.expand, children: [
              img,
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x00000000), Color(0x00000000), Color(0xB3000000), Color(0xE6000000)],
                    stops: [0, .5, .82, 1],
                  ),
                ),
              ),
              Positioned(
                left: 12,
                right: 12,
                bottom: 12,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: te ? kRam : null,
                        color: Colors.white,
                        fontSize: te ? 18 : 16.5,
                        fontWeight: te ? FontWeight.w400 : FontWeight.w700,
                        height: 1.25,
                      )),
                  Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xCCFFFFFF), fontSize: 11.5)),
                  const SizedBox(height: 8),
                  Row(children: [
                    _btn(Icons.play_arrow_rounded, 'Play', Colors.white, C.bg, () => _open(b)),
                    const SizedBox(width: 6),
                    _btn(Store.I.subscribed ? Icons.notifications_active_rounded : Icons.notifications_none_rounded,
                        Store.I.subscribed ? 'Subscribed' : 'Subscribe', Store.I.subscribed ? const Color(0xFF5B6475) : C.red, Colors.white, () => Store.I.toggleSub()),
                  ]),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    final top = MediaQuery.of(context).padding.top;
    final on = _on;
    final cardW = w * .80;
    return Column(children: [
      // పై వరుస: మన logo
      Padding(
        padding: EdgeInsets.fromLTRB(16, top + 6, 16, 10),
        child: Row(children: [
          Image.asset('assets/icons/logo_full.png', height: 38, fit: BoxFit.contain),
          const Spacer(),
        ]),
      ),
      if (on.isNotEmpty)
        SizedBox(
          height: cardW / .92,
          child: PageView.builder(
            controller: _pc,
            onPageChanged: (p) => setState(() => _page = p),
            itemBuilder: (_, p) {
              final idx = on[p % on.length];
              return AnimatedBuilder(
                animation: _pc,
                builder: (_, __) {
                  double d = 0;
                  if (_pc.hasClients && _pc.position.haveDimensions) {
                    d = ((_pc.page ?? _page.toDouble()) - p).abs();
                  } else {
                    d = (p - _page).abs().toDouble();
                  }
                  return _card(idx, 1 - (d.clamp(0.0, 1.0) * .08));
                },
              );
            },
          ),
        ),
    ]);
  }
}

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
    final tileW = (w - 28 - 10) / 3;
    final recent = [for (final r in Store.I.recent) _pickFromRef(r)].whereType<Pick>().toList();
    return ColoredBox(
      color: C.bg,
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          const BannerCarousel(),
          if (recent.isNotEmpty) ...[
            const RowHeader('ఇటీవల విన్నవి'),
            _row(context, 'ఇటీవల విన్నవి', recent, tileW),
          ],
          // Class 1 - పాటలు, Class 1 - Rhymes, Class 1 - పద్యాలు ... Class 5
          for (var c = 1; c <= 5; c++)
            for (final s in kSecs) ...[
              RowHeader('Class $c - ${kSecShort[s.id]}', onAll: () => openSec(context, c, s.id)),
              _classRow(context, c, s.id, tileW),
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
        child: Text('ఇంకా పాటలు లేవు — Admin లో జోడించండి', style: TextStyle(color: C.dim, fontSize: 12.5)),
      );
    }
    return SizedBox(
      height: w / kThumbAspect,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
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

/// పైన బ్యానర్లు — దానంతట అదే మారుతాయి
class BannerCarousel extends StatefulWidget {
  const BannerCarousel({super.key});
  @override
  State<BannerCarousel> createState() => _BannerCarouselState();
}

class _BannerCarouselState extends State<BannerCarousel> {
  final _pc = PageController();
  int _i = 0;
  Timer? _t;

  List<int> get _on => [for (var i = 0; i < kBanners.length; i++) if (Store.I.bannerOn[i]) i];

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 5), (_) {
      final n = _on.length;
      if (n < 2 || !_pc.hasClients) return;
      _pc.animateToPage((_i + 1) % n, duration: const Duration(milliseconds: 450), curve: Curves.easeInOutCubic);
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    _pc.dispose();
    super.dispose();
  }

  void _open(BannerData b) {
    // బ్యానర్‌లోని పాట ఏ తరగతిలో ఉన్నా వెతికి నేరుగా player
    for (var c = 1; c <= 5; c++) {
      final all = classPicks(c);
      final i = all.indexWhere((p) => p.song.title == b.title);
      if (i >= 0) {
        openPlayer(context, 'Class $c', all, i);
        return;
      }
    }
    final all = classPicks(1);
    if (all.isNotEmpty) openPlayer(context, 'Class 1', all, all.indexWhere((p) => p.sec == b.sec).clamp(0, all.length - 1).toInt());
  }

  static bool _isTelugu(String t) => t.runes.any((c) => c >= 0x0C00 && c <= 0x0C7F);

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    final on = _on;
    final top = MediaQuery.of(context).padding.top;
    if (on.isEmpty) return Container(color: Colors.black, padding: EdgeInsets.only(top: top), child: const _TopBar());
    if (_i >= on.length) _i = 0;
    final h = w * .92 + top;
    final cur = kBanners[on[_i]];
    final te = _isTelugu(cur.title);
    return SizedBox(
      height: h,
      child: Stack(children: [
        PageView.builder(
          controller: _pc,
          itemCount: on.length,
          onPageChanged: (i) => setState(() => _i = i),
          itemBuilder: (_, k) {
            final idx = on[k];
            final b = kBanners[idx];
            final custom = Store.I.bannerImg['$idx'] as String?;
            final img = (custom != null && File(custom).existsSync())
                ? Image.file(File(custom), fit: BoxFit.cover, alignment: Alignment.topCenter)
                : Image.asset(b.asset, fit: BoxFit.cover, alignment: Alignment.topCenter);
            return GestureDetector(onTap: () => _open(b), child: img);
          },
        ),
        // పైన నలుపు → బ్యానర్‌లోకి మెత్తగా
        IgnorePointer(
          child: Align(
            alignment: Alignment.topCenter,
            child: SizedBox(
              height: top + 130,
              width: double.infinity,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: const [Colors.black, Color(0xCC000000), Color(0x55000000), Color(0x00000000)],
                    stops: [0, top / (top + 130) * .8, top / (top + 130) + .3, 1],
                  ),
                ),
              ),
            ),
          ),
        ),
        // కింద చీకటి → పేరు స్పష్టంగా
        IgnorePointer(
          child: Align(
            alignment: Alignment.bottomCenter,
            child: SizedBox(
              height: h * .55,
              width: double.infinity,
              child: const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x000A0F1E), Color(0x990A0F1E), Color(0xE60A0F1E), C.bg],
                    stops: [0, .45, .8, 1],
                  ),
                ),
              ),
            ),
          ),
        ),
        Positioned(left: 0, right: 0, top: top, child: const _TopBar()),
        Positioned(
          left: 18,
          right: 16,
          bottom: 8,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 350),
              child: Column(
                key: ValueKey(on[_i]),
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(cur.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: te ? 20 : 21,
                        fontWeight: te ? FontWeight.w600 : FontWeight.w700,
                        height: 1.2,
                        shadows: const [Shadow(color: Colors.black54, blurRadius: 12, offset: Offset(0, 2))],
                      )),
                  const SizedBox(height: 2),
                  Text(secOf(cur.sec).name,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xFFB8C0CE), fontSize: 12.5)),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Row(children: [
              Pressable(
                onTap: () => _open(cur),
                child: Container(
                  height: 38,
                  padding: const EdgeInsets.only(left: 16, right: 24),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10)),
                  child: const Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.play_arrow_rounded, size: 20, color: C.bg),
                    SizedBox(width: 5),
                    Text('Play', style: TextStyle(color: C.bg, fontSize: 14.5, fontWeight: FontWeight.w700)),
                  ]),
                ),
              ),
              const Spacer(),
              for (var k = 0; k < on.length; k++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  margin: const EdgeInsets.only(left: 5),
                  width: k == _i ? 16 : 7,
                  height: 7,
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(4), color: k == _i ? C.gold : const Color(0x66FFFFFF)),
                ),
            ]),
          ]),
        ),
      ]),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar();
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(children: [
          Image.asset('assets/icons/logo_full.png', height: 40, fit: BoxFit.contain),
        ]),
      ),
    );
  }
}

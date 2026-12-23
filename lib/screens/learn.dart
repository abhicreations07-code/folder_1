import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart' show Drag;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:share_plus/share_plus.dart';
import 'package:pdfx/pdfx.dart';
import 'package:video_player/video_player.dart';

import '../cloud.dart';
import '../data.dart';
import '../ui.dart';
import 'lists.dart';
import 'extras.dart';
import 'home.dart';
import 'lessons_admin.dart';
import 'together.dart';

// ═════════════════════ మొదటి page: Audio + Class 1–5 (3D carousel) ═════════════════════

const kHubAssets = ['assets/banners/b1.jpg', 'assets/banners/b2.jpg', 'assets/banners/b3.jpg', 'assets/banners/b4.jpg'];
const kHubRoute = 'hub';
const kClassRoute = 'class';

Route classRoute(int cls) => MaterialPageRoute(settings: const RouteSettings(name: kClassRoute), builder: (_) => ClassHome(cls: cls));

class HubPage extends StatefulWidget {
  const HubPage({super.key});
  @override
  State<HubPage> createState() => _HubPageState();
}

class _HubPageState extends State<HubPage> {
  static const _imgs = kHubAssets;
  final ValueNotifier<int> _cur = ValueNotifier(0); // ముందున్న card (0 = Audio, 1–5 = Class)

  @override
  void initState() {
    super.initState();
    // అన్ని పాఠాల thumbnails, boxes బొమ్మలు ముందే — ఎక్కడ swipe చేసినా ఆలస్యం లేకుండా
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      for (final a in _imgs) {
        precacheImage(AssetImage(a), context);
      }
      warmAllThumbs(context);
      _warmHub();
    });
    Store.I.addListener(_warm);
  }

  void _warm() {
    if (!mounted) return;
    warmAllThumbs(context); // catalog ఆలస్యంగా వచ్చినా
    _warmHub();
    setState(() {}); // Admin కొత్త box బొమ్మ పెడితే వెంటనే
  }

  void _warmHub() {
    for (final u in Store.I.hubImg.values) {
      warmImage(context, u, width: 1000);
    }
  }

  @override
  void dispose() {
    Store.I.removeListener(_warm);
    _cur.dispose();
    super.dispose();
  }

  void _open(int i) {
    if (i == 0) {
      Navigator.pop(context); // Audio = చిన్నారి పాటల app
      return;
    }
    Navigator.push(context, classRoute(i));
  }


  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final vis = [for (var i = 0; i < 6; i++) if (Store.I.shown('hub$i')) i];
    final learn = [for (final g in kLearnMore) if (Store.I.shown(g)) g];
    final mq = MediaQuery.of(context);
    // banner: screen వెడల్పులో 349/412, ratio 349 × 442 — అన్ని phones లో ఒకే ఆకారం
    final deckH = size.width * _Deck.kW * _Deck.kRatio;
    final tileH = (size.width - 32 - 12) / 4 * 650 / 600 + 30;
    final used = 20 + 54 + 22 + deckH + (learn.isEmpty ? 0 : 28 + 28 + 14 + tileH) + 24;
    // పొడవైన phone లో మిగిలిన చోటు సమానంగా పంచి
    final extra = (size.height - mq.padding.top - mq.padding.bottom - used).clamp(0.0, 160.0);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) SystemNavigator.pop(); // ఇక్కడ back నొక్కితే app మూసివేయి
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: const SystemUiOverlayStyle(statusBarColor: Colors.transparent, statusBarIconBrightness: Brightness.light, systemNavigationBarColor: Color(0xFF010207), systemNavigationBarDividerColor: Color(0xFF010207)),
        // gradient screen మొత్తం — కింద navigation bar వెనుక వరకు, ఎక్కడా cut లేకుండా
        child: DecoratedBox(
          decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF0A1440), Color(0xFF060C24), Color(0xFF020510), Color(0xFF010207)], stops: [0, .42, .7, 1])),
          child: Scaffold(
          backgroundColor: Colors.transparent,
          body: Stack(children: [
            // ముందున్న card బొమ్మ రంగు — వెనుక మెత్తగా
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: size.height * .74,
              child: RepaintBoundary(
                child: ValueListenableBuilder<int>(
                  valueListenable: _cur,
                  builder: (_, i, __) => AnimatedSwitcher(
                    duration: const Duration(milliseconds: 600),
                    layoutBuilder: (cur, prev) => Stack(fit: StackFit.expand, children: [...prev, if (cur != null) cur]),
                    child: _Glow(key: ValueKey('$i|${Store.I.hubImg['$i']}'), image: _hubImage(i)),
                  ),
                ),
              ),
            ),
            // పైభాగం కొంచెం light గా
            const Positioned(left: -80, right: -80, top: -140, height: 420, child: DecoratedBox(decoration: BoxDecoration(gradient: RadialGradient(colors: [Color(0x283A4F8F), Color(0x003A4F8F)])))),
            const Positioned.fill(child: CustomPaint(painter: _Stars())),
            SafeArea(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                // Instagram లాంటి రంగుల round లో Chinnari logo, పక్కన రెండు lines
                Padding(
                  padding: EdgeInsets.fromLTRB(16, 20 + extra * .25, 16, 0),
                  child: Row(children: [
                    Container(
                      width: 52,
                      height: 52,
                      padding: const EdgeInsets.all(2.5),
                      decoration: const BoxDecoration(shape: BoxShape.circle, gradient: SweepGradient(colors: [Color(0xFFFEDA75), Color(0xFFFA7E1E), Color(0xFFD62976), Color(0xFF962FBF), Color(0xFF4F5BD5), Color(0xFFFEDA75)])),
                      child: Container(
                        padding: const EdgeInsets.all(2.5),
                        decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF0C1226)),
                        child: Container(
                          decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white),
                          alignment: Alignment.center,
                          child: Image.asset('assets/icons/logo_full.png', width: 35, errorBuilder: (_, __, ___) => const SizedBox.shrink()),
                        ),
                      ),
                    ),
                    const SizedBox(width: 11),
                    const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('What shall we', style: TextStyle(color: Color(0xFFC9D3F2), fontSize: 15, fontWeight: FontWeight.w400, height: 1.2, letterSpacing: -.3)),
                      Text('learn today?', style: TextStyle(color: Colors.white, fontSize: 19.5, fontWeight: FontWeight.w800, height: 1.2, letterSpacing: -.3)),
                    ]),
                  ]),
                ),
                SizedBox(height: 22 + extra * .1),
                if (vis.isNotEmpty) _Deck(key: ValueKey(vis.join(',')), items: vis, height: deckH, onOpen: _open, onCur: (i) => _cur.value = i),
                // మంచి మాటలు, GK, Spoken, Tables — banner కింద
                if (learn.isNotEmpty) ...[
                  SizedBox(height: 28 + extra * .1),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 17),
                    child: SizedBox(
                      height: 28,
                      child: Text('Learn More', maxLines: 1, style: TextStyle(color: Color(0xFFEDF0FA), fontSize: 18, fontWeight: FontWeight.w600, height: 1.4)),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      for (var k = 0; k < 4; k++) ...[
                        if (k > 0) const SizedBox(width: 4),
                        // ఆపినవి రావు — మిగతావి ఎడమ నుంచి, అదే size లో
                        Expanded(child: k < learn.length ? _LearnTile(i: 6 + kLearnMore.indexOf(learn[k]), grp: learn[k]) : const SizedBox.shrink()),
                      ],
                    ]),
                  ),
                ],
                const SizedBox(height: 24),
              ]),
              ),
            ),
          ]),
        ),
        ),
      ),
    );
  }
}

/// మొదటి page బొమ్మ: Admin పెట్టినది, లేకపోతే app లోనిది
ImageProvider _hubImage(int i) {
  final u = Store.I.hubImg['$i'];
  return u != null ? imgProvider(u, width: 1000) : AssetImage(kHubAssets[i % kHubAssets.length]);
}

/// వెనుక మెత్తని రంగు — ముందున్న card బొమ్మ నుంచే
class _Glow extends StatelessWidget {
  final ImageProvider image;
  const _Glow({super.key, required this.image});
  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
        ClipRect(
          child: ImageFiltered(
            imageFilter: ui.ImageFilter.blur(sigmaX: 50, sigmaY: 50, tileMode: TileMode.clamp),
            child: Opacity(opacity: .5, child: Image(image: image, fit: BoxFit.cover, gaplessPlayback: true, errorBuilder: (_, __, ___) => const SizedBox.shrink())),
          ),
        ),
        const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xA60A1440), Color(0x99081034), Color(0xFF020510)], stops: [0, .5, .95]))),
      ]);
}

/// పేర్చిన banners: ముందు పెద్ద card, కుడివైపు వెనుక రెండు cards అంచులు, ఎడమవైపు ముందటి card అంచు.
/// పక్కకి swipe చేస్తే ముందు card జరిగి, వెనుకది ముందుకు వస్తుంది.
class _Deck extends StatefulWidget {
  static const kW = 349 / 412; // screen వెడల్పులో card వెడల్పు
  static const kRatio = 442 / 349; // ఎత్తు / వెడల్పు
  final List<int> items;
  final double height;
  final ValueChanged<int> onOpen, onCur;
  const _Deck({super.key, required this.items, required this.height, required this.onOpen, required this.onCur});
  @override
  State<_Deck> createState() => _DeckState();
}

class _DeckState extends State<_Deck> {
  static const _base = 1000;
  final _pc = PageController(initialPage: _base);

  int _at(int p) => widget.items[(p - _base) % widget.items.length];

  // banners లాగా తనంతట తానే — 4 సెకన్లకి ఒకసారి; వేలితో తాకితే మళ్ళీ మొదటి నుంచి లెక్క
  Timer? _auto;
  void _startAuto() {
    _auto?.cancel();
    _auto = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!mounted || widget.items.length < 2 || !_pc.hasClients) return;
      if (!(ModalRoute.of(context)?.isCurrent ?? true)) return; // వేరే page తెరిచి ఉంటే ఆగు
      _pc.nextPage(duration: const Duration(milliseconds: 650), curve: Curves.easeInOutCubic);
    });
  }

  @override
  void initState() {
    super.initState();
    _startAuto();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onCur(_at(_base));
    });
  }

  @override
  void dispose() {
    _auto?.cancel();
    _pc.dispose();
    super.dispose();
  }

  /// వెనుక cards (e = 1): మధ్య నుంచి మెల్లగా ముదురై, కింద background లో పూర్తిగా కలిసిపోతాయి. e = 0: మామూలుగా
  Widget _fade(double e, Widget child) {
    Color d(double a) => Color.fromRGBO(3, 6, 18, a * e);
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (r) => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Colors.white, Colors.white, Colors.white.withOpacity(1 - e), Colors.white.withOpacity(1 - e)],
        stops: const [0, .78, .99, 1],
      ).createShader(r),
      child: Stack(fit: StackFit.expand, children: [
        child,
        IgnorePointer(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(25 * MediaQuery.of(context).size.width / 412),
            child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [d(0), d(0), d(.3), d(.65), d(.85)], stops: const [0, .55, .75, .9, 1]))),
          ),
        ),
      ]),
    );
  }

  void _go(int d) {
    _startAuto();
    const t = Duration(milliseconds: 420);
    d > 0 ? _pc.nextPage(duration: t, curve: Curves.easeOutCubic) : _pc.previousPage(duration: t, curve: Curves.easeOutCubic);
  }

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    final k = w / 412;
    final cw = w * _Deck.kW, h = widget.height;
    // స్థానాలు: -1 (ఎడమ అంచు), 0 (ముందు), 1, 2 (వెనుక), 3 (పూర్తిగా వెనుక) — కుడి అంచు, పైన gap, సైజు
    final rights = [8 * k, 366 * k, 383 * k, 399 * k, 399 * k];
    final tops = [0.0, 0.0, 12 * k, 23 * k, 30 * k];
    const scales = [1.0, 1.0, .948, .896, .86];
    double at(List<double> xs, double t) {
      final u = (t + 1).clamp(0.0, 4.0);
      final i = u.floor().clamp(0, 3);
      return xs[i] + (xs[i + 1] - xs[i]) * (u - i);
    }

    return SizedBox(
      height: h,
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned.fill(
          child: AnimatedBuilder(
            animation: _pc,
            builder: (_, __) {
              final v = (_pc.hasClients && _pc.position.haveDimensions) ? (_pc.page ?? _base.toDouble()) : _base.toDouble();
              final kids = <Widget>[];
              // వెనుక నుంచి ముందుకు గీస్తాం
              for (var p = v.floor() + 3; p >= v.floor() - 1; p--) {
                final t = p - v;
                if (t >= 3 || t <= -2) continue;
                final sc = at(scales, t);
                // -1 దాటాక ఇంకా ఎడమకి పూర్తిగా బయటికి
                final right = t < -1 ? 8 * k + (t + 1) * 20 * k : at(rights, t);
                kids.add(Positioned(
                  key: ValueKey(p),
                  left: right - cw * sc,
                  top: at(tops, t),
                  width: cw,
                  height: h,
                  child: Transform.scale(
                    scale: sc,
                    alignment: Alignment.topLeft,
                    child: Opacity(
                      opacity: t > 2 ? (3 - t).clamp(0.0, 1.0) : 1,
                      // వెనుక cards: కింది భాగం background లో కలిసిపోతుంది, బటన్లు / పేరు కనిపించవు — ముందుకు వచ్చేకొద్దీ వస్తాయి
                      child: _fade(
                        t > 0 ? t.clamp(0.0, 1.0) : ((-t - .7) / .3).clamp(0.0, 1.0),
                        RepaintBoundary(child: _HubCard(i: _at(p), radius: 25 * k, info: t > 0 ? (1 - t * 1.7).clamp(0.0, 1.0) : 1)),
                      ),
                    ),
                  ),
                ));
              }
              return Stack(clipBehavior: Clip.none, children: kids);
            },
          ),
        ),
        // swipe + tap కోసం కనిపించని పొర
        Positioned.fill(
          child: Listener(
            onPointerDown: (_) => _auto?.cancel(), // వేలు పెట్టి ఉన్నంతసేపు ఆగు
            onPointerUp: (_) => _startAuto(),
            onPointerCancel: (_) => _startAuto(),
            child: PageView.builder(
            controller: _pc,
            physics: const PageScrollPhysics(parent: ClampingScrollPhysics()),
            onPageChanged: (p) => widget.onCur(_at(p)),
            itemBuilder: (_, p) => GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (d) {
                final x = d.localPosition.dx;
                if (x < 12 * k) {
                  _go(-1);
                } else if (x > 366 * k) {
                  _go(1);
                } else {
                  widget.onOpen(_at(p));
                }
              },
              child: const SizedBox.expand(),
            ),
          ),
          ),
        ),
      ]),
    );
  }
}

class _HubCard extends StatelessWidget {
  final int i; // 0 = Audio, 1–5 = Class
  final double radius;
  final double info; // పేరు, బటన్లు ఎంత కనిపించాలి (ముందు card = 1, వెనుకవి = 0)
  const _HubCard({required this.i, required this.radius, this.info = 1});

  Widget _glass(Widget child, {double? width}) => Container(
        width: width,
        height: 46,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(15),
          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1C1C1C), Color(0xFF38393B)]),
          border: Border.all(color: const Color(0x42FFFFFF)),
        ),
        child: child,
      );

  @override
  Widget build(BuildContext context) {
    final own = Store.I.hubImg['$i'] != null; // Admin పెట్టిన బొమ్మ — card మొత్తం నిండుతుంది
    return Container(
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(radius), boxShadow: const [BoxShadow(color: Color(0x8C000000), blurRadius: 16, spreadRadius: -4, offset: Offset(5, 0))]),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: ColoredBox(
          color: const Color(0xFF000000),
          child: Stack(fit: StackFit.expand, children: [
            Image(image: _hubImage(i), fit: own ? BoxFit.cover : BoxFit.fitWidth, alignment: Alignment.topCenter, gaplessPlayback: true, filterQuality: FilterQuality.medium, errorBuilder: (_, __, ___) => const SizedBox.shrink()),
            // కింద నుంచి పైకి మెల్లమెల్లగా తగ్గే fade — ఎక్కడా ఒకేచోట మందంగా, గీతలా ఉండదు
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x00000000), Color(0x04000000), Color(0x15000000), Color(0x32000000), Color(0x59000000), Color(0x85000000), Color(0xB2000000), Color(0xD9000000), Color(0xF5000000), Color(0xFF000000)],
                  stops: [.28, .34, .40, .46, .52, .58, .64, .70, .76, .82],
                ),
              ),
            ),
            Positioned(
              left: 14,
              right: 14,
              bottom: 13,
              child: Opacity(opacity: info, child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(i == 0 ? 'పాటలు' : '${i}వ తరగతి', maxLines: 1, style: const TextStyle(fontFamily: kRam, color: Colors.white, fontSize: 29, fontWeight: FontWeight.w400, height: 1.35, shadows: [Shadow(color: Colors.black54, blurRadius: 8)])),
                const SizedBox(height: 3),
                Text(i == 0 ? 'Songs  •  Rhymes  •  Padyalu' : 'Songs  •  Lessons  •  Stories', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xFFB9BDCB), fontSize: 13.5, fontWeight: FontWeight.w500, height: 1.4)),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(
                    child: _glass(Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Icon(i == 0 ? Icons.headphones_rounded : Icons.auto_stories_rounded, color: Colors.white, size: 21),
                      const SizedBox(width: 9),
                      Text(i == 0 ? 'Listen Now' : 'Start Learning', maxLines: 1, style: const TextStyle(color: Colors.white, fontSize: 15.5, fontWeight: FontWeight.w600)),
                    ])),
                  ),
                  const SizedBox(width: 9),
                  _glass(const Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 22), width: 46),
                ]),
              ])),
            ),
          ]),
        ),
      ),
    );
  }
}

class _Stars extends CustomPainter {
  const _Stars();
  static const _pts = [(.1, .07), (.79, .11), (.24, .26), (.87, .3), (.53, .05), (.16, .9), (.84, .85), (.62, .72), (.33, .62), (.93, .55)];
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()..color = const Color(0x88FFFFFF);
    for (final (x, y) in _pts) {
      c.drawCircle(Offset(x * s.width, y * s.height), 1.1, p);
    }
  }

  @override
  bool shouldRepaint(_) => false;
}

// ═════════════════════ తరగతి home — కింద navigation ═════════════════════

class ClassHome extends StatefulWidget {
  final int cls;
  const ClassHome({super.key, required this.cls});
  static _ClassHomeState? current;
  @override
  State<ClassHome> createState() => _ClassHomeState();
}

class _ClassHomeState extends State<ClassHome> {
  int tab = 0;

  @override
  void initState() {
    super.initState();
    ClassHome.current = this;
    // ఈ తరగతి పాఠాల thumbnails ముందే — box తెరవగానే వెంటనే కనిపిస్తాయి
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      for (final l in Store.I.lessons.values) {
        if (l.cls == widget.cls && Lesson.isSrc(l.thumb)) warmImage(context, l.thumb, width: l.grp == 'bn' ? 1000 : 400);
      }
    });
  }

  @override
  void dispose() {
    if (ClassHome.current == this) ClassHome.current = null;
    super.dispose();
  }

  void setTab(int i) => setState(() => tab = i);

  @override
  Widget build(BuildContext context) {
    final cls = widget.cls;
    final body = switch (tab) {
      1 => _ReelsTab(cls: cls),
      2 => _FavTab(cls: cls),
      3 => const ProfilePage(),
      4 => LessonsAdmin(cls: cls),
      _ => _ClassMain(cls: cls),
    };
    return PopScope(
      canPop: tab == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setTab(0);
      },
      child: Scaffold(
        body: body,
        bottomNavigationBar: ClassNavBar(current: tab, onTap: setTab, dark: tab == 1),
      ),
    );
  }
}

/// తరగతి కింద navigation: Home · Reels · Favourites · Profile (· Admin)
class ClassNavBar extends StatelessWidget {
  final int current;
  final ValueChanged<int>? onTap;
  final bool dark; // reels లో — YouTube Shorts లాగా నల్లని bar
  const ClassNavBar({super.key, this.current = -1, this.onTap, this.dark = false});

  static const _items = [
    (Icons.home_outlined, Icons.home_rounded, 'Home'),
    (Icons.video_library_outlined, Icons.video_library_rounded, 'Reels'),
    (Icons.favorite_border_rounded, Icons.favorite_rounded, 'Favourites'),
    (Icons.person_outline_rounded, Icons.person_rounded, 'Profile'),
    (Icons.tune_outlined, Icons.tune_rounded, 'Admin'),
  ];

  /// PDF / video పేజీల నుంచి నొక్కితే — తరగతి home కి వెళ్ళి ఆ tab
  static void go(BuildContext context, int i) {
    if (ClassHome.current == null) {
      // మొదటి page నుంచి తెరిచిన మంచి మాటలు / GK / Tables లో — Home = మొదటి page
      final nav = Navigator.of(context);
      nav.popUntil((r) => r.settings.name == kHubRoute || r.isFirst);
      if (i > 0) nav.push(slideRoute(_OutsideTab(i)));
      return;
    }
    Navigator.of(context).popUntil((r) => r.settings.name == kClassRoute || r.isFirst);
    ClassHome.current?.setTab(i);
  }

  @override
  Widget build(BuildContext context) {
    final n = Cloud.admin ? 5 : 4;
    if (dark) {
      // Reels కింద bar: నీలం కలిసిన నలుపు, తెల్లని icons, pill లేదు, అదే size
      return Container(
        color: kReelBar,
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 60,
            child: Row(children: [
              for (var i = 0; i < n; i++)
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onTap != null ? onTap!(i) : go(context, i),
                    // ఎర్ర గీత నుంచి కింద వరకు సరిగ్గా మధ్యలో
                    child: Padding(padding: const EdgeInsets.only(bottom: 11), child: Center(child: Icon(current == i ? _items[i].$2 : _items[i].$1, size: 27, color: Colors.white))),
                  ),
                ),
            ]),
          ),
        ),
      );
    }
    final hi = C.light ? C.deepBlue : Colors.white;
    return Container(
      decoration: BoxDecoration(color: C.light ? Colors.white : C.nav, border: Border(top: BorderSide(color: C.light ? const Color(0xFFE6EAF3) : const Color(0x14FFFFFF)))),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 62,
          child: Row(children: [
            for (var i = 0; i < n; i++)
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onTap != null ? onTap!(i) : go(context, i),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                      decoration: BoxDecoration(color: current == i ? const Color(0x264C7BEA) : Colors.transparent, borderRadius: BorderRadius.circular(14)),
                      child: Icon(current == i ? _items[i].$2 : _items[i].$1, size: 22, color: current == i ? hi : C.sub),
                    ),
                    const SizedBox(height: 3),
                    Text(_items[i].$3, style: TextStyle(color: current == i ? hi : C.sub, fontSize: 10.5, fontWeight: current == i ? FontWeight.w600 : FontWeight.w400)),
                  ]),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}

class _ClassMain extends StatelessWidget {
  final int cls;
  const _ClassMain({required this.cls});

  void _switch(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: C.card,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Choose class', style: TextStyle(color: C.text, fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            Row(children: [
              for (var c = 1; c <= 5; c++)
                Expanded(
                  child: GestureDetector(
                    onTap: () {
                      Navigator.pop(ctx);
                      if (c != cls) Navigator.of(context).pushReplacement(classRoute(c));
                    },
                    child: Container(
                      height: 54,
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        gradient: c == cls ? const LinearGradient(colors: [Color(0xFF4C7BEA), Color(0xFF2B55C4)]) : null,
                        color: c == cls ? null : C.card2,
                      ),
                      child: Text('$c', style: TextStyle(color: c == cls ? Colors.white : C.text, fontSize: 18, fontWeight: FontWeight.w700)),
                    ),
                  ),
                ),
            ]),
            const SizedBox(height: 10),
            // App మొదటి page (Audio + Class 1–5 boxes) కి
            GestureDetector(
              onTap: () {
                Navigator.pop(ctx);
                Navigator.of(context).popUntil((r) => r.settings.name == kHubRoute || r.isFirst);
              },
              child: Container(
                height: 50,
                margin: const EdgeInsets.symmetric(horizontal: 3),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), color: C.card2, border: Border.all(color: const Color(0x334C7BEA))),
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(Icons.home_rounded, color: C.text, size: 20),
                  const SizedBox(width: 8),
                  Text('App Home', style: TextStyle(color: C.text, fontSize: 15, fontWeight: FontWeight.w700)),
                ]),
              ),
            ),
            const SizedBox(height: 8),
          ]),
        ),
      ),
    );
  }

  Widget _circle(IconData ic, VoidCallback f) => GestureDetector(
        onTap: f,
        child: Container(
          width: 34,
          height: 34,
          margin: const EdgeInsets.only(left: 6),
          decoration: BoxDecoration(shape: BoxShape.circle, color: C.light ? Colors.white : const Color(0x14FFFFFF), boxShadow: C.light ? const [BoxShadow(color: Color(0x141B2A55), blurRadius: 8)] : null),
          child: Icon(ic, size: 17, color: C.text),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    // కొలతలన్నీ screen వెడల్పులో భాగాలు (1080 లో: పక్కల 33, మధ్య gap 11, 2 boxes వరుసలో box 502) — అన్ని phones లో, అన్ని వరుసల్లో ఒకేలా
    final side = w * 33 / 1080, gap = w * 11 / 1080;
    final boxW = (w - side * 2 - gap * 2) / 3;
    void open(String grp, Subj s) => Navigator.push(context, slideRoute(LessonsPage(cls: cls, grp: grp, subj: s)));
    Widget box(String grp, Subj s, {double ratio = 7 / 10}) => _SubjBox(ratio: ratio, img: Store.I.hubImg['c$cls|$grp|${s.id}'], s: s, count: Store.I.lessonsOf(cls, grp, s.id).where((l) => l.ready || grp == 'wb').length, onTap: () => open(grp, s));
    Widget grid(String grp) {
      final subs = kGroups[grp]!;
      return Padding(
        padding: EdgeInsets.symmetric(horizontal: side),
        child: Wrap(spacing: gap, runSpacing: gap, children: [for (final s in subs) SizedBox(width: boxW, child: box(grp, s))]),
      );
    }

    // 2 పెద్ద boxes పూర్తిగా, 3వది కుడివైపు కొద్దిగా మాత్రమే
    Widget big2(String grp) {
      final subs = kGroups[grp]!;
      final bw = w * 502 / 1080; // box 3:4
      return SizedBox(
        height: bw / .75,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: EdgeInsets.symmetric(horizontal: side),
          itemCount: subs.length,
          separatorBuilder: (_, __) => SizedBox(width: gap),
          itemBuilder: (_, i) => SizedBox(width: bw, child: box(grp, subs[i], ratio: .75)),
        ),
      );
    }

    Widget slide(String grp) {
      final subs = kGroups[grp]!;
      return SizedBox(
        height: boxW * 10 / 7,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: EdgeInsets.symmetric(horizontal: side),
          itemCount: subs.length,
          separatorBuilder: (_, __) => SizedBox(width: gap),
          itemBuilder: (_, i) => SizedBox(width: boxW, child: box(grp, subs[i])),
        ),
      );
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: C.light ? SystemUiOverlayStyle.dark.copyWith(statusBarColor: Colors.transparent) : SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent),
      child: ListenableBuilder(
        listenable: Store.I,
        // పైన Class N వరుస అక్కడే ఆగి ఉంటుంది (Audio home లో Chinnari లాగా) — కింద ఉన్నవి మాత్రమే scroll
        builder: (context, _) => Column(children: [
          Container(
            color: C.bg,
            padding: EdgeInsets.fromLTRB(16, MediaQuery.of(context).padding.top + 6, 12, 0),
            height: MediaQuery.of(context).padding.top + 58,
            child: Row(children: [
              Expanded(child: Text('Class-$cls', style: TextStyle(color: C.text, fontSize: 26, fontWeight: FontWeight.w800, letterSpacing: -.4))),
              _circle(Icons.history_rounded, () => Navigator.push(context, slideRoute(const LessonHistoryPage()))),
              _circle(Icons.group_rounded, () => Navigator.push(context, slideRoute(const TogetherPage()))),
              _circle(Icons.home_rounded, () => Navigator.of(context).popUntil((r) => r.settings.name == kHubRoute || r.isFirst)),
              GestureDetector(
                onTap: () => _switch(context),
                child: Container(
                  margin: const EdgeInsets.only(left: 6),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), color: C.light ? Colors.white : const Color(0x14FFFFFF)), // రంగు లేదు — పక్క icons లాగే
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Text('Class $cls', style: TextStyle(color: C.text, fontSize: 12, fontWeight: FontWeight.w600)),
                    Icon(Icons.keyboard_arrow_down_rounded, color: C.text, size: 16),
                  ]),
                ),
              ),
            ]),
          ),
          Expanded(
            child: ListView(padding: const EdgeInsets.only(top: 10, bottom: 24), children: [
          if (Store.I.shown('c$cls|bn')) ClassBanners(cls: cls),
          if (Store.I.shown('c$cls|rd')) ...[
            const _ClassHead('Readiness', lead: RedPlay()),
            grid('rd'),
          ],
          if (Store.I.shown('c$cls|sub')) ...[
            const _ClassHead('Subjects'),
            big2('sub'),
          ],
          if (cls >= 3 && Store.I.shown('c$cls|wb')) ...[
            const _ClassHead('Work Books'),
            slide('wb'),
          ],
          if (Store.I.shown('c$cls|ss')) ...[
            const _ClassHead('Songs & Stories'),
            slide('ss'),
          ],
          if (Store.I.shown('c$cls|lib')) ...[
            const _ClassHead('Library'),
            slide('lib'),
          ],
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Class page వరుస పేరు — అన్ని వరుసలకీ ఒకే అక్షరాల సైజు, bold, పైన / కింద ఒకే gap
class _ClassHead extends StatelessWidget {
  final String title;
  final Widget? lead;
  const _ClassHead(this.title, {this.lead});
  @override
  Widget build(BuildContext context) {
    final k = MediaQuery.of(context).size.width / 412;
    return Padding(
      padding: EdgeInsets.fromLTRB(412 * k * 33 / 1080, 31 * k, 12, 10 * k),
      child: Row(children: [
        if (lead != null) ...[lead!, const SizedBox(width: 8)],
        Expanded(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: C.light ? C.head : const Color(0xFFE3E6F1), fontSize: 18.7 * k, fontWeight: FontWeight.w600, height: 1.2))),
      ]),
    );
  }
}

/// Reels tab — ఈ తరగతి videos అన్నీ
class _ReelsTab extends StatelessWidget {
  final int cls;
  const _ReelsTab({required this.cls});
  @override
  Widget build(BuildContext context) {
    final vids = Store.I.lessons.values.where((l) => l.cls == cls && l.grp != 'bn' && l.hasVideo).toList()..sort((a, b) => a.order.compareTo(b.order));
    if (vids.isEmpty) return Center(child: Text('Videos త్వరలో వస్తాయి', style: TextStyle(color: C.sub)));
    return VideoReels(items: vids, start: 0, embedded: true);
  }
}

/// Favourites — like చేసిన పాఠాలు
class _FavTab extends StatelessWidget {
  final int cls;
  const _FavTab({required this.cls});
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Store.I,
      builder: (context, _) {
        final list = [for (final r in Store.I.likes) if (r.startsWith('L|') && Store.I.lessons[r.substring(2)] != null) Store.I.lessons[r.substring(2)]!];
        return _LessonGrid(title: 'Favourites', items: list, empty: 'Like చేసిన videos ఇక్కడ వస్తాయి', back: false);
      },
    );
  }
}

/// చూసిన పాఠాలు
class LessonHistoryPage extends StatelessWidget {
  const LessonHistoryPage({super.key});
  @override
  Widget build(BuildContext context) {
    final list = [for (final r in Store.I.recent) if (r.startsWith('L|') && Store.I.lessons[r.substring(2)] != null) Store.I.lessons[r.substring(2)]!];
    return Scaffold(body: _LessonGrid(title: 'History', items: list, empty: 'చూసిన videos, PDF లు ఇక్కడ వస్తాయి', back: true), bottomNavigationBar: const ClassNavBar());
  }
}

class _LessonGrid extends StatelessWidget {
  final String title, empty;
  final List<Lesson> items;
  final bool back;
  const _LessonGrid({required this.title, required this.items, required this.empty, required this.back});
  @override
  Widget build(BuildContext context) {
    return Column(children: [
      PageHead(title, back: back),
      Expanded(
        child: items.isEmpty
            ? Center(child: Text(empty, textAlign: TextAlign.center, style: TextStyle(color: C.sub)))
            : GridView.builder(
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, mainAxisSpacing: 5, crossAxisSpacing: 5, childAspectRatio: 7 / 10),
                itemCount: items.length,
                itemBuilder: (_, i) => _LessonTile(l: items[i], color: kPalOrder[i % kPalOrder.length], onTap: () => openLesson(context, items, i)),
              ),
      ),
    ]);
  }
}

class _SubjBox extends StatelessWidget {
  final Subj s;
  final int count;
  final VoidCallback onTap;
  final String? img; // Admin upload చేసిన బొమ్మ (700×1000)
  final double ratio;
  const _SubjBox({required this.s, required this.count, required this.onTap, this.img, this.ratio = 7 / 10});
  @override
  Widget build(BuildContext context) {
    final g = kPal[s.color] ?? kPal['teal']!;
    return GestureDetector(
      onTap: onTap,
      child: AspectRatio(
        aspectRatio: ratio,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(kRadius),
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: g),
            boxShadow: C.light ? const [BoxShadow(color: Color(0x1F1B2A55), blurRadius: 14, offset: Offset(0, 6))] : null,
          ),
          child: img != null
              ? ClipRRect(borderRadius: BorderRadius.circular(kRadius), child: SizedBox.expand(child: pathImage(img!, cacheWidth: 500, fade: false)))
              : Stack(children: [
            Center(child: Padding(padding: const EdgeInsets.only(bottom: 20), child: Text(s.emoji, style: const TextStyle(fontSize: 36)))),
            Positioned(left: 4, right: 4, bottom: 10, child: Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600))),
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
  final bool embedded; // Tables page లోపల — appBar లేకుండా grid మాత్రమే
  const LessonsPage({super.key, required this.cls, required this.grp, required this.subj, this.embedded = false});

  @override
  Widget build(BuildContext context) {
    final title = grp == 'sub' || grp == 'ws' || cls == 0 ? subj.name : grp == 'wb' ? '${subj.name} Work Book' : '${kGrpNames[grp]} · ${subj.name}';
    final body = ListenableBuilder(
        listenable: Store.I,
        builder: (context, _) {
          final items = Store.I.lessonsOf(cls, grp, subj.id).where((l) => l.ready || grp == 'wb' || grp == 'tb').toList();
          // PDFs ముందే phone లోకి — నొక్కగానే వెంటనే తెరుచుకుంటాయి; మొదటి video కూడా
          for (final l in items.take(8)) {
            MediaCache.warm(l.pdf);
          }
          for (final l in items.take(2)) {
            MediaCache.warm(l.video);
          }
          if (items.isEmpty) {
            return Center(child: Text('త్వరలో వస్తాయి', style: TextStyle(color: C.sub, fontSize: 15)));
          }
          return GridView.builder(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 30),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, mainAxisSpacing: 5, crossAxisSpacing: 5, childAspectRatio: 7 / 10),
            itemCount: items.length,
            itemBuilder: (_, i) => _LessonTile(
              l: items[i],
              color: subj.color,
              // Work Book lesson నొక్కితే దాని worksheets; worksheet నొక్కితే PDF
              onTap: grp == 'tb' && !items[i].ready
                  ? () => toast(context, 'త్వరలో వస్తుంది')
                  : grp == 'tb' && subj.id == 'au'
                  // Tables Audio — పాటల లాగే player లో (Music Flow తో)
                  ? () => openPlayer(context, 'Tables', [
                        for (final x in items)
                          Pick(0, 'tb', Song(id: x.id, title: x.title, subtitle: 'Tables', media: x.video, thumb: x.thumb, cover: x.thumb, reel: x.thumb, color: subj.color)),
                      ], i)
                  : grp == 'wb'
                  ? () => Navigator.push(context, slideRoute(LessonsPage(cls: cls, grp: 'ws', subj: Subj(items[i].id, items[i].title, '📝', subj.color))))
                  : () => openLesson(context, items, i),
            ),
          );
        },
    );
    if (embedded) return body;
    return Scaffold(appBar: PageHead(title), bottomNavigationBar: const ClassNavBar(), body: body);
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
    final hasImg = Lesson.isSrc(l.thumb);
    return GestureDetector(
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(kRadius),
        child: hasImg
            // upload చేసిన బొమ్మ మీద ఏమీ రాదు
            ? pathImage(l.thumb!, cacheWidth: 400, fade: false)
            : Container(
                decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: g)),
                padding: const EdgeInsets.all(8),
                alignment: Alignment.center,
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  // Work Book / worksheet — పేరు మాత్రమే
                  if (l.grp != 'wb' && l.grp != 'ws') ...[
                    Icon(l.hasPdf ? Icons.menu_book_rounded : Icons.play_circle_fill_rounded, color: Colors.white, size: 34),
                    const SizedBox(height: 10),
                  ],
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
  Store.I.played('L|${l.id}'); // History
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
  double? _pct; // download ఎంత అయింది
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
      final PdfDocument d;
      if (widget.url.startsWith('asset:')) {
        d = await PdfDocument.openAsset(widget.url.substring(6));
      } else {
        File f;
        if (Song.isUrl(widget.url)) {
          final ready = MediaCache.path[widget.url];
          if (ready != null && File(ready).existsSync()) {
            f = File(ready);
          } else {
            File? got;
            await for (final r in DefaultCacheManager().getFileStream(widget.url, withProgress: true)) {
              if (r is DownloadProgress) {
                if (mounted && r.totalSize != null && r.totalSize! > 0) setState(() => _pct = r.downloaded / r.totalSize!);
              } else if (r is FileInfo) {
                got = r.file;
              }
            }
            f = got!;
            MediaCache.path[widget.url] = f.path;
          }
        } else {
          f = File(widget.url);
        }
        d = await PdfDocument.openFile(f.path);
      }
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
        bottomNavigationBar: const ClassNavBar(),
        body: Stack(children: [
          if (_err != null)
            Center(child: Text(_err!, style: const TextStyle(color: Colors.white70)))
          else if (_doc == null)
            Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                CircularProgressIndicator(value: _pct, color: Colors.white, strokeWidth: 2.5),
                if (_pct != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text('${(_pct! * 100).round()}%', style: const TextStyle(color: Colors.white70, fontSize: 13))),
              ]),
            )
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
      // round box లేకుండా — arrow మాత్రమే (నీడతో కనిపిస్తుంది)
      child: const SizedBox(
        width: 40,
        height: 40,
        child: Icon(Icons.arrow_back_rounded, color: Colors.white, size: 26, shadows: [Shadow(color: Color(0x99000000), blurRadius: 8)]),
      ),
    );

// ═════════════════════ Videos — reels లాగా పైకి swipe ═════════════════════

class VideoReels extends StatefulWidget {
  final List<Lesson> items;
  final int start;
  final bool embedded; // Reels tab లో — back button, nav bar లేకుండా
  const VideoReels({super.key, required this.items, required this.start, this.embedded = false});

  static _VideoReelsState? _active;
  /// Watch Together: host చెప్పిన video, అదే చోటు
  static final Map<String, (bool, int)> pend = {};

  static Future<bool> applyRemote(String id, bool playing, int pos) async {
    final st = _active;
    if (st == null || !st.mounted) return false;
    final i = st.widget.items.indexWhere((x) => x.id == id);
    if (i < 0) return false;
    pend[id] = (playing, pos);
    if (i != st._cur) {
      st._pc.jumpToPage(i);
    } else {
      st._pages[id]?.currentState?.applyPend();
    }
    return true;
  }

  @override
  State<VideoReels> createState() => _VideoReelsState();
}

class _VideoReelsState extends State<VideoReels> {
  late final PageController _pc = PageController(initialPage: widget.start);
  late int _cur = widget.start;
  final Map<String, GlobalKey<_VideoPageState>> _pages = {};

  @override
  void initState() {
    super.initState();
    VideoReels._active = this;
    Store.I.played('L|${widget.items[widget.start].id}');
    _view(widget.start);
    Cloud.loadViews();
    _warmNext(widget.start);
  }

  // ఎర్ర గీత — video తో పాటు పైకి పోకుండా, కిందే కదలకుండా (YouTube లాగా). ఇప్పటి video కి మాత్రమే.
  double? _seek;
  Drag? _swipe;
  Widget _bar(double bottom) {
    final st = _pages[widget.items[_cur].id]?.currentState;
    final c = st != null && st._ready ? st._v : null;
    Widget bar(VideoPlayerValue? v) {
      final total = v?.duration.inMilliseconds ?? 0;
      return SeekBar(
        value: _seek ?? (total == 0 ? 0.0 : (v!.position.inMilliseconds / total).clamp(0.0, 1.0)),
        thick: 3,
        youtube: true,
        knob: st?._paused ?? false, // user pause చేస్తేనే చిన్న ఎర్ర round
        color: const Color(0xFFFF0033),
        enabled: total > 0,
        onChanged: (x) => setState(() => _seek = x),
        onEnd: (x) async {
          await c?.seekTo(Duration(milliseconds: (total * x).round()));
          if (mounted) setState(() => _seek = null);
          st?._pub();
        },
      );
    }

    return Positioned(
      left: 0,
      right: 0,
      bottom: bottom,
      // గీత మీద వేలు పెట్టి పైకి swipe చేసినా video మారాలి
      child: GestureDetector(
        onVerticalDragStart: (d) => _swipe = _pc.position.drag(d, () => _swipe = null),
        onVerticalDragUpdate: (d) => _swipe?.update(d),
        onVerticalDragEnd: (d) => _swipe?.end(d),
        onVerticalDragCancel: () => _swipe?.cancel(),
        child: c == null ? bar(null) : ValueListenableBuilder<VideoPlayerValue>(valueListenable: c, builder: (_, v, __) => bar(v)),
      ),
    );
  }

  // ఒకే video కి ఒక్కసారే view (ఈ screen లో)
  final Set<String> _viewed = {};
  void _view(int i) {
    final l = widget.items[i];
    if (l.demo || !_viewed.add(l.id)) return;
    Cloud.addView(l.id);
  }

  // తర్వాతి video ముందే phone లోకి — swipe చేయగానే YouTube లాగా వెంటనే play
  void _warmNext(int i) {
    for (var j = i - 1; j <= i + 2; j++) {
      if (j >= 0 && j < widget.items.length) MediaCache.check(widget.items[j].video);
    }
    Future.delayed(const Duration(milliseconds: 1500), () {
      if (!mounted || _cur != i) return;
      if (i + 1 < widget.items.length) MediaCache.warm(widget.items[i + 1].video);
    });
  }

  @override
  void dispose() {
    if (VideoReels._active == this) VideoReels._active = null;
    _pc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(statusBarColor: Colors.transparent, statusBarIconBrightness: Brightness.light, systemNavigationBarColor: kReelBar, systemNavigationBarDividerColor: kReelBar),
      child: Scaffold(
        backgroundColor: kReelBar,
        bottomNavigationBar: widget.embedded ? null : const ClassNavBar(dark: true),
        body: Stack(children: [
          // పైన time line (status bar) కింద నుంచి మొదలు
          Padding(padding: EdgeInsets.only(top: top), child: PageView.builder(
            controller: _pc,
            scrollDirection: Axis.vertical,
            physics: const ReelPhysics(parent: ClampingScrollPhysics()),
            allowImplicitScrolling: true,
            itemCount: widget.items.length,
            onPageChanged: (i) {
              setState(() {
                _cur = i;
                _seek = null;
              });
              _warmNext(i);
              _view(i);
              Store.I.played('L|${widget.items[i].id}');
              for (final j in [i + 1, i + 2]) {
                if (j < widget.items.length && Lesson.isSrc(widget.items[j].thumb)) warmImage(context, widget.items[j].thumb, width: 300);
              }
            },
            itemBuilder: (_, i) => _VideoPage(
              key: _pages.putIfAbsent(widget.items[i].id, () => GlobalKey<_VideoPageState>()),
              l: widget.items[i],
              active: i == _cur,
              last: i == widget.items.length - 1,
              onState: () {
                if (mounted && i == _cur) setState(() {}); // కింది గీత కి కొత్త స్థితి
              },
              onDone: () {
                if (i + 1 < widget.items.length) _pc.nextPage(duration: const Duration(milliseconds: 300), curve: Curves.easeOutCubic);
              },
            ),
          )),
          // పైన నీడ — కదలదు, video ల మధ్య నల్ల పట్టీ రాకుండా
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: top + 110,
            child: const IgnorePointer(child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x80000000), Color(0x00000000)])))),
          ),
          Positioned.fill(child: Builder(builder: (ctx) => Stack(children: [_bar(MediaQuery.of(ctx).padding.bottom)]))),
          if (!widget.embedded) Positioned(top: top + 8, left: 10, child: _backBtn(context)),
        ]),
      ),
    );
  }
}

class _VideoPage extends StatefulWidget {
  final Lesson l;
  final bool active, last;
  final VoidCallback onDone, onState;
  const _VideoPage({super.key, required this.l, required this.active, required this.last, required this.onDone, required this.onState});
  @override
  State<_VideoPage> createState() => _VideoPageState();
}

class _VideoPageState extends State<_VideoPage> {
  VideoPlayerController? _v;
  bool _ready = false, _ended = false;
  bool _paused = false; // user ఆపితేనే ▶ కనిపించాలి — swipe లో కాదు

  void _setPaused(bool v) {
    if (!mounted) return;
    setState(() => _paused = v);
    widget.onState();
  }

  /// Watch Together: host అయితే అందరికీ పంపు
  void _pub() {
    final code = Store.I.room;
    final c = _v;
    if (code == null || !Store.I.roomHost || !widget.active || c == null || !_ready) return;
    Cloud.publish(code, songRef: 'L|${widget.l.id}', playing: c.value.isPlaying, posMs: c.value.position.inMilliseconds);
  }

  /// వినేవాళ్ళు: host చెప్పిన చోటు
  void applyPend() {
    final p = VideoReels.pend.remove(widget.l.id);
    final c = _v;
    if (p == null || c == null) return;
    if (!_ready) {
      VideoReels.pend[widget.l.id] = p;
      return;
    }
    final (playing, pos) = p;
    if ((c.value.position.inMilliseconds - pos).abs() > 700) c.seekTo(Duration(milliseconds: pos));
    playing ? c.play() : c.pause();
    _paused = !playing;
    // build మధ్యలో పిలిచినా సురక్షితంగా
    WidgetsBinding.instance.addPostFrameCallback((_) => _setPaused(!playing));
    WidgetsBinding.instance.scheduleFrame();
  }

  @override
  void initState() {
    super.initState();
    final src = widget.l.video!;
    final hit = MediaCache.path[src];
    final c = src.startsWith('asset:')
        ? VideoPlayerController.asset(src.substring(6))
        : hit != null && File(hit).existsSync()
            ? VideoPlayerController.file(File(hit)) // phone లో ఉంది — వెంటనే play
            : VideoPlayerController.networkUrl(Uri.parse(src));
    _v = c;
    c.initialize().then((_) {
      if (!mounted) return;
      setState(() => _ready = true);
      widget.onState();
      if (VideoReels.pend.containsKey(widget.l.id)) {
        applyPend();
      } else if (widget.active) {
        c.play();
        _pub();
      }
    }).catchError((_) {});
    c.addListener(() {
      final v = c.value;
      if (v.isInitialized && v.duration > Duration.zero && !v.isPlaying && v.position >= v.duration - const Duration(milliseconds: 300) && !_ended) {
        _ended = true;
        if (widget.last) _setPaused(true); // చివరి video అయిపోయింది — మళ్ళీ play కోసం ▶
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
      if (VideoReels.pend.containsKey(widget.l.id)) {
        applyPend();
      } else {
        if (c.value.position > Duration.zero) c.seekTo(Duration.zero); // ఇప్పటికే మొదట్లో ఉంటే ఆగకుండా నేరుగా
        c.play();
        _pub();
      }
    } else if (!widget.active && old.active) {
      c.pause();
      _paused = false;
    }
  }

  @override
  void dispose() {
    _v?.dispose();
    super.dispose();
  }

  String _t(Duration d) => '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  String _fmtViews(int n) {
    if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(n >= 10000000 ? 0 : 1)}M';
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(n >= 10000 ? 0 : 1)}K';
    return '$n';
  }

  String _subtitle(Lesson l) {
    final m = (kGroups[l.grp] ?? const <Subj>[]).where((x) => x.id == l.subj);
    final String? subj = m.isEmpty ? null : m.first.name;
    if (l.cls == 0) return [kGrpNames[l.grp] ?? 'Chinnari', if (subj != null && subj != kGrpNames[l.grp]) subj].join(' · ');
    return ['Class ${l.cls}', if (subj != null) subj else if (kGrpNames[l.grp] != null) kGrpNames[l.grp]!].join(' · ');
  }

  Widget _side(IconData ic, String t, Color col, VoidCallback f) => GestureDetector(
        onTap: f,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: Column(children: [
            Icon(ic, size: 28, color: col, shadows: const [Shadow(color: Colors.black54, blurRadius: 8)]),
            const SizedBox(height: 4),
            Text(t, style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w500, shadows: [Shadow(color: Colors.black54, blurRadius: 6)])),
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
        final stop = c.value.isPlaying;
        (stop ? c.pause() : c.play()).then((_) {
          if (!stop) _ended = false;
          _pub();
        });
        _setPaused(stop);
      },
      child: Stack(fit: StackFit.expand, children: [
        // thumbnail — video మొదలయ్యే వరకు
        if (Lesson.isSrc(widget.l.thumb) && widget.l.grp != 'bn') ImageFiltered(imageFilter: ui.ImageFilter.blur(sigmaX: 20, sigmaY: 20), child: pathImage(widget.l.thumb!, cacheWidth: 300, fade: false)),
        if (_ready)
          LayoutBuilder(builder: (_, box) {
            // ఏ video అయినా reels లాగా నిలువుగా screen మొత్తం (అడ్డంగా కాదు)
            return SizedBox.expand(child: FittedBox(fit: BoxFit.cover, clipBehavior: Clip.hardEdge, child: SizedBox(width: c.value.size.width, height: c.value.size.height, child: VideoPlayer(c))));
          })
        else if (widget.active)
          const Center(child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5)),
        // అక్షరాల వెనుక మాత్రమే నీడ; అంచు దగ్గర ఉండదు — scroll లో నల్ల పట్టీ కనిపించదు
        const IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x00000000), Color(0x73000000), Color(0x00000000)], stops: [.62, .88, 1])),
          ),
        ),
        if (_ready)
          Center(
            child: AnimatedOpacity(
              opacity: widget.active && _paused ? 1 : 0,
              duration: const Duration(milliseconds: 200),
              child: Container(width: 66, height: 66, decoration: const BoxDecoration(color: Color(0x59000000), shape: BoxShape.circle), child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 42)),
            ),
          ),
        // కుడివైపు icons — Bujji Badi reels లాగా
        Positioned(
          right: 8,
          bottom: bottom + 76,
          child: Column(children: [
            // views — YouTube లాగా
            ValueListenableBuilder<int>(
              valueListenable: Cloud.viewsTick,
              builder: (_, __, ___) => _side(Icons.visibility_outlined, _fmtViews(Cloud.views[widget.l.id] ?? 0), Colors.white, () {}),
            ),
            _side(Store.I.liked('L|${widget.l.id}') ? Icons.favorite_rounded : Icons.favorite_border_rounded, 'Like', Store.I.liked('L|${widget.l.id}') ? const Color(0xFFFF4D6A) : Colors.white, () => setState(() => Store.I.toggleLike('L|${widget.l.id}'))),
            _side(Icons.download_rounded, 'Save', Colors.white, () async {
              if (widget.l.demo) {
                toast(context, 'ఇది sample video');
                return;
              }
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
        // కింద ఎడమ — Instagram లాంటి రంగుల round లో Chinnari logo, పక్కన title, కింద subtitle (YouTube Shorts లాగా)
        Positioned(
          left: 14,
          right: 76,
          bottom: bottom + 38,
          child: Row(children: [
            Container(
              width: 44,
              height: 44,
              padding: const EdgeInsets.all(2.5),
              decoration: const BoxDecoration(shape: BoxShape.circle, gradient: SweepGradient(colors: [Color(0xFFFEDA75), Color(0xFFFA7E1E), Color(0xFFD62976), Color(0xFF962FBF), Color(0xFF4F5BD5), Color(0xFFFEDA75)])),
              child: Container(
                padding: const EdgeInsets.all(2),
                decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.black),
                child: Container(
                  decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white),
                  alignment: Alignment.center,
                  child: Image.asset('assets/icons/logo_full.png', width: 28, errorBuilder: (_, __, ___) => const SizedBox.shrink()),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(widget.l.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 15, height: 1.15, fontWeight: FontWeight.w600, shadows: [Shadow(color: Colors.black54, blurRadius: 8)])),
                Text(_subtitle(widget.l), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xD9FFFFFF), fontSize: 12, height: 1.1, fontWeight: FontWeight.w400, shadows: [Shadow(color: Colors.black54, blurRadius: 6)])),
              ]),
            ),
          ]),
        ),
      ]),
    );
  }
}


// ═════════════════════ Class banners — audio home banner లాగే, నొక్కితే video ═════════════════════

class ClassBanners extends StatefulWidget {
  final int cls;
  const ClassBanners({super.key, required this.cls});
  @override
  State<ClassBanners> createState() => _ClassBannersState();
}

class _ClassBannersState extends State<ClassBanners> {
  static const _base = 1000;
  final _pc = PageController(initialPage: _base);
  Timer? _t;

  // Banners: Admin 'Banners' లో పెట్టినవి + ఏ పాఠానికైనా banner బొమ్మ పెడితే అది కూడా ఇక్కడ
  List<Lesson> get _items => [
        ...Store.I.lessonsOf(widget.cls, 'bn', 'bn').where((l) => l.hasVideo || Lesson.isSrc(l.thumb)),
        ...Store.I.lessons.values.where((l) => l.cls == widget.cls && l.grp != 'bn' && l.grp != 'ws' && Song.isUrl(l.banner) && l.hasVideo).toList()..sort((a, b) => a.order.compareTo(b.order)),
      ];

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  void _startTimer() {
    _t?.cancel();
    _t = Timer.periodic(const Duration(seconds: 4), (_) {
      if (_items.length < 2 || !_pc.hasClients) return;
      _pc.nextPage(duration: const Duration(milliseconds: 650), curve: Curves.easeInOutCubic);
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    _pc.dispose();
    super.dispose();
  }

  void _open(List<Lesson> items, int i) {
    final vids = items.where((x) => x.hasVideo).toList();
    final at = vids.indexWhere((x) => x.id == items[i].id);
    if (at < 0) return;
    Store.I.played('L|${vids[at].id}');
    Navigator.push(context, slideRoute(VideoReels(items: vids, start: at)));
  }

  Widget _content(Lesson l, double bigW) {
    return SizedBox(
      width: bigW,
      child: Stack(fit: StackFit.expand, children: [
        Song.isUrl(l.banner)
            ? pathImage(l.banner!, cacheWidth: 1000, fade: false)
            : Lesson.isSrc(l.thumb)
            ? pathImage(l.thumb!, cacheWidth: 1000, fade: false)
            : Container(decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFF233A6B), Color(0xFF0E1630)], begin: Alignment.topLeft, end: Alignment.bottomRight))),
        if (l.hasVideo)
          const Align(
            alignment: Alignment(0, .62),
            child: Icon(Icons.play_arrow_rounded, size: 54, color: Colors.white, shadows: [Shadow(color: Colors.black54, blurRadius: 14)]),
          ),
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
            Text(l.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700, height: 1.25)),
            const SizedBox(height: 1),
            Text('Class ${widget.cls}  •  Video', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xBFFFFFFF), fontSize: 12.5)),
          ]),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    if (items.isEmpty) return const SizedBox.shrink();
    final w = MediaQuery.of(context).size.width;
    final W = w;
    final small = W * .093;
    final gap = W * .022;
    final big = W - small * 2 - gap * 2;
    final h = big * 1.10; // Audio home banner లాగే
    final lefts = [-small - gap, 0.0, small + gap, small + gap * 2 + big, W + gap];
    final rights = [-gap, small, small + gap + big, W, W + gap + small];
    double lerpAt(List<double> xs, double t) {
      final u = (t + 2).clamp(0.0, 4.0);
      final i = u.floor().clamp(0, 3);
      final f = u - i;
      return xs[i] + (xs[i + 1] - xs[i]) * f;
    }

    int at(int p) => ((p % items.length) + items.length) % items.length;

    return SizedBox(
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
                kids.add(Positioned(
                  left: l,
                  width: cw,
                  top: 0,
                  bottom: 0,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(cw < 40 ? 8 : 12),
                    child: Stack(fit: StackFit.expand, children: [
                      OverflowBox(minWidth: big, maxWidth: big, alignment: Alignment.center, child: _content(items[at(p)], big)),
                      IgnorePointer(child: ColoredBox(color: Color.fromRGBO(0, 0, 0, .28 * t.abs().clamp(0.0, 1.0)))),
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
                    _open(items, at(p));
                  }
                },
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}


// ═════════════════════ Learn more — మంచి మాటలు / GK / Spoken English ═════════════════════

const _kLearnAsset = {'mm': 'assets/banners/lm_mm.jpg', 'gk': 'assets/banners/lm_gk.jpg', 'spk': 'assets/banners/lm_spk.jpg', 'tb': 'assets/banners/lm_tb.jpg'};

const _kTileRing = <String, Color>{}; // నాలుగింటికీ ఒకే మసక రంగు

class _LearnTile extends StatelessWidget {
  final int i; // home thumbnails admin లో 6, 7, 8
  final String grp;
  const _LearnTile({required this.i, required this.grp});
  @override
  Widget build(BuildContext context) {
    final custom = Store.I.hubImg['$i'];
    return GestureDetector(
      onTap: () {
        if (grp == 'mm') {
          // మంచి మాటలు — నేరుగా reels లాగా
          final vids = Store.I.lessonsOf(0, 'mm', 'all').where((l) => l.hasVideo).toList();
          if (vids.isEmpty) {
            toast(context, 'త్వరలో వస్తాయి');
            return;
          }
          Store.I.played('L|${vids.first.id}');
          Navigator.push(context, slideRoute(VideoReels(items: vids, start: 0)));
          return;
        }
        Navigator.push(context, slideRoute(grp == 'tb' ? const TablesPage() : TopicsPage(grp: grp)));
      },
      child: Column(children: [
        AspectRatio(
          aspectRatio: 600 / 650,
          // thumbnail చుట్టూ చిన్న gap, ఆ తర్వాత మసక రంగు outline — నాలుగింటికీ వేరు వేరు రంగులు
          child: Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: _kTileRing[grp] ?? const Color(0x405A6FB0), width: 1.4)),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: custom != null ? warmImg(custom, width: 500) : Image.asset(_kLearnAsset[grp]!, fit: BoxFit.cover, cacheWidth: 500),
            ),
          ),
        ),
        const SizedBox(height: 8),
        // పేర్లు ఒకే line లో, ఒకే size — 'మంచి మాటలు' box వెడల్పు అంత, మిగతావి అదే size లో; bold తక్కువ
        LayoutBuilder(builder: (_, c) {
          final fs = (c.maxWidth / 7.4).clamp(9.5, 13.0);
          return SizedBox(
            height: fs * 1.6,
            child: Center(
              child: Text(kGrpNames[grp]!,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.visible,
                  strutStyle: StrutStyle(fontSize: fs, height: 1.3, forceStrutHeight: true),
                  style: TextStyle(color: const Color(0xFFE3E8F7), fontSize: fs, fontWeight: FontWeight.w400, height: 1.3)),
            ),
          );
        }),
      ]),
    );
  }
}

/// GK / Spoken English / మంచి మాటలు తెరిస్తే — line కి 3 containers
class TopicsPage extends StatelessWidget {
  final String grp;
  const TopicsPage({super.key, required this.grp});
  @override
  Widget build(BuildContext context) {
    final topics = kGroups[grp]!;
    return Scaffold(
      appBar: PageHead(kGrpNames[grp]!),
      bottomNavigationBar: const ClassNavBar(),
      body: GridView.builder(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 30),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, mainAxisSpacing: 5, crossAxisSpacing: 5, childAspectRatio: 7 / 10),
        itemCount: topics.length,
        itemBuilder: (_, k) {
          final t = topics[k];
          final g = kPal[t.color] ?? kPal['teal']!;
          return GestureDetector(
            // topic నొక్కగానే ఆ videos నేరుగా reels లాగా
            onTap: () {
              final vids = Store.I.lessonsOf(0, grp, t.id).where((l) => l.hasVideo).toList();
              if (vids.isEmpty) {
                toast(context, 'త్వరలో వస్తాయి');
                return;
              }
              Store.I.played('L|${vids.first.id}');
              Navigator.push(context, slideRoute(VideoReels(items: vids, start: 0)));
            },
            child: ClipRRect(
              borderRadius: BorderRadius.circular(kRadius),
              child: Container(
                decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: g)),
                child: Stack(children: [
                  Align(alignment: const Alignment(0, -.35), child: Text(t.emoji, style: const TextStyle(fontSize: 44))),
                  Positioned(
                    left: 10,
                    right: 8,
                    bottom: 10,
                    child: Text(t.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w700, height: 1.2)),
                  ),
                ]),
              ),
            ),
          );
        },
      ),
    );
  }
}


/// Class బయట nav bar నొక్కితే — Reels / Favourites / Profile / Admin (మంచి మాటలు, GK, Tables videos)
class _OutsideTab extends StatelessWidget {
  final int i;
  const _OutsideTab(this.i);
  @override
  Widget build(BuildContext context) {
    final body = switch (i) {
      1 => const _ReelsTab(cls: 0),
      2 => const _FavTab(cls: 0),
      3 => const ProfilePage(),
      _ => const LessonsAdmin(cls: 0),
    };
    return Scaffold(body: body, bottomNavigationBar: ClassNavBar(current: i, dark: i == 1, onTap: (j) => ClassNavBar.go(context, j)));
  }
}


/// Tables — పైన Audio | Videos switch; Audio = పాటల player (Music Flow), Videos = reels
class TablesPage extends StatefulWidget {
  const TablesPage({super.key});
  @override
  State<TablesPage> createState() => _TablesPageState();
}

class _TablesPageState extends State<TablesPage> {
  int _k = 0; // 0 Audio, 1 Videos
  @override
  Widget build(BuildContext context) {
    final subs = kGroups['tb']!;
    Widget seg(int k) => Expanded(
          child: GestureDetector(
            onTap: () => setState(() => _k = k),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              height: 38,
              alignment: Alignment.center,
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), color: _k == k ? (C.light ? C.deepBlue : Colors.white) : Colors.transparent),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(k == 0 ? Icons.headphones_rounded : Icons.smart_display_rounded, size: 18, color: _k == k ? (C.light ? Colors.white : const Color(0xFF0A0F1E)) : C.sub),
                const SizedBox(width: 6),
                Text(subs[k].name, style: TextStyle(color: _k == k ? (C.light ? Colors.white : const Color(0xFF0A0F1E)) : C.sub, fontSize: 14, fontWeight: FontWeight.w700)),
              ]),
            ),
          ),
        );
    return Scaffold(
      appBar: const PageHead('Tables'),
      bottomNavigationBar: const ClassNavBar(),
      body: Column(children: [
        Container(
          margin: const EdgeInsets.fromLTRB(14, 4, 14, 10),
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(color: C.card2, borderRadius: BorderRadius.circular(13)),
          child: Row(children: [seg(0), seg(1)]),
        ),
        Expanded(child: LessonsPage(key: ValueKey(_k), cls: 0, grp: 'tb', subj: subs[_k], embedded: true)),
      ]),
    );
  }
}


/// Videos / PDFs ని phone లో ఉంచుతుంది — రెండోసారి, తర్వాతి video వెంటనే తెరుచుకుంటాయి
class MediaCache {
  static final Map<String, String> path = {};
  static final Set<String> _busy = {};

  /// phone లో ఇప్పటికే ఉందేమో చూస్తుంది (download చేయదు)
  static Future<void> check(String? url) async {
    if (url == null || !Song.isUrl(url) || path.containsKey(url)) return;
    try {
      final hit = await DefaultCacheManager().getFileFromCache(url);
      if (hit != null && await hit.file.exists()) path[url] = hit.file.path;
    } catch (_) {}
  }

  /// లేకపోతే background లో download చేసి ఉంచుతుంది
  static Future<void> warm(String? url) async {
    if (url == null || !Song.isUrl(url) || path.containsKey(url) || !_busy.add(url)) return;
    try {
      final hit = await DefaultCacheManager().getFileFromCache(url);
      final f = (hit != null && await hit.file.exists()) ? hit.file : (await DefaultCacheManager().downloadFile(url)).file;
      path[url] = f.path;
    } catch (_) {
    } finally {
      _busy.remove(url);
    }
  }
}

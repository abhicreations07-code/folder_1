import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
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
  final _pc = ScrollController();
  double _ext = 300; // ఒక box + gap
  double _page = 0;

  static const _imgs = kHubAssets;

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
    _pc.dispose();
    super.dispose();
  }

  void _open(int p, int i) {
    if ((p - _page).abs() > .5) {
      _pc.animateTo((p * _ext).clamp(0.0, _pc.position.maxScrollExtent), duration: const Duration(milliseconds: 380), curve: Curves.easeOutCubic);
      return;
    }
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
    // ఒక box పూర్తిగా, తర్వాతి box పావు భాగం కనిపించాలి
    const pad = 12.0, gap = 12.0;
    // 650 × 1000 box — ముందుకంటే కొంచెం పెద్దది; చిన్న phone లో పట్టేలా తగ్గుతుంది
    final mq = MediaQuery.of(context);
    // పైన logo + 3 boxes + చుక్కలు పోగా మిగిలిన చోటులో, కింద gap తో — అన్ని phones లో ఒకే screen లో
    final tileH = (size.width - 24 - 12) / 4 * 650 / 600 + 30;
    final room = size.height - mq.padding.top - mq.padding.bottom - (118 + 14 + tileH + 50 + 30 + 16 + 30);
    var boxW = (size.width - pad - gap) / 1.47; // ముందుకంటే కొంచెం చిన్నది, ratio అదే 650 × 1000
    if (boxW / .65 > room) boxW = (room < 260 ? 260.0 : room) * .65;
    final boxH = boxW / .65;
    _ext = boxW + gap;
    // పొడవైన phone లో మిగిలిన చోటు — పైన, మధ్యలో సమానంగా పంచి, కింద ఖాళీ పెద్దగా ఉండకుండా
    final extra = (room - boxH).clamp(0.0, 400.0);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) SystemNavigator.pop(); // ఇక్కడ back నొక్కితే app మూసివేయి
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: const SystemUiOverlayStyle(statusBarColor: Colors.transparent, statusBarIconBrightness: Brightness.light, systemNavigationBarColor: Color(0xFF02050F), systemNavigationBarDividerColor: Color(0xFF02050F)),
        // gradient screen మొత్తం — కింద navigation bar వెనుక వరకు, ఎక్కడా cut లేకుండా
        child: DecoratedBox(
          decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF0A1440), Color(0xFF070F2E), Color(0xFF02050F)], stops: [0, .45, 1])),
          child: Scaffold(
          backgroundColor: Colors.transparent,
          body: Stack(children: [
            // పైభాగం కొంచెం light గా
            const Positioned(left: -80, right: -80, top: -140, height: 420, child: DecoratedBox(decoration: BoxDecoration(gradient: RadialGradient(colors: [Color(0x283A4F8F), Color(0x003A4F8F)])))),
            const Positioned.fill(child: CustomPaint(painter: _Stars())),
            SafeArea(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                // Instagram లాంటి రంగుల round లో Chinnari logo, పక్కన రెండు lines
                Padding(
                  padding: EdgeInsets.fromLTRB(12, 66 + extra * .3, 12, 0),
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
                // మంచి మాటలు, GK, Spoken English — పైన, heading లేకుండా
                if (learn.isNotEmpty) ...[
                  SizedBox(height: 14 + extra * .05),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(children: [
                      for (var k = 0; k < 4; k++) ...[
                        if (k > 0) const SizedBox(width: 4),
                        // ఆపినవి రావు — మిగతావి ఎడమ నుంచి, అదే size లో
                        Expanded(child: k < learn.length ? _LearnTile(i: 6 + kLearnMore.indexOf(learn[k]), grp: learn[k]) : const SizedBox.shrink()),
                      ],
                    ]),
                  ),
                  // పైవాటికి, కింది boxes కి మధ్య — మూడు రంగుల మెరిసే చుక్కలు
                  SizedBox(
                    height: 50 + extra * .25,
                    // చుక్కలకి అటు ఇటు గీత — మధ్యలో bold గా, చివరకి margin దాకా మసకగా
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Row(children: [
                      const Expanded(child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(colors: [Color(0x00FFFFFF), Color(0x38FFFFFF)])), child: SizedBox(height: 2))),
                      const SizedBox(width: 8),
                      for (final c in const [Color(0xFFFA7E1E), Color(0xFFD62976), Color(0xFF4F5BD5)])
                        Container(
                          width: 9,
                          height: 9,
                          margin: const EdgeInsets.symmetric(horizontal: 5),
                          decoration: BoxDecoration(shape: BoxShape.circle, color: c, boxShadow: [BoxShadow(color: c.withOpacity(.8), blurRadius: 8)]),
                        ),
                      const SizedBox(width: 8),
                      const Expanded(child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(colors: [Color(0x38FFFFFF), Color(0x00FFFFFF)])), child: SizedBox(height: 2))),
                    ]),
                    ),
                  ),
                ] else
                  const SizedBox(height: 24),
                SizedBox(
                  height: boxH + 30,
                  // ఏ box కి slide చేసినా ఎడమ వైపు కొంచెం gap దగ్గరే ఆగుతుంది
                  // చివరి box (Class 5) వచ్చేసరికి కుడి వైపు పూర్తిగా కనిపిస్తుంది
                  // మామూలు apps లాగా — రెండు వైపులా margin, వేలితో ఎంత కావాలంటే అంత smooth గా; చివర Class 5 కుడి margin తో
                  child: NotificationListener<ScrollNotification>(
                    onNotification: (n) {
                      final m = n.metrics;
                      final pg = m.maxScrollExtent > 0 && m.pixels >= m.maxScrollExtent - 2 ? (vis.length - 1).toDouble() : m.pixels / _ext;
                      if ((pg - _page).abs() > .01) setState(() => _page = pg);
                      return false;
                    },
                    child: ListView.builder(
                    controller: _pc,
                    scrollDirection: Axis.horizontal,
                    physics: _SnapOne(_ext), // ఒక swipe కి ఒక box — ఎడమ margin దగ్గర మెత్తగా ఆగుతుంది
                    padding: const EdgeInsets.only(left: pad, right: pad - gap),
                    itemCount: vis.length,
                    itemBuilder: (_, p) {
                      final i = vis[p]; // Admin ఆపిన boxes రావు
                      final d = (p - _page).abs().clamp(0.0, 1.0);
                      final custom = Store.I.hubImg['$i']; // Admin upload చేసిన 700×1000 బొమ్మ
                      return Padding(
                        padding: const EdgeInsets.only(right: gap, top: 4, bottom: 26),
                        child: (SizedBox(width: boxW, child: GestureDetector(
                          onTap: () => _open(p, i),
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(9),
                              // box కిందే మెత్తని, dull నీడ
                              boxShadow: const [BoxShadow(color: Color(0x2E000000), blurRadius: 14, spreadRadius: -6, offset: Offset(0, 10)), BoxShadow(color: Color(0x335A78E6), blurRadius: 26, spreadRadius: -10, offset: Offset(0, 16))],
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(9),
                              child: Stack(fit: StackFit.expand, children: [
                                custom != null ? warmImg(custom, width: 1000) : Image.asset(_imgs[i % _imgs.length], fit: BoxFit.cover),
                                // సొంత బొమ్మ పెడితే దానిపై అంకె, పేరు రాయము — డిజైన్ ఉన్నది ఉన్నట్టే
                                if (custom == null) ...[
                                const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment(-.2, -.4), colors: [Color(0x26FFFFFF), Color(0x00FFFFFF)]))),
                                const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x00000000), Color(0x00000000), Color(0xDD000000)], stops: [0, .5, 1]))),
                                if (i > 0)
                                  Positioned(
                                    right: 12,
                                    top: 2,
                                    child: Text('$i', style: const TextStyle(color: Color(0x8CFFFFFF), fontSize: 86, fontWeight: FontWeight.w900, letterSpacing: -4, shadows: [Shadow(color: Color(0x88000000), blurRadius: 20)])),
                                  ),
                                Positioned(
                                  left: 14,
                                  right: 14,
                                  bottom: 14,
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                                    Text(i == 0 ? 'Audio' : 'Class $i', style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700)),
                                    const SizedBox(height: 2),
                                    Text(i == 0 ? 'Songs · Rhymes · Padyalu' : 'Songs · Lessons · Stories', style: const TextStyle(color: Color(0xFFC9D4F0), fontSize: 11)),
                                  ]),
                                ),
                                ],
                                IgnorePointer(child: ColoredBox(color: Color.fromRGBO(0, 0, 0, .1 * d))), // పక్క boxes లేత dull — banners లాగా
                                // సన్నని glass అంచు
                                IgnorePointer(child: DecoratedBox(decoration: BoxDecoration(borderRadius: BorderRadius.circular(9), border: Border.all(color: const Color(0x38FFFFFF))))),
                              ]),
                            ),
                          ),
                        ))),
                      );
                    },
                  ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  for (var i = 0; i < vis.length; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      width: _page.round() == i ? 20 : 6,
                      height: 6,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(3),
                        color: _page.round() == i ? Colors.white : const Color(0x40FFFFFF),
                      ),
                    ),
                ]),
                const SizedBox(height: 28),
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
      // YouTube Shorts కింద bar లాగా: నలుపు, తెల్లని icons, pill లేదు, అదే size
      return Container(
        color: Colors.black,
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
    final boxW = (w - 25 - 9) / 3; // Hotstar లాగా: పక్కల 12.5, మధ్య gap 4.5
    final scrollW = (w - 12.5 - 13.5) / 3.1;
    void open(String grp, Subj s) => Navigator.push(context, slideRoute(LessonsPage(cls: cls, grp: grp, subj: s)));
    Widget box(String grp, Subj s, {double ratio = 7 / 10}) => _SubjBox(ratio: ratio, img: Store.I.hubImg['c$cls|$grp|${s.id}'], s: s, count: Store.I.lessonsOf(cls, grp, s.id).where((l) => l.ready || grp == 'wb').length, onTap: () => open(grp, s));
    Widget grid(String grp) {
      final subs = kGroups[grp]!;
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12.5),
        child: Wrap(spacing: 4.5, runSpacing: 4.5, children: [for (final s in subs) SizedBox(width: boxW, child: box(grp, s))]),
      );
    }

    // Hotstar Specials లాగా: 2 పెద్ద boxes, 3వది కుడివైపు 10% మాత్రమే
    Widget big2(String grp) {
      final subs = kGroups[grp]!;
      // Hotstar Specials కొలతలే: box 3:4, మధ్య gap = box లో 2.4%, ఎడమ margin = 6.6%, 3వది 10%
      final bw = w / 2.214;
      final gap = bw * .024, side = bw * .066;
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
        height: scrollW * 10 / 7,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12.5),
          itemCount: subs.length,
          separatorBuilder: (_, __) => const SizedBox(width: 4.5),
          itemBuilder: (_, i) => SizedBox(width: scrollW, child: box(grp, subs[i])),
        ),
      );
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: C.light ? SystemUiOverlayStyle.dark.copyWith(statusBarColor: Colors.transparent) : SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent),
      child: ListenableBuilder(
        listenable: Store.I,
        builder: (context, _) => ListView(padding: EdgeInsets.only(top: MediaQuery.of(context).padding.top + 8, bottom: 24), children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 12, 0),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Class $cls', style: TextStyle(color: C.text, fontSize: 26, fontWeight: FontWeight.w800, letterSpacing: -.4)),
                  const SizedBox(height: 4),
                  Row(children: [
                    Container(width: 14, height: 2, decoration: BoxDecoration(borderRadius: BorderRadius.circular(2), gradient: const LinearGradient(colors: [Color(0xFFF7D58A), Color(0xFFD98E1F)]))),
                    const SizedBox(width: 6),
                    Text('Songs · Lessons · Stories', style: TextStyle(color: C.light ? const Color(0xFF4C6BC4) : const Color(0xFF9DB8FF), fontSize: 11, letterSpacing: .3)),
                  ]),
                ]),
              ),
              _circle(Icons.history_rounded, () => Navigator.push(context, slideRoute(const LessonHistoryPage()))),
              _circle(Icons.group_rounded, () => Navigator.push(context, slideRoute(const TogetherPage()))),
              _circle(Icons.home_rounded, () => Navigator.of(context).popUntil((r) => r.settings.name == kHubRoute || r.isFirst)),
              GestureDetector(
                onTap: () => _switch(context),
                child: Container(
                  margin: const EdgeInsets.only(left: 6),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), gradient: const LinearGradient(colors: [Color(0xFF4C7BEA), Color(0xFF2B55C4)])),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Text('Class $cls', style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
                    const Icon(Icons.keyboard_arrow_down_rounded, color: Colors.white, size: 16),
                  ]),
                ),
              ),
            ]),
          ),
          const SizedBox(height: 12),
          if (Store.I.shown('c$cls|bn')) ClassBanners(cls: cls),
          if (Store.I.shown('c$cls|rd')) ...[
            const RowHeader('Readiness', lead: RedPlay()),
            grid('rd'),
          ],
          if (Store.I.shown('c$cls|sub')) ...[
            const RowHeader('Subjects', lead: Icon(Icons.menu_book_rounded, size: 20, color: Color(0xFF5EC8FF))),
            big2('sub'),
          ],
          if (cls >= 3 && Store.I.shown('c$cls|wb')) ...[
            const RowHeader('Work Books', lead: Icon(Icons.edit_note_rounded, size: 22, color: Color(0xFFFFB547))),
            slide('wb'),
          ],
          if (Store.I.shown('c$cls|ss')) ...[
            const RowHeader('Songs & Stories', lead: Icon(Icons.music_note_rounded, size: 20, color: Color(0xFFFF6FAE))),
            slide('ss'),
          ],
          if (Store.I.shown('c$cls|lib')) ...[
            const RowHeader('Library', lead: Icon(Icons.local_library_rounded, size: 20, color: Color(0xFF5EE3A1))),
            slide('lib'),
          ],
        ]),
      ),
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
      value: const SystemUiOverlayStyle(statusBarColor: Colors.transparent, statusBarIconBrightness: Brightness.light, systemNavigationBarColor: Colors.black),
      child: Scaffold(
        backgroundColor: Colors.black,
        bottomNavigationBar: widget.embedded ? null : const ClassNavBar(dark: true),
        body: Stack(children: [
          // పైన time line (status bar) కింద నుంచి మొదలు
          Padding(padding: EdgeInsets.only(top: top), child: PageView.builder(
            controller: _pc,
            scrollDirection: Axis.vertical,
            allowImplicitScrolling: true,
            itemCount: widget.items.length,
            onPageChanged: (i) {
              setState(() => _cur = i);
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
              onDone: () {
                if (i + 1 < widget.items.length) _pc.nextPage(duration: const Duration(milliseconds: 380), curve: Curves.easeOutCubic);
              },
            ),
          )),
          if (!widget.embedded) Positioned(top: top + 8, left: 10, child: _backBtn(context)),
        ]),
      ),
    );
  }
}

class _VideoPage extends StatefulWidget {
  final Lesson l;
  final bool active;
  final VoidCallback onDone;
  const _VideoPage({super.key, required this.l, required this.active, required this.onDone});
  @override
  State<_VideoPage> createState() => _VideoPageState();
}

class _VideoPageState extends State<_VideoPage> {
  VideoPlayerController? _v;
  bool _ready = false, _ended = false;
  double? _drag;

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
    if (mounted) setState(() {});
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
        c.seekTo(Duration.zero);
        c.play();
        _pub();
      }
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
        (c.value.isPlaying ? c.pause() : c.play()).then((_) => _pub());
        setState(() {});
      },
      child: Stack(fit: StackFit.expand, children: [
        // thumbnail — video మొదలయ్యే వరకు
        if (Lesson.isSrc(widget.l.thumb) && widget.l.grp != 'bn') ImageFiltered(imageFilter: ui.ImageFilter.blur(sigmaX: 20, sigmaY: 20), child: pathImage(widget.l.thumb!, cacheWidth: 300, fade: false)),
        if (_ready)
          LayoutBuilder(builder: (_, box) {
            // ఏ video అయినా reels లాగా నిలువుగా screen మొత్తం (అడ్డంగా కాదు)
            return SizedBox.expand(child: FittedBox(fit: BoxFit.cover, clipBehavior: Clip.hardEdge, child: SizedBox(width: c.value.size.width, height: c.value.size.height, child: VideoPlayer(c))));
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
        // play అయ్యే line — కింద navigation bar మీదనే, అంచు నుంచి అంచు వరకు
        if (_ready)
          Positioned(
            left: 0,
            right: 0,
            bottom: bottom, // YouTube reels లాగా — ఎర్ర line navigation bar కి అతుక్కుని
            child: ValueListenableBuilder<VideoPlayerValue>(
              valueListenable: c,
              builder: (_, v, __) {
                final total = v.duration.inMilliseconds;
                final frac = _drag ?? (total == 0 ? 0.0 : (v.position.inMilliseconds / total).clamp(0.0, 1.0));
                return SeekBar(
                  value: frac,
                  thick: 3,
                  youtube: true,
                  knob: !v.isPlaying, // pause చేస్తే చిన్న ఎర్ర round; play లో గీత మాత్రమే
                  color: const Color(0xFFFF0033),
                  enabled: total > 0,
                  onChanged: (x) => setState(() => _drag = x),
                  onEnd: (x) async {
                    await c.seekTo(Duration(milliseconds: (total * x).round()));
                    if (mounted) setState(() => _drag = null);
                    _pub();
                  },
                );
              },
            ),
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


/// మొదటి page boxes — ఒక swipe కి ఒక box, మెత్తని (bounce లేని) spring తో ఎడమ margin దగ్గర ఆగుతుంది; చివరి box కుడి margin తో
class _SnapOne extends ScrollPhysics {
  final double ext;
  const _SnapOne(this.ext, {super.parent});
  @override
  _SnapOne applyTo(ScrollPhysics? ancestor) => _SnapOne(ext, parent: buildParent(const ClampingScrollPhysics()));
  @override
  SpringDescription get spring => const SpringDescription(mass: 1, stiffness: 120, damping: 22);
  @override
  Simulation? createBallisticSimulation(ScrollMetrics m, double v) {
    final tol = toleranceFor(m);
    final page = m.pixels / ext;
    double t;
    if (v > 250) {
      t = page.floorToDouble() + 1;
    } else if (v < -250) {
      t = page.ceilToDouble() - 1;
    } else {
      t = page.roundToDouble();
    }
    final target = (t * ext).clamp(m.minScrollExtent, m.maxScrollExtent);
    if ((target - m.pixels).abs() < tol.distance) return null;
    return ScrollSpringSimulation(spring, m.pixels, target, v * .3, tolerance: tol);
  }
  @override
  bool get allowImplicitScrolling => false;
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

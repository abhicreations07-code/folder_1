import 'package:printing/printing.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:image/image.dart' as im;
import 'dart:typed_data';
import 'face.dart';
import 'package:animations/animations.dart';
import 'dart:async';
import 'dart:convert';
import 'package:maplibre_gl/maplibre_gl.dart' show LatLng;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'cloud.dart';
import 'data.dart';
import 'lock.dart';
import 'login.dart';
import 'screens.dart';
import 'sheets.dart';
import 'ui.dart';
import 'avatar.dart';
import 'welcome.dart';
import 'notify.dart';
import 'pc.dart';
import 'update.dart';
import 'editor.dart';
import 'printing.dart';
import 'pdfbill.dart';
import 'newbill.dart';
import 'join.dart';
import 'livemap.dart';
import 'trip.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await Store.i.load();
  // Splash + welcome voice only on the first open of the day.
  final sp = await SharedPreferences.getInstance();
  await cloud.load();
  final today = todayStr();
  firstOpenToday = sp.getString('openDay') != today;
  if (firstOpenToday) await sp.setString('openDay', today);
  
  smokeN = (sp.getInt('sn') ?? 0) + 1;
  await sp.setInt('sn', smokeN);
  runApp(const ManirajApp());
  if (smokeN == 1) faceCheck();
  cloud.start();
  updater.start();
}

bool firstOpenToday = true;
bool welcomeOn = true; // a page test switches the box off

class ManirajApp extends StatelessWidget {
  const ManirajApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Maniraj Flex Printing',
        navigatorKey: updNav,
        debugShowCheckedModeBanner: false,
        theme: appTheme(),
        builder: (c, child) => PcFrame(child!),
        home: smokePage(),
      );
}

/* ---------------- SPLASH (cinematic) ---------------- */
class Splash extends StatefulWidget {
  const Splash({super.key});
  @override
  State<Splash> createState() => _SplashState();
}

class _SplashState extends State<Splash> with SingleTickerProviderStateMixin {
  late final AnimationController a = AnimationController(vsync: this, duration: const Duration(milliseconds: 4600));
  bool gone = false;

  @override
  void initState() {
    super.initState();
    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
      systemNavigationBarColor: Colors.black,
      systemNavigationBarIconBrightness: Brightness.light,
    ));
    a.forward();
    a.addStatusListener((s) {
      if (s == AnimationStatus.completed) _go();
    });
  }

  void _go() {
    if (gone) return;
    gone = true;
    updater.splash = false;
    Navigator.of(context).pushReplacement(PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 600),
      pageBuilder: (_, __, ___) => const HelloPage(),
      transitionsBuilder: (_, an, __, child) => FadeTransition(opacity: an, child: child),
    ));
  }

  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  double _seg(double t, double s, double e, [Curve c = Curves.easeOutCubic]) =>
      c.transform(((t - s) / (e - s)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        onTap: _go,
        child: AnimatedBuilder(
          animation: a,
          builder: (context, _) {
            final ms = a.value * 4600;
            final bgIn = _seg(ms, 0, 1700);
            final zoom = 1.14 - .12 * Curves.easeOut.transform(a.value);
            final logo = _seg(ms, 1500, 2800);
            final line = _seg(ms, 2300, 3200, Curves.easeInOutCubic);
            final flare = _seg(ms, 2500, 3000);
            final shine = _seg(ms, 2700, 3800, Curves.easeInOut);
            final tag = _seg(ms, 3100, 4000);
            final bars = 1 - _seg(ms, 200, 1600, Curves.easeInOutCubic);
            return LayoutBuilder(builder: (context, cons) {
              final sw = cons.maxWidth, sh = cons.maxHeight;
              // poster box covering the screen with ratio 738:1600
              final w = sw / sh > 738 / 1600 ? sw : sh * 738 / 1600;
              final h = w * 1600 / 738;
              return Stack(clipBehavior: Clip.hardEdge, children: [
                Positioned(
                  left: (sw - w) / 2,
                  top: (sh - h) / 2,
                  width: w,
                  height: h,
                  child: Stack(children: [
                    Positioned.fill(
                      child: Opacity(
                        opacity: bgIn,
                        child: Transform.scale(
                          scale: zoom,
                          child: ColorFiltered(
                            colorFilter: ColorFilter.matrix(_bright(.35 + .65 * bgIn)),
                            child: Image.asset('assets/img/splash.jpg', fit: BoxFit.cover),
                          ),
                        ),
                      ),
                    ),
                    // warm glow
                    Positioned(
                      left: w * .1,
                      top: h * .12,
                      width: w * .8,
                      height: h * .4,
                      child: Opacity(
                        opacity: (_seg(ms, 500, 2000) * (1 - .6 * _seg(ms, 2000, 3700))).clamp(0.0, 1.0),
                        child: Container(
                          decoration: const BoxDecoration(
                            gradient: RadialGradient(colors: [Color(0x40FF9628), Color(0x00FF9628)]),
                          ),
                        ),
                      ),
                    ),
                    // logo
                    Positioned(
                      left: w * .1643,
                      top: h * .6798,
                      width: w * .6866,
                      child: Opacity(
                        opacity: logo,
                        child: Transform.scale(
                          scale: 1.18 - .18 * logo,
                          child: ImageFiltered(
                            imageFilter: ui.ImageFilter.blur(sigmaX: 12 * (1 - logo) + .001, sigmaY: 12 * (1 - logo) + .001),
                            child: ShaderMask(
                              blendMode: BlendMode.srcATop,
                              shaderCallback: (r) => LinearGradient(
                                begin: Alignment(-1 + 3.2 * shine - 1, -.3),
                                end: Alignment(-1 + 3.2 * shine - .2, .3),
                                colors: const [Color(0x00FFFFFF), Color(0xF2FFF1C8), Color(0x00FFFFFF)],
                                stops: const [0, .5, 1],
                              ).createShader(r),
                              child: Image.asset('assets/img/splash_logo.png', fit: BoxFit.fitWidth),
                            ),
                          ),
                        ),
                      ),
                    ),
                    // gold line
                    Positioned(
                      left: w * .2,
                      width: w * .6,
                      top: h * .833,
                      height: 2,
                      child: Transform.scale(
                        scaleX: line,
                        child: Container(
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(colors: [
                              Color(0x00F5B400),
                              Color(0xFFF5B400),
                              Color(0xFFFFE08A),
                              Color(0xFFF5B400),
                              Color(0x00F5B400)
                            ]),
                            boxShadow: [BoxShadow(color: Color(0xAAF5B400), blurRadius: 10)],
                          ),
                        ),
                      ),
                    ),
                    // flare
                    Positioned(
                      left: w / 2 - 40,
                      top: h * .833 - 40,
                      width: 80,
                      height: 80,
                      child: Opacity(
                        opacity: (flare * (1 - .3 * _seg(ms, 3000, 3800))).clamp(0.0, 1.0),
                        child: Transform.scale(
                          scale: .3 + flare,
                          child: Container(
                            decoration: const BoxDecoration(
                              gradient: RadialGradient(colors: [
                                Colors.white,
                                Color(0xE6FFDC78),
                                Color(0x59FFB400),
                                Color(0x00FFB400)
                              ], stops: [0, .1, .3, .7]),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ]),
                ),
                // tagline
                Positioned(
                  left: 0,
                  right: 0,
                  top: (sh - h) / 2 + h * .85,
                  child: Opacity(
                    opacity: tag,
                    child: Text(
                      'FLEX & OFFSET',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: const Color(0xFFE9D9B0),
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        letterSpacing: 4.5 + 4 * (1 - tag),
                      ),
                    ),
                  ),
                ),
                // cinema bars
                Positioned(top: 0, left: 0, right: 0, height: sh * .09 * bars, child: const ColoredBox(color: Colors.black)),
                Positioned(bottom: 0, left: 0, right: 0, height: sh * .09 * bars, child: const ColoredBox(color: Colors.black)),
              ]);
            });
          },
        ),
      ),
    );
  }

  List<double> _bright(double b) => [b, 0, 0, 0, 0, 0, b, 0, 0, 0, 0, 0, b, 0, 0, 0, 0, 0, 1, 0];
}

/* ---------------- SHELL ---------------- */
class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int tab = 0;
  bool reminded = false;
  Timer? _clock;

  @override
  void initState() {
    super.initState();
    AutoLock.i.opened.addListener(_today);
    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Color(0xFF0F2A78),
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
      systemNavigationBarColor: Colors.white,
      systemNavigationBarIconBrightness: Brightness.dark,
    ));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future<void> show() async {
        for (var i = 0; i < 40 && !Store.i.loaded; i++) {
          await Future.delayed(const Duration(milliseconds: 100));
        }
        await Future.delayed(const Duration(milliseconds: 300));
        if (mounted && !reminded && welcomeOn) {
          reminded = true;
          welcomePopup(context, speak: firstOpenToday); // at every opening; spoken only at the first one of the day
        }
        _today();
        Notify.init();
        if (mounted) _clock = Timer.periodic(const Duration(seconds: 20), (_) => _checkTime());
      }
      show();
    });
  }

  void go(int i) => setState(() => tab = i);

  bool _asking = false;

  /// Right after the login: what waits for the owner (his attendance, new staff) comes on one page of its own.
  /// Only from the resting home page, so nothing jumps in front of somebody who is already working.
  Future<void> _today() async {
    if (_asking || !cloud.owner) return;
    _asking = true;
    try {
      for (var i = 0, free = 0; i < 300 && free < 40; i++) {
        await Future.delayed(const Duration(milliseconds: 200));
        if (!mounted || !cloud.owner || tab != 0) return;
        if (ModalRoute.of(context)?.isCurrent != true) continue; // the morning greeting is still open
        free++;
        if (cloud.knowsDays && TodayPage.any) {
          await (pcNav.currentState ?? Navigator.of(context)).push(MaterialPageRoute(builder: (_) => const TodayPage()));
          return;
        }
      }
    } finally {
      _asking = false;
    }
  }

  @override
  void dispose() {
    _clock?.cancel();
    AutoLock.i.opened.removeListener(_today);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (pcWide(context)) return const PcShell(); // on a computer: a website with a menu
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        // blue up to the clock on every page, with white letters
        statusBarColor: tab == 0 ? homeBlue : tab == 3 ? const Color(0xFF14358F) : const Color(0xFF0F2A78),
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: Colors.white,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      // Back goes to the home page first; from there the app only steps aside, and nobody has to show the face again
      child: PopScope(
      canPop: tab == 0,
      onPopInvokedWithResult: (did, _) {
        if (!did) go(0);
      },
      child: Scaffold(
      backgroundColor: C.bg,
      appBar: tab == 3 || tab == 0 ? null : PreferredSize(
        preferredSize: const Size.fromHeight(72),
        child: Stack(fit: StackFit.expand, children: [
          const UnderBar(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF0F2A78), Color(0xFF0C2468)]),
              ),
            ),
          ),
          SafeArea(
            bottom: false,
            child: Container(
              height: 72,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .14), borderRadius: BorderRadius.circular(12)),
                  child: Icon(tab == 1 ? Icons.description_outlined : Icons.account_balance_wallet_outlined,
                      color: Colors.white, size: 23),
                ),
                const SizedBox(width: 12),
                Text(tab == 1 ? 'Bills' : 'Due',
                    style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w700)),
                const Spacer(),
                ColorFiltered(
                  colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn),
                  child: Image.asset('assets/img/logo.png', height: 34, fit: BoxFit.contain),
                ),
              ]),
            ),
          ),
        ]),
      ),
      body: Column(children: [
        if (tab == 0 || tab == 3) Container(height: MediaQuery.of(context).padding.top, color: tab == 0 ? homeBlue : const Color(0xFF14358F)),
        Expanded(child: AnimatedBuilder(
        animation: Store.i,
        builder: (context, _) => PageTransitionSwitcher(
          duration: Duration.zero,
          transitionBuilder: (c, a, b) => c,
          child: KeyedSubtree(
            key: ValueKey(tab),
            child: switch (tab) {
              0 => HomeTab(goTab: go, header: _headRow()),
              1 => const BillsTab(),
              2 => const DueTab(),
              _ => ProfileTab(onBack: () => go(0)),
            },
          ),
        ),
      )),
      ]),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      floatingActionButton: Transform.translate(
        offset: const Offset(0, 5),
        child: GestureDetector(
          onTap: () => openEditor(context),
          child: Container(
            width: 55,
            height: 55,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white,
              border: Border.all(color: C.red, width: 1.7),
            ),
            padding: const EdgeInsets.all(4),
            child: Container(
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                    begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF2F63FF), C.nv]),
              ),
              child: const Icon(Icons.add_rounded, color: Colors.white, size: 27),
            ),
          ),
        ),
      ),
      bottomNavigationBar: Stack(clipBehavior: Clip.none, children: [
        Container(
          // straight from side to side
          decoration: const BoxDecoration(color: Colors.white, boxShadow: [BoxShadow(color: Color(0x0F0B2A6B), blurRadius: 16, offset: Offset(0, -3))]),
          child: SafeArea(
            top: false,
            child: SizedBox(
              height: 71,
              child: Row(children: [
                _nav('nav_home', 'Home', 0),
                _nav('nav_bill', 'Bills', 1),
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => openEditor(context),
                    child: const Align(
                      alignment: Alignment.bottomCenter,
                      child: Padding(padding: EdgeInsets.only(bottom: 15), child: Text('New Bill', style: _navName)),
                    ),
                  ),
                ),
                _nav('nav_wallet', 'Due', 2),
                _nav('nav_user', 'Profile', 3),
              ]),
            ),
          ),
        ),
      ]),
    )));
  }

  Widget _headRow() => SizedBox(
        height: 72,
        child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          Padding(
              padding: const EdgeInsets.only(top: 5),
              child: GestureDetector(onTap: () => go(3), child: const OwnerAvatar(size: 43))),
          const SizedBox(width: 11),
          const _TeluguTitle(),
          const Spacer(),
          const SavedSign(),
          const SizedBox(width: 10),
          Image.asset('assets/img/splash_logo.png', height: 34, fit: BoxFit.contain),
        ]),
      );

  final _spoken = <String>{};
  void _checkTime() {
    final n = DateTime.now();
    final d = todayStr();
    final hm = '${n.hour.toString().padLeft(2, '0')}:${n.minute.toString().padLeft(2, '0')}';
    for (final b in Store.i.bills) {
      if (b.done || b.dDate != d || b.dTime != hm || _spoken.contains(b.id)) continue;
      _spoken.add(b.id);
      speakParts(Notify.sayParts(b));
      if (mounted) toast(context, '⏰ ${Notify.nm(b)} గారికి board డెలివరీ ఇవ్వాలి');
    }
  }

  static const _navName = TextStyle(fontSize: 10.5, height: 1.2, fontWeight: FontWeight.w400, color: Color(0xFF475569));

  /// One place of the bottom bar: the picture and always its name under it.
  Widget _nav(String pic, String l, int i) {
    final sel = tab == i, c = sel ? const Color(0xFF163A9E) : const Color(0xFF475569);
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => go(i),
        child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
          // the owner's own pictures
          SizedBox(
            height: 26,
            child: Image.asset('assets/img/$pic.png', width: 21, height: 21, color: c, filterQuality: FilterQuality.medium),
          ),
          const SizedBox(height: 4),
          Text(l, style: sel ? _navName.copyWith(fontWeight: FontWeight.w600, color: c) : _navName),
          const SizedBox(height: 15),
        ]),
      ),
    );
  }
}

class _TeluguTitle extends StatelessWidget {
  const _TeluguTitle();
  @override
  Widget build(BuildContext context) {
    const ls = 1.9;
    const subStyle = TextStyle(
        fontFamily: 'Inter', fontSize: 9.3, height: 1.1, fontWeight: FontWeight.w700, color: Colors.white, letterSpacing: ls);
    final sp = TextPainter(text: const TextSpan(text: 'FLEX & OFFSET', style: subStyle), textDirection: TextDirection.ltr)
      ..layout();
    final w = sp.width - ls; // drop trailing spacing so both lines end together
    return Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: w,
            child: const FittedBox(
              fit: BoxFit.fitWidth,
              alignment: Alignment.centerLeft,
              child: Text('మణిరాజ్',
                  style: TextStyle(fontFamily: 'Ramabhadra', fontSize: 30, color: Colors.white, height: .98)),
            ),
          ),
          const SizedBox(height: 4),
          SizedBox(
            width: w + ls,
            child: const Text('FLEX & OFFSET', maxLines: 1, softWrap: false, style: subStyle),
          ),
        ]);
  }
}

Bill smokeBill() {
  // bills saved by the earlier app must keep their total
  for (final m in [
    {'id': 'a', 'design': '300', 'dQty': '2', 'dName': 'B (Star Flex)', 'dSize': '8 x 4', 'iron': '100', 'other': '50',
      'items': [{'d': 'Flex Banner', 'sz': '10 x 6', 'r': '900', 'q': '1', 'u': 'pc', 'm': 'A'}, {'d': 'Star Flex', 'sz': '8 x 4', 'r': '640', 'q': '2', 'u': 'pc', 'm': 'B'}],
      'charges': [{'t': 'Sticks rent', 'q': '10', 'r': '20', 'd': '2', 'm': 'B'}, {'t': 'Transport', 'q': '2', 'r': '75'}, {'t': 'Fitting', 'q': '1', 'r': '400', 'm': 'A (Flex Banner)'}]},
    {'id': 'b', 'flexOn': false, 'design': '500', 'items': [{'d': 'x', 'sz': '1 x 1', 'r': '5', 'u': 'pc'}], 'charges': [{'t': 'Rent', 'q': '3', 'r': '10'}]},
    {'id': 'c', 'flexOn': false, 'offOn': true, 'design': '250', 'items': [{'d': 'Cards', 'k': 'offset', 'r': '2', 'q': '1000'}]},
  ]) {
    final b = Bill.fromJson(m);
    final a = b.t.sub;
    b.tidy();
    final c = b.copy();
    print('RES ${m['id']} $a ${b.t.sub} ${c.t.sub} items=${c.items.map((i) => '${i.dz}/${i.dp}/${i.ch.map((x) => x.t)}').toList()} bill=${c.charges.map((x) => x.t).toList()}');
  }
  final b = Store.i.newBill();
  Store.i.shop.pay = 'payment instructions\nTEST NAME\nA/c 000000000000\nIFSC code TEST0000000\nTEST BANK\nTEST BRANCH.';
  b.occasion = 'Birthday';
  b.cName = 'Ravi Kumar'; b.cPhone = '9000000000'; b.adv = '500';
  b.items
    ..clear()
    ..add(Item(d: 'Flex Banner', sz: '10 x 5', r: '500', q: '1', m: 'Birthday - Ravi', dp: '300', ch: [Charge(r: '1500'), Charge(t: 'Sticks rent', q: '10', r: '20', d: '2')]))
    ..add(Item(d: 'Star Flex', sz: '8 x 4', r: '640', q: '2', m: 'షాప్ ఓపెనింగ్ - సాయి', ch: [Charge(t: 'Gumming', q: '2', r: '100'), Charge(t: 'Transport', r: '200')]));
  b.items.add(Item(k: 'offset', d: 'Bill Books', m: 'Sri Sai Medicals', sz: 'A4', q: '10', r: '180', o: {'copy': '1 + 1', 'sets': '50', 'no': '101', 'col': 'Single colour'}));
  b.items.add(Item(k: 'mic', d: micName, m: 'షాప్ ఓపెనింగ్ - సాయి', o: {'voice':'Male','mins':'2','vr':'500','pf':'MP3','pq':'1','pr':'300','ad':'3','ar':'700','sides':'3','sr':'500','s1z':'4 x 3','s1r':'300','s1d':'200','s2z':'4 x 3','s2r':'300','bat':'150','drv':'200','fuel':'500'}, ch: [Charge(t:'Fitting', r:'300')]));
  b.micOn = true;
  b.items.add(Item(k: 'auto', d: autoName, m: 'Sri Sai Medicals', o: {'aq':'2','ad':'3','sr':'500','sides':'2','s1z':'4 x 3','s1r':'300','s2z':'4 x 3','s2r':'300'}));
  b.autoOn = true;
  b.items.add(Item(k: 'led', d: 'LED Work', m: 'Sri Sai', o: {'type': 'LED letters', 'sz': '10 x 3', 'q': '1', 'r': '12000', 'des': '500'}, ch: [Charge(t: 'Extra fitting', r: '500', m: 'Clamps')]));
  b.items.add(Item(k: 'cutout', d: 'Cutout Work', m: 'Ravi', o: {'type': 'Photo cutout', 'made': 'Vinyl,Iron', 'sz': '6 x 3', 'q': '2', 'r': '1500', 'wel': '400', 'pq': '4', 'pd': '3', 'pr': '20'}));
  b.items.add(Item(k: 'placard', d: 'Placards', m: 'School', o: {'type': 'Sun board', 'sz': '1.5 x 1', 'q': '50', 'r': '60'}));
  b.items.add(Item(k: 'selfie', d: 'Selfie Booth', m: 'Sita wedding', o: {'sz': '8 x 8', 'days': '1', 'on Iron frame': '1', 'it Iron frame': '1500'}));
  b.works.addAll(['led', 'cutout', 'placard', 'selfie']);
  b.offOn = true;
  b.charges.clear();
  return b;
}

Widget smokeJoin() {
  final b = smokeBill();
  Bill part(String k, String no, int c, String adv) => b.only(k)..id = 's$no'..billNo = no..created = c..adv = adv;
  final f = part('flex', '101', 1, '1000');
  f.items.first..q = '3'..ch = [Charge(t: 'Fitting', q: '2', r: '300'), Charge(t: 'Fitting', q: '1', r: '500', sz: '20 x 10')];
  Store.i.bills..clear()..addAll([f, part('offset', '103', 2, ''), part('mic', '104', 3, '2000'), part('led', '98', 0, '')]);
  return const JoinPage();
}

int smokeN = 0;
Future<void> faceCheck() async {
  try {
    await FaceNet.load();
    final src = im.decodeImage((await rootBundle.load('assets/img/owner.jpg')).buffer.asUint8List())!;
    const w = 480, h = 640;
    final p = im.copyResizeCropSquare(src, size: 480), out = Uint8List(w * h * 3 ~/ 2)..fillRange(w * h, w * h * 3 ~/ 2, 128);
    for (var y = 0; y < 480; y++) {
      for (var x = 0; x < 480; x++) {
        final c = p.getPixel(x, y), l = .299 * c.r + .587 * c.g + .114 * c.b;
        out[(y + 80) * w + x] = l.round();
        if (y.isEven && x.isEven) {
          final o = w * h + ((y + 80) ~/ 2) * w + x;
          out[o] = (128 + .713 * (c.r - l)).round().clamp(0, 255);
          out[o + 1] = (128 + .564 * (c.b - l)).round().clamp(0, 255);
        }
      }
    }
    final f = CamFrame(out, w, h, 0);
    final det = FaceDetector(options: FaceDetectorOptions(enableClassification: true, enableLandmarks: true, minFaceSize: .25, performanceMode: FaceDetectorMode.fast));
    final l = await det.processImage(InputImage.fromBytes(bytes: out, metadata: InputImageMetadata(size: const Size(480, 640), rotation: InputImageRotation.rotation0deg, format: InputImageFormat.nv21, bytesPerRow: w)));
    debugPrint('FACE found ${l.length}');
    for (final x in l) {
      final m = FaceNet.marks(x);
      debugPrint('FACE box ${x.boundingBox} yaw ${x.headEulerAngleY} roll ${x.headEulerAngleZ} eyes ${x.leftEyeOpenProbability} ${x.rightEyeOpenProbability} marks ${m != null}');
      if (m != null) debugPrint('FACE numbers ${FaceNet.of(f, m).take(4).toList()}');
    }
  } catch (e) {
    debugPrint('FACE failed $e');
  }
}

Widget smokeMap() {
  final t0 = DateTime.now().millisecondsSinceEpoch;
  final way = <List>[[t0 - 5400000, 14.9132, 79.9929, 1], [t0 - 5300000, 14.9160, 79.9925], [t0 - 5200000, 14.9190, 79.9920], [t0 - 4000000, 14.9190, 79.9920], [t0 - 3900000, 14.9132, 79.9929],
    [t0 - 300000, 14.9132, 79.9929, 1], [t0 - 200000, 14.9140, 79.9905], [t0 - 100000, 14.9150, 79.9880], [t0 - 50000, 14.9155, 79.9870]];
  cloud.fake = (p, b) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    if (!p.startsWith('/owner')) print('TRIPAPI $p ${jsonEncode(b)}');
    if (p == '/trip' && b == null) return {'now': now, 'shop': {'lat': 14.9132, 'lng': 79.9929}, 'trips': [{'id': 'b', 'place': 'Ravi', 'lat': 14.93, 'lng': 79.97, 'on': true, 'start': t0}]};
    if (p.startsWith('/trip')) return {'on': true, 'trip': {}};
    final s = int.parse(Uri.parse('http://x$p').queryParameters['since'] ?? '0');
    final l = [...way, for (var i = 1; i < (now - t0) ~/ 5000; i++) [t0 + i * 5000, 14.9155 + i * .0002, 79.9870 - i * .0003]];
    return {'now': now, 'last': {'t': now}, 'km': 3.4, 'pts': [for (final x in l) if ((x[0] as int) > s) x],
      'trips': [{'id': 'a', 'place': 'School', 'lat': 14.919, 'lng': 79.992, 'start': t0 - 5400000, 'back': t0 - 3900000}, {'id': 'b', 'place': 'Ravi Kumar', 'lat': 14.9300, 'lng': 79.9700, 'start': t0 - 300000, 'on': true}]};
  };
  Track.i.start('b').then((e) => print('TRIPSTART $e'), onError: (e) => print('TRIPSTART ERR $e'));
  return const LiveMapPage(id: '101', name: 'Suresh', phone: '9000000001', shop: {'lat': 14.9132, 'lng': 79.9929});
}

Widget smokePage() {
  smokeJoin();
  for (final b in Store.i.bills.toList()) {
    Store.i.bills.add(b.copy()..id = '${b.id}t'..billNo = '${numOf(b.billNo).round() + 10}'..cName = 'శ్రీ సాయి మెడికల్స్');
  }
  return switch (smokeN) {
    2 => smokeMap(),
    3 => const PinPage(title: 'Put the pin on the place', name: 'Ravi Kumar', at: LatLng(14.9200, 79.9900), from: LatLng(14.9132, 79.9929), button: 'Send here'),
    4 => const Shell(),
    5 => EditorPage(isNew: true, bill: Store.i.newBill(), kind: 'flex'),
    6 => const PrintingPage(),
    7 => Scaffold(body: FutureBuilder(
        future: () async {
          final pdf = await buildStatementPdf(Store.i.bills, Store.i.shop, '2026-12-01', '2026-12-28');
          return (await Printing.raster(pdf, pages: const [0], dpi: 130).first).toPng();
        }(),
        builder: (_, x) => x.hasError ? Text('${x.error}') : x.data == null ? const SizedBox() : Center(child: Image.memory(x.data!)))),
    _ => const Shell(),
  };
}

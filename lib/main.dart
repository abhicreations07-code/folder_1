import 'package:animations/animations.dart';
import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'clips.dart' show voiceBase, voiceToken;
import 'piper.dart' show preparePiper;
import 'cloud.dart';
import 'data.dart';
import 'lock.dart';
import 'login.dart';
import 'screens.dart';
import 'sheets.dart';
import 'ui.dart';
import 'workers.dart';
import 'avatar.dart';
import 'welcome.dart';
import 'notify.dart';
import 'pc.dart';
import 'update.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await Store.i.load();
  // Splash + welcome voice only on the first open of the day.
  final sp = await SharedPreferences.getInstance();
  await cloud.load();
  // the clear voice of the server, for whoever is signed in
  voiceBase = kCloud;
  voiceToken = () => cloud.token ?? '';
  final today = todayStr();
  firstOpenToday = sp.getString('openDay') != today;
  if (firstOpenToday) await sp.setString('openDay', today);
  updater.splash = firstOpenToday;
  runApp(const ManirajApp());
  cloud.start();
  updater.start();
  preparePiper(); // Telugu voices on the phone, fetched once
  AutoLock.i.begin();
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
        home: firstOpenToday ? const Splash() : const HelloPage(),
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
          welcomePopup(context); // at every opening, and spoken every time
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
        offset: const Offset(0, 9),
        child: GestureDetector(
          onTap: () => openEditor(context),
          child: Container(
            width: 60.5,
            height: 60.5,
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
              child: const Icon(Icons.add_rounded, color: Colors.white, size: 30),
            ),
          ),
        ),
      ),
      bottomNavigationBar: Stack(clipBehavior: Clip.none, children: [
        Container(
          // straight from side to side
          decoration: const BoxDecoration(color: Colors.white, boxShadow: [BoxShadow(color: Color(0x0F0B2A6B), blurRadius: 16, offset: Offset(0, -3))]), // no line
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
                      child: Padding(padding: EdgeInsets.only(bottom: 11), child: Text('New Bill', style: _navName)),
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
    if (hm == '10:30' && cloud.owner && n.weekday != DateTime.sunday && _spoken.add('staff$d')) {
      final no = ws.list.where((w) => w.code.isNotEmpty && w.came(d) == null && w.att[d] == null).map((w) => w.name).toList();
      if (no.isNotEmpty && mounted) toast(context, 'Not come yet: ${no.join(', ')}');
    }
    for (final b in Store.i.bills) {
      if (b.done || b.dDate != d || b.dTime != hm || _spoken.contains(b.id)) continue;
      _spoken.add(b.id);
      speakParts(Notify.sayParts(b));
      if (mounted) toast(context, '⏰ ${Notify.nm(b)} గారికి board డెలివరీ ఇవ్వాలి');
    }
  }

  static const _navName = TextStyle(fontSize: 11, height: 1.2, fontWeight: FontWeight.w500, color: Color(0xFF334155));

  /// One place of the bottom bar: the picture and always its name under it.
  Widget _nav(String pic, String l, int i) {
    final sel = tab == i, c = sel ? const Color(0xFF163A9E) : const Color(0xFF334155);
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => go(i),
        child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
          // the owner's own pictures
          // the place where one is: the same picture in blue, a little bolder
          SizedBox(
            height: 28,
            child: Image.asset('assets/img/$pic${sel ? '_b' : ''}.png', width: 25, height: 25, color: c, gaplessPlayback: true, filterQuality: FilterQuality.medium),
          ),
          const SizedBox(height: 3),
          Text(l, style: sel ? _navName.copyWith(fontWeight: FontWeight.w700, color: c) : _navName),
          const SizedBox(height: 11),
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

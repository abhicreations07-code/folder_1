import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'cloud.dart';
import 'cloud_config.dart';
import 'data.dart';
import 'room_sync.dart';
import 'screens/admin.dart';
import 'screens/classes.dart';
import 'screens/favs.dart';
import 'screens/home.dart';
import 'screens/learn.dart';
import 'screens/login.dart';
import 'screens/search.dart';
import 'splash.dart';
import 'ui.dart';
import 'update.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // బొమ్మలు memory లో ఎక్కువ ఉంచు — మళ్ళీ load కాకుండా వెంటనే
  PaintingBinding.instance.imageCache
    ..maximumSize = 2000
    ..maximumSizeBytes = 300 << 20;
  await Store.I.load();
  Cloud.init(); // server — నేపథ్యంలో (యాప్ ఆగకుండా)
  C.light = false; // dark theme మాత్రమే
  SystemChrome.setSystemUIOverlayStyle(kBars);
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  runApp(const ChinnariApp());
}

final shellKey = GlobalKey<ShellState>();

/// పైన time / battery అక్షరాలు — ఎప్పుడూ తెల్లగా
SystemUiOverlayStyle get kBars => SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: C.light ? Brightness.dark : Brightness.light,
      statusBarBrightness: C.light ? Brightness.light : Brightness.dark,
      systemNavigationBarColor: C.nav,
      systemNavigationBarIconBrightness: C.light ? Brightness.dark : Brightness.light,
    );

/// రంగుల మీద (player, splash, login) — ఎప్పుడూ తెల్లని time అక్షరాలు
const kWhiteBars = SystemUiOverlayStyle(
  statusBarColor: Colors.transparent,
  statusBarIconBrightness: Brightness.light,
  statusBarBrightness: Brightness.dark,
);


class ChinnariApp extends StatelessWidget {
  const ChinnariApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: navKey,
      title: 'చిన్నారి',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: C.light ? Brightness.light : Brightness.dark,
        scaffoldBackgroundColor: C.bg,
        colorScheme: C.light
            ? ColorScheme.light(primary: C.blue, secondary: C.gold, surface: C.card)
            : ColorScheme.dark(primary: C.blue, secondary: C.gold, surface: C.card),
        fontFamily: 'Inter', // English — JioHotstar లాంటి అక్షరాలు
        fontFamilyFallback: const ['Noto Sans Telugu', 'Noto Color Emoji'],
        splashFactory: NoSplash.splashFactory,
        highlightColor: Colors.transparent,
        appBarTheme: AppBarTheme(systemOverlayStyle: kBars),
        pageTransitionsTheme: const PageTransitionsTheme(builders: {TargetPlatform.android: FadeScaleTransitions()}),
      ),
      home: const SplashGate(),
      builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(value: kBars, child: child ?? const SizedBox()),
    );
  }
}

/// తెరవగానే: app icon + పేరు మెల్లగా కనిపించి, ఆ తర్వాత యాప్
class SplashGate extends StatefulWidget {
  const SplashGate({super.key});
  @override
  State<SplashGate> createState() => _SplashGateState();
}

class _SplashGateState extends State<SplashGate> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..forward();
  bool _done = false;
  bool _in = Store.I.phone != null;
  bool _hub = false; // మొదటి page (Audio + Class boxes) login కి ఒక్కసారే
  bool _shell = false; // మొదటి page పూర్తిగా కప్పిన తర్వాతే వెనుక Shell
  bool _fromLogin = false;

  // మొదటి page ని Splash / Login మీదే మెల్లగా (fade) తెస్తాం; పూర్తిగా కప్పాక వెనుక Shell —
  // మధ్యలో Home ఒక్క క్షణం కనిపించి blink అవ్వకుండా
  void _showHub() {
    if (_hub) return;
    _hub = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final nav = navKey.currentState;
      if (!mounted) return;
      if (nav == null) return setState(() => _shell = true);
      final r = PageRouteBuilder<void>(settings: const RouteSettings(name: kHubRoute), pageBuilder: (_, __, ___) => const HubPage(), transitionDuration: const Duration(milliseconds: 350), reverseTransitionDuration: const Duration(milliseconds: 300), transitionsBuilder: (_, a, __, c) => FadeTransition(opacity: a, child: c));
      nav.push(r);
      void ready() {
        if (mounted && !_shell && Store.I.phone != null) setState(() => _shell = true);
      }

      r.animation?.addStatusListener((s) {
        if (s == AnimationStatus.completed || s == AnimationStatus.dismissed) ready();
      });
    });
  }

  // Logout అయితే Login పేజీకి
  void _auth() {
    final now = Store.I.phone != null;
    if (now != _in && mounted) {
      setState(() {
        _in = now;
        if (!now) _hub = _shell = false; // మళ్ళీ login అయితే మళ్ళీ మొదటి page
      });
    }
  }

  final Set<String> _warmed = {};
  // Home boxes బొమ్మలు — screen లో వాడే size లోనే (4 చిన్న boxes 500, class boxes 1000)
  void _warmHub() {
    if (!mounted) return;
    for (final e in Store.I.hubImg.entries) {
      final k = '${e.key}|${e.value}';
      if (!_warmed.add(k)) continue;
      final n = int.tryParse(e.key);
      warmImage(context, e.value, width: n != null && n >= 6 && n <= 9 ? 500 : 1000);
    }
  }

  @override
  void initState() {
    super.initState();
    Store.I.addListener(_auth);
    // Splash ఉన్నంతలోనే మొదటి page boxes బొమ్మలు memory లోకి — home తెరవగానే వెంటనే కనిపిస్తాయి
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _warmHub();
      Store.I.addListener(_warmHub); // URLs తర్వాత వచ్చినా వెంటనే memory లోకి
      for (final a in kHubAssets) {
        precacheImage(AssetImage(a), context);
      }
      for (final a in const ['assets/banners/lm_mm.jpg', 'assets/banners/lm_gk.jpg', 'assets/banners/lm_spk.jpg', 'assets/banners/lm_tb.jpg']) {
        precacheImage(ResizeImage(AssetImage(a), width: 500), context);
      }
    });
    Future.delayed(const Duration(milliseconds: 3600), () {
      if (mounted) setState(() => _done = true);
    });
    // a newer build: one card, a little after the opening
    Future.delayed(const Duration(seconds: 7), () {
      if (mounted) checkUpdate(context);
    });
  }

  @override
  void dispose() {
    Store.I.removeListener(_auth);
    Store.I.removeListener(_warmHub);
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final logged = Store.I.phone != null;
    if (_done && logged) {
      if (_shell) return Shell(key: shellKey);
      _showHub(); // అది కప్పే వరకు ఇప్పుడున్న page (Splash / Login) అలాగే
    } else if (_done) {
      _fromLogin = true;
    }
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 450),
      switchInCurve: Curves.easeOut,
      child: _fromLogin ? LoginPage(key: const ValueKey('login'), onDone: () => setState(() => _in = true)) : _splash(),
    );
  }

  Widget _splash() {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      key: const ValueKey('splash'),
      value: const SystemUiOverlayStyle(statusBarColor: Colors.transparent, statusBarIconBrightness: Brightness.light, statusBarBrightness: Brightness.dark, systemNavigationBarColor: Color(0xFF1B6A33), systemNavigationBarIconBrightness: Brightness.light),
      child: Scaffold(
        backgroundColor: const Color(0xFFF4EEF7),
        body: const SplashAnim(),
      ),
    );
  }
}

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => ShellState();
}

class ShellState extends State<Shell> {
  int tab = 0;

  void goTab(BuildContext context, int i) {
    Navigator.of(context).popUntil((r) => r.isFirst);
    setState(() => tab = i);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (tab != 0) {
          goTab(context, 0);
        } else {
          // Home లో back → మొదటి page (Audio + Class boxes)
          Navigator.of(context).push(MaterialPageRoute(settings: const RouteSettings(name: kHubRoute), builder: (_) => const HubPage()));
        }
      },
      child: Scaffold(
        body: IndexedStack(index: tab, children: const [HomeTab(), SearchTab(), ClassesTab(), FavsTab(), AdminTab()]),
        bottomNavigationBar: ValueListenableBuilder<int>(valueListenable: Cloud.tick, builder: (_, __, ___) => BottomBar(current: tab)),
      ),
    );
  }
}

/// కింద Navigation bar — అన్ని పేజీల్లో ఒకేలా
class BottomBar extends StatelessWidget {
  final int current;
  const BottomBar({super.key, this.current = -1});

  static const _items = ['Home', 'Search', 'Classes', 'Favourites', 'Admin'];
  static const _on = [Icons.home_rounded, Icons.search_rounded, Icons.grid_view_rounded, Icons.favorite_rounded, Icons.tune_rounded];
  static const _off = [Icons.home_outlined, Icons.search_rounded, Icons.grid_view_outlined, Icons.favorite_border_rounded, Icons.tune_outlined];

  @override
  Widget build(BuildContext context) {
    final current = this.current >= 0 ? this.current : (shellKey.currentState?.tab ?? 0);
    final hi = C.light ? C.deepBlue : const Color(0xFF6E96EB);
    // Hotstar లాగా — పైన మధ్యలో మెరిసే సన్నని గీత, ఎంచుకున్న దానికి మాత్రమే పేరు, మిగతావి icons మాత్రమే
    // పైన అంచు straight కాదు — మధ్యలో పైకి వంగిన అర్ధ వృత్తం లాగా; రెండు పక్కల వెనుక పేజీ కనిపిస్తుంది
    return Stack(clipBehavior: Clip.none, children: [
      Positioned(left: 0, right: 0, top: -4, height: 5, child: CustomPaint(painter: _ArcLine(C.light ? C.deepBlue : const Color(0xFF2F7BFF), C.nav))),
      Container(
      color: C.nav,
      child: SafeArea(
        top: false,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          SizedBox(
            height: 62,
            child: Row(children: [
              for (var i = 0; i < _items.length; i++)
                // server ఉన్నప్పుడు Admin — admin కి మాత్రమే కనిపిస్తుంది
                if (i != 4 || !Cloud.ready || Cloud.admin || kAdminPhones.contains(Store.I.phone))
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => shellKey.currentState?.goTab(context, i),
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Container(
                          width: 44,
                          height: 30,
                          alignment: Alignment.center,
                          decoration: i == current
                              ? BoxDecoration(shape: BoxShape.circle, boxShadow: [BoxShadow(color: hi.withOpacity(C.light ? .18 : .35), blurRadius: 18, spreadRadius: 1)])
                              : null,
                          child: Icon(i == current ? _on[i] : _off[i], size: i == current ? 26 : 25, color: i == current ? (C.light ? C.deepBlue : Colors.white) : C.dim),
                        ),
                        if (i == current) ...[
                          const SizedBox(height: 2),
                          Text(_items[i], style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: C.text)),
                        ],
                      ]),
                    ),
                  ),
            ]),
          ),
        ]),
      ),
      ),
    ]);
  }
}

class _ArcLine extends CustomPainter {
  final Color c, fill;
  _ArcLine(this.c, this.fill);
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    // మధ్యలో పైకి (y = 0), అంచుల్లో కిందకి (y = h) — మెత్తని వంపు
    // పెద్ద వృత్తంలోని చిన్న ముక్క — మధ్యలో చదునుగా, మెత్తగా (Hotstar లాగా)
    const rise = 4.0;
    final r = (w * w / 4 + rise * rise) / (2 * rise);
    final arc = Path()
      ..moveTo(0, h)
      ..arcToPoint(Offset(w, h), radius: Radius.circular(r), clockwise: true);
    canvas.drawPath(Path.from(arc)..lineTo(w, h + 1)..lineTo(0, h + 1)..close(), Paint()..color = fill);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..isAntiAlias = true
      // reference లాగా — ఎడమ వైపు ప్రకాశవంతమైన నీలం, మధ్యకి fade, కుడి వైపు ముదురు navy
      ..shader = const LinearGradient(
        colors: [Color(0xFF105A99), Color(0xFF1372C6), Color(0xFF1262A8), Color(0xFF12365A), Color(0xFF101D2D), Color(0xFF101D2D)],
        stops: [0, .06, .22, .32, .42, 1],
      ).createShader(Offset.zero & size);
    canvas.drawPath(arc, paint);
  }

  @override
  bool shouldRepaint(_ArcLine o) => o.c != c || o.fill != fill;
}

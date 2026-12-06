import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'data.dart';
import 'screens/admin.dart';
import 'screens/classes.dart';
import 'screens/favs.dart';
import 'screens/home.dart';
import 'ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Store.I.load();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: C.nav,
    systemNavigationBarIconBrightness: Brightness.light,
  ));
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  runApp(const ChinnariApp());
}

final shellKey = GlobalKey<ShellState>();

class ChinnariApp extends StatelessWidget {
  const ChinnariApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'చిన్నారి',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: C.bg,
        colorScheme: const ColorScheme.dark(primary: C.blue, secondary: C.gold, surface: C.card),
        fontFamilyFallback: const ['Noto Sans Telugu', 'Noto Color Emoji'],
        splashFactory: NoSplash.splashFactory,
        highlightColor: Colors.transparent,
        pageTransitionsTheme: const PageTransitionsTheme(builders: {TargetPlatform.android: ZoomPageTransitionsBuilder()}),
      ),
      home: const SplashGate(),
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

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 1700), () {
      if (mounted) setState(() => _done = true);
    });
  }

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 450),
      switchInCurve: Curves.easeOut,
      child: _done ? Shell(key: shellKey) : _splash(),
    );
  }

  Widget _splash() {
    final icon = CurvedAnimation(parent: _a, curve: const Interval(0, .75, curve: Curves.easeOutCubic));
    final text = CurvedAnimation(parent: _a, curve: const Interval(.35, 1, curve: Curves.easeOut));
    return Scaffold(
      key: const ValueKey('splash'),
      backgroundColor: C.bg,
      body: Container(
        decoration: const BoxDecoration(gradient: RadialGradient(center: Alignment(0, -.15), radius: .9, colors: [Color(0xFF1B2246), C.bg])),
        child: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            FadeTransition(
              opacity: icon,
              child: ScaleTransition(
                scale: Tween(begin: .88, end: 1.0).animate(icon),
                child: Container(
                  width: 112,
                  height: 112,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(28),
                    boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 30, offset: Offset(0, 14), spreadRadius: -6)],
                  ),
                  child: ClipRRect(borderRadius: BorderRadius.circular(28), child: Image.asset('assets/icons/app_icon.png', fit: BoxFit.cover)),
                ),
              ),
            ),
            const SizedBox(height: 22),
            FadeTransition(
              opacity: text,
              child: SlideTransition(
                position: Tween(begin: const Offset(0, .25), end: Offset.zero).animate(text),
                child: const Column(children: [
                  Text('చిన్నారి', style: TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w700, letterSpacing: .3)),
                  SizedBox(height: 6),
                  Text('పాటలు  •  Rhymes  •  పద్యాలు', style: TextStyle(color: Color(0xFF9FB0D0), fontSize: 13.5, fontWeight: FontWeight.w400)),
                ]),
              ),
            ),
          ]),
        ),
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
      canPop: tab == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) goTab(context, 0);
      },
      child: Scaffold(
        body: IndexedStack(index: tab, children: const [HomeTab(), ClassesTab(), FavsTab(), AdminTab()]),
        bottomNavigationBar: BottomBar(current: tab),
      ),
    );
  }
}

/// కింద Navigation bar — అన్ని పేజీల్లో ఒకేలా
class BottomBar extends StatelessWidget {
  final int current;
  const BottomBar({super.key, this.current = -1});

  static const _items = ['Home', 'Classes', 'Favourites', 'Admin'];
  static const _on = [Icons.home_rounded, Icons.grid_view_rounded, Icons.favorite_rounded, Icons.tune_rounded];
  static const _off = [Icons.home_outlined, Icons.grid_view_outlined, Icons.favorite_border_rounded, Icons.tune_outlined];

  @override
  Widget build(BuildContext context) {
    final current = this.current >= 0 ? this.current : (shellKey.currentState?.tab ?? 0);
    return Container(
      decoration: const BoxDecoration(color: C.nav, border: Border(top: BorderSide(color: Color(0x14FFFFFF)))),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 62,
          child: Row(children: [
            for (var i = 0; i < _items.length; i++)
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => shellKey.currentState?.goTab(context, i),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      curve: Curves.easeOut,
                      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 2),
                      decoration: BoxDecoration(color: i == current ? const Color(0x296E96EB) : Colors.transparent, borderRadius: BorderRadius.circular(12)),
                      child: Icon(i == current ? _on[i] : _off[i], size: 24, color: i == current ? const Color(0xFFCFE0FF) : const Color(0xFF8C96AA)),
                    ),
                    const SizedBox(height: 3),
                    Text(_items[i], style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w400, color: i == current ? Colors.white : const Color(0xFF8C96AA))),
                  ]),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}

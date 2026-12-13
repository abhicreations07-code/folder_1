import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'data.dart';
import 'screens/family.dart';
import 'screens/home.dart';
import 'screens/khata.dart';
import 'screens/more.dart';
import 'screens/staff.dart';
import 'ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: C.bg2,
    systemNavigationBarIconBrightness: Brightness.light,
  ));
  await Store.I.load();
  runApp(const ManaKhataApp());
}

class ManaKhataApp extends StatelessWidget {
  const ManaKhataApp({super.key});
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Store.I,
      builder: (context, _) => MaterialApp(
        title: 'Mana Khata',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          brightness: Brightness.dark,
          useMaterial3: true,
          fontFamily: 'Inter',
          scaffoldBackgroundColor: C.bg,
          colorScheme: const ColorScheme.dark(primary: C.gold, secondary: C.gold, surface: C.card, onSurface: C.text),
          splashFactory: NoSplash.splashFactory,
          highlightColor: Colors.transparent,
          pageTransitionsTheme: const PageTransitionsTheme(builders: {TargetPlatform.android: _FadeZoom()}),
        ),
        home: const Shell(),
      ),
    );
  }
}

class _FadeZoom extends PageTransitionsBuilder {
  const _FadeZoom();
  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation, Widget child) {
    final c = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
    return FadeTransition(opacity: c, child: ScaleTransition(scale: Tween(begin: .965, end: 1.0).animate(c), child: child));
  }
}

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _tab = 0;

  static const _on = [Icons.space_dashboard_rounded, Icons.menu_book_rounded, Icons.badge_rounded, Icons.family_restroom_rounded, Icons.more_horiz_rounded];
  static const _off = [Icons.space_dashboard_outlined, Icons.menu_book_outlined, Icons.badge_outlined, Icons.family_restroom_outlined, Icons.more_horiz_rounded];

  List<String> get _labels => [t('హోమ్', 'Home'), t('ఖాతా', 'Khata'), t('జీతాలు', 'Staff'), t('కుటుంబం', 'Family'), t('మరిన్ని', 'More')];

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _tab == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _tab = 0);
      },
      child: Scaffold(
        backgroundColor: C.bg,
        body: IndexedStack(index: _tab, children: [
          HomeTab(goTab: (i) => setState(() => _tab = i)),
          const KhataTab(),
          const StaffTab(),
          const FamilyTab(),
          const MorePage(asTab: true),
        ]),
        bottomNavigationBar: Container(
          decoration: const BoxDecoration(
            color: C.bg2,
            border: Border(top: BorderSide(color: C.line, width: .8)),
          ),
          child: SafeArea(
            top: false,
            child: SizedBox(
              height: 64,
              child: Row(children: [
                for (var i = 0; i < 5; i++)
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _tab = i);
                      },
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOut,
                          width: i == _tab ? 56 : 40,
                          height: 30,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            color: i == _tab ? C.gold.withOpacity(.16) : Colors.transparent,
                          ),
                          child: Icon(i == _tab ? _on[i] : _off[i], size: 23, color: i == _tab ? C.gold : C.dim),
                        ),
                        const SizedBox(height: 3),
                        Text(_labels[i],
                            maxLines: 1,
                            style: TextStyle(fontSize: 11, fontWeight: i == _tab ? FontWeight.w600 : FontWeight.w500, color: i == _tab ? C.text : C.dim)),
                      ]),
                    ),
                  ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

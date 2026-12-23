import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'demo.dart';
import 'engine.dart';
import 'home.dart';
import 'ui.dart';

final nav = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(statusBarColor: Colors.transparent, systemNavigationBarColor: K.bg, statusBarIconBrightness: Brightness.light));
  await Engine.init();
  runApp(MaterialApp(title: 'ProCut', debugShowCheckedModeBanner: false, navigatorKey: nav, theme: theme(), home: const HomePage()));
  if (const bool.fromEnvironment('DEMO')) runDemo(nav);
}

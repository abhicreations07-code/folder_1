import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import 'abi_io.dart' if (dart.library.js_interop) 'abi_web.dart';
import 'avatar.dart';
import 'billfile.dart';
import 'ui.dart';

/// The number of this build; 0 in a test build, which never asks for an update.
const kBuild = int.fromEnvironment('BUILD');

/// The version people read: one step more for every app that is given out. The build takes it from here.
const kVersion = '1.1';

/// Says which build everybody should have. It is changed only after a build was checked.
const _url = 'https://raw.githubusercontent.com/abhicreations07-code/folder_1/maniraj-live/update.json';

final updNav = GlobalKey<NavigatorState>();
final updater = Updater._();

class Updater with WidgetsBindingObserver {
  Updater._();
  bool splash = false; // the opening picture is on the screen
  int build = 0;
  String ver = ''; // its version as people read it
  String _apk = '', _old = '';
  List<String> news = const [];
  bool _later = false, _open = false;
  DateTime _asked = DateTime(2000);
  Timer? _wait;

  bool get ready => kBuild > 0 && build > kBuild;

  void start() {
    if (kBuild == 0 || kIsWeb) return; // the website is always the newest
    WidgetsBinding.instance.addObserver(this);
    _look();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed && DateTime.now().difference(_asked).inMinutes >= 30) {
      _later = false;
      _look();
    }
  }

  Future<void> _look() async {
    if (!await check()) {
      // no internet yet: asks again in a minute
      _wait?.cancel();
      _wait = Timer(const Duration(seconds: 60), _look);
      return;
    }
    if (!ready || _later) return;
    // not on top of a bill that is being made: only on the first page
    _wait?.cancel();
    _wait = Timer.periodic(const Duration(seconds: 3), (t) {
      final n = updNav.currentState;
      if (n == null || splash || n.canPop() || _open) return;
      t.cancel();
      show();
    });
  }

  /// Asks which build is the newest. False when there is no internet.
  Future<bool> check() async {
    final c = HttpClient()..connectionTimeout = const Duration(seconds: 12);
    try {
      final r = await (await c.getUrl(Uri.parse(_url))).close().timeout(const Duration(seconds: 20));
      if (r.statusCode != 200) return false;
      final m = jsonDecode(await r.transform(utf8.decoder).join()) as Map;
      build = (m['build'] as num).toInt();
      ver = '${m['ver'] ?? m['build']}';
      _apk = '${m['apk']}';
      _old = '${m['old']}';
      news = [for (final x in (m['news'] as List?) ?? const []) '$x'];
      _asked = DateTime.now();
      return true;
    } catch (_) {
      return false;
    } finally {
      c.close(force: true);
    }
  }

  Future<void> show() async {
    final c = updNav.currentContext;
    if (c == null || _open) return;
    _open = true;
    await showDialog<void>(context: c, barrierColor: const Color(0xB3081030), builder: (_) => const _UpdateBox());
    _open = false;
    _later = true;
  }

  Future<void> tapped(BuildContext c) async {
    if (!await check()) {
      if (c.mounted) toast(c, 'No internet. Try again.');
      return;
    }
    if (ready) return show();
    if (c.mounted) toast(c, 'You have the newest app');
  }

  /// Brings the new app into this app's own cache; [on] gets 0 to 1.
  Future<File> bring(void Function(double) on) async {
    final d = Directory('${(await getTemporaryDirectory()).path}/update');
    await d.create(recursive: true);
    final f = File('${d.path}/Maniraj-$build.apk');
    if (await f.exists()) return f; // it was brought already
    for (final x in d.listSync()) {
      x.deleteSync(recursive: true);
    }
    final part = File('${f.path}.part');
    final c = HttpClient()..connectionTimeout = const Duration(seconds: 20);
    final out = part.openWrite();
    try {
      final r = await (await c.getUrl(Uri.parse(oldPhone ? _old : _apk))).close();
      if (r.statusCode != 200) throw 'status ${r.statusCode}';
      var got = 0;
      await for (final x in r.timeout(const Duration(seconds: 40))) {
        out.add(x);
        got += x.length;
        if (r.contentLength > 0) on(got / r.contentLength);
      }
      await out.flush();
      if (r.contentLength > 0 && got != r.contentLength) throw 'cut off';
    } finally {
      await out.close();
      c.close(force: true);
    }
    return part.rename(f.path);
  }
}

class _UpdateBox extends StatefulWidget {
  const _UpdateBox();
  @override
  State<_UpdateBox> createState() => _UpdateBoxState();
}

class _UpdateBoxState extends State<_UpdateBox> {
  bool busy = false, failed = false, asked = false;
  double got = 0;

  Future<void> _go() async {
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      final f = await updater.bring((v) {
        if (mounted && (v - got > .01 || v >= 1)) setState(() => got = v);
      });
      await BillFile.install(f.path);
      asked = true;
    } catch (_) {
      failed = true;
    }
    if (mounted) setState(() => busy = false);
  }

  static Widget _round(double size) =>
      Container(width: size, height: size, decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0x12FFFFFF)));

  Widget _top() => Container(
        width: double.infinity,
        decoration: const BoxDecoration(
            gradient: LinearGradient(
                begin: Alignment(-.2, -1), end: Alignment(.2, 1), colors: [Color(0xFF1D4ED8), Color(0xFF0B2A6B), Color(0xFF040E30)], stops: [0, .48, 1])),
        child: Stack(clipBehavior: Clip.hardEdge, children: [
          Positioned(left: -60, top: -60, child: _round(150)),
          Positioned(right: -38, bottom: -52, child: _round(120)),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 26, 20, 22),
            child: Column(children: [
              // the owner's round photo with the shop's name beside it, as on the home page
              const Center(child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  OwnerAvatar(size: 62),
                  SizedBox(width: 14),
                  Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('మణిరాజ్', style: TextStyle(fontFamily: 'Ramabhadra', fontSize: 38, height: 1, color: Colors.white)),
                    SizedBox(height: 4),
                    Text('FLEX & OFFSET',
                        style: TextStyle(fontSize: 11.5, height: 1.1, letterSpacing: 2.3, fontWeight: FontWeight.w600, color: Color(0xFFDCE6FF))),
                  ]),
                ]),
              )),
              const SizedBox(height: 18),
              const Text('New update',
                  style: TextStyle(fontSize: 22, height: 1.2, fontWeight: FontWeight.w700, color: Colors.white)),
              const SizedBox(height: 9),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                decoration: BoxDecoration(color: const Color(0x24FFFFFF), borderRadius: BorderRadius.circular(20)),
                child: Text('Version ${updater.ver.isEmpty ? updater.build : updater.ver}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white)),
              ),
            ]),
          ),
        ]),
      );

  /// What is new, all in one box, a few words each.
  Widget _new() => Container(
        margin: const EdgeInsets.only(bottom: 20),
        padding: const EdgeInsets.fromLTRB(16, 13, 16, 5),
        decoration: BoxDecoration(
            color: const Color(0xFFF3F6FF), borderRadius: BorderRadius.circular(20), border: Border.all(color: const Color(0xFFD3DEF7), width: 1.3)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('What is new', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: C.v)),
          const SizedBox(height: 2),
          for (final (i, x) in updater.news.indexed)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: i == updater.news.length - 1 ? null : const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFDCE5F8)))),
              child: Row(children: [
                Container(
                  width: 21,
                  height: 21,
                  decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFDCFCE7)),
                  child: const Icon(Icons.check_rounded, size: 15, color: C.ok),
                ),
                const SizedBox(width: 11),
                Expanded(child: Text(x, style: const TextStyle(fontSize: 15.5, height: 1.25, fontWeight: FontWeight.w600, color: C.ink))),
              ]),
            ),
        ]),
      );

  List<Widget> _loading() => [
        const SizedBox(height: 8),
        Text(got >= 1 ? '100%' : '${(got * 100).round()}%',
            textAlign: TextAlign.center, style: const TextStyle(fontSize: 44, height: 1.1, fontWeight: FontWeight.w800, color: C.nv)),
        Text(got >= 1 ? 'Opening...' : 'Downloading',
            textAlign: TextAlign.center, style: const TextStyle(fontSize: 14.5, color: Color(0xFF475569))),
        const SizedBox(height: 18),
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: LinearProgressIndicator(
              value: got <= 0 ? null : got, minHeight: 12, color: const Color(0xFF16A34A), backgroundColor: const Color(0xFFE8EDF7)),
        ),
        const SizedBox(height: 16),
        const Text('Bills and login stay safe', textAlign: TextAlign.center, style: TextStyle(fontSize: 13.5, color: Color(0xFF64748B))),
        const SizedBox(height: 14),
      ];

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !busy,
        child: Dialog(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          clipBehavior: Clip.antiAlias,
          insetPadding: const EdgeInsets.symmetric(horizontal: 30, vertical: 24),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                _top(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    if (busy)
                      ..._loading()
                    else ...[
                      if (updater.news.isNotEmpty && !failed && !asked) _new(),
                      if (failed || asked)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(4, 4, 4, 18),
                          child: Text(
                              failed
                                  ? 'Could not download. Check the internet and try again.'
                                  : 'If the phone asks, turn on "Allow from this source", come back and tap Install.',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 14, height: 1.4, fontWeight: FontWeight.w500, color: failed ? C.red : C.ink)),
                        ),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(18),
                          gradient: const LinearGradient(
                              begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF16A34A), Color(0xFF12703A)]),
                          boxShadow: const [BoxShadow(color: Color(0x5515803D), blurRadius: 16, offset: Offset(0, 6))],
                        ),
                        child: SizedBox(
                          height: 56,
                          child: TextButton(
                            style: TextButton.styleFrom(
                                foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18))),
                            onPressed: _go,
                            child: Text(failed ? 'Try again' : asked ? 'Install' : 'Update now',
                                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white)),
                          ),
                        ),
                      ),
                      const SizedBox(height: 5),
                      TextButton(
                        style: TextButton.styleFrom(minimumSize: const Size.fromHeight(46)),
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Later', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Color(0xFF64748B))),
                      ),
                    ],
                  ]),
                ),
              ]),
            ),
          ),
        ),
      );
}

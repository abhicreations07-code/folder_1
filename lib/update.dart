import 'dart:async';
import 'dart:convert';
import 'dart:ffi' show Abi;
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import 'billfile.dart';
import 'ui.dart';

/// The number of this build; 0 in a test build, which never asks for an update.
const kBuild = int.fromEnvironment('BUILD');

/// Says which build everybody should have. It is changed only after a build was checked.
const _url = 'https://raw.githubusercontent.com/abhicreations07-code/folder_1/maniraj-live/update.json';

final updNav = GlobalKey<NavigatorState>();
final updater = Updater._();

class Updater with WidgetsBindingObserver {
  Updater._();
  bool splash = false; // the opening picture is on the screen
  int build = 0;
  String _apk = '', _old = '';
  List<String> news = const [];
  bool _later = false, _open = false;
  DateTime _asked = DateTime(2000);
  Timer? _wait;

  bool get ready => kBuild > 0 && build > kBuild;

  void start() {
    if (kBuild == 0) return;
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
      final r = await (await c.getUrl(Uri.parse(Abi.current() == Abi.androidArm ? _old : _apk))).close();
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

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !busy,
        child: Dialog(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          insetPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 26, 22, 12),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Center(
                child: Container(
                  width: 64,
                  height: 64,
                  decoration: const BoxDecoration(shape: BoxShape.circle, gradient: C.heroGrad),
                  child: const Icon(Icons.system_update_rounded, color: Colors.white, size: 32),
                ),
              ),
              const SizedBox(height: 16),
              const Text('New update ready',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: C.nv, letterSpacing: -.3)),
              const SizedBox(height: 5),
              const Text('Your bills and login stay as they are.',
                  textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: C.mute)),
              if (updater.news.isNotEmpty) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 5),
                  decoration: BoxDecoration(color: const Color(0xFFF3F6FF), borderRadius: BorderRadius.circular(16)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    for (final x in updater.news)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 7),
                        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          const Padding(
                              padding: EdgeInsets.only(top: 2, right: 8),
                              child: Icon(Icons.check_circle_rounded, size: 16, color: C.ok)),
                          Expanded(child: Text(x, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500))),
                        ]),
                      ),
                  ]),
                ),
              ],
              const SizedBox(height: 18),
              if (busy) ...[
                Text(got >= 1 ? 'Opening...' : 'Downloading  ${(got * 100).round()}%',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: C.nv)),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(9),
                  child: LinearProgressIndicator(
                      value: got <= 0 ? null : got, minHeight: 9, color: C.ok, backgroundColor: const Color(0xFFE2E8F0)),
                ),
                const SizedBox(height: 24),
              ] else ...[
                if (failed || asked)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                        failed
                            ? 'Could not download. Check the internet and try again.'
                            : 'If the phone asks, turn on "Allow from this source", come back and tap Install.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500, color: failed ? C.red : C.mute)),
                  ),
                PrimaryBtn(failed ? 'Try again' : asked ? 'Install' : 'Update', color: C.ok, onTap: _go),
                const SizedBox(height: 4),
                TextButton(
                  style: TextButton.styleFrom(minimumSize: const Size.fromHeight(46)),
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Later', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: C.mute)),
                ),
              ],
            ]),
          ),
        ),
      );
}

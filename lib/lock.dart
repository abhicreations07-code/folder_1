import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'cloud.dart';
import 'data.dart';
import 'face.dart';
import 'login.dart';
import 'staff.dart';
import 'trip.dart';
import 'ui.dart';
import 'update.dart';

/// The app closes itself when it was not used for a while; the face of the same person opens it again, also without internet.
/// What was open stays open under the lock, so no bill that is being written is lost.
class AutoLock with WidgetsBindingObserver {
  static final i = AutoLock._();
  AutoLock._();

  static const choices = [5, 15, 30, 60, 0];
  static String words(int m) => m == 0 ? 'Never' : m == 60 ? '1 hour' : '$m minutes';

  int mins = 30;
  bool shut = false; // the lock is in front now

  String get _me => cloud.owner ? 'owner' : '${cloud.id}';

  /// Was the app away for so long that it closes?
  static bool due(int? left, int now, int mins) => mins > 0 && left != null && (now - left >= mins * 60000 || now < left - 60000);

  /// [fresh]: the first opening of a day asks for the face anyway.
  Future<void> begin({bool fresh = false}) async {
    WidgetsBinding.instance.addObserver(this);
    mins = (await SharedPreferences.getInstance()).getInt('lock_mins') ?? 30;
    if (!fresh) WidgetsBinding.instance.addPostFrameCallback((_) => _look());
  }

  Future<void> choose(int m) async {
    mins = m;
    await (await SharedPreferences.getInstance()).setInt('lock_mins', m);
  }

  /// The numbers of the face that opened the app, kept only on this phone.
  Future<void> keep(List<double> emb) async {
    if (cloud.role == null) return;
    await (await SharedPreferences.getInstance()).setString('lock_face', jsonEncode({'who': _me, 'e': emb}));
  }

  Future<List<double>?> face() async {
    try {
      final m = jsonDecode((await SharedPreferences.getInstance()).getString('lock_face') ?? 'null');
      if (m is Map && m['who'] == _me) return [for (final x in m['e'] as List) (x as num).toDouble()];
    } catch (_) {}
    return null;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) async {
    if (s == AppLifecycleState.paused && !shut) {
      (await SharedPreferences.getInstance()).setInt('lock_left', DateTime.now().millisecondsSinceEpoch);
    } else if (s == AppLifecycleState.resumed) {
      _look();
    }
  }

  Future<void> _look() async {
    if (shut || cloud.role == null || mins == 0) return;
    final sp = await SharedPreferences.getInstance(), left = sp.getInt('lock_left'), nav = updNav.currentState;
    if (nav == null || shut || !due(left, DateTime.now().millisecondsSinceEpoch, mins)) return;
    if (Track.i.on != null) return; // out on shop work: the phone is in the pocket on purpose
    if (ymd(DateTime.fromMillisecondsSinceEpoch(left!)) != todayStr() && !nav.canPop()) return; // a new day asks for the face itself
    if (await face() == null) return; // this person never used the face on this phone
    shut = true;
    await nav.push(PageRouteBuilder(pageBuilder: (_, __, ___) => const LockPage(), transitionDuration: Duration.zero));
    shut = false;
    await sp.remove('lock_left');
  }
}

class LockPage extends StatefulWidget {
  const LockPage({super.key});
  @override
  State<LockPage> createState() => _LockPageState();
}

class _LockPageState extends State<LockPage> {
  bool open = false;

  Future<void> _scan() async {
    final mine = await AutoLock.i.face(), who = cloud.owner ? ownerName() : '${cloud.name ?? ''}';
    if (!mounted) return;
    if (mine == null) return _email();
    final s = await Navigator.push<FaceShots>(
        context,
        MaterialPageRoute(
            builder: (_) => FaceScanPage(
                register: false,
                title: 'Open the app',
                find: (e) async =>
                    FaceNet.like(FaceNet.unit(mine), FaceNet.unit(e)) >= .6 ? {'name': who} : throw CloudErr(422, 'Face did not match'))));
    if (s == null || !mounted) return;
    if (s.found == null) {
      final again = await failSheet(context, s.err is CloudErr ? s.err as CloudErr : CloudErr(422, ''), true);
      if (again && mounted) _scan();
      return;
    }
    setState(() => open = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.pop(context);
    });
  }

  Future<void> _email() async {
    await cloud.signOut();
    AutoLock.i.shut = false;
    if (mounted) goStart(context);
  }

  @override
  Widget build(BuildContext context) {
    final who = cloud.owner ? ownerName() : '${cloud.name ?? ''}';
    return PopScope(
      canPop: open,
      child: BluePage(back: false, high: 176, face: roundFace(!cloud.owner), children: [
        Panel(
          pad: const EdgeInsets.fromLTRB(20, 62, 20, 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(who,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w800, color: C.nv, letterSpacing: -.3)),
            const SizedBox(height: 3),
            const Text('Show your face to open the app',
                textAlign: TextAlign.center, style: TextStyle(fontSize: 14.5, color: Color(0xFF475569))),
            const SizedBox(height: 16),
            Center(child: GestureDetector(onTap: _scan, child: const ScanDisc(size: 236))),
            const SizedBox(height: 22),
            BigBtn('Scan', color: kAdv, onTap: _scan),
            const SizedBox(height: 6),
            TextButton(
                onPressed: _email,
                child: const Text('Login with email', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: C.v))),
          ]),
        ),
      ]),
    );
  }
}

/// How long without use, chosen by the person.
Future<void> lockSheet(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('Auto logout', style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: C.nv, letterSpacing: -.3)),
            const SizedBox(height: 4),
            const Text('When the app is not used for this time, your face opens it again. Open work is not lost.',
                style: TextStyle(fontSize: 14, height: 1.4, color: Color(0xFF475569))),
            const SizedBox(height: 10),
            for (final m in AutoLock.choices)
              InkWell(
                onTap: () async {
                  await AutoLock.i.choose(m);
                  if (c.mounted) Navigator.pop(c);
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
                  child: Row(children: [
                    Expanded(
                        child: Text(AutoLock.words(m),
                            style: TextStyle(
                                fontSize: 16.5,
                                fontWeight: m == AutoLock.i.mins ? FontWeight.w700 : FontWeight.w500,
                                color: m == AutoLock.i.mins ? C.nv : C.ink))),
                    Icon(m == AutoLock.i.mins ? Icons.check_circle_rounded : Icons.circle_outlined,
                        size: 24, color: m == AutoLock.i.mins ? kGreen : const Color(0xFFCBD5E1)),
                  ]),
                ),
              ),
          ]),
        ),
      ),
    );

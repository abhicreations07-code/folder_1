import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
  final opened = ValueNotifier(0); // counts how often the lock was opened
  bool shut = false; // the lock is in front now

  String get _me => cloud.owner ? 'owner' : '${cloud.id}';

  /// Was the app away for so long that it closes?
  static bool due(int? left, int now, int mins) => mins > 0 && left != null && (now - left >= mins * 60000 || now < left - 60000);

  /// An app that was closed begins with HelloPage, which asks for the login itself.
  Future<void> begin() async {
    WidgetsBinding.instance.addObserver(this);
    mins = (await SharedPreferences.getInstance()).getInt('lock_mins') ?? 30;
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
    if (shut || cloud.role == null || cloud.owner || mins == 0) return; // owner: login లేకుండానే ఎప్పుడూ తెరుచుకుంటుంది
    final sp = await SharedPreferences.getInstance(), left = sp.getInt('lock_left'), nav = updNav.currentState;
    if (nav == null || shut || !due(left, DateTime.now().millisecondsSinceEpoch, mins)) return;
    if (Track.i.on != null) return; // out on shop work: the phone is in the pocket on purpose
    if (await face() == null) return; // this person never used the face on this phone
    shut = true;
    await nav.push(PageRouteBuilder(pageBuilder: (_, __, ___) => const LockPage(), transitionDuration: Duration.zero));
    shut = false;
    await sp.remove('lock_left');
    opened.value++;
  }
}

/// The fingerprint that is kept in the phone. It only opens the app on a phone where the person is signed in;
/// attendance is given with the face alone.
class Finger {
  static const _ch = MethodChannel('maniraj/files');
  static final ready = ValueNotifier(false); // the phone has a sensor and a finger is saved in it

  static Future<void> look() async {
    try {
      ready.value = await _ch.invokeMethod<bool>('canFinger') == true;
    } catch (_) {}
  }

  static Future<bool> ask() async {
    try {
      return await _ch.invokeMethod<bool>('finger', {'title': 'Maniraj Flex login'}) == true;
    } catch (_) {
      return false;
    }
  }
}

/// Is it the face of the person who is signed in on this phone? Works without internet.
Future<bool> sameFace(BuildContext context) async {
  final mine = await AutoLock.i.face(), who = cloud.owner ? ownerName() : '${cloud.name ?? ''}';
  if (mine == null || !context.mounted) return false;
  final s = await Navigator.push<FaceShots>(
      context,
      MaterialPageRoute(
          builder: (_) => FaceScanPage(
              register: false,
              title: 'Login',
              find: (e) async =>
                  FaceNet.like(FaceNet.unit(mine), FaceNet.unit(e)) >= .62 ? {'name': who} : throw CloudErr(422, 'Face did not match'))));
  if (s == null || !context.mounted) return false;
  if (s.found != null) return true;
  final again = await failSheet(context, s.err is CloudErr ? s.err as CloudErr : CloudErr(422, ''), true);
  if (!again || !context.mounted) return false;
  return sameFace(context);
}

class LockPage extends StatefulWidget {
  const LockPage({super.key});
  @override
  State<LockPage> createState() => _LockPageState();
}

class _LockPageState extends State<LockPage> {
  bool open = false;

  @override
  void initState() {
    super.initState();
    Finger.look();
  }

  Future<void> _scan() async {
    if (await AutoLock.i.face() == null) return _email();
    if (!mounted || !await sameFace(context) || !mounted) return;
    _in();
  }

  Future<void> _touch() async {
    if (await Finger.ask() && mounted) _in();
  }

  void _in() {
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
      child: FacePage(
        back: false,
        name: who,
        onScan: _scan,
        end: Column(children: [
          ValueListenableBuilder(
            valueListenable: Finger.ready,
            builder: (_, ok, __) => !ok
                ? const SizedBox()
                : Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                          foregroundColor: C.nv,
                          minimumSize: const Size(210, 54),
                          side: const BorderSide(color: Color(0xFFC9D5EA), width: 1.2),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18))),
                      onPressed: _touch,
                      icon: const Icon(Icons.fingerprint_rounded, size: 27),
                      label: const Text('Fingerprint', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                    ),
                  ),
          ),
          TextButton(onPressed: _email, child: const Text('Login problem?', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500, color: C.v))),
        ]),
      ),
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
            const Text('Auto logout', style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: C.ink, letterSpacing: -.3)),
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

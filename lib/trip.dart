import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'cloud.dart';
import 'login.dart';
import 'staff.dart';
import 'ui.dart';

/// Metres between two places.
double metres(double aLat, double aLng, double bLat, double bLng) {
  const r = pi / 180;
  final x = (bLng - aLng) * r * cos((aLat + bLat) / 2 * r), y = (bLat - aLat) * r;
  return sqrt(x * x + y * y) * 6371000;
}

String farText(double m) => m < 950 ? '${max(10, (m / 10).round() * 10)} m' : '${(m / 1000).toStringAsFixed(1)} km';

/// Work outside, on the staff member's phone.
/// Where the phone is, is read only after the staff member taps Start, with a notice that stays in sight all the time,
/// and it ends with Back at shop. Nothing is read before, after or in secret.
class Track extends ChangeNotifier {
  static final i = Track._();
  Track._();

  List<Map> trips = [];
  Map? shop;
  String? on; // the trip that is going on now, on this phone
  String day = '';
  bool off = false; // the phone's location is switched off
  int skew = 0; // the server's clock against this phone's
  double? lat, lng;
  final List<List<num>> _way = [];
  StreamSubscription<Position>? _sub;
  StreamSubscription<ServiceStatus>? _gps;
  Timer? _t;
  bool _sending = false, _loaded = false, _far = false;
  int _lastPos = 0, _near = 0, _saved = 0;

  int get _now => DateTime.now().millisecondsSinceEpoch + skew;

  Future<void> _load() async {
    if (_loaded) return;
    _loaded = true;
    final sp = await SharedPreferences.getInstance();
    try {
      final m = jsonDecode(sp.getString('trip_on') ?? 'null');
      if (m is! Map) return;
      on = '${m['trip']}';
      day = '${m['day']}';
      skew = (m['skew'] as num?)?.toInt() ?? 0;
      _far = m['far'] == true;
      for (final p in (jsonDecode(sp.getString('trip_way') ?? '[]') as List)) {
        _way.add((p as List).cast<num>());
      }
    } catch (_) {}
  }

  Future<void> _keep() async {
    final sp = await SharedPreferences.getInstance();
    if (on == null) {
      await sp.remove('trip_on');
      await sp.remove('trip_way');
    } else {
      await sp.setString('trip_on', jsonEncode({'trip': on, 'day': day, 'skew': skew, 'far': _far}));
      await sp.setString('trip_way', jsonEncode(_way));
    }
  }

  /// What the owner sent, and whether a trip is still going on (also after the app was closed and opened again).
  Future<void> refresh() async {
    await _load();
    try {
      final m = await cloud.api('GET', '/trip');
      skew = (m['now'] as num).toInt() - DateTime.now().millisecondsSinceEpoch;
      trips = ((m['trips'] as List?) ?? []).cast<Map>();
      shop = m['shop'] as Map?;
      if (on != null) {
        final x = trips.where((t) => t['id'] == on);
        if (x.isNotEmpty && x.first['on'] != true) await _stop();
      }
      if (on != null && _sub == null) _listen();
    } on CloudErr catch (_) {
      if (on != null && _sub == null) _listen(); // no internet: the way is kept on the phone until it comes
    }
    notifyListeners();
  }

  /// Returns what went wrong, or null.
  Future<String?> start(String id) async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      await Geolocator.openLocationSettings();
      return 'Switch on Location, then tap Start again.';
    }
    var p = await Geolocator.checkPermission();
    if (p == LocationPermission.denied) p = await Geolocator.requestPermission();
    if (p == LocationPermission.deniedForever) {
      await Geolocator.openAppSettings();
      return 'Allow Location for this app, then tap Start again.';
    }
    if (p == LocationPermission.denied) return 'Without Location the trip cannot start.';
    try {
      final d = todayStr2(_now);
      await cloud.api('POST', '/trip', {'kind': 'start', 'trip': id, 'day': d});
      on = id;
      day = d;
      _way.clear();
      _far = false;
      _near = 0;
      await _keep();
      _listen();
      await refresh();
      return null;
    } on CloudErr catch (e) {
      return e.msg;
    }
  }

  Future<String?> reached() => _tell('reached');

  Future<String?> back() async {
    await _send();
    final e = await _tell('back');
    if (e == null) await _stop();
    await refresh();
    return e;
  }

  Future<String?> _tell(String kind) async {
    if (on == null) return null;
    try {
      await cloud.api('POST', '/trip', {'kind': kind, 'trip': on, 'day': day});
      await refresh();
      return null;
    } on CloudErr catch (e) {
      return e.msg;
    }
  }

  /// Also when the staff member logs out of the app.
  Future<void> _stop() async {
    on = null;
    _way.clear();
    await _sub?.cancel();
    await _gps?.cancel();
    _sub = null;
    _gps = null;
    _t?.cancel();
    _t = null;
    off = false;
    await _keep();
    notifyListeners();
  }

  Future<void> logout() async {
    await _load();
    if (on != null) {
      await _send();
      try {
        await cloud.api('POST', '/trip', {'kind': 'back', 'trip': on, 'day': day});
      } catch (_) {}
    }
    await _stop();
    trips = [];
  }

  void _listen() {
    _sub?.cancel();
    _sub = Geolocator.getPositionStream(
      locationSettings: AndroidSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 6,
        intervalDuration: const Duration(seconds: 3),
        // the notice stays while the trip goes on, so that it is never hidden from the staff member
        foregroundNotificationConfig: const ForegroundNotificationConfig(
          notificationTitle: 'You are out on shop work',
          notificationText: 'The owner can see where you are. Tap Back at shop in the app to stop.',
          notificationChannelName: 'Shop work outside',
          enableWakeLock: true,
          setOngoing: true,
        ),
      ),
    ).listen(_see, onError: (_) {
      off = true;
      notifyListeners();
    });
    _gps?.cancel();
    _gps = Geolocator.getServiceStatusStream().listen((s) {
      off = s == ServiceStatus.disabled;
      notifyListeners();
    }, onError: (_) {});
    _t?.cancel();
    _t = Timer.periodic(const Duration(seconds: 7), (_) => _send());
  }

  void _see(Position p) {
    if (on == null || p.accuracy > 65) return;
    off = false;
    final first = lat == null;
    lat = p.latitude;
    lng = p.longitude;
    _lastPos = _now;
    _add();
    if (first) _send();
    final s = shop;
    if (s != null) {
      final m = metres(lat!, lng!, (s['lat'] as num).toDouble(), (s['lng'] as num).toDouble());
      if (m > 300) _far = true;
      _near = m < 90 ? (_near == 0 ? _now : _near) : 0;
    }
    notifyListeners();
  }

  void _add() => _way.add([_now, double.parse(lat!.toStringAsFixed(6)), double.parse(lng!.toStringAsFixed(6))]);

  Future<void> _send() async {
    if (on == null || _sending) return;
    // back at the shop for two minutes, and forgot to say so: it ends by itself
    if (_far && _near > 0 && _now - _near > 120000) {
      _near = 0;
      _far = false;
      if (await _tell('back') == null) await _stop();
      return;
    }
    // standing still: say now and then that all is well
    if (lat != null && _now - _lastPos > 45000) {
      _lastPos = _now;
      _add();
    }
    if (_way.isEmpty && !off) return;
    _sending = true;
    final part = _way.take(2500).toList();
    try {
      final r = await cloud.api('POST', '/trip/pts', {'trip': on, 'day': day, 'pts': part, 'off': off});
      _way.removeRange(0, min(part.length, _way.length));
      if (r['on'] != true) await _stop();
    } on CloudErr catch (e) {
      if (e.status == 400) _way.clear();
      // no internet: everything is sent the next time
    } finally {
      _sending = false;
    }
    if (on != null && _now - _saved > 30000) {
      _saved = _now;
      await _keep();
    }
  }
}

String todayStr2(int ms) => DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true).add(const Duration(minutes: 330)).toIso8601String().substring(0, 10);

/// The way in Google Maps, with the voice telling where to turn.
Future<void> openWay(BuildContext c, Map to) async {
  final at = '${to['lat']},${to['lng']}';
  for (final u in ['google.navigation:q=$at&mode=l', 'https://www.google.com/maps/dir/?api=1&destination=$at&travelmode=two-wheeler']) {
    try {
      if (await launchUrl(Uri.parse(u), mode: LaunchMode.externalApplication)) return;
    } catch (_) {}
  }
  if (c.mounted) toast(c, 'Google Maps did not open');
}

/// On the staff member's page: where the owner sends him.
class TripBox extends StatefulWidget {
  const TripBox({super.key});
  @override
  State<TripBox> createState() => _TripBoxState();
}

class _TripBoxState extends State<TripBox> {
  bool busy = false;

  Future<void> _do(Future<String?> Function() f) async {
    if (busy) return;
    setState(() => busy = true);
    final e = await f();
    if (!mounted) return;
    setState(() => busy = false);
    if (e != null) toast(context, e);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Track.i,
        builder: (context, _) {
          final k = Track.i;
          final open = k.trips.where((t) => t['back'] == null && (t['start'] == null || t['on'] == true)).toList();
          if (open.isEmpty) return const SizedBox.shrink();
          final now = open.firstWhere((t) => t['id'] == k.on, orElse: () => open.first);
          final going = now['id'] == k.on, there = now['reached'] != null, what = '${now['what'] ?? ''}';
          final m = going && k.lat != null
              ? metres(k.lat!, k.lng!, (now['lat'] as num).toDouble(), (now['lng'] as num).toDouble())
              : null;
          return Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Panel(
              pad: const EdgeInsets.fromLTRB(16, 16, 16, 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Image.asset('assets/img/${going ? 'm_bike' : 'm_go'}.png', width: 44, height: 44),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(there ? 'You reached' : going ? 'You are going to' : 'Owner sent you to',
                          style: const TextStyle(fontSize: 13, color: Color(0xFF475569))),
                      Text('${now['place']}',
                          style: const TextStyle(fontSize: 19, height: 1.25, fontWeight: FontWeight.w700, color: C.ink)),
                      if (what.isNotEmpty) Text(what, style: const TextStyle(fontSize: 14, height: 1.35, color: C.ink)),
                    ]),
                  ),
                  if (m != null && !there)
                    Text(farText(m), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: C.v)),
                ]),
                const SizedBox(height: 14),
                if (k.off && going)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 12),
                    child: Text('Location is off on this phone. Switch it on.',
                        style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: kBorrow)),
                  ),
                if (!going)
                  BigBtn('Start', busy: busy, color: kAdv, onTap: () => _do(() => k.start('${now['id']}')))
                else ...[
                  Row(children: [
                    Expanded(child: _line('Way in Google Maps', Icons.near_me_outlined, () => openWay(context, now))),
                    if (!there) ...[
                      const SizedBox(width: 10),
                      Expanded(child: _line('Reached', Icons.check_rounded, () => _do(k.reached))),
                    ],
                  ]),
                  const SizedBox(height: 10),
                  BigBtn('Back at shop', busy: busy, color: C.nv, onTap: () => _do(k.back)),
                ],
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.fromLTRB(13, 11, 13, 11),
                  decoration: BoxDecoration(color: const Color(0xFFEEF3FF), borderRadius: BorderRadius.circular(14)),
                  child: Text(
                      going
                          ? 'The owner can see where you are now. It stops when you tap Back at shop, or by itself when you are back.'
                          : 'From Start until Back at shop, the owner can see where you are and the way you went. It is kept for 30 days. At other times nothing is seen.',
                      style: const TextStyle(fontSize: 13, height: 1.45, color: Color(0xFF334155))),
                ),
                if (open.length > 1)
                  Padding(
                    padding: const EdgeInsets.only(top: 11),
                    child: Text('Next: ${[for (final t in open) if (t != now) '${t['place']}'].join(', ')}',
                        style: const TextStyle(fontSize: 13.5, color: Color(0xFF475569))),
                  ),
              ]),
            ),
          );
        },
      );

  Widget _line(String t, IconData ic, VoidCallback on) => Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: Color(0xFFCBD5E1), width: 1.2)),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: on,
          child: SizedBox(
            height: 48,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(ic, size: 19, color: C.nv),
                  const SizedBox(width: 7),
                  Text(t, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: C.ink)),
                ]),
              ),
            ),
          ),
        ),
      );
}

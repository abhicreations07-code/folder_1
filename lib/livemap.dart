import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:url_launcher/url_launcher.dart';

import 'cloud.dart';
import 'data.dart';
import 'login.dart';
import 'printing.dart';
import 'staff.dart';
import 'trip.dart';
import 'ui.dart';

/// Free map of OpenStreetMap, without a key: https://openfreemap.org
const _style = 'https://tiles.openfreemap.org/styles/liberty';
const _kavali = LatLng(14.9132, 79.9929);
@visibleForTesting
bool plainMap = false; // a page test has no phone to draw the map on

double _d(dynamic v) => (v as num).toDouble();
LatLng _at(Map m) => LatLng(_d(m['lat']), _d(m['lng']));
double _far(LatLng a, LatLng b) => metres(a.latitude, a.longitude, b.latitude, b.longitude);
String _mins(int ms) {
  final m = max(1, (ms / 60000).round());
  return m < 60 ? '$m min' : '${m ~/ 60} h ${m % 60} m';
}

Future<dynamic> _web(String url) async {
  if (kIsWeb) {
    try {
      final r = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 12));
      return r.statusCode == 200 ? jsonDecode(utf8.decode(r.bodyBytes)) : null;
    } catch (_) {
      return null;
    }
  }
  final c = HttpClient()..connectionTimeout = const Duration(seconds: 10);
  c.userAgent = 'ManirajFlexApp/2.0 (+https://github.com/abhicreations07-code/folder_1)';
  try {
    final r = await (await c.getUrl(Uri.parse(url))).close().timeout(const Duration(seconds: 12));
    if (r.statusCode != 200) return null;
    return jsonDecode(await r.transform(utf8.decoder).join());
  } catch (_) {
    return null;
  } finally {
    c.close(force: true);
  }
}

/// A place somewhere on the map.
class Place {
  final String name, sub;
  final double lat, lng;
  const Place(this.name, this.lat, this.lng, [this.sub = '']);
}

/// Numbers in a Google Maps link, or typed as "14.91, 79.99".
Place? placeIn(String t) {
  const n = r'(-?\d{1,3}\.\d{3,})';
  for (final r in ['!3d$n!4d$n', '@$n,$n', '(?:q|query|ll|destination)=(?:loc:)?$n(?:,|%2C)\\+?$n', '^\\s*$n\\s*,\\s*$n\\s*\$', 'search/$n,\\+?$n']) {
    final m = RegExp(r).firstMatch(t);
    if (m == null) continue;
    final a = double.parse(m[1]!), b = double.parse(m[2]!);
    if (a.abs() <= 90 && b.abs() <= 180) return Place('', a, b);
  }
  return null;
}

/// The short link that WhatsApp and Google Maps give is followed to the long one with the numbers.
Future<Place?> placeOfLink(String url) async {
  if (kIsWeb) return placeIn(Uri.decodeFull(url)); // a browser may not follow the short links
  final c = HttpClient()..connectionTimeout = const Duration(seconds: 10);
  try {
    var u = Uri.parse(url);
    for (var i = 0; i < 6; i++) {
      final p = placeIn(Uri.decodeFull(u.toString()));
      if (p != null) return p;
      if (!RegExp(r'(^|\.)(google\.[a-z.]+|goo\.gl|g\.co)$').hasMatch(u.host)) return null;
      final r = await (await c.getUrl(u)
            ..followRedirects = false)
          .close()
          .timeout(const Duration(seconds: 10));
      final to = r.headers.value('location');
      if (to == null) return placeIn(await r.transform(const Utf8Decoder(allowMalformed: true)).join());
      u = u.resolve(to);
    }
  } catch (_) {
  } finally {
    c.close(force: true);
  }
  return null;
}

Widget _map({required LatLng at, double zoom = 15, void Function(MapLibreMapController)? made, VoidCallback? ready, void Function(CameraPosition)? move, VoidCallback? touched, Point? info}) =>
    plainMap
        ? const ColoredBox(color: Color(0xFFEAF0F6), child: SizedBox.expand())
        : MapLibreMap(
            styleString: _style,
            initialCameraPosition: CameraPosition(target: at, zoom: zoom),
            onMapCreated: made,
            onStyleLoadedCallback: ready,
            trackCameraPosition: move != null,
            onCameraMove: move,
            onCameraMoveStarted: touched == null ? null : (r) => r == CameraMoveReason.gesture ? touched() : null,
            rotateGesturesEnabled: false,
            tiltGesturesEnabled: false,
            compassEnabled: false,
            attributionButtonPosition: AttributionButtonPosition.bottomLeft,
            attributionButtonMargins: info,
          );

/// White box with a back button that floats over a map.
Widget _floatTop(BuildContext c, String t, [Widget? right]) => SafeArea(
      child: Container(
        margin: const EdgeInsets.fromLTRB(14, 10, 14, 0),
        height: 56,
        padding: const EdgeInsets.only(left: 4, right: 14),
        decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            boxShadow: const [BoxShadow(color: Color(0x290B2A6B), blurRadius: 14, offset: Offset(0, 4))]),
        child: Row(children: [
          IconButton(onPressed: () => Navigator.maybePop(c), icon: const Icon(Icons.arrow_back_rounded, color: C.nv)),
          const SizedBox(width: 4),
          Expanded(
              child: Text(t,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 17.5, fontWeight: FontWeight.w700, color: C.ink))),
          if (right != null) right,
        ]),
      ),
    );

Widget _chip(String t, Color fg, Color bg) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
      child: Text(t, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: fg)),
    );

const _small = TextStyle(fontSize: 13.5, height: 1.35, color: Color(0xFF475569));

/* ---------------- EVERYBODY ---------------- */

/// Who is outside now. The owner sends staff from here.
class LiveStaffPage extends StatefulWidget {
  const LiveStaffPage({super.key});
  @override
  State<LiveStaffPage> createState() => _LiveStaffPageState();
}

class _LiveStaffPageState extends State<LiveStaffPage> {
  Map? m;
  String? err;
  Timer? t;

  @override
  void initState() {
    super.initState();
    _load();
    t = Timer.periodic(const Duration(seconds: 10), (_) => _load());
  }

  @override
  void dispose() {
    t?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    if (!cloud.owner) return;
    try {
      final x = await cloud.api('GET', '/owner/trips');
      if (!mounted) return;
      setState(() {
        m = x;
        err = null;
      });
    } on CloudErr catch (e) {
      if (mounted) setState(() => err = e.msg);
    }
  }

  Future<void> _shop() async {
    final s = m?['shop'] as Map?;
    LatLng at = s == null ? _kavali : _at(s);
    if (s == null) {
      try {
        // the owner is mostly in the shop when this is set
        if (await Geolocator.checkPermission() == LocationPermission.denied) await Geolocator.requestPermission();
        final p = await Geolocator.getCurrentPosition(
            locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 8)));
        at = LatLng(p.latitude, p.longitude);
      } catch (_) {}
    }
    if (!mounted) return;
    final r = await Navigator.push<Place>(context,
        MaterialPageRoute(builder: (_) => PinPage(title: 'Put the pin on the shop', name: 'Our shop', at: at, shop: true, button: 'Shop is here')));
    if (r == null) return;
    try {
      await cloud.api('POST', '/owner/shop', {'lat': r.lat, 'lng': r.lng});
      if (mounted) toast(context, 'Shop place saved');
      _load();
    } on CloudErr catch (e) {
      if (mounted) toast(context, e.msg);
    }
  }

  Future<void> _send() async {
    final s = ((m?['staff'] as List?) ?? []).cast<Map>();
    if (m?['shop'] == null) return _shop();
    if (s.isEmpty) return toast(context, 'First a staff member must register, and you say OK.');
    await Navigator.push(context, MaterialPageRoute(builder: (_) => SendPage(staff: s, shop: _at(m!['shop'] as Map), places: _places)));
    _load();
  }

  List<Place> get _places => [for (final p in ((m?['places'] as List?) ?? []).cast<Map>()) Place('${p['place']}', _d(p['lat']), _d(p['lng']))];

  @override
  Widget build(BuildContext context) {
    final staff = ((m?['staff'] as List?) ?? []).cast<Map>();
    return Scaffold(
      backgroundColor: const Color(0xFFF6F8FD),
      appBar: blueBar('Live map'),
      body: !cloud.owner
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(30),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Image.asset('assets/img/m_bike.png', width: 90),
                  const SizedBox(height: 14),
                  const Text('Login to see your staff on the map.',
                      textAlign: TextAlign.center, style: TextStyle(fontSize: 16, height: 1.4, color: C.ink)),
                  const SizedBox(height: 18),
                  BigBtn('Login', onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LoginPage()))),
                ]),
              ),
            )
          : m == null
              ? Center(
                  child: err == null
                      ? const CircularProgressIndicator(color: C.nv)
                      : Padding(padding: const EdgeInsets.all(30), child: Text(err!, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, color: C.ink))))
              : RefreshIndicator(
                  color: C.nv,
                  onRefresh: _load,
                  child: ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 24), physics: const AlwaysScrollableScrollPhysics(), children: [
                    if (m!['shop'] == null)
                      Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(16),
                        decoration: softBox(22),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          Row(children: [
                            Image.asset('assets/img/m_shop.png', width: 34),
                            const SizedBox(width: 13),
                            const Expanded(
                                child: Text('First show where your shop is. Only once.',
                                    style: TextStyle(fontSize: 16, height: 1.35, fontWeight: FontWeight.w600, color: C.ink))),
                          ]),
                          const SizedBox(height: 14),
                          BigBtn('Set shop place', onTap: _shop),
                        ]),
                      ),
                    if (staff.isEmpty)
                      Container(
                          padding: const EdgeInsets.all(18),
                          decoration: softBox(22),
                          child: const Text('No staff login yet. The staff member registers on his own phone in this app, and you say OK.',
                              style: TextStyle(fontSize: 15, height: 1.45, color: C.ink))),
                    for (final s in staff) _row(s),
                    if (m!['shop'] != null)
                      Center(
                          child: TextButton(
                              onPressed: _shop,
                              child: const Text('Change shop place', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500, color: C.v)))),
                    const Center(child: Text('Map: OpenStreetMap, OpenFreeMap, OSRM', style: TextStyle(fontSize: 11, color: Color(0xFF64748B)))),
                  ]),
                ),
      bottomNavigationBar: !cloud.owner || m == null
          ? null
          : SafeArea(child: Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 12), child: BigBtn('Send staff', color: kAdv, onTap: _send))),
    );
  }

  Widget _row(Map s) {
    final trips = (s['trips'] as List).cast<Map>(), now = (m!['now'] as num).toInt();
    final on = trips.where((t) => t['on'] == true), wait = trips.where((t) => t['start'] == null), last = s['last'] as Map?;
    final seen = last == null ? null : now - (last['t'] as num).toInt();
    final lost = on.isNotEmpty && (last?['off'] == 1 || seen == null || seen > 180000);
    final done = trips.where((t) => t['back'] != null);
    final (what, chip) = on.isNotEmpty
        ? (
            on.first['reached'] != null ? 'At ${on.first['place']}' : 'Going to ${on.first['place']}',
            lost
                ? _chip(last?['off'] == 1 ? 'Location off' : 'No signal', const Color(0xFF92400E), const Color(0xFFFEF3C7))
                : _chip('Outside', kAdv, const Color(0xFFDCFCE7)),
          )
        : wait.isNotEmpty
            ? ('Sent to ${wait.first['place']}, not started', _chip('Waiting', const Color(0xFF1D4ED8), const Color(0xFFE8EFFF)))
            : (done.isEmpty ? 'No work outside today' : 'Came back ${clock((done.last['back'] as num).toInt())}',
                _chip('At shop', const Color(0xFF334155), const Color(0xFFE8ECF3)));
    final name = '${s['name']}', km = _d(s['km'] ?? 0);
    return Container(
      margin: const EdgeInsets.only(bottom: 11),
      decoration: softBox(22),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: () async {
            await Navigator.push(context, MaterialPageRoute(builder: (_) => LiveMapPage(id: '${s['id']}', name: name, phone: '${s['phone'] ?? ''}', shop: m!['shop'] as Map?)));
            _load();
          },
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
            child: Row(children: [
              on.isNotEmpty
                  ? Image.asset('assets/img/m_bike.png', width: 46, height: 46)
                  : CircleAvatar(
                      radius: 23,
                      backgroundColor: const Color(0xFFE8EFFF),
                      child: Text(name.isEmpty ? '?' : name.characters.first.toUpperCase(),
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: C.ink))),
              const SizedBox(width: 13),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(name, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600, color: C.ink)),
                  Text(what, maxLines: 2, overflow: TextOverflow.ellipsis, style: _small),
                  if (on.isNotEmpty && seen != null || km > 0)
                    Text([if (on.isNotEmpty && seen != null) 'Seen ${seen < 60000 ? 'now' : '${_mins(seen)} ago'}', if (km > 0) 'today $km km'].join(' · '),
                        style: const TextStyle(fontSize: 12.5, height: 1.4, color: Color(0xFF64748B))),
                ]),
              ),
              const SizedBox(width: 8),
              chip,
            ]),
          ),
        ),
      ),
    );
  }
}

/* ---------------- SEND ---------------- */

class SendPage extends StatefulWidget {
  final List<Map> staff;
  final LatLng shop;
  final List<Place> places;
  const SendPage({super.key, required this.staff, required this.shop, required this.places});
  @override
  State<SendPage> createState() => _SendPageState();
}

class _SendPageState extends State<SendPage> {
  late String who = '${widget.staff.first['id']}';
  final what = TextEditingController();
  Place? to;
  bool busy = false;

  Map get _s => widget.staff.firstWhere((s) => '${s['id']}' == who);

  Future<void> _go() async {
    final p = to;
    if (p == null) return toast(context, 'Choose the place');
    setState(() => busy = true);
    try {
      await cloud.api('POST', '/owner/send', {'id': who, 'place': p.name, 'lat': p.lat, 'lng': p.lng, 'what': what.text.trim()});
      if (!mounted) return;
      toast(context, 'Sent to ${_s['name']}. He taps Start on his phone.');
      Navigator.pop(context);
    } on CloudErr catch (e) {
      if (mounted) {
        setState(() => busy = false);
        toast(context, e.msg);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget head(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(2, 18, 2, 10),
        child: Text(t, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: Color(0xFF111827))));
    final p = to;
    return Scaffold(
      backgroundColor: const Color(0xFFF6F8FD),
      appBar: blueBar('Send staff'),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 20), children: [
        head('Who?'),
        Wrap(spacing: 9, runSpacing: 9, children: [
          for (final s in widget.staff)
            GestureDetector(
              onTap: () => setState(() => who = '${s['id']}'),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                width: (MediaQuery.of(context).size.width - 32 - 18) / 3 - .5,
                padding: const EdgeInsets.fromLTRB(6, 13, 6, 11),
                decoration: BoxDecoration(
                  color: '${s['id']}' == who ? const Color(0xFFE8EFFF) : Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: '${s['id']}' == who ? C.v : Colors.transparent, width: 1.4),
                  boxShadow: const [BoxShadow(color: Color(0x140B2A6B), blurRadius: 9, offset: Offset(0, 2))],
                ),
                child: Column(children: [
                  Image.asset('assets/img/k_man.png', width: 38),
                  const SizedBox(height: 7),
                  Text('${s['name']}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: C.ink)),
                ]),
              ),
            ),
        ]),
        head('Where?'),
        Container(
          decoration: softBox(20),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () async {
                final r = await Navigator.push<Place>(
                    context, MaterialPageRoute(builder: (_) => PlacePage(shop: widget.shop, before: widget.places)));
                if (r != null && mounted) setState(() => to = r);
              },
              child: Padding(
                padding: const EdgeInsets.fromLTRB(15, 15, 12, 15),
                child: Row(children: [
                  Image.asset('assets/img/m_pin.png', width: 28),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(p?.name ?? 'Choose the place',
                          style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600, color: p == null ? const Color(0xFF64748B) : C.nv)),
                      if (p != null) Text('${farText(_far(widget.shop, LatLng(p.lat, p.lng)))} from shop', style: _small),
                    ]),
                  ),
                  const Icon(Icons.chevron_right_rounded, color: Color(0xFF94A3B8)),
                ]),
              ),
            ),
          ),
        ),
        head('For what?'),
        Container(
          decoration: softBox(20),
          child: TextField(
            controller: what,
            maxLength: 120,
            textCapitalization: TextCapitalization.sentences,
            style: const TextStyle(fontSize: 16, color: C.ink),
            decoration: const InputDecoration(
              counterText: '',
              hintText: 'Flex fitting, take ladder',
              hintStyle: TextStyle(color: Color(0xFF94A3B8)),
              filled: false,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              contentPadding: EdgeInsets.fromLTRB(17, 16, 17, 16),
            ),
          ),
        ),
      ]),
      bottomNavigationBar: Padding(
        padding: EdgeInsets.fromLTRB(16, 8, 16, 12 + MediaQuery.of(context).viewInsets.bottom + MediaQuery.paddingOf(context).bottom),
        child: BigBtn('Send ${_s['name']}', busy: busy, color: kAdv, onTap: _go),
      ),
    );
  }
}

/// Type a place, choose a customer, or paste a Google Maps link.
class PlacePage extends StatefulWidget {
  final LatLng shop;
  final List<Place> before;
  const PlacePage({super.key, required this.shop, required this.before});
  @override
  State<PlacePage> createState() => _PlacePageState();
}

class _PlacePageState extends State<PlacePage> {
  final q = TextEditingController();
  Timer? late;
  int no = 0;
  bool busy = false;
  List<Place>? found;

  @override
  void dispose() {
    late?.cancel();
    super.dispose();
  }

  void _type(String t) {
    late?.cancel();
    setState(() {
      if (t.trim().isEmpty) found = null;
    });
    if (t.trim().length < 3) return;
    late = Timer(const Duration(milliseconds: 550), () => _find(t.trim()));
  }

  Future<void> _find(String t) async {
    final my = ++no;
    setState(() => busy = true);
    final link = RegExp(r'https?://\S+').firstMatch(t)?[0], p = placeIn(t) ?? (link == null ? null : await placeOfLink(link));
    if (!mounted || my != no) return;
    if (p != null) {
      setState(() => busy = false);
      return _pin(Place('', p.lat, p.lng));
    }
    if (link != null) {
      setState(() => busy = false);
      return toast(context, 'This link has no place in it. Type the name instead.');
    }
    // Photon, a free search made for typing: https://photon.komoot.io
    final r = await _web(
        'https://photon.komoot.io/api/?q=${Uri.encodeQueryComponent(t)}&lat=${widget.shop.latitude}&lon=${widget.shop.longitude}&zoom=12&limit=12&lang=en');
    if (!mounted || my != no) return;
    final l = <Place>[];
    if (r is Map) {
      for (final f in ((r['features'] as List?) ?? [])) {
        final o = f['properties'] as Map, c = f['geometry']['coordinates'] as List;
        final name = '${o['name'] ?? o['street'] ?? ''}';
        if (name.isEmpty) continue;
        final sub = {for (final k in ['street', 'locality', 'district', 'city', 'county']) if (o[k] != null && o[k] != name) '${o[k]}'}.take(2).join(', ');
        l.add(Place(name, _d(c[1]), _d(c[0]), sub));
      }
    }
    setState(() {
      busy = false;
      found = l;
    });
  }

  Future<void> _pin(Place p) async {
    FocusScope.of(context).unfocus();
    final r = await Navigator.push<Place>(
        context,
        MaterialPageRoute(
            builder: (_) => PinPage(title: 'Put the pin on the place', name: p.name, at: LatLng(p.lat, p.lng), from: widget.shop, button: 'Send here')));
    if (r != null && mounted) Navigator.pop(context, r);
  }

  Widget _one(IconData ic, Color c, Place p, String sub, {bool dist = true}) => InkWell(
        onTap: () => _pin(p),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
          decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFE6EBF3)))),
          child: Row(children: [
            CircleAvatar(radius: 20, backgroundColor: c.withValues(alpha: .1), child: Icon(ic, size: 21, color: c)),
            const SizedBox(width: 13),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: C.ink)),
                if (sub.isNotEmpty) Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: _small),
              ]),
            ),
            if (dist) Text(farText(_far(widget.shop, LatLng(p.lat, p.lng))), style: const TextStyle(fontSize: 13, color: Color(0xFF475569))),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final t = q.text.trim().toLowerCase();
    bool fits(String s) => t.isEmpty || s.toLowerCase().contains(t);
    final known = {for (final p in widget.before) p.name.toLowerCase(): p};
    final seen = <String>{};
    final people = [
      for (final b in Store.i.bills.reversed)
        if (!b.done && b.cName.trim().isNotEmpty && fits(b.cName) && seen.add(b.cName.trim().toLowerCase())) b
    ].take(t.isEmpty ? 6 : 4).toList();
    final before = widget.before.where((p) => fits(p.name) && !seen.contains(p.name.toLowerCase())).take(8).toList();
    Widget head(String s) => Padding(
        padding: const EdgeInsets.fromLTRB(2, 20, 2, 4),
        child: Text(s, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Color(0xFF111827))));
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: blueBar('Where to?'),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 30), keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag, children: [
        TextField(
          controller: q,
          autofocus: !plainMap,
          onChanged: _type,
          onSubmitted: (v) => v.trim().length > 1 ? _find(v.trim()) : null,
          textInputAction: TextInputAction.search,
          style: const TextStyle(fontSize: 16.5, color: C.ink),
          decoration: InputDecoration(
            hintText: 'Type the place, or paste a map link',
            hintStyle: const TextStyle(fontSize: 15.5, color: Color(0xFF94A3B8)),
            filled: true,
            fillColor: const Color(0xFFF6F8FD),
            contentPadding: const EdgeInsets.symmetric(vertical: 16),
            prefixIcon: Padding(padding: const EdgeInsets.fromLTRB(15, 12, 11, 12), child: Image.asset('assets/img/m_pin.png', height: 24)),
            suffixIcon: busy ? const Padding(padding: EdgeInsets.all(15), child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.2, color: C.nv))) : null,
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: const BorderSide(color: Color(0xFFD5DEEC))),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: const BorderSide(color: C.v, width: 1.5)),
          ),
        ),
        _own(),
        if (people.isNotEmpty) head('Customers with work'),
        for (final b in people)
          if (known[b.cName.trim().toLowerCase()] case final Place p)
            _one(Icons.person_outline_rounded, C.v, p, 'Bill ${b.billNo}')
          else
            _one(Icons.person_outline_rounded, C.v, Place(b.cName.trim(), widget.shop.latitude, widget.shop.longitude), 'Bill ${b.billNo} · put the pin once', dist: false),
        if (before.isNotEmpty) head('Sent before'),
        for (final p in before) _one(Icons.history_rounded, const Color(0xFF475569), p, ''),
        if (found != null) head(found!.isEmpty ? 'Not found on the map' : 'On the map'),
        for (final p in found ?? const <Place>[]) _one(Icons.place_outlined, const Color(0xFFDC2626), p, p.sub),
        if (found != null && found!.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text('Tap "Choose on the map", or ask the customer to send the location on WhatsApp and paste that link here.', style: _small),
          ),
      ]),
    );
  }

  Widget _own() => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _pin(Place(q.text.trim().startsWith('http') ? '' : q.text.trim(), widget.shop.latitude, widget.shop.longitude)),
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            decoration: BoxDecoration(color: const Color(0xFFEEF3FF), borderRadius: BorderRadius.circular(16)),
            child: const Row(children: [
              Icon(Icons.map_outlined, size: 22, color: C.v),
              SizedBox(width: 12),
              Text('Choose on the map', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: C.v)),
            ]),
          ),
        ),
      );
}

/// The map moves under a pin that stays in the middle.
class PinPage extends StatefulWidget {
  final String title, name, button;
  final LatLng at;
  final LatLng? from;
  final bool shop;
  const PinPage({super.key, required this.title, required this.name, required this.at, required this.button, this.from, this.shop = false});
  @override
  State<PinPage> createState() => _PinPageState();
}

class _PinPageState extends State<PinPage> {
  late final name = TextEditingController(text: widget.name);
  late LatLng at = widget.at;
  MapLibreMapController? c;

  Future<void> _me() async {
    try {
      if (await Geolocator.checkPermission() == LocationPermission.denied) await Geolocator.requestPermission();
      final p = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 10)));
      await c?.animateCamera(CameraUpdate.newLatLngZoom(LatLng(p.latitude, p.longitude), 17));
    } catch (_) {
      if (mounted) toast(context, 'Switch on Location on this phone');
    }
  }

  void _ok() {
    final n = name.text.trim();
    if (n.isEmpty) return toast(context, 'Type a name for this place');
    Navigator.pop(context, Place(n, at.latitude, at.longitude));
  }

  @override
  Widget build(BuildContext context) {
    final far = widget.from == null ? null : _far(widget.from!, at);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: darkIcons,
      child: Scaffold(
        backgroundColor: const Color(0xFFEAF0F6),
        body: Column(children: [
          Expanded(
            child: Stack(children: [
              Positioned.fill(
                  child: _map(at: widget.at, zoom: 16.5, made: (x) => c = x, move: (p) => setState(() => at = p.target), info: const Point(12, 12))),
              // the tip of the pin is the middle of the map
              Center(
                  child: IgnorePointer(
                      child: Padding(
                          padding: const EdgeInsets.only(bottom: 56),
                          child: Image.asset('assets/img/${widget.shop ? 'm_shop' : 'm_pin'}.png', height: 62)))),
              _floatTop(context, widget.title),
              Positioned(
                right: 14,
                bottom: 14,
                child: _round(Icons.my_location_rounded, _me),
              ),
            ]),
          ),
          Container(
            color: Colors.white,
            padding: EdgeInsets.fromLTRB(16, 14, 16, 14 + MediaQuery.paddingOf(context).bottom),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (!widget.shop)
                TextField(
                  controller: name,
                  textCapitalization: TextCapitalization.words,
                  maxLength: 80,
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: C.ink),
                  decoration: InputDecoration(
                    counterText: '',
                    hintText: 'Name of the place',
                    filled: true,
                    fillColor: const Color(0xFFF6F8FD),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(3, 8, 3, 12),
                child: Text(far == null ? 'Move the map until the pin is on the shop.' : 'Move the map until the pin is right. ${farText(far)} from shop.',
                    style: _small),
              ),
              BigBtn(widget.button, color: kAdv, onTap: _ok),
            ]),
          ),
        ]),
      ),
    );
  }
}

Widget _round(IconData ic, VoidCallback on) => Material(
      color: Colors.white,
      shape: const CircleBorder(),
      elevation: 4,
      shadowColor: const Color(0x550B2A6B),
      child: InkWell(customBorder: const CircleBorder(), onTap: on, child: SizedBox(width: 48, height: 48, child: Icon(ic, size: 23, color: C.nv))),
    );

/* ---------------- ONE PERSON, LIVE ---------------- */

class Stop {
  final double lat, lng;
  final int from, to;
  const Stop(this.lat, this.lng, this.from, this.to);
}

/// Places where somebody stayed four minutes or more. A point is [time, lat, lng] with a fourth number at a new start.
List<Stop> stopsOf(List<List> pts, {int least = 240000, double near = 55}) {
  final out = <Stop>[];
  var i = 0;
  while (i < pts.length) {
    var j = i;
    while (j + 1 < pts.length && pts[j + 1].length < 4 && metres(_d(pts[i][1]), _d(pts[i][2]), _d(pts[j + 1][1]), _d(pts[j + 1][2])) < near) {
      j++;
    }
    final a = (pts[i][0] as num).toInt(), b = (pts[j][0] as num).toInt();
    if (b - a >= least) {
      final n = j - i + 1;
      out.add(Stop([for (var k = i; k <= j; k++) _d(pts[k][1])].reduce((x, y) => x + y) / n,
          [for (var k = i; k <= j; k++) _d(pts[k][2])].reduce((x, y) => x + y) / n, a, b));
      i = j + 1;
    } else {
      i++;
    }
  }
  return out;
}

class LiveMapPage extends StatefulWidget {
  final String id, name, phone;
  final Map? shop;
  const LiveMapPage({super.key, required this.id, required this.name, this.phone = '', this.shop});
  @override
  State<LiveMapPage> createState() => _LiveMapPageState();
}

class _LiveMapPageState extends State<LiveMapPage> with SingleTickerProviderStateMixin {
  MapLibreMapController? c;
  Timer? t, anim;
  bool ready = false, busy = false, follow = true, seenOnce = false;
  String? err;
  int now = 0;
  double km = 0;
  Map? last;
  List<Map> trips = [];
  final List<List> pts = [];
  double at = 0; // how far along [pts] the bike is drawn; it glides to the newest point
  double? play; // 0..1 while the day is played or the line is moved by hand
  bool playing = false;
  List<LatLng> way = []; // the road ahead
  double wayM = 0, wayS = 0;
  String wayFor = '';
  int wayAt = 0;
  double turn = 0;
  List<Stop> stops = [];
  // the bike and the pins are drawn by the app itself over the map, so that every phone shows them
  final _moved = ValueNotifier(0);
  late CameraPosition cam = CameraPosition(target: widget.shop == null ? _kavali : _at(widget.shop!), zoom: 14.5);

  static double _wx(double lng, double z) => 512 * pow(2, z) * (lng + 180) / 360;
  static double _wy(double lat, double z) {
    final f = sin(lat * pi / 180);
    return 512 * pow(2, z) * (.5 - log((1 + f) / (1 - f)) / (4 * pi));
  }

  Widget _marks() => IgnorePointer(
        child: LayoutBuilder(
          builder: (_, box) => ListenableBuilder(
            listenable: _moved,
            builder: (_, __) {
              final z = cam.zoom, cx = _wx(cam.target.longitude, z), cy = _wy(cam.target.latitude, z), x = trip;
              Widget put(LatLng p, double w, double h, Widget child, {bool tip = false}) => Positioned(
                  left: box.maxWidth / 2 + _wx(p.longitude, z) - cx - w / 2,
                  top: box.maxHeight / 2 + _wy(p.latitude, z) - cy - (tip ? h : h / 2),
                  width: w,
                  height: h,
                  child: child);
              return Stack(clipBehavior: Clip.hardEdge, fit: StackFit.expand, children: [
                if (z > 12.5)
                  for (final s in stops)
                    put(
                        LatLng(s.lat, s.lng),
                        150,
                        84,
                        Align(
                          alignment: Alignment.bottomCenter,
                          child: Container(
                            padding: const EdgeInsets.fromLTRB(9, 3, 9, 4),
                            decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(9),
                                boxShadow: const [BoxShadow(color: Color(0x330B2A6B), blurRadius: 5, offset: Offset(0, 1))]),
                            child: Text('${clock(s.from)} · ${_mins(s.to - s.from)}',
                                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Color(0xFF9A3412))),
                          ),
                        )),
                if (widget.shop != null) put(_at(widget.shop!), 38, 47.5, Image.asset('assets/img/m_shop.png'), tip: true),
                for (final y in trips)
                  if (y == x || x == null && y['start'] != null) put(_at(y), 38, 47.5, Image.asset('assets/img/m_go.png'), tip: true),
                if (pts.isNotEmpty)
                  put(_pos(at), 66, 66, Transform.rotate(angle: turn * pi / 180, child: Image.asset('assets/img/m_bike.png'))),
              ]);
            },
          ),
        ),
      );

  Map? get trip {
    for (final x in trips) {
      if (x['on'] == true) return x;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _load();
    t = Timer.periodic(const Duration(seconds: 5), (_) => _load());
    if (!plainMap) anim = Timer.periodic(const Duration(milliseconds: 70), (_) => _tick());
  }

  @override
  void dispose() {
    t?.cancel();
    anim?.cancel();
    _moved.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (busy) return;
    busy = true;
    try {
      final r = await cloud.api('GET', '/owner/trip?id=${widget.id}&since=${pts.isEmpty ? 0 : pts.last[0]}');
      final add = ((r['pts'] as List?) ?? []).cast<List>();
      final first = pts.isEmpty;
      if (!mounted) return;
      setState(() {
        err = null;
        now = (r['now'] as num).toInt();
        trips = (r['trips'] as List).cast<Map>();
        last = r['last'] as Map?;
        km = _d(r['km'] ?? 0);
        pts.addAll(add);
        if (first && pts.isNotEmpty) at = (pts.length - 1).toDouble();
      });
      if (first && pts.isNotEmpty) {
        stops = stopsOf(pts);
        _face();
        if (ready) {
          await _draw();
          await _fit(true);
        }
      } else if (add.isNotEmpty || first) {
        if (ready) await _still();
      }
      _road();
    } on CloudErr catch (e) {
      if (mounted) setState(() => err = e.msg);
    } finally {
      busy = false;
    }
  }

  // ---- the road ahead, from the free OSRM server: once for a trip, and again only when he took another road ----
  Future<void> _road() async {
    final x = trip, ms = DateTime.now().millisecondsSinceEpoch;
    if (x == null || x['reached'] != null || pts.isEmpty) {
      if (way.isNotEmpty) {
        way = [];
        if (ready) _still();
      }
      return;
    }
    final here = LatLng(_d(pts.last[1]), _d(pts.last[2])), to = _at(x);
    if (wayFor == x['id'] && way.isNotEmpty && way.map((p) => _far(p, here)).reduce(min) < 140) return;
    if (ms - wayAt < 45000) return;
    wayAt = ms;
    wayFor = '${x['id']}';
    final r = await _web(
        'https://router.project-osrm.org/route/v1/driving/${here.longitude},${here.latitude};${to.longitude},${to.latitude}?overview=full&geometries=geojson');
    if (!mounted) return;
    final rt = r is Map && r['routes'] is List && (r['routes'] as List).isNotEmpty ? r['routes'][0] as Map : null;
    setState(() {
      if (rt != null) {
        way = [for (final p in (rt['geometry']['coordinates'] as List)) LatLng(_d(p[1]), _d(p[0])), to];
        wayM = _d(rt['distance']);
        wayS = _d(rt['duration']);
      } else {
        way = [here, to];
        wayM = _far(here, to) * 1.3;
        wayS = wayM / 6.5;
      }
    });
    if (ready) _still();
  }

  /// What is left of [way] from the bike on, with its length.
  (List<LatLng>, double) _left() {
    if (way.isEmpty || pts.isEmpty) return (const [], 0);
    final h = _pos(at);
    var k = 0;
    var best = double.infinity;
    for (var i = 0; i < way.length; i++) {
      final d = _far(way[i], h);
      if (d < best) {
        best = d;
        k = i;
      }
    }
    final l = [h, ...way.skip(min(k + 1, way.length - 1))];
    var m = 0.0;
    for (var i = 1; i < l.length; i++) {
      m += _far(l[i - 1], l[i]);
    }
    return (l, m);
  }

  LatLng _pos(double i) {
    final a = i.floor().clamp(0, pts.length - 1), b = min(a + 1, pts.length - 1), f = i - a;
    if (pts[b].length > 3) return LatLng(_d(pts[a][1]), _d(pts[a][2]));
    return LatLng(_d(pts[a][1]) + (_d(pts[b][1]) - _d(pts[a][1])) * f, _d(pts[a][2]) + (_d(pts[b][2]) - _d(pts[a][2])) * f);
  }

  /// The bike looks the way it goes; standing still it keeps its side.
  void _face([bool soft = false]) {
    final h = _pos(at);
    for (var k = at.floor(); k >= 0 && k > at - 12; k--) {
      final p = LatLng(_d(pts[min(k, pts.length - 1)][1]), _d(pts[min(k, pts.length - 1)][2]));
      if (_far(p, h) < 9) continue;
      final a = atan2((h.longitude - p.longitude) * cos(h.latitude * pi / 180), h.latitude - p.latitude) * 180 / pi;
      final d = ((a - turn + 540) % 360) - 180;
      turn = soft ? turn + d * .25 : a;
      return;
    }
  }

  bool _drawing = false;
  int _n = 0;

  void _tick() {
    if (!ready || pts.isEmpty || !mounted) return;
    final end = (pts.length - 1).toDouble();
    if (play != null) {
      if (playing) {
        final secs = (pts.length / 25).clamp(8.0, 45.0);
        play = play! + .07 / secs;
        if (play! >= 1) {
          play = trip != null ? null : 1;
          playing = false;
        }
        setState(() => at = (play ?? 1) * end);
        _bike(true);
      }
      return;
    }
    if (at >= end) return;
    // the points of the last five seconds are ridden in about five seconds, never jumped
    at = min(end, at + max(.012, (end - at) / 62));
    if (end - at > 40) at = end - 40;
    if (end - at < .02) at = end;
    _bike(true);
  }

  Map<String, dynamic> _fc(List<Map<String, dynamic>> f) => {'type': 'FeatureCollection', 'features': f};
  Map<String, dynamic> _line(List<LatLng> l, [Map<String, dynamic> p = const {}]) => {
        'type': 'Feature',
        'properties': p,
        'geometry': {
          'type': 'LineString',
          'coordinates': [for (final x in l) [x.longitude, x.latitude]]
        }
      };
  Map<String, dynamic> _dot(LatLng x, [Map<String, dynamic> p = const {}]) => {
        'type': 'Feature',
        'properties': p,
        'geometry': {
          'type': 'Point',
          'coordinates': [x.longitude, x.latitude]
        }
      };

  /// The ways up to the bike: earlier trips light, this one strong.
  Map<String, dynamic> _gone() {
    final from = trip == null ? null : (trip!['start'] as num?)?.toInt();
    final f = <Map<String, dynamic>>[];
    var l = <LatLng>[];
    var nowOn = false;
    void close() {
      if (l.length > 1) f.add(_line(l, {'c': nowOn || from == null ? '#1D4ED8' : '#7DA2F5'}));
      l = [];
    }

    final e = at.floor().clamp(0, pts.length - 1);
    for (var i = 0; i <= e; i++) {
      final p = pts[i];
      if (p.length > 3) close();
      if (l.isEmpty) nowOn = from != null && (p[0] as num) >= from;
      l.add(LatLng(_d(p[1]), _d(p[2])));
    }
    l.add(_pos(at));
    close();
    return _fc(f);
  }

  Future<void> _made() async {
    final m = c;
    if (m == null || !mounted) return;
    final none = _fc([]);
    for (final s in ['ahead', 'gone', 'stops']) {
      await m.addGeoJsonSource(s, none);
    }
    const round = 'round';
    await m.addLineLayer('ahead', 'l_ahead0', const LineLayerProperties(lineColor: '#FFFFFF', lineWidth: 9, lineCap: round, lineJoin: round), enableInteraction: false);
    await m.addLineLayer('ahead', 'l_ahead', const LineLayerProperties(lineColor: '#8AAAF7', lineWidth: 6, lineCap: round, lineJoin: round), enableInteraction: false);
    await m.addLineLayer('gone', 'l_gone0', const LineLayerProperties(lineColor: '#FFFFFF', lineWidth: 9, lineCap: round, lineJoin: round), enableInteraction: false);
    await m.addLineLayer('gone', 'l_gone', const LineLayerProperties(lineColor: ['get', 'c'], lineWidth: 6, lineCap: round, lineJoin: round), enableInteraction: false);
    await m.addCircleLayer('stops', 'l_stops', const CircleLayerProperties(circleRadius: 6, circleColor: '#FFFFFF', circleStrokeColor: '#C2570C', circleStrokeWidth: 4), enableInteraction: false);
    ready = true;
    await _draw();
    await _fit(true);
  }

  Future<void> _draw() async {
    await _still();
    await _bike(false);
  }

  /// What does not move: the pins and the stops.
  Future<void> _still() async {
    stops = stopsOf(pts);
    _moved.value++;
    final m = c;
    if (m == null || !ready) return;
    try {
      await m.setGeoJsonSource('stops', _fc([
        for (final s in stops) _dot(LatLng(s.lat, s.lng)),
      ]));
      if (pts.isNotEmpty) await _bike(false);
    } catch (_) {} // the page was closed meanwhile
  }

  Future<void> _bike(bool soft) async {
    final m = c;
    if (m == null || !ready || pts.isEmpty || _drawing) return;
    _drawing = true;
    try {
      _face(soft);
      final h = _pos(at);
      _moved.value++;
      if (!soft || _n++ % 3 == 0) {
        await m.setGeoJsonSource('gone', _gone());
        final (l, _) = play == null ? _left() : (const <LatLng>[], 0.0);
        await m.setGeoJsonSource('ahead', _fc([if (l.length > 1) _line(l)]));
        if (follow && soft && _n % 6 == 1) await m.animateCamera(CameraUpdate.newLatLng(h), duration: const Duration(milliseconds: 450));
        if (soft && mounted && _n % 9 == 1) setState(() {});
      }
    } catch (_) {
    } finally {
      _drawing = false;
    }
  }

  /// Everything in sight, or close to the bike.
  Future<void> _fit(bool all) async {
    final m = c;
    if (m == null || !ready) return;
    final l = [
      for (final p in pts) LatLng(_d(p[1]), _d(p[2])),
      if (trip != null) _at(trip!),
      if (widget.shop != null) _at(widget.shop!),
    ];
    if (l.isEmpty) return;
    try {
      if (!all && pts.isNotEmpty) {
        follow = true;
        await m.animateCamera(CameraUpdate.newLatLngZoom(_pos(at), 17), duration: const Duration(milliseconds: 700));
      } else {
        follow = false;
        final a = l.map((p) => p.latitude), o = l.map((p) => p.longitude);
        const pad = .0012;
        await m.animateCamera(
            CameraUpdate.newLatLngBounds(
                LatLngBounds(southwest: LatLng(a.reduce(min) - pad, o.reduce(min) - pad), northeast: LatLng(a.reduce(max) + pad, o.reduce(max) + pad)),
                left: 46,
                right: 46,
                top: 130,
                bottom: 40),
            duration: const Duration(milliseconds: 700));
      }
    } catch (_) {}
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final x = trip, lost = x != null && (last?['off'] == 1 || last == null || now - (last!['t'] as num).toInt() > 150000);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: darkIcons,
      child: Scaffold(
        backgroundColor: const Color(0xFFEAF0F6),
        body: Column(children: [
          Expanded(
            child: Stack(children: [
              Positioned.fill(
                child: _map(
                    at: widget.shop == null ? _kavali : _at(widget.shop!),
                    zoom: 14.5,
                    made: (m) => c = m,
                    ready: _made,
                    move: (p) {
                      cam = p;
                      _moved.value++;
                    },
                    touched: () {
                      if (follow) setState(() => follow = false);
                    },
                    info: const Point(12, 12)),
              ),
              Positioned.fill(child: _marks()),
              _floatTop(
                  context,
                  widget.name,
                  x == null
                      ? _chip('At shop', const Color(0xFF334155), const Color(0xFFE8ECF3))
                      : lost
                          ? _chip(last?['off'] == 1 ? 'Location off' : 'No signal', const Color(0xFF92400E), const Color(0xFFFEF3C7))
                          : _chip('LIVE', Colors.white, const Color(0xFFDC2626))),
              Positioned(
                right: 14,
                bottom: 14,
                child: Column(children: [
                  if (widget.phone.isNotEmpty) ...[
                    _round(Icons.call_outlined, () => launchUrl(Uri.parse('tel:${widget.phone}'))),
                    const SizedBox(height: 11),
                  ],
                  _round(Icons.zoom_out_map_rounded, () => _fit(true)),
                  const SizedBox(height: 11),
                  _round(follow ? Icons.gps_fixed_rounded : Icons.gps_not_fixed_rounded, () => _fit(false)),
                ]),
              ),
            ]),
          ),
          _sheet(x),
        ]),
      ),
    );
  }

  Widget _two(String a, String av, String b, String bv) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(a, maxLines: 1, overflow: TextOverflow.ellipsis, style: _small),
            FittedBox(fit: BoxFit.scaleDown, child: Text(av, style: const TextStyle(fontSize: 24, height: 1.25, fontWeight: FontWeight.w700, color: C.ink))),
          ]),
        ),
        const SizedBox(width: 14),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(b, style: _small),
          Text(bv, style: const TextStyle(fontSize: 24, height: 1.25, fontWeight: FontWeight.w700, color: C.ink)),
        ]),
      ]);

  Widget _sheet(Map? x) {
    final wait = trips.where((t) => t['start'] == null).toList(), done = trips.where((t) => t['back'] != null).toList();
    Widget top;
    if (err != null && trips.isEmpty) {
      top = Text(err!, style: const TextStyle(fontSize: 15, color: C.ink));
    } else if (play != null && pts.isNotEmpty) {
      final p = pts[at.floor().clamp(0, pts.length - 1)];
      top = _two('Time', clock((p[0] as num).toInt()), 'Today so far', '$km km');
    } else if (x != null && x['reached'] == null) {
      final (l, m) = _left();
      final s = wayM > 0 ? wayS * m / wayM : 0.0;
      top = _two('Going to ${x['place']}', l.isEmpty ? 'On the way' : m < 60 ? 'Reaching now' : _mins((s * 1000).round()), 'Distance left', l.isEmpty ? '--' : farText(m));
    } else if (x != null) {
      top = _two('At ${x['place']}', 'since ${clock((x['reached'] as num).toInt())}', 'Today so far', '$km km');
    } else if (wait.isNotEmpty) {
      top = Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Sent to ${wait.first['place']}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: C.ink)),
            const Text('He has not tapped Start yet', style: _small),
          ]),
        ),
        TextButton(
            onPressed: () async {
              try {
                await cloud.api('POST', '/owner/unsend', {'id': widget.id, 'trip': wait.first['id']});
              } on CloudErr catch (e) {
                if (mounted) toast(context, e.msg);
              }
              _load();
            },
            child: const Text('Cancel', style: TextStyle(fontWeight: FontWeight.w600, color: kBorrow))),
      ]);
    } else if (done.isNotEmpty) {
      top = _two('Came back', clock((done.last['back'] as num).toInt()), 'Today', '$km km');
    } else {
      top = const Text('No work outside today', style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600, color: C.ink));
    }
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(18, 16, 18, 14 + MediaQuery.paddingOf(context).bottom),
      decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          boxShadow: [BoxShadow(color: Color(0x1F0B2A6B), blurRadius: 16, offset: Offset(0, -4))]),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        top,
        if (pts.length > 1) ...[
          const SizedBox(height: 10),
          Row(children: [
            Material(
              color: C.nv,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () => setState(() {
                  if (playing) {
                    playing = false;
                  } else {
                    if (play == null || play! >= 1) play = 0;
                    playing = true;
                    follow = false;
                  }
                }),
                child: SizedBox(width: 44, height: 44, child: Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded, color: Colors.white, size: 27)),
              ),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Column(children: [
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                      trackHeight: 6,
                      activeTrackColor: C.v,
                      inactiveTrackColor: const Color(0xFFE2E8F0),
                      thumbColor: C.v,
                      overlayShape: SliderComponentShape.noOverlay,
                      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8)),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
                    child: Slider(
                      value: (play ?? 1).clamp(0.0, 1.0),
                      onChanged: (v) {
                        setState(() {
                          playing = false;
                          play = v;
                          at = v * (pts.length - 1);
                        });
                        _bike(false);
                      },
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Row(children: [
                    Text(clock((pts.first[0] as num).toInt()), style: const TextStyle(fontSize: 12.5, color: Color(0xFF475569))),
                    const Spacer(),
                    if (play != null && x != null)
                      GestureDetector(
                        onTap: () => setState(() {
                          play = null;
                          playing = false;
                          at = (pts.length - 1).toDouble();
                          _fit(false);
                        }),
                        child: const Text('Go to live', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFFDC2626))),
                      )
                    else
                      Text(x != null ? 'Now' : clock((pts.last[0] as num).toInt()), style: const TextStyle(fontSize: 12.5, color: Color(0xFF475569))),
                  ]),
                ),
              ]),
            ),
          ]),
        ],
      ]),
    );
  }
}

/// The way into the live map, on the Office Staff page.
class LiveMapCard extends StatelessWidget {
  const LiveMapCard({super.key});
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: const LinearGradient(
              begin: Alignment.bottomCenter, end: Alignment.topCenter, colors: [Color(0xFF0A1F5E), Color(0xFF113599), Color(0xFF1D48C6)], stops: [0, .6, 1]),
          boxShadow: const [BoxShadow(color: Color(0x1F0F2A78), blurRadius: 7, offset: Offset(0, 3))],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(22),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LiveStaffPage())),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
              child: Row(children: [
                Container(
                    width: 50,
                    height: 50,
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(color: const Color(0xFFEAF0F6), borderRadius: BorderRadius.circular(16)),
                    child: Image.asset('assets/img/m_bike.png')),
                const SizedBox(width: 13),
                const Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Live map', style: TextStyle(fontSize: 17.5, fontWeight: FontWeight.w700, color: Colors.white)),
                    Text('Send staff, see where they are', style: TextStyle(fontSize: 13.5, color: Colors.white)),
                  ]),
                ),
                const Icon(Icons.chevron_right_rounded, color: Colors.white),
              ]),
            ),
          ),
        ),
      );
}

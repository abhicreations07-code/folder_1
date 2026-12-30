import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'biz.dart';
import 'data.dart';
import 'printing.dart';
import 'workers.dart';

const _given = String.fromEnvironment('CLOUD');
/// The website talks to the address that it was opened from.
final kCloud = _given.isNotEmpty ? _given : kIsWeb ? Uri.base.origin : 'https://maniraj-cloud.chinnari-app.workers.dev';

/// What the server answered; [msg] can be shown as it is.
class CloudErr implements Exception {
  final int status;
  final String msg;
  CloudErr(this.status, this.msg);
  @override
  String toString() => msg;
}

/// A staff account on the server.
class Member {
  final String id, name, role, phone, email, status, since;
  final bool again;
  Member(Map m)
      : id = '${m['id']}',
        name = '${m['name'] ?? ''}',
        role = '${m['role'] ?? ''}',
        phone = '${m['phone'] ?? ''}',
        email = '${m['email'] ?? ''}',
        status = '${m['status'] ?? ''}',
        since = '${m['since'] ?? ''}',
        again = m['again'] == true;
  bool get waiting => status == 'pending' || again;
}

String clock(int ms) {
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  return '$h:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'AM' : 'PM'}';
}

/// Present for a full day; a logout within five hours makes it a half day.
String markOf(int? inMs, int? outMs) => outMs != null && inMs != null && outMs - inMs < 5 * 3600000 ? 'H' : 'P';

class Cloud extends ChangeNotifier {
  static final Cloud i = Cloud._();
  Cloud._();

  String? role, token, id, name;
  bool hadApp = false; // this phone held the shop's bills before logins came
  bool online = true;
  List<Member> members = [];
  Timer? _poll, _backup;
  bool _busy = false, _again = false;
  CloudErr? problem; // why the last saving did not work
  DateTime? saved; // when everything was last safe on the server
  final Set<String> _monthsDone = {};
  bool knowsDays = false; // the server was asked once since the app opened
  Map<String, Map> ownerDays = {}; // the owner's own login and logout, day by day
  int lateAt = 570; // minutes after midnight; a login after this is late
  bool noLogin = false; // the owner opened the shop on this phone without a login

  List<Member> get waiting => members.where((m) => m.waiting).toList();
  bool get owner => role == 'owner';

  /// The shop has no owner yet: only then the owner's registration is shown. What was heard last is kept,
  /// so that the choice stands on the page at once.
  final noOwner = ValueNotifier(false);
  Future<void> askOpen() async {
    try {
      final v = (await api('GET', '/open'))['owner'] == false;
      noOwner.value = v;
      await (await SharedPreferences.getInstance()).setBool('no_owner', v);
    } catch (_) {}
  }

  Future<void> load() async {
    final sp = await SharedPreferences.getInstance();
    if (!sp.containsKey('had_app')) await sp.setBool('had_app', sp.containsKey('openDay'));
    hadApp = sp.getBool('had_app') ?? false;
    role = sp.getString('cloud_role');
    token = sp.getString('cloud_token');
    id = sp.getString('cloud_id');
    name = sp.getString('cloud_name');
    lateAt = sp.getInt('late_at') ?? 570;
    noLogin = sp.getBool('no_login') ?? false;
    noOwner.value = sp.getBool('no_owner') ?? false;
    if (role != 'staff') askOpen(); // asked before any page needs it
    if (kIsWeb) {
      // a computer is used by many: the website asks for the login every time it is opened
      role = token = id = name = null;
      noLogin = false;
    }
    try {
      _devs = (jsonDecode(sp.getString('cloud_devs') ?? '{}') as Map).cast<String, String>();
    } catch (_) {}
    if (token != null && !_devs.containsKey(owner ? 'owner' : id)) _know();
  }

  /// Keys of the people who signed in on this phone with their email. With the face of the same person they open the app;
  /// alone they open nothing.
  Map<String, String> _devs = {};
  List<String> get devs => _devs.values.toList();

  Future<void> _know() async {
    try {
      final r = await api('GET', '/dev'), key = owner ? 'owner' : '$id';
      _devs[key] = '${r['dev']}';
      await (await SharedPreferences.getInstance()).setString('cloud_devs', jsonEncode(_devs));
    } catch (_) {} // asked again the next time the app opens
  }

  /// The face was known on this phone: the person's own page.
  Future<void> openAs(Map r) => _swap(r);

  Future<void> _keep(Map r) async {
    role = '${r['role']}';
    token = '${r['token']}';
    id = r['id'] == null ? null : '${r['id']}';
    name = r['name'] == null ? null : '${r['name']}';
    final sp = await SharedPreferences.getInstance();
    await sp.setString('cloud_role', role!);
    await sp.setString('cloud_token', token!);
    if (id != null) await sp.setString('cloud_id', id!);
    if (name != null) await sp.setString('cloud_name', name!);
    _know();
  }

  Future<void> setLate(int m) async {
    lateAt = m;
    await (await SharedPreferences.getInstance()).setInt('late_at', m);
    notifyListeners();
  }

  Future<void> openPlain() async {
    noLogin = true;
    await (await SharedPreferences.getInstance()).setBool('no_login', true);
  }

  Future<void> signOut() async {
    stop();
    role = token = id = name = null;
    members = [];
    ownerDays = {};
    knowsDays = false;
    noLogin = false;
    final sp = await SharedPreferences.getInstance();
    for (final k in ['cloud_role', 'cloud_token', 'cloud_id', 'cloud_name', 'no_login', 'owner_day', 'jobs_sum']) {
      await sp.remove(k);
    }
  }

  Map<String, String> get authHeader => {'authorization': 'Bearer ${token ?? ''}'};

  /// The same from a computer browser. The website stands on the shop's own server, so the address is the same one.
  Future<Uint8List> _browser(String method, String path, Object? body, String? token) async {
    http.Response rs;
    try {
      final rq = http.Request(method, Uri.parse('$kCloud$path'));
      if (token != null) rq.headers['authorization'] = 'Bearer $token';
      if (body != null) {
        rq.headers['content-type'] = 'application/json';
        rq.bodyBytes = utf8.encode(jsonEncode(body));
      }
      rs = await http.Response.fromStream(await rq.send().timeout(const Duration(seconds: 60)));
    } catch (_) {
      throw CloudErr(0, 'No internet. Check and try again.');
    }
    if (rs.statusCode == 200) return rs.bodyBytes;
    var m = 'Server problem. Try again.';
    try {
      m = '${(jsonDecode(utf8.decode(rs.bodyBytes)) as Map)['error'] ?? m}';
    } catch (_) {}
    throw CloudErr(rs.statusCode, m);
  }

  Future<Uint8List> _raw(String method, String path, [Object? body, String? pass]) async {
    final token = pass ?? this.token;
    if (kIsWeb) return _browser(method, path, body, token);
    final c = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    try {
      final rq = await c.openUrl(method, Uri.parse('$kCloud$path'));
      if (token != null) rq.headers.set('authorization', 'Bearer $token');
      if (body != null) {
        rq.headers.contentType = ContentType.json;
        rq.add(utf8.encode(jsonEncode(body)));
      }
      final rs = await rq.close().timeout(const Duration(seconds: 60));
      final b = BytesBuilder(copy: false);
      await for (final x in rs) {
        b.add(x);
      }
      final data = b.takeBytes();
      if (rs.statusCode != 200) {
        var m = 'Server problem. Try again.';
        try {
          m = '${(jsonDecode(utf8.decode(data)) as Map)['error'] ?? m}';
        } catch (_) {}
        throw CloudErr(rs.statusCode, m);
      }
      return data;
    } on CloudErr {
      rethrow;
    } catch (_) {
      throw CloudErr(0, 'No internet. Check and try again.');
    } finally {
      c.close(force: true);
    }
  }

  @visibleForTesting
  Future<Map> Function(String path, Object? body)? fake; // a page test answers instead of the server

  Future<Map> api(String method, String path, [Object? body, String? pass]) async =>
      fake != null ? await fake!(path, body) : jsonDecode(utf8.decode(await _raw(method, path, body, pass))) as Map;

  // ---- ID card of a staff member: kept on the server only, never on this phone ----
  Future<Uint8List> card(String id, String side) async => fake != null
      ? (await fake!('/owner/doc?id=$id&side=$side', null))['b'] as Uint8List
      : await _raw('GET', '/owner/doc?id=$id&side=$side');
  Future<void> putCard(String id, String side, Uint8List? jpg) =>
      api('POST', '/owner/doc', {'id': id, 'side': side, 'data': jpg == null ? null : base64Encode(jpg)});

  // ---- logins ----
  /// The owner registers. When the shop has an owner, the server wants his face and a phone he used before.
  Future<void> ownerSetup(String email, String pw, [List<double>? emb]) async {
    await _swap(await api('POST', '/owner/setup', {'email': email, 'password': pw, if (emb != null) ...{'emb': emb, 'devs': devs}}));
    noOwner.value = false;
    (await SharedPreferences.getInstance()).setBool('no_owner', false);
  }
  Future<void> ownerLogin(String email, String pw) async =>
      _keep(await api('POST', '/login', {'as': 'owner', 'email': email, 'password': pw}));
  /// Owner or staff: the email says who it is.
  Future<void> signIn(String email, String pw) async => _swap(await api('POST', '/login', {'email': email, 'password': pw}));
  Future<void> google(String idToken) async => _swap(await api('POST', '/google', {'idToken': idToken}));
  Future<void> _swap(Map r) async {
    if (role != null && (role != '${r['role']}' || (r['id'] != null && id != '${r['id']}'))) await signOut(); // another person
    await _keep(r);
  }
  Future<void> forgot(String email, String pw, List<double> emb) async =>
      _keep(await api('POST', '/forgot', {'email': email, 'password': pw, 'emb': emb}));
  Future<void> staffLogin(String id, String pw) async =>
      _keep(await api('POST', '/login', {'as': 'staff', 'id': id, 'password': pw}));
  Future<void> register(Map<String, dynamic> who, List<Uint8List> photos, List<List<double>> emb) async =>
      _swap(await api('POST', '/register', {...who, 'photos': photos.map(base64Encode).toList(), 'emb': emb}));
  Future<void> registerAgain(List<Uint8List> photos, List<List<double>> emb) =>
      api('POST', '/reregister', {'photos': photos.map(base64Encode).toList(), 'emb': emb});

  // ---- owner's phone ----
  void start() {
    if (!owner || _poll != null) return;
    Store.i.addListener(_soon);
    bz.addListener(_soon);
    ws.addListener(_soon);
    _poll = Timer.periodic(const Duration(seconds: 15), (_) => sync());
    sync();
  }

  void stop() {
    _poll?.cancel();
    _poll = null;
    _backup?.cancel();
    Store.i.removeListener(_soon);
    bz.removeListener(_soon);
    ws.removeListener(_soon);
  }

  /// Something changed on this phone: save it in two seconds, without waiting for the next round.
  void _soon() {
    _backup?.cancel();
    _backup = Timer(const Duration(seconds: 2), sync);
  }

  Future<void> sync() async {
    if (!owner) return;
    if (_busy) {
      _again = true;
      return;
    }
    _busy = true;
    try {
      await ws.load();
      await bz.load();
      final t = todayStr(), m = t.substring(0, 7);
      final s = await api('GET', '/owner/state?month=$m');
      members = ((s['members'] as List?) ?? []).map((e) => Member(e as Map)).toList();
      await _syncParts((s['parts'] as Map?) ?? {});
      await _syncBills((s['bills'] as Map?) ?? {});
      await bz.takePrints((s['prints'] as List?) ?? const []);
      bz.syncUsage();
      var changed = _merge((s['att'] as Map?) ?? {}, m);
      // the end of last month may have come in while this app was closed
      final y = int.parse(m.substring(0, 4)), mo = int.parse(m.substring(5));
      final pm = ymd(DateTime(y, mo - 1, 1)).substring(0, 7);
      if (_monthsDone.add('$pm@$t')) {
        try {
          final p = await api('GET', '/owner/state?month=$pm');
          if (_merge((p['att'] as Map?) ?? {}, pm)) changed = true;
          await bz.takePrints((p['prints'] as List?) ?? const []);
        } catch (_) {
          _monthsDone.remove('$pm@$t');
        }
      }
      if (changed) await ws.save();
      await _sendJobs();
      problem = null;
      saved = DateTime.now();
    } on CloudErr catch (e) {
      problem = e;
      if (e.status == 401) members = [];
    } catch (e) {
      problem = CloudErr(1, 'Could not save. $e');
    } finally {
      _busy = false;
      online = problem?.status != 0;
      notifyListeners();
      if (_again) {
        _again = false;
        _soon();
      }
    }
  }

  /// The owner's own attendance was just given: his home page shows it at once.
  void ownerDone(Map rec) {
    ownerDays[todayStr()] = rec;
    knowsDays = true;
    notifyListeners();
  }

  /// Puts the server's login and logout times on the workers. A day that the owner changed by hand stays as he set it.
  bool _merge(Map att, String month) {
    var changed = false;
    final today = todayStr();
    att.forEach((d, all) {
      final r = (all as Map)['owner'];
      if (r is Map) ownerDays['$d'] = r;
    });
    if (!knowsDays) changed = knowsDays = true;
    for (final mb in members) {
      if (mb.status != 'ok') continue;
      final w = ws.byCode(mb.id);
      if (w == null) continue;
      att.forEach((d, all) {
        final r = (all as Map)[mb.id] as Map?;
        if (r == null) return;
        final a = (r['in'] as num?)?.toInt(), b = (r['out'] as num?)?.toInt();
        final now = '${a ?? ''}|${b ?? ''}';
        if (w.times['$d'] == now) return;
        w.times['$d'] = now;
        w.att['$d'] = markOf(a, b);
        changed = true;
      });
      // working days that passed without a login
      final last = DateTime(int.parse(month.substring(0, 4)), int.parse(month.substring(5)) + 1, 0).day;
      for (var k = 1; k <= last; k++) {
        final d = '$month-${k.toString().padLeft(2, '0')}';
        if (d.compareTo(today) >= 0) break;
        if (mb.since.isEmpty || d.compareTo(mb.since) <= 0 || w.att.containsKey(d)) continue;
        if (parseYmd(d).weekday == DateTime.sunday) continue;
        w.att[d] = 'A';
        changed = true;
      }
    }
    return changed;
  }

  Future<void> approve(Member m, bool ok, [Worker? link]) async {
    final again = m.again;
    await api('POST', '/owner/approve', {'id': m.id, 'ok': ok});
    if (ok && !again) {
      final w = link ?? ws.byCode(m.id) ?? Worker(id: DateTime.now().microsecondsSinceEpoch.toString(), name: m.name);
      w.code = m.id;
      if (w.role.isEmpty) w.role = m.role;
      if (w.phone.isEmpty) w.phone = m.phone;
      if (w.photo == null) {
        try {
          w.photo = await _raw('GET', '/owner/photo?id=${m.id}&set=now&n=0');
        } catch (_) {}
      }
      await ws.put(w);
    }
    await sync();
  }

  Future<void> ownerPassword(String old, String pw) async => _swap(await api('POST', '/owner/password', {'old': old, 'password': pw}));
  Future<void> newPassword(String id, String pw) => api('POST', '/owner/reset', {'id': id, 'password': pw});
  Future<void> removeMember(String id) async {
    await api('POST', '/owner/delete', {'id': id});
    members.removeWhere((m) => m.id == id);
    notifyListeners();
  }

  static String _sum(String s) {
    var h = 0x811c9dc5;
    for (var i = 0; i < s.length; i++) {
      h = ((h ^ s.codeUnitAt(i)) * 0x01000193) & 0xffffffff;
    }
    return '${s.length}.$h';
  }

  /// The flexes that wait for the machine, for the operator's phone.
  Future<void> _sendJobs() async {
    final sp = await SharedPreferences.getInstance(), j = jobsForServer(), sum = _sum(jsonEncode(j));
    if (sp.getString('jobs_sum') == sum) return;
    try {
      await api('POST', '/owner/jobs', j);
      await sp.setString('jobs_sum', sum);
    } on CloudErr catch (e) {
      if (e.status == 0 || e.status == 401) rethrow; // anything else must not stop the saving of the bills
    }
  }

  // ---- bills: only what changed goes and comes, so two phones never write over each other ----

  /// The month file a bill lives in; it never changes for a bill.
  static String _box(Bill b) =>
      b.created <= 0 ? 'old' : ymd(DateTime.fromMillisecondsSinceEpoch(b.created, isUtc: true)).substring(0, 7);

  Future<void> _syncBills(Map server) async {
    final sp = await SharedPreferences.getInstance();
    // what the server is known to have: bill id -> [file, sum]
    final known = (jsonDecode(sp.getString('cb_sum') ?? '{}') as Map).map((k, v) => MapEntry('$k', (v as List).map((e) => '$e').toList()));
    final vers = (jsonDecode(sp.getString('cb_ver') ?? '{}') as Map).map((k, v) => MapEntry('$k', (v as num).toInt()));
    // a server file that went back or vanished gets everything again
    for (final k in vers.keys.toList()) {
      if (((server[k] as num?)?.toInt() ?? 0) < vers[k]!) {
        vers.remove(k);
        known.removeWhere((_, v) => v[0] == k);
      }
    }
    final sums = <String, String>{}, put = <String, List<Map>>{}, del = <String, List<String>>{};
    for (final b in Store.i.bills) {
      if (b.id.isEmpty) continue;
      final j = b.toJson(), h = _sum(jsonEncode(j));
      sums[b.id] = h;
      if (known[b.id]?[1] == h) continue;
      (put[known[b.id]?[0] ?? _box(b)] ??= []).add({'b': j, if (!known.containsKey(b.id)) 'n': 1});
    }
    if (!Store.i.damaged) {
      known.forEach((id, v) {
        if (!sums.containsKey(id)) (del[v[0]] ??= []).add(id);
      });
    }
    final files = {
      ...put.keys,
      ...del.keys,
      for (final e in server.entries)
        if ((e.value as num).toInt() > (vers['${e.key}'] ?? 0)) '${e.key}'
    };
    for (final f in files) {
      final all = put[f] ?? const <Map>[], gone = del[f] ?? const <String>[];
      // many bills at once (the first time) go in smaller lots
      for (var i = 0; i == 0 || i < all.length; i += 150) {
        final lot = all.skip(i).take(150).toList(), out = i == 0 ? gone : const <String>[];
        final r = await api('POST', '/owner/bills', {'m': f, 'since': vers[f] ?? 0, 'put': lot, 'del': out});
        final items = (r['items'] as List).cast<Map>();
        final got = {for (final x in items) '${x['id']}'};
        for (final p in lot) {
          final id = '${(p['b'] as Map)['id']}';
          if (!got.contains(id)) known[id] = [f, sums[id]!];
        }
        out.forEach(known.remove);
        final take = <Bill>[], drop = <String>{};
        for (final x in items) {
          final id = '${x['id']}', here = Store.i.byId(id);
          if (here == null && sums.containsKey(id)) continue; // deleted here just now
          // changed here while the answer was on its way: this phone's change goes next time
          if (here != null && _sum(jsonEncode(here.toJson())) != (sums[id] ?? '')) continue;
          if (x['d'] == 1) {
            drop.add(id);
            known.remove(id);
          } else {
            final b = Bill.fromJson(x['b'] as Map);
            take.add(b);
            known[id] = [f, _sum(jsonEncode(b.toJson()))];
          }
        }
        await Store.i.applyCloud(take, drop);
        vers[f] = (r['ver'] as num).toInt();
        await sp.setString('cb_sum', jsonEncode(known));
        await sp.setString('cb_ver', jsonEncode(vers));
      }
    }
  }

  // ---- staff, shop details, stock, labour, rent, supplier ----
  static const _parts = [
    'workers', 'shop', 'biz_labour', 'biz_rent', 'biz_supplier', 'biz_stock', 'biz_print', 'biz_cbill', //
    'stock_used', 'stock_used_w', 'stock_used_t', 'stock_used_ink', 'stock_counted', 'stock_base'
  ];

  static String? _part(SharedPreferences sp, String k) {
    final v = sp.get(k);
    return v is List ? jsonEncode(v) : v?.toString();
  }

  static Future<void> _setPart(SharedPreferences sp, String k, String v) async {
    switch (k) {
      case 'stock_counted':
        await sp.setStringList(k, (jsonDecode(v) as List).map((e) => '$e').toList());
      case 'stock_used' || 'stock_used_ink':
        await sp.setDouble(k, double.tryParse(v) ?? 0);
      case 'stock_base':
        await sp.setBool(k, v == 'true');
      default:
        await sp.setString(k, v);
    }
  }

  Future<void> _syncParts(Map server) async {
    final sp = await SharedPreferences.getInstance();
    final empty = bz.of('stock').isEmpty && Store.i.bills.isEmpty; // a new phone
    final onlyDemo = ws.list.every((w) => w.id.startsWith('demo') && w.code.isEmpty);
    var shop = false, stock = false, staff = false;
    for (final k in _parts) {
      final sv = (server[k] as num?)?.toInt() ?? 0;
      var seen = sp.getInt('cp_ver_$k') ?? 0;
      final mine = _part(sp, k), sum = mine == null ? '' : _sum(mine);
      final first = seen == 0;
      if (sv < seen) seen = 0;
      final changed = mine != null && sp.getString('cp_sum_$k') != sum;
      String? take; // what this phone should hold now
      var base = seen;
      if (sv > seen) {
        final r = await api('GET', '/owner/part?key=$k');
        final theirs = r['data'] as String;
        base = (r['ver'] as num).toInt();
        final blank = mine == null || mine.length < 3 || (first && (k == 'workers' ? onlyDemo : k.startsWith('stock_') && empty));
        take = !changed || blank ? theirs : _join(k, mine, theirs);
        if (take != mine) {
          if (_part(sp, k) != mine) continue; // changed meanwhile; next time
          await _setPart(sp, k, take);
          if (k == 'workers') {
            staff = true;
          } else if (k == 'shop') {
            shop = true;
          } else {
            stock = true;
          }
        }
        if (take == theirs) {
          await sp.setString('cp_sum_$k', _sum(take));
          await sp.setInt('cp_ver_$k', base);
          continue;
        }
      } else if (!changed && seen > 0) {
        continue;
      }
      final send = take ?? mine;
      if (send == null) continue;
      try {
        final r = await api('POST', '/owner/part', {'key': k, 'data': send, 'base': base});
        await sp.setString('cp_sum_$k', _sum(send));
        await sp.setInt('cp_ver_$k', (r['ver'] as num).toInt());
      } on CloudErr catch (e) {
        if (e.status != 409) rethrow; // 409: the other phone was faster; joined in the next round
      }
    }
    if (staff) {
      ws.loaded = false;
      await ws.load();
    }
    if (stock) {
      bz.loaded = false;
      await bz.load();
    }
    if (shop) await Store.i.load();
  }

  /// Both phones changed the same list: nothing of either is lost; where one entry differs, this phone's counts.
  static String _join(String k, String mine, String theirs) {
    try {
      final a = jsonDecode(mine), b = jsonDecode(theirs);
      if (k == 'stock_counted') return jsonEncode({...a as List, ...b as List}.toList());
      if (a is! List || b is! List) return mine;
      final there = {for (final e in b) '${(e as Map)['id']}': e};
      final out = <Object?>[];
      for (final e in a) {
        final m = Map<String, dynamic>.from(e as Map), o = there.remove('${m['id']}');
        if (o != null && k == 'workers') {
          m['att'] = {...?(o['att'] as Map?), ...?(m['att'] as Map?)};
          m['times'] = {...?(o['times'] as Map?), ...?(m['times'] as Map?)};
          if ('${m['code'] ?? ''}'.isEmpty) m['code'] = o['code'];
          final tx = <String>{...((m['tx'] as List?) ?? []).map(jsonEncode), ...((o['tx'] as List?) ?? []).map(jsonEncode)};
          m['tx'] = tx.map(jsonDecode).toList();
        }
        out.add(m);
      }
      return jsonEncode([...out, ...there.values]);
    } catch (_) {
      return mine;
    }
  }
}

Cloud get cloud => Cloud.i;

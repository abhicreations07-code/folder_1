import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data.dart';
import 'workers.dart';

const kCloud = 'https://maniraj-cloud.chinnari-app.workers.dev';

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
  bool _busy = false, _mayBackup = false;
  final Set<String> _monthsDone = {};

  List<Member> get waiting => members.where((m) => m.waiting).toList();
  bool get owner => role == 'owner';

  Future<void> load() async {
    final sp = await SharedPreferences.getInstance();
    if (!sp.containsKey('had_app')) await sp.setBool('had_app', sp.containsKey('openDay'));
    hadApp = sp.getBool('had_app') ?? false;
    role = sp.getString('cloud_role');
    token = sp.getString('cloud_token');
    id = sp.getString('cloud_id');
    name = sp.getString('cloud_name');
  }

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
  }

  Future<void> signOut() async {
    stop();
    role = token = id = name = null;
    members = [];
    _mayBackup = false;
    final sp = await SharedPreferences.getInstance();
    for (final k in ['cloud_role', 'cloud_token', 'cloud_id', 'cloud_name']) {
      await sp.remove(k);
    }
  }

  Map<String, String> get authHeader => {'authorization': 'Bearer ${token ?? ''}'};

  Future<Uint8List> _raw(String method, String path, [Object? body]) async {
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

  Future<Map> api(String method, String path, [Object? body]) async =>
      jsonDecode(utf8.decode(await _raw(method, path, body))) as Map;

  // ---- logins ----
  Future<void> ownerSetup(String code, String email, String pw) async =>
      _keep(await api('POST', '/owner/setup', {'code': code, 'email': email, 'password': pw}));
  Future<void> ownerLogin(String email, String pw) async =>
      _keep(await api('POST', '/login', {'as': 'owner', 'email': email, 'password': pw}));
  Future<void> staffLogin(String id, String pw) async =>
      _keep(await api('POST', '/login', {'as': 'staff', 'id': id, 'password': pw}));
  Future<void> register(Map<String, dynamic> who, List<Uint8List> photos, List<List<double>> emb) async =>
      _keep(await api('POST', '/register', {...who, 'photos': photos.map(base64Encode).toList(), 'emb': emb}));
  Future<void> registerAgain(List<Uint8List> photos, List<List<double>> emb) =>
      api('POST', '/reregister', {'photos': photos.map(base64Encode).toList(), 'emb': emb});

  // ---- owner's phone ----
  void start() {
    if (!owner) return;
    ws.onSave = _saveLater;
    _poll ??= Timer.periodic(const Duration(seconds: 15), (_) => sync());
    sync();
  }

  void stop() {
    _poll?.cancel();
    _poll = null;
    _backup?.cancel();
    ws.onSave = null;
  }

  Future<void> sync() async {
    if (!owner || _busy) return;
    _busy = true;
    try {
      await ws.load();
      if (!_mayBackup) await _restore();
      final t = todayStr(), m = t.substring(0, 7);
      final s = await api('GET', '/owner/state?month=$m');
      members = ((s['members'] as List?) ?? []).map((e) => Member(e as Map)).toList();
      var changed = _merge((s['att'] as Map?) ?? {}, m);
      // the end of last month may have come in while this app was closed
      final y = int.parse(m.substring(0, 4)), mo = int.parse(m.substring(5));
      final pm = ymd(DateTime(y, mo - 1, 1)).substring(0, 7);
      if (_monthsDone.add('$pm@$t')) {
        try {
          final p = await api('GET', '/owner/state?month=$pm');
          if (_merge((p['att'] as Map?) ?? {}, pm)) changed = true;
        } catch (_) {
          _monthsDone.remove('$pm@$t');
        }
      }
      if (changed) await ws.save();
      online = true;
    } on CloudErr catch (e) {
      online = e.status != 0;
      if (e.status == 401) members = [];
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  /// Puts the server's login and logout times on the workers. A day that the owner changed by hand stays as he set it.
  bool _merge(Map att, String month) {
    var changed = false;
    final today = todayStr();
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

  Future<void> newPassword(String id, String pw) => api('POST', '/owner/reset', {'id': id, 'password': pw});
  Future<void> removeMember(String id) async {
    await api('POST', '/owner/delete', {'id': id});
    members.removeWhere((m) => m.id == id);
    notifyListeners();
  }

  // ---- backup of salary, advances and borrows ----
  void _saveLater() {
    if (!_mayBackup) return;
    _backup?.cancel();
    _backup = Timer(const Duration(seconds: 4), () async {
      try {
        await api('POST', '/owner/backup', {'key': 'workers', 'data': ws.list.map((e) => e.toJson()).toList()});
      } catch (_) {
        _saveLater(); // no internet now; try again
      }
    });
  }

  /// On a new phone the staff come back from the server; a phone with its own staff keeps them.
  Future<void> _restore() async {
    final b = await api('GET', '/owner/backup');
    final data = b['data'];
    final onlyDemo = ws.list.every((w) => w.id.startsWith('demo') && w.code.isEmpty);
    if (data is List && data.isNotEmpty && onlyDemo) {
      ws.list = data.map((e) => Worker.fromJson(e as Map)).toList();
      await ws.save();
    }
    _mayBackup = true;
    _saveLater();
  }
}

Cloud get cloud => Cloud.i;

import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:maniraj/biz.dart';
import 'package:maniraj/cloud.dart';
import 'package:maniraj/data.dart';
import 'package:maniraj/workers.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:image/image.dart' as img;

typedef Phone = Map<String, Object>;
Future<Phone> save() async {
  final sp = await SharedPreferences.getInstance();
  return {for (final k in sp.getKeys()) k: sp.get(k)!};
}

/// Makes this phone hold what [p] held, as if the app had just been opened there.
Future<void> open(Phone p) async {
  final sp = await SharedPreferences.getInstance();
  await sp.clear();
  for (final e in p.entries) {
    final v = e.value;
    if (v is String) await sp.setString(e.key, v);
    if (v is int) await sp.setInt(e.key, v);
    if (v is double) await sp.setDouble(e.key, v);
    if (v is bool) await sp.setBool(e.key, v);
    if (v is List) await sp.setStringList(e.key, v.map((x) => '$x').toList());
  }
  Store.i.bills.clear();
  await Store.i.load();
  ws.list = [];
  ws.loaded = false;
  await ws.load();
  bz.loaded = false;
  await bz.load();
  cloud.role = cloud.token = null;
  cloud.members = [];
  cloud.saved = null;
  await cloud.load();
}

Bill bill(String n, int month) => Store.i.newBill()
  ..cName = n
  ..created = DateTime.utc(2026, month, 5).millisecondsSinceEpoch;
String look() => (Store.i.bills.map((b) => '${b.id}:${b.cName}').toList()..sort()).join(',');
Future<void> sync() async {
  await cloud.sync();
  expect(cloud.problem, null, reason: '${cloud.problem}');
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('bills are never lost', (t) async {
    await t.runAsync(() async {
      await open({});
      for (var i = 0; i < 320; i++) {
        Store.i.bills.add(bill('c$i', 1 + i % 12));
      }
      await Store.i.put(bill('last', 12));
      await bz.put('stock', {'id': 's1', 'name': 'Star', 'qty': '3'});
      await bz.put('rent', {'id': 'r1', 'amt': '500'});
      final w = ws.list.first..salary = 17777;
      await ws.put(w);
      await cloud.ownerSetup('TEST-CODE', 'o@x.com', 'secret1');
      await sync();
      final all = look();
      final a = await save();
      print('RES first saving ok, ${Store.i.bills.length} bills');

      // a new phone gets everything
      await open({});
      await cloud.ownerLogin('o@x.com', 'secret1');
      await sync();
      expect(look(), all);
      expect(bz.of('stock').single['name'], 'Star');
      expect(bz.of('rent').single['amt'], '500');
      expect(ws.list.firstWhere((x) => x.id == w.id).salary, 17777);
      print('RES new phone ok');

      // phone B edits, deletes and adds; phone A, without internet, did other things
      final ids = Store.i.bills.map((b) => b.id).toList();
      await Store.i.put(Store.i.byId(ids[0])!..cName = 'B edit');
      await Store.i.remove(ids[1]);
      await Store.i.put(bill('B new', 12));
      await bz.put('rent', {'id': 'r2', 'amt': '900'});
      await sync();
      final b = await save();
      await open(a);
      await Store.i.put(Store.i.byId(ids[2])!..cName = 'A edit');
      await Store.i.remove(ids[3]);
      await Store.i.put(bill('A new', 12));
      await bz.put('rent', {'id': 'r3', 'amt': '100'});
      ws.list.first.tx.add(WTx('2026-12-20', 'adv', 250, 'A advance'));
      await ws.save();
      await sync();
      await sync();
      final names = Store.i.bills.map((x) => x.cName).toSet();
      expect(names.containsAll({'B edit', 'B new', 'A edit', 'A new'}), true);
      expect(Store.i.byId(ids[1]), null);
      expect(Store.i.byId(ids[3]), null);
      expect(Store.i.bills.length, 321);
      expect(bz.of('rent').map((e) => e['id']).toSet(), {'r1', 'r2', 'r3'});
      final after = look();
      final a2 = await save();
      await open(b);
      await sync();
      await sync();
      expect(look(), after);
      expect(bz.of('rent').length, 3);
      expect(ws.list.first.tx.any((x) => x.note == 'A advance'), true);
      print('RES two phones ok');

      // no internet: nothing is lost, and it goes later
      final good = cloud.token;
      await Store.i.put(bill('offline', 12));
      cloud.token = 'bad.token';
      await cloud.sync();
      expect(cloud.problem?.status, 401);
      expect(Store.i.bills.length, 322);
      cloud.token = good;
      await sync();
      await open(a2);
      await sync();
      expect(Store.i.bills.any((x) => x.cName == 'offline'), true);
      print('RES later saving ok');

      // one bill cannot be read on the phone: the others stay, and nothing is deleted on the server
      final hurt = await save();
      final l = jsonDecode(hurt['bills']! as String) as List;
      l[5] = 'broken';
      hurt['bills'] = jsonEncode(l);
      await open(hurt);
      expect(Store.i.damaged, true);
      expect(Store.i.bills.length, 321);
      await sync();
      Store.i.damaged = false;
      await open({});
      await cloud.ownerLogin('o@x.com', 'secret1');
      await sync();
      expect(Store.i.bills.length, 322);
      print('RES damaged bill ok');
      final owner = await save();

      // staff: register, wait, approve, login, logout, forgotten password
      final jpg = Uint8List.fromList(img.encodeJpg(img.Image(width: 200, height: 250)));
      List<double> v(int s) => [for (var i = 0; i < 128; i++) ((i * 37 + s * 101) % 97) / 97 - .5];
      await open({});
      await cloud.register({'name': 'Kiran', 'phone': '9876522222', 'email': 'k@x.com', 'password': 'secret1', 'role': 'Helper', 'agree': true},
          [jpg, jpg, jpg], [v(1), v(1), v(1)]);
      final staff = await save(), sid = cloud.id!;
      await open(owner);
      await sync();
      expect(cloud.waiting.single.id, sid);
      await cloud.approve(cloud.waiting.single, true);
      expect(cloud.waiting, isEmpty);
      final own2 = await save();
      await open(staff);
      expect(cloud.role, 'staff');
      Object? wrong;
      try {
        await cloud.api('POST', '/att', {'kind': 'in', 'emb': v(7)});
      } catch (e) {
        wrong = e;
      }
      expect((wrong as CloudErr).status, 422);
      await cloud.api('POST', '/att', {'kind': 'in', 'emb': v(1)});
      await cloud.api('POST', '/att', {'kind': 'out', 'emb': v(1)});
      await cloud.forgot(sid, 'k@x.com', 'newpass1', v(1));
      await cloud.staffLogin(sid, 'newpass1');
      await open(own2);
      await sync();
      final me = ws.byCode(sid)!, day = todayStr();
      expect(me.att[day], 'H'); // out within five hours
      expect(me.came(day) != null && me.went(day) != null, true);
      expect(me.photo != null, true);
      print('RES staff ok');
      print('RES ALL GOOD');
    });
  }, timeout: const Timeout(Duration(minutes: 8)));
}

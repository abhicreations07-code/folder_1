import 'dart:io';
import 'dart:convert';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:maniraj/data.dart';
import 'package:maniraj/cloud.dart';
import 'package:maniraj/login.dart';
import 'package:maniraj/staff.dart';
import 'package:maniraj/workers.dart';
import 'package:maniraj/screens.dart';
import 'package:maniraj/ui.dart';

final key = GlobalKey();
Future<void> shot(WidgetTester t, String n) async {
  await t.pump(const Duration(milliseconds: 400));
  await t.pump(const Duration(milliseconds: 400));
  await t.runAsync(() async {
    final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final im = await b.toImage(pixelRatio: 2);
    final d = await im.toByteData(format: ui.ImageByteFormat.png);
    File('out/$n.png')..createSync(recursive: true)..writeAsBytesSync(d!.buffer.asUint8List());
  });
}

Future<void> see(WidgetTester t, Finder f) async {
  if (Scrollable.maybeOf(t.element(f)) != null) await Scrollable.ensureVisible(t.element(f), alignment: .5);
  await t.pump(const Duration(milliseconds: 100));
}

Future<void> type(WidgetTester t, String label, String v, {int at = 0}) async {
  final f = find.widgetWithText(TextField, label).at(at);
  await see(t, f);
  await t.pump();
  await t.enterText(f, v);
  await t.pump();
}

Future<void> tapT(WidgetTester t, String s, {int at = 0}) async {
  final f = find.text(s).at(at);
  await see(t, f);
  await t.pump(const Duration(milliseconds: 300));
  await t.tap(f);
  await t.pump();
  await t.pump(const Duration(milliseconds: 500));
  await t.pump(const Duration(milliseconds: 500));
}


int ms(String d, int h, int m) { final x = parseYmd(d); return DateTime(x.year, x.month, x.day, h, m).millisecondsSinceEpoch; }
Widget app(Widget w) => RepaintBoundary(key: key, child: MaterialApp(theme: appTheme(), debugShowCheckedModeBanner: false, home: w));

void main() {
  test('salary rule', () {
    Worker w([String from = '']) => Worker(id: '1', name: 'S', salary: 15500, from: from,
        att: {for (var i = 1; i <= 22; i++) '2026-12-${'$i'.padLeft(2, '0')}': 'P', '2026-12-23': 'H', '2026-12-24': 'A', '2026-11-02': 'P', '2026-11-03': 'A'},
        tx: [WTx('2026-12-08', 'adv', 1500), WTx('2026-12-19', 'adv', 500), WTx('2026-12-28', 'rep', 1000), WTx('2026-10-01', 'loan', 8000)]);
    final m = w().month('2026-12');
    expect(m.leaveCut, 750); expect(m.left, 11750); expect(m.worked, 22.5);
    expect(w().month('2026-11').earned, closeTo(15500 / 30, .01));
    expect(w('2026-12-17').month('2026-12').base, 7500);
    expect(w('2027-01-05').month('2026-12').base, 0);
    final t = WTx('2026-12-28', 'sal', 5, 'x', '2027-01-04');
    expect(WTx.fromJson(t.toJson()).on, '2027-01-04');
    expect(jsonEncode(WTx('2026-12-28', 'sal', 5, 'x').toJson()), '{"d":"2026-12-28","k":"sal","a":5.0,"n":"x"}');
    expect(halfNum(22.5), '22½'); expect(halfNum(.5), '½'); expect(halfNum(3), '3');
  });
  testWidgets('staff', (t) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.75;
    t.view.padding = const FakeViewPadding(top: 80);
    SharedPreferences.setMockInitialValues({'workers_demo': true, 'had_app': true});
    await t.runAsync(() async {
      for (final f in jsonDecode(await rootBundle.loadString('FontManifest.json')) as List) {
        final l = FontLoader('${f['family']}');
        for (final a in f['fonts'] as List) { l.addFont(rootBundle.load('${a['asset']}')); }
        await l.load();
      }
      await Store.i.load(); await cloud.load(); await ws.load(); 
    });
    Future<void> pics() async {
      await t.runAsync(() async {
        for (final n in ['av_staff', 'av_owner', 'splash_logo']) { await precacheImage(AssetImage('assets/img/$n.png'), t.element(find.byType(MaterialApp))); }
      });
      await t.pump();
    }
    final today = todayStr(), y1 = addDays(today, -1), y2 = addDays(today, -2);
    Worker mk(String id, String n, String code, {Map<String, String>? times, Map<String, String>? att, List<WTx>? tx}) =>
        Worker(id: id, name: n, role: 'Helper', phone: '9000000001', salary: 15500, emi: 1000, code: code, times: times, att: att, tx: tx);
    final m = today.substring(0, 7);
    final sur = mk('w1', 'Suresh', '101',
        times: {today: '${ms(today, 9, 5)}|', y1: '${ms(y1, 9, 40)}|${ms(y1, 20, 2)}', y2: '${ms(y2, 9, 3)}|${ms(y2, 13, 30)}'},
        att: {for (var i = 1; i < 25; i++) '$m-${'$i'.padLeft(2, '0')}': i % 9 == 0 ? 'A' : 'P', today: 'P', y1: 'P', y2: 'H'},
        tx: [WTx('$m-08', 'adv', 1500, 'For house rent · Cash'), WTx('$m-01', 'loan', 10000, 'Borrow · Cash'), WTx('$m-10', 'rep', 3000, 'Monthly borrow cut')]);
    // sign in pages
    await t.pumpWidget(app(startPage())); await pics(); await shot(t, 's01_who');
    expect(find.text('Open without login'), findsOneWidget);
    await tapT(t, 'Staff'); await pics(); await shot(t, 's02_signin');
    Object? sent;
    var att = <String, Object?>{}; var status = 'pending'; List<Map> tx = [for (final x in sur.tx) x.toJson()];
    Map money() => {...sur.toJson(), 'photo': null, 'tx': tx};
    Cloud.fake = (me, p, b) {
      if (p == '/login') { sent = b; if ((b as Map)['password'] != 'secret1') throw CloudErr(403, 'Email or password is wrong.'); return {'role': 'staff', 'token': 't', 'id': '101', 'name': 'Suresh'}; }
      if (p == '/me') return {'id': '101', 'name': 'Suresh', 'role': 'Helper', 'email': 's@x.in', 'status': status, 'today': today, 'now': 1, 'days': {if (att.isNotEmpty) today: att}, 'money': status == 'ok' ? money() : null};
      if (p == '/owner/me') return {'email': 'o', 'face': true, 'today': today, 'rec': {}};
      throw CloudErr(0, 'No internet. Check and try again.');
    };
    await type(t, 'Email', 'S@x.in'); await type(t, 'Password', 'wrong12');
    await tapT(t, 'Sign in'); expect(find.text('Email or password is wrong.'), findsOneWidget); await shot(t, 's03_wrong');
    await t.pumpWidget(const SizedBox()); await t.pumpWidget(app(const CreateIdPage())); await pics();
    await type(t, 'Name', 'Suresh'); await type(t, 'Mobile number', '9000000001'); await type(t, 'Email', 's@x.in');
    await type(t, 'Password', 'secret1'); await type(t, 'Password again', 'secret2'); await tapT(t, 'Sign up');
    expect(find.text('The two passwords are not the same.'), findsOneWidget);
    await type(t, 'Password again', 'secret1'); await shot(t, 's04_signup'); await tapT(t, 'Sign up'); await shot(t, 's05_work');
    await t.pumpWidget(const SizedBox()); await t.pumpWidget(app(const LoginPage())); await pics(); await shot(t, 's06_owner_signin');
    // staff: sign in, waiting, gate, home
    await t.pumpWidget(const SizedBox()); await t.pumpWidget(app(const LoginPage(staff: true)));
    await type(t, 'Email', ' s@x.in '); await type(t, 'Password', 'secret1'); await tapT(t, 'Sign in');
    expect((sent as Map)['id'], 's@x.in'); await pics(); await shot(t, 's07_wait');
    expect(find.text('Waiting for owner OK'), findsOneWidget);
    status = 'ok'; sur.times.remove(today); sur.att.remove(today);
    await t.pump(const Duration(seconds: 16)); await pics(); await shot(t, 's08_gate');
    expect(find.text('Scan my face'), findsOneWidget); expect(find.textContaining('salary to get'), findsNothing);
    att = {'in': ms(today, 9, 5)};
    await t.pump(const Duration(seconds: 16)); await shot(t, 's09_home');
    expect(find.text('Logout with face'), findsOneWidget);
    tx = [...tx, WTx(today, 'adv', 500, 'Festival · Cash').toJson()];
    await t.pump(const Duration(seconds: 16)); expect(find.text('Festival · ${nice(today)}'), findsOneWidget); await shot(t, 's10_new');
    await t.pump(const Duration(seconds: 16)); expect(find.text('Festival · ${nice(today)}'), findsOneWidget);
    await tapT(t, 'This month details'); await shot(t, 's11_month'); await t.tap(find.byIcon(Icons.arrow_back_rounded)); await t.pump(const Duration(seconds: 1)); await t.pump(const Duration(seconds: 1));
    await tapT(t, 'Borrow and cuts'); await shot(t, 's12_borrow');
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(app(DonePage(kind: 'in', name: 'Suresh', rec: {'in': ms(today, 9, 5)}))); await shot(t, 's13_login'); 
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(app(DonePage(kind: 'out', name: 'Suresh', rec: {'in': ms(today, 9, 5), 'out': ms(today, 20, 10)}))); await shot(t, 's14_logout');
    await t.pump(const Duration(seconds: 5)); await t.pumpWidget(const SizedBox());
    // owner
    sur.times[today] = '${ms(today, 9, 5)}|'; sur.att[today] = 'P';
    ws.list = [sur, mk('w2', 'Prasad', '102', times: {today: '${ms(today, 10, 20)}|'}, att: {today: 'P', y1: 'A'}), mk('w3', 'Mahesh', '103', att: {y1: 'A'}), mk('w4', 'Kiran Kumar Reddy', '', att: {today: 'H'})];
    cloud.role = 'owner'; cloud.token = 't'; cloud.ownerDays = {today: {'in': ms(today, 8, 50)}};
    await t.pumpWidget(app(startPage())); await t.pump(); await pics(); await shot(t, 's15_owner_gate');
    expect(find.text('Use password'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(app(Scaffold(body: ListView(padding: const EdgeInsets.all(16), children: const [StaffToday()])))); await shot(t, 's16_today');
    await tapT(t, 'See all'); await pics(); await shot(t, 's17_day'); await tapT(t, 'Week'); await shot(t, 's18_week');
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(app(const WorkerPage(id: 'w1'))); await pics(); await shot(t, 's19_worker');
    await t.drag(find.byType(Scrollable).first, const Offset(0, -700)); await shot(t, 's20_worker2');
    await t.drag(find.byType(Scrollable).first, const Offset(0, -900)); await shot(t, 's21_worker3');
    final was = sur.month(m).left;
    await tapT(t, '+ Advance'); await type(t, 'Amount (₹)', '500'); await type(t, 'For what (optional)', 'Festival'); await shot(t, 's22_advance');
    expect(find.text(inrC(was - 500)), findsWidgets);
    await tapT(t, 'Save'); await t.pump(const Duration(seconds: 1));
    expect(ws.list.first.tx.last.note, 'Festival · Cash'); expect(ws.list.first.month(m).left, was - 500);
    await t.pump(const Duration(seconds: 5));
    await tapT(t, 'Cut'); await shot(t, 's23_cut'); await tapT(t, 'Save');
    expect(ws.list.first.loanLeft, 6000); await t.pump(const Duration(seconds: 5));
    await tapT(t, 'Pay salary'); await shot(t, 's24_pay'); await tapT(t, 'Save');
    expect(ws.list.first.month(m).left.abs() < 1, true);
    await t.pump(const Duration(seconds: 5)); await t.pumpWidget(const SizedBox());
    // no internet: the shop opens all the same
    Cloud.fake = (a, b, c) => throw CloudErr(0, 'No internet.');
    await t.pump(const Duration(seconds: 5));
  });
}

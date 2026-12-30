import 'package:maniraj/cbill.dart';
import 'dart:async';
import 'dart:io';
import 'dart:convert';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:maniraj/data.dart';
import 'package:maniraj/screens.dart';
import 'package:maniraj/sheets.dart';
import 'package:maniraj/ui.dart';
import 'package:maniraj/cpdf.dart';
import 'package:maniraj/pc.dart';
import 'package:maniraj/update.dart';
import 'package:maniraj/main.dart' as app0;
import 'package:maniraj/biz.dart';
import 'package:maniraj/editor.dart';
import 'package:image/image.dart' as im;
import 'package:maniraj/avatar.dart';
import 'package:maniraj/cloud.dart';
import 'package:maniraj/lock.dart';
import 'package:maniraj/voicecall.dart';
import 'package:maniraj/welcome.dart';
import 'package:maniraj/pdfbill.dart';
import 'package:maniraj/workers.dart';
import 'package:maniraj/staff.dart';
import 'package:maniraj/login.dart';
import 'package:maniraj/face.dart';
import 'package:maniraj/trip.dart';
import 'package:maniraj/livemap.dart';
import 'package:maniraj/printing.dart';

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

Future<void> down(WidgetTester t, String s) async {
  await t.scrollUntilVisible(find.text(s), 250, scrollable: find.byType(Scrollable).first);
  await t.pump(const Duration(milliseconds: 300));
}

Future<void> pics(WidgetTester t) async {
  await t.runAsync(() async {
    for (final n in ['k_led', 'k_cutout', 'k_placard', 'k_selfie', 'k_flex', 'k_offset', 'k_mic', 'k_autop', 'k_full', 'auto', 'splash_logo']) {
      await precacheImage(AssetImage('assets/img/$n.png'), t.element(find.byType(MaterialApp)));
    }
  });
  await t.pump();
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

Future<void> flex(WidgetTester t, String m, String sz, String q, String r) async {
  await type(t, 'Work type', 'Star Flex');
  await type(t, 'Banner for (name / function)', m);
  await type(t, 'Size (ft)', sz);
  await type(t, 'Qty', q);
  await type(t, 'Price (₹)', r);
}

Widget app() => RepaintBoundary(
    key: key,
    child: MaterialApp(
        theme: appTheme(),
        debugShowCheckedModeBanner: false,
        home: Builder(
            builder: (c) => Scaffold(
                  appBar: AppBar(title: const Text('Bills')),
                  body: Column(children: [
                    TextButton(onPressed: () => openEditor(c), child: const Text('OPEN')),
                    const Expanded(child: BillsTab()),
                  ]),
                ))));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('net.nfet.printing'), (c) async => 1); // no PDF pictures on a test machine
  for (final n in ['flutter_tts', 'xyz.luan/audioplayers', 'xyz.luan/audioplayers.global']) {
    TestWidgetsFlutterBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(MethodChannel(n), (c) async => null);
  }

  testWidgets('new bill', (t) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.75;
    SharedPreferences.setMockInitialValues({});
    await t.runAsync(() async {
      for (final f in jsonDecode(await rootBundle.loadString('FontManifest.json')) as List) {
        final l = FontLoader('${f['family']}');
        for (final a in f['fonts'] as List) {
          l.addFont(rootBundle.load('${a['asset']}'));
        }
        await l.load();
      }
      await Store.i.load();
    });
    await t.pumpWidget(app());
    await tapT(t, 'OPEN');
    await pics(t);
    await shot(t, 'd1_choose');
    await tapT(t, 'Offset Bill'); // only offset is there
    await down(t, 'What work is it?');
    await shot(t, 'd1b_offset');
    expect(find.text('Flex printing'), findsNothing);
    // leaving an untouched bill asks nothing
    await t.tap(find.byIcon(Icons.arrow_back_rounded));
    await t.pumpAndSettle();
    expect(find.text('OPEN'), findsOneWidget);
    expect(Store.i.drafts, isEmpty);

    await tapT(t, 'OPEN');
    await tapT(t, 'Full Bill');
    await type(t, 'Customer name (M/s)', 'Ravi Kumar');
    await t.scrollUntilVisible(find.text('+ Next flex'), 300, scrollable: find.byType(Scrollable).first);
    await tapT(t, '+ Next flex'); // empty: stays
    expect(find.text('Flex 1'), findsOneWidget);
    await t.pump(const Duration(seconds: 4));
    await flex(t, 'Birthday - Ravi', '10 x 5', '1', '500');
    await shot(t, '1_flex1');
    await tapT(t, '+ Next flex');
    expect(find.text('Flex 2'), findsOneWidget);
    expect(t.getTopLeft(find.text('Flex 2')).dy, inInclusiveRange(110, 260));
    // the cursor is in the new flex; typing goes there at once, with the keyboard open
    t.view.viewInsets = const FakeViewPadding(bottom: 800);
    await t.pump(const Duration(milliseconds: 600));
    t.testTextInput.enterText('Vinyl');
    await t.pump();
    expect(find.widgetWithText(TextField, 'Vinyl'), findsOneWidget);
    expect(t.getTopLeft(find.text('Flex 2')).dy, inInclusiveRange(110, 260));
    await shot(t, '2a_keyboard');
    t.view.resetViewInsets();
    t.testTextInput.enterText('');
    await t.pump(const Duration(milliseconds: 600));
    await shot(t, '2_flex2_empty');
    await flex(t, 'Shop opening - Sai', '8 x 4', '2', '640');
    await tapT(t, '+ Next flex');
    await flex(t, 'Marriage - Suresh', '12 x 8', '1', '960');
    await tapT(t, '+ Next flex');
    await flex(t, 'Temple festival', '10 x 8', '1', '64535');
    expect(find.text('₹67,275'), findsOneWidget);
    await tapT(t, 'Flex 1 - 3');
    await shot(t, '3_list');
    await tapT(t, 'Marriage - Suresh'); // only marks it
    expect(find.text('Edit Flex 3'), findsNothing);
    await shot(t, '3_list');
    await see(t, find.byKey(const ValueKey('pen-flex-3')));
    await t.tap(find.byKey(const ValueKey('pen-flex-3')));
    await t.pump(const Duration(milliseconds: 900));
    expect(find.text('Edit Flex 3'), findsOneWidget);
    await type(t, 'Price (₹)', '1200');
    await shot(t, '4_edit3');
    await tapT(t, 'Update, back to Flex 4');
    expect(find.text('Flex 4'), findsOneWidget);
    expect(find.text('Temple Festival'), findsOneWidget);
    // design + a charge
    final sw = find.byType(Switch);
    await see(t, find.text('Design charges'));
    await t.pump();
    await t.tap(find.descendant(of: find.ancestor(of: find.text('Design charges'), matching: find.byType(Row)).first, matching: sw));
    await t.pump(const Duration(milliseconds: 300));
    await type(t, 'Price (₹)', '300', at: 1);
    await shot(t, '5_flex4');
    await tapT(t, 'Done');
    await shot(t, '6_done');
    // to the preview and back: the same place
    final pos = t.state<ScrollableState>(find.byType(Scrollable).first).position;
    final was = pos.pixels;
    expect(was, greaterThan(100));
    await tapT(t, 'PDF preview');
    await tapT(t, 'Bill details');
    expect(t.state<ScrollableState>(find.byType(Scrollable).first).position.pixels, was);
    expect(find.text('+ Next flex'), findsNothing);
    expect(find.text('Save bill'), findsOneWidget);
    var total = 500 + 1280 + 1200 + 64535 + 300;
    // ---- offset
    await see(t, find.text('Offset printing'));
    await t.tap(find.descendant(of: find.ancestor(of: find.text('Offset printing'), matching: find.byType(Row)).first, matching: find.byType(Switch)));
    await t.pump(const Duration(milliseconds: 900));
    expect(find.text('What work is it?'), findsOneWidget);
    await shot(t, 'a1_offset_pick');
    await tapT(t, 'Bill Books');
    t.testTextInput.enterText('Sri Sai Medicals'); // the cursor is there already
    await t.pump();
    await type(t, 'Number from', '101');
    await type(t, 'Books', '10');
    await type(t, '₹ / book', '180');
    expect(find.text('Numbers 101 to 600'), findsOneWidget);
    await shot(t, 'a2_books');
    await type(t, 'Transport (₹)', '15');
    await type(t, 'Transport (₹)', '150');
    await type(t, 'Design charge (₹)', '200');
    await type(t, 'Binding (₹)', '70');
    await type(t, 'Binding (₹)', '');
    await tapT(t, 'Paper');
    await shot(t, 'a3_paper');
    await t.tap(find.text('Maplitho'));
    await t.pump(const Duration(milliseconds: 600));
    await t.pump(const Duration(milliseconds: 600));
    await tapT(t, '+ Another charge');
    await t.tap(find.text('Packing charges'));
    await t.pump(const Duration(milliseconds: 600));
    await t.pump(const Duration(milliseconds: 600));
    await type(t, 'Price (₹)', '30');
    expect(find.text('1800 + 200 + 150 + 30'), findsOneWidget);
    await see(t, find.text('1800 + 200 + 150 + 30'));
    await shot(t, 'a4_transport');
    // look at a flex from here and come back
    await tapT(t, 'Flex 1 - 4');
    await see(t, find.byKey(const ValueKey('pen-flex-2')));
    await t.tap(find.byKey(const ValueKey('pen-flex-2')));
    await t.pump(const Duration(milliseconds: 900));
    await tapT(t, 'Update, back to Offset 1');
    expect(find.widgetWithText(TextFormField, 'Sri Sai Medicals'), findsWidgets);
    expect(find.text('Numbers 101 to 600'), findsOneWidget);
    await tapT(t, '+ Next offset');
    await tapT(t, 'Visiting Cards');
    await type(t, 'Name', 'Ravi Studio');
    await tapT(t, 'Lamination');
    await t.tap(find.text('Matt'));
    await t.pump(const Duration(milliseconds: 600));
    await t.pump(const Duration(milliseconds: 600));
    await type(t, 'Cards', '1000');
    await type(t, 'Price (₹)', '450');
    await shot(t, 'a5_cards');
    await tapT(t, '+ Next offset');
    await tapT(t, '+ Other');
    t.testTextInput.enterText('Receipt Books');
    await t.pump();
    await type(t, 'Quantity', '5');
    await type(t, '₹ / piece', '100');
    await shot(t, 'a6_other');
    await tapT(t, 'Done');
    await tapT(t, 'Offset 1 - 3');
    await shot(t, 'a7_both');
    total += 1800 + 380 + 450 + 500;
    // ---- mic announcement
    Finder msw() => find.descendant(of: find.ancestor(of: find.text('Mic announcement'), matching: find.byType(Row)).first, matching: find.byType(Switch));
    await see(t, msw());
    await shot(t, 'b0_switches');
    await t.tap(msw());
    await t.pump(const Duration(milliseconds: 900));
    t.testTextInput.enterText('Sri Sai Medicals - Opening');
    await t.pump();
    await type(t, 'Time (minutes)', '2');
    await type(t, 'Price (₹)', '500');
    await type(t, 'Price (₹)', '300', at: 1);
    await type(t, 'Days', '3');
    await type(t, '₹ / day', '700');
    await type(t, 'Setup rent ₹/day', '500');
    await see(t, find.text('Voice recording'));
    await shot(t, 'b1_mic');
    for (final (i, (z, r)) in const [('4 x 3', '300'), ('4 x 3', '300'), ('3 x 3', '225')].indexed) {
      await type(t, 'Size (ft)', z, at: i);
      await type(t, 'Price (₹)', r, at: i + 2);
    }
    await type(t, 'Design (₹)', '200');
    await see(t, find.text('Side 1 flex'));
    await shot(t, 'b2_sides');
    await type(t, 'Battery ₹/day', '150');
    await type(t, 'Driver ₹/day', '200');
    await type(t, 'Fuel (₹) optional', '500');
    await tapT(t, '+ Add charge');
    await shot(t, 'b3_pick');
    await t.tap(find.text('Fitting charges'));
    await t.pump(const Duration(milliseconds: 600));
    await t.pump(const Duration(milliseconds: 600));
    await type(t, 'Price (₹)', '300', at: 5);
    expect(find.text('₹7275'), findsWidgets);
    await type(t, 'Bill advance (₹)', '2000');
    await see(t, find.text('₹7275').first);
    await shot(t, 'b4_total');
    await tapT(t, '4 sides');
    expect(find.text('Side 4 flex'), findsOneWidget);
    await tapT(t, '3 sides');
    await tapT(t, 'Own');
    expect(find.text('Setup price (₹)'), findsOneWidget);
    await tapT(t, 'Rent');
    await tapT(t, 'Done');
    await shot(t, 'b5_done');
    // off and on again: nothing typed goes away
    await see(t, msw());
    await t.tap(msw());
    await t.pump(const Duration(milliseconds: 600));
    expect(find.text('Mic 1  ·  Sri Sai Medicals - Opening'), findsNothing);
    await t.tap(msw());
    await t.pump(const Duration(milliseconds: 600));
    expect(find.text('Mic 1  ·  Sri Sai Medicals - Opening'), findsOneWidget);
    total += 7275;
    // the flex charge list, on a flex that is opened again
    await tapT(t, 'Flex 1 - 4');
    await see(t, find.byKey(const ValueKey('pen-flex-2')));
    await t.tap(find.byKey(const ValueKey('pen-flex-2')));
    await t.pump(const Duration(milliseconds: 900));
    await see(t, find.text('Add charges'));
    await t.tap(find.descendant(of: find.ancestor(of: find.text('Add charges'), matching: find.byType(Row)).first, matching: find.byType(Switch)));
    await t.pump(const Duration(milliseconds: 500));
    await tapT(t, 'Choose charge');
    await shot(t, 'c1_labour');
    await t.tap(find.text('Auto rent charges'));
    await t.pump(const Duration(milliseconds: 600));
    await t.pump(const Duration(milliseconds: 600));
    await type(t, 'Days', '3');
    await type(t, '₹ / day', '700');
    expect(find.text('₹2100'), findsWidgets);
    await tapT(t, 'Choose another charge');
    await t.pump(const Duration(milliseconds: 600));
    await t.scrollUntilVisible(find.text('+ Other charges'), 200, scrollable: find.byType(Scrollable).last);
    await t.tap(find.text('+ Other charges'));
    await t.pump(const Duration(milliseconds: 600));
    await t.pump(const Duration(milliseconds: 600));
    await type(t, 'What is it for?', 'Night work');
    await type(t, 'Amount (₹)', '300');
    await shot(t, 'c2_auto');
    await tapT(t, 'Update');
    total += 2400;
    await t.pump(const Duration(seconds: 3));
    expect(Store.i.drafts.length, 1);
    expect(Store.i.drafts.first.bill.t.grand, total);
    expect(Store.i.bills, isEmpty);
    // the phone's back
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.text('Save this bill?'), findsOneWidget);
    await shot(t, '7_popup');
    await tapT(t, 'Continue editing');
    expect(find.text('Save this bill?'), findsNothing);
    // the app is closed in the middle
    await t.pumpWidget(const SizedBox());
    await t.runAsync(() => Store.i.load());
    expect(Store.i.drafts.length, 1);
    await t.pumpWidget(app());
    await shot(t, '8_unfinished');
    await tapT(t, 'Continue');
    await shot(t, '9_end');
    await tapT(t, 'Save bill');
    await t.pumpAndSettle();
    expect(Store.i.bills.length, 1);
    expect(Store.i.bills.first.t.grand, total);
    expect(Store.i.bills.first.items.where((i) => i.isFlex).length, 4);
    expect(Store.i.bills.first.items.where((i) => i.offset).length, 3);
    expect(Store.i.bills.first.items.where((i) => i.mic).single.total, 7275);
    expect(Store.i.bills.first.t.adv, 2000);
    expect(Store.i.bills.first.items.where((i) => i.d == 'Visiting Cards').first.lot, true);
    expect(Store.i.drafts, isEmpty);
    // the last amounts are on the first page; then a publicity on its own
    await t.pump(const Duration(seconds: 4));
    await tapT(t, 'OPEN');
    await pics(t);
    expect(find.text('₹7,275'), findsOneWidget);
    await shot(t, 'd2_amounts');
    await tapT(t, 'Auto Publicity');
    await pics(t);
    expect(find.text('Offset printing'), findsNothing);
    await type(t, 'Customer name (M/s)', 'Sri Sai');
    await down(t, 'Autos');
    await type(t, 'Autos', '2');
    await type(t, 'Days', '3');
    await type(t, 'Setup rent ₹/day', '500');
    await tapT(t, '2 sides');
    await type(t, 'Size (ft)', '4 x 3');
    await type(t, 'Price (₹)', '300');
    expect(find.text('₹3600'), findsWidgets);
    await see(t, find.text('How many sides?'));
    await shot(t, 'd3_auto');
    await tapT(t, 'Done');
    await shot(t, 'd4_autodone');
    await tapT(t, '+ Add other work');
    await see(t, find.text('Flex printing'));
    await t.tap(find.descendant(of: find.ancestor(of: find.text('Flex printing'), matching: find.byType(Row)).first, matching: find.byType(Switch)));
    await t.pump(const Duration(milliseconds: 900));
    await flex(t, 'Birthday', '10 x 5', '1', '500');
    await tapT(t, 'Done');
    await tapT(t, 'PDF preview');
    await t.tap(find.text('Share').last);
    await t.pump(const Duration(milliseconds: 600));
    await t.pump(const Duration(milliseconds: 600));
    await pics(t);
    expect(find.text('Only one of them'), findsOneWidget);
    expect(find.text('₹4,100'), findsWidgets);
    await shot(t, 'd5_which');
    await t.tap(find.byIcon(Icons.close_rounded).last);
    await t.pump(const Duration(milliseconds: 600));
    await t.pump(const Duration(milliseconds: 600));
    await tapT(t, 'Bill details');
    await tapT(t, 'Save bill');
    await t.pumpAndSettle();
    expect(Store.i.bills.length, 2);
    final two = Store.i.bills.firstWhere((b) => b.cName == 'Sri Sai');
    expect(two.t.grand, 4100);
    expect(two.used, ['flex', 'auto']);
    expect(two.offOn, false);
    await t.pump(const Duration(seconds: 4));
    // ---- the four other works
    Future<void> work(String name, int bills, double total, Future<void> Function() fill) async {
      await tapT(t, 'OPEN');
      await tapT(t, name);
      await pics(t);
      await type(t, 'Customer name (M/s)', name);
      await down(t, 'Work for');
      expect(find.text('Flex printing'), findsNothing);
      await fill();
      await see(t, find.text('Work for'));
      await shot(t, 'e_$name');
      await tapT(t, 'Save bill');
      await t.pumpAndSettle();
      final x = Store.i.bills.firstWhere((b) => b.cName == name);
      expect(x.t.grand, total);
      expect(Store.i.bills.length, bills);
      expect(Bill.fromJson(jsonDecode(jsonEncode(x.toJson())) as Map).t.grand, total);
      await t.pump(const Duration(seconds: 4));
    }

    await work('LED Work', 3, 14300, () async {
      await type(t, 'Type', 'LED letters board');
      await type(t, 'Size (ft)', '10 x 3');
      await type(t, 'Price (₹)', '12000');
      await type(t, 'Design (₹)', '500');
      await type(t, 'Transport (₹)', '300');
      await type(t, 'Fitting (₹)', '1000');
      await tapT(t, 'Add tool');
      await type(t, 'What is needed?', 'Clamps, wire');
      await type(t, 'Amount (₹)', '500');
      await see(t, find.text('What is needed?'));
      await shot(t, 'e1_tool');
    });
    await work('Cutout Work', 4, 5740, () async {
      await type(t, 'Type', 'Full size photo cutout');
      expect(find.text('Carpenter (₹)'), findsNothing);
      await tapT(t, 'Vinyl');
      await tapT(t, 'Wood');
      await tapT(t, 'Iron');
      expect(find.text('Welding (₹)'), findsOneWidget);
      await tapT(t, 'Iron');
      expect(find.text('Welding (₹)'), findsNothing);
      await type(t, 'Size (ft)', '6 x 3');
      await type(t, 'Qty', '2');
      await type(t, 'Price (₹)', '1500');
      await type(t, 'Design (₹)', '300');
      await type(t, 'Pasting (₹)', '400');
      await type(t, 'Carpenter (₹)', '600');
      await type(t, 'Installation (₹)', '400');
      await type(t, 'Extra labour (₹)', '200');
      await type(t, 'Poles', '4');
      await type(t, 'Days', '3');
      await type(t, '₹ / day', '20');
      await type(t, 'Trips', '2');
      await type(t, '₹ / trip', '300');
      await see(t, find.text('Auto transport'));
      await shot(t, 'e2_cutout');
    });
    await work('Placards', 5, 3800, () async {
      await type(t, 'Type', 'Sun board with stick');
      await type(t, 'Qty', '50');
      await type(t, 'Price (₹)', '60');
      await type(t, 'Design (₹)', '300');
      await type(t, 'Making (₹)', '500');
    });
    await work('Selfie Booth', 6, 3500, () async {
      await type(t, 'Size (ft)', '8 x 8');
      await tapT(t, 'Iron frame');
      await t.enterText(find.byKey(const ValueKey('it Iron frame')), '1500');
      await t.pump();
      await tapT(t, 'Balloons');
      await t.enterText(find.byKey(const ValueKey('it Balloons')), '400');
      await t.pump();
      await tapT(t, 'Add item');
      await type(t, 'Item name', 'Name board');
      await type(t, 'Amount (₹)', '600');
      await type(t, 'Design (₹)', '300');
      await type(t, 'Fitting (₹)', '500');
      await type(t, 'Transport (₹)', '200');
      await see(t, find.text('Item name'));
      await shot(t, 'e3_item');
    });
    await tapT(t, 'OPEN');
    await pics(t);
    expect(find.text('₹14,300'), findsOneWidget);
    expect(find.text('₹3,500'), findsOneWidget);
    await shot(t, 'f1_choose');
    // ---- bills made separately, put together
    await t.runAsync(() async {
      for (final n in ['LED Work', 'Placards', 'Selfie Booth']) {
        final x = Store.i.bills.firstWhere((b) => b.cName == n).copy()
          ..cName = 'Sita Devi'
          ..cPhone = '9000000001'
          ..adv = n == 'Placards' ? '800' : '';
        await Store.i.put(x);
      }
    });
    final keepN = Store.i.bills.length;
    await tapT(t, 'Full Bill');
    await pics(t);
    expect(find.text('Tick the bills to add'), findsOneWidget);
    await tapT(t, 'Change');
    await t.pumpAndSettle();
    await shot(t, 'f3_customer');
    await t.enterText(find.widgetWithText(TextField, 'Name or mobile'), 'sita');
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('Ravi Kumar'), findsNothing);
    await t.tap(find.text('Sita Devi').last);
    await t.pumpAndSettle();
    expect(find.text('3 bills total'), findsOneWidget);
    expect(find.text('₹21,600'), findsOneWidget);
    expect(find.text('₹20,800'), findsOneWidget);
    await shot(t, 'f4_join');
    await tapT(t, 'LED Work');
    expect(find.text('2 bills total'), findsOneWidget);
    expect(find.text('₹6,500'), findsOneWidget);
    await tapT(t, 'LED Work');
    await tapT(t, 'Make the bill');
    await t.pump(const Duration(seconds: 1));
    await tapT(t, 'WhatsApp');
    await pics(t);
    expect(find.text('One bill for all'), findsOneWidget);
    await shot(t, 'f5_which');
    await t.tap(find.byIcon(Icons.close_rounded).last);
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.byType(BackButton).last);
    await t.pump(const Duration(seconds: 1));
    expect(Store.i.bills.length, keepN);
    // ---- another size of the same charge
    await tapT(t, '+ New full bill');
    await pics(t);
    await t.scrollUntilVisible(find.text('+ Next flex'), 300, scrollable: find.byType(Scrollable).first);
    await flex(t, 'Shop opening', '10 x 5', '3', '500');
    await see(t, find.text('Add charges'));
    await t.tap(find.descendant(of: find.ancestor(of: find.text('Add charges'), matching: find.byType(Row)).first, matching: find.byType(Switch)));
    await t.pump(const Duration(milliseconds: 500));
    await tapT(t, 'Choose charge');
    await shot(t, 'h5_charges');
    expect(find.text('Transport charges'), findsOneWidget);
    await tapT(t, 'Flex board fitting charges');
    await t.pumpAndSettle();
    final price = find.widgetWithText(TextField, 'Price (₹)');
    await see(t, price.at(1));
    await t.enterText(price.at(1), '300');
    await t.pump();
    expect(find.text('3 × ₹300'), findsOneWidget);
    await tapT(t, '+ Another size');
    expect(price, findsNWidgets(3));
    await see(t, price.at(2));
    await t.enterText(find.widgetWithText(TextField, 'Size (ft)').at(2), '20 x 10');
    await t.enterText(price.at(2), '500');
    await t.pump();
    expect(find.text('1 × ₹500'), findsOneWidget);
    expect(find.text('Choose another charge'), findsOneWidget);
    await see(t, find.text('+ Another size'));
    await shot(t, 'f6_sizes');
    await see(t, find.text('Design charges').first);
    await t.tap(find.descendant(of: find.ancestor(of: find.text('Design charges').first, matching: find.byType(Row)).first, matching: find.byType(Switch)));
    await t.pump(const Duration(milliseconds: 500));
    await t.enterText(find.byKey(const ValueKey<Object>('dq')), '2');
    await t.enterText(find.byKey(const ValueKey<Object>('dp')), '300');
    await t.pump();
    expect(find.text('2 × ₹300'), findsOneWidget);
    await see(t, find.text('2 × ₹300'));
    await shot(t, 'h6_design');
    await down(t, 'Selfie Booth');
    await shot(t, 'f2_full');
    await t.tap(find.byIcon(Icons.arrow_back_rounded));
    await t.pumpAndSettle();
    await tapT(t, "Don't save");
    await t.pumpAndSettle();
    expect(Store.i.bills.length, keepN);
    await t.pump(const Duration(seconds: 4));
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('website', (t) async {
    t.view.physicalSize = const Size(1440, 900);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    pcTest = true;
    app0.welcomeOn = false;
    debugDisableShadows = false;
    final d = todayStr(), y = d.substring(0, 4);
    await t.runAsync(() async {
      final l = FontLoader('TeluguTest');
      for (final w in [400, 600]) {
        l.addFont(File('ci/fonts/tel$w.ttf').readAsBytes().then((b) => ByteData.sublistView(b)));
      }
      await l.load();
    });
    bz.data['cbill'] = [{'id': 'cx1', 'sec': 'town', 'name': 'Test', 'amt': '45000', 'st': 'Money received'}, {'id': 'cx2', 'sec': 'engg', 'name': 'Test', 'amt': '30000', 'st': 'Pending'}];
    await t.runAsync(() async {
      await Store.i.clearAll();
      var n = 90;
      for (final (c, sz, r, adv, done, on) in [
        ('Anand Stores', '10 x 5', '14200', '14200', true, '$y-08-11'), ('City Hospital', '10 x 5', '22600', '22600', true, '$y-09-14'), ('Green Park', '10 x 5', '18400', '16400', true, '$y-10-05'),
        ('Lucky Mobiles', '10 x 5', '27800', '27800', true, '$y-11-21'), ('Lakshmi Textiles', '10 x 5', '9200', '9200', true, d), ('Vidya School', '6 x 3', '3800', '3800', true, d), ('Sita Devi', '10 x 3', '13000', '8000', false, d),
        ('Sri Sai Medicals', '4 x 3', '1800', '1800', false, d), ('Ravi Kumar', '10 x 5', '4580', '1000', false, d)]) {
        n++;
        await Store.i.put(Bill(id: 'w$n', billNo: '$n', billDate: on, dDate: on, cName: c, cPhone: '90000000$n', created: n, adv: adv, status: done ? 'Completed' : 'Pending', promise: c == 'Sita Devi' ? '${int.parse(y) + 1}-01-03' : '',
            items: [Item(d: 'Star Flex', sz: sz, q: '1', r: r, m: c)]));
      }
    });
    final th = appTheme();
    Widget app(Widget home) => RepaintBoundary(
        key: key,
        child: MaterialApp(
            theme: th.copyWith(textTheme: th.textTheme.apply(fontFamilyFallback: ['TeluguTest'])),
            debugShowCheckedModeBanner: false,
            navigatorKey: updNav,
            builder: (c, child) => PcFrame(child!),
            home: home));
    Future<void> pics() async {
      await t.pump(const Duration(milliseconds: 700));
      await t.runAsync(() async {
        for (final x in t.widgetList<Image>(find.byType(Image)).toList()) {
          await precacheImage(x.image, t.element(find.byType(MaterialApp)), onError: (_, __) {});
        }
      });
      await t.pump(const Duration(milliseconds: 700));
    }

    await t.pumpWidget(app(const LoginPage()));
    await pics();
    await shot(t, 'v0_login');
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(app(const app0.Shell()));
    await pics();
    await shot(t, 'v1_home');
    for (final (l, n) in [('Bills', 'v2_bills'), ('Due', 'v3_due'), ('C BILL-Work', 'v4_cbill'), ('Office Staff', 'v5_staff'), ('Business', 'v6_business'), ('Printing', 'v7_print'), ('Statement', 'v8_statement'), ('Profile', 'v9_profile')]) {
      await t.tap(find.text(l).first);
      await pics();
      await shot(t, n);
    }
    await t.tap(find.text('New Bill').first);
    await pics();
    await shot(t, 'va_new');
    await t.tap(find.text('Bills').first);
    await pics();
    await t.tap(find.text('Ravi Kumar').first);
    await pics();
    await shot(t, 'vb_view');
    await t.tap(find.text('Dashboard').first);
    await pics();
    expect(find.text('Recent Bills'), findsOneWidget);
    await t.tap(find.text('Pending').first);
    await pics();
    await shot(t, 'vc_sheet');
    pcTest = false;
    pcOpen.value = false;
    debugDisableShadows = true;
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 30));
  });

  testWidgets('printing and statement', (t) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.75;
    Future<void> page(Widget w) async {
      await t.pumpWidget(RepaintBoundary(key: key, child: MaterialApp(theme: appTheme().copyWith(textTheme: appTheme().textTheme.apply(fontFamilyFallback: ['TeluguTest'])), debugShowCheckedModeBanner: false, home: w)));
      await t.pump(const Duration(milliseconds: 600));
    }

    final d = todayStr();
    Bill mk(String id, String no, List<Item> l) => Bill(id: id, billNo: no, billDate: d, cName: 'Ravi Kumar', cPhone: '9000000000', created: int.parse(no), items: l);
    await t.runAsync(() async {
      await Store.i.clearAll();
      await bz.load();
      bz.counted.clear();
      bz.baseline = true;
      await bz.put('stock', {'id': 'r1', 'cat': 'Star Flex', 'name': 'Star Flex · 10 ft', 'w': '10', 'len': '164', 'qty': '2', 'f': {}});
      await Store.i.put(mk('q1', '104', [Item(d: 'Star Flex', sz: '10 x 5', q: '3', r: '500', o: {'pass': '6'}), Item(d: 'Star Flex', sz: '8 x 4', q: '2', r: '300')]));
      await Store.i.put(mk('q2', '105', [Item(d: 'Vinyl Printing', sz: '6 x 3', q: '2', r: '300')]));
    });
    expect(openJobs().length, 3);
    {
      Bill c(String n, String p) => Bill(id: n, billNo: '1', billDate: d, cName: n, cPhone: p, created: 1, items: [Item(d: 'Star Flex', sz: '10 x 5', q: '1', r: '500')]);
      final l = [c('Ravi Kumar', '9000000001'), c('Srinivasa Rao', '9000000002'), c('Lakshmi Traders', '9000000003'), c('Raju', '9000000004'), c('Ravi Teja', '9000000005')];
      String who(String s) => whoIs([s], l).map((b) => b.cName).join(',');
      expect(who('Srinivas Rao ki call cheyyi'), 'Srinivasa Rao');
      expect(who('call laxmi traders'), 'Lakshmi Traders');
      expect(who('rajuki'), 'Raju');
      expect(who('ravi teja'), 'Ravi Teja');
      expect(who('ravi'), 'Ravi Kumar,Ravi Teja');
      expect(who('mahesh'), '');
    }
    // the bill on paper, and deleting it
    await t.runAsync(() async {
      final f = Store.i.byId('q1')!.copy()..adv = '500'..occasion = 'Shop opening'..dDate = d;
      File('out/bill.pdf')..createSync(recursive: true)..writeAsBytesSync(await buildBillPdf(f, Store.i.shop));
      File('out/billft.pdf').writeAsBytesSync(await buildBillPdf(f..showFt = true..gstOn = true..sgst = '9', Store.i.shop));
    });
    await t.runAsync(() => Store.i.put(Store.i.byId('q1')!.copy()..pays = [Pay(700, d)]..promise = addDays(d, 5)));
    await page(Scaffold(body: ListView(padding: const EdgeInsets.all(16), children: [for (final b in Store.i.bills) Container(margin: const EdgeInsets.only(bottom: 10), decoration: cardDeco(16), child: BillRow(b, flat: true))])));
    expect(find.text('9000000000'), findsNWidgets(2));
    expect(find.text('View bill'), findsNWidgets(2));
    await shot(t, 'x0_rows');
    // a customer with many bills: the last one can be reached
    await t.runAsync(() async {
      for (var n = 1; n <= 9; n++) {
        await Store.i.put(Bill(id: 'm$n', billNo: '${200 + n}', billDate: d, cName: 'Kiran', cPhone: '9000000077', created: 200 + n, items: [Item(d: 'Star Flex', sz: '10 x 5', q: '1', r: '500')]));
      }
    });
    await page(Builder(builder: (c) => Scaffold(body: TextButton(onPressed: () => custSheet(c, Store.i.byId('m1')!), child: const Text('hello')))));
    await tapT(t, 'hello');
    await t.pump(const Duration(seconds: 1));
    expect(find.text('All bills (9)'), findsOneWidget);
    await t.drag(find.text('All bills (9)'), const Offset(0, -3000));
    await t.pump(const Duration(seconds: 2));
    await shot(t, 'x7_cust');
    expect(find.textContaining('Bill No : 201').hitTestable(), findsOneWidget);
    Navigator.of(t.element(find.text('hello'))).pop();
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    await t.runAsync(() async {
      for (var n = 1; n <= 9; n++) {
        await Store.i.remove('m$n');
      }
    });
    await page(const Scaffold(body: DueTab()));
    await shot(t, 'x5_due');
    {
      // the test machine has no Telugu letters of its own: an ordinary font is used for the picture
      await t.runAsync(() async {
        final l = FontLoader('TeluguTest');
        for (final w in ['400', '600']) {
          l.addFont(File('ci/fonts/tel$w.ttf').readAsBytes().then((b) => ByteData.sublistView(b)));
        }
        await l.load();
      });
      debugDisableShadows = false; // real, soft shadows on this picture
      final th = appTheme();
      await t.pumpWidget(RepaintBoundary(
          key: key,
          child: MaterialApp(
              theme: th.copyWith(textTheme: th.textTheme.apply(fontFamilyFallback: ['TeluguTest'])),
              debugShowCheckedModeBanner: false,
              home: Builder(builder: (c) => Scaffold(body: TextButton(onPressed: () => welcomePopup(c), child: const Text('hello')))))));
      await t.pump(const Duration(milliseconds: 600));
    }
    await tapT(t, 'hello');
    await t.pump(const Duration(seconds: 2));
    await shot(t, 'x6_reminder');
    debugDisableShadows = true;
    t.takeException(); // no sound on a test machine
    await tapT(t, 'OK, go to home');
    await t.pump(const Duration(seconds: 1));
    t.takeException();
    await t.pump(const Duration(seconds: 1));
    await page(Scaffold(body: ListView(padding: const EdgeInsets.all(16), children: [for (final b in Store.i.bills) Container(margin: const EdgeInsets.only(bottom: 10), decoration: cardDeco(16), child: BillRow(b, flat: true))])));
    expect(find.text('Balance'), findsNothing);
    await t.tap(find.byKey(const ValueKey('open q1')));
    await t.pump(const Duration(milliseconds: 500));
    expect(find.text('Pending'), findsOneWidget);
    expect(find.text('Advance'), findsOneWidget);
    expect(find.text('Paid'), findsOneWidget);
    expect(find.text('Balance'), findsOneWidget);
    await shot(t, 'x3_open');
    await tapT(t, 'Edit');
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    expect(find.byType(EditorPage), findsOneWidget);
    Navigator.of(t.element(find.byType(EditorPage))).pop();
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    await tapT(t, 'Paid amount');
    await t.pump(const Duration(seconds: 1));
    await shot(t, 'x4_pay');
    await type(t, 'Paid amount (₹)', '100');
    await tapT(t, 'Save');
    await t.pump(const Duration(seconds: 3));
    expect(Store.i.byId('q1')!.pays.length, 2);
    expect(Store.i.byId('q1')!.promise, addDays(d, 5));
    await page(EditorPage(bill: Store.i.byId('q1')!, isNew: false, view: true));
    await t.pump(const Duration(seconds: 1));
    await shot(t, 'x6_view');
    await t.tap(find.text('Paid amount'));
    await t.pump(const Duration(seconds: 1));
    await tapT(t, 'PhonePe');
    await type(t, 'Paid amount (₹)', plain(Store.i.byId('q1')!.t.bal));
    await shot(t, 'x7_pay');
    await tapT(t, 'Save');
    await t.pump(const Duration(seconds: 3));
    expect(Store.i.byId('q1')!.t.bal, 0);
    expect(Store.i.byId('q1')!.pays.last.m, 'PhonePe');
    expect(find.text('Due ₹0'), findsOneWidget);
    await shot(t, 'x8_paid');
    await t.runAsync(() => Store.i.put(Store.i.byId('q1')!.copy()..pays = []..promise = ''));
    await page(Builder(builder: (c) => Scaffold(body: TextButton(onPressed: () => Navigator.push(c, MaterialPageRoute(builder: (_) => EditorPage(bill: Store.i.byId('q2')!.copy(), isNew: false))), child: const Text('open')))));
    await tapT(t, 'open');
    await t.pump(const Duration(seconds: 1));
    expect(find.byTooltip('Delete bill'), findsNothing);
    await t.scrollUntilVisible(find.text('Delete this bill'), 500, scrollable: find.byType(Scrollable).first);
    await shot(t, 'x1_end');
    await tapT(t, 'Delete this bill');
    await t.pump(const Duration(seconds: 1));
    await shot(t, 'x2_ask');
    await tapT(t, 'No');
    await t.pump(const Duration(seconds: 1));
    expect(Store.i.byId('q2') != null, true);
    await t.tap(find.text('Save bill'));
    for (var i = 0; i < 9; i++) {
      await t.pump(const Duration(milliseconds: 60));
    }
    expect(find.text('Bill updated successfully'), findsOneWidget);
    await shot(t, 'x3_saved');
    await t.pump(const Duration(seconds: 3));
    expect(find.text('Bill updated successfully'), findsNothing);
    // the owner prints 2 of 3 without choosing the bill
    await t.runAsync(() => ownerPrinted(t: 'Star Flex', sz: '10x5', pass: '6', q: 2));
    expect(bz.usedInk, 100);
    expect(openJobs().first.left + openJobs()[1].left + openJobs()[2].left, 1 + 2 + 2);
    // an operator's print from the server, twice: counted once
    final k = openJobs().firstWhere((j) => j.sz == '10 x 5').k;
    final op = {'id': 'p1', 'k': k, 'no': '104', 't': 'Star Flex', 'sz': '10 x 5', 'pass': '8', 'q': 1, 'by': '103', 'name': 'Suresh', 'at': DateTime.now().millisecondsSinceEpoch - 5000};
    await t.runAsync(() => bz.takePrints([op]));
    await t.runAsync(() => bz.takePrints([op]));
    expect(bz.usedInk, 150);
    // the finished bill takes only the 8 x 4 ones that nobody submitted
    await t.runAsync(() async {
      await Store.i.put(Store.i.byId('q1')!.copy()..status = 'Completed');
      bz.syncUsage();
      bz.syncUsage();
    });
    expect(bz.usedInk, 150 + 64);
    // submitted late, after the bill was finished: nothing more
    final k2 = jobsOf(Store.i.byId('q1')!)[1].k;
    await t.runAsync(() => bz.takePrints([{...op, 'id': 'p2', 'k': k2, 'sz': '8 x 4', 'q': 2}]));
    expect(bz.usedInk, 214);
    await t.runAsync(() => bz.takePrints([{...op, 'id': 'p3', 'k': k2, 'sz': '8 x 4', 'q': 1}])); // one more was printed again
    expect(bz.usedInk, 246);
    await t.runAsync(() => bz.unprint('p3'));
    expect(bz.usedInk, 214);
    await t.runAsync(() => bz.unprint('p3'));
    expect(bz.usedInk, 214);
    final js = jsonEncode(jobsForServer());
    expect(js.contains('Ravi'), isFalse);
    expect(js.contains('p3'), isTrue);

    await page(const PrintingPage());
    await shot(t, 'g1_new');
    await tapT(t, 'Submit');
    expect(find.text('Type the size (10 x 5) and qty'), findsOneWidget);
    await t.pump(const Duration(seconds: 4));
    await type(t, 'Size (ft)', '20 x 10');
    await tapT(t, 'Submit');
    expect(find.text('Choose the pass'), findsOneWidget);
    await t.pump(const Duration(seconds: 4));
    await t.tap(find.byKey(const ValueKey('pass6')));
    await t.pump();
    await tapT(t, 'Submit');
    await t.pump(const Duration(seconds: 4));
    expect(bz.usedInk, 414);
    await shot(t, 'g2_printed');
    await tapT(t, 'To print (1)');
    await shot(t, 'g3_wait');
    await tapT(t, 'Vinyl Printing');
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('pass4')));
    await t.pump();
    await shot(t, 'g4_job');
    await tapT(t, 'Submit');
    await t.pumpAndSettle();
    await t.pump(const Duration(seconds: 4));
    expect(bz.usedInk, 450);
    expect(find.text('To print (0)'), findsOneWidget);

    expect(neat('kalam greetings shop'), 'Kalam Greetings Shop');
    expect(neat('KALAM GREETINGS shop'), 'Kalam Greetings Shop');
    expect(neat('SVS printers మణి a@b.in'), 'SVS Printers మణి a@b.in');
    expect(neat(''), '');
    debugDisableShadows = false;
    for (final n in [1, 2, 3]) {
      await page(Scaffold(backgroundColor: C.bg, body: ListView(key: ValueKey(n), padding: const EdgeInsets.all(16), children: const [SizedBox(height: 260, child: CBillHome())])));
      await t.runAsync(() => precacheImage(const AssetImage('assets/img/kmc.png'), t.element(find.byType(CBillHome))));
      await t.pump(const Duration(milliseconds: 400));
      await shot(t, 'c1_m$n');
    }
    bz.data['cbill'] = [{'id': 'cx1', 'sec': 'town', 'name': 'Test', 'amt': '45000', 'st': 'Money received'}, {'id': 'cx2', 'sec': 'revenue', 'name': 'Test', 'amt': '30000', 'st': 'Pending'}];
    t.view.padding = const FakeViewPadding(top: 104);
    await page(Scaffold(backgroundColor: C.bg, body: ListView(padding: const EdgeInsets.all(16), children: const [SizedBox(height: 260, child: CBillHome())])));
    await tapT(t, 'C BILL-Work');
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    for (final x in ['Town Planning', 'Revenue', 'Sanitary', 'Administration', 'Engineering', 'M Book']) {
      expect(find.text(x), findsOneWidget);
    }
    await t.runAsync(() async {
      for (final k in ['est', 'cb', 'te']) {
        await precacheImage(AssetImage('assets/img/nb_$k.png'), t.element(find.byType(MaterialApp)));
      }
      for (final k in ['town', 'revenue', 'sanitary', 'admin', 'engg', 'mbook']) {
        await precacheImage(AssetImage('assets/img/cb_$k.png'), t.element(find.byType(MaterialApp)));
      }
    });
    await t.pump(const Duration(milliseconds: 300));
    await shot(t, 'c2_page');
    for (final (l, k) in [('Bills', 'ca_bills'), ('Due', 'cb_due'), ('Received', 'cc_got')]) {
      await t.tap(find.text(l).last);
      await t.pump(const Duration(seconds: 1));
      await shot(t, k);
    }
    await t.tap(find.text('Home').last);
    await t.pump(const Duration(seconds: 1));
    await tapT(t, 'Engineering');
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    expect(find.text('No bills yet'), findsOneWidget);
    expect(find.text('New Bill'), findsNothing);
    Navigator.of(t.element(find.text('No bills yet'))).push(MaterialPageRoute(builder: (_) => const EstimatePage(sec: 'engg')));
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    await tapT(t, 'Save');
    expect(find.text('Type the name of the work'), findsOneWidget);
    await t.pump(const Duration(seconds: 4));
    await type(t, 'Name of the Work', 'Road work ward 5');
    await tapT(t, 'Subject (Telugu)');
    await t.pump(const Duration(seconds: 1));
    await tapT(t, 'Work detail boards');
    await t.pump(const Duration(seconds: 1));
    await type(t, 'ROC No.', 'ROC 1390/2026/G1');
    await type(t, 'Description of work', 'SASA Awareness flexie boards (Flexie, frame, poles, labour and transport)');
    await type(t, 'Qty', '4');
    await type(t, 'L ft', '15');
    await type(t, 'W ft', '10');
    await type(t, 'Est. Cost of one (₹)', '13500');
    expect(find.text('₹54,000'), findsWidgets);
    await shot(t, 'c3_add');
    t.view.physicalSize = const Size(1080, 4200);
    await t.pump();
    await shot(t, 'c5_form');
    t.view.physicalSize = const Size(1080, 9600);
    await t.pump();
    for (final x in ['C Bill (Form 72)']) {
      await t.tap(find.text(x));
      await t.pump(const Duration(milliseconds: 400));
    }
    await type(t, 'Suchika 1 (GO No)', 'G.O.Ms.No.142');
    await tapT(t, 'Add suchika');
    await type(t, 'Suchika 3', 'Second one');
    var dn = 0;
    for (final l in ['From', 'To', 'Suchika 2: Note file date', 'Quotation date', 'Last date for quotations', 'Date', 'Date', 'Work order date']) {
      // the two dates of the vendors have the same name: an entered one is not empty any more
      await t.tap(find.text(l).at(l == 'Date' && dn == 6 ? 1 : 0));
      await t.pump(const Duration(seconds: 1));
      await t.tap(find.text('${10 + dn}').last);
      await t.pump(const Duration(milliseconds: 300));
      await t.tap(find.text('OK').last);
      await t.pump(const Duration(seconds: 1));
      dn++;
    }
    await t.pump(const Duration(milliseconds: 400));
    await shot(t, 'c8_all');
    for (final x in ['C Bill (Form 72)']) {
      await t.tap(find.text(x));
      await t.pump(const Duration(milliseconds: 400));
    }
    t.view.physicalSize = const Size(1080, 4200);
    await t.pump();
    expect(find.text('₹56,700'), findsWidgets);
    t.view.physicalSize = const Size(1080, 2400);
    await t.pump();
    await tapT(t, 'Save');
    await t.pump(const Duration(milliseconds: 300));
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 3));
    expect(bz.of('cbill').length, 3);
    expect(bz.of('cbill').first['amt'], '54000');
    expect(bz.of('cbill').first['roc'], 'ROC 1390/2026/G1');
    expect(bz.of('cbill').first['ref'], 'G.O.Ms.No.142\nSecond one');
    debugPrint('DATES ${{for (final k in ['from', 'to', 'nfd', 'nd', 'ld', 'qd', 'f2d', 'wd', 'd']) k: bz.of('cbill').first[k]}}');
    await t.runAsync(() async => File('out/tef.pdf').writeAsBytesSync(await buildNotePdf(bz.of('cbill').first, style: 2)));
    await shot(t, 'c6_view');
    await t.tap(find.byType(BackButton).last);
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Road work ward 5'), findsOneWidget);
    final est = <String, dynamic>{
      'id': 'e9', 'sec': 'sanitary', 'gst': '5', 'st': 'Pending', 'd': d,
      'name': 'To creating Awareness SWARNAANDHRA - SWACHANDHRA Programme Flexies, Stickers, Etc., Promote material supplied',
      'items': [
        {'d': 'SASA Jalaharathi flexie banners', 'a': '1', 'q': '2', 'l': '6', 'w': '4', 'r': '750'},
        {'d': 'SASA Awareness flexie boards (Flexie, frame, poles, labour and transport)', 'a': '1', 'q': '4', 'l': '15', 'w': '10', 'r': '13500'},
        {'d': 'Juvvaladinne SASA flexie boards (Flexie, frame, poles, labour)', 'a': '1', 'q': '2', 'l': '20', 'w': '10', 'r': '15000'},
        {'d': 'Auto up and down tranport charges for Juvvaladinne', 'a': '1', 'q': '2', 'l': '', 'w': '', 'r': '4000'},
      ],
    };
    expect(estSub(est), 93500);
    expect(estGst(est), 4675);
    expect(estTotal(est), 98175);
    await t.runAsync(() async {
      File('out/est.pdf').writeAsBytesSync(await buildEstimatePdf({...est, 'from': '2026-12-01', 'to': '2026-12-28'}));
      File('out/est3.pdf').writeAsBytesSync(await buildEstimatePdf({...est, 'from': '2026-12-01', 'to': '2026-12-28'}, style: 2));
      final f = {...est, 'sec': 'revenue', 'from': '2026-12-01', 'to': '2026-12-28', 'wg': '0', 'w1': '21', 'w2': '40', 'tw': cTopics['revenue']![0].te, 'ref': cTopics['revenue']![0].ref, 'roc': 'ROC 1390/2026/G1', 'ev': '1.00', 'nfd': '2026-11-18', 'f2': 'రెండవ వెండర్ (నమూనా)', 'f2a': '104500', 'f2d': '2026-11-24', 'who': 'P. Nagaraju, Proprietor of M/s Maniraj Flex Printing', 'nd': '2026-11-20', 'ld': '2026-11-25', 'qd': '2026-11-24', 'wd': '2026-11-30', 'bn': '12'};
      for (final i in [1, 2]) {
        File('out/cb$i.pdf').writeAsBytesSync(await buildCBillPdf(f, style: i));
        File('out/te$i.pdf').writeAsBytesSync(await buildNotePdf(i == 2 ? f : {...f, 'sec': 'town', 'tw': cTopics['town']![0].te, 'ref': cTopics['town']![0].ref, 'w1': '', 'w2': '', 'to': '', 'roc': '1390/2025/G1'}, style: i));
      }
      File('out/est2.pdf').writeAsBytesSync(await buildEstimatePdf({...est, 'from': '2026-12-01', 'to': '2026-12-28', 'name': 'కావలి పట్టణంలో రోడ్డు పనులు', 'items': [for (var i = 0; i < 30; i++) (est['items'] as List)[i % 4]]}));
    });
    debugDisableShadows = true;
    t.view.padding = FakeViewPadding.zero;
    t.view.padding = const FakeViewPadding(top: 104);
    debugDisableShadows = false;
    await t.pump();
    for (final (id, n, d, a) in [('zz1', 'Water tank boards', '2026-11-18', 24000), ('zz2', 'Drainage name boards', '2026-11-05', 16500), ('zz3', 'CC road details flex', '2026-12-10', 38200)]) {
      await bz.put('cbill', {'id': id, 'sec': 'engg', 'name': n, 'd': d, 'amt': a, 'st': cStates[0]});
    }
    await t.pump(const Duration(seconds: 1));
    await shot(t, 'c4_list');
    await t.tap(find.text('All months'));
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    await shot(t, 'cd_menu');
    await t.tap(find.text('November 2026').last);
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Water tank boards'), findsOneWidget);
    expect(find.text('Road work ward 5'), findsNothing);
    await shot(t, 'ce_month');
    await t.tap(find.text('November 2026').first);
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.text('All months').last);
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    for (final id in ['zz1', 'zz2', 'zz3']) {
      await bz.remove('cbill', bz.of('cbill').firstWhere((x) => x['id'] == id));
    }
    await t.pump(const Duration(seconds: 1));
    await tapT(t, 'Road work ward 5');
    await t.pump(const Duration(seconds: 1));
    for (final (b, a) in [('Paid amount', '20000'), ('Paid amount', '10000')]) {
      await tapT(t, b);
      await t.pump(const Duration(seconds: 1));
      await type(t, 'Amount (₹)', a);
      await tapT(t, 'Save');
      await t.pump(const Duration(seconds: 1));
      await t.pump(const Duration(seconds: 1));
    }
    expect(find.text('₹24,000'), findsWidgets);
    expect(cGot(cWorks('engg').first), 30000);
    await shot(t, 'c9_open');
    await tapT(t, 'Paid amount');
    await t.pump(const Duration(seconds: 1));
    await type(t, 'Amount (₹)', '23460');
    await t.tap(find.byType(CheckboxListTile));
    await t.pump(const Duration(seconds: 1));
    await shot(t, 'cf_got');
    await tapT(t, 'Save');
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 3));
    expect(cDue(cWorks('engg').first), 0);
    expect(cGot(cWorks('engg').first), 53460);
    expect(cWorks('engg').first['st'], cStates[2]);
    expect(find.text('Paid amount'), findsNothing);
    await shot(t, 'cg_zero');
    await tapT(t, 'Road work ward 5');
    await t.pump(const Duration(seconds: 1));
    t.view.physicalSize = const Size(1080, 1500);
    await t.pump();
    await t.drag(find.text('Road work ward 5'), const Offset(0, -140));
    await t.pump(const Duration(milliseconds: 100));
    await t.pump(const Duration(seconds: 1));
    await shot(t, 'c7_band');
    t.view.physicalSize = const Size(1080, 2400);
    t.view.padding = FakeViewPadding.zero;
    debugDisableShadows = true;
    await t.pump();
    Navigator.of(t.element(find.byType(CWorksPage))).popUntil((r) => r.isFirst);
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    await page(const StatementPage());
    await shot(t, 'g5_statement');
    await tapT(t, 'Custom date');
    await shot(t, 'g6_custom');
    await page(Scaffold(body: ListView(padding: const EdgeInsets.all(16), children: const [ManageBoxes()])));
    await shot(t, 'g7_manage');
    await page(Scaffold(body: HomeTab(goTab: (_) {}, header: const SizedBox(height: 60))));
    await shot(t, 'g8_home');
    await t.fling(find.byType(CustomScrollView), const Offset(0, 420), 900);
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    await shot(t, 'g9_refresh');
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('Updated'), findsOneWidget);
    await t.pump(const Duration(seconds: 5));
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });

  // the clock of the home page never ends: here it is a timer that ends at once
  testWidgets('home', (t) => runZoned(() async {
    t.view.physicalSize = const Size(1080, 4560);
    t.view.devicePixelRatio = 2.75;
    debugDisableShadows = false;
    app0.firstOpenToday = false;
    app0.welcomeOn = false; // no welcome box over the page
    final d = todayStr();
    bz.data['cbill'] = [{'id': 'cx1', 'sec': 'town', 'name': 'Test', 'amt': '45000', 'st': 'Money received'}, {'id': 'cx2', 'sec': 'engg', 'name': 'Test', 'amt': '30000', 'st': 'Pending'}];
    await t.runAsync(() async {
      await Store.i.clearAll();
      var n = 100;
      for (final (c, sz, r, adv, done) in [('Lakshmi Textiles', '10 x 5', '9200', '9200', true), ('Vidya School', '6 x 3', '3800', '3800', true), ('Sita Devi', '10 x 3', '13000', '8000', false), ('Sri Sai Medicals', '4 x 3', '1800', '1800', false), ('Ravi Kumar', '10 x 5', '4580', '1000', false)]) {
        n++;
        await Store.i.put(Bill(id: 'h$n', billNo: '$n', billDate: d, dDate: d, cName: c, cPhone: '90000000${n % 100}', created: n, adv: adv, status: done ? 'Completed' : 'Pending',
            items: [Item(d: 'Star Flex', sz: sz, q: '1', r: r, m: c)]));
      }
    });
    await t.pumpWidget(RepaintBoundary(key: key, child: MaterialApp(theme: appTheme().copyWith(textTheme: appTheme().textTheme.apply(fontFamilyFallback: ['TeluguTest'])), debugShowCheckedModeBanner: false, navigatorKey: updNav, home: const app0.Shell())));
    await t.pump(const Duration(milliseconds: 100));
    await t.runAsync(() async {
      for (final x in t.widgetList<Image>(find.byType(Image)).toList()) {
        await precacheImage(x.image, t.element(find.byType(MaterialApp)), onError: (_, __) {});
      }
    });
    await shot(t, 'h1_home');
    expect(find.text('Suresh'), findsNothing);
    expect(find.text('Staff attendance'), findsNothing);
    t.view.physicalSize = const Size(1080, 2400);
    t.view.padding = const FakeViewPadding(top: 104);
    await t.pump();
    await shot(t, 'h7_top');
    print('RECT view ${t.view.devicePixelRatio} shell ${t.getRect(find.byType(app0.Shell))} home ${t.getRect(find.byType(HomeTab))} scroll ${t.getRect(find.byType(CustomScrollView))} head ${t.getRect(find.byType(OwnerAvatar))}');
    for (final e in find.ancestor(of: find.byType(HomeTab), matching: find.byWidgetPredicate((w) => w is Column || w is Material || w is Container || w is Stack || w is Transform)).evaluate()) {
      final b = e.renderObject as RenderBox;
      print('RECT ${e.widget.runtimeType} ${b.localToGlobal(Offset.zero)} ${b.size}');
    }
    await t.runAsync(() => precacheImage(const AssetImage('assets/img/kmc.png'), t.element(find.byType(MaterialApp))));
    await t.pump(const Duration(milliseconds: 300));
    await shot(t, 'hs_a');
    final x0 = t.getTopLeft(find.text('C BILL-Work')).dx;
    await t.fling(find.text('C BILL-Work'), const Offset(-200, 0), 900);
    final sw = <double>[];
    for (var i = 0; i < 90; i++) {
      await t.pump(const Duration(milliseconds: 16));
      sw.add(x0 - t.getTopLeft(find.text('C BILL-Work')).dx);
    }
    debugPrint('SWIPE ${[for (var i = 0; i < 90; i += 3) sw[i].round()].join(' ')}');
    expect(sw.reduce((a, b) => a > b ? a : b) - sw.last, inInclusiveRange(-6, 6)); // it stays at the margin, only the picture stretches
    expect((sw.last - sw[80]).abs(), lessThan(1));
    await shot(t, 'hs_b');
    await t.drag(find.text('Pending').first, const Offset(300, 0));
    await t.pump(const Duration(milliseconds: 100));
    await t.pump(const Duration(seconds: 2));
    for (final (n, d) in [('h7_scrolled', 78.0), ('h8_scrolled', 420.0)]) {
    await t.drag(find.text('Business').first, const Offset(-600, 0));
    await t.pump(const Duration(seconds: 2));
    await shot(t, 'h9_boxes');
      await t.drag(find.byType(CustomScrollView), Offset(0, -d));
      await t.runAsync(() => precacheImage(const AssetImage('assets/img/kmc.png'), t.element(find.byType(MaterialApp))));
      await t.pump(const Duration(milliseconds: 600));
      await shot(t, n);
    }
    await t.drag(find.byType(CustomScrollView), const Offset(0, 500));
    for (var i = 0; i < 60; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    t.view.resetPadding();
    t.view.physicalSize = const Size(1080, 4560);
    await t.pump();
    // pulled far down: the list moves only a little, comes back in one movement, and refreshes
    t.view.physicalSize = const Size(1080, 2400);
    await t.pump();
    final it = find.text('Works & Bills');
    final y0 = t.getTopLeft(it).dy;
    final g = await t.startGesture(t.getCenter(it));
    final path = <String>[];
    void note() => path.add((t.getTopLeft(it).dy - y0).toStringAsFixed(0));
    for (var i = 0; i < 40; i++) {
      await g.moveBy(const Offset(0, 8));
      await t.pump(const Duration(milliseconds: 16));
      if (i % 4 == 3) note();
    }
    final y1 = t.getTopLeft(it).dy;
    await shot(t, 'h3_pull');
    path.add('|');
    await g.up();
    for (var i = 0; i < 60; i++) {
      await t.pump(const Duration(milliseconds: 16));
      if (i % 3 == 0) note();
      if (i == 40) await shot(t, 'h3_spin');
    }
    debugPrint('SWING ${path.join(' ')}');
    expect(y1 - y0, inInclusiveRange(2, 64)); // a little, not far
    for (var i = 0; i < 40; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect((t.getTopLeft(it).dy - y0).abs(), lessThan(1));
    // a hard throw to the end: a small swing there, then still
    final sc = t.state<ScrollableState>(find.descendant(of: find.byType(CustomScrollView), matching: find.byType(Scrollable)).first).position;
    await t.fling(find.byType(CustomScrollView), const Offset(0, -300), 4000);
    final th = <String>[];
    var most = 0.0;
    for (var i = 0; i < 150; i++) {
      await t.pump(const Duration(milliseconds: 16));
      if (i % 5 == 0) th.add((sc.pixels - sc.maxScrollExtent).toStringAsFixed(0));
      if (sc.pixels - sc.maxScrollExtent > most) most = sc.pixels - sc.maxScrollExtent;
    }
    debugPrint('THROW most ${most.toStringAsFixed(1)}: ${th.join(' ')}');
    expect(most, inInclusiveRange(0, 40));
    expect((sc.pixels - sc.maxScrollExtent).abs(), lessThan(1));
    t.view.physicalSize = const Size(1080, 4560);
    await t.pump(const Duration(seconds: 1));
    // the row always rests at one of its two margins
    final row = t.state<ScrollableState>(find.descendant(of: find.byType(ManageBoxes), matching: find.byType(Scrollable)).first).position;
    Future<void> swipe(double d) async {
      final h = await t.startGesture(t.getCenter(find.byType(ManageBoxes)));
      for (var i = 0; i < 12; i++) {
        await h.moveBy(Offset(d / 12, 0), timeStamp: Duration(milliseconds: 16 * i));
        await t.pump(const Duration(milliseconds: 16));
      }
      await h.up(timeStamp: const Duration(milliseconds: 180));
      for (var i = 0; i < 70; i++) {
        await t.pump(const Duration(milliseconds: 16));
      }
    }

    await swipe(-90);
    debugPrint('ROW ${row.pixels} of ${row.maxScrollExtent}');
    expect((row.pixels - row.maxScrollExtent).abs(), lessThan(1));
    await swipe(-300);
    expect((row.pixels - row.maxScrollExtent).abs(), lessThan(1));
    await swipe(80);
    expect(row.pixels.abs(), lessThan(1));
    await swipe(-600);
    await shot(t, 'h2_swipe');
    expect(find.text('Statement'), findsOneWidget);
    t.view.physicalSize = const Size(1080, 2400);
    await t.pump();
    cloud.role = 'owner';
    await tapT(t, 'Profile');
    await pics(t);
    await shot(t, 'p1_profile');
    await t.drag(find.text('GSTIN'), const Offset(0, -420));
    await t.pump(const Duration(seconds: 1));
    await shot(t, 'p2_profile');
    for (var i = 0; i < 4; i++) {
      await t.dragFrom(const Offset(200, 500), const Offset(0, -260));
      await t.pump(const Duration(seconds: 1));
    }
    await shot(t, 'p3_profile');
    expect(find.text('Clear all bills'), findsNothing);
    expect(find.text('Logout'), findsWidgets);
    await tapT(t, 'More options');
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Clear all bills'), findsOneWidget);
    await shot(t, 'p4_more');
    await t.tapAt(const Offset(200, 60));
    await t.pump(const Duration(seconds: 1));
    cloud.role = null;
    await tapT(t, 'Home');
    updater.build = 381;
    updater.news = ['Neat home page', 'Smooth scrolling', 'Names under icons'];
    unawaited(updater.show());
    await t.pump();
    await pics(t);
    await shot(t, 'h4_update');
    expect(find.text('Update now'), findsOneWidget);
    await tapT(t, 'Later');
    expect(find.text('Update now'), findsNothing);
    debugDisableShadows = true;
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 25));
  }, zoneSpecification: ZoneSpecification(createPeriodicTimer: (s, p, z, d, f) => p.createTimer(z, Duration.zero, () {}))));

  testWidgets('live map pages', (t) async => runZoned(() async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.75;
    debugDisableShadows = false;
    plainMap = true;
    final now = DateTime.now().millisecondsSinceEpoch;
    final t0 = now - 3600000;
    final trips = [
      {'id': 'a', 'place': 'Vidya School', 'lat': 14.92, 'lng': 79.99, 'what': '', 'start': t0, 'reached': t0 + 600000, 'back': t0 + 1500000, 'on': false},
      {'id': 'b', 'place': 'Ravi Kumar', 'lat': 14.93, 'lng': 79.985, 'what': 'Flex fitting, take ladder', 'start': now - 600000, 'on': true},
    ];
    final pts = [
      [t0, 14.9132, 79.9929, 1], [t0 + 60000, 14.915, 79.992], [t0 + 300000, 14.92, 79.99], [t0 + 900000, 14.92, 79.99001], [t0 + 1400000, 14.9132, 79.9929],
      [now - 600000, 14.9132, 79.9929, 1], [now - 300000, 14.918, 79.99], [now - 5000, 14.924, 79.988],
    ];
    expect(stopsOf(pts).length, 1);
    expect(placeIn('https://www.google.com/maps/place/X/@14.91,79.99,17z/data=!3d14.9201!4d79.9911')!.lat, 14.9201);
    expect(placeIn('14.9132, 79.9929')!.lng, 79.9929);
    expect(placeIn('Station Road'), null);
    final sent = <Object?>[];
    cloud.role = 'owner';
    cloud.fake = (p, b) async {
      sent.add([p, b]);
      if (p.startsWith('/owner/trips')) {
        return {'now': now, 'shop': {'lat': 14.9132, 'lng': 79.9929}, 'places': [{'place': 'Vidya School', 'lat': 14.92, 'lng': 79.99}, {'place': 'Church hall', 'lat': 14.93, 'lng': 79.98}],
          'staff': [
            {'id': '101', 'name': 'Suresh', 'phone': '9000000001', 'trips': trips, 'last': {'t': now - 5000}, 'km': 4.2},
            {'id': '102', 'name': 'Ramesh', 'phone': '9000000002', 'trips': [{'id': 'c', 'place': 'Sri Sai Medicals', 'lat': 14.92, 'lng': 79.99}], 'last': null, 'km': 0},
            {'id': '103', 'name': 'Kiran', 'phone': '9000000003', 'trips': [], 'last': null, 'km': 0},
          ]};
      }
      if (p.startsWith('/owner/trip')) return {'now': now, 'trips': trips, 'last': {'t': now - 5000}, 'km': 4.2, 'pts': p.endsWith('since=0') ? pts : []};
      return {};
    };
    Future<void> show(Widget w, String n) async {
      await t.pumpWidget(RepaintBoundary(key: key, child: MaterialApp(key: UniqueKey(), theme: appTheme().copyWith(textTheme: appTheme().textTheme.apply(fontFamilyFallback: ['TeluguTest'])), debugShowCheckedModeBanner: false, home: w)));
      await t.pump(const Duration(milliseconds: 100));
      await t.pump(const Duration(milliseconds: 400));
      await t.runAsync(() async {
        for (final x in t.widgetList<Image>(find.byType(Image)).toList()) {
          await precacheImage(x.image, t.element(find.byType(MaterialApp)), onError: (_, __) {});
        }
      });
      await t.pump(const Duration(milliseconds: 300));
      await shot(t, n);
    }

    await show(const LiveStaffPage(), 'm1_staff');
    expect(find.text('Going to Ravi Kumar'), findsOneWidget);
    await tapT(t, 'Send staff');
    await t.pump(const Duration(seconds: 1));
    await shot(t, 'm2_send');
    await tapT(t, 'Choose the place');
    await t.pump(const Duration(seconds: 1));
    await shot(t, 'm3_place');
    await tapT(t, 'Church hall');
    await t.pump(const Duration(seconds: 1));
    await shot(t, 'm4_pin');
    await tapT(t, 'Send here');
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Church hall'), findsOneWidget);
    await tapT(t, 'Send Suresh');
    await t.pump(const Duration(seconds: 1));
    final s = sent.map((e) => (e as List)).firstWhere((e) => e[0] == '/owner/send')[1] as Map;
    expect(s['place'], 'Church hall');
    expect(s['id'], '101');
    await t.pump(const Duration(seconds: 5));
    await show(LiveMapPage(id: '101', name: 'Suresh', phone: '9000000001', shop: const {'lat': 14.9132, 'lng': 79.9929}), 'm5_live');
    expect(find.text('LIVE'), findsOneWidget);
    Track.i.trips = [{'id': 'b', 'place': 'Ravi Kumar', 'lat': 14.93, 'lng': 79.985, 'what': 'Flex fitting, take ladder'}];
    await show(const Scaffold(backgroundColor: Color(0xFFF6F8FD), body: Padding(padding: EdgeInsets.all(16), child: SingleChildScrollView(child: TripBox()))), 'm6_wait');
    Track.i.trips = [{'id': 'b', 'place': 'Ravi Kumar', 'lat': 14.93, 'lng': 79.985, 'what': 'Flex fitting, take ladder', 'start': now, 'on': true}];
    Track.i.on = 'b';
    Track.i.lat = 14.92;
    Track.i.lng = 79.99;
    await show(const Scaffold(backgroundColor: Color(0xFFF6F8FD), body: Padding(padding: EdgeInsets.all(16), child: SingleChildScrollView(child: TripBox()))), 'm7_go');
    late final Uint8List jpg;
    await t.runAsync(() async => jpg = (await rootBundle.load('assets/img/owner.jpg')).buffer.asUint8List());
    await show(FaceScanPage(register: true, title: 'Face registration', name: 'Mani', shown: jpg), 'm8_face');
    // the photo as a camera would see it from an arm's length
    late final Uint8List far;
    await t.runAsync(() async {
      final o = im.decodeImage(jpg)!, w = 540, h = 1200;
      final bg = im.gaussianBlur(im.copyResize(im.copyCrop(o, x: 0, y: 0, width: o.width, height: o.height ~/ 4), width: 135, height: 300), radius: 14);
      final all = im.copyResize(bg, width: w, height: h, interpolation: im.Interpolation.linear);
      final p = im.copyResize(o, width: w), top = 330;
      for (var y = 0; y < p.height && y + top < h; y++) {
        for (var x = 0; x < w; x++) {
          final a = [y / 60, 1.0].reduce((a, b) => a < b ? a : b), q = p.getPixel(x, y), b = all.getPixel(x, y + top);
          all.setPixelRgb(x, y + top, q.r * a + b.r * (1 - a), q.g * a + b.g * (1 - a), q.b * a + b.b * (1 - a));
        }
      }
      far = im.encodeJpg(all, quality: 92);
    });
    cloud.role = null;
    cloud.fake = (p, b) async => p == '/open' ? {'owner': true} : {};
    await show(const HelloPage(), 'n0_hello');
    expect(find.text('Face Attendance'), findsOneWidget);
    expect(find.text('Registration'), findsOneWidget);
    await tapT(t, 'Who are you?');
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Owner'), findsOneWidget);
    expect(find.text('Continue with Google'), findsNothing);
    await shot(t, 'n0_list');
    await t.tap(find.text('Staff').last);
    await t.pump(const Duration(seconds: 1));
    cloud.fake = (p, b) async => p == '/open' ? {'owner': false} : {};
    await show(HelloPage(key: UniqueKey()), 'n0_hello2');
    await tapT(t, 'Who are you?');
    await t.pump(const Duration(seconds: 1));
    await shot(t, 'n0_list2');
    await t.tap(find.text('Owner').last);
    await t.pump(const Duration(seconds: 1));
    await tapT(t, 'Register');
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Shop code'), findsNothing);
    expect(find.text('Owner sign up'), findsOneWidget);
    await shot(t, 'n0_owner');
    await t.tap(find.byIcon(Icons.arrow_back_rounded).hitTestable().last);
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Owner sign up'), findsNothing); // the arrow is not covered by the box
    await show(const OwnerPage(), 'n0_known');
    await type(t, 'Email', 'a@example.com');
    await type(t, 'Password', 'example1');
    await type(t, 'Password again', 'example1');
    cloud.fake = (p, b) async => p == '/owner/setup' ? {'role': 'owner', 'token': 'x'} : {};
    await tapT(t, 'Next: face');
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Scan face'), findsOneWidget);
    expect(cloud.role, 'owner');
    await shot(t, 'n0_face');
    await t.tap(find.text('Later'));
    for (var i = 0; i < 9; i++) {
      await t.pump(const Duration(milliseconds: 90));
    }
    expect(find.text('Registration successful'), findsOneWidget);
    expect(find.text('Face login'), findsOneWidget); // now the face is the big one
    expect(find.text('Registration'), findsNothing);
    Finger.ready.value = true;
    await t.pump(const Duration(milliseconds: 100));
    await shot(t, 'n0_ok');
    await t.pump(const Duration(seconds: 3));
    await shot(t, 'n0_face_in');
    expect(find.text('Fingerprint'), findsOneWidget);
    expect(find.text('Email'), findsOneWidget);
    expect(find.text('Who are you?'), findsNothing);
    cloud.role = 'staff';
    await show(HelloPage(key: UniqueKey()), 'n0_staff_in');
    expect(find.text('Fingerprint'), findsOneWidget);
    expect(find.text('Face Attendance'), findsOneWidget);
    await show(const LockPage(), 'n0_lock');
    cloud.role = null;
    await show(const CreateIdPage(), 'n0_staff');
    expect(find.text('Next: face'), findsOneWidget);
    expect(find.text('Shop code'), findsNothing);
    await show(const LoginPage(), 'n1_login');
    await tapT(t, 'Forgot password?');
    await t.pump(const Duration(seconds: 1));
    await shot(t, 'n2_forgot');
    cloud.role = 'owner';
    expect(find.textContaining('Register the owner'), findsNothing);
    Track.i.on = null; // before the staff page
    cloud.role = 'staff';
    final td = DateTime.now().toIso8601String().substring(0, 10);
    cloud.fake = (p, b) async => p.startsWith('/me')
        ? {'id': '101', 'name': 'Mani', 'role': 'Operator', 'email': 'a@example.com', 'status': 'ok', 'today': td, 'now': now, 'printer': true,
           'days': {td: {'in': now - 3300000, 'out': now}}, 'money': {'id': 'w', 'name': 'Mani', 'role': 'Operator', 'salary': 0, 'att': {}, 'times': {}, 'tx': []}}
        : p == '/trip' ? {'now': now, 'trips': [], 'shop': null} : {};
    await show(const StaffHome(), 'q1_staff');
    cloud.fake = (p, b) async => p.startsWith('/me') ? {'id': '101', 'name': 'Mani', 'role': 'Operator', 'email': 'a@example.com', 'status': 'ok', 'today': td, 'now': now, 'printer': true, 'days': {}, 'money': {'id': 'w', 'name': 'Mani', 'role': 'Operator', 'salary': 15500, 'att': {}, 'times': {}, 'tx': []}} : {'now': now};
    await show(const StaffHome(), 'q2_att');
    if (!isSunday(td)) expect(find.text('Attendance'), findsWidgets);
    final out4 = <Map>[];
    cloud.fake = (p, b) async {
      if (p == '/print' && b != null) out4.add(b as Map);
      return {'me': '101', 'today': td, 'jobs': [{'k': 'b1|Star Flex|10x5|0', 'no': '104', 't': 'Star Flex', 'sz': '10 x 5', 'q': 2, 'p': 0, 'pass': '6'}], 'drop': [],
        'prints': [for (final e in out4) {...e, 'by': '101', 'name': 'Mani', 'at': now}]};
    };
    await show(const OperatorPage(), 'g8_op');
    await type(t, 'Size (ft)', '10x5');
    await type(t, 'Qty', '2');
    await t.tap(find.byKey(const ValueKey('pass4')));
    await t.pump(const Duration(milliseconds: 400));
    await shot(t, 'g8_op2');
    await tapT(t, 'Submit');
    await t.pump(const Duration(seconds: 5));
    expect(out4.single['k'], 'b1|Star Flex|10x5|0');
    expect(out4.single['pass'], '4');
    expect(out4.single['q'], 2);
    await shot(t, 'g8_op3');
    cloud.role = 'owner';
    await show(FaceScanPage(key: UniqueKey(), register: false, title: 'Face Attendance', shown: jpg, looking: true), 'n3_look');
    await show(FaceScanPage(key: UniqueKey(), register: false, title: 'Face Attendance', name: 'Mani', shown: jpg), 'n4_found');
    await show(DonePage(kind: 'in', name: 'Suresh', rec: {'in': now}, pic: jpg), 'm9_done');
    cloud.role = 'owner';
    cloud.fake = (p, b) async => {};
    await show(Scaffold(body: ProfileTab(onBack: () {})), 'q3_top');
    await t.scrollUntilVisible(find.text('Logout').last, 400, scrollable: find.byType(Scrollable).first);
    await t.drag(find.byType(Scrollable).first, const Offset(0, -900));
    await t.pump(const Duration(seconds: 2));
    await shot(t, 'q3_owner');
    expect(AutoLock.due(null, 100, 30), false);
    expect(AutoLock.due(0, 29 * 60000, 30), false);
    expect(AutoLock.due(0, 30 * 60000, 30), true);
    expect(AutoLock.due(0, 99 * 60000, 0), false);
    await t.runAsync(() async {
      await AutoLock.i.keep([1, 0]);
      expect(await AutoLock.i.face(), [1, 0]);
      cloud.role = 'staff';
      cloud.id = '101';
      expect(await AutoLock.i.face(), null); // another person's face does not open it
      cloud.role = 'owner';
      await AutoLock.i.choose(30);
    });
    await show(const LockPage(), 'r1_lock');
    await show(Builder(builder: (c) => Scaffold(body: Center(child: TextButton(onPressed: () => lockSheet(c), child: const Text('go'))))), 'r2_x');
    await tapT(t, 'go');
    await t.pump(const Duration(seconds: 1));
    await shot(t, 'r2_sheet');
    cloud.members = [
      Member({'id': '104', 'name': 'Suresh', 'role': 'Operator', 'phone': '9000000001', 'email': 'suresh@example.com', 'status': 'pending'}),
      Member({'id': '105', 'name': 'Ravi', 'role': 'Helper', 'phone': '9000000002', 'email': 'ravi@example.com', 'status': 'pending'}),
      Member({'id': '106', 'name': 'Kiran', 'role': 'Designer', 'phone': '9000000003', 'email': 'kiran@example.com', 'status': 'pending'}),
    ];
    cloud.ownerDays = {};
    cloud.knowsDays = true;
    await show(Scaffold(body: HomeTab(goTab: (_) {})), 'n7_home');
    expect(find.text('Approve'), findsNothing); // the home page stays clean
    await show(const TodayPage(), 'n8_today');
    expect(find.text('Approvals (3)'), findsOneWidget);
    if (!isSunday(td)) expect(find.text('Attendance'), findsOneWidget);
    await tapT(t, 'Kiran');
    await t.pump(const Duration(seconds: 1));
    await shot(t, 'n9_one');
    await t.tapAt(const Offset(200, 30));
    await t.pump(const Duration(seconds: 1));
    cloud.ownerDone({'in': 1, 'out': 2});
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('Attendance'), findsNothing);
    cloud.members = [];
    expect(TodayPage.any, false);
    final od = Worker(id: 'od', name: 'Suresh', role: 'Operator', salary: 15500, from: td, tx: [WTx(td, 'adv', 500, 'Advance')]), mth = td.substring(0, 7);
    final was = od.month(mth).left;
    od.tx.add(WTx(td, 'od', 600, 'Extra OD'));
    expect(od.month(mth).od, 600);
    expect(od.month(mth).left, was + 600);
    final sun = Worker(id: 's', code: '9');
    expect(sun.mark('2026-12-27'), null);
    ws.list = [od];
    await show(GivePage(od, 'od', mth), 'w1_od');
    await show(WorkerPage(id: 'od'), 'w2_worker');
    await show(const WorkersPage(), 'w3_office');
    await tapT(t, 'Add staff');
    await t.pump(const Duration(seconds: 1));
    await shot(t, 'w4_add');
    expect(find.text('Address · optional'), findsOneWidget);
    await t.drag(find.text('Monthly salary (₹)').last, const Offset(0, -500));
    await t.pump(const Duration(seconds: 1));
    await shot(t, 'w5_card');
    await t.tap(find.text('Front'));
    await t.pump(const Duration(seconds: 1));
    await shot(t, 'w6_how');
    await show(PhotoAdjustPage(im.decodeImage(jpg)!), 'w7_adjust');
    await t.tap(find.byTooltip('Turn'));
    await t.pump(const Duration(milliseconds: 500));
    cloud.fake = (p, b) async => {'b': jpg};
    await show(CardPage(Worker(id: 'x', name: 'Suresh', card: 'fb')), 'w8_view');
    expect(Worker.fromJson(Worker(id: 'x', card: 'fb', addr: 'Kavali').toJson()).card, 'fb');
    ws.list = [];
    Track.i.on = null;
    Track.i.trips = [];
    cloud.fake = null;
    cloud.role = null;
    debugDisableShadows = true;
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 30));
  }, zoneSpecification: ZoneSpecification(createPeriodicTimer: (s, p, z, d, f) => p.createTimer(z, Duration.zero, () {}))));
}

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
    // leaving an untouched bill asks nothing
    await t.tap(find.byIcon(Icons.arrow_back_rounded));
    await t.pumpAndSettle();
    expect(find.text('OPEN'), findsOneWidget);
    expect(Store.i.drafts, isEmpty);

    await tapT(t, 'OPEN');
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
    expect(find.text('Temple festival'), findsOneWidget);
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
    await see(t, find.text('Add charges'));
    await t.tap(find.descendant(of: find.ancestor(of: find.text('Add charges'), matching: find.byType(Row)).first, matching: find.byType(Switch)));
    await t.pump(const Duration(milliseconds: 500));
    await tapT(t, 'Choose charge');
    await shot(t, 'a3_charges');
    await t.tap(find.text('Transport charges'));
    await t.pump(const Duration(milliseconds: 600));
    await t.pump(const Duration(milliseconds: 600));
    await type(t, 'Price (₹)', '150');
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
    await tapT(t, 'Finish');
    await t.tap(find.text('Matt lamination'));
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
    total += 1800 + 150 + 450 + 500;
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
    expect(Store.i.bills.first.items.where((i) => !i.offset).length, 4);
    expect(Store.i.bills.first.items.where((i) => i.offset).length, 3);
    expect(Store.i.bills.first.items.where((i) => i.d == 'Visiting Cards').first.lot, true);
    expect(Store.i.drafts, isEmpty);
    // an old bill opened and left: nothing asked
    await t.pump(const Duration(seconds: 4));
    await tapT(t, 'OPEN');
    await type(t, 'Customer name (M/s)', 'X');
    await t.tap(find.byIcon(Icons.arrow_back_rounded));
    await t.pumpAndSettle();
    await tapT(t, "Don't save");
    await t.pumpAndSettle();
    expect(Store.i.bills.length, 1);
    expect(Store.i.drafts, isEmpty);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });
}

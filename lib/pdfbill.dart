import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart' as fp;
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'data.dart';

class _F {
  static pw.Font? r, m, s, b, x, k;
  static pw.MemoryImage? printer, sig0;
  static Future<void> load() async {
    if (r != null) return;
    Future<pw.Font> f(String n) async => pw.Font.ttf(await rootBundle.load('assets/fonts/$n.ttf'));
    r = await f('Inter-Regular');
    m = await f('Inter-Medium');
    s = await f('Inter-SemiBold');
    b = await f('Inter-Bold');
    x = await f('Inter-ExtraBold');
    k = await f('Inter-Black');
    printer = pw.MemoryImage((await rootBundle.load('assets/img/printer.jpg')).buffer.asUint8List());
    sig0 = pw.MemoryImage((await rootBundle.load('assets/img/signature.png')).buffer.asUint8List());
  }
}

final _nv = PdfColor.fromHex('#0B2A6B');
final _v = PdfColor.fromHex('#1D4ED8');
final _ink = PdfColor.fromHex('#111827');
final _brand = PdfColor.fromHex('#D7141A');
final _g5 = PdfColor.fromHex('#374151'); // signature lines
final _vl = PdfColor.fromHex('#8FA0C0'); // lines inside the table
final _soft = PdfColor.fromHex('#F8FAFC');
final _deep = PdfColor.fromHex('#0B5226');

/// Amount with Indian commas (₹1,25,000.00). Only the bill uses them, the app screens do not.
String _rs(double v) {
  final p = inr(v.abs()).replaceAll(RegExp(r'[₹,]'), '').split('.');
  final n = p[0];
  final tail = n.length <= 3 ? n : n.substring(n.length - 3);
  final head = n.length <= 3 ? '' : n.substring(0, n.length - 3).replaceAllMapped(RegExp(r'(\d)(?=(\d\d)+$)'), (m) => '${m[1]},');
  return '₹${v < 0 ? '-' : ''}${head.isEmpty ? '' : '$head,'}$tail.${p[1]}';
}

pw.TextStyle _t(double size, {pw.Font? f, PdfColor? c, double ls = 0}) =>
    pw.TextStyle(font: f ?? _F.r, fontSize: size, color: c ?? _ink, letterSpacing: ls);

/// Telugu cannot be written with the PDF's own letters: the phone draws it and it goes in as a picture.
Future<(Uint8List, double, double)?> _teluguLine(String s, double tw, {bool big = false}) async {
  if (!s.runes.any((r) => r > 0x2AF && r != 0x20B9 && r != 0x2013 && r != 0x2014 && r != 0x2018 && r != 0x2019)) return null;
  const k = 5.0;
  final tp = fp.TextPainter(
      textDirection: ui.TextDirection.ltr,
      text: fp.TextSpan(
          text: s,
          style: fp.TextStyle(
              fontFamily: 'Inter', fontSize: (big ? 11.5 : 9) * k, height: big ? 1.3 : 1.2, fontWeight: big ? ui.FontWeight.w600 : ui.FontWeight.w400, color: const ui.Color(0xFF111827))))
    ..layout(maxWidth: tw * k);
  final rec = ui.PictureRecorder();
  tp.paint(ui.Canvas(rec), ui.Offset.zero);
  final im = await rec.endRecording().toImage(tp.width.ceil(), tp.height.ceil());
  final d = await im.toByteData(format: ui.ImageByteFormat.png);
  return d == null ? null : (d.buffer.asUint8List(), tp.width / k, tp.height / k);
}

/// The bank details as typed in Profile, each with its name: account, IFSC, bank, branch.
List<(String, String)> _payLines(String text) {
  final out = <(String, String)>[];
  for (final raw in text.split('\n')) {
    var l = raw.trim();
    if (l.endsWith('.')) l = l.substring(0, l.length - 1).trim();
    if (l.isEmpty || RegExp(r'^payment (instructions?|details)\s*:?$', caseSensitive: false).hasMatch(l)) continue;
    final named = RegExp(r'^(.*[A-Za-z][^:]{0,24}?)\s*[:=-]\s+(.+)$').firstMatch(l);
    final ifsc = RegExp(r'\b[A-Za-z]{4}0[A-Za-z0-9]{6}\b').firstMatch(l);
    final no = RegExp(r'\d[\d ]{7,}\d').firstMatch(l);
    if (ifsc != null) {
      out.add(('IFSC code', ifsc.group(0)!.toUpperCase()));
    } else if (l.contains('@')) {
      out.add(('UPI', l.replaceFirst(RegExp(r'^upi( id)?\s*[:=-]?\s*', caseSensitive: false), '')));
    } else if (no != null && RegExp(r'a/?c|acc', caseSensitive: false).hasMatch(l)) {
      out.add(('A/c No.', no.group(0)!));
    } else if (no != null) {
      out.add((RegExp('[A-Za-z]').hasMatch(l) ? '' : 'A/c No.', l));
    } else if (named != null) {
      out.add((named.group(1)!, named.group(2)!));
    } else if (RegExp(r'\bbranch$', caseSensitive: false).hasMatch(l)) {
      out.add(('Branch', l.replaceFirst(RegExp(r'\s*branch$', caseSensitive: false), '')));
    } else if (RegExp(r'\bbank\b', caseSensitive: false).hasMatch(l)) {
      out.add(('Bank', l));
    } else {
      out.add((out.isEmpty ? 'Account name' : '', l));
    }
  }
  return out;
}

Future<Uint8List> buildBillPdf(Bill b, Shop shop) async {
  await _F.load();
  final telugu = {for (final i in b.items) i: await _teluguLine(i.m.trim(), b.showFt ? 119 : 165, big: true)};
  final dFor = b.designFor, dSz = Item(sz: b.designSize);
  final chTel = {for (final c in b.charges) c: await _teluguLine(c.m.trim(), b.showFt ? 119 : 165)};
  final dTel = await _teluguLine(dFor, b.showFt ? 119 : 165);
  final telS = {for (final i in b.items) i: await _teluguLine(i.m.trim(), b.showFt ? 119 : 165)};
  for (final i in b.items) {
    for (final c in i.ch) {
      chTel[c] = await _teluguLine(c.m.trim(), b.showFt ? 119 : 165);
    }
  }
  final t = b.t;
  final doc = pw.Document(title: 'Maniraj Bill ${b.billNo}', author: 'Maniraj Flex Printing');
  final sigImg = shop.sig != null ? pw.MemoryImage(shop.sig!) : _F.sig0!;
  // column widths (points) for S.No, Size, Qty, Rate, Amount; particulars flexes
  final wS = b.showFt ? 122.0 : 76.0; // room for "12 × 8 = 96 ft" on one line
  const wNo = 50.0, wQ = 66.0, wR = 78.0, wA = 90.0;
  final occ = PdfColor.fromHex('#B4122B');
  String size(Item i) => i.w > 0 ? '${trimNum(i.w)} × ${trimNum(i.h)} ft' : '—';

  // table text is never thinner than medium
  pw.Widget cell(String s, {bool right = false, bool center = false, pw.Font? f, String? sub, PdfColor? c, bool oneLine = false}) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 9, vertical: 6.5),
        child: pw.Column(
            crossAxisAlignment: right
                ? pw.CrossAxisAlignment.end
                : center
                    ? pw.CrossAxisAlignment.center
                    : pw.CrossAxisAlignment.start,
            children: [
              if ((oneLine || s.startsWith('₹')) && s.isNotEmpty) // long amounts shrink instead of wrapping
                pw.FittedBox(fit: pw.BoxFit.scaleDown, child: pw.Text(s, style: _t(11.5, f: f ?? _F.m, c: c)))
              else
                pw.Text(s, style: _t(11.5, f: f ?? _F.m, c: c)),
              if (sub != null) pw.Text(sub, style: _t(10, f: _F.m)),
            ]),
      );

  // PARTICULARS: what it is for on top, the work close under it in small plain letters
  String work(Item i) => i.d.trim().isEmpty
      ? (i.offset ? 'Offset printing' : 'Flex printing')
      : (i.offset ? '${i.d.trim()} (Offset printing)' : i.d.trim());
  pw.Widget pic((Uint8List, double, double) x) => pw.Image(pw.MemoryImage(x.$1), width: x.$2, height: x.$3);
  pw.Widget two(String a, (Uint8List, double, double)? aPic, String b2, [(Uint8List, double, double)? bPic]) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 9, vertical: 6.5),
        child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          if (aPic != null) pic(aPic) else pw.Text(a.isEmpty ? b2 : a, style: _t(11.5, f: _F.s)),
          if (a.isNotEmpty && b2.isNotEmpty) bPic != null ? pic(bPic) : pw.Text(b2, style: _t(9)),
        ]),
      );

  pw.Widget head(String s, {bool right = false, bool center = false}) => pw.Container(
        color: _nv,
        padding: const pw.EdgeInsets.symmetric(horizontal: 9, vertical: 8),
        alignment: right
            ? pw.Alignment.centerRight
            : center
                ? pw.Alignment.center
                : pw.Alignment.centerLeft,
        // shrinks rather than breaking onto a second line
        child: pw.FittedBox(
            fit: pw.BoxFit.scaleDown, child: pw.Text(s, style: _t(9.2, f: _F.b, c: PdfColors.white, ls: .5))),
      );

  final rows = <pw.TableRow>[
    pw.TableRow(children: [
      head('S.NO.', center: true),
      head('PARTICULARS'),
      head('SIZE (FT)', center: true),
      head('QTY.', right: true),
      head('RATE', right: true),
      head('AMOUNT', right: true),
    ])
  ];
  var n = 0;
  // Flexes first, then their total, then offset work and charges.
  final flex = b.items.where((i) => !i.offset && b.useItem(i) && (i.area > 0 || i.amount > 0)).toList();
  void flexTotal() {
    if (flex.isEmpty || !b.showFt) return; // without feet: one plain box under the table
    pw.Widget c(String v, {bool right = false, bool center = false}) =>
        cell(v, right: right, center: center, f: _F.b, c: _nv, oneLine: true);
    final old = flex.any((i) => i.perSqft); // old bills have no quantity
    rows.add(pw.TableRow(decoration: pw.BoxDecoration(color: PdfColor.fromHex('#EAF0FF')), children: [
      c(''),
      cell(flex.any((i) => i.design + i.charges > 0) ? 'Flex printing total' : 'Total', f: _F.b, c: _nv),
      c('${trimNum(b.flexFt)} ft', center: true),
      c(old ? '' : trimNum(flex.fold(0.0, (a, i) => a + i.pieces)), right: true),
      c(_rs(flex.fold(0.0, (a, i) => a + numOf(i.r))), right: true),
      c(_rs(flex.fold(0.0, (a, i) => a + i.amount)), right: true),
    ]));
  }

  void charge(Charge c, String under, (Uint8List, double, double)? pic, String sz) {
    if (c.amount <= 0) return;
    n++;
    rows.add(pw.TableRow(children: [
      cell('$n', center: true),
      two(c.label, null, under, pic),
      cell(c.hasSize ? size(Item(sz: c.sz.trim().isEmpty ? sz : c.sz)) : '—', center: true, oneLine: true),
      cell(c.qtyText.replaceFirst(RegExp(r' nos$'), ''), right: true),
      cell(_rs(numOf(c.r)), right: true),
      cell(_rs(c.amount), right: true, f: _F.s),
    ]));
  }

  var flexDone = false;
  for (final it in [...b.items.where((i) => !i.offset), ...b.items.where((i) => i.offset)]) {
    if (it.offset && !flexDone) {
      flexDone = true;
      flexTotal();
    }
    if (!b.useItem(it)) continue;
    final blank = it.sz.trim().isEmpty && it.d.trim().isEmpty && numOf(it.r) == 0 && (it.offset ? numOf(it.q) == 0 : true);
    if (blank && it.total == 0) continue;
    if (!blank) n++;
    if (!blank) rows.add(pw.TableRow(children: [
      cell('$n', center: true),
      two(it.m.trim(), telugu[it], work(it)),
      cell(
          it.offset
              ? '—'
              : (b.showFt && it.w * it.h > 0
                  ? '${trimNum(it.w)} × ${trimNum(it.h)} = ${trimNum(it.w * it.h)} ft'
                  : size(it)),
          center: true,
          oneLine: true),
      cell(it.offset ? trimNum(numOf(it.q)) : (it.perSqft ? '${trimNum(it.area)} sq.ft' : trimNum(it.pieces)), right: true),
      cell(_rs(numOf(it.r)), right: true),
      cell(_rs(it.amount), right: true, f: _F.s),
    ]));
    if (it.design > 0) {
      n++;
      rows.add(pw.TableRow(children: [
        cell('$n', center: true),
        two('Design charges', null, it.m.trim().isEmpty ? (blank ? '' : work(it)) : it.m.trim(), telS[it]),
        cell(it.offset ? '—' : size(Item(sz: it.designSize)), center: true, oneLine: true),
        cell('1', right: true),
        cell(_rs(it.design), right: true),
        cell(_rs(it.design), right: true, f: _F.s),
      ]));
    }
    for (final c in it.con ? it.ch : const <Charge>[]) {
      final own = c.m.trim().isNotEmpty;
      charge(c, own ? c.m.trim() : (it.m.trim().isEmpty ? (blank ? '' : work(it)) : it.m.trim()), own ? chTel[c] : telS[it],
          it.offset ? '' : it.sz);
    }
  }
  if (!flexDone) flexTotal();
  if (numOf(b.design) > 0) {
    n++;
    rows.add(pw.TableRow(children: [
      cell('$n', center: true),
      two('Design charges', null, dFor, dTel),
      cell(size(dSz), center: true, oneLine: true),
      cell(trimNum(b.designs), right: true),
      cell(_rs(numOf(b.design)), right: true),
      cell(_rs(numOf(b.design) * b.designs), right: true, f: _F.s),
    ]));
  }
  if (t.iron > 0) {
    n++;
    rows.add(pw.TableRow(children: [
      cell('$n', center: true),
      cell('${b.frame == 'Wooden frame' ? 'Wooden' : 'Iron'} frame making charges', f: _F.s),
      cell('—', center: true),
      cell('—', right: true),
      cell('—', right: true),
      cell(_rs(t.iron), right: true, f: _F.s),
    ]));
  }
  if (t.other > 0) {
    n++;
    rows.add(pw.TableRow(children: [
      cell('$n', center: true),
      cell('Fitting / other charges', f: _F.s),
      cell('—', center: true),
      cell('—', right: true),
      cell('—', right: true),
      cell(_rs(t.other), right: true, f: _F.s),
    ]));
  }
  for (final c in b.charges) {
    charge(c, c.m.trim(), chTel[c], '');
  }

  pw.Widget vline() => pw.Container(width: .8, color: _vl);

  pw.Widget totRow(String l, String v,
          {PdfColor? bg, PdfColor? fc, pw.Font? f, double size = 13, bool last = false}) =>
      pw.Container(
        color: bg,
        padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 7.5),
        decoration: bg == null && !last
            ? pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: _vl, width: .6)))
            : null,
        child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
          pw.Text(l, style: _t(size, f: f ?? _F.s, c: fc ?? _ink)),
          pw.Text(v, style: _t(size, f: f ?? _F.b, c: fc ?? _ink)),
        ]),
      );

  // customer cards: taller when the occasion line is there
  final cardH = 72.0 + (b.occasion.trim().isEmpty ? 0 : (b.cPhone.isEmpty && b.cGstin.isEmpty ? 3 : 20));

  final terms = b.estimate
      ? const [
          'This is only an estimate, not a bill.',
          'Final amount may change with size, material and design.',
          '50% advance to start the work.',
          'Balance on delivery. No credit.',
        ]
      : const [
          '50% advance, balance on delivery. No credit.',
          'Errors after proof approval are the customer\'s responsibility.',
          'No cancellation or refund once printing starts.',
          'Collect within 7 days. Subject to Kavali jurisdiction.',
        ];
  pw.Widget list(List<String> l) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        for (var i = 0; i < l.length; i++)
          pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 2.6),
            child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              pw.Container(
                  width: 2.4,
                  height: 2.4,
                  margin: const pw.EdgeInsets.only(top: 3.6, right: 6),
                  decoration: pw.BoxDecoration(color: _nv, shape: pw.BoxShape.circle)),
              pw.Expanded(child: pw.Text(l[i], style: _t(8, f: _F.m).copyWith(lineSpacing: 1.5))),
            ]),
          ),
      ]);
  final pay = _payLines(shop.pay);
  final addr = shop.addr.replaceFirst(', Trunk', ',\nTrunk');

  doc.addPage(pw.Page(
    pageFormat: PdfPageFormat.a4,
    margin: pw.EdgeInsets.zero,
    build: (ctx) => pw.Column(children: [
      // A4 always: a long bill is made smaller to fit the page instead of being cut at the bottom
      pw.Expanded(
        child: pw.FittedBox(
        fit: pw.BoxFit.scaleDown,
        alignment: pw.Alignment.topCenter,
        child: pw.Container(
          width: PdfPageFormat.a4.width,
          padding: const pw.EdgeInsets.fromLTRB(25, 0, 25, 0),
          child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
            // header
            pw.Container(
              padding: const pw.EdgeInsets.only(top: 24, bottom: 12),
              decoration: pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: _nv, width: 1.6))),
              child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.center, children: [
                pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                  pw.Text('WE TRUST IN JESUS', style: _t(7.6, f: _F.b, c: _ink, ls: 1.2)),
                  pw.SizedBox(height: 3),
                  pw.SizedBox(
                    width: 172,
                    child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
                      pw.FittedBox(
                          fit: pw.BoxFit.fitWidth,
                          child: pw.Text('MANIRAJ', style: _t(34, f: _F.k, c: _brand, ls: -.4))),
                      pw.SizedBox(height: 2),
                      pw.Container(
                        padding: const pw.EdgeInsets.symmetric(vertical: 3),
                        decoration: pw.BoxDecoration(color: _nv, borderRadius: pw.BorderRadius.circular(2)),
                        alignment: pw.Alignment.center,
                        child: pw.Text('FLEX PRINTING', style: _t(11, f: _F.b, c: PdfColors.white, ls: 4.2)),
                      ),
                    ]),
                  ),
                  pw.SizedBox(height: 4),
                  pw.RichText(
                      text: pw.TextSpan(text: 'Prop.: ', style: _t(11, f: _F.m), children: [
                    pw.TextSpan(text: shop.owner, style: _t(12, f: _F.s, c: _ink)),
                  ])),
                ]),
                pw.Expanded(child: pw.Center(child: pw.Image(_F.printer!, width: 112))),
                pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
                  if (shop.gstin.isNotEmpty && b.gstOn && !b.estimate)
                    pw.Padding(
                        padding: const pw.EdgeInsets.only(bottom: 2),
                        child: pw.RichText(
                            text: pw.TextSpan(text: 'GSTIN: ', style: _t(11, f: _F.s, c: _ink), children: [
                          pw.TextSpan(text: shop.gstin, style: _t(12.5, f: _F.s, c: _ink, ls: .3)),
                        ]))),
                  pw.Text(addr, textAlign: pw.TextAlign.right, style: _t(10.2, f: _F.m).copyWith(lineSpacing: 2.5)),
                  pw.SizedBox(height: 2),
                  pw.RichText(
                      text: pw.TextSpan(text: 'Cell: ', style: _t(11, f: _F.s), children: [
                    pw.TextSpan(text: shop.phone, style: _t(12.5, f: _F.x, c: _ink)),
                  ])),
                  pw.SizedBox(height: 2),
                  pw.Text(shop.mail, style: _t(10.2, f: _F.m)),
                ]),
              ]),
            ),
            // title row
            pw.Padding(
              padding: const pw.EdgeInsets.only(top: 12, bottom: 9),
              child: pw.Row(children: [
                pw.Container(width: 3, height: 15, color: _v),
                pw.SizedBox(width: 8),
                pw.Text(b.estimate ? 'ESTIMATE BILL' : (b.gstOn ? 'TAX INVOICE' : 'BILL'), style: _t(13, f: _F.x, c: _nv, ls: 3)),
                if (!b.estimate) pw.SizedBox(width: 10),
                if (!b.estimate) pw.Container(
                  padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: pw.BoxDecoration(
                      border: pw.Border.all(color: _brand, width: .9), borderRadius: pw.BorderRadius.circular(3)),
                  child: pw.Text('ORIGINAL COPY', style: _t(7.5, f: _F.b, c: _brand, ls: 1.2)),
                ),
                pw.Spacer(),
                if (!b.estimate) ...[
                  pw.Text('Bill No. ', style: _t(11, f: _F.b, c: _brand)),
                  pw.Text(b.billNo, style: _t(14, f: _F.x, c: _brand)),
                  pw.SizedBox(width: 16),
                ],
                pw.Text('Date ', style: _t(11, f: _F.s)),
                pw.Text(fmtD(b.billDate), style: _t(12, f: _F.s)),
              ]),
            ),
            // customer cards
            pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              pw.Expanded(
                flex: 3,
                child: pw.Container(
                  height: cardH,
                  padding: const pw.EdgeInsets.fromLTRB(12, 9, 12, 9),
                  decoration: pw.BoxDecoration(
                    color: _soft,
                    borderRadius: pw.BorderRadius.circular(7),
                    border: pw.Border(
                        left: pw.BorderSide(color: _v, width: 2.2),
                        top: pw.BorderSide(color: _vl, width: .8),
                        right: pw.BorderSide(color: _vl, width: .8),
                        bottom: pw.BorderSide(color: _vl, width: .8)),
                  ),
                  child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                    pw.Text(b.estimate ? 'ESTIMATE FOR' : 'BILLED TO', style: _t(8.2, f: _F.b, c: _ink, ls: .8)),
                    pw.SizedBox(height: 2),
                    pw.Text(b.cName.isEmpty ? '—' : b.cName, style: _t(16, f: _F.b, c: _nv), maxLines: 1),
                    if (b.occasion.trim().isNotEmpty) ...[
                      pw.SizedBox(height: 3),
                      pw.FittedBox(
                        fit: pw.BoxFit.scaleDown,
                        alignment: pw.Alignment.centerLeft,
                        child: pw.RichText(
                            text: pw.TextSpan(text: 'Occasion : ', style: _t(12, f: _F.s), children: [
                          pw.TextSpan(text: b.occasion.trim().toUpperCase(), style: _t(13.5, f: _F.b, c: occ)),
                        ])),
                      ),
                    ],
                    pw.SizedBox(height: 3),
                    pw.Row(children: [
                      if (b.cPhone.isNotEmpty) ...[
                        pw.Text('Mobile: ', style: _t(11, f: _F.s)),
                        pw.Text(b.cPhone, style: _t(13.5, f: _F.x, c: _ink)),
                      ],
                      if (b.cGstin.isNotEmpty && b.gstOn && !b.estimate) ...[
                        pw.SizedBox(width: 12),
                        pw.Text('GSTIN: ', style: _t(11, f: _F.s, c: _ink)),
                        pw.Text(b.cGstin, style: _t(12, f: _F.s, c: _ink)),
                      ],
                    ]),
                  ]),
                ),
              ),
              if (!b.estimate) pw.SizedBox(width: 9),
              if (!b.estimate) pw.Expanded(
                flex: 2,
                child: pw.Container(
                  height: cardH,
                  padding: const pw.EdgeInsets.fromLTRB(12, 9, 12, 9),
                  decoration: pw.BoxDecoration(
                      borderRadius: pw.BorderRadius.circular(7), border: pw.Border.all(color: _vl, width: .8)),
                  child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                    pw.Expanded(
                        child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                      pw.Text('DELIVERY DATE', style: _t(8.2, f: _F.b, c: _ink, ls: .8)),
                      pw.SizedBox(height: 3),
                      pw.Text(fmtD(b.dDate), style: _t(12, f: _F.s)),
                    ])),
                    pw.Expanded(
                        child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                      pw.Text('WORK STATUS', style: _t(8.2, f: _F.b, c: _ink, ls: .8)),
                      pw.SizedBox(height: 3),
                      pw.Container(
                        padding: const pw.EdgeInsets.symmetric(horizontal: 7, vertical: 1.5),
                        decoration: pw.BoxDecoration(
                            color: b.done ? PdfColor.fromHex('#DCFCE7') : PdfColor.fromHex('#FEF3C7'),
                            borderRadius: pw.BorderRadius.circular(5)),
                        child: pw.Text(b.done ? 'Completed' : 'Pending',
                            style: _t(10, f: _F.b, c: b.done ? PdfColor.fromHex('#166534') : PdfColor.fromHex('#92400E'))),
                      ),
                    ])),
                  ]),
                ),
              ),
            ]),
            // table only as tall as its rows
            pw.Container(
                margin: const pw.EdgeInsets.only(top: 12, bottom: 12),
                decoration: pw.BoxDecoration(
                    border: pw.Border.all(color: _nv, width: 1), borderRadius: pw.BorderRadius.circular(6)),
                child: pw.ClipRRect(
                  horizontalRadius: 5,
                  verticalRadius: 5,
                  child: pw.Column(children: [
                    pw.Table(
                      columnWidths: {
                        0: const pw.FixedColumnWidth(wNo),
                        1: const pw.FlexColumnWidth(),
                        2: pw.FixedColumnWidth(wS),
                        3: const pw.FixedColumnWidth(wQ),
                        4: const pw.FixedColumnWidth(wR),
                        5: const pw.FixedColumnWidth(wA),
                      },
                      border: pw.TableBorder(
                        verticalInside: pw.BorderSide(color: _vl, width: 1),
                        horizontalInside: pw.BorderSide(color: _vl, width: .7),
                      ),
                      children: rows,
                    ),
                    if (!b.showFt && rows.length > 1)
                      pw.Container(
                        padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                        decoration: pw.BoxDecoration(
                            color: PdfColor.fromHex('#EAF0FF'),
                            border: pw.Border(top: pw.BorderSide(color: _nv, width: 1))),
                        child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
                          pw.Text(t.gst > 0 ? 'Total Amount (before GST)' : 'Total Amount', style: _t(13, f: _F.b, c: _nv)),
                          pw.Text(_rs(t.sub), style: _t(14, f: _F.x, c: _nv)),
                        ]),
                      ),
                  ]),
                ),
            ),
            // bottom
            pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              pw.Expanded(
                child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                  () {
                    final showBal = !b.estimate && t.bal > 0;
                    final amt = showBal ? t.bal : t.grand;
                    return pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                      pw.SizedBox(height: 6),
                      pw.Text(showBal ? 'Balance amount' : 'Total amount', style: _t(11.5, f: _F.s, c: _ink)),
                      pw.SizedBox(height: 2),
                      pw.Text(_rs(amt), style: _t(25, f: _F.x, c: _nv)),
                      pw.SizedBox(height: 4),
                      pw.Text('${words(amt)} Rupees Only', style: _t(9.5, f: _F.m).copyWith(lineSpacing: 2)),
                      pw.SizedBox(height: 9),
                    ]);
                  }(),
                  // bank details: a thin line, then name and value side by side
                  if (pay.isNotEmpty) ...[
                    pw.Container(height: .8, color: _vl),
                    pw.SizedBox(height: 7),
                    pw.Text('PAYMENT INSTRUCTIONS', style: _t(8, f: _F.b, c: _nv, ls: .9)),
                    pw.SizedBox(height: 4),
                    for (final (l, v) in pay)
                      pw.Padding(
                        padding: const pw.EdgeInsets.only(bottom: 2.4),
                        child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                          if (l.isNotEmpty) pw.SizedBox(width: 72, child: pw.Text(l, style: _t(9.4, f: _F.m, c: _g5))),
                          if (l.isNotEmpty) pw.SizedBox(width: 10, child: pw.Text(':', style: _t(9.4, f: _F.m, c: _g5))),
                          pw.Expanded(child: pw.Text(v, style: _t(9.8, f: _F.b))),
                        ]),
                      ),
                  ],
                ]),
              ),
              pw.SizedBox(width: 16),
              pw.SizedBox(
                width: 252,
                child: pw.Column(children: [
                  pw.Container(
                    decoration: pw.BoxDecoration(
                        border: pw.Border.all(color: _vl, width: .8), borderRadius: pw.BorderRadius.circular(9)),
                    child: pw.ClipRRect(
                      horizontalRadius: 8,
                      verticalRadius: 8,
                      child: pw.Column(children: [
                        totRow('Sub total', _rs(t.sub)),
                        if (b.gstOn) totRow('SGST ${trimNum(t.rate)}%', _rs(t.gst / 2)),
                        if (b.gstOn) totRow('CGST ${trimNum(t.rate)}%', _rs(t.gst / 2)),
                        if (b.estimate)
                          totRow('Total', _rs(t.grand), bg: _nv, fc: PdfColors.white, f: _F.b, size: 14.5, last: true)
                        else ...[
                          totRow('Total amount', _rs(t.grand),
                              bg: _nv, fc: PdfColors.white, f: _F.b, size: 14.5),
                          totRow(t.rec > 0 ? 'Paid' : 'Advance paid', '− ${_rs(t.paid)}',
                              fc: _deep, f: _F.b, size: 14.5, last: true),
                          pw.Container(
                            margin: const pw.EdgeInsets.symmetric(horizontal: 12),
                            height: 1,
                            color: _nv,
                          ),
                          totRow('Balance due', _rs(t.bal), fc: _nv, f: _F.x, size: 14.5, last: true),
                        ],
                      ]),
                    ),
                  ),
                ]),
              ),
            ]),
            // an estimate has only the owner's signature, and only when it is switched on
            if (!b.estimate || b.sigOn) ...[
              pw.SizedBox(height: 16),
              pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
                // customer
                if (!b.estimate) pw.SizedBox(
                  width: 210,
                  child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.center, children: [
                    pw.SizedBox(height: 50),
                    pw.Container(
                      width: 180,
                      padding: const pw.EdgeInsets.only(top: 4),
                      decoration: pw.BoxDecoration(border: pw.Border(top: pw.BorderSide(color: _g5, width: .9))),
                      alignment: pw.Alignment.center,
                      child: pw.Text('Customer signature', style: _t(10, f: _F.s)),
                    ),
                  ]),
                ),
                pw.Spacer(),
                // owner (right)
                pw.SizedBox(
                  width: 210,
                  child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.center, children: [
                    pw.RichText(
                        text: pw.TextSpan(text: 'For ', style: _t(10, f: _F.m), children: [
                      pw.TextSpan(text: 'MANIRAJ FLEX PRINTING', style: _t(10, f: _F.b, c: _nv)),
                    ])),
                    pw.SizedBox(height: 4),
                    pw.SizedBox(
                      height: 44,
                      child: b.sigOn ? pw.Image(sigImg, height: 44, fit: pw.BoxFit.contain) : pw.SizedBox(),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Container(
                      width: 180,
                      padding: const pw.EdgeInsets.only(top: 4),
                      decoration: pw.BoxDecoration(border: pw.Border(top: pw.BorderSide(color: _g5, width: .9))),
                      alignment: pw.Alignment.center,
                      child: pw.Text('Authorised signature', style: _t(10, f: _F.s)),
                    ),
                  ]),
                ),
              ]),
            ],
            pw.SizedBox(height: 10),
          ]),
        ),
        ),
      ),
      // the last thing on the page: a thin line and the terms in small letters
      pw.Padding(
        padding: const pw.EdgeInsets.fromLTRB(25, 0, 25, 18),
        child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
          pw.Container(height: .8, color: _vl),
          pw.SizedBox(height: 7),
          pw.Text(b.estimate ? 'ESTIMATE NOTE' : 'TERMS & CONDITIONS', style: _t(8, f: _F.b, c: _nv, ls: .9)),
          pw.SizedBox(height: 4),
          pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.Expanded(child: list(terms.take((terms.length + 1) ~/ 2).toList())),
            pw.SizedBox(width: 18),
            pw.Expanded(child: list(terms.skip((terms.length + 1) ~/ 2).toList())),
          ]),
        ]),
      ),
    ]),
  ));
  return doc.save();
}


String billFileName(Bill b) {
  final n = 'Maniraj ${b.estimate ? 'Estimate' : 'Bill ${b.billNo}'} ${b.cName}'.replaceAll(RegExp(r'[^A-Za-z0-9 ._-]'), '').trim();
  return '${n.replaceAll(RegExp(r'\s+'), ' ')}.pdf';
}

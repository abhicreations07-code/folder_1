import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart' as fp;
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'data.dart';

part 'cfile.dart';

/// The estimate for the municipality on A4, line by line as their own form.
/// The letters are Inter, as everywhere in the app, in clear black.

double estAmt(Map i) => (numOf(i['a'] ?? '1') <= 0 ? 1 : numOf(i['a'] ?? '1')) * numOf(i['q'] ?? '1') * numOf(i['r'] ?? '');
List<Map> estItems(Map e) => [for (final x in (e['items'] as List? ?? const [])) if (x is Map) x];
double estSub(Map e) => estItems(e).fold(0.0, (s, i) => s + estAmt(i));
double estGst(Map e) => (estSub(e) * numOf(e['gst'] ?? '5')).roundToDouble() / 100;
double estTotal(Map e) => estSub(e) + estGst(e);

/// 1500, or 1500.50 when there are paise.
String plain(double v) => v == v.roundToDouble() ? v.round().toString() : v.toStringAsFixed(2);
String pct(String s) => plain(numOf(s));

/// 6 becomes 6ft; what was typed with its own word stays.
String feet(String s) {
  final t = s.trim();
  return t.isEmpty ? '-' : RegExp(r'^\d+(\.\d+)?$').hasMatch(t) ? '${t}ft' : t;
}

/// ₹54,000 with Indian commas; paise only when there are any.
String _rs(double v) {
  final p = plain(v).split('.');
  return inrC(double.parse(p[0])) + (p.length > 1 ? '.${p[1]}' : '');
}

pw.Font? _r, _b, _x;

const _w = 471.0; // the width of the whole table: the same margin at both sides of the A4 page
const _cols = [34.0, 178.0, 20.0, 18.0, 24.0, 35.0, 35.0, 53.0, 74.0];

// black on white, no colours: only a light grey behind two rows
final _dark = PdfColor.fromHex('#000000'), _ink = PdfColor.fromHex('#000000'), _hair = PdfColor.fromHex('#000000');

Future<void> _fonts() async {
  _r ??= pw.Font.ttf(await rootBundle.load('assets/fonts/Inter-Medium.ttf'));
  _b ??= pw.Font.ttf(await rootBundle.load('assets/fonts/Inter-Bold.ttf'));
  _x ??= pw.Font.ttf(await rootBundle.load('assets/fonts/Inter-ExtraBold.ttf')); // the heading: the strongest letters
}

/// Telugu goes in as a picture that the phone draws; everything else as letters.
Future<pw.Widget> _txt(String s, double width, {double size = 9.7, bool bold = false, bool mid = false, PdfColor? c, double ls = 0, pw.Font? f}) async {
  final own = s.runes.any((r) => r > 0x24F && !(r >= 0x2010 && r <= 0x203A) && r != 0x20B9);
  if (!own) {
    return pw.Text(s,
        textAlign: mid ? pw.TextAlign.center : pw.TextAlign.left,
        style: pw.TextStyle(font: f ?? (bold ? _b : _r), fontSize: size, lineSpacing: 3, color: c ?? _ink, letterSpacing: ls));
  }
  const k = 5.0;
  final tp = fp.TextPainter(
      textDirection: ui.TextDirection.ltr,
      textAlign: mid ? ui.TextAlign.center : ui.TextAlign.left,
      text: fp.TextSpan(
          text: s,
          style: fp.TextStyle(
              fontFamily: 'Inter', fontSize: size * k, height: 1.4, fontWeight: bold ? ui.FontWeight.w700 : ui.FontWeight.w400, color: ui.Color((c ?? _ink).toInt()))))
    ..layout(maxWidth: width * k, minWidth: mid ? width * k : 0);
  final rec = ui.PictureRecorder();
  tp.paint(ui.Canvas(rec), ui.Offset.zero);
  final im = await rec.endRecording().toImage(tp.width.ceil(), tp.height.ceil());
  final d = await im.toByteData(format: ui.ImageByteFormat.png);
  return pw.Image(pw.MemoryImage(d!.buffer.asUint8List()), width: tp.width / k, height: tp.height / k);
}

/// [style] 1: the municipality's own form. 2: the shop's own look, with the same words and amounts.
Future<Uint8List> buildEstimatePdf(Map e, {int style = 1}) async {
  await _fonts();
  if (style == 2) return _second(e);
  String v(String k, String other) => '${e[k] ?? ''}'.trim().isEmpty ? other : '${e[k]}'.trim();

  // fine light lines inside, the strong one only round the whole
  final hair = pw.BorderSide(width: .55, color: _hair), edge = pw.BorderSide(width: 1.1, color: _dark);
  pw.Widget cell(pw.Widget c, {double h = 0, double v = 3, bool left = false, bool right = false}) => pw.Container(
      constraints: pw.BoxConstraints(minHeight: h),
      padding: pw.EdgeInsets.fromLTRB(left ? 8 : 2, v, left ? 5 : right ? 9 : 2, v),
      alignment: left ? pw.Alignment.centerLeft : right ? pw.Alignment.centerRight : pw.Alignment.center,
      child: c);
  pw.Widget rows(List<double> w, List<List<pw.Widget>> r, {PdfColor? Function(int)? bg, bool first = false, bool last = false}) => pw.Table(
        columnWidths: {for (var i = 0; i < w.length; i++) i: pw.FixedColumnWidth(w[i])},
        defaultVerticalAlignment: pw.TableCellVerticalAlignment.middle,
        border: pw.TableBorder(top: first ? edge : pw.BorderSide.none, left: edge, right: edge, bottom: last ? edge : hair, horizontalInside: hair, verticalInside: hair),
        children: [for (final (i, x) in r.indexed) pw.TableRow(decoration: pw.BoxDecoration(color: bg?.call(i)), children: x)],
      );

  final town = v('town', 'KAVALI MUNICIPALITY'), nice = _words(town);
  final from = '${e['from'] ?? ''}', to = '${e['to'] ?? ''}';
  final items = estItems(e), gst = numOf(e['gst'] ?? '5');
  // the words of the work begin right beside its name, one line under the other
  const lw = 108.0;
  final name = await _txt('${e['name'] ?? ''}'.trim(), _w - lw - 26, size: 10.9, bold: true);
  // the dates stand on fine lines; an empty line is filled in by hand
  final place = await _txt('in $nice', 200, size: 10.2);
  pw.Widget on(String d) => pw.Container(
      width: 72,
      height: 15,
      margin: const pw.EdgeInsets.symmetric(horizontal: 7),
      alignment: pw.Alignment.center,
      decoration: pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(width: .45, color: _dark))),
      child: d.isEmpty ? null : pw.Text(fmtD(d), style: pw.TextStyle(font: _b, fontSize: 10.2, color: _ink)));
  pw.Widget w1(String x) => pw.Text(x, style: pw.TextStyle(font: _r, fontSize: 10.2, color: _ink));
  final span = pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [w1('from'), on(from), w1('to'), on(to), place]);
  final head = await _txt(town, _w - 20, size: 17.5, bold: true, mid: true, c: _dark, ls: .5, f: _x);
  final title = await _txt(v('title', 'DETAILED CUM ABSTRACT ESTIMATE'), _w - 20, size: 11.4, bold: true, mid: true, c: _dark, ls: .5);
  final what = [for (final i in items) await _txt('${i['d'] ?? ''}'.trim(), _cols[1] - 14)];
  final signs = <pw.Widget>[];
  for (final (k, d) in [('s1', 'Sanitary Inspector'), ('s2', 'Commissioner')]) {
    signs.add(pw.Column(children: [
      pw.Container(width: 146, height: .55, color: _hair),
      pw.SizedBox(height: 6),
      await _txt(v(k, d), 170, size: 10.2, bold: true, mid: true),
      pw.SizedBox(height: 2),
      await _txt(nice, 170, size: 9.6, mid: true),
    ]));
  }
  pw.Widget t(String s, {bool bold = false, PdfColor? c, double size = 9.7}) =>
      pw.Text(s, textAlign: pw.TextAlign.center, style: pw.TextStyle(font: bold ? _b : _r, fontSize: size, color: c ?? _ink));
  pw.Widget fit(String s, {bool bold = false, PdfColor? c, double size = 9.7}) => pw.FittedBox(fit: pw.BoxFit.scaleDown, child: t(s, bold: bold, c: c, size: size));
  pw.Widget hd(String s) => fit(s, bold: true, c: _dark, size: 9.2);

  final [sl, de, n1, nx, n2, l, w, co, am] = _cols;
  final doc = pw.Document(title: '${e['name'] ?? 'Estimate'}');
  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.fromLTRB((595.28 - _w) / 2, 66, (595.28 - _w) / 2, 56),
    // a table that goes on to the next page is closed there at the top too
    header: (c) => c.pageNumber > 1 ? pw.Container(width: _w, height: 1.1, color: _dark) : pw.SizedBox(),
    build: (_) => [
      rows([_w], [
        [cell(head, v: 9)],
        [
          pw.Padding(
            padding: const pw.EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              pw.SizedBox(width: lw, child: pw.Text('Name of the Work :', style: pw.TextStyle(font: _b, fontSize: 10.9, color: _dark))),
              pw.Expanded(child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [name, pw.SizedBox(height: 8), span])),
            ]),
          )
        ],
        [cell(title, v: 7)],
      ], first: true),
      rows([sl, de, n1 + nx + n2, l + w, co, am], [
        [
          cell(hd('Sl.No'), h: 34),
          cell(hd('Description of work'), h: 34),
          cell(hd('No'), h: 34),
          pw.Column(children: [
            pw.Container(height: 17, width: l + w, alignment: pw.Alignment.center, decoration: pw.BoxDecoration(border: pw.Border(bottom: hair)), child: hd('Sizes')),
            pw.Row(children: [
              pw.Container(width: l, height: 17, alignment: pw.Alignment.center, decoration: pw.BoxDecoration(border: pw.Border(right: hair)), child: hd('L')),
              pw.Container(width: w, height: 17, alignment: pw.Alignment.center, child: hd('W')),
            ]),
          ]),
          cell(hd('Est. Cost'), h: 34),
          cell(hd('Lakhs Amount'), h: 34),
        ]
      ]),
      rows(_cols, [
        for (final (i, x) in items.indexed)
          [
            cell(t('${i + 1}'), h: 34),
            cell(what[i], h: 34, v: 6, left: true),
            cell(fit(pct('${x['a'] ?? 1}')), h: 34),
            cell(t('x', c: _ink), h: 34),
            cell(fit(pct('${x['q'] ?? 1}')), h: 34),
            cell(fit(feet('${x['l'] ?? ''}')), h: 34),
            cell(fit(feet('${x['w'] ?? ''}')), h: 34),
            cell(fit(_rs(numOf('${x['r'] ?? ''}'))), h: 34, right: true),
            cell(fit(_rs(estAmt(x)), bold: true), h: 34, right: true),
          ],
      ]),
      pw.Inseparable(
        child: pw.Column(children: [
          rows([_w - am, am], [
            [cell(t('Sub - Total'), v: 6, right: true), cell(fit(_rs(estSub(e)), bold: true), v: 6, right: true)],
            if (gst > 0) [cell(t('Provision for GST @ ${pct('$gst')}%'), v: 6, right: true), cell(fit(_rs(estGst(e)), bold: true), v: 6, right: true)],
          ]),
          // the whole amount stands out
          pw.Container(
            width: _w,
            decoration: pw.BoxDecoration(border: pw.Border(top: edge, left: edge, right: edge, bottom: edge)),
            padding: const pw.EdgeInsets.fromLTRB(12, 8, 9, 8),
            child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.end, children: [
              t('Total Amount in Rs.', bold: true, c: _dark, size: 11),
              pw.SizedBox(width: 16),
              t(_rs(estTotal(e)), bold: true, c: _dark, size: 13),
            ]),
          ),
          if (gst > 0)
            rows([_w - am, am], [
              [cell(t('Less: TDS @ ${pct('${e['it'] ?? '1'}'.isEmpty ? '1' : '${e['it']}')}% (-)'), v: 6, right: true), cell(fit(_rs(cIt(e)), bold: true), v: 6, right: true)],
              [cell(t('Net Amount', bold: true), v: 6, right: true), cell(fit(_rs(cNet(e)), bold: true), v: 6, right: true)],
            ]),
          pw.SizedBox(height: 74), // signed and sealed by hand
          pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.SizedBox(width: _w * .26),
            pw.SizedBox(width: _w * .37, child: signs[0]),
            pw.SizedBox(width: _w * .37, child: signs[1]),
          ]),
        ]),
      ),
    ],
  ));
  return doc.save();
}

/// KAVALI MUNICIPALITY as Kavali Municipality.
String _words(String s) => s.toLowerCase().replaceAllMapped(RegExp(r'(^|\s)([a-z])'), (m) => '${m[1]}${m[2]!.toUpperCase()}');

/// The second look: the colours of the shop's own bills. All words stay black; only the head of the table is blue.
Future<Uint8List> _second(Map e) async {
  String v(String k, String other) => '${e[k] ?? ''}'.trim().isEmpty ? other : '${e[k]}'.trim();
  final town = v('town', 'KAVALI MUNICIPALITY'), nice = _words(town);
  final from = '${e['from'] ?? ''}', to = '${e['to'] ?? ''}';
  final items = estItems(e), gst = numOf(e['gst'] ?? '5');
  final hair = pw.BorderSide(width: .5, color: _dark); // black and fine
  pw.Widget t(String s, {bool bold = false, PdfColor? c, double size = 9.7}) => pw.Text(s, style: pw.TextStyle(font: bold ? _b : _r, fontSize: size, color: c ?? _ink));
  pw.Widget fit(String s, {bool bold = false, PdfColor? c, double size = 9.7}) => pw.FittedBox(fit: pw.BoxFit.scaleDown, child: t(s, bold: bold, c: c, size: size));

  const w = [37.0, 180.0, 45.0, 72.0, 57.0, 80.0];
  // one row; fine lines between the parts, as in the shop's bills
  pw.Widget line(List<pw.Widget> c, {bool top = false}) => pw.Table(
        columnWidths: {for (var i = 0; i < w.length; i++) i: pw.FixedColumnWidth(w[i])},
        defaultVerticalAlignment: pw.TableCellVerticalAlignment.middle,
        border: top
            ? pw.TableBorder(left: hair, top: hair, right: hair, bottom: hair, verticalInside: hair)
            : pw.TableBorder(left: hair, right: hair, bottom: hair, verticalInside: hair),
        children: [
          pw.TableRow(children: [
            for (var i = 0; i < w.length; i++)
              pw.Container(
                  constraints: pw.BoxConstraints(minHeight: top ? 30 : 36),
                  padding: pw.EdgeInsets.fromLTRB(i == 1 ? 10 : 3, 7, i > 3 ? 9 : 3, 7),
                  alignment: i == 1 ? pw.Alignment.centerLeft : i < 4 ? pw.Alignment.center : pw.Alignment.centerRight,
                  child: c[i]),
          ])
        ],
      );

  final head = await _txt(town, _w - 20, size: 23, c: _dark, f: _x, mid: town.length > 28, ls: .4);
  final title = await _txt(v('title', 'DETAILED CUM ABSTRACT ESTIMATE'), _w - 20, size: 12.2, bold: true, ls: .9, mid: true, c: _dark);
  final name = await _txt('${e['name'] ?? ''}'.trim(), _w - 116, size: 10.9, bold: true);
  final rows = <pw.Widget>[];
  for (final (i, x) in items.indexed) {
    final l = '${x['l'] ?? ''}'.trim(), b = '${x['w'] ?? ''}'.trim();
    rows.add(line([
        t('${i + 1}'),
        await _txt('${x['d'] ?? ''}'.trim(), w[1] - 16, size: 9.9),
        fit('${pct('${x['a'] ?? 1}')} x ${pct('${x['q'] ?? 1}')}'),
        fit(l.isEmpty && b.isEmpty ? '-' : '${feet(l)} x ${feet(b)}'),
        fit(_rs(numOf('${x['r'] ?? ''}'))),
        fit(_rs(estAmt(x)), bold: true, size: 10.4),
      ]));
  }
  final signs = <pw.Widget>[];
  for (final (k, d) in [('s1', 'Sanitary Inspector'), ('s2', 'Commissioner')]) {
    signs.add(pw.SizedBox(
        width: 176,
        child: pw.Column(children: [
          pw.Container(width: 150, height: .55, color: _dark),
          pw.SizedBox(height: 6),
          await _txt(v(k, d), 170, size: 10.2, bold: true, mid: true),
          pw.SizedBox(height: 2),
          await _txt(nice, 170, size: 9.4, mid: true),
        ])));
  }
  pw.Widget day(String l, String d) => pw.Expanded(
        child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
          t(l, bold: true, size: 9.8),
          pw.SizedBox(width: 8),
          pw.Expanded(
              child: pw.Container(
                  height: 17,
                  alignment: pw.Alignment.center,
                  decoration: pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(width: .45, color: _dark))),
                  child: d.isEmpty ? null : t(fmtD(d), bold: true, size: 10.2))),
          pw.SizedBox(width: 18),
        ]),
      );
  pw.Widget sum(String l, String a) => pw.Padding(
      padding: const pw.EdgeInsets.fromLTRB(6, 6, 9, 6),
      child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.end, children: [t(l, size: 10.2), pw.Container(width: 92, alignment: pw.Alignment.centerRight, child: t(a, bold: true, size: 10.6))]));
  final total = estTotal(e);

  final doc = pw.Document(title: '${e['name'] ?? 'Estimate'}');
  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.fromLTRB((595.28 - _w) / 2, 66, (595.28 - _w) / 2, 56),
    build: (_) => [
      pw.Center(child: head),
      pw.SizedBox(height: 20),
      pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.SizedBox(width: 112, child: t('Name of the Work :', bold: true, size: 10.9)),
        pw.Expanded(child: name),
      ]),
      pw.SizedBox(height: 12),
      pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [if (from.isNotEmpty && (to.isEmpty || to == from)) day('Date', from) else ...[day('From', from), day('To', to)], t('in $nice', size: 9.6)]),
      // the same order as on their own form: the second heading is the first row of the box
      pw.SizedBox(height: 22),
      pw.Container(
        width: _w,
        padding: const pw.EdgeInsets.symmetric(vertical: 10),
        decoration: pw.BoxDecoration(border: pw.Border(left: hair, top: hair, right: hair)),
        child: pw.Center(child: title),
      ),
      pw.Container(
        width: _w,
        child: line([for (final x in ['Sl.No', 'Description of work', 'No', 'Sizes  L x W', 'Est. Cost', 'Lakhs Amount']) fit(x, bold: true, c: _dark, size: 9.3)], top: true),
      ),
      ...rows,
      pw.Inseparable(
        child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
          pw.SizedBox(height: 14),
          pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.Expanded(
              child: pw.Padding(
                padding: const pw.EdgeInsets.only(top: 8, right: 22),
                child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                  t('Amount in words', bold: true, size: 9.8),
                  pw.SizedBox(height: 5),
                  pw.Text('${words(total)} Rupees Only', style: pw.TextStyle(font: _r, fontSize: 9.8, lineSpacing: 3, color: _ink)),
                ]),
              ),
            ),
            // one box from the sub total to the whole amount, as wide as the last four parts of the table
            pw.Container(
              width: w[2] + w[3] + w[4] + w[5],
              foregroundDecoration: pw.BoxDecoration(border: pw.Border(left: hair, top: hair, right: hair, bottom: hair)),
              child: pw.Column(children: [
                sum('Sub - Total', _rs(estSub(e))),
                pw.Container(height: .5, color: _dark),
                if (gst > 0) ...[
                  sum('Provision for GST @ ${pct('$gst')}%', _rs(estGst(e))),
                  pw.Container(height: .5, color: _dark),
                ],
                pw.Container(
                  padding: const pw.EdgeInsets.fromLTRB(6, 9, 9, 9),
                  child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.end, children: [
                    t('Total Amount in Rs.', bold: true, c: _dark, size: 11),
                    pw.SizedBox(width: 14),
                    pw.Text(_rs(total), style: pw.TextStyle(font: _x, fontSize: 16, color: _dark)),
                  ]),
                ),
                // a GST bill: the 1% TDS taken off, and what is paid
                if (gst > 0) ...[
                  pw.Container(height: .5, color: _dark),
                  sum('Less: TDS @ ${pct('${e['it'] ?? '1'}'.isEmpty ? '1' : '${e['it']}')}% (-)', _rs(cIt(e))),
                  pw.Container(height: .5, color: _dark),
                  sum('Net Amount', _rs(cNet(e))),
                ],
              ]),
            ),
          ]),
          pw.SizedBox(height: 82), // signed and sealed by hand
          pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: signs),
        ]),
      ),
    ],
  ));
  return doc.save();
}

// ---------- the comparative statement and the completion certificate (English, black on white) ----------

String _firmEn(String s) => s.trim().isEmpty ? '' : s.trim() == cFirm ? 'M/s Maniraj Flex Printing, Kavali' : s.trim();
String _dmy(String ymdS) {
  if (ymdS.isEmpty) return '';
  final d = DateTime.tryParse(ymdS);
  return d == null ? ymdS : '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';
}

Future<pw.Widget> _plainHead(Map e, String title) async {
  final town = '${e['town'] ?? ''}'.trim().isEmpty ? 'KAVALI MUNICIPALITY' : '${e['town']}'.trim();
  return pw.Column(children: [
    pw.Text(town.toUpperCase(), style: pw.TextStyle(font: _x, fontSize: 15, color: _dark)),
    pw.SizedBox(height: 4),
    pw.Text(title, style: pw.TextStyle(font: _b, fontSize: 12.5, color: _dark, letterSpacing: .6)),
    pw.SizedBox(height: 10),
    pw.Container(height: .8, color: _dark),
    pw.SizedBox(height: 12),
  ]);
}

Future<pw.Widget> _kv(String k, String v) async => pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 5),
      child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.SizedBox(width: 150, child: pw.Text(k, style: pw.TextStyle(font: _r, fontSize: 10.6, color: _ink))),
        pw.Text(':  ', style: pw.TextStyle(font: _r, fontSize: 10.6, color: _ink)),
        pw.Expanded(child: await _txt(v.isEmpty ? '-' : v, _w - 160, size: 10.6, bold: true)),
      ]),
    );

Future<List<pw.Widget>> _signs(Map e) async => [
      for (final s in ['${e['s1'] ?? ''}'.trim().isEmpty ? 'Town Planning Officer' : '${e['s1']}', '${e['s2'] ?? ''}'.trim().isEmpty ? 'Commissioner' : '${e['s2']}'])
        pw.SizedBox(
          width: 190,
          child: pw.Column(children: [
            await _txt(s, 190, size: 10.6, bold: true, mid: true),
            pw.SizedBox(height: 2),
            await _txt('${e['town'] ?? ''}'.trim().isEmpty ? 'Kavali Municipality' : '${e['town']}', 190, size: 10, mid: true),
          ]),
        ),
    ];

/// Three quotations side by side; the lowest is L1 and is recommended.
Future<Uint8List> buildComparePdf(Map e) async {
  await _fonts();
  String v(String k) => '${e[k] ?? ''}'.trim();
  final base = '${e['wg'] ?? '1'}' == '1' ? estTotal(e) : estSub(e);
  final firms = <(String, String, double)>[
    (_firmEn(v('f1').isEmpty ? cFirm : v('f1')), v('qd'), numOf(v('f1a')) > 0 ? numOf(v('f1a')) : base),
    if (v('f2').isNotEmpty || numOf(v('f2a')) > 0) (v('f2'), v('f2d'), numOf(v('f2a'))),
    if (v('f3').isNotEmpty || numOf(v('f3a')) > 0) (v('f3'), v('f3d'), numOf(v('f3a'))),
  ];
  final order = [...firms]..sort((a, b) => (a.$3 <= 0 ? double.infinity : a.$3).compareTo(b.$3 <= 0 ? double.infinity : b.$3));
  String rank((String, String, double) f) => f.$3 <= 0 ? '-' : 'L${order.indexOf(f) + 1}';
  final l1 = order.isEmpty ? null : order.first;
  pw.Widget cell(pw.Widget c, {pw.Alignment a = pw.Alignment.centerLeft}) =>
      pw.Container(padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 7), alignment: a, child: c);
  pw.Widget t(String s, {bool b = false}) => pw.Text(s, style: pw.TextStyle(font: b ? _b : _r, fontSize: 10.4, color: _ink));
  final rows = <pw.TableRow>[
    pw.TableRow(decoration: const pw.BoxDecoration(color: PdfColor(.92, .92, .92)), children: [
      cell(t('Sl.No', b: true), a: pw.Alignment.center),
      cell(t('Name of the firm', b: true)),
      cell(t('Date of quotation', b: true), a: pw.Alignment.center),
      cell(t('Quoted amount (Rs.)', b: true), a: pw.Alignment.centerRight),
      cell(t('Rank', b: true), a: pw.Alignment.center),
    ]),
    for (var i = 0; i < firms.length; i++)
      pw.TableRow(children: [
        cell(t('${i + 1}'), a: pw.Alignment.center),
        cell(await _txt(firms[i].$1.isEmpty ? '-' : firms[i].$1, 200, size: 10.4)),
        cell(t(_dmy(firms[i].$2)), a: pw.Alignment.center),
        cell(t(firms[i].$3 > 0 ? _rs(firms[i].$3) : '-', b: true), a: pw.Alignment.centerRight),
        cell(t(rank(firms[i]), b: rank(firms[i]) == 'L1'), a: pw.Alignment.center),
      ]),
  ];
  final doc = pw.Document(title: 'Comparative statement');
  final signs = await _signs(e);
  final body = <pw.Widget>[
    await _plainHead(e, 'COMPARATIVE STATEMENT OF QUOTATIONS'),
    await _kv('Name of the work', v('name')),
    await _kv('ROC No.', v('roc')),
    await _kv('Quotation notice date', _dmy(v('nd'))),
    await _kv('Quotations opened on', _dmy(v('od'))),
    pw.SizedBox(height: 10),
    pw.Table(
      border: pw.TableBorder.all(color: _hair, width: .7),
      columnWidths: const {0: pw.FixedColumnWidth(40), 1: pw.FlexColumnWidth(), 2: pw.FixedColumnWidth(86), 3: pw.FixedColumnWidth(104), 4: pw.FixedColumnWidth(48)},
      children: rows,
    ),
    pw.SizedBox(height: 14),
    if (l1 != null && l1.$3 > 0)
      await _txt('${l1.$1} is the lowest (L1) at Rs. ${_rs(l1.$3)} (${words(l1.$3)} Rupees Only) and is recommended for approval.', _w, size: 10.8),
    pw.SizedBox(height: 80),
    pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: signs),
  ];
  doc.addPage(pw.Page(pageFormat: PdfPageFormat.a4, margin: const pw.EdgeInsets.fromLTRB(62, 54, 62, 44), build: (_) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: body)));
  return doc.save();
}

/// The officer certifies that the work was done well and is worth the amount.
Future<Uint8List> buildCertPdf(Map e) async {
  await _fonts();
  String v(String k) => '${e[k] ?? ''}'.trim();
  final us = _firmEn(v('f1').isEmpty ? cFirm : v('f1'));
  final amt = '${e['wg'] ?? '1'}' == '1' ? estTotal(e) : estSub(e);
  final from = _dmy(v('from')), to = _dmy(v('to'));
  final when = to.isEmpty || to == from ? 'on $from' : 'from $from to $to';
  final text = v('cert').isNotEmpty
      ? v('cert')
      : 'Certified that the work "${v('name')}" entrusted to $us vide work order ROC No. ${v('roc').isEmpty ? '-' : v('roc')} dated ${_dmy(v('wd'))} '
          'has been completed satisfactorily $when as per the specifications. The materials supplied are of good quality and the work is worth '
          'the amount of Rs. ${_rs(amt)} (${words(amt)} Rupees Only).';
  final signs = await _signs(e);
  final doc = pw.Document(title: 'Work completion certificate');
  final body = <pw.Widget>[
    await _plainHead(e, 'WORK COMPLETION CERTIFICATE'),
    pw.SizedBox(height: 10),
    await _txt(text, _w, size: 11.6),
    pw.SizedBox(height: 16),
    await _kv('Date of completion', to.isEmpty ? from : to),
    pw.SizedBox(height: 90),
    pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: signs),
  ];
  doc.addPage(pw.Page(pageFormat: PdfPageFormat.a4, margin: const pw.EdgeInsets.fromLTRB(62, 54, 62, 44), build: (_) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: body)));
  return doc.save();
}

/// The work photos, two to a page, under the name of the work.
Future<Uint8List> buildPhotosPdf(Map e, List<Uint8List> photos) async {
  await _fonts();
  final doc = pw.Document(title: 'Work photos');
  for (var i = 0; i < photos.length; i += 2) {
    final two = photos.sublist(i, i + 2 > photos.length ? photos.length : i + 2);
    final head = await _plainHead(e, 'PHOTOGRAPHS OF THE WORK');
    final name = await _kv('Name of the work', '${e['name'] ?? ''}'.trim());
    doc.addPage(pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(50, 50, 50, 40),
      build: (_) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        head,
        name,
        pw.SizedBox(height: 10),
        for (final p in two)
          pw.Expanded(
            child: pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 12),
              child: pw.Center(child: pw.Image(pw.MemoryImage(p), fit: pw.BoxFit.contain)),
            ),
          ),
      ]),
    ));
  }
  return doc.save();
}

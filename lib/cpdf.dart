import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart' as fp;
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'data.dart';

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

/// 54,000 with Indian commas; paise only when there are any.
String _rs(double v) {
  final p = plain(v).split('.');
  return inrC(double.parse(p[0])).replaceFirst('₹', '') + (p.length > 1 ? '.${p[1]}' : '');
}

pw.Font? _r, _b, _x;

const _w = 499.0; // the width of the whole table: the same margin at both sides of the A4 page
const _cols = [36.0, 200.0, 21.0, 18.0, 25.0, 35.0, 35.0, 55.0, 74.0];

// black on white, no colours: only two light greys
final _dark = PdfColor.fromHex('#000000'), _ink = PdfColor.fromHex('#000000'), _hair = PdfColor.fromHex('#9A9A9A');
final _tint = PdfColor.fromHex('#F1F1F1');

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
  final hair = pw.BorderSide(width: .6, color: _hair), edge = pw.BorderSide(width: 1.1, color: _dark);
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
  const dots = '..............................';
  final from = '${e['from'] ?? ''}', to = '${e['to'] ?? ''}';
  final items = estItems(e), gst = numOf(e['gst'] ?? '5');
  // the words of the work begin right beside its name, one line under the other
  const lw = 112.0;
  final name = await _txt('${e['name'] ?? ''}'.trim(), _w - lw - 26, size: 10.9, bold: true);
  final span = await _txt('from ${from.isEmpty ? dots : fmtD(from)} to ${to.isEmpty ? '$dots.........' : fmtD(to)} in $nice', _w - lw - 26, size: 10.2);
  final head = await _txt(town, _w - 20, size: 17.5, bold: true, mid: true, c: _dark, ls: .5, f: _x);
  final title = await _txt(v('title', 'DETAILED CUM ABSTRACT ESTIMATE'), _w - 20, size: 11.4, bold: true, mid: true, c: _dark, ls: .5);
  final what = [for (final i in items) await _txt('${i['d'] ?? ''}'.trim(), _cols[1] - 14)];
  final signs = <pw.Widget>[];
  for (final (k, d) in [('s1', 'Sanitary Inspector'), ('s2', 'Commissioner')]) {
    signs.add(pw.Column(children: [
      pw.Container(width: 146, height: .7, color: _hair),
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
    margin: const pw.EdgeInsets.fromLTRB((595.28 - _w) / 2, 50, (595.28 - _w) / 2, 40),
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
              pw.Expanded(child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [name, pw.SizedBox(height: 5), span])),
            ]),
          )
        ],
        [cell(title, v: 7)],
      ], first: true, bg: (i) => i == 2 ? _tint : null),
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
            decoration: pw.BoxDecoration(color: _tint, border: pw.Border(top: edge, left: edge, right: edge, bottom: edge)),
            padding: const pw.EdgeInsets.fromLTRB(12, 8, 9, 8),
            child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
              t('Total Amount in Rs.', bold: true, c: _dark, size: 11),
              t(_rs(estTotal(e)), bold: true, c: _dark, size: 13),
            ]),
          ),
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

/// The second look: open, without a grid. Rounded parts, a number in a ring, the total in a black band.
Future<Uint8List> _second(Map e) async {
  String v(String k, String other) => '${e[k] ?? ''}'.trim().isEmpty ? other : '${e[k]}'.trim();
  final town = v('town', 'KAVALI MUNICIPALITY'), nice = _words(town);
  final from = '${e['from'] ?? ''}', to = '${e['to'] ?? ''}';
  final items = estItems(e), gst = numOf(e['gst'] ?? '5');
  final hair = pw.BorderSide(width: .6, color: PdfColor.fromHex('#C9C9C9'));
  pw.Widget t(String s, {bool bold = false, PdfColor? c, double size = 9.7}) => pw.Text(s, style: pw.TextStyle(font: bold ? _b : _r, fontSize: size, color: c ?? _ink));
  pw.Widget fit(String s, {bool bold = false, PdfColor? c, double size = 9.7}) => pw.FittedBox(fit: pw.BoxFit.scaleDown, child: t(s, bold: bold, c: c, size: size));

  const w = [34.0, 211.0, 56.0, 72.0, 58.0, 68.0];
  pw.Widget line(List<pw.Widget> c, {double v = 9}) => pw.Padding(
      padding: pw.EdgeInsets.symmetric(vertical: v),
      child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.center, children: [
        for (var i = 0; i < w.length; i++)
          pw.Container(
              width: w[i],
              padding: pw.EdgeInsets.only(right: i == 5 ? 10 : 4, left: i == 0 ? 8 : 0),
              alignment: i < 2 ? pw.Alignment.centerLeft : i < 4 ? pw.Alignment.center : pw.Alignment.centerRight,
              child: c[i]),
      ]));

  final head = await _txt(town, 330, size: 21, c: _dark, f: _x);
  final title = await _txt(v('title', 'DETAILED CUM ABSTRACT ESTIMATE'), 330, size: 10.4, bold: true, ls: .6);
  final name = await _txt('${e['name'] ?? ''}'.trim(), _w - 40, size: 11.4, bold: true);
  final rows = <pw.Widget>[];
  for (final (i, x) in items.indexed) {
    final l = '${x['l'] ?? ''}'.trim(), b = '${x['w'] ?? ''}'.trim();
    rows.add(pw.Container(
      width: _w,
      decoration: pw.BoxDecoration(border: pw.Border(bottom: hair)),
      child: line([
        pw.Container(
            width: 21,
            height: 21,
            alignment: pw.Alignment.center,
            decoration: pw.BoxDecoration(shape: pw.BoxShape.circle, border: pw.Border.all(width: .9, color: _dark)),
            child: t('${i + 1}', bold: true, size: 8.8)),
        await _txt('${x['d'] ?? ''}'.trim(), w[1] - 8, size: 10),
        fit('${pct('${x['a'] ?? 1}')} x ${pct('${x['q'] ?? 1}')}'),
        fit(l.isEmpty && b.isEmpty ? '-' : '${feet(l)} x ${feet(b)}'),
        fit(_rs(numOf('${x['r'] ?? ''}'))),
        fit(_rs(estAmt(x)), bold: true, size: 10.4),
      ]),
    ));
  }
  final signs = <pw.Widget>[];
  for (final (k, d) in [('s1', 'Sanitary Inspector'), ('s2', 'Commissioner')]) {
    signs.add(pw.SizedBox(
        width: 176,
        child: pw.Column(children: [
          pw.Container(width: 150, height: .9, color: _dark),
          pw.SizedBox(height: 6),
          await _txt(v(k, d), 170, size: 10.2, bold: true, mid: true),
          pw.SizedBox(height: 2),
          await _txt(nice, 170, size: 9.4, mid: true),
        ])));
  }
  pw.Widget day(String l, String d) => pw.Expanded(
        child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
          t(l, bold: true, size: 9.6),
          pw.SizedBox(width: 8),
          pw.Expanded(
              child: pw.Container(
                  height: 17,
                  alignment: pw.Alignment.centerLeft,
                  decoration: pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(width: .8, color: _dark))),
                  child: d.isEmpty ? null : t(fmtD(d), size: 10))),
          pw.SizedBox(width: 18),
        ]),
      );
  pw.Widget sum(String l, String a) => pw.Padding(
      padding: const pw.EdgeInsets.fromLTRB(14, 5, 10, 5),
      child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [t(l), t(a, bold: true, size: 10.4)]));

  final doc = pw.Document(title: '${e['name'] ?? 'Estimate'}');
  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.fromLTRB((595.28 - _w) / 2, 46, (595.28 - _w) / 2, 40),
    build: (_) => [
      pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.center, children: [
        pw.Container(width: 5, height: 44, color: _dark),
        pw.SizedBox(width: 13),
        pw.Expanded(child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [head, pw.SizedBox(height: 6), title])),
        pw.Container(
            padding: const pw.EdgeInsets.fromLTRB(18, 9, 18, 9),
            decoration: pw.BoxDecoration(color: _dark, borderRadius: pw.BorderRadius.circular(20)),
            child: t('ESTIMATE', bold: true, c: PdfColors.white, size: 11.5)),
      ]),
      pw.SizedBox(height: 20),
      pw.Container(
        width: _w,
        padding: const pw.EdgeInsets.fromLTRB(18, 14, 18, 15),
        decoration: pw.BoxDecoration(color: PdfColor.fromHex('#F4F4F4'), borderRadius: pw.BorderRadius.circular(12)),
        child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          t('Name of the Work', bold: true, size: 9.6),
          pw.SizedBox(height: 5),
          name,
          pw.SizedBox(height: 9),
          pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [day('From', from), day('To', to), t('in $nice', size: 9.6)]),
        ]),
      ),
      pw.SizedBox(height: 18),
      pw.Container(
        width: _w,
        decoration: pw.BoxDecoration(border: pw.Border(top: pw.BorderSide(width: 1.4, color: _dark), bottom: pw.BorderSide(width: 1.4, color: _dark))),
        child: line([for (final x in ['Sl.No', 'Description of work', 'No', 'Sizes  L x W', 'Est. Cost', 'Lakhs Amount']) fit(x, bold: true, size: 9.2)], v: 8),
      ),
      ...rows,
      pw.Inseparable(
        child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
          pw.SizedBox(height: 12),
          pw.SizedBox(
            width: 256,
            child: pw.Column(children: [
              sum('Sub - Total', _rs(estSub(e))),
              if (gst > 0) sum('Provision for GST @ ${pct('$gst')}%', _rs(estGst(e))),
              pw.SizedBox(height: 6),
              pw.Container(
                padding: const pw.EdgeInsets.fromLTRB(14, 10, 10, 10),
                decoration: pw.BoxDecoration(color: _dark, borderRadius: pw.BorderRadius.circular(9)),
                child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
                  t('Total Amount in Rs.', bold: true, c: PdfColors.white, size: 10.6),
                  t(_rs(estTotal(e)), bold: true, c: PdfColors.white, size: 14.5),
                ]),
              ),
            ]),
          ),
          pw.SizedBox(height: 82), // signed and sealed by hand
          pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: signs),
        ]),
      ),
    ],
  ));
  return doc.save();
}

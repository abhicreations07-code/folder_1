import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart' as fp;
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'data.dart';

/// The estimate for the municipality on A4, line by line as their own form.
/// The letters are Carlito: every one as wide as in the form they use.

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

pw.Font? _r, _b;

const _w = 478.0; // the width of the whole table
const _cols = [33.0, 203.5, 16.5, 22.5, 22.5, 26.5, 28.0, 47.5, 78.0];

Future<Uint8List> buildEstimatePdf(Map e) async {
  _r ??= pw.Font.ttf(await rootBundle.load('assets/fonts/Carlito-Regular.ttf'));
  _b ??= pw.Font.ttf(await rootBundle.load('assets/fonts/Carlito-Bold.ttf'));
  String v(String k, String other) => '${e[k] ?? ''}'.trim().isEmpty ? other : '${e[k]}'.trim();

  /// Telugu goes in as a picture that the phone draws; everything else as letters.
  Future<pw.Widget> txt(String s, double width, {double size = 11, bool bold = false, bool mid = false}) async {
    final own = s.runes.any((r) => r > 0x24F && !(r >= 0x2010 && r <= 0x203A) && r != 0x20B9);
    if (!own) {
      return pw.Text(s, textAlign: mid ? pw.TextAlign.center : pw.TextAlign.left, style: pw.TextStyle(font: bold ? _b : _r, fontSize: size, lineSpacing: 1.6));
    }
    const k = 5.0;
    final tp = fp.TextPainter(
        textDirection: ui.TextDirection.ltr,
        textAlign: mid ? ui.TextAlign.center : ui.TextAlign.left,
        text: fp.TextSpan(
            text: s,
            style: fp.TextStyle(
                fontFamily: 'Inter', fontSize: size * .9 * k, height: 1.4, fontWeight: bold ? ui.FontWeight.w700 : ui.FontWeight.w400, color: const ui.Color(0xFF000000))))
      ..layout(maxWidth: width * k, minWidth: mid ? width * k : 0);
    final rec = ui.PictureRecorder();
    tp.paint(ui.Canvas(rec), ui.Offset.zero);
    final im = await rec.endRecording().toImage(tp.width.ceil(), tp.height.ceil());
    final d = await im.toByteData(format: ui.ImageByteFormat.png);
    return pw.Image(pw.MemoryImage(d!.buffer.asUint8List()), width: tp.width / k, height: tp.height / k);
  }

  const line = pw.BorderSide(width: 1.1);
  pw.Widget cell(pw.Widget c, {double h = 0, double v = 1.2, bool left = false}) => pw.Container(
      constraints: pw.BoxConstraints(minHeight: h),
      padding: pw.EdgeInsets.fromLTRB(left ? 1.6 : 1, v, left ? 7 : 1, v),
      alignment: left ? pw.Alignment.centerLeft : pw.Alignment.center,
      child: c);
  // one table under the other; every one closes itself at the bottom, only the first also at the top
  pw.Widget rows(List<double> w, List<List<pw.Widget>> r, {bool first = false}) => pw.Table(
        columnWidths: {for (var i = 0; i < w.length; i++) i: pw.FixedColumnWidth(w[i])},
        defaultVerticalAlignment: pw.TableCellVerticalAlignment.middle,
        border: pw.TableBorder(top: first ? line : pw.BorderSide.none, left: line, right: line, bottom: line, horizontalInside: line, verticalInside: line),
        children: [for (final x in r) pw.TableRow(children: x)],
      );

  final town = v('town', 'KAVALI MUNICIPALITY'), nice = _words(town);
  const dots = '..............................';
  final from = '${e['from'] ?? ''}', to = '${e['to'] ?? ''}';
  final items = estItems(e), gst = numOf(e['gst'] ?? '5');
  final name = await txt('Name of the Work: ${'${e['name'] ?? ''}'.trim()}', _w - 12, size: 12.4, bold: true, mid: true);
  final span = await txt('from ${from.isEmpty ? dots : fmtD(from)} to ${to.isEmpty ? '$dots.........' : fmtD(to)} in $nice', _w - 12, size: 12.4, bold: true, mid: true);
  final head = await txt(town, _w - 10, size: 16, bold: true, mid: true), title = await txt(v('title', 'DETAILED CUM ABSTRACT ESTIMATE'), _w - 10, size: 14, bold: true, mid: true);
  final what = [for (final i in items) await txt('${i['d'] ?? ''}'.trim(), _cols[1] - 9)];
  final signs = <pw.Widget>[];
  for (final (k, d) in [('s1', 'Sanitary Inspector'), ('s2', 'Commissioner')]) {
    signs.add(pw.Column(children: [await txt(v(k, d), 170, mid: true), pw.SizedBox(height: 1.5), await txt(nice, 170, mid: true)]));
  }
  pw.Widget t(String s, {bool bold = false}) => pw.Text(s, textAlign: pw.TextAlign.center, style: pw.TextStyle(font: bold ? _b : _r, fontSize: 11));
  pw.Widget fit(String s, {bool bold = false}) => pw.FittedBox(fit: pw.BoxFit.scaleDown, child: t(s, bold: bold));

  final [sl, de, n1, nx, n2, l, w, co, am] = _cols;
  final doc = pw.Document(title: '${e['name'] ?? 'Estimate'}');
  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.fromLTRB(50, 54, 595.28 - 50 - _w, 40),
    // a table that goes on to the next page is closed there at the top too
    header: (c) => c.pageNumber > 1 ? pw.Container(width: _w, height: 1.1, color: PdfColors.black) : pw.SizedBox(),
    build: (_) => [
      rows([_w], [
        [cell(head, h: 20)],
        [cell(pw.Column(mainAxisSize: pw.MainAxisSize.min, children: [name, pw.SizedBox(height: 1.6), span]), v: 2)],
        [cell(title, h: 21)],
      ], first: true),
      rows([sl, de, n1 + nx + n2, l + w, co, am], [
        [
          cell(t('Sl.No'), h: 29),
          cell(t('Description of work'), h: 29),
          cell(t('No'), h: 29),
          pw.Column(children: [
            pw.Container(height: 14.5, width: l + w, alignment: pw.Alignment.center, decoration: const pw.BoxDecoration(border: pw.Border(bottom: line)), child: t('Sizes')),
            pw.Row(children: [
              pw.Container(width: l, height: 14.5, alignment: pw.Alignment.center, decoration: const pw.BoxDecoration(border: pw.Border(right: line)), child: t('L')),
              pw.Container(width: w, height: 14.5, alignment: pw.Alignment.center, child: t('W')),
            ]),
          ]),
          cell(fit('Est. Cost'), h: 29),
          cell(fit('Lakhs Amount'), h: 29),
        ]
      ]),
      rows(_cols, [
        for (final (i, x) in items.indexed)
          [
            cell(t('${i + 1}'), h: 28.5),
            cell(what[i], h: 28.5, left: true),
            cell(fit(pct('${x['a'] ?? 1}')), h: 28.5),
            cell(t('x'), h: 28.5),
            cell(fit(pct('${x['q'] ?? 1}')), h: 28.5),
            cell(fit(feet('${x['l'] ?? ''}')), h: 28.5),
            cell(fit(feet('${x['w'] ?? ''}')), h: 28.5),
            cell(fit(plain(numOf('${x['r'] ?? ''}'))), h: 28.5),
            cell(fit(plain(estAmt(x))), h: 28.5),
          ],
      ]),
      rows([sl, de, n1, nx, n2, l + w + co, am], [
        [for (var i = 0; i < 5; i++) cell(pw.SizedBox(), h: 14.5), cell(t('Sub - Total'), h: 14.5, v: 0), cell(fit(plain(estSub(e)), bold: true), h: 14.5, v: 0)],
      ]),
      rows([sl, _w - sl - am, am], [
        if (gst > 0)
          [cell(pw.SizedBox(), h: 14.5), cell(t('Provision for GST @ ${pct('$gst')}%', bold: true), h: 14.5, v: 0, left: true), cell(fit(plain(estGst(e)), bold: true), h: 14.5, v: 0)],
        [cell(pw.SizedBox(), h: 14.5), cell(t('Total Amount in Rs.', bold: true), h: 14.5, v: 0, left: true), cell(fit(plain(estTotal(e)), bold: true), h: 14.5, v: 0)],
      ]),
      pw.Inseparable(
        child: pw.Padding(
          padding: const pw.EdgeInsets.only(top: 60),
          child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.SizedBox(width: _w * .28),
            pw.SizedBox(width: _w * .36, child: signs[0]),
            pw.SizedBox(width: _w * .36, child: signs[1]),
          ]),
        ),
      ),
    ],
  ));
  return doc.save();
}

/// KAVALI MUNICIPALITY as Kavali Municipality.
String _words(String s) => s.toLowerCase().replaceAllMapped(RegExp(r'(^|\s)([a-z])'), (m) => '${m[1]}${m[2]!.toUpperCase()}');

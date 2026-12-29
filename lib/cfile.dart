part of 'cpdf.dart';

/// The two other papers of the same work, filled from what was typed once:
/// the contingent bill (Mun. Form No. 72) and the four Telugu pages of the office file.

/// What each category prints for its department, and works that can be chosen.
/// A work ends in a noun, because "చేయుట" follows it on the paper.
class CWork {
  final String name, te, ref;
  const CWork(this.name, this.te, [this.ref = '']);
}

const cDept = {
  'town': 'పట్టణ ప్రణాళిక విభాగము',
  'revenue': 'రెవెన్యూ విభాగము',
  'sanitary': 'పారిశుధ్య విభాగము',
  'admin': 'పరిపాలన విభాగము',
  'engg': 'ఇంజనీరింగ్ విభాగము',
  'mbook': 'ఇంజనీరింగ్ విభాగము',
};

const cTopics = {
  'town': [
    CWork('Illegal buildings awareness', 'అనుమతి లేని కట్టడములు మరియు లేఅవుట్లపై ప్రజలకు అవగాహన కల్పించుటకు ఫ్లెక్సీ బోర్డులు ఏర్పాటు'),
    CWork('Building permission awareness', 'భవన నిర్మాణ అనుమతులపై ప్రజలకు అవగాహన కల్పించుటకు ఫ్లెక్సీ బోర్డులు ఏర్పాటు'),
    CWork('Street name boards', 'వీధుల పేర్లు తెలుపు బోర్డులు సరఫరా మరియు ఏర్పాటు'),
  ],
  'revenue': [
    CWork(
        'House tax offer: auto and mic',
        'ఇంటిపన్నుల వసూళ్ళు, 2025-26 ఆర్ధిక సంవత్సరమునకు వడ్డీమీద 50% రాయితీకి సంబంధించి మరియు 2026-27 ఆర్ధిక సంవత్సరమునకు సంబంధించి ఇంటిపన్నును ఏక మొత్తముగా చెల్లింపునకు 5% రాయితీకి సంబంధించి ప్రజలకు అవగాహన కల్పించుటకు ఆటో ద్వారా, ఆటోకు 4 వైపుల ఫ్లెక్సీ బోర్డులు మరియు మైక్ అనౌన్స్ మెంట్ ఏర్పాటు',
        'జి.ఓ.యం.యస్.నెం. 58, తేది. 16-03-2026న గల కమీషనరు అండ్ డైరెక్టర్ ఆఫ్ మున్సిపల్ అడ్మినిస్ట్రేషన్, రాయపూడి.\nMemo No. 3161714/C2/2026, తేది. 01-03-2026న గల కమీషనరు అండ్ డైరెక్టర్ ఆఫ్ మున్సిపల్ అడ్మినిస్ట్రేషన్, రాయపూడి.'),
    CWork('House tax awareness boards', 'ఇంటిపన్నుల వసూళ్ళకు సంబంధించి ప్రజలకు అవగాహన కల్పించుటకు ఫ్లెక్సీ బోర్డులు ఏర్పాటు'),
    CWork('Water tax awareness', 'నీటి పన్నుల వసూళ్ళకు సంబంధించి ప్రజలకు అవగాహన కల్పించుటకు ఫ్లెక్సీ బోర్డులు మరియు మైక్ అనౌన్స్ మెంట్ ఏర్పాటు'),
  ],
  'sanitary': [
    CWork('Swarna Andhra - Swachh Andhra', 'స్వర్ణ ఆంధ్ర - స్వచ్ఛ ఆంధ్ర కార్యక్రమముపై ప్రజలకు అవగాహన కల్పించుటకు ఫ్లెక్సీలు, స్టిక్కర్లు సరఫరా మరియు ఏర్పాటు'),
    CWork('Wet and dry waste boards', 'తడి చెత్త - పొడి చెత్త వేరు చేయుటపై ప్రజలకు అవగాహన కల్పించుటకు బోర్డులు ఏర్పాటు'),
    CWork('Dog protection boards', 'కుక్కల నుండి రక్షణపై ప్రజలకు అవగాహన కల్పించుటకు బోర్డులు మరియు వాహనములకు బ్యానర్లు ఏర్పాటు'),
    CWork('Vermicompost stickers and banners', 'వర్మీకంపోస్టుపై ప్రజలకు అవగాహన కల్పించుటకు స్టిక్కర్లు మరియు బ్యానర్లు సరఫరా'),
  ],
  'admin': [
    CWork('Office boards and banners', 'పురపాలక సంఘ కార్యాలయమునకు నేమ్ బోర్డులు మరియు ఫ్లెక్సీ బ్యానర్లు సరఫరా మరియు ఏర్పాటు'),
    CWork('Meeting and function banners', 'పురపాలక సంఘ సమావేశములు మరియు కార్యక్రమములకు ఫ్లెక్సీ బ్యానర్లు సరఫరా మరియు ఏర్పాటు'),
  ],
  'engg': [
    CWork('Work detail boards', 'రోడ్డు మరియు కాలువ పనుల వివరములు తెలుపు బోర్డులు సరఫరా మరియు ఏర్పాటు'),
    CWork('Save water awareness', 'త్రాగునీటి పొదుపుపై ప్రజలకు అవగాహన కల్పించుటకు ఫ్లెక్సీ బోర్డులు ఏర్పాటు'),
  ],
  'mbook': [
    CWork('Boards as measured in the M Book', 'కొలతల పుస్తకము (ఎం బుక్) నందు నమోదు చేసిన కొలతల ప్రకారము ఫ్లెక్సీ బోర్డులు సరఫరా మరియు ఏర్పాటు'),
  ],
};

double cIt(Map e) => (estTotal(e) * numOf('${e['it'] ?? '1'}') / 100).roundToDouble();
double cNet(Map e) => estTotal(e) - cIt(e);

/// The other firm asked for less, although the file calls this shop's price the lowest.
bool cNotLowest(Map e) => numOf('${e['f2a'] ?? ''}') > 0 && numOf('${e['f2a']}') <= estTotal(e);

/// 2026-27 for a day of that money year.
String cYear(String d, {bool full = false}) {
  final x = d.isEmpty ? DateTime.now() : parseYmd(d), y = x.month >= 4 ? x.year : x.year - 1;
  return '$y-${full ? y + 1 : '${y + 1}'.substring(2)}';
}

String cPaid(Map e) => '${e['who'] ?? ''}'.trim().isEmpty ? 'M/s Maniraj Flex Printing' : '${e['who']}'.trim();
String cCharge(Map e) =>
    '${e['c72'] ?? ''}'.trim().isEmpty ? 'An amount payable to ${cPaid(e)}, for the work: ${'${e['name'] ?? ''}'.trim()}' : '${e['c72']}'.trim();

/* ---------------- C BILL, MUN. FORM NO. 72 ---------------- */

const _sure =
    'Certified that the expenditure charged in this bill could not, with due regard to the interest of the public service, be avoided, and that, so far as I could ascertain, the rates allowed are reasonable and do not exceed local current rates. I have satisfied myself that the charges entered in this bill have been really paid, or will be paid on receipt of the money drawn on this bill. Vouchers for all sums above Rs.25/- in amount and for all items paid for postage stamps, telegrams and house rents are attached to the bill, save those noted below, which will be obtained as soon as the amounts have been paid. I have as far as possible obtained vouchers for other sums and I am liable that they have been so defaced that they cannot be used again. Certified that the work turned out is satisfactory and is worth the amount paid for it. Received the above articles in good condition and entered in the stock register. Quantities are correct and qualities good and suitable for the purpose.';

Future<Uint8List> buildCBillPdf(Map e, {int style = 1}) async {
  await _fonts();
  final nice = style == 2;
  final blue = nice ? PdfColor.fromHex('#0B2A6B') : _dark;
  final hair = pw.BorderSide(width: .55, color: _dark);
  String v(String k) => '${e[k] ?? ''}'.trim();
  String rs(double x) => '${inrC(x.truncateToDouble())}-${((x - x.truncateToDouble()) * 100).round().toString().padLeft(2, '0')}';
  pw.Widget t(String s, {bool b = false, double size = 9.8, PdfColor? c, pw.TextAlign a = pw.TextAlign.left}) =>
      pw.Text(s, textAlign: a, style: pw.TextStyle(font: b ? _b : _r, fontSize: size, lineSpacing: 2.6, color: c ?? _ink));
  // a fine line to write on; what is known already stands on it
  pw.Widget on(String s, double w) => pw.Container(
      width: w,
      height: 15,
      alignment: pw.Alignment.center,
      decoration: pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(width: .45, color: _dark))),
      child: s.isEmpty ? null : pw.FittedBox(fit: pw.BoxFit.scaleDown, child: t(s, b: true)));
  const a = 58.0, c = 88.0, b = _w - a - c;
  pw.Widget cell(pw.Widget x, {double h = 0, double pad = 7, pw.Alignment at = pw.Alignment.center}) => pw.Container(
      constraints: pw.BoxConstraints(minHeight: h), padding: pw.EdgeInsets.symmetric(horizontal: pad, vertical: 6), alignment: at, child: x);
  pw.Widget rows(List<double> w, List<List<pw.Widget>> r, {bool first = false, PdfColor? bg}) => pw.Table(
        columnWidths: {for (var i = 0; i < w.length; i++) i: pw.FixedColumnWidth(w[i])},
        defaultVerticalAlignment: pw.TableCellVerticalAlignment.middle,
        border: pw.TableBorder(top: first ? hair : pw.BorderSide.none, left: hair, right: hair, bottom: hair, horizontalInside: hair, verticalInside: hair),
        children: [for (final x in r) pw.TableRow(decoration: pw.BoxDecoration(color: bg), children: x)],
      );
  const mid = pw.TextAlign.center;
  pw.Widget amt(double x) => pw.FittedBox(fit: pw.BoxFit.scaleDown, child: t(rs(x), b: true, size: 10.2));
  pw.Widget two(String l, String s) => pw.Column(mainAxisSize: pw.MainAxisSize.min, children: [
        t(l, b: true, size: 9.4, a: mid),
        if (s.isNotEmpty) ...[pw.SizedBox(height: 3), pw.FittedBox(fit: pw.BoxFit.scaleDown, child: t(s, size: 9.4))],
      ]);

  final d = v('d'), it = pct(v('it').isEmpty ? '1' : v('it')), net = cNet(e);
  final what = await _txt(cCharge(e), b - 20, size: 10.4);
  final service = await _txt(v('hs'), b - 20, size: 10);
  final head = await _txt('BILL FOR CONTINGENT CHARGES\nOF THE OFFICE OF THE ${(v('town').isEmpty ? 'KAVALI MUNICIPALITY' : v('town')).toUpperCase()}', a + b - 24, size: nice ? 11.2 : 10.8, bold: true, mid: true, c: blue);
  final got = numOf(v('al')), out = numOf(v('ex'));
  pw.Widget line(String l, String s) => pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 6),
      child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [pw.SizedBox(width: 154, child: t(l, b: true, size: 9.4)), t(':  ', b: true, size: 9.4), on(s, 80)]));
  pw.Widget sign(String l) => pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 6), child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [pw.SizedBox(width: 66, child: t(l, b: true, size: 9.4)), on('', 112)]));

  final doc = pw.Document(title: 'C Bill');
  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.fromLTRB((595.28 - _w) / 2, 48, (595.28 - _w) / 2, 40),
    build: (_) => [
      pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
        t('Mun Form No. 72', b: true, size: 10.4),
        pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [t('Voucher No.', b: true, size: 10.4), pw.SizedBox(width: 7), on(v('vn'), 96)]),
      ]),
      pw.SizedBox(height: 13),
      rows([a + b, c], [
        [cell(head, h: 36), cell(two('Month', v('mo')), h: 36)]
      ], first: true),
      rows([a, b, c], [
        [cell(t('Head of\nService', b: true, size: 9.4, a: mid), h: 38, pad: 3), cell(service, h: 38, at: pw.Alignment.centerLeft), cell(two('No. of Voucher', v('nv')), h: 38, pad: 3)],
      ]),
      rows([a, b, c], [
        [
          cell(t('No\'s of Sub\nVoucher', b: true, size: 9, a: mid), h: 36, pad: 2),
          cell(t('Description of Charges, and date of Authority\nwhere special sanction is necessary', b: true, a: mid), h: 36),
          cell(t('Amount', b: true, size: 10.2), h: 36),
        ],
      ]),
      rows([a, b, c], [
        [cell(t(v('sv'))), cell(what, h: 84, pad: 10, at: pw.Alignment.centerLeft), cell(amt(estTotal(e)))],
        [cell(t('')), cell(t('Roc No. ${v('roc')}', size: 10.4), h: 30, pad: 10, at: pw.Alignment.centerLeft), cell(t(''))],
        [cell(t('')), cell(t('IT - $it% (-)', size: 10.4), h: 30, pad: 10, at: pw.Alignment.centerRight), cell(amt(cIt(e)))],
      ]),
      rows([a + b, c], first: true, [
        [cell(t('Total', b: true, size: 11, c: blue), h: 34, pad: 10, at: pw.Alignment.centerRight), cell(pw.FittedBox(fit: pw.BoxFit.scaleDown, child: t(rs(net), b: true, size: 12, c: blue)))],
      ]),
      rows([_w], [
        [cell(t('Amount in Rs. ${words(net)} Rupees Only', b: true, size: 10.2), h: 30, pad: 10, at: pw.Alignment.centerLeft)],
      ]),
      pw.SizedBox(height: 11),
      pw.Text(_sure, textAlign: pw.TextAlign.justify, style: pw.TextStyle(font: _r, fontSize: 8.2, lineSpacing: 2.4, color: _ink)),
      pw.SizedBox(height: 15),
      pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Expanded(
          child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            line('Station', 'KAVALI'),
            line('Date', d.isEmpty ? '' : fmtD(d)),
            line('Allotment for', cYear(d, full: true)),
            line('Amount allotted', got > 0 ? _rs(got) : ''),
            line('Expenditure including this bill', out > 0 ? _rs(out) : ''),
            line('Balance available', got > 0 && out > 0 ? _rs(got - out) : ''),
          ]),
        ),
        pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          t('Head Office', b: true, size: 9.8),
          pw.SizedBox(height: 4),
          t('Countersigned.', b: true, size: 9.8),
          pw.SizedBox(height: 12),
          sign('Signature'),
          sign('Designation'),
          sign('Date'),
        ]),
      ]),
      pw.SizedBox(height: 4),
      pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
        t('Pay Rupees ( ${_rs(net)} )', b: true, size: 9.8),
        pw.SizedBox(width: 8),
        pw.Expanded(
            child: pw.Container(
                height: 15,
                alignment: pw.Alignment.centerLeft,
                decoration: pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(width: .45, color: _dark))),
                child: pw.FittedBox(fit: pw.BoxFit.scaleDown, child: t('${words(net)} Rupees Only', b: true, size: 9.6)))),
      ]),
      pw.SizedBox(height: 44),
      pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [for (final x in ['Head of Account', 'Classifications', 'Amount', 'Commissioner']) t(x, b: true, size: 10)]),
      pw.SizedBox(height: 14),
      pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
        t('Resolution No.', b: true, size: 9.8),
        pw.SizedBox(width: 7),
        on(v('rn'), 96),
        pw.SizedBox(width: 16),
        t('Date', b: true, size: 9.8),
        pw.SizedBox(width: 7),
        on(v('rd').isEmpty ? '' : fmtD(v('rd')), 86),
      ]),
    ],
  ));
  return doc.save();
}

/* ---------------- THE FOUR TELUGU PAGES ---------------- */

/// A place to be filled: its words stand bold on a fine line, or the line waits for the pen.
class _F {
  final String s;
  final double w;
  const _F(this.s, [this.w = 84]);
}

const _flowers =
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 220 16"><g fill="none" stroke="#0B2A6B" stroke-width="0.6"><ellipse cx="110" cy="3.41" rx="2.00" ry="3.11" transform="rotate(0 110 8)"/><ellipse cx="110" cy="3.41" rx="2.00" ry="3.11" transform="rotate(60 110 8)"/><ellipse cx="110" cy="3.41" rx="2.00" ry="3.11" transform="rotate(120 110 8)"/><ellipse cx="110" cy="3.41" rx="2.00" ry="3.11" transform="rotate(180 110 8)"/><ellipse cx="110" cy="3.41" rx="2.00" ry="3.11" transform="rotate(240 110 8)"/><ellipse cx="110" cy="3.41" rx="2.00" ry="3.11" transform="rotate(300 110 8)"/><ellipse cx="88" cy="5.15" rx="1.24" ry="1.93" transform="rotate(0 88 8)"/><ellipse cx="88" cy="5.15" rx="1.24" ry="1.93" transform="rotate(72 88 8)"/><ellipse cx="88" cy="5.15" rx="1.24" ry="1.93" transform="rotate(144 88 8)"/><ellipse cx="88" cy="5.15" rx="1.24" ry="1.93" transform="rotate(216 88 8)"/><ellipse cx="88" cy="5.15" rx="1.24" ry="1.93" transform="rotate(288 88 8)"/><ellipse cx="132" cy="5.15" rx="1.24" ry="1.93" transform="rotate(0 132 8)"/><ellipse cx="132" cy="5.15" rx="1.24" ry="1.93" transform="rotate(72 132 8)"/><ellipse cx="132" cy="5.15" rx="1.24" ry="1.93" transform="rotate(144 132 8)"/><ellipse cx="132" cy="5.15" rx="1.24" ry="1.93" transform="rotate(216 132 8)"/><ellipse cx="132" cy="5.15" rx="1.24" ry="1.93" transform="rotate(288 132 8)"/></g><g fill="#0B2A6B"><circle cx="110" cy="8" r="1.3"/><circle cx="88" cy="8" r="0.8"/><circle cx="132" cy="8" r="0.8"/><path d="M4 8 L80 7.65 L80 8.35 Z"/><path d="M72 8 C70 5.2 66 4.4 63.5 4.8 C65 7 69 8 72 8 Z"/><path d="M72 8 C70 10.8 66 11.6 63.5 11.2 C65 9 69 8 72 8 Z"/><path d="M62 8 C60 5.2 56 4.4 53.5 4.8 C55 7 59 8 62 8 Z"/><path d="M62 8 C60 10.8 56 11.6 53.5 11.2 C55 9 59 8 62 8 Z"/><path d="M216 8 L140 7.65 L140 8.35 Z"/><path d="M148 8 C150 5.2 154 4.4 156.5 4.8 C155 7 151 8 148 8 Z"/><path d="M148 8 C150 10.8 154 11.6 156.5 11.2 C155 9 151 8 148 8 Z"/><path d="M158 8 C160 5.2 164 4.4 166.5 4.8 C165 7 161 8 158 8 Z"/><path d="M158 8 C160 10.8 164 11.6 166.5 11.2 C165 9 161 8 158 8 Z"/></g></svg>';

const _teSize = 13.0, _teHeight = 1.74;

/// One paragraph in Telugu, drawn by the phone, both edges straight.
Future<pw.Widget> _te(List<Object> parts, double width,
    {double size = _teSize, double first = 0, bool just = true, bool mid = false, bool head = false, bool under = false, bool bold = false, PdfColor? c, double height = _teHeight}) async {
  const k = 4.5;
  final ink = ui.Color((c ?? _ink).toInt());
  ui.TextStyle st(bool bold) => ui.TextStyle(
      color: ink,
      fontFamily: head ? 'Ramabhadra' : 'TeluguText',
      fontFamilyFallback: const ['TeluguText', 'Inter'],
      fontSize: size * k,
      height: height,
      fontWeight: bold && !head ? ui.FontWeight.w700 : ui.FontWeight.w400);
  final b = ui.ParagraphBuilder(ui.ParagraphStyle(
      textAlign: mid ? ui.TextAlign.center : just ? ui.TextAlign.justify : ui.TextAlign.left, textDirection: ui.TextDirection.ltr, fontFamily: 'TeluguText', fontSize: size * k, height: height));
  var at = 0;
  final done = <(int, int)>[], blank = <int>[];
  var holes = 0;
  void hole(double w) {
    b.addPlaceholder(w * k, size * k * .9, ui.PlaceholderAlignment.aboveBaseline, baseline: ui.TextBaseline.alphabetic);
    at++;
    holes++;
  }

  if (first > 0) hole(first);
  for (final (i, p) in parts.indexed) {
    if (p is _F && p.s.isEmpty) {
      blank.add(holes);
      hole(p.w);
    } else {
      var s = p is _F ? p.s.replaceAll(' ', '\u00A0') : '$p';
      // "తేది." never stands alone at the end of a line
      if (p is! _F && s.endsWith('తేది. ') && i + 1 < parts.length && parts[i + 1] is _F) s = '${s.substring(0, s.length - 1)}\u00A0';
      b.pushStyle(st(bold || p is _F));
      b.addText(s);
      b.pop();
      if (p is _F) done.add((at, at + s.length));
      at += s.length;
    }
  }
  final para = b.build()..layout(ui.ParagraphConstraints(width: width * k));
  final wide = under || (!mid && !just) ? (para.longestLine + 2 * k).clamp(1.0, width * k) : width * k;
  final rec = ui.PictureRecorder(), cv = ui.Canvas(rec);
  if (wide < width * k && mid) cv.translate(-(width * k - wide) / 2, 0);
  cv.drawParagraph(para, ui.Offset.zero);
  final pen = ui.Paint()
    ..color = ink
    ..strokeWidth = .5 * k;
  final gaps = para.getBoxesForPlaceholders();
  for (final g in blank) {
    final r = gaps[g];
    cv.drawLine(ui.Offset(r.left + 2 * k, r.bottom + 2.4 * k), ui.Offset(r.right - 2 * k, r.bottom + 2.4 * k), pen);
  }
  final lines = para.computeLineMetrics();
  for (final (x, y) in done) {
    for (final r in para.getBoxesForRange(x, y)) {
      final m = (r.top + r.bottom) / 2, l = lines.where((l) => m >= l.baseline - l.ascent && m <= l.baseline + l.descent).firstOrNull;
      final base = (l?.baseline ?? r.bottom) + 4 * k;
      cv.drawLine(ui.Offset(r.left, base), ui.Offset(r.right, base), pen);
    }
  }
  final h = para.height;
  final im = await rec.endRecording().toImage(wide.ceil(), h.ceil());
  final d = await im.toByteData(format: ui.ImageByteFormat.png);
  im.dispose();
  final pic = pw.Image(pw.MemoryImage(d!.buffer.asUint8List()), width: wide / k, height: h / k);
  return under
      ? pw.Container(padding: const pw.EdgeInsets.only(bottom: 1), decoration: pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(width: .8, color: c ?? _dark))), child: pic)
      : pic;
}

/// 324/2026/F1 as the office writes it in Telugu.
String _roc(String s) => s.replaceAllMapped(RegExp(r'([AF])\s*(?=\d*$)', caseSensitive: false), (m) => m[1]!.toUpperCase() == 'A' ? 'ఎ' : 'ఎఫ్');

Future<Uint8List> buildNotePdf(Map e, {int style = 1}) async {
  await _fonts();
  final nice = style == 2;
  final blue = nice ? PdfColor.fromHex('#0B2A6B') : _dark;
  String v(String k) => '${e[k] ?? ''}'.trim();
  _F day(String k, [double w = 88]) => _F(v(k).isEmpty ? '' : fmtD(v(k)), w);
  final all = estTotal(e), it = cIt(e);
  _F rs(double x, [double w = 96]) => _F(x > 0 ? _rs(x) : '', w);
  final from = day('from'), to = day('to');
  final n = v('from').isEmpty || v('to').isEmpty ? 0 : parseYmd(v('to')).difference(parseYmd(v('from'))).inDays + 1;
  final dept = cDept[v('sec')] ?? cDept['revenue']!;
  final ward = v('w1').isEmpty ? '' : v('w2').isEmpty ? '${v('w1')} వ వార్డు యందు ' : '${v('w1')} నుండి ${v('w2')} వార్డుల యందు ';
  final work = v('tw').replaceAll(RegExp(r'\s+'), ' ');
  final job = work.isEmpty ? _F('', 200) : null;
  List<Object> doing(String after) => [ward, job ?? work, ' $after'];
  const us = 'మణిరాజ్ ఫ్లెక్సీ ప్రింటింగ్, కావలి';
  final yr = v('d').isEmpty ? '${DateTime.now().year}' : v('d').substring(0, 4);
  // the number of the file: typed, or a line and the year
  List<Object> roc(String k, String sec) => ['ఆర్.ఓ.సి.నెం. ', if (v(k).isEmpty) ...[const _F('', 44), '/$yr/$sec'] else _roc(v(k))];
  final refs = [for (final x in v('ref').split('\n')) if (x.trim().isNotEmpty) x.trim().replaceFirst(RegExp(r'^\d+[.)]\s+'), '')];

  const full = _w;
  Future<pw.Widget> gap(double h) async => pw.SizedBox(height: h);
  Future<pw.Widget> title(String s) => _te([s], full, size: 16, head: true, just: false, under: true, c: blue, height: 1.5);
  // the word on the left and its lines beside it
  Future<pw.Widget> beside(String l, List<List<Object>> p) async {
    const lw = 74.0, inX = 26.0;
    const tw = full - lw - inX;
    final row = pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
      pw.Container(width: lw, alignment: pw.Alignment.topLeft, child: await _te([l], lw + 20, size: 14.2, head: true, just: false, c: blue, height: 1.5)),
      pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [for (final x in p) await _te(x, tw, just: false, height: 1.68)]),
    ]);
    return pw.Padding(padding: const pw.EdgeInsets.only(left: inX), child: row);
  }

  Future<pw.Widget> subject(String after) async => beside('విషయము:-', [
        ['కావలి పురపాలక సంఘము – $dept – ', ...doing('$after – గురించి.')]
      ]);
  // between the parts: their five stars, or small fine flowers with leaves and a line that thins out
  final stars = pw.Center(
      child: nice
          ? pw.Padding(
              padding: const pw.EdgeInsets.symmetric(vertical: 3),
              child: pw.SvgImage(width: 220, height: 16, svg: _flowers))
          : pw.Text('*****', style: pw.TextStyle(font: _r, fontSize: 12, color: _ink)));
  Future<pw.Widget> body(List<Object> p) => _te(p, full, first: 36);
  Future<pw.Widget> top(String k, String sec) async => pw.Align(alignment: pw.Alignment.centerRight, child: await _te(roc(k, sec), 260, size: 12.8, just: false, under: true, bold: true, c: blue, height: 1.5));
  // the head of a paper that leaves the office: number, office and date
  Future<pw.Widget> office(String k, String date) async => pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
        await _te(roc(k, 'ఎఫ్1'), 250, size: 12.8, just: false, under: true, bold: true, c: blue, height: 1.5),
        pw.SizedBox(
            width: 196,
            child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              await _te(['పురపాలక సంఘ కార్యాలయము, కావలి.'], 210, size: 12, just: false),
              await _te(['తేది. ', day(date, 110)], 196, size: 12, just: false),
            ])),
      ]);
  Future<pw.Widget> middle(String s) async => pw.Center(child: await _te([s], full, size: 20, head: true, mid: true, just: false, under: true, c: blue, height: 1.5));
  final signed = pw.Align(
      alignment: pw.Alignment.centerRight,
      child: pw.SizedBox(width: 190, child: pw.Column(children: [await _te(['కమీషనరు'], 190, mid: true, just: false, height: 1.6), await _te(['కావలి పురపాలక సంఘము'], 190, mid: true, just: false, height: 1.6)])));

  final pages = <List<pw.Widget>>[
    // 1: the note asking for permission
    [
      await top('roc1', 'ఎ1'),
      await gap(6),
      await title('సమర్పితముః-'),
      await gap(12),
      await subject('చేయుట'),
      await gap(11),
      if (refs.isNotEmpty) ...[
        await beside('సూచిక:-', [for (final (i, x) in refs.indexed) ['${i + 1}. $x']]),
        await gap(7),
      ],
      stars,
      await gap(4),
      await body([
        'కావలి పురపాలక సంఘము నందు ',
        ...doing('చేయుట మరియు వివిధ మెటీరియల్స్ సప్లై చేయుటకు లోకల్ సర్వీస్ ప్రొవైడర్స్ విచారించుటకు తేది. '),
        from, ' నుండి ', to, ' వరకు గల ', if (n > 0) '$n ', 'రోజులకు షుమారుగా ',
        _F(all > 0 ? (all / 100000).toStringAsFixed(2) : '', 50), ' లక్షలు అగుచున్నందున సదరు మొత్తమును పురపాలక సంఘ ',
        _F(v('fund'), 92), ' నిధుల నుండి ఖర్చు చేయుటకు ${refs.isEmpty ? '' : 'పై సూచిక ననుసరించి '}పరిపాలనా ఆమోదము కోరుచూ ఇ.ఎ. వారి ఉత్తర్వుల కొరకు ఉంచడమైనది.',
      ]),
      await gap(40),
      await title('సమర్పితముః-'),
      await gap(4),
      await body(['పై ఉత్తర్వుల మేరకు సదరు పనిని కొటేషన్ పద్ధతి ద్వారా చేయించుటకు ఇ.ఎ. వారి ఉత్తర్వులు కోరుచూ వ్రాసిన కొటేషన్ నోటీసు ఇ.ఎ. వారి ఆమోదము కొరకు ఉంచడమైనది.']),
    ],
    // 2: the quotations, the order and the payment
    [
      await top('roc', 'ఎఫ్1'),
      await gap(4),
      await title('సమర్పితముః-'),
      await gap(5),
      await body(['తేది. ', day('nd'), ' నాటి కొటేషన్ నోటీసునకు గాను ఈ దిగువ తెలిపిన కొటేషన్లు రాబడినవి.']),
      pw.Padding(
        padding: const pw.EdgeInsets.only(left: 36),
        child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          await _te(['1. తేది. ', day('qd', 76), ' న గల $us వారి ', rs(all, 86), ' లు కొటేషను.'], full - 36, just: false),
          await _te(['2. తేది. ', day('f2d', 70), ' న గల ', if (v('f2').isEmpty) const _F('', 96) else v('f2'), ' వారి ', rs(numOf(v('f2a')), 72), ' లు కొటేషను.'], full - 36, just: false),
        ]),
      ),
      await gap(24),
      await title('సమర్పితముః-'),
      await gap(3),
      await body(['శ్రీయుత కమీషనరు గారి ఆదేశముల కొరకు పై తక్కువ కొటేషన్ దారుడైన “మణిరాజ్ ఫ్లెక్సీ ప్రింటింగ్” కావలి వారి పేరు మీద వ్రాయబడిన పని ఉత్తర్వులు ఇ.ఎ. వారి ఆమోదము కోరడమైనది.']),
      await gap(24),
      await title('సమర్పితముః-'),
      await gap(3),
      await body([
        'తేది. ', day('wd'), ' నాటి పని ఉత్తర్వుల మేరకు మెస్సర్స్ $us వారు తేది. ', from, ' నుండి ', to, ' వరకు ',
        ...doing('చేయుట మరియు వివిధ మెటీరియల్స్ సప్లై చేసినారు మరియు సదరు పనికి సంబంధించి మొత్తమును చెల్లించవలసినదిగా '),
        rs(all), ' నకు GST బిల్లును (బిల్ నెం. ', _F(v('bn'), 60), ' తేది. ', day('d', 76), ') ను ఈ కార్యాలయము నందు సమర్పించియున్నారు.',
      ]),
      await gap(9),
      await body([
        'M/s Maniraj Flex Printing, Kavali వారు పై పనిని పూర్తి చేసియున్నందున వారికి ', rs(all), ' నుండి IT TDS ', rs(it, 70),
        ' పోను మిగిలిన మొత్తమును ', rs(all - it), ' చెల్లించుటకు ఉత్తర్వులు కోరుచూ వ్రాసిన “సి” బిల్లును ఇ.ఎ. వారి ఆమోదమునకు ఉంచడమైనది.',
      ]),
    ],
    // 3: the notice for quotations
    [
      await office('roc', 'nd'),
      await gap(16),
      await middle('కొటేషన్ నోటీసు'),
      await gap(16),
      await subject('చేయుటకు కొటేషన్ కోరుట'),
      await gap(9),
      stars,
      await gap(4),
      await body(['కావలి పురపాలక సంఘము నందు ', ...doing('చేయుటకు ఆసక్తిదారుల నుండి కొటేషన్లు కోరడమైనది.')]),
      await gap(8),
      await body(['మీ యొక్క కొటేషన్లు పురపాలక సంఘము నందు తేది. ', day('ld'), ' సాయంత్రం 04.00 గంటలలోగా సమర్పించవలసినదిగా తెలియజేయడమైనది.']),
      await gap(62),
      signed,
      await gap(16),
      await _te(['టుః-'], 80, head: true, just: false, under: true, c: blue, height: 1.5),
      await gap(4),
      await _te(['1. అన్ని సప్లయర్లకు.'], full, just: false),
      await _te(['2. ఈ కార్యాలయ నోటీసు బోర్డునకు.'], full, just: false),
    ],
    // 4: the work order
    [
      await office('roc', 'wd'),
      await gap(10),
      await middle('పని ఉత్తర్వులు'),
      await gap(12),
      await subject('చేయుటకు మెస్సర్స్ $us వారి ద్వారా రాబడిన తక్కువ కొటేషన్ ను ఆమోదించుచూ పని ఉత్తర్వులు జారీచేయుట'),
      await gap(9),
      await beside('సూచిక:-', [
        ['1. ఈ కార్యాలయపు కొటేషన్ నోటీసు ', ...roc('roc', 'ఎఫ్1'), ', తేది. ', day('nd', 76)],
        ['2. M/s Maniraj Flex Printing వారి తక్కువ కొటేషన్ తేది. ', day('qd', 76)],
        ['3. శ్రీయుత కమీషనరు వారి నోటు ఉత్తర్వులు, తేది. ', day('cd', 76)],
      ]),
      await gap(6),
      stars,
      await gap(3),
      await body([
        'కావలి పురపాలక సంఘము నందు తేది. ', from, ' నుండి ', to, ' వరకు ',
        ...doing('చేయుటకు మరియు సంబంధిత మెటీరియల్స్ ను సప్లై చేయుటకు గాను పని ఉత్తర్వులు జారీచేయడమైనది. తదుపరి మీకు కేటాయించిన పని పూర్తి అయిన పిమ్మట సంబంధిత బిల్లును ఈ కార్యాలయము నందు సమర్పించిన యెడల బిల్లు చెల్లింపు చేయగలవారమని తెలియజేయడమైనది.'),
      ]),
      await gap(34),
      signed,
      await gap(2),
      await _te(['టుః-'], 80, head: true, just: false, under: true, c: blue, height: 1.5),
      await gap(3),
      await _te(['M/s Maniraj Flex Printing, Kavali వారికి.'], full, just: false),
    ],
  ];

  final doc = pw.Document(title: 'Office File');
  for (final p in pages) {
    doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB((595.28 - _w) / 2, 54, (595.28 - _w) / 2, 44),
      build: (_) => p,
    ));
  }
  return doc.save();
}

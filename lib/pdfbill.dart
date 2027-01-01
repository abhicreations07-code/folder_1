import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart' as fp;
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:vector_math/vector_math_64.dart' show Matrix4;

import 'data.dart';

class _F {
  static pw.Font? r, m, s, b, x, k;
  static pw.MemoryImage? printer, sig0;
  static final work = <String, pw.MemoryImage>{};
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
    for (final k in workNames.keys) {
      final f = k == 'mic' ? 'auto' : k == 'auto' ? 'k_autop' : 'k_$k';
      work[k] = pw.MemoryImage((await rootBundle.load('assets/img/$f.png')).buffer.asUint8List());
    }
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

/// Amount with Indian commas (₹1,25,000). Only the bill uses them, the app screens do not.
String _rs(double v) {
  final p = inr(v.abs()).replaceAll(RegExp(r'[₹,]'), '').split('.');
  final n = p[0];
  final tail = n.length <= 3 ? n : n.substring(n.length - 3);
  final head = n.length <= 3 ? '' : n.substring(0, n.length - 3).replaceAllMapped(RegExp(r'(\d)(?=(\d\d)+$)'), (m) => '${m[1]},');
  return '₹${v < 0 ? '-' : ''}${head.isEmpty ? '' : '$head,'}$tail${p.length > 1 ? '.${p[1]}' : ''}';
}

const _charged = ['Design', 'Transport', 'Fitting', 'Extra labour'];

pw.TextStyle _t(double size, {pw.Font? f, PdfColor? c, double ls = 0}) =>
    pw.TextStyle(font: f ?? _F.r, fontSize: size, color: c ?? _ink, letterSpacing: ls);

/// 98498 83021: a space in the middle, easy to read.
String phone5(String p) => p.replaceAllMapped(RegExp(r'(?<!\d)(\d{5})(\d{5})(?!\d)'), (m) => '${m[1]} ${m[2]}');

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

/// Fills the whole width of its place. When there is too much for the height, everything is laid out on a
/// wider sheet and that is made smaller, so a long bill gets smaller letters but never a narrow page.
class _FillPage extends pw.SingleChildWidget {
  _FillPage({required pw.Widget child}) : super(child: child);
  static const _base = 1.2; // the letters of a normal bill; only a long one gets smaller
  double _k = _base;

  @override
  void layout(pw.Context context, pw.BoxConstraints constraints, {bool parentUsesSize = false}) {
    final w = constraints.maxWidth, h = constraints.maxHeight;
    for (_k = _base;; _k += .02) {
      child!.layout(context, pw.BoxConstraints(minWidth: w * _k, maxWidth: w * _k), parentUsesSize: true);
      if (child!.box!.height <= h * _k || _k > 5) break;
    }
    box = PdfRect(0, 0, w, h);
  }

  @override
  void paint(pw.Context context) {
    super.paint(context);
    final f = 1 / _k;
    context.canvas
      ..saveContext()
      ..setTransform(Matrix4.identity()
        ..setEntry(0, 0, f)
        ..setEntry(1, 1, f)
        ..setEntry(0, 3, box!.x)
        ..setEntry(1, 3, box!.y + box!.height - child!.box!.height * f));
    child!.paint(context);
    context.canvas.restoreContext();
  }
}

/// The top of a bill and of the statement: name, machine, address, and the GST number when it is wanted.
pw.Widget _shopHead(Shop shop, {required bool gst}) => pw.Container(
              padding: const pw.EdgeInsets.only(top: 50, bottom: 10),
              decoration: pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: _nv, width: 1.6))),
              child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.center, children: [
                pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                  pw.Text('WE TRUST IN JESUS', style: _t(7.6, f: _F.b, c: _ink, ls: 1.2)),
                  pw.SizedBox(height: 3),
                  pw.SizedBox(
                    width: 262,
                    child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
                      pw.FittedBox(
                          fit: pw.BoxFit.fitWidth,
                          child: pw.Text('MANIRAJ', style: _t(34, f: _F.x, c: _brand, ls: -.3))),
                      pw.Container(
                        padding: const pw.EdgeInsets.symmetric(vertical: 3.5),
                        decoration: pw.BoxDecoration(color: _nv, borderRadius: pw.BorderRadius.circular(2)),
                        alignment: pw.Alignment.center,
                        child: pw.Text('FLEX PRINTING', style: _t(21, f: _F.k, c: PdfColors.white, ls: 3)),
                      ),
                    ]),
                  ),
                  pw.SizedBox(height: 4),
                  pw.RichText(
                      text: pw.TextSpan(text: 'Prop.: ', style: _t(11, f: _F.m), children: [
                    pw.TextSpan(text: shop.owner, style: _t(12, f: _F.s, c: _ink)),
                  ])),
                ]),
                pw.Expanded(child: pw.Center(child: pw.Image(_F.printer!, width: 104))),
                pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
                  if (shop.gstin.isNotEmpty && gst)
                    pw.Padding(
                        padding: const pw.EdgeInsets.only(bottom: 2),
                        child: pw.RichText(
                            text: pw.TextSpan(text: 'GSTIN: ', style: _t(11, f: _F.s, c: _ink), children: [
                          pw.TextSpan(text: shop.gstin, style: _t(12.5, f: _F.s, c: _ink, ls: .3)),
                        ]))),
                  pw.Text(shop.addr.replaceFirst(', Trunk', ',\nTrunk'), textAlign: pw.TextAlign.right, style: _t(10.2, f: _F.m).copyWith(lineSpacing: 2.5)),
                  pw.SizedBox(height: 2),
                  pw.RichText(
                      text: pw.TextSpan(text: 'Cell: ', style: _t(11, f: _F.s), children: [
                    pw.TextSpan(text: phone5(shop.phone), style: _t(12.5, f: _F.s, c: _ink)),
                  ])),
                  pw.SizedBox(height: 2),
                  pw.Text(shop.mail, style: _t(10.2, f: _F.m)),
                ]),
              ]),
            );

/// [kind]: only this kind of work is on it ([Bill.only]), so nothing is said about advance and balance.
/// [joined]: several bills of one customer on one page, each with all its lines and its own total.
Future<Uint8List> buildBillPdf(Bill bill, Shop shop, {String kind = '', Joined? joined, bool office = false, List<String>? to, String? dates}) async {
  // office: the bill given with a C Bill — no customer signature, no terms
  var b = joined?.bill ?? bill; // while the lines are written, the bill they are from
  await _F.load();
  const tw = 150.0; // room for a Telugu name in PARTICULARS
  final tel = <String, (Uint8List, double, double)?>{};
  for (final (x, big) in [
    for (final i in b.items) (i.m, true),
    for (final c in [...?joined?.all.expand((x) => x.charges), ...b.charges, for (final i in b.items) ...i.ch]) (c.m, false),
    for (final x in joined?.all ?? [b]) (x.dName, false),
  ]) {
    tel['$big${x.trim()}'] ??= await _teluguLine(x.trim(), tw, big: big);
  }
  var t = joined?.t ?? b.t;
  final doc = pw.Document(title: 'Maniraj Bill ${b.billNo}', author: 'Maniraj Flex Printing');
  final sigImg = shop.sig != null ? pw.MemoryImage(shop.sig!) : _F.sig0!;
  // column widths (points) for S.No, Size, Qty, Rate, Amount; particulars flexes
  final wS = b.showFt ? 112.0 : 88.0; // room for "12 × 8 = 96" on one line
  const wNo = 46.0, wQ = 58.0, wR = 84.0, wA = 96.0;
  final occ = PdfColor.fromHex('#0F6B34');

  // PARTICULARS: what it is for, and the work beside it in small letters inside brackets
  String work(Item i) => i.d.trim().isEmpty
      ? (i.offset ? 'Offset printing' : 'Flex printing')
      : i.d.trim();
  const side = 9.0;

  pw.Widget txt(String s, {double fs = 11.5, pw.Font? f, PdfColor? c}) => s.startsWith('₹') // long amounts shrink
      ? pw.FittedBox(fit: pw.BoxFit.scaleDown, child: pw.Text(s, style: _t(fs, f: f ?? _F.m, c: c)))
      : pw.Text(s, style: _t(fs, f: f ?? _F.m, c: c), textAlign: pw.TextAlign.center);

  /// "20 × 10" with every × exactly under the one above.
  pw.Widget dim(Item i) {
    if (i.w <= 0) return txt('—');
    pw.Widget n(String v, pw.Alignment a) => pw.Container(
        width: 26, alignment: a, child: pw.FittedBox(fit: pw.BoxFit.scaleDown, child: pw.Text(v, style: _t(11.2, f: _F.m))));
    return pw.Row(mainAxisSize: pw.MainAxisSize.min, children: [
      n(trimNum(i.w), pw.Alignment.centerRight),
      pw.SizedBox(width: 17, child: pw.Center(child: pw.Text('×', style: _t(11.2, f: _F.m)))),
      n(trimNum(i.h), pw.Alignment.centerLeft),
    ]);
  }

  pw.Widget head(String s, {bool right = false, bool center = false}) => pw.Container(
        color: _nv,
        padding: pw.EdgeInsets.symmetric(horizontal: center ? 4 : 9, vertical: 8.5),
        alignment: right
            ? pw.Alignment.centerRight
            : center
                ? pw.Alignment.center
                : pw.Alignment.centerLeft,
        // shrinks rather than breaking onto a second line
        child: pw.FittedBox(
            fit: pw.BoxFit.scaleDown, child: pw.Text(s, style: _t(11.4, f: _F.k, c: PdfColors.white, ls: .3))),
      );

  final rows = <pw.TableRow>[
    pw.TableRow(children: [
      head('S.NO.', center: true),
      head('PARTICULARS'),
      head(b.items.any((i) => b.useItem(i) && i.isFlex && i.w > 0) || b.printed.isNotEmpty ? 'SIZE (FT)' : 'SIZE', center: true),
      head('QTY.', center: true),
      head('RATE', right: true),
      head('AMOUNT', right: true),
    ])
  ];
  var n = 0;
  // Flexes first, then their total, then offset work and charges.
  var flex = <Item>[];
  List<Item> flexes() => b.items.where((i) => i.isFlex && b.useItem(i) && (i.area > 0 || i.amount > 0)).toList();

  /// One line of the table. A line without a number belongs to the flex above it.
  void line(String no, pw.Widget what, pw.Widget size, String q, String rate, String amount, {bool more = false}) {
    final main = no.isNotEmpty;
    final pad = pw.EdgeInsets.fromLTRB(side, main ? 6.5 : 1.6, side, more ? 2 : 6.5);
    final fs = main ? 11.5 : 10.8;
    pw.Widget at(pw.Alignment a, pw.Widget w) =>
        pw.Container(padding: pad, alignment: a, child: w);
    rows.add(pw.TableRow(
      decoration: main ? pw.BoxDecoration(border: pw.Border(top: pw.BorderSide(color: _vl, width: .7))) : null,
      children: [
        at(pw.Alignment.topCenter, txt(no, f: _F.s)),
        at(pw.Alignment.topLeft, what),
        at(pw.Alignment.topCenter, size),
        at(pw.Alignment.topCenter, txt(q, fs: fs, f: main ? _F.m : _F.r)),
        at(pw.Alignment.topRight, txt(rate, fs: fs, f: main ? _F.m : _F.r)),
        at(pw.Alignment.topRight, txt(amount, fs: fs, f: main ? _F.s : _F.r)),
      ],
    ));
  }

  /// Bold name, then the kind of work in brackets.
  pw.Widget name(String a, String kind) {
    final p = tel['true$a'];
    if (p != null) {
      return pw.Wrap(crossAxisAlignment: pw.WrapCrossAlignment.end, spacing: 5, children: [
        pw.Image(pw.MemoryImage(p.$1), width: p.$2, height: p.$3),
        if (kind.isNotEmpty) pw.Padding(padding: const pw.EdgeInsets.only(bottom: 1.5), child: pw.Text('($kind)', style: _t(9.4, c: _g5))),
      ]);
    }
    if (a.isEmpty) return pw.Text(kind, style: _t(11.5, f: _F.s));
    return pw.RichText(
        text: pw.TextSpan(text: a, style: _t(11.5, f: _F.s), children: [
      if (kind.isNotEmpty) pw.TextSpan(text: '  ($kind)', style: _t(9.4, c: _g5)),
    ]));
  }

  /// A charge of a flex: small dot, plain letters.
  pw.Widget part(String a, [String m = '']) => pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Container(
            width: 2.8,
            height: 2.8,
            margin: const pw.EdgeInsets.only(top: 5.2, left: 1, right: 6),
            decoration: pw.BoxDecoration(color: _v, shape: pw.BoxShape.circle)),
        pw.Expanded(
          child: tel['false$m'] != null
              ? pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                  pw.Text(a, style: _t(10.8)),
                  pw.Image(pw.MemoryImage(tel['false$m']!.$1), width: tel['false$m']!.$2, height: tel['false$m']!.$3),
                ])
              : pw.Text(m.isEmpty ? a : '$a ($m)', style: _t(10.8)),
        ),
      ]);

  String qtyOf(Charge c) => c.perDay ? trimNum(c.qty) : c.qtyText.replaceFirst(RegExp(r' nos$'), '');
  String nameOf(Charge c) => c.perDay ? '${c.label} - ${trimNum(c.days)} ${c.days == 1 ? 'day' : 'days'}' : c.label;

  void flexTotal() {
    if (flex.isEmpty || !b.showFt) return; // without feet: one plain box under the table
    pw.Widget c(String v, pw.Alignment a) => pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: side, vertical: 6.5), alignment: a, child: txt(v, f: _F.b, c: _nv));
    final old = flex.any((i) => i.perSqft); // old bills have no quantity
    rows.add(pw.TableRow(
        decoration: pw.BoxDecoration(
            color: PdfColor.fromHex('#EAF0FF'), border: pw.Border(top: pw.BorderSide(color: _vl, width: .7))),
        children: [
          c('', pw.Alignment.center),
          c(flex.any((i) => i.design + i.charges > 0) ? 'Flex printing total' : 'Total', pw.Alignment.centerLeft),
          c(trimNum(b.flexFt), pw.Alignment.center),
          c(old ? '' : trimNum(flex.fold(0.0, (a, i) => a + i.pieces)), pw.Alignment.center),
          c(_rs(flex.fold(0.0, (a, i) => a + numOf(i.r))), pw.Alignment.centerRight),
          c(_rs(flex.fold(0.0, (a, i) => a + i.amount)), pw.Alignment.centerRight),
        ]));
  }

  /// A mic announcement: the small auto, who it is for, then each of its parts.
  void micWork(Item it) {
    line(
        '${++n}',
        pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.center, children: [
          pw.Image(_F.work[it.k]!, width: it.mic || it.auto ? 26 : 24),
          pw.SizedBox(width: 7),
          pw.Expanded(
              child: it.m.trim().isEmpty
                  ? name('', it.d)
                  : pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                      name(it.m.trim(), ''),
                      pw.Text(it.d, style: _t(9.4, c: _g5)),
                    ])),
        ]),
        it.k == 'selfie' && Item(sz: it.o['sz'] ?? '').w > 0 ? dim(Item(sz: it.o['sz']!)) : txt(''),
        it.k == 'selfie' && numOf(it.o['days']) > 0 ? '${trimNum(numOf(it.o['days']))} ${numOf(it.o['days']) == 1 ? 'day' : 'days'}' : '',
        '',
        '',
        more: true);
    final parts = [
      for (final l in it.micLines)
        (
          l.name == 'Fuel' || (l.flex == null && !it.mic && !it.auto && it.k != 'selfie' && !l.name.contains(' ')) || _charged.contains(l.name)
              ? '${l.name} charges'
              : l.name,
          l.detail,
          l.flex == null || l.flex!.w <= 0 ? txt('') : dim(l.flex!),
          l.qty,
          l.rate,
          l.amount
        ),
      for (final c in it.ch)
        if (c.amount > 0)
          (c.t == 'Item' ? (c.m.trim().isEmpty ? 'Other item' : c.m.trim()) : c.perDay ? nameOf(c) : micCharge(c.t), c.t == 'Item' ? '' : c.m.trim(), c.hasSize && c.sz.trim().isNotEmpty ? dim(Item(sz: c.sz)) : txt(''), qtyOf(c), numOf(c.r), c.amount),
    ];
    if (it.k == 'selfie') {
      // the items that were typed stand with the ticked ones, before the charges
      final own = parts.sublist(it.micLines.length);
      parts.removeRange(it.micLines.length, parts.length);
      parts.insertAll(it.micLines.where((l) => boothItems.contains(l.name)).length, own);
    }
    for (var k = 0; k < parts.length; k++) {
      final (l, d, sz, q, r, a) = parts[k];
      line('', part(l, d), sz, q, _rs(r), _rs(a), more: k < parts.length - 1);
    }
    if (b.items.where(b.useItem).length < 2 || (joined != null && b.used.length < 2 && b.items.where((i) => b.useItem(i) && i.total > 0).length < 2)) return; // the box under the table says it already
    pw.Widget c(String v, pw.Alignment a) => pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: side, vertical: 6), alignment: a, child: txt(v, f: _F.b, c: _nv));
    rows.add(pw.TableRow(
        decoration: pw.BoxDecoration(
            color: PdfColor.fromHex('#EAF0FF'), border: pw.Border(top: pw.BorderSide(color: _vl, width: .7))),
        children: [
          c('', pw.Alignment.center),
          c('${it.d} total', pw.Alignment.centerLeft),
          for (var k = 0; k < 3; k++) c('', pw.Alignment.center),
          c(_rs(it.total), pw.Alignment.centerRight),
        ]));
  }

  final top = b, sums = t;
  for (final one in joined?.all ?? [b]) {
    b = joined == null ? one : (one.copy()..showFt = top.showFt);
    t = b.t;
    flex = flexes();
    var flexDone = false;
    for (final it in [
      ...b.items.where((i) => i.isFlex),
      ...b.items.where((i) => i.offset),
      for (final k in workNames.keys) ...b.items.where((i) => i.k == k)
    ]) {
      if (!it.isFlex && !flexDone) {
        flexDone = true;
        flexTotal();
      }
      if (!b.useItem(it)) continue;
      if (it.parts) {
        if (it.total > 0) micWork(it);
        continue;
      }
      final blank = it.sz.trim().isEmpty && it.d.trim().isEmpty && numOf(it.r) == 0 && (it.offset ? numOf(it.q) == 0 : true);
      if (blank && it.total == 0) continue;
      // the flex, its design and its charges, all under one number
      // the size is said once, beside the flex; a design or charge says it only when its own is another
      pw.Widget own(String sz) {
        final x = Item(sz: sz);
        return it.offset || sz.trim().isEmpty || (!blank && x.w == it.w && x.h == it.h) ? txt('') : dim(x);
      }

      final paid = it.con ? it.ch.where((c) => c.amount > 0).toList() : <Charge>[];
      bool again(int k) => k > 0 && it.isFlex && paid[k].sameAs(paid[k - 1]);
      final subs = [
        if (it.design > 0)
          ('Design charges', '', own(it.designSize), trimNum(it.designs), numOf(it.dp), it.design),
        for (final (k, c) in paid.indexed)
          (
              // another size of the same charge: its name is said once
              again(k) ? '' : nameOf(c),
              again(k) ? '' : c.m.trim(),
              !c.hasSize
                  ? txt('')
                  : again(k) || (k + 1 < paid.length && again(k + 1))
                      ? (Item(sz: c.sz).w > 0 ? dim(Item(sz: c.sz)) : c.sz.trim().isEmpty && !again(k) && it.w > 0 ? dim(it) : txt(''))
                      : own(c.sz),
                qtyOf(c),
                numOf(c.r),
                c.amount
              ),
      ];
      n++;
      if (!blank) {
        line(
            '$n',
            it.offLines.isEmpty
                ? name(it.m.trim(), work(it))
                : pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                    name(it.m.trim(), work(it)),
                    for (final x in it.offLines) pw.Padding(padding: const pw.EdgeInsets.only(top: 3), child: part(x)),
                  ]),
            it.offset
                ? pw.FittedBox(fit: pw.BoxFit.scaleDown, child: txt(it.offSize.isEmpty ? '—' : it.offSize, fs: 11.2))
                : (b.showFt && it.w * it.h > 0
                    ? pw.FittedBox(
                        fit: pw.BoxFit.scaleDown,
                        child: txt('${trimNum(it.w)} × ${trimNum(it.h)} = ${trimNum(it.w * it.h)}'))
                    : dim(it)),
            it.offset ? trimNum(numOf(it.q)) : (it.perSqft ? '${trimNum(it.area)} sq.ft' : trimNum(it.pieces)),
            it.lot ? '—' : _rs(numOf(it.r)),
            _rs(it.amount),
            more: subs.isNotEmpty);
      }
      for (var k = 0; k < subs.length; k++) {
        final (l, m, sz, q, r, a) = subs[k];
        final first = blank && k == 0;
        line(first ? '$n' : '', l.isEmpty ? pw.SizedBox() : first ? name(l, m) : part(l, m), sz, q, _rs(r), _rs(a), more: k < subs.length - 1);
      }
    }
    if (!flexDone) flexTotal();
    if (numOf(b.design) > 0) {
      line('${++n}', name('Design charges', b.designFor), dim(Item(sz: b.designSize)), trimNum(b.designs),
          _rs(numOf(b.design)), _rs(numOf(b.design) * b.designs));
    }
    if (t.iron > 0) {
      line('${++n}', name('${b.frame == 'Wooden frame' ? 'Wooden' : 'Iron'} frame making charges', ''), txt('—'), '—', '—',
          _rs(t.iron));
    }
    if (t.other > 0) line('${++n}', name('Fitting / other charges', ''), txt('—'), '—', '—', _rs(t.other));
    for (final c in b.charges) {
      if (c.amount <= 0) continue;
      line('${++n}', name(nameOf(c), c.m.trim()), c.hasSize ? dim(Item(sz: c.sz)) : txt('—'), qtyOf(c), _rs(numOf(c.r)),
          _rs(c.amount));
    }
    if (joined != null) {
      pw.Widget c(String v, pw.Alignment a) => pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: side, vertical: 7), alignment: a, child: txt(v, f: _F.b, c: _nv));
      final what = b.used.length == 1 ? kinds[b.used.first]! : 'Full bill';
      rows.add(pw.TableRow(
          decoration: pw.BoxDecoration(
              color: PdfColor.fromHex('#DCE6FF'), border: pw.Border(top: pw.BorderSide(color: _vl, width: .7))),
          children: [
            c('', pw.Alignment.center),
            pw.Container(
                padding: const pw.EdgeInsets.symmetric(horizontal: side, vertical: 7),
                alignment: pw.Alignment.centerLeft,
                child: pw.RichText(
                    text: pw.TextSpan(text: '$what total', style: _t(11.5, f: _F.b, c: _nv), children: [
                  pw.TextSpan(
                      text: '  (Bill ${b.billNo}, ${fmtD(b.billDate)}${t.gst > 0 ? ', with GST' : ''})', style: _t(9.6, f: _F.m, c: _nv)),
                ]))),
            for (var k = 0; k < 3; k++) c('', pw.Alignment.center),
            c(_rs(t.grand), pw.Alignment.centerRight),
          ]));
    }
  }
  b = top;
  t = sums;

  /// The totals box: every line the same size, only the last one ([big]) stands out.
  pw.Widget totRow(String l, String v, {PdfColor? bg, PdfColor? fc, bool big = false, bool lineUnder = false}) => pw.Container(
        padding: pw.EdgeInsets.symmetric(horizontal: 13, vertical: big ? 9 : 7.5),
        decoration: pw.BoxDecoration(
            color: bg, border: lineUnder ? pw.Border(bottom: pw.BorderSide(color: _vl, width: .6)) : null),
        child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.center, children: [
          pw.Text(l, style: _t(big ? 15.5 : 13, f: big ? _F.x : _F.s, c: fc)),
          pw.SizedBox(width: 10),
          pw.Expanded(
            child: pw.Container(
              alignment: pw.Alignment.centerRight,
              child: pw.FittedBox(
                  fit: pw.BoxFit.scaleDown, child: pw.Text(v, style: _t(big ? 20.5 : 13, f: big ? _F.x : _F.s, c: fc))),
            ),
          ),
        ]),
      );
  final pale = PdfColor.fromHex('#EAF0FF');

  // customer cards: taller when the occasion line is there
  final cardH = 72.0 + (b.occasion.trim().isEmpty ? 0 : (b.cPhone.isEmpty && b.cGstin.isEmpty ? 3 : 20)) + (to != null && to.length > 1 ? 4.0 : 0);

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
                  width: 2,
                  height: 2,
                  margin: const pw.EdgeInsets.only(top: 3.3, right: 5),
                  decoration: pw.BoxDecoration(color: _nv, shape: pw.BoxShape.circle)),
              pw.Expanded(child: pw.Text(l[i], style: _t(7).copyWith(lineSpacing: 1.2))),
            ]),
          ),
      ]);
  final pay = _payLines(shop.pay);

  doc.addPage(pw.Page(
    pageFormat: PdfPageFormat.a4,
    margin: pw.EdgeInsets.zero,
    build: (ctx) => pw.Column(children: [
      // A4 always: a long bill is made smaller to fit the page instead of being cut at the bottom
      pw.Expanded(
        child: pw.Padding(
        padding: const pw.EdgeInsets.fromLTRB(40, 14, 40, 0), // wide white sides
        child: _FillPage(
          child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
            // header
            _shopHead(shop, gst: b.gstOn && !b.estimate),
            // title row
            pw.Padding(
              padding: const pw.EdgeInsets.only(top: 12, bottom: 9),
              child: pw.Row(children: [
                pw.Container(width: 3.5, height: 18, color: _v),
                pw.SizedBox(width: 8),
                pw.Text(b.estimate ? 'ESTIMATE BILL' : (b.gstOn ? 'TAX INVOICE' : joined != null ? 'FULL BILL' : 'BILL'), style: _t(17, f: _F.k, c: _nv, ls: 2)),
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
                  pw.Text(b.billNo, style: _t(joined == null ? 14 : 12, f: _F.x, c: _brand)),
                  if (kind.isNotEmpty) pw.Text('  (${kinds[kind]})', style: _t(10.5, f: _F.s, c: _brand)),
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
                    border: pw.Border(
                        left: pw.BorderSide(color: _v, width: 2.2),
                        top: pw.BorderSide(color: _vl, width: .8),
                        right: pw.BorderSide(color: _vl, width: .8),
                        bottom: pw.BorderSide(color: _vl, width: .8)),
                  ),
                  child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                    pw.Text(to != null ? 'TO' : b.estimate ? 'ESTIMATE FOR' : 'BILLED TO', style: _t(9.4, f: _F.x, c: _ink, ls: .8)),
                    pw.SizedBox(height: 2),
                    pw.Text(to != null && to.isNotEmpty ? to.first : b.cName.isEmpty ? '—' : b.cName, style: _t(16, f: _F.b, c: _nv), maxLines: 1),
                    if (to != null)
                      for (final l in to.skip(1)) pw.Padding(padding: const pw.EdgeInsets.only(top: 2), child: pw.Text(l, style: _t(12, f: _F.s, c: _ink), maxLines: 1)),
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
                        pw.Text(phone5(b.cPhone), style: _t(13.5, f: _F.s, c: _ink)),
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
              if (!b.estimate && joined == null) pw.SizedBox(width: 9),
              if (!b.estimate && joined == null) pw.Expanded(
                flex: 2,
                child: pw.Container(
                  height: cardH,
                  padding: const pw.EdgeInsets.fromLTRB(12, 9, 12, 9),
                  decoration: pw.BoxDecoration(
                      borderRadius: pw.BorderRadius.circular(7), border: pw.Border.all(color: _vl, width: .8)),
                  child: dates != null
                      ? pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                          pw.Text('WORK DATES', style: _t(9.4, f: _F.x, c: _ink, ls: .8)),
                          pw.SizedBox(height: 4),
                          pw.FittedBox(fit: pw.BoxFit.scaleDown, alignment: pw.Alignment.centerLeft, child: pw.Text(dates, style: _t(14, f: _F.b, c: _nv))),
                        ])
                      : pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                    pw.Expanded(
                        child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                      pw.Text('DELIVERY DATE', style: _t(9.4, f: _F.x, c: _ink, ls: .8)),
                      pw.SizedBox(height: 3),
                      pw.Text(fmtD(b.dDate), style: _t(12, f: _F.s)),
                    ])),
                    pw.Expanded(
                        child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                      pw.Text('WORK STATUS', style: _t(9.4, f: _F.x, c: _ink, ls: .8)),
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
                      ),
                      children: rows,
                    ),
                    if ((!b.showFt || joined != null) && rows.length > 1)
                      pw.Container(
                        padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                        decoration: pw.BoxDecoration(
                            color: PdfColor.fromHex('#EAF0FF'),
                            border: pw.Border(top: pw.BorderSide(color: _nv, width: 1))),
                        child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
                          pw.Text(t.gst > 0 ? 'Total (before GST)' : 'Total', style: _t(15, f: _F.b, c: _nv)),
                          pw.Text(_rs(t.sub), style: _t(18, f: _F.x, c: _nv)),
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
                    final showBal = !b.estimate && kind.isEmpty && t.bal > 0;
                    final amt = showBal ? t.bal : t.grand;
                    return pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                      pw.SizedBox(height: 6),
                      pw.Text(showBal ? 'Balance' : 'Total', style: _t(12.5, f: _F.b, c: _ink)),
                      pw.SizedBox(height: 2),
                      pw.FittedBox(fit: pw.BoxFit.scaleDown, child: pw.Text(_rs(amt), style: _t(23, f: _F.x, c: _nv))),
                      pw.SizedBox(height: 4),
                      pw.Text('${words(amt)} Rupees Only', style: _t(9.5, f: _F.m).copyWith(lineSpacing: 2)),
                      pw.SizedBox(height: 9),
                    ]);
                  }(),
                  // bank details: a thin line, then name and value side by side
                  if (pay.isNotEmpty) ...[
                    pw.Container(height: .8, color: _vl),
                    pw.SizedBox(height: 7),
                    pw.Text('PAYMENT INSTRUCTIONS', style: _t(9.4, f: _F.x, c: _nv, ls: .9)),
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
                width: 270,
                child: pw.Column(children: [
                  pw.Container(
                    decoration: pw.BoxDecoration(
                        border: pw.Border.all(color: _vl, width: .8), borderRadius: pw.BorderRadius.circular(9)),
                    child: pw.ClipRRect(
                      horizontalRadius: 8,
                      verticalRadius: 8,
                      child: pw.Column(children: [
                        totRow('Sub total', _rs(t.sub), lineUnder: b.gstOn),
                        if (b.gstOn) totRow('SGST${t.rate > 0 ? ' ${trimNum(t.rate)}%' : ''}', _rs(t.gst / 2), lineUnder: true),
                        if (b.gstOn) totRow('CGST${t.rate > 0 ? ' ${trimNum(t.rate)}%' : ''}', _rs(t.gst / 2)),
                        if (b.estimate || kind.isNotEmpty)
                          totRow('Total', _rs(t.grand), bg: _nv, fc: PdfColors.white, big: true)
                        else ...[
                          totRow('Total', _rs(t.grand), bg: _nv, fc: PdfColors.white),
                          totRow(t.rec > 0 ? 'Paid' : 'Advance paid', '− ${_rs(t.paid)}', fc: _deep),
                          pw.Container(height: 1, color: _nv),
                          totRow('Balance', _rs(t.bal), bg: pale, fc: _nv, big: true),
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
                if (!b.estimate && !office) pw.SizedBox(
                  width: 270,
                  child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.center, children: [
                    pw.SizedBox(height: 57),
                    pw.Container(
                      width: 270,
                      padding: const pw.EdgeInsets.only(top: 4),
                      decoration: pw.BoxDecoration(border: pw.Border(top: pw.BorderSide(color: _g5, width: .9))),
                      alignment: pw.Alignment.center,
                      child: pw.Text('Customer signature', style: _t(10, f: _F.r)),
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
                      pw.TextSpan(text: 'MANIRAJ FLEX PRINTING', style: _t(10, f: _F.m, c: _nv)),
                    ])),
                    pw.SizedBox(height: 11),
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
                      child: pw.Text('Authorised signature', style: _t(10, f: _F.r)),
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
      if (!office) pw.Padding(
        padding: const pw.EdgeInsets.fromLTRB(40, 0, 40, 58),
        child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
          pw.Container(height: .8, color: _vl),
          pw.SizedBox(height: 7),
          pw.Text(b.estimate ? 'ESTIMATE NOTE' : 'TERMS & CONDITIONS', style: _t(7.2, f: _F.b, c: _nv, ls: .9)),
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


String billFileName(Bill b, [String kind = '']) {
  final n = 'Maniraj ${b.estimate ? 'Estimate' : 'Bill ${b.billNo}'} ${kinds[kind] ?? ''} ${b.cName}'.replaceAll(RegExp(r'[^A-Za-z0-9 ._-]'), '').trim();
  return '${n.replaceAll(RegExp(r'\s+'), ' ')}.pdf';
}

/// The shop's bills of a period, one line for each, as many pages as it needs. Only what was billed: nothing about money
/// that came or did not come, and the heading says so.
Future<Uint8List> buildStatementPdf(List<Bill> l, Shop shop, String from, String to) async {
  // laid out like a bank account statement: every bill a debit, every payment a credit, a running balance
  await _F.load();
  String works(Bill b) => b.used.map((k) => kinds[k]!).join(', ');
  // every money movement of the app's bills: those in the period are listed, those before make the opening balance
  final rows = <(String, String, String, double, double)>[]; // date, narration, ref, debit, credit
  var open = 0.0, count = 0;
  void add(String d, String n, String ref, double dr, double cr) {
    if (d.compareTo(from) < 0) {
      open += dr - cr;
    } else if (d.compareTo(to) <= 0) {
      rows.add((d, n, ref, dr, cr));
    }
  }
  for (final b in l) {
    final t = b.t, n = b.cName.trim().isEmpty ? 'Cash customer' : b.cName.trim(), w = works(b);
    if (b.billDate.compareTo(from) >= 0 && b.billDate.compareTo(to) <= 0) count++;
    add(b.billDate, 'BILL  $n${w.isEmpty ? '' : ' / $w'}', b.billNo, t.grand, 0);
    if (t.adv > 0) add(b.billDate, 'ADVANCE  $n${b.pMode.isEmpty ? '' : ' / ${b.pMode.toUpperCase()}'}', b.billNo, 0, t.adv);
    for (final p in b.pays) {
      if (p.a > 0) add(p.d.isEmpty ? b.billDate : p.d, 'RECEIVED  $n${p.m.isEmpty ? '' : ' / ${p.m.toUpperCase()}'}', b.billNo, 0, p.a);
    }
  }
  // by date; on one date in the order they happened (a bill before its advance)
  final at = [for (var k = 0; k < rows.length; k++) (k, rows[k])]..sort((x, y) {
      final d = x.$2.$1.compareTo(y.$2.$1);
      return d != 0 ? d : x.$1.compareTo(y.$1);
    });
  rows
    ..clear()
    ..addAll(at.map((x) => x.$2));
  final dr = rows.fold(0.0, (s, r) => s + r.$4), cr = rows.fold(0.0, (s, r) => s + r.$5);
  final line = PdfColor.fromHex('#C9D2DE'), head = PdfColor.fromHex('#1F4E9E'), zebra = PdfColor.fromHex('#F4F7FC');
  String amt(double v) => v == 0 ? '' : _rs(v).replaceAll('₹', '').trim();
  pw.Widget c(String t, {pw.TextAlign a = pw.TextAlign.left, pw.TextStyle? st}) =>
      pw.Padding(padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 5), child: pw.Text(t, textAlign: a, style: st ?? _t(9.6, f: _F.m)));
  pw.Widget kv(String k, String v) => pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 3),
        child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.SizedBox(width: 92, child: pw.Text(k, style: _t(9.6, f: _F.m, c: _ink))),
          pw.Text(':  ', style: _t(9.6, f: _F.m, c: _ink)),
          pw.Expanded(child: pw.Text(v, style: _t(10, f: _F.b))),
        ]),
      );
  final doc = pw.Document(title: 'Maniraj account statement $from to $to', author: 'Maniraj Flex Printing');
  var bal = open, i = 0;
  doc.addPage(pw.MultiPage(
    maxPages: 600,
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.fromLTRB(30, 28, 30, 22),
    footer: (ctx) => pw.Container(
      margin: const pw.EdgeInsets.only(top: 8),
      child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
        pw.Text('This is a computer generated statement from the Maniraj app.', style: _t(8.4, f: _F.m, c: _ink)),
        pw.Text('Page ${ctx.pageNumber} of ${ctx.pagesCount}', style: _t(8.4, f: _F.m, c: _ink)),
      ]),
    ),
    build: (_) => [
      pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
        pw.Expanded(
          child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.Text('MANIRAJ FLEX PRINTING', style: _t(17, f: _F.x, c: _brand)),
            pw.Text(shop.addr, style: _t(9.4, f: _F.m, c: _ink)),
          ]),
        ),
        pw.Text('ACCOUNT STATEMENT', style: _t(13, f: _F.x, c: head, ls: .8)),
      ]),
      pw.SizedBox(height: 6),
      pw.Container(height: 1.4, color: head),
      pw.SizedBox(height: 10),
      pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Expanded(
            child: pw.Column(children: [
          kv('Account name', 'MANIRAJ FLEX PRINTING'),
          kv('Proprietor', shop.owner),
          kv('Mobile', shop.phone),
          if (shop.gstin.isNotEmpty) kv('GSTIN', shop.gstin),
        ])),
        pw.SizedBox(width: 16),
        pw.Expanded(
            child: pw.Column(children: [
          kv('Statement from', fmtD(from)),
          kv('Statement to', fmtD(to)),
          kv('Statement date', fmtD(todayStr())),
          kv('Bills', '$count'),
        ])),
      ]),
      pw.SizedBox(height: 10),
      pw.Table(
        border: pw.TableBorder.all(color: line, width: .7),
        children: [
          pw.TableRow(decoration: pw.BoxDecoration(color: zebra), children: [
            for (final h in ['Opening balance', 'Total debits (bills)', 'Total credits (received)', 'Closing balance (due)'])
              c(h, a: pw.TextAlign.center, st: _t(9, f: _F.s, c: _ink)),
          ]),
          pw.TableRow(children: [
            for (final v in [open, dr, cr, open + dr - cr]) c(_rs(v), a: pw.TextAlign.center, st: _t(10.5, f: _F.b, c: _ink)),
          ]),
        ],
      ),
      pw.SizedBox(height: 12),
      pw.Table(
        border: pw.TableBorder(
            horizontalInside: pw.BorderSide(color: line, width: .5),
            top: pw.BorderSide(color: line, width: .7),
            bottom: pw.BorderSide(color: line, width: .7),
            left: pw.BorderSide(color: line, width: .7),
            right: pw.BorderSide(color: line, width: .7),
            verticalInside: pw.BorderSide(color: line, width: .5)),
        columnWidths: const {
          0: pw.FixedColumnWidth(58), 1: pw.FlexColumnWidth(), 2: pw.FixedColumnWidth(44), //
          3: pw.FixedColumnWidth(68), 4: pw.FixedColumnWidth(68), 5: pw.FixedColumnWidth(74),
        },
        children: [
          pw.TableRow(repeat: true, decoration: pw.BoxDecoration(color: head), children: [
            for (final (h, a) in [
              ('Txn Date', pw.TextAlign.left), ('Description', pw.TextAlign.left), ('Bill No', pw.TextAlign.center), //
              ('Debit', pw.TextAlign.right), ('Credit', pw.TextAlign.right), ('Balance', pw.TextAlign.right),
            ])
              c(h, a: a, st: _t(9.4, f: _F.b, c: PdfColors.white)),
          ]),
          pw.TableRow(children: [
            c(fmtD(from)),
            c('OPENING BALANCE', st: _t(9.4, f: _F.b)),
            c(''),
            c(''),
            c(''),
            c(_rs(open).replaceAll('₹', '').trim(), a: pw.TextAlign.right, st: _t(9.6, f: _F.b)),
          ]),
          for (final r in rows)
            () {
              bal += r.$4 - r.$5;
              i++;
              return pw.TableRow(decoration: i.isEven ? pw.BoxDecoration(color: zebra) : null, children: [
                c(fmtD(r.$1)),
                c(r.$2, st: _t(9.4, f: _F.m)),
                c(r.$3, a: pw.TextAlign.center),
                c(amt(r.$4), a: pw.TextAlign.right),
                c(amt(r.$5), a: pw.TextAlign.right),
                c(_rs(bal).replaceAll('₹', '').trim(), a: pw.TextAlign.right, st: _t(9.6, f: _F.b)),
              ]);
            }(),
          pw.TableRow(decoration: pw.BoxDecoration(color: zebra), children: [
            c(''),
            c('Total', st: _t(10, f: _F.b)),
            c(''),
            c(amt(dr), a: pw.TextAlign.right, st: _t(10, f: _F.b)),
            c(amt(cr), a: pw.TextAlign.right, st: _t(10, f: _F.b)),
            c(_rs(open + dr - cr).replaceAll('₹', '').trim(), a: pw.TextAlign.right, st: _t(10, f: _F.b)),
          ]),
        ],
      ),
      pw.SizedBox(height: 8),
      pw.Text('Balance = bill amounts (debit) less money received (credit). All amounts in Rupees.', style: _t(8.8, f: _F.m, c: _ink)),
    ],
  ));
  return doc.save();
}

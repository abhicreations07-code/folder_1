import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import 'data.dart';
import 'ui.dart';

/// a clean white statement on screen; "Share PDF" turns exactly this into a PDF
/// (drawn by the app itself, so Telugu names print correctly)
class StatementPage extends StatefulWidget {
  final String? partyId; // one customer / supplier
  final String? staffId; // or one employee (with month)
  final String? month;
  const StatementPage({super.key, this.partyId, this.staffId, this.month});
  @override
  State<StatementPage> createState() => _StatementPageState();
}

class _StatementPageState extends State<StatementPage> {
  final _key = GlobalKey();
  bool _busy = false;

  Future<File?> _render({required bool pdf}) async {
    final b = _key.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (b == null) return null;
    final img = await b.toImage(pixelRatio: 2.6);
    final bytes = (await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
    final dir = await getTemporaryDirectory();
    final name = _title().replaceAll(RegExp(r'[^\wఀ-౿ ]'), '').trim().replaceAll(' ', '_');
    if (!pdf) {
      final f = File('${dir.path}/${name}_statement.png');
      await f.writeAsBytes(bytes);
      return f;
    }
    final doc = pw.Document();
    final mi = pw.MemoryImage(bytes);
    // one page, A4 width, as tall as the statement
    const w = 595.0;
    final h = w * img.height / img.width;
    doc.addPage(pw.Page(pageFormat: PdfPageFormat(w, h < 842 ? 842 : h), margin: pw.EdgeInsets.zero, build: (_) => pw.Align(alignment: pw.Alignment.topCenter, child: pw.Image(mi, width: w))));
    final f = File('${dir.path}/${name}_statement.pdf');
    await f.writeAsBytes(await doc.save());
    return f;
  }

  String _title() {
    if (widget.partyId != null) return Store.I.party(widget.partyId!)?.name ?? 'Statement';
    if (widget.staffId != null) return Store.I.staffBy(widget.staffId!)?.name ?? 'Salary';
    return 'Statement';
  }

  Future<void> _share(bool pdf) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final f = await _render(pdf: pdf);
      if (f != null) await Share.shareXFiles([XFile(f.path)], text: '${_title()} — ${t('ఖాతా వివరాలు', 'Statement')}');
    } catch (_) {
      if (mounted) toast(context, t('తయారు చేయలేకపోయాం', 'Could not create the file'));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: C.bg,
      appBar: TopBar(t('రిపోర్ట్', 'Statement'), back: true, sub: _title()),
      body: Column(children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 20),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: RepaintBoundary(
                key: _key,
                child: Container(color: Colors.white, child: widget.staffId != null ? _staffSheet() : _partySheet()),
              ),
            ),
          ),
        ),
        SafeArea(
          top: false,
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            decoration: const BoxDecoration(color: C.bg2, border: Border(top: BorderSide(color: C.line))),
            child: Row(children: [
              Expanded(child: BigButton(label: 'PDF', icon: Icons.picture_as_pdf_rounded, onTap: () => _share(true))),
              const SizedBox(width: 12),
              Expanded(
                child: BigButton(
                  label: t('ఫోటో', 'Image'),
                  icon: Icons.image_rounded,
                  gradient: gradOf(const Color(0xFF2A3A63), const Color(0xFF1C2848)),
                  fg: C.text,
                  onTap: () => _share(false),
                ),
              ),
            ]),
          ),
        ),
      ]),
    );
  }

  // ---------- paper styles ----------
  static const _ink = Color(0xFF0F1A33);
  static const _muted = Color(0xFF66718A);
  static const _rule = Color(0xFFE6E9F0);
  static const _green = Color(0xFF15803D);
  static const _red = Color(0xFFC8233E);

  Widget _head(String title, String sub) {
    final s = Store.I;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
      decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFF14203F), Color(0xFF233766)])),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(gradient: kGoldGrad, borderRadius: BorderRadius.circular(9)),
            child: const Text('₹', style: TextStyle(color: Color(0xFF231703), fontSize: 19, fontWeight: FontWeight.w800)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(s.business.isEmpty ? t('మన ఖాతా', 'Mana Khata') : s.business,
                style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700)),
          ),
          Text(dateStr(DateTime.now()), style: const TextStyle(color: Color(0xFFB9C4DE), fontSize: 11.5)),
        ]),
        const SizedBox(height: 16),
        Text(title, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700)),
        if (sub.isNotEmpty) ...[const SizedBox(height: 3), Text(sub, style: const TextStyle(color: Color(0xFFB9C4DE), fontSize: 12.5))],
      ]),
    );
  }

  Widget _box(String label, double v, Color c) => Expanded(
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
          decoration: BoxDecoration(color: c.withOpacity(.07), borderRadius: BorderRadius.circular(10), border: Border.all(color: c.withOpacity(.2))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: const TextStyle(color: _muted, fontSize: 11)),
            const SizedBox(height: 4),
            FittedBox(fit: BoxFit.scaleDown, child: Text(money(v), style: TextStyle(color: c, fontSize: 15, fontWeight: FontWeight.w700))),
          ]),
        ),
      );

  Widget _partySheet() {
    final p = Store.I.party(widget.partyId!)!;
    final list = Store.I.entriesOf(p.id).reversed.toList(); // oldest first
    var gave = 0.0, got = 0.0;
    for (final e in list) {
      e.type == 'gave' ? gave += e.amount : got += e.amount;
    }
    final bal = gave - got;
    var run = 0.0;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _head(p.name, [if (p.phone.isNotEmpty) '+91 ${p.phone}', p.kind == 'c' ? t('కస్టమర్', 'Customer') : t('సప్లయర్', 'Supplier')].join('  •  ')),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
        child: Row(children: [
          _box(t('ఇచ్చింది', 'You gave'), gave, _red),
          const SizedBox(width: 8),
          _box(t('తీసుకున్నది', 'You got'), got, _green),
          const SizedBox(width: 8),
          _box(bal >= 0 ? t('రావాలి', 'To get') : t('ఇవ్వాలి', 'To give'), bal.abs(), bal >= 0 ? _green : _red),
        ]),
      ),
      _tableHead([t('తేదీ / వివరణ', 'Date / Note'), t('ఇచ్చింది', 'Gave'), t('తీసుకుంది', 'Got'), t('బాకీ', 'Balance')]),
      for (final e in list) ...[
        () {
          run += e.type == 'gave' ? e.amount : -e.amount;
          return _row(dateStr(e.date), e.note, e.type == 'gave' ? money(e.amount) : '', e.type == 'got' ? money(e.amount) : '', money(run.abs()), run >= 0 ? _green : _red);
        }(),
      ],
      if (list.isEmpty) Padding(padding: const EdgeInsets.all(24), child: Text(t('లావాదేవీలు లేవు', 'No entries'), textAlign: TextAlign.center, style: const TextStyle(color: _muted))),
      _foot(),
    ]);
  }

  Widget _staffSheet() {
    final s = Store.I.staffBy(widget.staffId!)!;
    final mk = widget.month ?? monthKey(DateTime.now());
    final list = Store.I.staffEntriesOf(s.id, mk).reversed.toList();
    double sum(String k) => Store.I.staffSum(s.id, mk, k);
    final due = Store.I.staffDue(s, mk);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _head(s.name, '${s.role.isEmpty ? '' : '${s.role}  •  '}${t('జీతం స్లిప్', 'Salary slip')} — ${monthName(mk)}'),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
        child: Column(children: [
          _line(t('నెల జీతం', 'Monthly salary'), s.salary, _ink, ''),
          _line(t('బోనస్ / అదనం', 'Bonus / extra'), sum('bonus'), _green, '+ '),
          _line(t('కట్', 'Cuts'), sum('cut'), _red, '− '),
          _line(t('అడ్వాన్స్', 'Advance'), sum('advance'), _red, '− '),
          _line(t('ఇప్పటికే ఇచ్చింది', 'Already paid'), sum('paid'), _red, '− '),
          const Divider(color: _rule, height: 18),
          _line(due >= 0 ? t('ఇంకా ఇవ్వాల్సింది', 'Still to pay') : t('ఎక్కువ ఇచ్చింది', 'Paid extra'), due.abs(), due >= 0 ? _ink : _red, '', bold: true),
        ]),
      ),
      if (list.isNotEmpty) ...[
        _tableHead([t('తేదీ / వివరణ', 'Date / Note'), '', '', t('మొత్తం', 'Amount')]),
        for (final e in list)
          _row(dateStr(e.date), '${kindName(e.kind)}${e.note.isEmpty ? '' : ' — ${e.note}'}', '', '', '${e.kind == 'bonus' ? '+' : '−'} ${money(e.amount)}',
              e.kind == 'bonus' ? _green : _red),
      ],
      _foot(),
    ]);
  }

  Widget _line(String l, double v, Color c, String pre, {bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Expanded(child: Text(l, style: TextStyle(color: bold ? _ink : _muted, fontSize: bold ? 15 : 13.5, fontWeight: bold ? FontWeight.w700 : FontWeight.w400))),
          Text('$pre${money(v)}', style: TextStyle(color: c, fontSize: bold ? 18 : 14, fontWeight: bold ? FontWeight.w800 : FontWeight.w600)),
        ]),
      );

  Widget _tableHead(List<String> h) => Container(
        margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        padding: const EdgeInsets.fromLTRB(10, 9, 10, 9),
        decoration: BoxDecoration(color: const Color(0xFFF2F4F9), borderRadius: BorderRadius.circular(8)),
        child: Row(children: [
          Expanded(flex: 5, child: Text(h[0], style: const TextStyle(color: _muted, fontSize: 11.5, fontWeight: FontWeight.w600))),
          Expanded(flex: 3, child: Text(h[1], textAlign: TextAlign.right, style: const TextStyle(color: _muted, fontSize: 11.5, fontWeight: FontWeight.w600))),
          Expanded(flex: 3, child: Text(h[2], textAlign: TextAlign.right, style: const TextStyle(color: _muted, fontSize: 11.5, fontWeight: FontWeight.w600))),
          Expanded(flex: 4, child: Text(h[3], textAlign: TextAlign.right, style: const TextStyle(color: _muted, fontSize: 11.5, fontWeight: FontWeight.w600))),
        ]),
      );

  Widget _row(String date, String note, String a, String b, String c, Color cc) => Container(
        margin: const EdgeInsets.symmetric(horizontal: 16),
        padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: _rule))),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            flex: 5,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(date, style: const TextStyle(color: _ink, fontSize: 12.5, fontWeight: FontWeight.w600)),
              if (note.isNotEmpty) Text(note, style: const TextStyle(color: _muted, fontSize: 11.5)),
            ]),
          ),
          Expanded(flex: 3, child: Text(a, textAlign: TextAlign.right, style: const TextStyle(color: _red, fontSize: 12.5, fontWeight: FontWeight.w600))),
          Expanded(flex: 3, child: Text(b, textAlign: TextAlign.right, style: const TextStyle(color: _green, fontSize: 12.5, fontWeight: FontWeight.w600))),
          Expanded(flex: 4, child: Text(c, textAlign: TextAlign.right, style: TextStyle(color: cc, fontSize: 12.5, fontWeight: FontWeight.w700))),
        ]),
      );

  Widget _foot() => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
        child: Text(t('మన ఖాతా యాప్ ద్వారా తయారైంది', 'Made with Mana Khata'), textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFA0A8BA), fontSize: 11)),
      );
}

String kindName(String k) => switch (k) {
      'bonus' => t('బోనస్', 'Bonus'),
      'cut' => t('కట్', 'Cut'),
      'advance' => t('అడ్వాన్స్', 'Advance'),
      'paid' => t('జీతం ఇచ్చింది', 'Salary paid'),
      _ => k,
    };

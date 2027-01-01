part of 'editor.dart';

/// The shop's own statement: every bill of a period with its amount, as an A4 PDF.
class StatementPage extends StatefulWidget {
  const StatementPage({super.key});
  @override
  State<StatementPage> createState() => _StatementPageState();
}

class _StatementPageState extends State<StatementPage> with _Sending<StatementPage> {
  int sel = 0; // this month, last month, 3 months, 6 months, one year, own dates
  late String from, to;

  @override
  void initState() {
    super.initState();
    _set(0);
  }

  void _set(int i) {
    final r = _range(i);
    from = r.$1;
    to = r.$2;
  }

  static (String, String) _range(int i) {
    final t = todayStr(), d = parseYmd(t);
    return switch (i) {
      // always whole months: from the 1st to the last date
      1 => (ymd(DateTime(d.year, d.month - 1, 1)), ymd(DateTime(d.year, d.month, 0))),
      2 => (ymd(DateTime(d.year, d.month - 2, 1)), ymd(DateTime(d.year, d.month + 1, 0))),
      3 => (ymd(DateTime(d.year, d.month - 5, 1)), ymd(DateTime(d.year, d.month + 1, 0))),
      4 => (ymd(DateTime(d.year, d.month - 11, 1)), ymd(DateTime(d.year, d.month + 1, 0))),
      _ => ('${t.substring(0, 7)}-01', ymd(DateTime(d.year, d.month + 1, 0))),
    };
  }

  static String _span((String, String) r) {
    final a = r.$1.substring(0, 4), b = r.$2.substring(0, 4);
    return '${nice(r.$1)}${a == b ? '' : ' $a'} - ${nice(r.$2)} $b';
  }

  List<Bill> get _list => Store.i.bills
      .where((b) => !b.estimate && b.t.grand > 0 && b.billDate.compareTo(from) >= 0 && b.billDate.compareTo(to) <= 0)
      .toList()
    ..sort((a, b) => a.billDate.compareTo(b.billDate));

  /// Every bill of the app up to the end of the period: the statement takes its payments and the opening balance from them.
  List<Bill> get _all => Store.i.bills.where((b) => !b.estimate && b.t.grand > 0 && b.billDate.compareTo(to) <= 0).toList()
    ..sort((a, b) {
      final d = a.billDate.compareTo(b.billDate);
      return d != 0 ? d : (a.created != b.created ? a.created.compareTo(b.created) : numOf(a.billNo).compareTo(numOf(b.billNo)));
    });

  @override
  Future<Uint8List> _pdfOf(String kind) => buildStatementPdf(_all, Store.i.shop, from, to);
  @override
  String _fileOf(String kind) => 'Maniraj Statement ${fmtD(from)} to ${fmtD(to)}.pdf'.replaceAll('/', '-');
  @override
  Future<String?> _askKind(String what) async => ''; // there is only one

  Future<void> _day(bool first) async {
    final v = await showDatePicker(
        context: context,
        initialDate: parseYmd(first ? from : to),
        firstDate: DateTime(2015),
        lastDate: DateTime(DateTime.now().year, DateTime.now().month + 1, 0));
    if (v == null || !mounted) return;
    setState(() {
      sel = 5;
      if (first) {
        from = ymd(v);
        if (to.compareTo(from) < 0) to = from;
      } else {
        to = ymd(v);
        if (from.compareTo(to) > 0) from = to;
      }
    });
  }

  Widget _choice(int i, String t, String sub) => InkWell(
        onTap: () => setState(() {
          sel = i;
          if (i < 5) _set(i);
        }),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: i == 5 ? null : const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFE9EEF6)))),
          child: Row(children: [
            Icon(sel == i ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                size: 25, color: sel == i ? C.v : const Color(0xFF94A3B8)),
            const SizedBox(width: 13),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600, color: C.nv)),
                Text(sub, style: const TextStyle(fontSize: 13.5, color: Color(0xFF475569))),
              ]),
            ),
          ]),
        ),
      );

  Widget _date(String l, String v, bool first) => Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => _day(first),
          child: InputDecorator(
            decoration: InputDecoration(labelText: l, suffixIcon: const Icon(Icons.calendar_month_rounded, color: C.nv, size: 21)),
            child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(fmtD(v), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: C.ink))),
          ),
        ),
      );

  Widget _row(String l, String v, {bool last = false}) => Container(
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: last ? null : const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFE9EEF6)))),
        child: Row(children: [
          Expanded(child: Text(l, style: const TextStyle(fontSize: 15, color: Color(0xFF334155)))),
          Text(v, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: C.nv)),
        ]),
      );

  void _need(VoidCallback go) => _list.isEmpty ? toast(context, 'No bills in this period') : go();

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Store.i,
        builder: (context, _) {
          final l = _list;
          double sum(double Function(Totals) f) => l.fold(0.0, (s, b) => s + f(b.t));
          return Scaffold(
            backgroundColor: const Color(0xFFF6F8FD),
            appBar: blueBar('Shop statement'),
            body: ListView(padding: const EdgeInsets.fromLTRB(16, 18, 16, 24), children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
                decoration: softBox(),
                child: Material(
                  color: Colors.transparent,
                  child: Column(children: [
                    _choice(0, 'This month', _span(_range(0))),
                    _choice(1, 'Last month', _span(_range(1))),
                    _choice(2, 'Last 3 months', _span(_range(2))),
                    _choice(3, 'Last 6 months', _span(_range(3))),
                    _choice(4, 'Last 1 year', _span(_range(4))),
                    _choice(5, 'Custom date', 'Choose from and to'),
                  ]),
                ),
              ),
              if (sel == 5) ...[
                const SizedBox(height: 22),
                Row(children: [_date('From', from, true), const SizedBox(width: 12), _date('To', to, false)]),
              ],
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                decoration: softBox(),
                child: Column(children: [
                  _row('Total bills', '${l.length}'),
                  _row('Work amount', inrC(sum((t) => t.sub))),
                  _row('GST', inrC(sum((t) => t.gst)), last: true),
                ]),
              ),
            ]),
            bottomNavigationBar: Builder(
              builder: (c) => submitBar(
                c,
                Column(mainAxisSize: MainAxisSize.min, children: [
                  Row(children: [
                    const Text('Total bill amount', style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700, color: C.nv)),
                    const SizedBox(width: 10),
                    
                    Expanded(
                        child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerRight,
                            child: Text(inrC(sum((t) => t.grand)),
                                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: C.nv)))),
                  ]),
                  const SizedBox(height: 12),
                  Row(children: [
                    Expanded(
                        child: _pdfBtn(const Icon(Icons.download_rounded, size: 21), 'Download PDF', C.nv, () => _need(() => _keep(jpg: false)))),
                    const SizedBox(width: 10),
                    Expanded(
                        child: _pdfBtn(Image.asset('assets/img/wa_white.png', width: 21, height: 21), 'WhatsApp', const Color(0xFF15803D),
                            () => _need(() => _run('WhatsApp', () async => _toWhatsApp(await _file(false, '')))))),
                  ]),
                ]),
              ),
            ),
          );
        },
      );
}

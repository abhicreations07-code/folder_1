part of 'editor.dart';

/* ---------------- ESTIMATE FOR THE MUNICIPALITY ---------------- */

/// An older entry has only a name and an amount: it becomes one line.
Map<String, dynamic> _asEstimate(Map<String, dynamic>? old, String sec) {
  final e = <String, dynamic>{'sec': sec, 'd': todayStr(), 'st': cStates[0], ...?old};
  if (old == null) {
    e['items'] = [<String, dynamic>{}];
    e['gst'] = '5';
  } else if (estItems(e).isEmpty) {
    e['items'] = [
      {'d': e['name'] ?? '', 'r': '${e['amt'] ?? ''}'}
    ];
    e['gst'] = '0';
  }
  e['items'] = [for (final x in estItems(e)) Map<String, dynamic>.from(x)];
  return e;
}

String _money(double v) => v == v.roundToDouble() ? inrC(v) : '${inrC(v.truncateToDouble())}.${v.toStringAsFixed(2).split('.').last}';

/// A new estimate, or changing one: everything that stands on the paper can be typed here.
class EstimatePage extends StatefulWidget {
  final Map<String, dynamic>? old;
  final String sec; // '' : the category is chosen on the page
  const EstimatePage({super.key, this.old, this.sec = ''});
  @override
  State<EstimatePage> createState() => _EstimatePageState();
}

class _Line {
  final Map<String, dynamic> was;
  final TextEditingController d, a, q, l, w, r;
  _Line(this.was)
      : d = TextEditingController(text: '${was['d'] ?? ''}'),
        a = TextEditingController(text: '${was['a'] ?? '1'}'),
        q = TextEditingController(text: '${was['q'] ?? '1'}'),
        l = TextEditingController(text: '${was['l'] ?? ''}'),
        w = TextEditingController(text: '${was['w'] ?? ''}'),
        r = TextEditingController(text: '${was['r'] ?? ''}');
  Map<String, dynamic> get map => {'d': d.text.trim(), 'a': a.text.trim(), 'q': q.text.trim(), 'l': l.text.trim(), 'w': w.text.trim(), 'r': r.text.trim()};
  bool get empty => d.text.trim().isEmpty && r.text.trim().isEmpty && l.text.trim().isEmpty && w.text.trim().isEmpty;
  void dispose() {
    for (final c in [d, a, q, l, w, r]) {
      c.dispose();
    }
  }
}

class _EstimatePageState extends State<EstimatePage> {
  late final e = _asEstimate(widget.old, widget.sec);
  late final lines = [for (final x in estItems(e)) _Line(Map<String, dynamic>.from(x))];
  late final _c = {
    for (final (k, d) in [
      ('name', ''), ('gst', '5'), ('note', ''), //
      ('town', 'KAVALI MUNICIPALITY'), ('title', 'DETAILED CUM ABSTRACT ESTIMATE'), ('s1', 'Sanitary Inspector'), ('s2', 'Commissioner'),
    ])
      k: TextEditingController(text: '${e[k] ?? ''}'.isEmpty && !(k == 'gst' && e.containsKey('gst')) ? d : '${e[k]}')
  };
  bool dirty = false, form = false;

  @override
  void dispose() {
    for (final x in lines) {
      x.dispose();
    }
    for (final x in _c.values) {
      x.dispose();
    }
    super.dispose();
  }

  Map<String, dynamic> get now => {
        ...e,
        for (final x in _c.entries) x.key: x.value.text.trim(),
        'items': [for (final x in lines) if (!x.empty) x.map],
      };

  void _ch([_]) => setState(() => dirty = true);

  /// What is still missing, before it is saved or shown.
  bool _ok() {
    final m = '${e['sec']}'.isEmpty
        ? 'Choose the category'
        : _c['name']!.text.trim().isEmpty
            ? 'Type the name of the work'
            : estItems(now).isEmpty
                ? 'Add an item'
                : null;
    if (m != null) toast(context, m);
    return m == null;
  }

  Future<Map<String, dynamic>?> _save() async {
    FocusScope.of(context).unfocus();
    if (!_ok()) return null;
    final v = now;
    v['id'] = e['id'] ??= 'c${DateTime.now().microsecondsSinceEpoch}';
    v['amt'] = plain(estTotal(v));
    await bz.put('cbill', v);
    if (mounted) setState(() => dirty = false);
    return v;
  }

  Widget _f(TextEditingController c, String l, {bool num = false, bool words = false, int lines = 1, String? hint}) => TextField(
        controller: c,
        onChanged: _ch,
        minLines: 1,
        maxLines: lines,
        style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w500, color: C.ink),
        keyboardType: num ? const TextInputType.numberWithOptions(decimal: true) : (lines > 1 ? TextInputType.multiline : null),
        textCapitalization: words ? TextCapitalization.sentences : TextCapitalization.none,
        inputFormatters: num ? [AmountFmt()] : null,
        decoration: InputDecoration(labelText: l, hintText: hint, contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13)),
      );

  Widget _date(String l, String k, {bool clear = true}) {
    final v = '${e[k] ?? ''}';
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () async {
        FocusScope.of(context).unfocus();
        final x = await showDatePicker(context: context, initialDate: v.isEmpty ? DateTime.now() : parseYmd(v), firstDate: DateTime(2015), lastDate: DateTime(2040));
        if (x != null && mounted) {
          setState(() {
            e[k] = ymd(x);
            dirty = true;
          });
        }
      },
      child: InputDecorator(
        isEmpty: v.isEmpty,
        decoration: InputDecoration(
          labelText: l,
          contentPadding: const EdgeInsets.fromLTRB(12, 13, 0, 13),
          suffixIconConstraints: const BoxConstraints(minWidth: 38, minHeight: 38),
          suffixIcon: v.isNotEmpty && clear
              ? GestureDetector(
                  onTap: () => setState(() {
                        e[k] = '';
                        dirty = true;
                      }),
                  child: const Icon(Icons.close_rounded, size: 19, color: Color(0xFF64748B)))
              : const Icon(Icons.calendar_month_rounded, size: 20, color: C.nv),
        ),
        child: Text(v.isEmpty ? '' : fmtD(v), style: const TextStyle(fontSize: 15, color: C.ink)),
      ),
    );
  }

  Widget _drop(String l, String v, List<String> list, ValueChanged<String> on, {List<String>? names}) => InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () async {
          FocusScope.of(context).unfocus();
          final x = await pickSheet(context, l, list, v, labels: names);
          if (x != null && mounted) {
            on(x);
            _ch();
          }
        },
        child: InputDecorator(
          isEmpty: v.isEmpty,
          decoration: InputDecoration(labelText: l, suffixIcon: const Icon(Icons.keyboard_arrow_down_rounded, color: C.nv, size: 26)),
          child: Text(v.isEmpty ? '' : names == null ? v : names[list.indexOf(v)], maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w500, color: C.ink)),
        ),
      );

  Widget _box(List<Widget> l) => Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: homeBox,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: l));

  Widget _item(int i) {
    final x = lines[i];
    return _box([
      Row(children: [
        Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: const BoxDecoration(color: Color(0xFFE4EDFD), shape: BoxShape.circle),
            child: Text('${i + 1}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Color(0xFF163A9E)))),
        const SizedBox(width: 10),
        const Expanded(child: Text('Item', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: C.ink))),
        Text(inrC(estAmt(x.map)), style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700, color: C.ink)),
        if (lines.length > 1)
          IconButton(
              tooltip: 'Remove item',
              visualDensity: VisualDensity.compact,
              onPressed: () {
                setState(() {
                  lines.remove(x);
                  dirty = true;
                });
                WidgetsBinding.instance.addPostFrameCallback((_) => x.dispose());
              },
              icon: const Icon(Icons.delete_outline_rounded, size: 21, color: C.red)),
      ]),
      const SizedBox(height: 11),
      _f(x.d, 'Description of work', words: true, lines: 4),
      const SizedBox(height: 11),
      Row(children: [
        Expanded(child: _f(x.a, 'No', num: true)),
        const Padding(padding: EdgeInsets.symmetric(horizontal: 7), child: Text('x', style: TextStyle(fontSize: 16, color: C.ink))),
        Expanded(child: _f(x.q, 'Qty', num: true)),
        const SizedBox(width: 10),
        Expanded(child: _f(x.l, 'L (ft)')),
        const SizedBox(width: 10),
        Expanded(child: _f(x.w, 'W (ft)')),
      ]),
      const SizedBox(height: 11),
      _f(x.r, 'Est. Cost of one (₹)', num: true),
    ]);
  }

  Widget _sum(String l, String v, {bool big = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Expanded(child: Text(l, style: TextStyle(fontSize: big ? 16 : 14.5, fontWeight: big ? FontWeight.w700 : FontWeight.w500, color: C.ink))),
          Text(v, style: TextStyle(fontSize: big ? 21 : 15.5, fontWeight: FontWeight.w700, color: big ? const Color(0xFF0F2A78) : C.ink)),
        ]),
      );

  Future<void> _leave() async {
    final v = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Save this bill?'),
        content: const Text('What you typed is not saved yet.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('No', style: TextStyle(color: C.red))),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Save')),
        ],
      ),
    );
    if (v == null || !mounted) return;
    if (v && await _save() == null) return;
    if (!mounted) return;
    setState(() => dirty = false);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.pop(context);
    });
  }

  @override
  Widget build(BuildContext context) {
    final v = now, keys = [for (final s in cSecs) s.key];
    return PopScope(
      canPop: !dirty,
      onPopInvokedWithResult: (did, _) {
        if (!did) _leave();
      },
      child: Scaffold(
        backgroundColor: C.bg,
        appBar: AppBar(
          flexibleSpace: const UnderBar(),title: Text(widget.old == null ? 'New Estimate' : 'Edit Estimate', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: Colors.white)),
          backgroundColor: const Color(0xFF0F2A78),
          foregroundColor: Colors.white,
          titleSpacing: 0,
          elevation: 0,
        ),
        body: ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 24), children: [
          _box([
            _drop('Category', '${e['sec']}', keys, (x) => e['sec'] = x, names: [for (final s in cSecs) s.name]),
            const SizedBox(height: 12),
            _f(_c['name']!, 'Name of the Work', words: true, lines: 5),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: _date('From', 'from')),
              const SizedBox(width: 10),
              Expanded(child: _date('To', 'to')),
            ]),
          ]),
          for (var i = 0; i < lines.length; i++) KeyedSubtree(key: ObjectKey(lines[i]), child: _item(i)),
          SizedBox(
            height: 48,
            child: TextButton.icon(
              style: TextButton.styleFrom(
                  backgroundColor: const Color(0xFFE4EDFD), foregroundColor: const Color(0xFF163A9E), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
              onPressed: () => setState(() {
                lines.add(_Line({}));
                dirty = true;
              }),
              icon: const Icon(Icons.add_rounded, size: 21),
              label: const Text('Add item', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
            ),
          ),
          const SizedBox(height: 12),
          _box([
            _sum('Sub - Total', inrC(estSub(v))),
            Row(children: [
              const Text('GST', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500, color: C.ink)),
              const SizedBox(width: 12),
              SizedBox(width: 74, child: _f(_c['gst']!, '%', num: true)),
              const Spacer(),
              Text(_money(estGst(v)), style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: C.ink)),
            ]),
            const Divider(height: 20, color: C.line),
            _sum('Total Amount', _money(estTotal(v)), big: true),
          ]),
          _box([
            Row(children: [
              Expanded(child: _date('Bill date', 'd', clear: false)),
              const SizedBox(width: 10),
              Expanded(child: _drop('Work status', '${e['ws'] ?? 'Pending'}', const ['Pending', 'Completed'], (x) => e['ws'] = x)),
            ]),
            const SizedBox(height: 12),
            _drop('Bill status', '${e['st']}', cStates, (x) => e['st'] = x),
            // these are for the shop only, never on the paper
            const Padding(
                padding: EdgeInsets.fromLTRB(2, 7, 2, 0), child: Text('Shown only in the app, not on the PDF', style: TextStyle(fontSize: 12.5, color: Color(0xFF475569)))),
            const SizedBox(height: 12),
            _f(_c['note']!, 'Notes', words: true, lines: 3),
          ]),
          // the words of the form itself
          _box([
            InkWell(
              onTap: () => setState(() => form = !form),
              child: Row(children: [
                const Expanded(child: Text('Heading and signatures', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: C.ink))),
                AnimatedRotation(turns: form ? .5 : 0, duration: const Duration(milliseconds: 200), child: const Icon(Icons.keyboard_arrow_down_rounded, size: 27, color: C.nv)),
              ]),
            ),
            if (form) ...[
              for (final (k, l) in [('town', 'Heading'), ('title', 'Second heading'), ('s1', 'Left signature'), ('s2', 'Right signature')]) ...[
                const SizedBox(height: 12),
                _f(_c[k]!, l, lines: 2),
              ],
            ],
          ]),
          if (widget.old != null)
            TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: C.red, minimumSize: const Size(double.infinity, 48)),
              icon: const Icon(Icons.delete_outline_rounded, size: 20),
              label: const Text('Delete this bill'),
              onPressed: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (x) => AlertDialog(
                    title: const Text('Delete this bill?'),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(x, true), child: const Text('Yes', style: TextStyle(color: C.red))),
                      FilledButton(onPressed: () => Navigator.pop(x, false), child: const Text('No')),
                    ],
                  ),
                );
                if (ok != true || !mounted) return;
                await bz.remove('cbill', widget.old!);
                if (!mounted) return;
                setState(() => dirty = false);
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) Navigator.pop(context, 'gone');
                });
              },
            ),
        ]),
        bottomNavigationBar: Builder(
          builder: (c) => submitBar(
            c,
            Row(children: [
              Expanded(
                child: PrimaryBtn('PDF View', color: const Color(0xFF163A9E), onTap: () {
                  FocusScope.of(context).unfocus();
                  if (_ok()) Navigator.push(context, MaterialPageRoute(builder: (_) => EstimateView(now, look: true)));
                }),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: PrimaryBtn('Save', color: C.save, onTap: () async {
                  final nav = Navigator.of(context);
                  final x = await _save();
                  if (x == null || !mounted) return;
                  donePop(context, 'Bill saved');
                  // the finished bill is shown as it is printed
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (widget.old == null) {
                      nav.pushReplacement(MaterialPageRoute(builder: (_) => EstimateView(x)));
                    } else {
                      nav.pop(x);
                    }
                  });
                }),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// The estimate as it is printed on A4, with download, print and WhatsApp.
class EstimateView extends StatefulWidget {
  final Map<String, dynamic> e;
  final bool look; // only a look while it is being typed
  const EstimateView(this.e, {super.key, this.look = false});
  @override
  State<EstimateView> createState() => _EstimateViewState();
}

class _EstimateViewState extends State<EstimateView> with _Sending<EstimateView> {
  late Map<String, dynamic> e = _asEstimate(widget.e, '${widget.e['sec'] ?? ''}');
  List<Uint8List>? pages;
  late int look = numOf(e['look'] ?? 1).round() == 2 ? 2 : 1; // which of the two looks
  bool bad = false;

  @override
  void initState() {
    super.initState();
    _make();
  }

  Future<void> _make() async {
    try {
      final pdf = await buildEstimatePdf(e, style: look), l = <Uint8List>[], was = look;
      await for (final p in Printing.raster(pdf, dpi: 200)) {
        l.add(await p.toPng());
      }
      if (mounted && was == look) setState(() => pages = l);
    } catch (_) {
      if (mounted) setState(() => bad = true);
    }
  }

  @override
  Future<Uint8List> _pdfOf(String kind) => buildEstimatePdf(e, style: look);
  /// The other look; a saved bill remembers it.
  void _pick(int i) {
    if (look == i + 1) return;
    setState(() {
      look = i + 1;
      pages = null;
      bad = false;
    });
    e['look'] = look;
    if (!widget.look) {
      final n = bz.of('cbill').where((y) => y['id'] == e['id']).firstOrNull;
      if (n != null) bz.put('cbill', {...n, 'look': look});
    }
    _make();
  }

  @override
  String _fileOf(String kind) {
    final n = '${e['name'] ?? ''}'.replaceAll(RegExp(r'[^A-Za-z0-9 ]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
    return 'Estimate-${n.isEmpty ? 'Bill' : n.substring(0, min(40, n.length)).trim()}.pdf'.replaceAll(' ', '-');
  }

  @override
  Future<String?> _askKind(String what) async {
    if (what == 'Download JPG' && (pages?.length ?? 1) > 1) {
      toast(context, 'This bill has ${pages!.length} pages. Use Download PDF.');
      return null;
    }
    return '';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFFE6ECF6),
        appBar: AppBar(
          flexibleSpace: const UnderBar(),title: const Text('Estimate', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: Colors.white)),
          backgroundColor: const Color(0xFF0F2A78),
          foregroundColor: Colors.white,
          titleSpacing: 0,
          elevation: 0,
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: TextButton.icon(
                style: TextButton.styleFrom(backgroundColor: Colors.white, foregroundColor: const Color(0xFF163A9E), padding: const EdgeInsets.symmetric(horizontal: 14)),
                onPressed: () async {
                  if (widget.look) return Navigator.pop(context);
                  final x = await Navigator.push<Object?>(context, MaterialPageRoute(builder: (_) => EstimatePage(old: e)));
                  if (!context.mounted) return;
                  if (x == 'gone') return Navigator.pop(context);
                  final n = bz.of('cbill').where((y) => y['id'] == e['id']).firstOrNull;
                  if (n == null) return;
                  setState(() {
                    e = _asEstimate(n, '${n['sec'] ?? ''}');
                    pages = null;
                  });
                  _make();
                },
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: const Text('Edit', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600)),
              ),
            ),
          ],
        ),
        body: Column(children: [
          Padding(padding: const EdgeInsets.fromLTRB(12, 12, 12, 0), child: Segments(const ['Model 1', 'Model 2'], look - 1, _pick)),
          Expanded(
            child: bad
            ? const Center(child: Text('Could not show the bill. Try again.', style: TextStyle(color: C.ink)))
            : pages == null
                ? const Center(child: CircularProgressIndicator(color: C.nv))
                : InteractiveViewer(
                    maxScale: 5,
                    child: ListView(padding: const EdgeInsets.all(12), children: [
                      for (final p in pages!)
                        Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            decoration: const BoxDecoration(color: Colors.white, boxShadow: [BoxShadow(color: Color(0x290B2A6B), blurRadius: 14, offset: Offset(0, 4))]),
                            child: Image.memory(p, fit: BoxFit.fitWidth, filterQuality: FilterQuality.medium)),
                    ]),
                  ),
          ),
        ]),
        bottomNavigationBar: _sendBar(),
      );
}

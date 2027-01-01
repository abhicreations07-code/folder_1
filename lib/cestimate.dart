part of 'editor.dart';

/* ---------------- ESTIMATE FOR THE MUNICIPALITY ---------------- */

/// An older entry has only a name and an amount: it becomes one line.
Map<String, dynamic> _asEstimate(Map<String, dynamic>? old, String sec) {
  final e = <String, dynamic>{'sec': sec, 'd': todayStr(), 'st': cStates[0], ...?old};
  if (old == null) {
    e['items'] = [<String, dynamic>{}];
    e['gst'] = '5';
    e['wg'] = '0'; // the C Bill has the value of the work, as in the office's papers
    // what stays the same from work to work is taken from the last one
    final last = bz.of('cbill').firstOrNull;
    e['who'] = '${last?['who'] ?? ''}'.isEmpty ? 'P. Nagaraju, Proprietor of M/s Maniraj Flex Printing' : last!['who'];
  } else if (estItems(e).isEmpty) {
    e['items'] = [
      {'d': e['name'] ?? '', 'r': '${e['amt'] ?? ''}'}
    ];
    e['gst'] = '0';
  }
  e['items'] = [for (final x in estItems(e)) Map<String, dynamic>.from(x)];
  return cKeepOrder(e);
}

String _money(double v) => v == v.roundToDouble() ? inrC(v) : '${inrC(v.truncateToDouble())}.${v.toStringAsFixed(2).split('.').last}';

/// A new estimate, or changing one: everything that stands on the paper can be typed here.
class EstimatePage extends StatefulWidget {
  final Map<String, dynamic>? old;
  final String sec; // '' : the category is chosen on the page
  final String at; // the box that is open from the start: 'cb' or 'te'
  const EstimatePage({super.key, this.old, this.sec = '', this.at = ''});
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

/// Who signs the estimate of a category on the left.
String _sign(String sec) => sec == 'town' ? 'Town Planning Officer' : 'Sanitary Inspector';

class _EstimatePageState extends State<EstimatePage> {
  late final e = _asEstimate(widget.old, widget.sec);
  late final lines = [for (final x in estItems(e)) _Line(Map<String, dynamic>.from(x))];
  late final _c = {
    for (final (k, d) in [
      ('name', ''), ('gst', '5'), ('note', ''), //
      ('town', 'KAVALI MUNICIPALITY'), ('title', 'DETAILED CUM ABSTRACT ESTIMATE'), ('s1', _sign('${e['sec']}')), ('s2', 'Commissioner'),
      for (final k in ['tw', 'w1', 'w2', 'roc', 'ev', 'f1a', 'f2', 'f2a', 'bn', 'who', 'c72', 'wt', 'pan', 'cert']) (k, ''),
      ('it', '1'), ('f1', cFirm),
    ])
      k: TextEditingController(
          text: k == 'roc' && _town
              ? _rocBare('${e[k] ?? ''}')
              : '${e[k] ?? ''}'.isEmpty && !((k == 'gst' || k == 'it') && e.containsKey(k))
                  ? d
                  : '${e[k]}')
  };
  // Town Planning: "/2027/G1" stands fixed after the box, only the number is typed
  bool get _town => '${e['sec']}' == 'town';
  int get _rocYear {
    final had = RegExp(r'/\s*(\d{4})\s*/\s*g\s*1\s*$', caseSensitive: false).firstMatch('${e['roc'] ?? ''}');
    return int.tryParse('${e['rocY'] ?? ''}') ?? int.tryParse(had?.group(1) ?? '') ?? DateTime.now().year;
  }

  String get _rocTail => '/$_rocYear/G1';

  static String _rocBare(String s) => s
      .trim()
      .replaceFirst(RegExp(r'^(roc|r\.o\.c)\.?\s*(no\.?)?\s*[:.-]?\s*', caseSensitive: false), '')
      .replaceFirst(RegExp(r'/\s*\d{4}\s*/\s*g\s*1\s*$', caseSensitive: false), '')
      .trim();

  /// The ROC as it goes on the papers: capitals, no extra spaces, the fixed end in Town Planning.
  String get _roc {
    var t = _rocBare(_c['roc']!.text).replaceAll(RegExp(r'\s+'), ' ').toUpperCase();
    if (t.isEmpty) return '';
    return _town ? '$t$_rocTail' : t;
  }

  /// The number typed, and right after it the year to choose and /G1.
  Widget _rocTown() => InputDecorator(
        decoration: const InputDecoration(labelText: 'ROC No.', contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 6)),
        child: Row(children: [
          IntrinsicWidth(
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 44),
              child: TextField(
                controller: _c['roc'],
                onChanged: _ch,
                textCapitalization: TextCapitalization.characters,
                style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: C.ink),
                decoration: const InputDecoration.collapsed(hintText: '1390'),
              ),
            ),
          ),
          PopupMenuButton<int>(
            tooltip: 'Year',
            onSelected: (y) => setState(() {
              e['rocY'] = '$y';
              dirty = true;
            }),
            itemBuilder: (_) => [
              for (var y = DateTime.now().year + 1; y >= DateTime.now().year - 3; y--) PopupMenuItem(value: y, child: Text('$y', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
            ],
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 9),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text('/$_rocYear', style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: C.nv, decoration: TextDecoration.underline)),
                const Icon(Icons.arrow_drop_down_rounded, size: 22, color: C.nv),
              ]),
            ),
          ),
          const Text('/G1', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: C.ink)),
        ]),
      );

  // the references, one box for each
  late var sk = _refs('${e['ref'] ?? ''}');
  late var nk = _refs('${e['nk'] ?? cCopies('${e['sec']}')}'); // copies of the work order
  final _gone = <TextEditingController>[];
  List<TextEditingController> _refs(String s) => [
        for (final x in s.split('\n')) TextEditingController(text: x.trim().replaceFirst(RegExp(r'^\d+[.)]\s+'), '')),
      ];
  String _join(List<TextEditingController> l) => [for (final x in l) x.text.replaceAll('\n', ' ').trim()].where((x) => x.isNotEmpty).join('\n');
  String get refs => _join(sk);
  void _setRefs(String s) {
    _gone.addAll(sk);
    sk = _refs(s);
  }

  bool dirty = false, own = false;
  int tab = 0; // Bill details, PDF view
  late bool wards = '${e['w2'] ?? ''}'.trim().isNotEmpty; // from one ward to another
  late bool one = '${e['from'] ?? ''}'.isNotEmpty && '${e['to'] ?? ''}'.isEmpty; // the work of a single day
  late final open = <String>{if (widget.at.isNotEmpty) widget.at}; // the boxes that are open

  @override
  void dispose() {
    for (final x in lines) {
      x.dispose();
    }
    for (final x in [..._c.values, ...sk, ...nk, ..._gone]) {
      x.dispose();
    }
    super.dispose();
  }

  Map<String, dynamic> get now => {
        ...e,
        for (final x in _c.entries) x.key: x.value.text.trim(),
        'roc': _roc,
        'ref': refs,
        'nk': _join(nk),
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
                : _c['tw']!.text.trim().isEmpty
                    ? 'Choose or type the subject'
                    : null;
    if (m != null) toast(context, m);
    return m == null;
  }

  Future<Map<String, dynamic>?> _save() async {
    FocusScope.of(context).unfocus();
    if (!_ok()) return null;
    final v = now;
    v['id'] = e['id'] ??= 'c${DateTime.now().microsecondsSinceEpoch}';
    v['amt'] = plain(cBase(v));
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
        // the office's papers only on working days: Sundays, second Saturdays and AP holidays are greyed out
        final paper = k != 'from' && k != 'to';
        var start = v.isEmpty ? DateTime.now() : parseYmd(v);
        if ((k == 'qd' || k == 'f2d') && '${e['nd'] ?? ''}'.isNotEmpty && !start.isAfter(parseYmd('${e['nd']}'))) start = parseYmd('${e['nd']}').add(const Duration(days: 1));
        if (paper) {
          while (apOff(start)) {
            start = start.add(const Duration(days: 1));
          }
        }
        final x = await showDatePicker(
            context: context,
            initialDate: start,
            firstDate: (k == 'qd' || k == 'f2d') && '${e['nd'] ?? ''}'.isNotEmpty ? parseYmd('${e['nd']}').add(const Duration(days: 1)) : DateTime(2015),
            lastDate: DateTime(2040),
            selectableDayPredicate: paper ? (d) => !apOff(d) : null,
            helpText: paper ? 'Holidays are greyed out' : null);
        if (x != null && mounted) {
          setState(() {
            e[k] = ymd(x);
            dirty = true;
            // as in the office's papers: the work starts on this day, the papers come before it,
            // each on a working day (no Sunday, second Saturday or AP general holiday)
            if (k == 'from') {
              // back from the work, one working day each: work order, quotations received, vendor 2 (last date), vendor 1, note file / notice
              final wd = _workBefore(x), od = _workBefore(wd), ld = _workBefore(od), qd = _workBefore(ld), nd = _workBefore(qd);
              e['wd'] = ymd(wd);
              e['od'] = ymd(od);
              e['ld'] = ymd(ld);
              e['f2d'] = ymd(ld);
              e['qd'] = ymd(qd);
              e['nd'] = ymd(nd);
              e['nfd'] = ymd(nd);
            }
            // our bill and the C Bill come on the working day after the work ends
            if ((k == 'from' || k == 'to') && ('${e['d'] ?? ''}'.isEmpty || e['dAuto'] == '1' || (widget.old == null && e['dAuto'] == null))) {
              final end = '${e['to'] ?? ''}'.isNotEmpty ? parseYmd('${e['to']}') : x;
              e['d'] = ymd(_workAfter(end));
              e['dAuto'] = '1';
            }
            if (k == 'd') e['dAuto'] = '';
            if (k == 'nfd' || k == 'nd') {
              // the vendors' quotations come one working day after another from the quotation notice
              final qd = _workAfter(x), ld = _workAfter(qd), od = _workAfter(ld), wd = _workAfter(od);
              if (k == 'nfd') e['nd'] = ymd(x);
              e['qd'] = ymd(qd);
              e['f2d'] = ymd(ld);
              e['ld'] = ymd(ld);
              e['od'] = ymd(od);
              e['wd'] = ymd(wd);
            }
            cKeepOrder(e);
          });
          if (apOff(x) && k != 'from' && k != 'to') {
            toast(context, '${nice(ymd(x))} is ${apOffName(x)} — offices are closed');
          } else if (k == 'from' || k == 'nfd' || k == 'nd') {
            toast(context, 'Dates set on working days (Sundays, 2nd Saturdays, holidays skipped) — you can change them');
          }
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
              : null,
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
      decoration: homeBox.copyWith(border: Border.all(color: const Color(0xFFC9D5EA))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: l));

  /// A box that opens when its name is touched.
  Widget _more(String k, String name, String sub, List<Widget> l) => _box([
        InkWell(
          onTap: () => setState(() => open.contains(k) ? open.remove(k) : open.add(k)),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(name, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: C.ink)),
                if (sub.isNotEmpty) Text(sub, style: const TextStyle(fontSize: 12.5, height: 1.4, color: Color(0xFF475569))),
              ]),
            ),
            AnimatedRotation(turns: open.contains(k) ? .5 : 0, duration: const Duration(milliseconds: 200), child: const Icon(Icons.keyboard_arrow_down_rounded, size: 27, color: C.nv)),
          ]),
        ),
        if (open.contains(k))
          for (final x in l) Padding(padding: const EdgeInsets.only(top: 12), child: x),
      ]);

  String _nice(String k) => '${e[k] ?? ''}'.isEmpty ? 'date not set' : nice('${e[k]}');

  /// One paper of the office file: it opens when touched; what is typed here fills that paper.
  Future<void> _addPhoto(ImageSource from) async {
    try {
      final x = await ImagePicker().pickImage(source: from, maxWidth: 1600, imageQuality: 85);
      if (x == null) return;
      final d = Directory('${(await getApplicationDocumentsDirectory()).path}/cbill_photos');
      await d.create(recursive: true);
      final f = File('${d.path}/${DateTime.now().millisecondsSinceEpoch}.jpg');
      await f.writeAsBytes(await x.readAsBytes());
      if (!mounted) return;
      setState(() {
        e['photos'] = [...cPhotos(e), f.path].join('\n');
        dirty = true;
      });
    } catch (_) {
      if (mounted) toast(context, 'Could not add the photo');
    }
  }

  Widget _paper(String k, String name, int pdf, List<String> sub, List<Widget> l) => _more(k, name, '', [
        ...l,
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: () {
              FocusScope.of(context).unfocus();
              _CPaperPaneState._last = pdf;
              setState(() => tab = 1);
            },
            icon: const Icon(Icons.picture_as_pdf_outlined, size: 19),
            label: const Text('See it in the PDF', style: TextStyle(fontWeight: FontWeight.w600)),
          ),
        ),
      ]);

  /// The date of a suchika, picked on the calendar and written after it: "…, Dated: 11-08-2025."
  Future<void> _refDate(TextEditingController c) async {
    final m = RegExp(r'Dated:\s*(\d{1,2})[-./](\d{1,2})[-./](\d{4})').firstMatch(c.text);
    final was = m == null ? null : DateTime.tryParse('${m.group(3)}-${m.group(2)!.padLeft(2, '0')}-${m.group(1)!.padLeft(2, '0')}');
    final x = await showDatePicker(context: context, initialDate: was ?? DateTime.now(), firstDate: DateTime(2000), lastDate: DateTime(2100));
    if (x == null || !mounted) return;
    String two(int n) => n.toString().padLeft(2, '0');
    final d = 'Dated: ${two(x.day)}-${two(x.month)}-${x.year}.';
    var t = c.text.trim().replaceFirst(RegExp(r',?\s*Dated:\s*[\d./-]+\.?\s*$'), '').trim();
    t = t.replaceFirst(RegExp(r'[.,]$'), '');
    setState(() {
      c.text = t.isEmpty ? d : '$t, $d';
      dirty = true;
    });
  }

  /// One more line in a list.
  Widget _add(String s, List<TextEditingController> l) => SizedBox(
        height: 44,
        child: TextButton.icon(
          style: TextButton.styleFrom(
              backgroundColor: const Color(0xFFEFF5FF), foregroundColor: const Color(0xFF163A9E), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
          onPressed: () => setState(() {
            l.add(TextEditingController());
            dirty = true;
          }),
          icon: const Icon(Icons.add_rounded, size: 20),
          label: Text(s, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600)),
        ),
      );

  Widget _name(String s) => Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(s, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: C.ink)));

  Widget _two(Widget a, Widget b) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: a), const SizedBox(width: 10), Expanded(child: b)]);

  bool _same(String r) => [for (final x in _plain(r)) x].join('\n') == refs;
  Iterable<String> _plain(String s) => s.split('\n').map((x) => x.trim().replaceFirst(RegExp(r'^\d+[.)]\s+'), '')).where((x) => x.isNotEmpty);

  /// The Telugu words of the work: chosen from the list of its category, or typed.
  List<Widget> _topic() {
    final l = cTopics['${e['sec']}'] ?? const <CWork>[], now = _c['tw']!.text.trim();
    final i = l.indexWhere((x) => x.te == now);
    return [
      _drop('Subject (Telugu)', i >= 0 ? '$i' : now.isEmpty && !own ? '' : 'own', [for (var j = 0; j < l.length; j++) '$j', 'own'], (x) {
        final w = x == 'own' ? null : l[int.parse(x)];
        // the references belong to the work they came with
        if (l.any((y) => y.ref.isNotEmpty && _same(y.ref))) _setRefs('');
        if (w != null) {
          _c['tw']!.text = w.te;
          if (w.ref.isNotEmpty && refs.isEmpty) _setRefs(w.ref);
        } else if (i >= 0) {
          _c['tw']!.text = '';
        }
        own = w == null;
      }, names: [for (final x in l) x.name, 'Type my own']),
      if (own || now.isNotEmpty) ...[const SizedBox(height: 12), _f(_c['tw']!, 'Subject in Telugu', lines: 9)],
    ];
  }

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
        Expanded(child: _f(x.l, 'L ft')),
        const SizedBox(width: 10),
        Expanded(child: _f(x.w, 'W ft')),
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
        backgroundColor: const Color(0xFFFDFEFF),
        appBar: AppBar(
          flexibleSpace: const UnderBar(),title: Text(widget.old == null ? 'New C Bill' : 'Edit C Bill', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: Colors.white)),
          backgroundColor: const Color(0xFF0F2A78),
          foregroundColor: Colors.white,
          titleSpacing: 0,
          elevation: 0,
        ),
        body: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Segments(const ['Bill details', 'PDF view'], tab, (i) {
              FocusScope.of(context).unfocus();
              setState(() => tab = i);
            }),
          ),
          Expanded(
            child: tab == 1
                ? _CPaperPane(_asEstimate(v, '${v['sec'] ?? ''}'), key: ValueKey(jsonEncode(v)))
                : ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 24), children: [
          _box([
            _drop('Category', '${e['sec']}', keys, (x) {
              // the list of works belongs to the category
              if (e['sec'] != x && (cTopics['${e['sec']}'] ?? const <CWork>[]).any((w) => w.te == _c['tw']!.text.trim())) {
                if ((cTopics['${e['sec']}'] ?? const <CWork>[]).any((w) => w.ref.isNotEmpty && _same(w.ref))) _setRefs('');
                _c['tw']!.text = '';
              }
              if (_c['s1']!.text.trim() == _sign('${e['sec']}')) _c['s1']!.text = _sign(x);
              if (_join(nk) == cCopies('${e['sec']}')) {
                _gone.addAll(nk);
                nk = _refs(cCopies(x));
              }
              e['sec'] = x;
            }, names: [for (final s in cSecs) s.name]),
            const SizedBox(height: 12),
            if (_town) _rocTown() else _f(_c['roc']!, 'ROC No.', hint: 'ROC 1390/2027/A1'),
            const SizedBox(height: 12),
            _f(_c['name']!, 'Name of the Work', words: true, lines: 5),
            if ('${e['sec']}'.isNotEmpty) ...[const SizedBox(height: 12), ..._topic()],
            const SizedBox(height: 12),
            Segments(const ['Single ward', 'From - To wards'], wards ? 1 : 0, (i) => setState(() {
                  wards = i == 1;
                  if (!wards && _c['w2']!.text.isNotEmpty) {
                    _c['w2']!.clear();
                    dirty = true;
                  }
                })),
            const SizedBox(height: 12),
            if (wards) _two(_f(_c['w1']!, 'From ward', hint: '3'), _f(_c['w2']!, 'To ward', hint: '8')) else _f(_c['w1']!, 'Ward', hint: '12'),
          ]),
          _box([
            _name('Working dates'),
            Segments(const ['From - To', 'Single date'], one ? 1 : 0, (i) => setState(() {
                  one = i == 1;
                  if (one && '${e['to'] ?? ''}'.isNotEmpty) {
                    e['to'] = '';
                    dirty = true;
                  }
                })),
            const SizedBox(height: 12),
            if (one) _date('Work date', 'from') else _two(_date('Work from', 'from'), _date('To', 'to')),
            const SizedBox(height: 12),
            _two(_date('Note file date', 'nfd'), _date('Quotation notice date', 'nd')),
          ]),
          _box([
            _name('Items — size, quantity, rate'),
            for (var i = 0; i < lines.length; i++) KeyedSubtree(key: ObjectKey(lines[i]), child: _item(i)),
          SizedBox(
            height: 48,
            child: TextButton.icon(
              style: TextButton.styleFrom(
                  backgroundColor: const Color(0xFFEFF5FF),
                  foregroundColor: const Color(0xFF163A9E),
                  side: const BorderSide(color: Color(0xFF163A9E), width: 1.3),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
              onPressed: () => setState(() {
                lines.add(_Line({}));
                dirty = true;
              }),
              icon: const Icon(Icons.add_rounded, size: 21),
              label: const Text('Add item', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
            ),
          ),
          const SizedBox(height: 12),
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _sum('Sub - Total', inrC(estSub(v))),
            Row(children: [
              const Text('GST', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500, color: C.ink)),
              const SizedBox(width: 12),
              SizedBox(width: 74, child: _f(_c['gst']!, '%', num: true)),
              const Spacer(),
              Text(_money(estGst(v)), style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: C.ink)),
            ]),
            if (numOf(_c['gst']!.text) > 0) ...[
              _sum('SGST ${cHalf(numOf(_c['gst']!.text))}%', _money(cHalves(v).$1)),
              _sum('CGST ${cHalf(numOf(_c['gst']!.text))}%', _money(cHalves(v).$2)),
            ],
            const Divider(height: 20, color: C.line),
            _sum('Total bill value', _money(estTotal(v)), big: true),
          ]),
          ]),
          // everything below is filled from the work, the dates and the items above
          _box([
            _name('Filled by themselves'),
            for (final (l, k) in [
              ('Note file', 'nfd'),
              ('Quotation notice', 'nd'),
              ('Vendor 1 quotation', 'qd'),
              ('Vendor 2 quotation', 'f2d'),
              ('Last date for quotations', 'ld'),
              ('Quotations received · L1 approved', 'od'),
              ('Work order', 'wd'),
              ('Work', 'from'),
              ('Our bill / C Bill date', 'd'),
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: 7),
                child: Row(children: [
                  Expanded(child: Text(l, style: const TextStyle(fontSize: 14, color: Color(0xFF374151)))),
                  Text(k == 'from' && '${e['to'] ?? ''}'.isNotEmpty ? '${_nice('from')} – ${_nice('to')}' : _nice(k),
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: C.ink)),
                ]),
              ),
            const Divider(height: 18, color: C.line),
            _sum('Estimate value', _money(estTotal(v))),
            _sum('C Bill net', _money(cNet(v))),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: C.nv, minimumSize: const Size(0, 46), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                  onPressed: () => _savePdf(context, () => buildAllPapersPdf(_asEstimate(v, '${v['sec'] ?? ''}')), 'C-Bill-All-Papers'),
                  icon: const Icon(Icons.download_rounded, size: 19),
                  label: const FittedBox(child: Text('All papers PDF', style: TextStyle(fontWeight: FontWeight.w600))),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: const Color(0xFF15803D), minimumSize: const Size(0, 46), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                  onPressed: () => _savePdf(context, () => buildOfficeBillPdf(_asEstimate(v, '${v['sec'] ?? ''}')), 'Maniraj-Bill'),
                  icon: const Icon(Icons.download_rounded, size: 19),
                  label: const FittedBox(child: Text('Our bill PDF', style: TextStyle(fontWeight: FontWeight.w600))),
                ),
              ),
            ]),
          ]),
          _paper('p1', '1 · Note file (సమర్పితము)', 2, [_nice('nfd'), 'సూచికలు, estimate value'], [
            for (var i = 0; i < sk.length; i++) ...[
              Padding(
                key: ObjectKey(sk[i]),
                padding: const EdgeInsets.only(bottom: 11),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: _f(sk[i], i == 0 ? 'Suchika 1 (GO / Memo No.)' : 'Suchika ${i + 2}', lines: 4)),
                  IconButton(
                      tooltip: 'Add its date',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _refDate(sk[i]),
                      icon: const Icon(Icons.calendar_month_rounded, size: 22, color: C.nv)),
                  if (sk.length > 1)
                    IconButton(
                        tooltip: 'Remove suchika',
                        visualDensity: VisualDensity.compact,
                        onPressed: () => setState(() {
                              _gone.add(sk.removeAt(i));
                              dirty = true;
                            }),
                        icon: const Icon(Icons.delete_outline_rounded, size: 21, color: C.red)),
                ]),
              ),
            ],
            _add('Add suchika', sk),
            const SizedBox(height: 12),
            // page 1: "పురపాలక సంఘ ___ నిధుల నుండి ఖర్చు చేయుటకు"
            () {
              const fixed = ['సాధారణ', 'ప్రత్యేక', '15వ ఆర్థిక సంఘ'];
              final cur = '${e['fund'] ?? ''}'.isEmpty ? 'సాధారణ' : '${e['fund']}';
              final own = !fixed.contains(cur);
              return _drop('Fund (నిధులు)', cur, [...fixed, if (own) cur, '+'], (x) {
                if (x != '+') {
                  e['fund'] = x;
                  return;
                }
                final t = TextEditingController(text: own ? cur : '');
                showDialog<String>(
                  context: context,
                  builder: (d) => AlertDialog(
                    title: const Text('Type the fund'),
                    content: TextField(
                        controller: t,
                        autofocus: true,
                        decoration: const InputDecoration(hintText: 'e.g. మున్సిపల్ సాధారణ / SFC', helperText: 'PDF: పురపాలక సంఘ ___ నిధుల నుండి')),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')),
                      FilledButton(onPressed: () => Navigator.pop(d, t.text.trim()), child: const Text('OK')),
                    ],
                  ),
                ).then((v) {
                  if (v != null && v.isNotEmpty && mounted) {
                    setState(() {
                      e['fund'] = v;
                      dirty = true;
                    });
                  }
                });
              }, names: [
                'Municipal general funds (సాధారణ)',
                'Municipal special funds (ప్రత్యేక)',
                '15th Finance Commission funds',
                if (own) cur,
                '+ Type your own',
              ]);
            }(),
            const SizedBox(height: 12),
            // on the paper its suchika 2 is the commissioner's word of this day
            _date('Note file date (సమర్పితము, page 1)', 'nfd'),
            const SizedBox(height: 12),
            _f(_c['ev']!, 'Estimate value (lakhs)', num: true, hint: '0.95'),
                    ]),
          _paper('p3', '2 · Quotation notice (కొటేషన్ నోటీసు)', 2, [_nice('nd'), 'last date ${_nice('ld')}'], [
            _date('Quotation notice date', 'nd'),
            const SizedBox(height: 12),
            _date('Last date for quotations', 'ld'),
                    ]),
          _paper('p2', '3 · Quotations (Vendor 1, Vendor 2)', 2, [_nice('od'), '${_c['f1']!.text.trim().isEmpty ? 'Vendor 1' : _c['f1']!.text.trim().split('\n').first}'], [
            _date('Quotations received date (page 2)', 'od'),
            for (final (i, d) in [(1, 'qd'), (2, 'f2d')])
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(i == 1 ? 'Vendor 1 (our shop)' : 'Vendor $i', style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: C.nv)),
              const SizedBox(height: 10),
              _f(_c['f$i']!, 'Vendor name $i', lines: 2),
              const SizedBox(height: 12),
              _two(_f(_c['f${i}a']!, 'Value (₹)', num: true, hint: i == 1 ? inrC(cBase(v)) : null), _date('Quotation date', d)),
              if (i == 2 && cNotLowest(v))
                const Padding(
                    padding: EdgeInsets.only(top: 10),
                    child: Text('Another vendor is not higher than ours, but page 2 says ours is the lowest (L1).', style: TextStyle(fontSize: 13, height: 1.4, fontWeight: FontWeight.w600, color: C.red))),
              const SizedBox(height: 14),
            ]),
          ]),
          _paper('p4', '4 · Work order (పని ఉత్తర్వులు)', 2, [_nice('wd'), 'to and copies'], [
            _date('Work order date', 'wd'),
            const SizedBox(height: 12),
            _f(_c['wt']!, 'To', lines: 3, hint: cTo(v)),
            const SizedBox(height: 12),
            for (var i = 0; i < nk.length; i++)
              Padding(
                key: ObjectKey(nk[i]),
                padding: const EdgeInsets.only(bottom: 11),
                child: Row(children: [
                  Expanded(child: _f(nk[i], 'Copy ${i + 1} (నకలు)', lines: 3)),
                  IconButton(
                      tooltip: 'Remove copy',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => setState(() {
                            _gone.add(nk.removeAt(i));
                            dirty = true;
                          }),
                      icon: const Icon(Icons.delete_outline_rounded, size: 21, color: C.red)),
                ]),
              ),
            _add('Add copy', nk),
                    ]),
          _paper('p6', '5 · C Bill (Form 72)', 1, [_nice('d'), _money(cNet(v))], [
            _two(_f(_c['bn']!, 'Work bill No.'), _date('Bill date', 'd', clear: false)),
            const SizedBox(height: 14),
            const Text('C Bill amount', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500, color: C.ink)),
            const SizedBox(height: 8),
            Segments(const ['Without GST', 'With GST'], '${e['wg'] ?? '1'}' == '1' ? 1 : 0, (i) => setState(() {
                  e['wg'] = '$i';
                  dirty = true;
                })),
            const SizedBox(height: 8),
            _sum('C Bill', _money(cBase(v))),
            _sum('IT ${pct(_c['it']!.text)}%', '- ${_money(cIt(v))}'),
            _sum('Net amount', _money(cNet(v)), big: true),
                      const SizedBox(height: 6),
            _f(_c['it']!, 'IT %', num: true),
            const SizedBox(height: 12),
            _f(_c['who']!, 'Payable to', words: true, lines: 2),
            const SizedBox(height: 12),
            _f(_c['c72']!, 'Description', hint: 'Empty: made by itself', words: true, lines: 6),
          ]),
          _paper('p7', '6 · Work photos & certificate', 6, const [], [
            const Text('Before / after photos (last pages of All papers)', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500, color: C.ink)),
            const SizedBox(height: 10),
            Wrap(spacing: 10, runSpacing: 10, children: [
              for (final p in cPhotos(e))
                Stack(children: [
                  ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: kIsWeb ? const SizedBox(width: 96, height: 96) : Image.file(File(p), width: 96, height: 96, fit: BoxFit.cover)),
                  Positioned(
                    right: 2,
                    top: 2,
                    child: GestureDetector(
                      onTap: () => setState(() {
                        e['photos'] = cPhotos(e).where((x) => x != p).join('\n');
                        dirty = true;
                      }),
                      child: Container(
                          decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                          padding: const EdgeInsets.all(3),
                          child: const Icon(Icons.close_rounded, size: 17, color: C.red)),
                    ),
                  ),
                ]),
              for (final (icon, from) in [(Icons.photo_camera_outlined, ImageSource.camera), (Icons.photo_library_outlined, ImageSource.gallery)])
                InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => _addPhoto(from),
                  child: Container(
                    width: 96,
                    height: 96,
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), border: Border.all(color: const Color(0xFFCBD3E0), width: 1.2)),
                    child: Icon(icon, size: 28, color: C.nv),
                  ),
                ),
            ]),
            const SizedBox(height: 16),
            _f(_c['cert']!, 'Completion certificate words', hint: 'Empty: made by itself', words: true, lines: 5),
          ]),
          _box([
            _drop('Work status', '${e['ws'] ?? 'Pending'}', const ['Pending', 'Completed'], (x) => e['ws'] = x),
            const SizedBox(height: 12),
            _drop('Bill status', '${e['st']}', cStates, (x) => e['st'] = x),
            // these are for the shop only, never on the paper
            const SizedBox(height: 12),
            _f(_c['note']!, 'Notes', words: true, lines: 3),
          ]),
          // the words of the form itself
          _more('hd', 'Heading and signatures', '', [
            for (final (k, l) in [('town', 'Heading'), ('title', 'Second heading'), ('s1', 'Left signature'), ('s2', 'Right signature')]) _f(_c[k]!, l, lines: 2),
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
          ),
        ]),
        bottomNavigationBar: tab == 1 ? null : Builder(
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
  final int paper; // which one is shown first
  const EstimateView(this.e, {super.key, this.look = false, this.paper = 0});
  @override
  State<EstimateView> createState() => _EstimateViewState();
}

class _EstimateViewState extends State<EstimateView> with _Sending<EstimateView> {
  late Map<String, dynamic> e = _asEstimate(widget.e, '${widget.e['sec'] ?? ''}');
  List<Uint8List>? pages;
  late int paper = widget.paper; // Estimate, C Bill, Telugu
  bool bad = false;

  @override
  void initState() {
    super.initState();
    _make();
  }

  Future<void> _make() async {
    try {
      final was = paper, pdf = await _pdfOf(''), l = <Uint8List>[];
      await for (final p in Printing.raster(pdf, dpi: 200)) {
        l.add(await p.toPng());
      }
      if (mounted && was == paper) setState(() => pages = l);
    } catch (_) {
      if (mounted) setState(() => bad = true);
    }
  }

  @override
  Future<Uint8List> _pdfOf(String kind) => switch (paper) {
        1 => buildCBillPdf(e, style: 2),
        2 => buildNotePdf(e, style: 2),
        3 => buildOfficeBillPdf(e),
        4 => buildAllPapersPdf(e),
        5 => buildComparePdf(e),
        6 => buildCertPdf(e),
        _ => buildEstimatePdf(e, style: 2),
      };

  /// The other papers of the same work.
  void _turn(int i) {
    if (paper == i) return;
    setState(() {
      paper = i;
      pages = null;
      bad = false;
    });
    _make();
  }

  @override
  String _fileOf(String kind) {
    final n = '${e['name'] ?? ''}'.replaceAll(RegExp(r'[^A-Za-z0-9 ]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
    return '${const ['Estimate', 'C-Bill', 'Telugu', 'Bill', 'All-Papers', 'Comparative', 'Certificate'][paper]}-${n.isEmpty ? 'Bill' : n.substring(0, min(40, n.length)).trim()}.pdf'.replaceAll(' ', '-');
  }

  @override
  Future<String?> _askKind(String what) async {
    if (what == 'Download JPG' && (pages?.length ?? 1) > 1) {
      await _saveJpgs(context, pages!, const ['Estimate', 'C-Bill', 'Telugu', 'Bill', 'All-Papers', 'Comparative', 'Certificate'][paper]); // every page as its own photo
      return null;
    }
    return '';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFFE6ECF6),
        appBar: AppBar(
          flexibleSpace: const UnderBar(),title: const Text('C Bill', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: Colors.white)),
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
                  final x = await Navigator.push<Object?>(context, MaterialPageRoute(builder: (_) => EstimatePage(old: e, at: const ['p5', 'p6', 'p1', 'p5', 'p1', 'p2', 'p7'][paper])));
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
          Padding(padding: const EdgeInsets.fromLTRB(12, 12, 12, 0), child: _PaperTabs(paper, _turn)),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
            child: SizedBox(
              width: double.infinity,
              height: 46,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: C.nv, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                onPressed: () => _savePdf(context, () => buildAllPapersPdf(e), 'C-Bill-All-Papers'),
                icon: const Icon(Icons.download_rounded),
                label: const Text('Download all papers — one PDF', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
              ),
            ),
          ),
          Expanded(
            child: bad
            ? const Center(child: Text('Could not show the bill. Try again.', style: TextStyle(color: C.ink)))
            : pages == null
                ? const Center(child: CircularProgressIndicator(color: C.nv))
                : ListView(padding: const EdgeInsets.all(12), children: [
                    for (var i = 0; i < pages!.length; i++)
                      GestureDetector(
                        onTap: () => Navigator.push(
                            context, MaterialPageRoute(builder: (_) => _ZoomPages(pages!, i, _paperNames[paper]))),
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          decoration: const BoxDecoration(
                              color: Colors.white, boxShadow: [BoxShadow(color: Color(0x290B2A6B), blurRadius: 14, offset: Offset(0, 4))]),
                          child: Stack(children: [
                            Image.memory(pages![i], fit: BoxFit.fitWidth, filterQuality: FilterQuality.medium),
                            Positioned(
                              right: 8,
                              bottom: 8,
                              child: Container(
                                width: 38,
                                height: 38,
                                decoration: const BoxDecoration(color: C.nv, shape: BoxShape.circle),
                                child: const Icon(Icons.zoom_in_rounded, color: Colors.white, size: 22),
                              ),
                            ),
                          ]),
                        ),
                      ),
                  ]),
          ),
        ]),
        bottomNavigationBar: _sendBar(),
      );
}


/// One page full screen: pinch, double tap or the button to zoom; swipe for the next page.
class _ZoomPages extends StatefulWidget {
  final List<Uint8List> pages;
  final int start;
  final String title;
  const _ZoomPages(this.pages, this.start, this.title);
  @override
  State<_ZoomPages> createState() => _ZoomPagesState();
}

class _ZoomPagesState extends State<_ZoomPages> {
  late final _pc = PageController(initialPage: widget.start);
  late int at = widget.start;
  bool zoomed = false;

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFFE6ECF6),
        appBar: AppBar(
          backgroundColor: const Color(0xFF0F2A78),
          foregroundColor: Colors.white,
          elevation: 0,
          scrolledUnderElevation: 0,
          title: Text(
              widget.pages.length > 1 ? '${widget.title} · page ${at + 1} of ${widget.pages.length}' : widget.title,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: Colors.white)),
          actions: [
            IconButton(
              tooltip: 'Download this page as JPG',
              icon: const Icon(Icons.download_rounded),
              onPressed: () => _saveJpgs(context, [widget.pages[at]], widget.pages.length > 1 ? '${widget.title} page ${at + 1}' : widget.title),
            ),
          ],
        ),
        body: PageView.builder(
          controller: _pc,
          physics: zoomed ? const NeverScrollableScrollPhysics() : null,
          itemCount: widget.pages.length,
          onPageChanged: (i) => setState(() {
            at = i;
            zoomed = false;
          }),
          itemBuilder: (_, i) => _ZoomPng(widget.pages[i], onZoom: (z) {
            if (z != zoomed) setState(() => zoomed = z);
          }),
        ),
      );
}

class _ZoomPng extends StatefulWidget {
  final Uint8List png;
  final ValueChanged<bool> onZoom;
  const _ZoomPng(this.png, {required this.onZoom});
  @override
  State<_ZoomPng> createState() => _ZoomPngState();
}

class _ZoomPngState extends State<_ZoomPng> with SingleTickerProviderStateMixin {
  final _tc = TransformationController();
  late final _an = AnimationController(vsync: this, duration: const Duration(milliseconds: 220))..addListener(_step);
  Animation<Matrix4>? _to;
  Offset _at = Offset.zero;

  @override
  void initState() {
    super.initState();
    _tc.addListener(() => widget.onZoom(_tc.value.getMaxScaleOnAxis() > 1.05));
  }

  void _step() {
    if (_to != null) _tc.value = _to!.value;
  }

  @override
  void dispose() {
    _an.dispose();
    _tc.dispose();
    super.dispose();
  }

  void _double() {
    const k = 2.6;
    final big = _tc.value.getMaxScaleOnAxis() > 1.05;
    final end = big
        ? Matrix4.identity()
        : (Matrix4.identity()
          ..setEntry(0, 0, k)
          ..setEntry(1, 1, k)
          ..setEntry(0, 3, -_at.dx * (k - 1))
          ..setEntry(1, 3, -_at.dy * (k - 1)));
    _to = Matrix4Tween(begin: _tc.value, end: end).animate(CurvedAnimation(parent: _an, curve: Curves.easeOutCubic));
    _an.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) => Stack(children: [
        Positioned.fill(
          child: GestureDetector(
            onDoubleTapDown: (d) => _at = d.localPosition,
            onDoubleTap: _double,
            child: InteractiveViewer(
              transformationController: _tc,
              minScale: 1,
              maxScale: 6,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: DecoratedBox(
                    decoration: const BoxDecoration(
                        color: Colors.white, boxShadow: [BoxShadow(color: Color(0x330B2A6B), blurRadius: 12, offset: Offset(0, 4))]),
                    child: Image.memory(widget.png, filterQuality: FilterQuality.medium, gaplessPlayback: true),
                  ),
                ),
              ),
            ),
          ),
        ),
        Positioned(
          right: 16,
          bottom: 16 + MediaQuery.viewPaddingOf(context).bottom,
          child: Material(
            color: C.nv,
            shape: const CircleBorder(),
            elevation: 3,
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () {
                final z = context.size ?? Size.zero;
                _at = Offset(z.width / 2, z.height * .4);
                _double();
              },
              child: ListenableBuilder(
                listenable: _tc,
                builder: (_, __) => Padding(
                  padding: const EdgeInsets.all(14),
                  child: Icon(_tc.value.getMaxScaleOnAxis() > 1.05 ? Icons.zoom_out_rounded : Icons.zoom_in_rounded,
                      color: Colors.white, size: 26),
                ),
              ),
            ),
          ),
        ),
      ]);
}


/// The papers of the work as they are printed, inside the C Bill form.
class _CPaperPane extends StatefulWidget {
  final Map<String, dynamic> e;
  const _CPaperPane(this.e, {super.key});
  @override
  State<_CPaperPane> createState() => _CPaperPaneState();
}

class _CPaperPaneState extends State<_CPaperPane> with _Sending<_CPaperPane> {
  static int _last = 0; // the paper shown before stays chosen
  int paper = _last;
  List<Uint8List>? pages;
  bool bad = false;

  @override
  void initState() {
    super.initState();
    _make();
  }

  Future<void> _make() async {
    try {
      final was = paper;
      final pdf = await switch (paper) {
        1 => buildCBillPdf(widget.e, style: 2),
        2 => buildNotePdf(widget.e, style: 2),
        3 => buildOfficeBillPdf(widget.e),
        4 => buildAllPapersPdf(widget.e),
        5 => buildComparePdf(widget.e),
        6 => buildCertPdf(widget.e),
        _ => buildEstimatePdf(widget.e, style: 2),
      };
      final l = <Uint8List>[];
      await for (final p in Printing.raster(pdf, dpi: 200)) {
        l.add(await p.toPng());
      }
      if (mounted && was == paper) setState(() => pages = l);
    } catch (_) {
      if (mounted) setState(() => bad = true);
    }
  }

  @override
  Future<Uint8List> _pdfOf(String kind) => switch (paper) {
        1 => buildCBillPdf(widget.e, style: 2),
        2 => buildNotePdf(widget.e, style: 2),
        3 => buildOfficeBillPdf(widget.e),
        4 => buildAllPapersPdf(widget.e),
        5 => buildComparePdf(widget.e),
        6 => buildCertPdf(widget.e),
        _ => buildEstimatePdf(widget.e, style: 2),
      };

  @override
  String _fileOf(String kind) {
    final n = '${widget.e['name'] ?? ''}'.replaceAll(RegExp(r'[^A-Za-z0-9 ]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
    return '${const ['Estimate', 'C-Bill', 'Telugu', 'Bill', 'All-Papers', 'Comparative', 'Certificate'][paper]}-${n.isEmpty ? 'Bill' : n.substring(0, min(40, n.length)).trim()}.pdf'.replaceAll(' ', '-');
  }

  @override
  Future<String?> _askKind(String what) async {
    if (what == 'Download JPG' && (pages?.length ?? 1) > 1) {
      await _saveJpgs(context, pages!, const ['Estimate', 'C-Bill', 'Telugu', 'Bill', 'All-Papers', 'Comparative', 'Certificate'][paper]);
      return null;
    }
    return '';
  }

  void _turn(int i) {
    if (paper == i) return;
    setState(() {
      paper = _last = i;
      pages = null;
      bad = false;
    });
    _make();
  }

  @override
  Widget build(BuildContext context) => Container(
        color: const Color(0xFFE6ECF6),
        child: Column(children: [
          Padding(padding: const EdgeInsets.fromLTRB(12, 12, 12, 0), child: _PaperTabs(paper, _turn)),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
            child: SizedBox(
              width: double.infinity,
              height: 46,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: C.nv, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                onPressed: () => _savePdf(context, () => buildAllPapersPdf(widget.e), 'C-Bill-All-Papers'),
                icon: const Icon(Icons.download_rounded),
                label: const Text('Download all papers — one PDF', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
              ),
            ),
          ),
          Expanded(
            child: bad
                ? const Center(child: Text('Could not show the bill. Fill the details and try again.', style: TextStyle(color: C.ink)))
                : pages == null
                    ? const Center(child: CircularProgressIndicator(color: C.nv))
                    : ListView(padding: const EdgeInsets.all(12), children: [
                        for (var i = 0; i < pages!.length; i++)
                          GestureDetector(
                            onTap: () => Navigator.push(context,
                                MaterialPageRoute(builder: (_) => _ZoomPages(pages!, i, _paperNames[paper]))),
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              decoration: const BoxDecoration(
                                  color: Colors.white, boxShadow: [BoxShadow(color: Color(0x290B2A6B), blurRadius: 14, offset: Offset(0, 4))]),
                              child: Stack(children: [
                                Image.memory(pages![i], fit: BoxFit.fitWidth, filterQuality: FilterQuality.medium),
                                Positioned(
                                  right: 8,
                                  bottom: 8,
                                  child: Container(
                                    width: 38,
                                    height: 38,
                                    decoration: const BoxDecoration(color: C.nv, shape: BoxShape.circle),
                                    child: const Icon(Icons.zoom_in_rounded, color: Colors.white, size: 22),
                                  ),
                                ),
                              ]),
                            ),
                          ),
                      ]),
          ),
          if (pages != null) _sendBar(),
        ]),
      );
}


Uint8List _pngToJpg(Uint8List png) {
  final im = img.decodePng(png)!;
  final flat = img.Image(width: im.width, height: im.height)..clear(img.ColorRgb8(255, 255, 255));
  img.compositeImage(flat, im);
  return Uint8List.fromList(img.encodeJpg(flat, quality: 92));
}

/// The pages as JPG photos in Download / Maniraj; if the phone does not allow it, they are shared.
Future<void> _saveJpgs(BuildContext c, List<Uint8List> pngs, String name) async {
  toast(c, 'Making JPG…');
  final stamp = DateTime.now().millisecondsSinceEpoch % 100000;
  final files = <(String, Uint8List)>[];
  for (var i = 0; i < pngs.length; i++) {
    final j = await compute(_pngToJpg, pngs[i]);
    final n = '${name.replaceAll(RegExp(r'[^A-Za-z0-9 _-]'), '').trim()}${pngs.length > 1 ? ' ${i + 1}' : ''} $stamp.jpg';
    files.add((n, j));
  }
  try {
    final dir = Directory('/storage/emulated/0/Download/Maniraj');
    await dir.create(recursive: true);
    for (final (n, b) in files) {
      await File('${dir.path}/$n').writeAsBytes(b, flush: true);
    }
    if (c.mounted) toast(c, files.length > 1 ? '${files.length} JPG saved in Download / Maniraj' : 'JPG saved in Download / Maniraj');
  } catch (_) {
    await Share.shareXFiles([for (final (n, b) in files) XFile.fromData(b, mimeType: 'image/jpeg', name: n)]);
  }
}


/// The shop's own bill on its letter pad for the office: every item with size, quantity and amount,
/// GST when it is on, the owner's signature and bank details; no advance, no customer signature, no terms.
Future<Uint8List> buildOfficeBillPdf(Map e) {
  final gst = numOf(e['gst'] ?? '5');
  final withGst = '${e['wg'] ?? '1'}' == '1' && gst > 0;
  String ft(Object? v) => '$v'.replaceAll(RegExp(r'[^0-9.]'), '');
  final items = <Item>[
    for (final i in estItems(e))
      Item(
        d: '${i['d'] ?? ''}'.trim().replaceAll(RegExp(r'\s+'), ' '),
        sz: ft(i['l']).isNotEmpty && ft(i['w']).isNotEmpty ? '${ft(i['l'])} x ${ft(i['w'])}' : '',
        q: trimNum((numOf(i['a'] ?? '1') <= 0 ? 1 : numOf(i['a'] ?? '1')) * numOf(i['q'] ?? '1')),
        r: '${i['r'] ?? ''}',
        u: 'pc',
      ),
  ];
  final d = '${e['d'] ?? ''}';
  final b = Bill.fromJson({
    'billNo': '${e['bn'] ?? ''}',
    'billDate': d.isEmpty ? ymd(DateTime.now()) : d,
    'cName': 'Municipal Commissioner, Kavali',
    'status': 'Completed',
    'gstOn': withGst,
    'sgst': trimNum(gst / 2),
    'sigOn': true,
    'flexOn': true,
    'offOn': false,
    'adv': '',
    'items': [for (final i in items) i.toJson()],
  });
  final f = '${e['from'] ?? ''}', t = '${e['to'] ?? ''}';
  final dates = f.isEmpty ? null : t.isEmpty || t == f ? nice(f) : '${nice(f)}  to  ${nice(t)}';
  return buildBillPdf(b, Store.i.shop, office: true, to: const ['Municipal Commissioner', 'Kavali, SPSR Nellore - 524201'], dates: dates ?? '—');
}


const _paperNames = ['Estimate', 'C Bill', 'Telugu', 'Our bill', 'All', 'Compare', 'Certificate'];

/// The papers in the order of the file; scrolls sideways when the phone is narrow.
class _PaperTabs extends StatelessWidget {
  static const order = [2, 5, 0, 6, 3, 1, 4]; // note, comparative, estimate, certificate, our bill, C Bill, all
  final int at;
  final ValueChanged<int> on;
  const _PaperTabs(this.at, this.on);
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          for (final i in order)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: GestureDetector(
                onTap: () => on(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  height: 42,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                      color: i == at ? const Color(0xFFEDF3FF) : Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: i == at ? const Color(0xFF7FA3EE) : const Color(0xFFE3E7EE), width: 1.4)),
                  child: Text(_paperNames[i], style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: C.ink)),
                ),
              ),
            ),
        ]),
      );
}

/// The work photos kept with the bill (before / after).
List<String> cPhotos(Map e) => [for (final x in '${e['photos'] ?? ''}'.split('\n')) if (x.trim().isNotEmpty) x.trim()];

Future<List<Uint8List>> _photoBytes(Map e) async {
  final l = <Uint8List>[];
  if (kIsWeb) return l;
  for (final p in cPhotos(e)) {
    try {
      final f = File(p);
      if (await f.exists()) l.add(await f.readAsBytes());
    } catch (_) {}
  }
  return l;
}

/// Every paper of the work in one PDF, in the order the file goes: the Telugu note pages,
/// the comparative statement, the estimate, the completion certificate, our bill, the C Bill (Form 72) and the photos.
Future<Uint8List> buildAllPapersPdf(Map e) async {
  final photos = await _photoBytes(e);
  final parts = [
    await buildNotePdf(e, style: 2),
    await buildComparePdf(e),
    await buildEstimatePdf(e, style: 2),
    await buildCertPdf(e),
    await buildOfficeBillPdf(e),
    await buildCBillPdf(e, style: 2),
    if (photos.isNotEmpty) await buildPhotosPdf(e, photos),
  ];
  final doc = pdfw.Document(title: 'C Bill papers');
  for (final one in parts) {
    await for (final p in Printing.raster(one, dpi: 200)) {
      final png = await p.toPng();
      doc.addPage(pdfw.Page(
        pageFormat: pdfx.PdfPageFormat.a4,
        margin: pdfw.EdgeInsets.zero,
        build: (_) => pdfw.Image(pdfw.MemoryImage(png), fit: pdfw.BoxFit.fill),
      ));
    }
  }
  return doc.save();
}


/// The quotations always after the notice and within 3 days of it (vendor 1, then vendor 2 = last date),
/// then the quotations taken up and the work order, each on a later working day.
Map<String, dynamic> cKeepOrder(Map<String, dynamic> e) {
  DateTime? d(String k) => '${e[k] ?? ''}'.isEmpty ? null : DateTime.tryParse('${e[k]}');
  final nd = d('nd');
  if (nd == null) return e;
  bool bad(DateTime? x, DateTime after) => x == null || !x.isAfter(after) || x.difference(nd).inDays > 3 || apOff(x);
  var q1 = d('qd');
  if (bad(q1, nd)) q1 = _workAfter(nd);
  var q2 = d('f2d');
  if (bad(q2, q1!)) q2 = _workAfter(q1);
  e['qd'] = ymd(q1);
  e['f2d'] = ymd(q2!);
  e['ld'] = ymd(q2);
  var od = d('od');
  if (od == null || !od.isAfter(q2) || apOff(od)) od = _workAfter(q2);
  e['od'] = ymd(od);
  final wd = d('wd');
  if (wd == null || !wd.isAfter(od) || apOff(wd)) e['wd'] = ymd(_workAfter(od));
  return e;
}

/// AP general holidays (G.O.Rt.No.2115/2024, 2276/2025 with 613/2026, 2231/2026) that are not Sundays.
const _apHolidays = {
  // 2025
  '2025-01-13', '2025-01-14', '2025-01-15', '2025-02-26', '2025-03-14', '2025-03-31', '2025-04-05', '2025-04-14', '2025-04-18',
  '2025-06-07', '2025-08-08', '2025-08-15', '2025-08-16', '2025-08-27', '2025-09-05', '2025-09-30', '2025-10-02', '2025-10-20', '2025-12-25',
  // 2026
  '2026-01-14', '2026-01-15', '2026-01-16', '2026-01-26', '2026-03-03', '2026-03-19', '2026-03-21', '2026-03-27', '2026-04-03',
  '2026-04-14', '2026-05-27', '2026-06-25', '2026-08-15', '2026-08-21', '2026-08-25', '2026-09-04', '2026-09-14', '2026-10-02',
  '2026-10-20', '2026-12-25',
  // 2027
  '2027-01-14', '2027-01-15', '2027-01-16', '2027-01-26', '2027-03-06', '2027-03-10', '2027-03-22', '2027-03-26', '2027-04-05',
  '2027-04-07', '2027-04-14', '2027-04-15', '2027-05-17', '2027-06-16', '2027-08-13', '2027-08-24', '2027-09-04', '2027-10-02',
  '2027-10-07', '2027-10-09', '2027-10-29', '2027-12-25',
};

bool _secondSat(DateTime d) => d.weekday == DateTime.saturday && d.day >= 8 && d.day <= 14;

/// A day the municipal office is closed.
bool apOff(DateTime d) => d.weekday == DateTime.sunday || _secondSat(d) || _apHolidays.contains(ymd(d));
String apOffName(DateTime d) => d.weekday == DateTime.sunday ? 'a Sunday' : _secondSat(d) ? 'the second Saturday' : 'a government holiday';

/// The working day before / after this day.
DateTime _workBefore(DateTime d) {
  var x = d.subtract(const Duration(days: 1));
  while (apOff(x)) {
    x = x.subtract(const Duration(days: 1));
  }
  return x;
}

DateTime _workAfter(DateTime d) {
  var x = d.add(const Duration(days: 1));
  while (apOff(x)) {
    x = x.add(const Duration(days: 1));
  }
  return x;
}


/// A PDF made now, kept in Download / Maniraj; if the phone does not allow it, shared.
Future<void> _savePdf(BuildContext c, Future<Uint8List> Function() make, String name) async {
  toast(c, 'Making PDF…');
  try {
    final b = await make();
    final n = '$name-${DateTime.now().millisecondsSinceEpoch % 100000}.pdf';
    try {
      final dir = Directory('/storage/emulated/0/Download/Maniraj');
      await dir.create(recursive: true);
      await File('${dir.path}/$n').writeAsBytes(b, flush: true);
      if (c.mounted) toast(c, 'PDF saved in Download / Maniraj');
    } catch (_) {
      await Share.shareXFiles([XFile.fromData(b, mimeType: 'application/pdf', name: n)]);
    }
  } catch (_) {
    if (c.mounted) toast(c, 'Could not make the PDF. Fill the details and try again.');
  }
}

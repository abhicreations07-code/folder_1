import 'package:flutter/foundation.dart' show compute, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:printing/printing.dart';
import 'package:pdf/pdf.dart' as pdfx;
import 'package:pdf/widgets.dart' as pdfw;
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' show min;
import 'dart:typed_data';
import 'package:image/image.dart' as img;
import 'package:share_plus/share_plus.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import 'billfile.dart';
import 'biz.dart' show bz;
import 'cbill.dart';
import 'cpdf.dart';
import 'data.dart';
import 'mic.dart';
import 'newbill.dart';
import 'pdfbill.dart';
import 'printing.dart';
import 'sheets.dart' show paySheet;
import 'staff.dart';
import 'ui.dart';

part 'cestimate.dart';
part 'statement.dart';

class EditorPage extends StatefulWidget {
  final Bill bill;
  final bool isNew;
  final bool draft; // an unfinished bill opened again
  final String kind; // what was chosen for a new bill: one of [kinds], or 'full'
  final bool view; // opens with the bill as it is printed
  const EditorPage({super.key, required this.bill, required this.isNew, this.draft = false, this.kind = '', this.view = false});
  @override
  State<EditorPage> createState() => _EditorPageState();
}

class _EditorPageState extends State<EditorPage> with WidgetsBindingObserver, _Sending<EditorPage> {
  late Bill b = widget.bill.copy();
  late int tab = widget.view ? 1 : 0;
  final _scroll = ScrollController();
  final _custTop = GlobalKey();
  final _items = <(TextEditingController, TextEditingController, TextEditingController, TextEditingController)>[];

  // ---- only one flex or offset work is open, the finished ones are in the drop-downs above it ----
  Item? _cur; // the open one
  Item? _back; // the one being typed when an earlier one was opened to change it
  bool _edit = false; // the open one is an earlier one
  String _list = ''; // the drop-down that is open: 'flex', 'offset'
  Item? _sel; // touched in the drop-down
  Item? _own; // an offset work that is not in the list: its name is typed
  final _flexTop = GlobalKey();
  final _firstField = FocusNode(); // of the open one

  List<Item> _of(String k) => b.items.where((i) => i.k == k).toList();
  int _noOf(Item it) => _of(it.k).indexOf(it) + 1;
  static const _word = {
    'flex': 'Flex', 'offset': 'Offset', 'mic': 'Mic', 'auto': 'Auto', //
    'led': 'LED', 'cutout': 'Cutout', 'placard': 'Placards', 'selfie': 'Selfie'
  };

  /// Only the chosen kind of work is on the page, until another one is asked for.
  bool _all = false;
  late String _kind;
  bool _show(String k) => _all || k == _kind;
  String _titleOf(Item it) => '${_word[it.k] ?? 'Flex'} ${_noOf(it)}';
  bool _on(String k) => b.on(k);
  void _setOn(String k, bool v) => b.setOn(k, v);
  late final _adv = TextEditingController(text: b.adv); // the same advance in the mic work and in the payment box

  void _toFlexTop() => WidgetsBinding.instance.addPostFrameCallback((_) {
        final c = _flexTop.currentContext;
        if (c != null) {
          Scrollable.ensureVisible(c, duration: const Duration(milliseconds: 280), curve: Curves.easeOutCubic);
        }
      });

  void _next(String k) {
    final was = _edit ? null : _cur;
    if (was != null && was.empty && was.k == k) {
      toast(context, k == 'flex' ? 'Enter this flex first' : k == 'mic' ? 'Enter this announcement first' : k == 'offset' ? 'Enter this offset work first' : 'Enter this work first');
      return;
    }
    setState(() {
      if (was != null && was.empty) _drop(was);
      final it = _fresh(k);
      b.items.add(it);
      _addCtl(it);
      _cur = it;
      _back = null;
      _edit = false;
      _list = '';
      _setOn(k, true);
    });
    // the new one takes the same place, ready for typing at once
    if (k != 'offset') {
      _typeHere();
    } else {
      FocusScope.of(context).unfocus();
      _toFlexTop();
    }
  }

  static Item _fresh(String k) => switch (k) {
        'mic' => Item(k: k, d: micName, o: {'voice': 'Male', 'pf': 'MP3', 'pq': '1', 'aq': '1', 'ad': '1', 'sides': '3', 'flex': '1'}),
        'auto' => Item(k: k, d: autoName, o: {'aq': '1', 'ad': '1', 'sides': '3', 'flex': '1'}),
        'selfie' => Item(k: k, d: workNames[k]!, o: {'days': '1'}),
        'led' || 'cutout' || 'placard' => Item(k: k, d: workNames[k]!, o: {'q': '1'}),
        _ => Item(k: k),
      };

  void _typeHere() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final c = _flexTop.currentContext;
        if (c != null) Scrollable.ensureVisible(c);
        _firstField.requestFocus();
      });

  void _done() {
    FocusScope.of(context).unfocus();
    setState(() {
      final it = _cur;
      _cur = _edit ? _back : null;
      _back = null;
      _edit = false;
      _list = '';
      if (it != null && it.empty) _drop(it);
    });
    _toFlexTop();
  }

  void _editItem(Item it) {
    FocusScope.of(context).unfocus();
    setState(() {
      final typing = _edit ? _back : _cur;
      _back = typing == it ? null : typing;
      _cur = it;
      _edit = true;
      _list = '';
      _sel = null;
    });
    _toFlexTop();
  }

  /// Flex or offset printing switched on or off.
  void _useKind(String k, bool on) {
    if (on && _of(k).isEmpty) return _next(k);
    setState(() {
      _setOn(k, on);
      if (!on) {
        if (_back?.k == k) _back = null;
        if (_cur?.k == k) {
          _cur = _back;
          _back = null;
          _edit = false;
        }
      }
    });
  }

  void _pickOffset(Item it, String d) {
    final sp = offsetSpecs[d];
    setState(() {
      it.d = d;
      it.u = sp != null && sp.lot ? 'lot' : 'pc';
      it.o.removeWhere((k, _) => sp == null || !sp.rows.any((r) => r.any((f) => f.k == k)));
      for (final e in (sp?.first ?? const <String, String>{}).entries) {
        if (e.key == 'sz') {
          if (it.sz.trim().isEmpty) it.sz = e.value;
        } else {
          it.o.putIfAbsent(e.key, () => e.value);
        }
      }
      if (d == 'Calendars') {
        final n = DateTime.now();
        it.o.putIfAbsent('year', () => '${n.month > 6 ? n.year + 1 : n.year}');
      }
    });
  }

  void _drop(Item it) {
    final i = b.items.indexOf(it);
    if (i < 0) return;
    b.items.removeAt(i);
    if (!it.isFlex && _of(it.k).isEmpty) _setOn(it.k, false);
    final r = _items.removeAt(i);
    // the boxes are still on the screen until it is drawn again
    WidgetsBinding.instance.addPostFrameCallback((_) {
      r.$1.dispose();
      r.$2.dispose();
      r.$3.dispose();
      r.$4.dispose();
    });
  }

  void _removeItem(Item it) => setState(() {
        if (it == _cur) {
          _cur = _edit ? _back : null;
          _back = null;
          _edit = false;
        }
        _drop(it);
      });

  // ---- nothing typed is lost: kept on the phone every two seconds, and when the app is left ----
  late String _start;
  String _kept = '';
  bool _closed = false;
  Timer? _auto;

  bool get _dirty => widget.draft || jsonEncode(b.toJson()) != _start;

  void _autoSave() {
    if (_closed) return;
    final j = jsonEncode(b.toJson());
    if (j == _kept || (j == _start && _kept.isEmpty)) return;
    _kept = j;
    Store.i.keepDraft(b, widget.isNew);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _autoSave();
  }

  Future<void> _leave() async {
    if (_closed) return;
    FocusScope.of(context).unfocus();
    if (!_dirty) {
      _closed = true;
      await Store.i.dropDraft(b.id);
      if (mounted) Navigator.pop(context);
      return;
    }
    final v = await showDialog<String>(
        context: context, barrierColor: const Color(0xB3081030), builder: (c) => _LeaveBox(bill: b, isNew: widget.isNew));
    if (!mounted) return;
    if (v == 'save') await _save();
    if (v == 'no') {
      _closed = true;
      await Store.i.dropDraft(b.id);
      if (mounted) Navigator.pop(context);
    }
  }

  @override
  void initState() {
    super.initState();
    if (numOf(b.iron) > 0) {
      b.charges.add(Charge(t: b.frame == 'Wooden frame' ? 'Wooden frame' : 'Iron frame', r: b.iron));
      b.iron = '';
    }
    if (numOf(b.other) > 0) {
      b.charges.add(Charge(t: 'Fitting', r: b.other));
      b.other = '';
    }
    b.tidy();
    b.items.removeWhere((x) => !x.isFlex && x.empty);
    if (!b.items.any((x) => x.offset)) b.offOn = false;
    for (final k in workNames.keys) {
      if (!b.items.any((x) => x.k == k)) b.setOn(k, false);
    }
    if (widget.isNew && !widget.draft && kinds.containsKey(widget.kind) && widget.kind != 'flex') {
      b.items = [_fresh(widget.kind)];
      b.flexOn = false;
      _setOn(widget.kind, true);
    }
    final has = [for (final k in _word.keys) if (_on(k) && b.items.any((i) => Bill.kindOf(i) == k)) k];
    _all = widget.kind == 'full' || (widget.kind.isEmpty && widget.isNew && !widget.draft) || has.length > 1;
    _kind = has.firstOrNull ?? 'flex';
    // offset charges have boxes of their own now, without a switch: what was switched off goes away
    for (final it in b.items.where((x) => x.offset)) {
      if (!it.don) it.dp = '';
      if (!it.con) it.ch.clear();
    }
    for (final it in b.items) {
      if (it.perSqft && numOf(it.r) == 0) it.u = 'pc'; // nothing priced yet
      _addCtl(it);
    }
    final on = b.items.where(b.useItem).toList();
    if (on.isNotEmpty && (widget.isNew || (on.length == 1 && on.first.empty))) _cur = on.last;
    _start = jsonEncode(b.toJson());
    WidgetsBinding.instance.addObserver(this);
    if (widget.draft && _cur != null) _toFlexTop(); // where it was left
    _auto = Timer.periodic(const Duration(seconds: 2), (_) => _autoSave());
  }

  void _addCtl(Item it) {
    _items.add((
      TextEditingController(text: it.d),
      TextEditingController(text: it.offset ? it.q : it.sz),
      TextEditingController(text: it.r),
      TextEditingController(text: it.q.isEmpty ? '1' : it.q)
    ));
  }

  @override
  void dispose() {
    _auto?.cancel();
    _scroll.dispose();
    _adv.dispose();
    _firstField.dispose();
    WidgetsBinding.instance.removeObserver(this);
    for (final c in _items) {
      c.$1.dispose();
      c.$2.dispose();
      c.$3.dispose();
      c.$4.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (b.cName.trim().isEmpty) {
      toast(context, 'Enter customer name');
      setState(() => tab = 0);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final c = _custTop.currentContext;
        if (c != null) {
          Scrollable.ensureVisible(c, duration: const Duration(milliseconds: 280));
        } else if (_scroll.hasClients) {
          _scroll.animateTo(0, duration: const Duration(milliseconds: 280), curve: Curves.easeOutCubic);
        }
      });
      return;
    }
    if (_closed) return;
    _closed = true;
    b.items.removeWhere((i) => i.empty || (!i.isFlex && !b.useItem(i)));
    if (b.items.isEmpty) {
      b.items.add(Item());
      b.flexOn = true;
    }
    if (!b.items.any((i) => i.offset)) b.offOn = false;
    for (final k in workNames.keys) {
      if (!b.items.any((i) => i.k == k)) b.setOn(k, false);
    }
    final old = Store.i.byId(b.id) != null;
    await Store.i.put(b);
    await Store.i.dropDraft(b.id);
    if (!mounted) return;
    donePop(context, old ? 'Bill updated successfully' : 'Bill saved successfully');
    Navigator.pop(context, true);
  }

  Future<void> _pickDate(String cur, ValueChanged<String> set) async {
    final d = await showDatePicker(
      context: context,
      initialDate: cur.isEmpty ? DateTime.now() : parseYmd(cur),
      firstDate: DateTime(2020),
      lastDate: DateTime(2040),
    );
    if (d != null) setState(() => set(ymd(d)));
  }

  @override
  Widget build(BuildContext context) {
    final t = b.t;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (did, _) {
        if (!did) _leave();
      },
      child: _page(t),
    );
  }

  /// Total and Save, always under the form (above the keyboard while typing).
  Widget _saveBar(Totals t) {
    // Only the bar looks at the keyboard, in the Builder: the form behind it is not built again on every
    // step while the keyboard slides, and the bar keeps its height, so it goes up smoothly.
    return Builder(builder: (context) => Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFDDE4F0))),
        boxShadow: [BoxShadow(color: Color(0x140B2A6B), blurRadius: 10, offset: Offset(0, -3))],
      ),
      padding: EdgeInsets.fromLTRB(18, 9, 16, 9 + MediaQuery.paddingOf(context).bottom),
      child: Row(children: [
        Expanded(
          flex: 10,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Total Amount', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: C.mute, height: 1.2)),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(inrC(t.grand),
                  style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w800, color: C.nv, height: 1.2)),
            ),
          ]),
        ),
        const SizedBox(width: 14),
        Expanded(flex: 9, child: PrimaryBtn('Save bill', color: C.save, onTap: _save)),
      ]),
    ));
  }

  Widget _page(Totals t) {
    return Scaffold(
      backgroundColor: C.bg,
      appBar: AppBar(
        flexibleSpace: const UnderBar(),backgroundColor: const Color(0xFF0F2A78),
        surfaceTintColor: const Color(0xFF0F2A78),
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: Padding(
          padding: const EdgeInsets.only(left: 8),
          child: IconButton(
            onPressed: _leave,
            icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
          ),
        ),
        title: Text(
            !widget.isNew
                ? 'Bill ${b.billNo}'
                : _all
                    ? 'New Bill'
                    : const ['flex', 'offset', 'mic'].contains(_kind)
                        ? '${_word[_kind]} Bill'
                        : workNames[_kind]!,
            style: const TextStyle(fontWeight: FontWeight.w600, color: Colors.white, fontSize: 19)),
        actions: [
          const SizedBox(width: 6),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(58),
          child: SizedBox(
            height: 58,
            child: Stack(children: [
              Positioned.fill(child: Container(color: C.bg)),
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: 30,
                child: Container(
                  decoration: const BoxDecoration(
                    color: Color(0xFF0F2A78),
                    borderRadius: BorderRadius.vertical(bottom: Radius.elliptical(1000, 5)),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
                child: Container(
                  height: 48,
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(color: const Color(0xFFE6EBF3)),
                    boxShadow: const [BoxShadow(color: Color(0x1A0B2A6B), blurRadius: 10, offset: Offset(0, 3))],
                  ),
                  child: Stack(children: [
                    AnimatedAlign(
                      duration: const Duration(milliseconds: 260),
                      curve: Curves.easeOutCubic,
                      alignment: tab == 0 ? Alignment.centerLeft : Alignment.centerRight,
                      child: FractionallySizedBox(
                        widthFactor: .5,
                        heightFactor: 1,
                        child: Container(
                          decoration: BoxDecoration(
                            color: const Color(0xFFEEF3FF),
                            borderRadius: BorderRadius.circular(99),
                            border: Border.all(color: const Color(0xFFC7D5F7)),
                          ),
                        ),
                      ),
                    ),
                    Positioned.fill(
                      child: Row(children: [
                        _tabBtn(Icons.edit_note_rounded, 'Bill details', 0),
                        _tabBtn(Icons.picture_as_pdf_outlined, 'PDF preview', 1),
                      ]),
                    ),
                  ]),
                ),
              ),
            ]),
          ),
        ),
      ),
      // the form stays behind the preview, so it is still at the same place afterwards
      body: Column(children: [
        Expanded(
          child: Stack(fit: StackFit.expand, children: [
            Offstage(offstage: tab != 0, child: TickerMode(enabled: tab == 0, child: _form(t))),
            if (tab == 1) _preview(),
          ]),
        ),
        if (tab == 0) _saveBar(t),
      ]),
      bottomNavigationBar: tab == 0 ? null : _sendBar(),
    );
  }

  Widget _tabBtn(IconData ic, String l, int i) {
    final sel = tab == i;
    final c = sel ? C.nv : const Color(0xFF475569);
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          FocusScope.of(context).unfocus();
          setState(() => tab = i);
        },
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(ic, size: 17, color: c),
          const SizedBox(width: 6),
          AnimatedDefaultTextStyle(
            duration: const Duration(milliseconds: 200),
            style: TextStyle(fontFamily: 'Inter', fontSize: 13.5, fontWeight: sel ? FontWeight.w600 : FontWeight.w500, color: c),
            child: Text(l),
          ),
        ]),
      ),
    );
  }

  Future<void> _delete() async {
    final ok = await askDeleteBill(context, b.billNo);
    if (ok) {
      _closed = true;
      await Store.i.remove(b.id);
      await Store.i.dropDraft(b.id);
      if (!mounted) return;
      toast(context, 'Bill deleted');
      Navigator.pop(context, true);
    }
  }

  @override
  Future<Uint8List> _pdfOf(String kind) => buildBillPdf(kind.isEmpty ? b : b.only(kind), Store.i.shop, kind: kind);
  @override
  String _fileOf(String kind) => billFileName(b, kind);

  /// With more than one kind of work: the full bill, or only one of them?
  @override
  Future<String?> _askKind(String what) async {
    final l = b.used;
    if (l.length < 2) return '';
    return whichBill(context, [if (b.cName.trim().isNotEmpty) b.cName.trim(), what].join(' · '), [
      ('', 'full', 'Full bill', '', b.t.grand),
      for (final k in l) (k, k, kinds[k]!, '', b.only(k).t.grand),
    ]);
  }

  /// The bill is shown to the customer and paid at once: it is typed here, and the paper changes with it.
  @override
  Widget? _paidBar() {
    final x = Store.i.byId(b.id);
    if (x == null || b.estimate || x.estimate || x.t.grand <= 0) return null;
    return PaidBar(x.t.bal, inrC(x.t.bal), () async {
      final same = !_dirty;
      await paySheet(context, x);
      final y = Store.i.byId(b.id)?.copy();
      if (y == null || !mounted) return;
      setState(() {
        b.pays = y.pays;
        b.promise = y.promise;
        b.notes = y.notes;
        if (same) _start = jsonEncode(b.toJson());
      });
    });
  }

  Widget _preview() => Container(
        key: const ValueKey('pv'),
        color: const Color(0xFFE9EEF7),
        // two fingers or a double tap make it bigger; it can be moved with a finger
        child: _ZoomBill(bill: b, key: ValueKey(jsonEncode(b.toJson()))),
      );

  Widget _box(String title, List<Widget> children, {Color? bg}) => Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(16),
        decoration: cardDeco(20).copyWith(color: bg),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(title, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: Color(0xFF111827))),
          const SizedBox(height: 12),
          ...children,
        ]),
      );

  Widget _f(String label, String value, ValueChanged<String> on,
      {TextInputType? kb, String? hint, TextCapitalization cap = TextCapitalization.none, int lines = 1, bool amt = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextFormField(
        initialValue: value,
        onChanged: (v) => setState(() => on(v)),
        keyboardType: kb,
        inputFormatters: amt ? [AmountFmt()] : cap == TextCapitalization.words ? [NameFmt()] : null,
        textCapitalization: cap,
        autocorrect: false,
        enableSuggestions: false,
        maxLines: lines,
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
        decoration: InputDecoration(labelText: label, hintText: hint),
      ),
    );
  }

  Widget _time() {
    String show(String v) {
      if (v.isEmpty) return 'Set time (for reminder)';
      final h = int.parse(v.substring(0, 2)), m = v.substring(3, 5);
      return '${h % 12 == 0 ? 12 : h % 12}:$m ${h < 12 ? 'AM' : 'PM'}';
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () async {
          final init = b.dTime.isEmpty
              ? const TimeOfDay(hour: 10, minute: 0)
              : TimeOfDay(hour: int.parse(b.dTime.substring(0, 2)), minute: int.parse(b.dTime.substring(3, 5)));
          final r = await showTimePicker(context: context, initialTime: init);
          if (r != null) {
            setState(() => b.dTime = '${r.hour.toString().padLeft(2, '0')}:${r.minute.toString().padLeft(2, '0')}');
          }
        },
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: 'Delivery time · app only, not in PDF',
            suffixIcon: b.dTime.isEmpty
                ? const Icon(Icons.schedule_rounded, color: C.nv)
                : IconButton(
                    icon: const Icon(Icons.close_rounded, color: C.mute),
                    onPressed: () => setState(() => b.dTime = '')),
          ),
          child: Text(show(b.dTime),
              style: TextStyle(
                  fontSize: 16, fontWeight: FontWeight.w500, color: b.dTime.isEmpty ? const Color(0xFF94A3B8) : C.ink)),
        ),
      ),
    );
  }

  Widget _date(String label, String value, ValueChanged<String> set) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => _pickDate(value, set),
          child: InputDecorator(
            decoration: InputDecoration(labelText: label, suffixIcon: const Icon(Icons.calendar_month_rounded, color: C.nv)),
            child: Text(fmtD(value), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
          ),
        ),
      );

  Widget _switchRow(IconData ic, String title, String sub, bool v, ValueChanged<bool> on) => Row(children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(color: Colors.white.withValues(alpha: .12), borderRadius: BorderRadius.circular(11)),
          child: Icon(ic, color: Colors.white, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16)),
          Text(sub, style: const TextStyle(color: Color(0xFFAEBDE6), fontSize: 12.5)),
        ])),
        Switch(
          value: v,
          onChanged: (x) => setState(() => on(x)),
          activeColor: Colors.white,
          activeTrackColor: const Color(0xFF15803D),
          inactiveThumbColor: Colors.white,
          inactiveTrackColor: Colors.white24,
        ),
      ]);

  Widget _form(Totals t) {
    return ListView(
      key: const ValueKey('form'),
      controller: _scroll,
      padding: EdgeInsets.fromLTRB(16, 14, 16, 30),
      children: [
        // GST + signature switches
        Container(
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: const LinearGradient(colors: [Color(0xFF132F7A), Color(0xFF0B1D4D)]),
            boxShadow: const [BoxShadow(color: Color(0x4D0B1D4D), blurRadius: 22, offset: Offset(0, 8))],
          ),
          child: Column(children: [
            _switchRow(Icons.receipt_long_rounded, 'GST',
                b.gstOn ? 'ON · SGST ${b.sgst}% + CGST ${b.sgst}%' : 'OFF · Without GST bill', b.gstOn, (x) {
              b.gstOn = x;
              if (x) b.estimate = false;
            }),
            AnimatedSize(
              duration: const Duration(milliseconds: 220),
              child: b.gstOn
                  ? Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: Theme(
                        data: Theme.of(context).copyWith(
                          inputDecorationTheme: Theme.of(context).inputDecorationTheme.copyWith(
                                fillColor: Colors.white.withValues(alpha: .08),
                                labelStyle: const TextStyle(color: Color(0xFFAEBDE6)),
                                enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: const BorderSide(color: Colors.white24)),
                              ),
                        ),
                        child: Column(children: [
                          _dd('GST', ['2.5', '6', '9', '14'].contains(b.sgst) ? b.sgst : '2.5', const ['2.5', '6', '9', '14'],
                              const ['SGST 2.5% + CGST 2.5% = 5%', 'SGST 6% + CGST 6% = 12%', 'SGST 9% + CGST 9% = 18%', 'SGST 14% + CGST 14% = 28%'], (v) => b.sgst = v,
                              dark: true),
                          const SizedBox(height: 12),
                          TextFormField(
                            initialValue: b.cGstin,
                            onChanged: (v) => b.cGstin = v,
                            style: const TextStyle(color: Colors.white),
                            textCapitalization: TextCapitalization.characters,
                            decoration: const InputDecoration(labelText: 'Customer GSTIN (optional)'),
                          ),
                        ]),
                      ),
                    )
                  : const SizedBox(width: double.infinity),
            ),
            const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Divider(color: Colors.white24, height: 1)),
            _switchRow(Icons.draw_rounded, 'Owner signature',
                b.sigOn ? 'ON · Signature on the bill' : 'OFF · No signature', b.sigOn, (x) => b.sigOn = x),
            const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Divider(color: Colors.white24, height: 1)),
            _switchRow(Icons.request_quote_outlined, 'Estimate',
                b.estimate ? 'ON · Estimate PDF (quotation)' : 'OFF · Normal bill', b.estimate, (x) {
              b.estimate = x;
              if (x) b.gstOn = false;
            }),
          ]),
        ),
        SizedBox(key: _custTop),
        _box('Customer', [
          if (!b.estimate) _f('Bill no.', b.billNo, (v) => b.billNo = v, kb: TextInputType.number),
          _date(b.estimate ? 'Estimate date' : 'Bill date', b.billDate, (v) => b.billDate = v),
          _f('Customer name (M/s)', b.cName, (v) => b.cName = v, cap: TextCapitalization.words),
          _f('Occasion', b.occasion, (v) => b.occasion = v,
              hint: 'Birthday, function, ceremony…', cap: TextCapitalization.words),
          _f('Mobile', b.cPhone, (v) => b.cPhone = v, kb: TextInputType.phone, hint: 'Mobile number'),
          if (!b.estimate) _date('Delivery date', b.dDate, (v) => b.dDate = v),
          if (!b.estimate) _time(),
          if (!b.estimate) _dd('Work status', b.status == 'Completed' ? 'Completed' : 'Pending', const ['Pending', 'Completed'],
              const ['Not completed (Pending)', 'Completed'], (v) => b.status = v),
        ]),
        _box('Work', [
          if (_show('flex')) _workSwitch('Flex printing', 'Size · quantity · price', Icons.panorama_outlined, b.flexOn, (v) => _useKind('flex', v)),
          if (b.flexOn) ...[
            const SizedBox(height: 12),
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.fromLTRB(14, 4, 4, 4),
              decoration: BoxDecoration(
                  color: const Color(0xFFF3F6FC),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFDDE4EF))),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('Show feet in bill', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600)),
                    Text(b.showFt ? 'ON · 12 × 8 = 96 ft and total feet' : 'OFF · only 12 × 8 ft',
                        style: const TextStyle(fontSize: 12, color: C.mute)),
                  ]),
                ),
                Switch(
                  value: b.showFt,
                  onChanged: (x) => setState(() => b.showFt = x),
                  activeColor: Colors.white,
                  activeTrackColor: const Color(0xFF15803D),
                ),
              ]),
            ),
          ],
          SizedBox(key: _flexTop),
          ..._workPart(),
            if (b.flexOn && b.showFt && b.flexFt > 0)
              Container(
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(color: const Color(0xFFEEF3FF), borderRadius: BorderRadius.circular(12)),
                child: Row(children: [
                  const Expanded(
                      child: Text('Total feet (size × quantity)',
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: C.nv))),
                  Text('${trimNum(b.flexFt)} ft',
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: C.nv)),
                ]),
              ),
          if (_cur == null && _word.keys.any(_on))
            for (final row in _addRows())
              Padding(
                padding: const EdgeInsets.only(bottom: 9),
                child: Row(children: [
                  for (final (i, k) in row.indexed) ...[
                    if (i > 0) const SizedBox(width: 9),
                    Expanded(child: _addBtn(row.length > 2 ? _word[k]! : 'Add ${_word[k]!.toLowerCase()}', () => _next(k))),
                  ],
                ]),
              ),
          for (final (k, t, sub, ic) in const [
            ('offset', 'Offset printing', 'Cards · books · pamphlets', Icons.style_outlined),
            ('mic', micName, 'Voice · auto · battery', null),
            ('auto', autoName, 'Frame · flex on the auto', null),
            ('led', 'LED Work', 'Boards · letters', null),
            ('cutout', 'Cutout Work', 'Flex · vinyl · wood · iron', null),
            ('placard', 'Placards', 'Hand boards', null),
            ('selfie', 'Selfie Booth', 'Choose the items', null),
          ])
            if (_show(k)) ...[
              if (_all) const Padding(padding: EdgeInsets.symmetric(vertical: 14), child: Divider(height: 1, color: C.line)),
              _workSwitch(t, sub, ic, _on(k), (v) => _useKind(k, v), img: _img(k)),
            ],
          if (!_all) ...[
            const SizedBox(height: 6),
            TextButton(
                onPressed: () => setState(() => _all = true),
                child: const Text('+ Add other work', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: C.v))),
          ],
        ]),
        _box('Total & payment', [
          for (var i = 0; i < b.charges.length; i++) _chargeCard(b.charges, i, null),
          _totalBox('Total amount', t.grand, big: true, [
            if (b.offOn || workNames.keys.any(_on)) ...[
              if (b.flexOn) ('Flex printing', b.items.where((i) => i.isFlex).fold(0.0, (a, i) => a + i.total)),
              if (b.offOn) ('Offset printing', _of('offset').fold(0.0, (a, i) => a + i.total)),
              for (final e in workNames.entries)
                if (_on(e.key)) (e.value, b.sumOf(e.key)),
              ('Other charges', b.charges.fold(0.0, (a, c) => a + c.amount) + t.iron + t.other),
            ] else ...[
              ('Work', t.flex),
              ('Design charges', t.design),
              ('Add charges', t.ch + t.iron + t.other),
            ],
            if (b.gstOn) ('GST', t.gst),
          ]),
          const SizedBox(height: 18),
          TextField(
            controller: _adv,
            onChanged: (v) => setState(() => b.adv = v),
            keyboardType: TextInputType.number,
            inputFormatters: [AmountFmt()],
            decoration: const InputDecoration(labelText: 'Advance paid (₹)'),
          ),
          const SizedBox(height: 14),
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(
              color: t.bal <= 0 && t.grand > 0 ? const Color(0xFFEFFAF3) : const Color(0xFFFFF5F5),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                  color: t.bal <= 0 && t.grand > 0 ? const Color(0xFFBFE8CC) : const Color(0xFFFBD5D5)),
            ),
            child: Row(children: [
              Expanded(
                  child: Text('Balance after advance',
                      style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: t.bal <= 0 && t.grand > 0 ? C.ok : const Color(0xFF9B1C1C)))),
              Text(inr(t.bal),
                  style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: t.bal <= 0 && t.grand > 0 ? C.ok : C.red)),
            ]),
          ),
        ]),
        _box('For shop only · not in PDF', bg: const Color(0xFFF7F9FE), [
          _dd('Payment mode', ['Cash', 'UPI / PhonePe / GPay', 'Bank transfer'].contains(b.pMode) ? b.pMode : 'Cash',
              const ['Cash', 'UPI / PhonePe / GPay', 'Bank transfer'], const ['Cash', 'UPI / PhonePe / GPay', 'Bank transfer'],
              (v) => b.pMode = v),
          const SizedBox(height: 12),
          _f('Notes', b.notes, (v) => b.notes = v, lines: 3, hint: 'Anything to remember about this order'),
        ]),
        // at the very end, so that no finger comes to it by mistake
        if (!widget.isNew)
          Padding(
            padding: const EdgeInsets.only(top: 26),
            child: Center(
              child: TextButton.icon(
                onPressed: _delete,
                icon: const Icon(Icons.delete_outline_rounded, size: 20, color: C.red),
                label: const Text('Delete this bill', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: C.red)),
              ),
            ),
          ),
      ],
    );
  }

  Widget _dd(String label, String value, List<String> vals, List<String> labels, ValueChanged<String> on,
      {bool dark = false}) {
    final i = vals.indexOf(value);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: _pickField(label, i >= 0 ? labels[i] : value, () async {
        final v = await _pickList(label, vals, value, labels: labels);
        if (v != null) setState(() => on(v));
      }, dark: dark),
    );
  }

  Widget _pickField(String label, String shown, VoidCallback tap, {bool dark = false}) => InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () {
          FocusScope.of(context).unfocus();
          tap();
        },
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: label,
            suffixIcon: Icon(Icons.keyboard_arrow_down_rounded, color: dark ? Colors.white : C.nv, size: 28),
          ),
          child: Text(shown,
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: dark ? Colors.white : C.ink)),
        ),
      );


  Future<String?> _pickWork(List<String> list, String cur) => _pickList('Work type', list, cur);

  Future<String?> _pickList(String title, List<String> list, String cur, {List<String>? labels}) =>
      showModalBottomSheet<String>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
        builder: (c) => SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * .8),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const SizedBox(height: 10),
              Center(
                child: Container(
                    width: 40, height: 4, decoration: BoxDecoration(color: C.line, borderRadius: BorderRadius.circular(9))),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
                child: Text('Choose ${title.toLowerCase()}',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Color(0xFF111827))),
              ),
              Container(
                height: 3,
                margin: const EdgeInsets.fromLTRB(20, 4, 20, 6),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(9),
                  gradient: const LinearGradient(colors: [C.red, C.v, Color(0x002563EB)]),
                ),
              ),
              Flexible(
                child: ListView(shrinkWrap: true, padding: const EdgeInsets.only(bottom: 12), children: [
                  for (final w in list) ...[
                    if (w != list.first) const Divider(height: 1, indent: 20, endIndent: 20, color: Color(0xFFE6EBF3)),
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                      title: Text(labels == null ? w : labels[list.indexOf(w)],
                          style: TextStyle(
                              fontSize: 16,
                              fontWeight: w == cur ? FontWeight.w700 : FontWeight.w500,
                              color: w == cur ? C.nv : C.ink)),
                      trailing: w == cur ? const Icon(Icons.check_rounded, color: C.nv) : null,
                      tileColor: w == cur ? const Color(0xFFEEF3FF) : null,
                      onTap: () => Navigator.pop(c, w),
                    ),
                  ],
                ]),
              ),
            ]),
          ),
        ),
      );

  static const _tint = {
    'offset': Color(0xFF7C3AED), 'mic': Color(0xFFDC2626), 'auto': Color(0xFF16A34A), 'led': Color(0xFF0891B2), //
    'cutout': Color(0xFFEA580C), 'placard': Color(0xFF0D9488), 'selfie': Color(0xFFDB2777)
  };
  static String _img(String k) => k == 'mic' ? 'auto' : k == 'auto' ? 'k_autop' : 'k_$k';

  Widget _workSwitch(String t, String sub, IconData? ic, bool v, ValueChanged<bool> on, {String img = 'auto'}) => Row(children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
              color: v ? const Color(0xFFE8EFFF) : const Color(0xFFF1F4F8), borderRadius: BorderRadius.circular(12)),
          child: ic == null
              ? Padding(padding: const EdgeInsets.all(5), child: Image.asset('assets/img/$img.png'))
              : Icon(ic, color: v ? C.nv : C.mute, size: 21),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: C.ink)),
            Text(v ? 'ON · $sub' : 'OFF', style: const TextStyle(fontSize: 12.5, color: C.mute)),
          ]),
        ),
        Switch(
          value: v,
          onChanged: (x) => setState(() => on(x)),
          activeColor: Colors.white,
          activeTrackColor: const Color(0xFF15803D),
        ),
      ]);

  String _chargeName(List<String> types, String t) => workCharges.containsValue(types) ? micCharge(t) : chargeNames[t] ?? t;

  /// The flex charges come in two groups: the labour in a list, the rest as small boxes under it.
  Future<String?> _pickCharge(List<String> types, String cur) {
    if (types != chargeTypes) return _pickList('charge', types, cur, labels: [for (final x in types) _chargeName(types, x)]);
    Widget head(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
        child: Text(t, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: C.v)));
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (c) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * .86),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const SizedBox(height: 10),
            Center(
                child: Container(
                    width: 40, height: 4, decoration: BoxDecoration(color: C.line, borderRadius: BorderRadius.circular(9)))),
            const Padding(
                padding: EdgeInsets.fromLTRB(20, 14, 20, 0),
                child: Text('Choose charge',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Color(0xFF111827)))),
            Flexible(
              child: ListView(shrinkWrap: true, padding: const EdgeInsets.only(bottom: 16), children: [
                for (final w in labourTypes) ...[
                  ListTile(
                    dense: true,
                    minTileHeight: 48,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                    title: Text(chargeNames[w] ?? w,
                        style: TextStyle(
                            fontSize: 16, fontWeight: w == cur ? FontWeight.w700 : FontWeight.w500, color: w == cur ? C.nv : C.ink)),
                    trailing: w == cur ? const Icon(Icons.check_rounded, color: C.nv) : null,
                    onTap: () => Navigator.pop(c, w),
                  ),
                  const Divider(height: 1, indent: 20, endIndent: 20, color: Color(0xFFE6EBF3)),
                ],
                head('More'),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 6, 20, 14),
                  child: Wrap(spacing: 9, runSpacing: 9, children: [
                    for (final w in moreCharges)
                      InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => Navigator.pop(c, w),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                          decoration: BoxDecoration(
                              color: w == cur ? const Color(0xFFEEF3FF) : Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: w == cur ? C.nv : const Color(0xFFCBD5E1), width: 1.1)),
                          child: Text(w, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500, color: C.ink)),
                        ),
                      ),
                  ]),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFEEF3FF),
                        foregroundColor: C.nv,
                        minimumSize: const Size.fromHeight(50),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                    onPressed: () => Navigator.pop(c, 'Other'),
                    child: const Text('+ Other charges', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  ),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  /// Closed box with an arrow: picking a name adds that charge under it.
  Widget _addCharge(String label, List<String> types, List<Charge> to, {VoidCallback? then, String qty = '1'}) => InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () async {
          FocusScope.of(context).unfocus();
          final v = await _pickCharge(types, '');
          if (v != null && mounted) {
            setState(() {
              final c = Charge(t: v);
              if (c.perBanner) c.q = qty; // one for every flex
              to.add(c);
              then?.call();
            });
          }
        },
        child: Container(
          height: 50,
          padding: const EdgeInsets.fromLTRB(16, 0, 10, 0),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: C.v, width: 1.3),
          ),
          child: Row(children: [
            Expanded(child: Text(label, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: C.nv))),
            const Icon(Icons.keyboard_arrow_down_rounded, color: C.nv, size: 28),
          ]),
        ),
      );

  /// A small box of a charge. An empty size shows the flex size, which is what the bill prints.
  Widget _cell(Object key, String label, String hint, String v, ValueChanged<String> on, {int flex = 10, bool size = false}) =>
      Expanded(
        flex: flex,
        child: TextFormField(
          key: ValueKey(key),
          initialValue: v,
          onChanged: (x) => setState(() => on(x)),
          autocorrect: false,
          enableSuggestions: false,
          keyboardType: size ? TextInputType.visiblePassword : const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: size ? null : [AmountFmt()],
          decoration: _cellDec(label, hint).copyWith(
              hintStyle: size && hint.isNotEmpty && RegExp(r'\d').hasMatch(hint)
                  ? const TextStyle(fontSize: 16, color: C.ink)
                  : null),
        ),
      );

  Widget _amountBar(String l, double v) => Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(color: const Color(0xFFEEF3FF), borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          Text(l, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: C.mute)),
          const SizedBox(width: 12),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(inr(v), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: C.nv)),
            ),
          ),
        ]),
      );

  BoxDecoration get _subBox => BoxDecoration(
        color: const Color(0xFFF8FAFF),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFD5DEEC)),
      );

  Widget _onOff(String l, bool v, ValueChanged<bool> on) => Row(children: [
        Expanded(child: Text(l, style: const TextStyle(color: C.nv, fontWeight: FontWeight.w600, fontSize: 15))),
        Text(v ? 'ON' : 'OFF',
            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: v ? const Color(0xFF15803D) : C.mute)),
        Switch(
          value: v,
          onChanged: (x) => setState(() => on(x)),
          activeColor: Colors.white,
          activeTrackColor: const Color(0xFF15803D),
        ),
      ]);

  /// White box with the parts in small letters and the total in big ones.
  Widget _totalBox(String title, double total, List<(String, double)> parts, {bool big = false}) => Container(
        padding: EdgeInsets.fromLTRB(16, big ? 15 : 13, 16, big ? 15 : 13),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFD5DEEC)),
          boxShadow: const [BoxShadow(color: Color(0x1A0B2A6B), blurRadius: 12, offset: Offset(0, 4))],
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final (l, v) in parts)
            if (v > 0)
              Padding(
                padding: const EdgeInsets.only(bottom: 7),
                child: Row(children: [
                  Expanded(child: Text(l, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500, color: C.mute))),
                  Text(inr(v), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: C.ink)),
                ]),
              ),
          if (parts.any((p) => p.$2 > 0))
            Container(margin: const EdgeInsets.only(top: 3, bottom: 11), height: 1, color: const Color(0xFFE2E8F0)),
          Row(children: [
            Text(title, style: TextStyle(fontSize: big ? 16.5 : 15.5, fontWeight: FontWeight.w700, color: C.ink)),
            const SizedBox(width: 12),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Text(inr(total),
                    style: TextStyle(fontSize: big ? 26 : 21, fontWeight: FontWeight.w800, color: C.nv)),
              ),
            ),
          ]),
        ]),
      );

  Widget _designBox(Item it) => Container(
        key: ValueKey('design${identityHashCode(it)}'),
        margin: const EdgeInsets.only(top: 14),
        padding: EdgeInsets.fromLTRB(12, 2, 4, it.don ? 13 : 2),
        decoration: _subBox,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _onOff('Design charges', it.don, (x) => it.don = x),
          if (it.don) const SizedBox(height: 10),
          if (it.don) Row(children: [
            if (!it.offset) ...[
              _cell('dz', 'Size (ft)', it.sz.trim(), it.dz, (v) => it.dz = v, size: true),
              const SizedBox(width: 8),
            ],
            if (!it.offset) ...[
              _cell('dq', 'Qty', '1', it.dq, (v) => it.dq = v, flex: 8),
              const SizedBox(width: 8),
            ],
            _cell('dp', 'Price (₹)', '0', it.dp, (v) => it.dp = v),
            const SizedBox(width: 8),
          ]),
          if (it.don && !it.offset)
            Padding(
              padding: const EdgeInsets.only(top: 11, right: 8),
              child: _amountBar('${trimNum(it.designs)} × ₹${trimNum(numOf(it.dp))}', it.design),
            ),
        ]),
      );

  List<String> _chargesOf(Item it) => it.parts ? workCharges[it.k]! : it.offset ? offsetCharges : chargeTypes;

  /// One charge: its name, then size, how many and price. [it] is the flex it belongs to.
  Widget _chargeCard(List<Charge> list, int i, Item? it) {
    final c = list[i];
    bool sized(Charge x) => it != null && it.isFlex && x.hasSize;
    if (i > 0 && sized(c) && c.sameAs(list[i - 1])) return const SizedBox.shrink(); // in the box of the one before
    final group = [c];
    while (sized(c) && i + group.length < list.length && list[i + group.length].sameAs(c)) {
      group.add(list[i + group.length]);
    }
    final other = it == null;
    final sole = it != null && it.parts && _chargesOf(it).length == 1; // nothing to choose from
    final what = (c.t == 'Other' || sole) && it != null; // what it is for is typed
    final remove = TextButton(
      onPressed: () => setState(() => list.removeAt(i)),
      child: const Text('Remove', style: TextStyle(color: C.red, fontWeight: FontWeight.w700)),
    );
    return Container(
      key: ObjectKey(c),
      margin: EdgeInsets.only(top: other ? 0 : 14, bottom: other ? 14 : 0),
      padding: EdgeInsets.fromLTRB(12, other ? 4 : 16, 12, other ? 12 : 4),
      decoration: _subBox,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (other)
          Row(children: [
            Expanded(
                child: Text(c.label, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: C.nv))),
            remove,
          ])
        else if (!sole)
        _pickField('Charge', _chargeName(_chargesOf(it), c.t), () async {
          final v = await _pickCharge(_chargesOf(it), c.isPoleBuy ? 'Sticks rent' : c.t);
          if (v != null && !(c.isPoleBuy && v == 'Sticks rent')) {
            setState(() {
              for (final x in group) {
                x.t = v;
              }
            });
          }
        }),
        if (c.isSticks || c.isPoleBuy) ...[
          const SizedBox(height: 12),
          Row(children: [
            for (final (k, l) in const [('Sticks rent', 'Rent'), ('Sticks buy', 'Buy')]) ...[
              if (k == 'Sticks buy') const SizedBox(width: 12),
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => setState(() => c.t = k),
                  child: Container(
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: c.t == k ? C.nv : Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: c.t == k ? C.nv : const Color(0xFFCBD5E1)),
                    ),
                    child: Text(l,
                        style: TextStyle(
                            fontSize: 15.5, fontWeight: FontWeight.w600, color: c.t == k ? Colors.white : C.ink)),
                  ),
                ),
              ),
            ],
          ]),
        ],
        SizedBox(height: other ? 8 : sole ? 2 : 15),
        if (what) ...[
          TextFormField(
            key: const ValueKey('what'),
            initialValue: c.m,
            onChanged: (v) => setState(() => c.m = v),
            textCapitalization: TextCapitalization.words,
          inputFormatters: [NameFmt()],
            autocorrect: false,
            enableSuggestions: false,
            decoration: _cellDec(
                switch (c.t) { 'Extra fitting' when sole => 'What is needed?', 'Item' => 'Item name', _ => 'What is it for?' },
                switch (c.t) { 'Extra fitting' when sole => 'Clamps, wire', 'Item' => 'Name board', _ => 'Night work' }),
          ),
          const SizedBox(height: 15),
        ],
        for (final (k, x) in group.indexed)
          KeyedSubtree(
            key: ObjectKey(x),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (k > 0) ...[
                const SizedBox(height: 14),
                const SizedBox(height: 1, width: double.infinity, child: CustomPaint(painter: _Dashes(Color(0xFFCBD5E1)))),
                const SizedBox(height: 20),
              ],
              ..._chargeRow(x, it, other: other, what: what, first: k == 0),
              if (k > 0)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => setState(() => list.remove(x)),
                    child: const Text('Remove this size', style: TextStyle(color: C.red, fontWeight: FontWeight.w700)),
                  ),
                ),
            ]),
          ),
        if (sized(c)) ...[
          SizedBox(height: group.length > 1 ? 2 : 12),
          SizedBox(
            height: 46,
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                  foregroundColor: C.nv,
                  backgroundColor: Colors.white,
                  side: const BorderSide(color: Color(0xFF9DB2DC), width: 1.2),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
              onPressed: () => setState(() => list.insert(i + group.length, Charge(t: c.t, m: c.m))),
              child: const Text('+ Another size', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            ),
          ),
        ],
        if (!other)
          Align(
            alignment: Alignment.centerRight,
            child: group.length == 1
                ? remove
                : TextButton(
                    onPressed: () => setState(() => list.removeWhere(group.contains)),
                    child: const Text('Remove all sizes', style: TextStyle(color: C.red, fontWeight: FontWeight.w700)),
                  ),
          ),
      ]),
    );
  }

  /// Size, quantity and price of a charge, with what it comes to.
  List<Widget> _chargeRow(Charge c, Item? it, {required bool other, required bool what, required bool first}) {
    const gap = SizedBox(width: 8);
    return [
        Row(children: [
          if (c.hasSize && it?.parts != true) ...[
            _cell('sz', 'Size (ft)', !first || it == null || it.offset || it.sz.trim().isEmpty ? '' : it.sz.trim(), c.sz, (v) => c.sz = v,
                flex: 11, size: true),
            gap,
          ],
          if (!what || c.qty != 1) ...[
            _cell('q', c.isRent ? 'Days' : (c.isAuto ? 'Autos' : (c.isSticks || c.isPoleBuy ? 'Poles' : 'Qty')), '1', c.q, (v) => c.q = v,
                flex: c.hasSize || c.perDay ? 8 : 10),
            gap,
          ],
          if (c.perDay) ...[_cell('d', 'Days', '1', c.d, (v) => c.d = v, flex: 8), gap],
          _cell('r', other || what ? 'Amount (₹)' : (c.isRent || c.perDay ? '₹ / day' : 'Price (₹)'), '0', c.r,
              (v) => c.r = v),
        ]),
        const SizedBox(height: 11),
        _amountBar(what && c.qty == 1 ? (c.t == 'Item' ? 'Item' : _chargeName(const [], c.t)) : '${c.qtyText.replaceFirst(RegExp(r' nos$'), '')} × ₹${trimNum(numOf(c.r))}', c.amount),
    ];
  }

  Widget _addBtn(String l, VoidCallback on) => OutlinedButton.icon(
        onPressed: on,
        icon: const Icon(Icons.add_rounded, size: 20),
        label: FittedBox(fit: BoxFit.scaleDown, child: Text(l, style: const TextStyle(fontWeight: FontWeight.w700))),
        style: OutlinedButton.styleFrom(
          foregroundColor: C.v,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          minimumSize: const Size.fromHeight(48),
          side: const BorderSide(color: C.v, width: 1.5),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      );

  List<List<String>> _addRows() {
    final l = _word.keys.where(_on).toList();
    if (l.length == 4) return [l.sublist(0, 2), l.sublist(2)];
    return [for (var i = 0; i < l.length; i += 3) l.skip(i).take(3).toList()];
  }

  Widget _workForm(Item it) {
    final key = ValueKey('mic${identityHashCode(it)}'), first = it == _cur ? _firstField : null;
    void changed() => setState(() {});
    void adv(String v) => setState(() => b.adv = v);
    final bal = b.t.bal, alone = b.items.where(b.useItem).length == 1, types = _chargesOf(it);
    final extra = [
      for (var k = 0; k < it.ch.length; k++) _chargeCard(it.ch, k, it),
      const SizedBox(height: 14),
      if (types.length > 1)
        _addCharge('+ Add charge', types, it.ch)
      else
        _addBtn(switch (it.k) { 'led' => 'Add tool', 'selfie' => 'Add item', _ => 'Add charge' },
            () => setState(() => it.ch.add(Charge(t: types.first)))),
    ];
    return it.mic || it.auto
        ? MicForm(key: key, it: it, first: first, changed: changed, adv: _adv, onAdv: adv, bal: bal, alone: alone, extra: extra)
        : WorkForm(key: key, it: it, first: first, changed: changed, adv: _adv, onAdv: adv, bal: bal, alone: alone, extra: extra);
  }

  /// The finished flexes in one drop-down, the offset works in another, then the open one.
  List<Widget> _workPart() {
    final open = _edit ? _back : _cur;
    return [
      for (final k in _word.keys)
        if (_on(k)) _fold(k, _of(k).where((i) => i != open).toList()),
      if (_cur != null && b.items.contains(_cur)) _itemCard(b.items.indexOf(_cur!)),
    ];
  }

  Widget _fold(String k, List<Item> l) {
    if (l.isEmpty) return const SizedBox();
    final open = _list == k;
    final flex = k == 'flex';
    final n = l.length;
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFF),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: open ? const Color(0xFFA9BEF2) : const Color(0xFFCBD5E1)),
      ),
      child: Material(
        color: Colors.transparent,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          InkWell(
            onTap: () {
              FocusScope.of(context).unfocus();
              setState(() {
                _list = open ? '' : k;
                _sel = null;
              });
            },
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 11, 10, 11),
              child: Row(children: [
                Container(
                    width: 4,
                    height: 34,
                    margin: const EdgeInsets.only(right: 11),
                    decoration: BoxDecoration(
                        color: flex ? C.v : _tint[k] ?? C.v, borderRadius: BorderRadius.circular(9))),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(n == 1 ? '${_titleOf(l.first)}  ·  ${_nameOf(l.first)}' : '${_titleOf(l.first)} - ${_noOf(l.last)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: C.nv)),
                    const SizedBox(height: 1),
                    Text(
                        open
                            ? 'Tap the pen to edit'
                            : flex
                                ? '$n ${n == 1 ? 'flex' : 'flexes'} added'
                                : k == 'auto'
                                    ? '$n auto ${n == 1 ? 'publicity' : 'publicities'} added'
                                : k == 'mic'
                                    ? '$n ${n == 1 ? 'announcement' : 'announcements'} added'
                                    : '$n ${k == 'offset' ? 'offset ' : ''}${n == 1 ? 'work' : 'works'} added',
                        style: const TextStyle(fontSize: 12.5, color: C.mute)),
                  ]),
                ),
                const SizedBox(width: 10),
                Text(inr0(l.fold(0.0, (a, i) => a + i.total)),
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: C.nv)),
                const SizedBox(width: 4),
                AnimatedRotation(
                  turns: open ? .5 : 0,
                  duration: const Duration(milliseconds: 200),
                  child: const Icon(Icons.keyboard_arrow_down_rounded, color: C.nv, size: 28),
                ),
              ]),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: !open
                ? const SizedBox(width: double.infinity)
                : Column(children: [
                    for (final it in l) ...[
                      const Divider(height: 1, indent: 14, endIndent: 14, color: C.line),
                      InkWell(
                        onTap: () => setState(() => _sel = it),
                        child: Container(
                          color: it == (_sel ?? _cur) ? const Color(0xFFDCE8FF) : null,
                          padding: const EdgeInsets.fromLTRB(14, 5, 8, 5),
                          child: Row(children: [
                            CircleAvatar(
                              radius: 13,
                              backgroundColor: const Color(0xFFE3EBFF),
                              child: Text('${_noOf(it)}',
                                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: C.nv)),
                            ),
                            const SizedBox(width: 11),
                            Expanded(
                              child: Text(_nameOf(it),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500, color: C.ink)),
                            ),
                            const SizedBox(width: 8),
                            Text(inr0(it.total),
                                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: C.nv)),
                            const SizedBox(width: 5),
                            IconButton(
                              key: ValueKey('pen-$k-${_noOf(it)}'),
                              onPressed: () => _editItem(it),
                              style: IconButton.styleFrom(
                                  backgroundColor: it == (_sel ?? _cur) ? Colors.white : const Color(0xFFEAF0FF),
                                  minimumSize: const Size(38, 38),
                                  padding: EdgeInsets.zero),
                              icon: const Icon(Icons.edit_outlined, size: 19, color: C.v),
                            ),
                          ]),
                        ),
                      ),
                    ],
                  ]),
          ),
        ]),
      ),
    );
  }

  /// First step of an offset work: which one is it?
  Widget _offsetPick(Item it) {
    Widget one(String l, VoidCallback on) => Expanded(
          child: OutlinedButton(
            onPressed: on,
            style: OutlinedButton.styleFrom(
              foregroundColor: C.nv,
              backgroundColor: Colors.white,
              minimumSize: const Size.fromHeight(50),
              padding: const EdgeInsets.symmetric(horizontal: 6),
              side: const BorderSide(color: Color(0xFFCBD5E1), width: 1.2),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
            ),
            child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(l, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600))),
          ),
        );
    final l = [
      for (final x in offsetTypes)
        one(x, () {
          _pickOffset(it, x);
          _typeHere();
        }),
      one('+ Other', () {
        setState(() => _own = it);
        _typeHere();
      }),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Text('What work is it?', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: C.mute)),
      for (var i = 0; i < l.length; i += 2)
        Padding(
          padding: const EdgeInsets.only(top: 9),
          child: Row(children: [l[i], const SizedBox(width: 9), if (i + 1 < l.length) l[i + 1] else const Expanded(child: SizedBox())]),
        ),
    ]);
  }

  static const _typeIt = 'Type it';
  static const _leave0 = 'Leave empty';

  /// A box that opens a list; anything else can be typed.
  Widget _optField(OffsetField f, String v, ValueChanged<String> on) => InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () async {
          FocusScope.of(context).unfocus();
          var x = await _pickList(f.label, [...f.opts, if (v.isNotEmpty && !f.opts.contains(v)) v, _typeIt, if (v.isNotEmpty) _leave0], v);
          if (x == null || !mounted) return;
          if (x == _typeIt) {
            final c = TextEditingController(text: v);
            x = await showDialog<String>(
              context: context,
              builder: (d) => AlertDialog(
                title: Text(f.label),
                content: TextField(controller: c, autofocus: true, onSubmitted: (t) => Navigator.pop(d, t)),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')),
                  FilledButton(onPressed: () => Navigator.pop(d, c.text), child: const Text('OK')),
                ],
              ),
            );
            if (x == null || !mounted) return;
          }
          final y = x == _leave0 ? '' : x.trim();
          setState(() => on(y));
        },
        child: InputDecorator(
          decoration: _cellDec(f.label, '').copyWith(
            suffixIcon: const Icon(Icons.keyboard_arrow_down_rounded, color: C.nv, size: 26),
            suffixIconConstraints: const BoxConstraints(minWidth: 38),
          ),
          child: Text(v.isEmpty ? 'Choose' : v,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: v.isEmpty ? const Color(0xFF94A3B8) : C.ink)),
        ),
      );

  /// The boxes that this offset work needs, then how many and the price.
  List<Widget> _offsetFields(Item it, (TextEditingController, TextEditingController, TextEditingController, TextEditingController) c) {
    final sp = it.spec ?? offsetOther;
    Widget field(OffsetField f) {
      final v = f.k == 'sz' ? it.sz : it.o[f.k] ?? '';
      void put(String x) {
        if (f.k == 'sz') {
          it.sz = x;
        } else if (x.trim().isEmpty) {
          it.o.remove(f.k);
        } else {
          it.o[f.k] = x;
        }
      }

      if (f.opts.isNotEmpty) return _optField(f, v, put);
      return TextFormField(
        key: ValueKey('${it.d}-${f.k}-${identityHashCode(it)}'),
        initialValue: v,
        onChanged: (x) => setState(() => put(x)),
        autocorrect: false,
        enableSuggestions: false,
        keyboardType: f.number ? TextInputType.number : TextInputType.visiblePassword,
        decoration: _cellDec(f.label, f.k == 'sz' ? (it.spec == null ? 'A4' : '7 x 7') : f.k == 'no' ? '101' : ''),
      );
    }

    final n = numOf(it.q), many = trimNum(n);
    Widget money(String k, String l, String v, ValueChanged<String> on) => TextFormField(
          key: ValueKey('$k${identityHashCode(it)}'),
          initialValue: v,
          onChanged: (x) => setState(() => on(x)),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [AmountFmt()],
          decoration: _cellDec(l, ''),
        );
    final boxes = [
      money('design', 'Design charge (₹)', it.dp, (x) {
        it.dp = x;
        it.don = x.isNotEmpty;
      }),
      for (final t in sp.money)
        money(t, '$t (₹)', _boxed(it, t)?.r ?? '', (x) {
          final c = _boxed(it, t);
          if (x.isEmpty) {
            it.ch.remove(c);
          } else if (c != null) {
            c.r = x;
          } else {
            it.ch.add(Charge(t: t, r: x));
          }
          it.con = it.ch.isNotEmpty;
        }),
    ];
    final word = it.spec == null || sp.qty == 'Quantity' ? '${sp.one}s' : sp.qty.toLowerCase();
    return [
      for (final row in sp.rows) ...[
        const SizedBox(height: 16),
        Row(children: [
          for (final f in row) ...[if (f != row.first) const SizedBox(width: 10), Expanded(child: field(f))],
        ]),
      ],
      const SizedBox(height: 16),
      Row(children: [
        for (final (k, l, ctl, on) in <(String, String, TextEditingController, ValueChanged<String>)>[
          ('q', sp.qty, c.$2, (v) => it.q = v),
          ('r', it.lot ? 'Price (₹)' : '₹ / ${sp.one}', c.$3, (v) => it.r = v),
        ]) ...[
          if (k == 'r') const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: ctl,
              onChanged: (v) => setState(() => on(v)),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [AmountFmt()],
              decoration: _cellDec(l, '0'),
            ),
          ),
        ],
      ]),
      if (it.lastNo > 0)
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
          child: Text('Numbers ${it.o['no']} to ${it.lastNo}',
              style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: Color(0xFF0F7A3A))),
        ),
      const SizedBox(height: 18),
      const SizedBox(height: 1, width: double.infinity, child: CustomPaint(painter: _Dashes(Color(0xFFCBD5E1)))),
      const SizedBox(height: 18),
      for (var k = 0; k < boxes.length; k += 2) ...[
        if (k > 0) const SizedBox(height: 16),
        Row(children: [
          Expanded(child: boxes[k]),
          if (k + 1 < boxes.length) ...[const SizedBox(width: 10), Expanded(child: boxes[k + 1])],
        ]),
      ],
      for (var k = 0; k < it.ch.length; k++)
        if (!sp.money.any((t) => _boxed(it, t) == it.ch[k])) _chargeCard(it.ch, k, it),
      const SizedBox(height: 14),
      _addCharge('+ Another charge', offsetCharges, it.ch, then: () => it.con = true),
      const SizedBox(height: 14),
      _amountBar(
          it.design + it.charges > 0
              ? [
                  trimNum(it.amount),
                  if (it.design > 0) trimNum(it.design),
                  for (final c in it.ch)
                    if (c.amount > 0) trimNum(c.amount)
                ].join(' + ')
              : it.lot
                  ? '$many $word'
                  : '$many ${n == 1 ? sp.one : word} × ₹${trimNum(numOf(it.r))}',
          it.total),
    ];
  }

  /// The charge that is typed in a box of its own, if there is one.
  Charge? _boxed(Item it, String t) => it.ch.where((c) => c.t == t && c.qty == 1 && c.m.isEmpty).firstOrNull;

  String _nameOf(Item i) => i.m.trim().isNotEmpty
      ? i.m.trim()
      : (i.d.trim().isNotEmpty ? '${i.d.trim()}${i.sz.trim().isEmpty ? '' : ' ${i.sz.trim()}'}' : 'Flex');

  InputDecoration _cellDec(String l, String h) => InputDecoration(
      labelText: l,
      hintText: h,
      floatingLabelBehavior: FloatingLabelBehavior.always,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14));

  Widget _itemCard(int i) {
    final it = b.items[i];
    final c = _items[i];
    final no = b.items.take(i + 1).where((x) => x.k == it.k).length;
    final edit = _edit && it == _cur;
    final pick = it.offset && it.d.trim().isEmpty && it != _own && it.empty;
    final typed = it.offset && it.spec == null; // the name of the work is typed
    return Container(
      key: ValueKey('card${identityHashCode(it)}'),
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
      decoration: BoxDecoration(
        color: const Color(0xFFFCFDFF),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: edit ? C.v : const Color(0xFFCBD5E1), width: edit ? 1.5 : 1),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          if (it.parts)
            Padding(
                padding: const EdgeInsets.only(right: 10),
                child: Image.asset('assets/img/${_img(it.k)}.png', width: 42)),
          Text('${edit ? 'Edit ' : ''}${it.parts ? it.d : it.offset ? 'Offset' : 'Flex'} $no',
              style: TextStyle(color: it.offset ? const Color(0xFF5B21B6) : C.ink, fontWeight: FontWeight.w600)),
          const Spacer(),
          if (b.items.length > 1 || !it.isFlex)
            TextButton(
              onPressed: () => _removeItem(it),
              child: const Text('Remove', style: TextStyle(color: C.red, fontWeight: FontWeight.w700)),
            ),
        ]),
        const SizedBox(height: 10),
        if (pick) _offsetPick(it) else ...[
        if (it.parts) _workForm(it)
        else ...[
        if (it.offset && !typed)
          _pickField('Work type', it.d, () async {
            final v = await _pickWork(offsetTypes, it.d);
            if (v != null) _pickOffset(it, v);
          })
        else
        TextField(
          controller: c.$1,
          focusNode: it == _cur && (!it.offset || typed) ? _firstField : null,
          onChanged: (v) => setState(() => it.d = v),
          textCapitalization: TextCapitalization.words,
          inputFormatters: [NameFmt()],
          autocorrect: false,
          enableSuggestions: false,
          decoration: InputDecoration(
            labelText: 'Work type',
            hintText: 'Pick from list or type',
            suffixIcon: IconButton(
              icon: const Icon(Icons.keyboard_arrow_down_rounded, color: C.nv, size: 28),
              onPressed: () async {
                FocusScope.of(context).unfocus();
                final v = await _pickWork(it.offset ? offsetTypes : workTypes, it.d);
                if (v != null && it.offset) {
                  _pickOffset(it, v);
                } else if (v != null) {
                  setState(() {
                    it.d = v;
                    c.$1.text = v;
                  });
                }
              },
            ),
          ),
        ),
        const SizedBox(height: 12),
        TextFormField(
          key: ObjectKey(it),
          initialValue: it.m,
          focusNode: it == _cur && it.offset && !typed ? _firstField : null,
          onChanged: (v) => setState(() => it.m = v),
          textCapitalization: TextCapitalization.words,
          inputFormatters: [NameFmt()],
          autocorrect: false,
          enableSuggestions: false,
          decoration: InputDecoration(
              labelText: it.offset ? (it.spec ?? offsetOther).who : 'Banner for (name / function)',
              hintText: it.offset ? (it.d == 'Wedding Cards' ? 'Ravi weds Sita' : 'Sri Sai Medicals') : 'Birthday - Ravi, Shop opening...'),
        ),
        if (it.offset) ...[
          ..._offsetFields(it, c),
        ] else ...[
        const SizedBox(height: 16),
        Row(children: [
          Expanded(
            flex: 11,
            child: TextField(
              controller: c.$2,
              onChanged: (v) => setState(() => it.sz = v),
              autocorrect: false,
              enableSuggestions: false,
              keyboardType: TextInputType.visiblePassword,
              decoration: _cellDec('Size (ft)', '10 x 4'),
            ),
          ),
          const SizedBox(width: 8),
          if (!it.perSqft) ...[
            Expanded(
              flex: 8,
              child: TextField(
                controller: c.$4,
                onChanged: (v) => setState(() => it.q = v),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [AmountFmt()],
                decoration: _cellDec('Qty', '1'),
              ),
            ),
            const SizedBox(width: 8),
          ],
          Expanded(
            flex: 10,
            child: TextField(
              controller: c.$3,
              onChanged: (v) => setState(() => it.r = v),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [AmountFmt()],
              decoration: _cellDec(it.perSqft ? '₹ / sq.ft' : 'Price (₹)', '0'),
            ),
          ),
        ]),
        const SizedBox(height: 14),
        TextFormField(
          key: ValueKey('pass${identityHashCode(it)}'),
          initialValue: it.o['pass'] ?? '',
          onChanged: (v) => v.trim().isEmpty ? it.o.remove('pass') : it.o['pass'] = v.trim(),
          maxLength: 12,
          keyboardType: TextInputType.number,
          decoration: _cellDec('Pass, for the printing operator (optional)', '6').copyWith(counterText: ''),
        ),
        if (b.showFt && !it.perSqft && it.w * it.h > 0)
          Padding(
            padding: const EdgeInsets.fromLTRB(2, 9, 2, 0),
            child: Text('${trimNum(it.w)} × ${trimNum(it.h)} = ${trimNum(it.w * it.h)} ft',
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Color(0xFF0F7A3A))),
          ),
        const SizedBox(height: 12),
        Container(
          height: 46,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(color: const Color(0xFFEEF3FF), borderRadius: BorderRadius.circular(12)),
          child: Row(children: [
            Text(
                it.perSqft
                    ? '${trimNum(it.area)} sq.ft × ₹${trimNum(numOf(it.r))}'
                    : '${trimNum(it.pieces)} × ₹${trimNum(numOf(it.r))}',
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: C.mute)),
            const SizedBox(width: 12),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Text(inr(it.amount),
                    style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: C.nv)),
              ),
            ),
          ]),
        ),
        ],
        if (it.isFlex) ...[
        _designBox(it),
        Container(
          margin: const EdgeInsets.only(top: 14),
          padding: const EdgeInsets.fromLTRB(12, 2, 4, 2),
          decoration: _subBox,
          child: _onOff('Add charges', it.con, (x) => it.con = x),
        ),
        if (it.con) ...[
          for (var k = 0; k < it.ch.length; k++) _chargeCard(it.ch, k, it),
          const SizedBox(height: 14),
          _addCharge(it.ch.isEmpty ? 'Choose charge' : 'Choose another charge', chargeTypes, it.ch, qty: trimNum(it.pieces)),
        ],
        if (it.design + it.charges > 0) ...[
          const SizedBox(height: 14),
          _totalBox('Flex $no total', it.total, [
            ('Flex printing', it.amount),
            ('Design charges', it.design),
            ('Add charges', it.charges),
          ]),
        ],
        ],
        ],
        const SizedBox(height: 14),
        if (edit)
          PrimaryBtn(_back == null ? 'Update' : 'Update, back to ${_titleOf(_back!)}', onTap: () {
            _done();
            donePop(context, 'Updated successfully');
          })
        else
          Row(children: [
            Expanded(flex: 10, child: PrimaryBtn('Done', outline: true, onTap: _done)),
            const SizedBox(width: 10),
            Expanded(flex: 15, child: PrimaryBtn('+ Next ${_word[it.k]!.toLowerCase()}', onTap: () => _next(it.k))),
          ]),
        ],
      ]),
    );
  }
}


/// RGBA page to JPG. Clear areas become white, JPG has no transparency.
/// The empty part of the page under the bill is cut out, so the photo is just the bill.
Uint8List _toJpg((Uint8List, int, int) x) {
  final (px, pw, h) = x;
  const side = 0;
  final w = pw;
  final rgb = Uint8List(w * h * 3);
  for (var y = 0, o = 0; y < h; y++) {
    for (var i = (y * pw + side) * 4, e = i + w * 4; i < e; i += 4) {
      final a = px[i + 3];
      for (var k = 0; k < 3; k++) {
        rgb[o++] = a == 255 ? px[i + k] : (px[i + k] * a + 255 * (255 - a)) ~/ 255;
      }
    }
  }
  final row = w * 3;
  final gap = h * 22 ~/ 842;
  bool blank(int y) {
    for (var i = y * row; i < (y + 1) * row; i++) {
      if (rgb[i] < 245) return false;
    }
    return true;
  }

  // the widest empty band of the page (between the signatures and the terms)
  var from = 0, len = 0;
  for (var y = 0, start = 0; y <= h; y++) {
    if (y < h && blank(y)) continue;
    if (y - start > len) {
      from = start;
      len = y - start;
    }
    start = y + 1;
  }
  if (len <= gap) {
    return img.encodeJpg(img.Image.fromBytes(width: w, height: h, bytes: rgb.buffer, numChannels: 3), quality: 95);
  }
  final cut = len - gap;
  final fit = Uint8List((h - cut) * row)
    ..setRange(0, from * row, rgb)
    ..setRange(from * row, (h - cut) * row, rgb, (from + cut) * row);
  return img.encodeJpg(img.Image.fromBytes(width: w, height: h - cut, bytes: fit.buffer, numChannels: 3), quality: 95);
}

final offsetTypes = offsetSpecs.keys.toList();

const workTypes = [
  'Flex Banner',
  'Black Back Flex',
  'Star Flex',
  'Backlit Flex',
  'Vinyl Printing',
  'One Way Vision',
  'Radium',
  'Clear Film',
  'Cloth Printing',
  'Sun Board Printing',
  'ACP Board',
  'Glow Sign Board',
  'LED Board',
  'Sticker Printing',
  'Canvas Printing',
  'Wall Poster',
  'Cutout',
];

/// The bill page, sharp enough to read when it is made bigger.
/// The whole bill first ('' as its key), then the ones it is made of.
Future<String?> whichBill(BuildContext context, String sub, List<(String, String, String, String, double)> l) =>
    sheet<String>(context, title: 'Which bill?', sub: sub, children: [
      Builder(builder: (c) {
        Widget row((String, String, String, String, double) x) {
          final (key, icon, t, small, v) = x;
          return Padding(
            padding: const EdgeInsets.only(top: 9),
            child: Material(
              color: key.isEmpty ? const Color(0xFFF3F7FF) : Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(17),
                  side: BorderSide(color: key.isEmpty ? C.v : const Color(0xFFDDE4F0), width: 1.3)),
              child: InkWell(
                borderRadius: BorderRadius.circular(17),
                onTap: () => Navigator.pop(c, key),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(9, 9, 10, 9),
                  child: Row(children: [
                    KindIcon(icon, size: 48),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(t, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600, color: C.nv)),
                        if (small.isNotEmpty) Text(small, style: const TextStyle(fontSize: 13, color: Color(0xFF475569))),
                      ]),
                    ),
                    const SizedBox(width: 8),
                    Text(inrC(v), style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700, color: C.nv)),
                    const Icon(Icons.chevron_right_rounded, color: C.nv),
                  ]),
                ),
              ),
            ),
          );
        }

        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          row(l.first),
          const Padding(
              padding: EdgeInsets.fromLTRB(3, 16, 0, 2),
              child: Text('Only one of them', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: Color(0xFF475569)))),
          for (final x in l.skip(1)) row(x),
        ]);
      }),
    ]);

/// Download, WhatsApp and share: the same for one bill and for bills put together.
mixin _Sending<T extends StatefulWidget> on State<T> {
  Widget? _paidBar() => null;
  Widget _sendBar() => Container(
        decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: C.line))),
        padding: EdgeInsets.fromLTRB(16, 10, 16, 10 + MediaQuery.of(context).padding.bottom),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
                if (_paidBar() case final x?) ...[x, const SizedBox(height: 10)],
                Row(children: [
                  Expanded(
                      child: _pdfBtn(const Icon(Icons.download_rounded, size: 21), 'Download PDF', C.nv, () => _keep(jpg: false))),
                  const SizedBox(width: 10),
                  Expanded(
                      child: _pdfBtn(const Icon(Icons.download_rounded, size: 21), 'Download JPG', C.v, () => _keep(jpg: true))),
                ]),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(
                      child: _pdfBtn(Image.asset('assets/img/wa_white.png', width: 21, height: 21), 'WhatsApp',
                          const Color(0xFF15803D), _whatsApp)),
                  const SizedBox(width: 10),
                  Expanded(
                      child: kIsWeb
                          ? _pdfBtn(const Icon(Icons.print_outlined, size: 21), 'Print', const Color(0xFF0E7490), _printIt)
                          : _pdfBtn(const Icon(Icons.share_outlined, size: 20), 'Share', const Color(0xFF0E7490), _share)),
                ]),
              ]),
      );

  Widget _pdfBtn(Widget ic, String l, Color c, VoidCallback f) => SizedBox(
        height: 48,
        child: FilledButton(
          style: FilledButton.styleFrom(
              backgroundColor: c,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
          onPressed: f, // only the pressed one shows that it is working
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (_busy == l)
                const SizedBox(
                    width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
              else
                ic,
              const SizedBox(width: 7),
              Text(l, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600)),
            ]),
          ),
        ),
      );

  String? _busy; // label of the button that is working

  Future<Uint8List> _pdfOf(String kind);
  String _fileOf(String kind);

  /// Which of the bills is wanted: '' is the whole one, null when it was closed.
  Future<String?> _askKind(String what);

  /// The bill as a file: the PDF itself, or its page as a JPG photo.
  Future<BillFile> _file(bool jpg, String kind) async {
    final pdf = await _pdfOf(kind);
    if (!jpg) return BillFile(pdf, _fileOf(kind));
    final big = kIsWeb ? null : await BillFile.photo8k(pdf);
    if (big != null) return BillFile(big, _fileOf(kind).replaceFirst(RegExp(r'\.pdf$'), '.jpg'));
    final page = await Printing.raster(pdf, pages: const [0], dpi: 300).first; // HD on WhatsApp
    final bytes = await compute(_toJpg, (page.pixels, page.width, page.height));
    return BillFile(bytes, _fileOf(kind).replaceFirst(RegExp(r'\.pdf$'), '.jpg'));
  }

  Future<T?> _run<T>(String button, Future<T> Function() job) async {
    if (_busy != null) return null;
    setState(() => _busy = button);
    try {
      return await job();
    } catch (_) {
      if (mounted) toast(context, 'Could not make the file. Try again.');
      return null;
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _keep({required bool jpg}) async {
    var saved = false;
    if (_busy != null) return;
    final kind = await _askKind(jpg ? 'Download JPG' : 'Download PDF');
    if (kind == null || !mounted) return;
    final f = await _run(jpg ? 'Download JPG' : 'Download PDF', () async {
      final f = await _file(jpg, kind);
      if (kIsWeb) {
        // on a computer the browser keeps it in Downloads
        await XFile.fromData(f.bytes, mimeType: f.mime, name: f.name).saveTo(f.name);
        return f;
      }
      try {
        final dir = Directory('/storage/emulated/0/Download/Maniraj');
        await dir.create(recursive: true);
        await File('${dir.path}/${f.name}').writeAsBytes(f.bytes, flush: true);
        saved = true;
      } catch (_) {
        // older phones do not allow it: system "Save as PDF" for the PDF, sending for the photo
        if (!jpg) await Printing.layoutPdf(onLayout: (_) async => f.bytes, name: f.name);
      }
      return f;
    });
    if (kIsWeb && f != null && mounted) return toast(context, 'Downloaded');
    if (f == null || !mounted || (!saved && !jpg)) return;
    await _after(f, saved);
  }

  /// After a download: send it on WhatsApp or share it.
  Future<void> _after(BillFile f, bool saved) async {
    final kind = f.jpg ? 'JPG' : 'PDF';
    final v = await sheet<String>(context,
        title: saved ? '$kind downloaded' : '$kind ready',
        sub: saved ? 'Saved in Download / Maniraj' : 'This phone did not allow saving. Send it from here.',
        children: [
          Builder(
            builder: (c) => Column(children: [
              for (final (k, l, ic, col) in [
                ('wa', 'Send on WhatsApp', Image.asset('assets/img/wa_white.png', width: 22, height: 22),
                    const Color(0xFF15803D)),
                ('share', 'Share', const Icon(Icons.share_outlined, size: 21), const Color(0xFF0E7490)),
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                          backgroundColor: col,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                      onPressed: () => Navigator.pop(c, k),
                      icon: ic,
                      label: Text(l, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600)),
                    ),
                  ),
                ),
            ]),
          ),
        ]);
    if (v == null || !mounted) return;
    try {
      if (v == 'wa') {
        await _toWhatsApp(f);
      } else {
        await _shareFile(f);
      }
    } catch (_) {
      if (mounted) toast(context, 'Could not send the file. Try again.');
    }
  }

  Future<void> _shareFile(BillFile f) =>
      Share.shareXFiles([XFile.fromData(f.bytes, name: f.name, mimeType: f.mime)]);

  /// The computer's own print page, with the printer to choose.
  Future<void> _printIt() async {
    final kind = await _askKind('Print');
    if (kind == null || !mounted) return;
    await _run('Print', () async {
      final f = await _file(false, kind);
      await Printing.layoutPdf(onLayout: (_) async => f.bytes, name: f.name);
    });
  }

  /// Straight into WhatsApp, where the customer is picked. Without WhatsApp: the usual share list.
  Future<void> _toWhatsApp(BillFile f) async {
    if (kIsWeb) {
      // a browser cannot put a file into WhatsApp by itself: it is downloaded, and WhatsApp Web opens to drop it in
      await XFile.fromData(f.bytes, mimeType: f.mime, name: f.name).saveTo(f.name);
      if (mounted) toast(context, 'Downloaded. Drop it into the WhatsApp chat.');
      return openUrl('https://web.whatsapp.com/');
    }
    final apps = await BillFile.whatsApps();
    if (!mounted) return;
    var app = apps.firstOrNull;
    if (apps.length > 1) {
      app = await pickSheet(context, 'WhatsApp', apps, '',
          labels: [for (final a in apps) a.endsWith('w4b') ? 'WhatsApp Business' : 'WhatsApp']);
      if (app == null) return;
    }
    if (app == null || !await f.sendTo(app)) await _shareFile(f);
  }

  Future<bool?> _askJpg() async {
    final v = await pickSheet(context, 'File to send', const ['jpg', 'pdf'], '', labels: const ['JPG photo', 'PDF file']);
    return v == null ? null : v == 'jpg';
  }

  Future<void> _whatsApp() => _send('WhatsApp', _toWhatsApp);
  Future<void> _share() => _send('Share', _shareFile);

  Future<void> _send(String button, Future<void> Function(BillFile) to) async {
    if (_busy != null) return;
    final kind = await _askKind(button);
    if (kind == null || !mounted) return;
    final jpg = await _askJpg();
    if (jpg == null || !mounted) return;
    await _run(button, () async => to(await _file(jpg, kind)));
  }
}

/// Several bills of one customer as one bill: seen here, then sent.
class JoinedPage extends StatefulWidget {
  final Joined joined;
  const JoinedPage(this.joined, {super.key});
  @override
  State<JoinedPage> createState() => _JoinedPageState();
}

class _JoinedPageState extends State<JoinedPage> with _Sending<JoinedPage> {
  Joined get j => widget.joined;
  Bill _one(String id) => j.all.firstWhere((b) => b.id == id);
  bool get _single => j.all.length == 1;
  @override
  Future<Uint8List> _pdfOf(String kind) => _single
      ? buildBillPdf(j.all.first, Store.i.shop)
      : kind.isEmpty
          ? buildBillPdf(j.bill, Store.i.shop, joined: j)
          : buildBillPdf(_one(kind), Store.i.shop);
  @override
  String _fileOf(String kind) => billFileName(_single ? j.all.first : kind.isEmpty ? j.bill : _one(kind));
  @override
  Future<String?> _askKind(String what) async => _single ? '' : await whichBill(context, '${j.bill.cName.trim()} · $what', [
        ('', 'full', 'One bill for all', 'Bill ${j.numbers}', j.t.grand),
        for (final b in j.all) (b.id, b.oneKind, billTitle(b), 'Bill ${b.billNo} · ${nice(b.billDate)}', b.t.grand),
      ]);

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFFE9EEF7),
        appBar: blueBar('Full Bill'),
        body: _single ? _ZoomBill(bill: j.all.first) : _ZoomBill(bill: j.bill, joined: j),
        bottomNavigationBar: _sendBar(),
      );
}

class _ZoomBill extends StatefulWidget {
  final Bill bill;
  final Joined? joined;
  const _ZoomBill({required this.bill, this.joined, super.key});
  @override
  State<_ZoomBill> createState() => _ZoomBillState();
}

class _ZoomBillState extends State<_ZoomBill> with SingleTickerProviderStateMixin {
  final _tc = TransformationController();
  late final _an = AnimationController(vsync: this, duration: const Duration(milliseconds: 220))..addListener(_step);
  Animation<Matrix4>? _to;
  Uint8List? _png;
  bool _bad = false;
  Offset _at = Offset.zero;

  @override
  void initState() {
    super.initState();
    _make();
  }

  void _step() {
    if (_to != null) _tc.value = _to!.value;
  }

  Future<void> _make() async {
    try {
      final pdf = await buildBillPdf(widget.bill, Store.i.shop, joined: widget.joined);
      final page = await Printing.raster(pdf, pages: const [0], dpi: 260).first;
      final png = await page.toPng();
      if (mounted) setState(() => _png = png);
    } catch (_) {
      if (mounted) setState(() => _bad = true);
    }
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
  Widget build(BuildContext context) {
    if (_bad) return const Center(child: Text('Could not show the bill. Try again.', style: TextStyle(color: C.ink)));
    if (_png == null) return const Center(child: CircularProgressIndicator(color: C.nv));
    return Stack(children: [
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
                  child: Image.memory(_png!, filterQuality: FilterQuality.medium, gaplessPlayback: true),
                ),
              ),
            ),
          ),
        ),
      ),
      Positioned(
        right: 14,
        bottom: 14,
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
                padding: const EdgeInsets.all(12),
                child: Icon(_tc.value.getMaxScaleOnAxis() > 1.05 ? Icons.zoom_out_rounded : Icons.zoom_in_rounded,
                    color: Colors.white, size: 25),
              ),
            ),
          ),
        ),
      ),
    ]);
  }
}

/// "Save this bill?" when the page is left.
class _LeaveBox extends StatelessWidget {
  final Bill bill;
  final bool isNew;
  const _LeaveBox({required this.bill, required this.isNew});

  Widget _fact(String l, String v) => Expanded(
        child: Column(children: [
          Text(l, style: const TextStyle(fontSize: 12, color: Color(0xFFC9D6F7))),
          const SizedBox(height: 3),
          FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(v, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Colors.white))),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final n = bill.items.where((i) => bill.useItem(i) && !i.empty).length;
    return Dialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 10),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(
              child: Text(isNew ? 'Save this bill?' : 'Save the changes?',
                  style: const TextStyle(
                      fontSize: 21, fontWeight: FontWeight.w800, color: Color(0xFF0B1F52), letterSpacing: -.3)),
            ),
            Material(
              color: const Color(0xFFF1F4FA),
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () => Navigator.pop(context),
                child: const Padding(
                    padding: EdgeInsets.all(8), child: Icon(Icons.close_rounded, size: 20, color: Color(0xFF475569))),
              ),
            ),
          ]),
          const SizedBox(height: 16),
          // the bill as a ticket
          Stack(clipBehavior: Clip.none, children: [
            Container(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 17),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: const LinearGradient(
                    begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF0C2360), Color(0xFF1A3F9F)]),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Text('Total Amount',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: Color(0xFFC9D6F7))),
                SizedBox(
                  height: 48,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(inrC(bill.t.grand),
                        style: const TextStyle(
                            fontSize: 38, fontWeight: FontWeight.w800, color: Colors.white, letterSpacing: -.8)),
                  ),
                ),
                const SizedBox(height: 2),
                Text(bill.cName.trim().isEmpty ? 'No customer name yet' : bill.cName.trim(),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Color(0xFFFFDF8A))),
                const SizedBox(height: 14),
                const SizedBox(height: 2, child: CustomPaint(painter: _Dashes())),
                const SizedBox(height: 14),
                Row(children: [
                  _fact(bill.estimate ? 'Type' : 'Bill No.', bill.estimate ? 'Estimate' : bill.billNo),
                  _fact('Date', fmtD(bill.billDate)),
                  _fact(bill.offOn ? 'Items' : 'Flexes', '$n'),
                ]),
              ]),
            ),
            for (final left in const [true, false])
              Positioned(
                left: left ? -10 : null,
                right: left ? null : -10,
                bottom: 17 + 37 + 14 - 9,
                child: const CircleAvatar(radius: 10, backgroundColor: Colors.white),
              ),
          ]),
          const SizedBox(height: 18),
          SizedBox(
            height: 54,
            child: FilledButton(
              style: FilledButton.styleFrom(
                  backgroundColor: C.save, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
              onPressed: () => Navigator.pop(context, 'save'),
              child: const Text('Save bill', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            ),
          ),
          const SizedBox(height: 11),
          SizedBox(
            height: 50,
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                  foregroundColor: C.nv,
                  side: const BorderSide(color: Color(0xFFC7D5F7), width: 1.4),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
              onPressed: () => Navigator.pop(context),
              child: const Text('Continue editing', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600)),
            ),
          ),
          const SizedBox(height: 4),
          TextButton(
            style: TextButton.styleFrom(minimumSize: const Size.fromHeight(46)),
            onPressed: () => Navigator.pop(context, 'no'),
            child: const Text("Don't save",
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Color(0xFFC81E1E))),
          ),
        ]),
      ),
    );
  }
}

class _Dashes extends CustomPainter {
  final Color color;
  const _Dashes([this.color = const Color(0x66FFFFFF)]);
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 1.4;
    for (var x = 0.0; x < size.width; x += 8) {
      canvas.drawLine(Offset(x, 1), Offset(x + 4, 1), p);
    }
  }

  @override
  bool shouldRepaint(_Dashes old) => false;
}

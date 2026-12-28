import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'data.dart';
import 'printing.dart';
import 'ui.dart';

/* ======================= GENERIC STORE ======================= */

class BizStore extends ChangeNotifier {
  static final BizStore i = BizStore._();
  BizStore._();
  final Map<String, List<Map<String, dynamic>>> data = {};
  bool loaded = false;
  double usedSq = 0;
  Map<String, double> usedW = {}; // printed sq.ft per roll width ('4', '5' …)
  Map<String, double> usedT = {}; // the same by roll type and width ('Star Flex|10'); vinyl and films only here
  double usedInk = 0; // printed sq.ft counted against ink
  Set<String> counted = {};
  bool baseline = false;

  /// Deduct printed sq.ft from roll stock when bills get completed (once per bill).
  void syncUsage() {
    if (!loaded) return;
    final done = Store.i.bills.where((b) => b.done);
    if (!baseline) {
      counted = done.map((b) => b.id).toSet();
      baseline = true;
      _saveUsage();
      return;
    }
    final n = counted.length;
    // a print that was submitted comes off the stock at once
    for (final e in of('print')) {
      if (e['x'] == 1 || counted.contains('pr:${e['id']}')) continue;
      _printUse(e, 1);
      counted.add('pr:${e['id']}');
    }
    // a finished bill takes only what nobody submitted
    for (final b in done) {
      if (!counted.add(b.id)) continue;
      for (final j in jobsOf(b)) {
        _take(j.t, j.sz, max(0.0, j.q - _printedOf(j.k)) * j.one);
      }
    }
    if (counted.length != n) {
      _saveUsage();
      notifyListeners();
    }
  }

  /// How many of this flex were submitted and are off the stock already.
  double _printedOf(String k) => of('print')
      .where((e) => e['x'] != 1 && e['k'] == k && counted.contains('pr:${e['id']}'))
      .fold(0.0, (s, e) => s + numOf('${e['q']}'));

  /// The feet of a print that the stock does not know yet; a finished bill took its own flexes already.
  void _printUse(Map e, int sign) {
    final k = '${e['k'] ?? ''}', q = numOf('${e['q']}'), j = k.isEmpty ? null : jobBy(k);
    var use = q;
    if (j != null && counted.contains(k.substring(0, k.indexOf('|')))) {
      final was = _printedOf(k);
      use = max(was + q, j.q) - max(was, j.q);
    }
    _take('${e['t']}', '${e['sz']}', sign * use * Item(sz: '${e['sz']}', q: '1').area);
  }

  void _take(String type, String sz, double ft) {
    if (ft == 0) return;
    final i = Item(d: type, sz: sz, q: '1'), t = stockTypeOf(i);
    usedInk = max(0.0, usedInk + ft);
    if (t == 'Cloth') return; // counted in pieces, not in feet
    final k = trimNum(widthIn(t, i));
    usedSq = max(0.0, usedSq + ft);
    usedT['$t|$k'] = max(0.0, (usedT['$t|$k'] ?? 0) + ft);
    if (isFlexType(t)) usedW[k] = max(0.0, (usedW[k] ?? 0) + ft);
  }

  /// A print submitted by mistake: the flex goes back into the stock.
  Future<void> unprint(String id) async {
    final i = of('print').indexWhere((e) => '${e['id']}' == id);
    if (i < 0 || of('print')[i]['x'] == 1) return;
    final e = {...of('print')[i], 'x': 1};
    of('print')[i] = e; // before counting, so that it is not among the printed ones
    if (counted.contains('pr:$id')) {
      _printUse(e, -1);
      await _saveUsage();
    }
    await save('print');
  }

  /// What the operators submitted, from the server.
  Future<void> takePrints(List l) async {
    final have = {for (final e in of('print')) '${e['id']}'};
    final add = [for (final e in l) if (e is Map && !have.contains('${e['id']}')) Map<String, dynamic>.from(e)];
    if (add.isEmpty) return;
    of('print').insertAll(0, add);
    await save('print');
    syncUsage();
  }

  Future<void> resetUsage() async {
    usedSq = 0;
    usedW = {};
    usedT = {};
    usedInk = 0;
    await _saveUsage();
    notifyListeners();
  }

  Future<void> _saveUsage() async {
    final sp = await SharedPreferences.getInstance();
    await sp.setDouble('stock_used', usedSq);
    await sp.setString('stock_used_w', jsonEncode(usedW));
    await sp.setString('stock_used_t', jsonEncode(usedT));
    await sp.setDouble('stock_used_ink', usedInk);
    await sp.setStringList('stock_counted', counted.toList());
    await sp.setBool('stock_base', baseline);
  }

  Future<void> load() async {
    if (loaded) return;
    final sp = await SharedPreferences.getInstance();
    for (final k in ['labour', 'rent', 'supplier', 'stock', 'print']) {
      final s = sp.getString('biz_$k');
      data[k] = s == null ? [] : (jsonDecode(s) as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    }
    usedSq = sp.getDouble('stock_used') ?? 0;
    usedT = {
      for (final e in (jsonDecode(sp.getString('stock_used_t') ?? '{}') as Map).entries) '${e.key}': (e.value as num).toDouble()
    };
    usedW = {
      for (final e in (jsonDecode(sp.getString('stock_used_w') ?? '{}') as Map).entries) '${e.key}': (e.value as num).toDouble()
    };
    usedInk = sp.getDouble('stock_used_ink') ?? 0;
    counted = (sp.getStringList('stock_counted') ?? []).toSet();
    baseline = sp.getBool('stock_base') ?? false;
    loaded = true;
    notifyListeners();
  }

  List<Map<String, dynamic>> of(String k) => data[k] ??= [];

  Future<void> save(String k) async {
    final sp = await SharedPreferences.getInstance();
    await sp.setString('biz_$k', jsonEncode(of(k)));
    notifyListeners();
  }

  Future<void> put(String k, Map<String, dynamic> e) async {
    final l = of(k);
    final i = l.indexWhere((x) => x['id'] == e['id']);
    if (i >= 0) {
      l[i] = e;
    } else {
      l.insert(0, e);
    }
    await save(k);
  }

  Future<void> clear(String k) async {
    of(k).clear();
    await save(k);
  }

  Future<void> remove(String k, Map<String, dynamic> e) async {
    of(k).removeWhere((x) => x['id'] == e['id']);
    await save(k);
  }
}

BizStore get bz => BizStore.i;

String _id() => DateTime.now().microsecondsSinceEpoch.toString();
double _n(Object? v) => numOf(v);
String _s(Map e, String k) => '${(e['f'] as Map?)?[k] ?? ''}';
List<Map> _list(Map e, String k) => ((e[k] as List?) ?? []).cast<Map>();
double _sumL(Map e, String k, [String? month]) =>
    _list(e, k).where((p) => month == null || '${p['d']}'.startsWith(month)).fold(0.0, (s, p) => s + _n(p['a']));

String upiLink(String pa, String pn, double amt, String note) {
  final q = {'pa': pa.trim(), 'pn': pn.trim().isEmpty ? 'Payee' : pn.trim(), 'am': amt.toStringAsFixed(2), 'cu': 'INR', 'tn': note};
  return 'upi://pay?${q.entries.map((e) => '${e.key}=${Uri.encodeComponent(e.value)}').join('&')}';
}

/* ======================= MODULE DEFINITIONS ======================= */

enum FT { text, num, phone, date, choice, upi }

class Fd {
  final String k, label;
  final FT t;
  final List<String> opts;
  const Fd(this.k, this.label, [this.t = FT.text, this.opts = const []]);
}

class Mod {
  final String key, title, te, sub;
  final IconData icon;
  final Color color, tint;
  final List<Fd> fields;
  final String nameKey;
  const Mod(this.key, this.title, this.te, this.sub, this.icon, this.color, this.tint, this.fields, this.nameKey);
}

const rentDays = [
  '1', '2', '3', '4', '5', '6', '7', '8', '9', '10', '11', '12', '13', '14', '15', '16',
  '17', '18', '19', '20', '21', '22', '23', '24', '25', '26', '27', '28', '29', '30', '31'
];

const labourMod = Mod(
  'labour',
  'Flex Labour',
  'ఫ్లెక్స్ పని కూలీలు',
  'Team leader · fitting · frame · transport',
  Icons.construction_outlined,
  Color(0xFFD97706),
  Color(0xFFFFF4E0),
  [
    Fd('leader', 'Team leader name'),
    Fd('phone', 'Mobile', FT.phone),
    Fd('upi', 'UPI ID', FT.upi),
    Fd('work', 'Work', FT.choice,
        ['Flex fitting', 'Frame making', 'Fitting + frame', 'Board removing', 'Transport', 'Labour work', 'Other']),
    Fd('size', 'Flex size'),
    Fd('place', 'Place / site'),
    Fd('date', 'Work date', FT.date),
    Fd('fitting', 'Fitting charge (₹)', FT.num),
    Fd('frame', 'Frame making charge (₹)', FT.num),
    Fd('transport', 'Transport (₹)', FT.num),
    Fd('extra', 'Extra charges (₹)', FT.num),
  ],
  'leader',
);

const rentMod = Mod(
  'rent',
  'Shop Rent',
  'షాప్ అద్దె',
  'Monthly rent · agreement · renewal',
  Icons.storefront_outlined,
  Color(0xFF0E7490),
  Color(0xFFE2F5F9),
  [
    Fd('owner', 'Owner name'),
    Fd('phone', 'Cell', FT.phone),
    Fd('upi', 'UPI ID', FT.upi),
    Fd('rent', 'Monthly rent (₹)', FT.num),
    Fd('day', 'Rent date every month', FT.choice, rentDays),
    Fd('agree', 'Agreement date', FT.date),
    Fd('renew', 'Renewal date', FT.date),
    Fd('inc', 'Rent increase at renewal', FT.choice, ['No increase', '5%', '10%', '15%', '20%']),
    Fd('radv', 'Advance given to owner (₹)', FT.num),
    Fd('period', 'Agreement period', FT.choice, ['11 months', '1 year', '2 years', '3 years', '5 years']),
  ],
  'owner',
);

const supplierMod = Mod(
  'supplier',
  'Supplier',
  'మెటీరియల్ సప్లయర్',
  'Rolls · inks · dealer balance',
  Icons.local_shipping_outlined,
  Color(0xFF5B21B6),
  Color(0xFFF1EBFF),
  [
    Fd('dealer', 'Dealer name'),
    Fd('type', 'Supplies', FT.choice, ['Rolls', 'Inks', 'Rolls & Inks', 'Other']),
    Fd('phone', 'Cell', FT.phone),
    Fd('upi', 'UPI ID', FT.upi),
    Fd('acc', 'Bank A/c details'),
    Fd('open', 'Old balance to pay (₹)', FT.num),
  ],
  'dealer',
);

/// total owed for a record
/// Flex sizes of a labour entry: size, quantity and price for one piece.
double _sizeAmt(Map x) => (_n(x['q']) > 0 ? _n(x['q']) : 1) * _n(x['p']);
double _sizesTotal(Map e) => _list(e, 'sizes').fold(0.0, (s, x) => s + _sizeAmt(x));

double owed(Mod m, Map e) {
  switch (m.key) {
    case 'labour':
      return ['fitting', 'frame', 'transport', 'extra'].fold(0.0, (s, k) => s + _n(_s(e, k))) + _sizesTotal(e);
    case 'supplier':
      return _n(_s(e, 'open')) + _sumL(e, 'buys');
    case 'rent':
      return _n(_s(e, 'rent'));
  }
  return 0;
}

double paidOf(Mod m, Map e) => m.key == 'rent' ? _sumL(e, 'pays', todayStr().substring(0, 7)) : _sumL(e, 'pays');
double _cnt(Map e, String t) =>
    _list(e, 'buys').where((b) => '${b['t'] ?? ''}' == t).fold(0.0, (s, b) => s + (_n(b['q']) > 0 ? _n(b['q']) : 1));
double _paidKind(Map e, String k) => _list(e, 'pays').where((p) => '${p['k'] ?? ''}' == k).fold(0.0, (s, p) => s + _n(p['a']));
double balOf(Mod m, Map e) => max(0, owed(m, e) - paidOf(m, e));

/* ======================= HOME CATEGORY GRID ======================= */

class BizGrid extends StatefulWidget {
  final Widget staffCard;
  const BizGrid({super.key, required this.staffCard});
  @override
  State<BizGrid> createState() => _BizGridState();
}

class _BizGridState extends State<BizGrid> {
  @override
  void initState() {
    super.initState();
    bz.load();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: bz,
        builder: (_, __) {
          String sum(Mod m) {
            final l = bz.of(m.key);
            if (l.isEmpty) return 'Tap to add';
            final b = l.fold(0.0, (s, e) => s + balOf(m, e));
            if (m.key == 'rent') return b > 0 ? 'This month due ${inr0(b)}' : 'This month paid ✓';
            return b > 0 ? 'Balance ${inr0(b)}' : '${l.length} added · all paid';
          }

          final st = bz.of('stock');
          final low = st.where((e) => _n(e['qty']) <= _n(e['low'])).length;
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            widget.staffCard,
            GridView.count(
              padding: EdgeInsets.zero,
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.3,
              children: [
                for (final m in [labourMod, rentMod, supplierMod])
                  CatTile(
                    icon: m.icon,
                    color: m.color,
                    tint: m.tint,
                    title: m.title,
                    te: m.te,
                    info: sum(m),
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ModPage(m))),
                  ),
                CatTile(
                  icon: Icons.inventory_2_outlined,
                  color: const Color(0xFF0F7A3A),
                  tint: const Color(0xFFE6F6EC),
                  title: 'Stock',
                  te: 'స్టాక్ మెటీరియల్',
                  info: st.isEmpty ? 'Tap to add' : (low > 0 ? '$low items low' : '${st.length} items in stock'),
                  alert: low > 0,
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const StockPage())),
                ),
              ],
            ),
          ]);
        },
      );
}

class CatTile extends StatelessWidget {
  final IconData icon;
  final Color color, tint;
  final String title, te, info;
  final bool alert;
  final VoidCallback onTap;
  const CatTile(
      {super.key,
      required this.icon,
      required this.color,
      required this.tint,
      required this.title,
      required this.te,
      required this.info,
      this.alert = false,
      required this.onTap});
  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE8EDF5)),
          boxShadow: const [BoxShadow(color: Color(0x120B2A6B), blurRadius: 10, offset: Offset(0, 4))],
        ),
        clipBehavior: Clip.antiAlias,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                        begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [color.withValues(alpha: .85), color]),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: Colors.white, size: 22),
                ),
                const Spacer(),
                Text(title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: C.ink)),
                const SizedBox(height: 3),
                Text(info,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500, color: alert ? C.red : color)),
              ]),
            ),
          ),
        ),
      );
}

/* ======================= MODULE LIST PAGE ======================= */

PreferredSizeWidget _bar(BuildContext context, String t, [List<Widget>? actions]) => AppBar(
      backgroundColor: const Color(0xFF0F2A78),
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      leading: IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back_rounded, color: Colors.white)),
      titleSpacing: 0,
      title: Text(t, style: const TextStyle(fontWeight: FontWeight.w600, color: Colors.white, fontSize: 19)),
      actions: actions,
    );

/// Blue curve under the app bar with a white card half over it (like Home).
Widget blueTop(Widget card) => Stack(clipBehavior: Clip.none, children: [
      Positioned(
        left: -16,
        right: -16,
        top: 0,
        height: 58,
        child: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF0F2A78), Color(0xFF081A52)],
            ),
            borderRadius: BorderRadius.vertical(bottom: Radius.elliptical(1000, 12)),
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFE6EBF3)),
            boxShadow: const [BoxShadow(color: Color(0x140B2A6B), blurRadius: 12, offset: Offset(0, 5))],
          ),
          child: card,
        ),
      ),
    ]);

class ModPage extends StatelessWidget {
  final Mod m;
  const ModPage(this.m, {super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFFF6F8FC),
        appBar: _bar(context, m.title, [clearAllBtn(context, m.title, () => bz.clear(m.key)), const SizedBox(width: 4)]),
        floatingActionButton: FloatingActionButton.extended(
          backgroundColor: m.color,
          foregroundColor: Colors.white,
          onPressed: () => editRecord(context, m),
          icon: const Icon(Icons.add_rounded),
          label: Text(m.key == 'labour' ? 'Add work' : (m.key == 'rent' ? 'Add shop rent' : 'Add dealer'),
              style: const TextStyle(fontWeight: FontWeight.w600)),
        ),
        body: ListenableBuilder(
          listenable: bz,
          builder: (_, __) {
            final l = bz.of(m.key);
            final tot = l.fold(0.0, (s, e) => s + balOf(m, e));
            return ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 100), children: [
              blueTop(Row(children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(color: m.color.withValues(alpha: .12), borderRadius: BorderRadius.circular(14)),
                  child: Icon(m.icon, color: m.color, size: 26),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(m.key == 'rent' ? 'This month to pay' : 'Total balance to pay',
                        style: const TextStyle(color: Color(0xFF1B2434), fontSize: 13)),
                    const SizedBox(height: 4),
                    Text(inr0(tot), style: TextStyle(color: m.color, fontSize: 24, fontWeight: FontWeight.w700)),
                  ]),
                ),
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text('${l.length}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: C.ink)),
                  Text(m.key == 'labour' ? 'works' : (m.key == 'rent' ? 'shops' : 'dealers'),
                      style: const TextStyle(fontSize: 12, color: Color(0xFF1B2434))),
                ]),
              ])),
              const SizedBox(height: 14),
              if (l.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(30),
                  child: Text('Nothing added yet.\nTap the button below to add.',
                      textAlign: TextAlign.center, style: const TextStyle(color: C.mute, fontSize: 14)),
                ),
              for (final e in l) _RecCard(m, e),
            ]);
          },
        ),
      );
}

class _RecCard extends StatelessWidget {
  final Mod m;
  final Map<String, dynamic> e;
  const _RecCard(this.m, this.e);
  @override
  Widget build(BuildContext context) {
    final bal = balOf(m, e);
    final sub = switch (m.key) {
      'labour' => '${_s(e, 'work')}${_s(e, 'size').isNotEmpty ? ' · ${_s(e, 'size')}' : ''}${_s(e, 'place').isNotEmpty ? ' · ${_s(e, 'place')}' : ''}',
      'rent' => 'Rent ${inr0(_n(_s(e, 'rent')))} · every ${_s(e, 'day').isEmpty ? '—' : _s(e, 'day')}th',
      _ => '${_s(e, 'type')}${_s(e, 'phone').isNotEmpty ? ' · ${_s(e, 'phone')}' : ''}',
    };
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: cardDeco(16),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => RecPage(m, '${e['id']}'))),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(color: m.tint, borderRadius: BorderRadius.circular(12)),
                child: Icon(m.icon, color: m.color, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(_s(e, m.nameKey).isEmpty ? 'No name' : _s(e, m.nameKey),
                      style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
                  Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, color: C.mute)),
                  if (m.key == 'labour' && _s(e, 'date').isNotEmpty)
                    Text(nice(_s(e, 'date')), style: const TextStyle(fontSize: 12, color: C.mute)),
                ]),
              ),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(bal > 0 ? 'Balance' : 'Paid', style: const TextStyle(fontSize: 11.5, color: C.mute)),
                Text(bal > 0 ? inr0(bal) : '✓',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: bal > 0 ? C.red : C.ok)),
              ]),
            ]),
          ),
        ),
      ),
    );
  }
}

/* ======================= ADD / EDIT ======================= */

Future<void> editRecord(BuildContext context, Mod m, [Map<String, dynamic>? old]) async {
  final e = old == null
      ? <String, dynamic>{'id': _id(), 'f': <String, dynamic>{}, 'pays': [], 'buys': []}
      : Map<String, dynamic>.from(jsonDecode(jsonEncode(old)) as Map);
  final f = Map<String, dynamic>.from(e['f'] as Map);
  final ctl = {for (final d in m.fields) d.k: TextEditingController(text: '${f[d.k] ?? ''}')};
  if (old == null && m.key == 'labour') ctl['date']!.text = todayStr();
  // Size rows: (size, quantity, price). Entries saved before this had one size and no price.
  (TextEditingController, TextEditingController, TextEditingController) sizeRow([String z = '', String q = '1', String p = '']) =>
      (TextEditingController(text: z), TextEditingController(text: q), TextEditingController(text: p));
  final sizes = [
    for (final x in _list(e, 'sizes')) sizeRow('${x['sz'] ?? ''}', '${x['q'] ?? '1'}', '${x['p'] ?? ''}'),
  ];
  if (sizes.isEmpty) sizes.add(sizeRow('${f['size'] ?? ''}'));
  double rowAmt((TextEditingController, TextEditingController, TextEditingController) x) =>
      _sizeAmt({'q': x.$2.text, 'p': x.$3.text});
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (c) => StatefulBuilder(
      builder: (c, set) {
        double tot() =>
            ['fitting', 'frame', 'transport', 'extra'].fold(0.0, (s, k) => s + _n(ctl[k]?.text)) +
            sizes.fold(0.0, (s, x) => s + rowAmt(x));
        Widget box(TextEditingController t, String l, {bool num = false}) => TextField(
              controller: t,
              onChanged: (_) => set(() {}),
              keyboardType: num ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
              inputFormatters: num ? [AmountFmt()] : null,
              decoration: InputDecoration(labelText: l),
            );
        Widget sizeCard(int i) {
          final x = sizes[i];
          return Container(
            key: ObjectKey(x.$1),
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            decoration: BoxDecoration(
                color: const Color(0xFFF8FAFD),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFD5DDEA))),
            child: Column(children: [
              SizedBox(
                height: 36,
                child: Row(children: [
                  Expanded(
                      child: Text('Size ${i + 1}',
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: C.nv))),
                  if (rowAmt(x) > 0)
                    Text(inr0(rowAmt(x)), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: C.nv)),
                  if (sizes.length > 1)
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: () => set(() => sizes.removeAt(i)),
                      icon: const Icon(Icons.close_rounded, size: 20, color: C.red),
                    ),
                ]),
              ),
              const SizedBox(height: 6),
              box(x.$1, 'Flex size (e.g. 20 x 10)'),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(flex: 2, child: box(x.$2, 'Quantity', num: true)),
                const SizedBox(width: 10),
                Expanded(flex: 3, child: box(x.$3, 'Price for one (₹)', num: true)),
              ]),
            ]),
          );
        }


        return Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(c).viewInsets.bottom),
          child: SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * .9),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text('${old == null ? 'Add' : 'Edit'} · ${m.title}',
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Color(0xFF111827))),
                  const SizedBox(height: 14),
                  for (final d in m.fields)
                    if (m.key == 'labour' && d.k == 'size') ...[
                      for (var i = 0; i < sizes.length; i++) sizeCard(i),
                      Padding(
                        padding: const EdgeInsets.only(top: 4, bottom: 18),
                        child: Material(
                          color: const Color(0xFFE6EFFF),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16), side: const BorderSide(color: C.v, width: 1.4)),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () => set(() => sizes.add(sizeRow())),
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Row(children: [
                                Container(
                                  width: 42,
                                  height: 42,
                                  decoration: const BoxDecoration(color: C.v, shape: BoxShape.circle),
                                  child: const Icon(Icons.add_rounded, size: 26, color: Colors.white),
                                ),
                                const SizedBox(width: 12),
                                const Expanded(
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Text('Add size', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: C.nv)),
                                    SizedBox(height: 2),
                                    Text('With its own quantity and price',
                                        style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500, color: C.mute)),
                                  ]),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                                  decoration: BoxDecoration(color: C.nv, borderRadius: BorderRadius.circular(20)),
                                  child: Text('${sizes.length} ${sizes.length == 1 ? 'size' : 'sizes'}',
                                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Colors.white)),
                                ),
                              ]),
                            ),
                          ),
                        ),
                      ),
                    ] else
                      _field(c, d, ctl[d.k]!, () => set(() {})),
                  if (m.key == 'labour')
                    Container(
                      margin: const EdgeInsets.only(bottom: 14),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(color: const Color(0xFFFFF4E0), borderRadius: BorderRadius.circular(12)),
                      child: Row(children: [
                        const Expanded(child: Text('Total amount', style: TextStyle(fontWeight: FontWeight.w700))),
                        Text(inr0(tot()), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: C.nv)),
                      ]),
                    ),
                  PrimaryBtn(old == null ? 'Save' : 'Save changes', color: m.key == 'labour' ? const Color(0xFF14612F) : m.color, onTap: () async {
                    if (ctl[m.nameKey]!.text.trim().isEmpty) {
                      toast(c, 'Enter ${m.fields.first.label.toLowerCase()}');
                      return;
                    }
                    for (final d in m.fields) {
                      f[d.k] = ctl[d.k]!.text.trim();
                    }
                    if (m.key == 'labour') {
                      final keep = sizes.where((x) => x.$1.text.trim().isNotEmpty || _n(x.$3.text) > 0).toList();
                      e['sizes'] = [
                        for (final x in keep) {'sz': x.$1.text.trim(), 'q': x.$2.text.trim(), 'p': x.$3.text.trim()}
                      ];
                      // Short text for the list: "20 x 10 (2), 6 x 4"
                      f['size'] = [
                        for (final x in keep)
                          if (x.$1.text.trim().isNotEmpty)
                            '${x.$1.text.trim()}${_n(x.$2.text) > 1 ? ' (${trimNum(_n(x.$2.text))})' : ''}'
                      ].join(', ');
                    }
                    e['f'] = f;
                    await bz.put(m.key, e);
                    if (c.mounted) Navigator.pop(c);
                  }),
                ]),
              ),
            ),
          ),
        );
      },
    ),
  );
}

Widget _field(BuildContext c, Fd d, TextEditingController t, VoidCallback changed) {
  switch (d.t) {
    case FT.choice:
      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: pickField(c, d.label, t.text, () async {
          final o = await pickSheet(c, d.label, d.opts, t.text);
          if (o != null) {
            t.text = o;
            changed();
          }
        }),
      );
    case FT.date:
      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () async {
            final init = t.text.isEmpty ? DateTime.now() : parseYmd(t.text);
            final r = await showDatePicker(context: c, initialDate: init, firstDate: DateTime(2015), lastDate: DateTime(2040));
            if (r != null) {
              t.text = ymd(r);
              changed();
            }
          },
          child: InputDecorator(
            decoration: InputDecoration(
                labelText: d.label, suffixIcon: const Icon(Icons.calendar_month_rounded, color: C.nv)),
            child: Text(t.text.isEmpty ? 'Select date' : fmtD(t.text),
                style: TextStyle(fontSize: 16, color: t.text.isEmpty ? const Color(0xFF94A3B8) : C.ink)),
          ),
        ),
      );
    default:
      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: TextField(
          controller: t,
          onChanged: (_) => changed(),
          keyboardType: switch (d.t) {
            FT.num => const TextInputType.numberWithOptions(decimal: true),
            FT.phone => TextInputType.phone,
            FT.upi => TextInputType.emailAddress,
            _ => TextInputType.text,
          },
          textCapitalization: d.t == FT.text ? TextCapitalization.words : TextCapitalization.none,
          inputFormatters: d.t == FT.num ? [AmountFmt()] : null,
          decoration: InputDecoration(labelText: d.label),
        ),
      );
  }
}

/* ======================= RECORD DETAIL ======================= */

class RecPage extends StatelessWidget {
  final Mod m;
  final String id;
  const RecPage(this.m, this.id, {super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: bz,
        builder: (_, __) {
          final e = bz.of(m.key).where((x) => '${x['id']}' == id).firstOrNull;
          if (e == null) return const Scaffold(body: SizedBox());
          final name = _s(e, m.nameKey);
          final pays = [..._list(e, 'pays')]..sort((a, b) => '${b['d']}'.compareTo('${a['d']}'));
          final buys = [..._list(e, 'buys')]..sort((a, b) => '${b['d']}'.compareTo('${a['d']}'));
          final bal = balOf(m, e);
          return Scaffold(
            backgroundColor: const Color(0xFFF6F8FC),
            appBar: _bar(context, name, [
              IconButton(onPressed: () => editRecord(context, m, e), icon: const Icon(Icons.edit_outlined, color: Colors.white)),
              IconButton(
                  onPressed: () async {
                    if (await _confirm(context, 'Delete $name?')) {
                      await bz.remove(m.key, e);
                      if (context.mounted) Navigator.pop(context);
                    }
                  },
                  icon: const Icon(Icons.delete_outline_rounded, color: C.red)),
            ]),
            body: ListView(padding: const EdgeInsets.fromLTRB(16, 14, 16, 30), children: [
              // details
              Container(
                padding: const EdgeInsets.all(16),
                decoration: cardDeco(16),
                child: Column(children: [
                  for (final d in m.fields)
                    if (_s(e, d.k).isNotEmpty && !['fitting', 'frame', 'transport', 'extra', 'open'].contains(d.k))
                      _kv(d.label.replaceAll(' (₹)', ''),
                          d.t == FT.date ? fmtD(_s(e, d.k)) : (d.t == FT.num && d.k != 'day' ? inr0(_n(_s(e, d.k))) : _s(e, d.k))),
                ]),
              ),
              if (m.key == 'rent') ..._rentInfo(e),
              // money
              const SectionLabel('Amount'),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: cardDeco(16),
                child: Column(children: [
                  if (m.key == 'labour') ...[
                    for (final x in _list(e, 'sizes'))
                      if (_sizeAmt(x) > 0)
                        _kv('${'${x['sz']}'.isEmpty ? 'Flex' : x['sz']} · ${trimNum(_n(x['q']) > 0 ? _n(x['q']) : 1)} × ${inr0(_n(x['p']))}',
                            inr0(_sizeAmt(x))),
                    for (final k in ['fitting', 'frame', 'transport', 'extra'])
                      if (_n(_s(e, k)) > 0)
                        _kv(m.fields.firstWhere((d) => d.k == k).label.replaceAll(' (₹)', ''), inr0(_n(_s(e, k)))),
                    const Divider(height: 18, color: C.line),
                  ],
                  if (m.key == 'supplier') ...[
                    _kv('Purchases (bills)', inr0(_sumL(e, 'buys'))),
                    _kv('Total to pay', inr0(owed(m, e)), bold: true),
                  ] else
                    _kv(m.key == 'rent' ? 'This month rent' : 'Total amount', inr0(owed(m, e)), bold: true),
                  if (m.key == 'supplier') ...[
                    if (_n(_s(e, 'open')) > 0) _kv('Old balance', inr0(_n(_s(e, 'open')))),
                    _kv('Rolls bought', trimNum(_cnt(e, 'Roll'))),
                    _kv('Inks bought', trimNum(_cnt(e, 'Ink'))),
                    if (_cnt(e, 'Solvent') > 0) _kv('Solvent cans bought', trimNum(_cnt(e, 'Solvent'))),
                    _kv('Advance paid', '− ${inr0(_paidKind(e, 'Advance'))}', c: C.ok),
                    _kv('Other payments', '− ${inr0(paidOf(m, e) - _paidKind(e, 'Advance'))}', c: C.ok),
                  ] else
                  _kv(m.key == 'rent' ? 'Paid this month' : 'Paid', '− ${inr0(paidOf(m, e))}', c: C.ok),
                  const Divider(height: 18, color: C.line),
                  _kv('Balance', inr0(bal), c: bal > 0 ? C.red : C.ok, big: true),
                ]),
              ),
              const SizedBox(height: 12),
              Row(children: [
                if (m.key == 'supplier') ...[
                  Expanded(
                    child: SizedBox(
                      height: 50,
                      child: OutlinedButton.icon(
                        onPressed: () => _addBuy(context, e),
                        style: OutlinedButton.styleFrom(
                            foregroundColor: m.color,
                            side: BorderSide(color: m.color.withValues(alpha: .6)),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                        icon: const Icon(Icons.add_shopping_cart_rounded, size: 19),
                        label: const Text('Add purchase', style: TextStyle(fontWeight: FontWeight.w600)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: SizedBox(
                    height: 50,
                    child: FilledButton.icon(
                      onPressed: () => payFlow(context, m, e, bal),
                      style: FilledButton.styleFrom(
                          backgroundColor: m.color, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                      icon: const Icon(Icons.payments_outlined, size: 19),
                      label: const Text('Pay', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                    ),
                  ),
                ),
              ]),
              if (buys.isNotEmpty) ...[
                const SectionLabel('Purchases'),
                _histBox(context, m, e, 'buys', buys, C.ink, '+'),
              ],
              if (pays.isNotEmpty) ...[
                const SectionLabel('Payments'),
                _histBox(context, m, e, 'pays', pays, C.ok, '−'),
              ],
            ]),
          );
        },
      );

  List<Widget> _rentInfo(Map e) {
    final rent = _n(_s(e, 'rent'));
    final inc = _n(_s(e, 'inc').replaceAll('%', ''));
    final renew = _s(e, 'renew');
    final out = <Widget>[];
    if (renew.isNotEmpty) {
      final days = parseYmd(renew).difference(DateTime.now()).inDays;
      out.addAll([
        const SectionLabel('Renewal'),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: cardDeco(16).copyWith(color: days <= 30 ? const Color(0xFFFFF7ED) : Colors.white),
          child: Column(children: [
            _kv('Renewal date', fmtD(renew)),
            _kv('Days left', days < 0 ? 'Renewal passed' : '$days days', c: days <= 30 ? const Color(0xFFD97706) : null),
            if (inc > 0) _kv('New rent after ${trimNum(inc)}%', inr0(rent * (1 + inc / 100)), bold: true),
          ]),
        ),
      ]);
    }
    return out;
  }

  Widget _histBox(BuildContext context, Mod m, Map e, String k, List<Map> l, Color c, String sign) => Container(
        decoration: cardDeco(16),
        clipBehavior: Clip.antiAlias,
        child: Column(children: [
          for (var i = 0; i < l.length; i++) ...[
            if (i > 0) const Divider(height: 1, color: C.line),
            ListTile(
              dense: true,
              title: Text('${l[i]['n'] ?? ''}'.isEmpty ? (k == 'buys' ? 'Purchase' : 'Payment') : '${l[i]['n']}',
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
              subtitle: Text(
                  '${nice('${l[i]['d']}')}${_n(l[i]['q']) > 0 && _n(l[i]['r']) > 0 ? '  ·  ${trimNum(_n(l[i]['q']))} × ${inr0(_n(l[i]['r']))}' : ''}${'${l[i]['k'] ?? ''}'.isNotEmpty ? '  ·  ${l[i]['k']}' : ''}',
                  style: const TextStyle(fontSize: 12, color: C.mute)),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                Text('$sign ${inr0(_n(l[i]['a']))}', style: TextStyle(fontWeight: FontWeight.w700, color: c)),
                IconButton(
                  icon: const Icon(Icons.close_rounded, size: 18, color: C.mute),
                  onPressed: () async {
                    if (await _confirm(context, 'Delete this entry?')) {
                      (e[k] as List).remove(l[i]);
                      await bz.put(m.key, Map<String, dynamic>.from(e));
                    }
                  },
                ),
              ]),
            ),
          ]
        ]),
      );

  Future<void> _addBuy(BuildContext context, Map e) async {
    final item = TextEditingController(), qty = TextEditingController(text: '1'), rate = TextEditingController();
    final amt = TextEditingController();
    var type = 'Roll';
    var rcat = rollSpecs.keys.first;
    var width = rollSpecs[rcat]!.$1[3], lenM = rollSpecs[rcat]!.$2.first, gsm = rollSpecs[rcat]!.$3.first;
    var ink = 'Cyan', inkSize = '1 L', solv = '20 L';
    void calc() {
      final q = _n(qty.text), r = _n(rate.text);
      if (q > 0 && r > 0) amt.text = trimNum((q * r).roundToDouble());
    }

    Widget dd(String label, String v, List<String> items, ValueChanged<String> on, {String suf = ''}) =>
        pickField(context, label, '$v$suf', () async {
          final x = await pickSheet(context, label, items, v, labels: [for (final i in items) '$i$suf']);
          if (x != null) on(x);
        });

    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (c) => StatefulBuilder(
        builder: (c, set) {
          final sp = rollSpecs[rcat]!;
          return Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.of(c).viewInsets.bottom),
            child: SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const Text('Add purchase', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Color(0xFF111827))),
                  const SizedBox(height: 14),
                  Row(children: [
                    for (final t in ['Roll', 'Ink', 'Solvent', 'Other'])
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          child: ChoiceChip(
                            label: SizedBox(width: double.infinity, child: Text(t, textAlign: TextAlign.center)),
                            selected: type == t,
                            showCheckmark: false,
                            selectedColor: C.nv,
                            labelStyle: TextStyle(color: type == t ? Colors.white : C.ink, fontWeight: FontWeight.w600),
                            onSelected: (_) => set(() => type = t),
                          ),
                        ),
                      ),
                  ]),
                  const SizedBox(height: 16),
                  if (type == 'Roll') ...[
                    dd('Roll type', rcat, rollTypes, (v) => set(() {
                          rcat = v;
                          final n = rollSpecs[v]!;
                          if (!n.$1.contains(width)) width = n.$1.first;
                          if (!n.$2.contains(lenM)) lenM = n.$2.first;
                          if (!n.$3.contains(gsm)) gsm = n.$3.first;
                        })),
                    const SizedBox(height: 12),
                    Row(children: [
                      Expanded(child: dd('Width', width, sp.$1, (v) => set(() => width = v), suf: ' ft')),
                      const SizedBox(width: 10),
                      Expanded(child: dd('Length', lenM, sp.$2, (v) => set(() => lenM = v), suf: ' m')),
                    ]),
                    const SizedBox(height: 12),
                    dd(gradeLabel(rcat),
                        gsm, sp.$3, (v) => set(() => gsm = v)),
                  ] else if (type == 'Ink') ...[
                    Row(children: [
                      Expanded(
                          child: dd('Ink colour', ink, const ['Cyan', 'Magenta', 'Yellow', 'Black', 'Light Cyan', 'Light Magenta', 'Cleaner'],
                              (v) => set(() => ink = v))),
                      const SizedBox(width: 10),
                      Expanded(child: dd('Size', inkSize, const ['1 L', '3 L', '5 L', '8 L'], (v) => set(() => inkSize = v))),
                    ]),
                  ] else if (type == 'Solvent') ...[
                    dd('Solvent can', solv, const ['5 L', '10 L', '20 L', '25 L'], (v) => set(() => solv = v)),
                  ] else
                    TextField(controller: item, decoration: const InputDecoration(labelText: 'Item name')),
                  const SizedBox(height: 12),
                  Row(children: [
                    Expanded(
                      child: TextField(
                          controller: qty,
                          onChanged: (_) => set(calc),
                          keyboardType: TextInputType.number,
                          inputFormatters: [AmountFmt()],
                          decoration: InputDecoration(labelText: type == 'Roll' ? 'How many rolls' : 'Quantity')),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                          controller: rate,
                          onChanged: (_) => set(calc),
                          keyboardType: TextInputType.number,
                          inputFormatters: [AmountFmt()],
                          decoration: const InputDecoration(labelText: 'Cost of one (₹)')),
                    ),
                  ]),
                  const SizedBox(height: 12),
                  TextField(
                      controller: amt,
                      keyboardType: TextInputType.number,
                      inputFormatters: [AmountFmt()],
                      style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 17),
                      decoration: const InputDecoration(labelText: 'Total cost (₹)')),
                  const SizedBox(height: 14),
                  PrimaryBtn('Add purchase', color: supplierMod.color, onTap: () => Navigator.pop(c, true)),
                ]),
              ),
            ),
          );
        },
      ),
    );
    if (ok == true && _n(amt.text) > 0) {
      final what = switch (type) {
        'Roll' => '$rcat · $width ft × $lenM m · $gsm',
        'Ink' => '$ink ink · $inkSize',
        'Solvent' => 'Solvent · $solv can',
        _ => item.text.trim().isEmpty ? 'Other' : item.text.trim(),
      };
      (e['buys'] ??= []).add({
        'd': todayStr(),
        'a': _n(amt.text),
        'n': what,
        't': type,
        'q': _n(qty.text),
        'r': _n(rate.text),
      });
      await bz.put('supplier', Map<String, dynamic>.from(e));
    }
  }
}

Widget clearAllBtn(BuildContext context, String what, Future<void> Function() onClear) => IconButton(
      tooltip: 'Clear all',
      icon: const Icon(Icons.delete_sweep_outlined, color: Colors.white),
      onPressed: () async {
        final ok = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            title: Text('Clear all $what?'),
            content: const Text('Everything in this section will be removed. This cannot be undone.'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
              FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: C.red),
                  onPressed: () => Navigator.pop(c, true),
                  child: const Text('Clear all')),
            ],
          ),
        );
        if (ok == true) {
          await onClear();
          if (context.mounted) toast(context, 'Cleared');
        }
      },
    );

Future<bool> _confirm(BuildContext context, String t) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(t),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(
              style: FilledButton.styleFrom(backgroundColor: C.red),
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Delete')),
        ],
      ),
    ) ==
    true;

Future<void> payFlow(BuildContext context, Mod m, Map e, double bal) async {
  final name = _s(e, m.nameKey), upi = _s(e, 'upi');
  final amt = TextEditingController(text: bal > 0 ? trimNum(bal.roundToDouble()) : '');
  final note = TextEditingController(
      text: m.key == 'rent'
          ? '${monFull[DateTime.now().month - 1]} rent'
          : (m.key == 'labour' ? _s(e, 'work') : (m.key == 'supplier' ? (bal > 0 ? 'Full payment' : 'Advance') : 'Payment')));
  var useUpi = upi.isNotEmpty;
  var kind = m.key == 'supplier' ? (bal > 0 ? 'Full payment' : 'Advance') : '';
  final go = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (c) => StatefulBuilder(
      builder: (c, set) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(c).viewInsets.bottom),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('Pay · $name', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Color(0xFF111827))),
              if (m.key == 'supplier') ...[
                const SizedBox(height: 4),
                Text('Balance to pay ${inr0(bal)}', style: const TextStyle(fontSize: 13, color: C.mute)),
                const SizedBox(height: 12),
                Row(children: [
                  for (final k in ['Advance', 'Part payment', 'Full payment'])
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: ChoiceChip(
                          label: SizedBox(
                              width: double.infinity,
                              child: Text(k, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12.5))),
                          selected: kind == k,
                          showCheckmark: false,
                          selectedColor: m.color,
                          labelStyle: TextStyle(color: kind == k ? Colors.white : C.ink, fontWeight: FontWeight.w600),
                          onSelected: (_) => set(() {
                            kind = k;
                            note.text = k;
                            if (k == 'Full payment') amt.text = trimNum(bal.roundToDouble());
                            if (k != 'Full payment' && amt.text == trimNum(bal.roundToDouble())) amt.clear();
                          }),
                        ),
                      ),
                    ),
                ]),
              ],
              const SizedBox(height: 14),
              TextField(
                  controller: amt,
                  keyboardType: TextInputType.number,
                  inputFormatters: [AmountFmt()],
                  decoration: const InputDecoration(labelText: 'Amount (₹)')),
              const SizedBox(height: 14),
              TextField(controller: note, decoration: const InputDecoration(labelText: 'Note')),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: useUpi,
                onChanged: upi.isEmpty ? null : (v) => set(() => useUpi = v),
                title: const Text('Pay by PhonePe', style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(upi.isEmpty ? 'Add UPI ID (Edit) to pay by UPI' : 'Opens your UPI app · $upi',
                    style: const TextStyle(fontSize: 12)),
              ),
              const SizedBox(height: 6),
              PrimaryBtn(useUpi ? 'Pay now' : 'Save as cash', color: m.color, onTap: () => Navigator.pop(c, true)),
            ]),
          ),
        ),
      ),
    ),
  );
  final a = _n(amt.text);
  if (go != true || a <= 0 || !context.mounted) return;
  if (useUpi) {
    await openUpiPay(upiLink(upi, name, a, note.text));
    if (!context.mounted) return;
    final done = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Payment done?'),
        content: Text('Did ${inr0(a)} go to $name successfully?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('No')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Yes, paid')),
        ],
      ),
    );
    if (done != true) return;
  }
  (e['pays'] ??= []).add({'d': todayStr(), 'a': a, 'n': '${note.text}${useUpi ? ' · UPI' : ' · Cash'}', if (kind.isNotEmpty) 'k': kind});
  await bz.put(m.key, Map<String, dynamic>.from(e));
  if (context.mounted) toast(context, 'Saved');
}

/* ======================= STOCK ======================= */

class StockPage extends StatefulWidget {
  final bool add; // opened by "Add stock" on Home: asks at once
  const StockPage({super.key, this.add = false});
  @override
  State<StockPage> createState() => _StockPageState();
}

class _StockPageState extends State<StockPage> {
  bool ink = false; // which side is open: flex or ink

  @override
  void initState() {
    super.initState();
    if (widget.add) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _add();
      });
    }
  }

  /// Asks flex or ink first, then opens the form for it.
  Future<void> _add() async {
    final v = await sheet<String>(context, title: 'Add stock', sub: 'What do you want to add?', children: [
      Builder(
        builder: (c) => Column(children: [
          for (final (k, t, d, ic, col) in const [
            ('Normal Flex', 'Flex', 'Normal, star, backlit, vinyl, cloth…', Icons.layers_rounded, Color(0xFF1D4ED8)),
            ('Inks', 'Ink', 'Cyan, magenta, yellow, black, solvent', Icons.water_drop_rounded, Color(0xFFD6188B)),
            ('Other', 'Other item', 'Anything else in the shop', Icons.inventory_2_outlined, Color(0xFF475569)),
          ])
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              decoration: cardDeco(16),
              child: Material(
                type: MaterialType.transparency,
                child: ListTile(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  leading: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(color: col, borderRadius: BorderRadius.circular(12)),
                      child: Icon(ic, color: Colors.white, size: 23)),
                  title: Text(t, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700, color: C.ink)),
                  subtitle: Text(d, style: const TextStyle(fontSize: 12.5, color: C.mute)),
                  trailing: const Icon(Icons.chevron_right_rounded, color: C.nv),
                  onTap: () => Navigator.pop(c, k),
                ),
              ),
            ),
        ]),
      ),
    ]);
    if (v == null || !mounted) return;
    setState(() => ink = v == 'Inks');
    await editStock(context, null, v);
  }

  Widget _cell(String t, double w, Color c) => SizedBox(
        width: w,
        child: Padding(
          padding: const EdgeInsets.only(left: 4, right: 7),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Text(t, style: TextStyle(fontSize: 12.5, height: 1.3, fontWeight: FontWeight.w500, color: c)),
          ),
        ),
      );

  static const _wTotal = 64.0, _wUsed = 62.0, _wLeft = 76.0;

  /// Every roll type: rolls, feet bought, feet used, feet remaining.
  Widget _types(List<Map<String, dynamic>> l) {
    final cats = [...flexTypes, for (final c in const ['Black Star Flex', 'Rolls']) if (l.any((e) => e['cat'] == c)) c];
    Widget row(String c) {
      final ws = typeLines(c);
      String f(double v) => '${trimNum(v.roundToDouble())} ft';
      if (c == 'Cloth') {
        final units = <String, double>{};
        for (final e in l.where((e) => e['cat'] == c && _n(e['qty']) > 0)) {
          final u = '${e['unit']}' == 'Packets' ? 'packets' : 'pieces';
          units[u] = (units[u] ?? 0) + _n(e['qty']);
        }
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 9, 0, 9),
          child: Row(children: [
            Expanded(
                child: Text(catLabel(c),
                    style: const TextStyle(fontSize: 14.5, height: 1.3, fontWeight: FontWeight.w400, color: C.ink))),
            Column(children: [
              if (units.isEmpty)
                _cell('0 pieces', _wLeft, C.red)
              else
                for (final u in units.entries) _cell('${trimNum(u.value)} ${u.key}', _wLeft, const Color(0xFF0F7A3A)),
            ]),
          ]),
        );
      }
      // each width on its own line with its own feet; widths are never added together
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 9, 0, 9),
        child: Column(children: [
          Row(children: [
            Expanded(
              child: Text(c == 'Rolls' ? 'Other rolls' : catLabel(c),
                  style: const TextStyle(fontSize: 14.5, height: 1.3, fontWeight: FontWeight.w400, color: C.ink)),
            ),
            if (ws.isEmpty)
              _cell('0 ft', _wLeft, C.red),
          ]),
          for (final x in ws)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(children: [
                Expanded(
                  child: Text.rich(
                    TextSpan(text: '${trimNum(x.w)} ft ', children: [
                      TextSpan(
                          text: '× ${trimNum(x.qty)}',
                          style: const TextStyle(fontWeight: FontWeight.w500, color: C.ink)),
                      TextSpan(
                          text: ' (${[for (final p in x.parts.entries) '${trimNum(p.key)} ft × ${trimNum(p.value)}'].join(' + ')})',
                          style: const TextStyle(fontSize: 11)),
                    ]),
                    style: const TextStyle(fontSize: 12, height: 1.3, color: C.ink),
                  ),
                ),
                _cell(f(x.have), _wTotal, C.ink),
                _cell(f(x.used), _wUsed, const Color(0xFFB45309)),
                _cell(f(x.left), _wLeft, x.left < 1 ? C.red : const Color(0xFF0F7A3A)),
              ]),
            ),
        ]),
      );
    }

    return Container(
      decoration: cardDeco(18),
      clipBehavior: Clip.antiAlias,
      child: Stack(children: [
       Column(children: [
        Container(
          color: const Color(0xFFEAF0FC),
          padding: const EdgeInsets.fromLTRB(16, 9, 0, 9),
          child: Row(children: [
            const Expanded(child: Text('Flex type', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500, color: C.nv))),
            _cell('Total', _wTotal, C.nv),
            _cell('Used', _wUsed, C.nv),
            _cell('Stock', _wLeft, C.nv),
          ]),
        ),
        for (final (i, c) in cats.indexed) ...[
          if (i > 0) const Divider(height: 1, color: Color(0xFFD5DDEA)),
          row(c),
        ],
       ]),
        // upright lines between the columns, top to bottom
        for (final r in const [_wLeft, _wLeft + _wUsed, _wLeft + _wUsed + _wTotal])
          Positioned(top: 0, bottom: 0, right: r, child: Container(width: 1, color: const Color(0xFFD5DDEA))),
      ]),
    );
  }

  Widget _side(String t, IconData ic, bool forInk) {
    final on = ink == forInk;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => ink = forInk),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: 44,
          decoration: BoxDecoration(color: on ? C.nv : Colors.transparent, borderRadius: BorderRadius.circular(12)),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(ic, size: 19, color: on ? Colors.white : C.nv),
            const SizedBox(width: 7),
            Text(t, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: on ? Colors.white : C.nv)),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFFF6F8FC),
        appBar: _bar(context, 'Stock Material', [clearAllBtn(context, 'stock', () => bz.clear('stock')), const SizedBox(width: 4)]),
        floatingActionButton: FloatingActionButton.extended(
          backgroundColor: C.nv,
          foregroundColor: Colors.white,
          onPressed: _add,
          icon: const Icon(Icons.add_rounded),
          label: const Text('Add stock', style: TextStyle(fontWeight: FontWeight.w600)),
        ),
        body: ListenableBuilder(
          listenable: Listenable.merge([bz, Store.i]),
          builder: (_, __) {
            final l = bz.of('stock');
            Future.microtask(bz.syncUsage);
            final (flexL, inkL) = stockLines();
            final left = {for (final e in l) '${e['cat']}'}.expand(typeLines).fold(0.0, (a, x) => a + x.left);
            final cats = ink ? const ['Inks'] : [...stockCats.where((c) => c != 'Inks'), 'Rolls'];
            final rl = l.where(isRoll);
            final rolls = rl.fold(0.0, (t, e) => t + _n(e['qty']));
            final sq = rl.fold(0.0, (t, e) => t + rollWidth(e) * (_n(e['len']) > 0 ? _n(e['len']) : 164) * _n(e['qty']));
            return ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 100), children: [
              blueTop(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('Rolls in shop', style: TextStyle(color: Color(0xFF1B2434), fontSize: 13)),
                      const SizedBox(height: 4),
                      Text(trimNum(rolls), style: const TextStyle(color: C.nv, fontSize: 24, fontWeight: FontWeight.w700)),
                    ]),
                  ),
                  Container(width: 1, height: 44, color: C.line),
                  const SizedBox(width: 16),
                  Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    const Text('Stock sq.ft', style: TextStyle(color: Color(0xFF1B2434), fontSize: 13)),
                    const SizedBox(height: 4),
                    Text(trimNum(left.roundToDouble()),
                        style: const TextStyle(color: Color(0xFF0F7A3A), fontSize: 24, fontWeight: FontWeight.w700)),
                  ]),
                ]),
                if (bz.usedSq > 0) ...[
                  const Padding(padding: EdgeInsets.symmetric(vertical: 10), child: Divider(height: 1, color: C.line)),
                  Row(children: [
                    Expanded(
                      child: Text('Total ${trimNum(sq.roundToDouble())}  ·  Used ${trimNum(max(0.0, sq - left).roundToDouble())} sq.ft',
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
                    ),
                    TextButton(
                      onPressed: () async {
                        await bz.resetUsage();
                        if (context.mounted) toast(context, 'Reset · update roll counts below');
                      },
                      child: const Text('Reset'),
                    ),
                  ]),
                ],
              ])),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(4),
                decoration: cardDeco(16),
                child: Row(children: [
                  _side('Flex', Icons.layers_rounded, false),
                  const SizedBox(width: 4),
                  _side('Ink', Icons.water_drop_rounded, true),
                ]),
              ),
              const SizedBox(height: 12),
              if (!ink) ...[_types(l), const SizedBox(height: 12)],
              // same tables as Stock on the Home page
              Container(
                decoration: cardDeco(18),
                clipBehavior: Clip.antiAlias,
                child: _StockPanel(flexL, inkL, onlyInk: ink),
              ),
              const SizedBox(height: 4),
              if (!l.any((e) => cats.contains(e['cat'])))
                const Padding(
                  padding: EdgeInsets.all(30),
                  child: Text('Nothing added here yet.\nTap "Add stock".',
                      textAlign: TextAlign.center, style: TextStyle(color: C.mute, fontSize: 14)),
                ),
              for (final c in cats)
                if (l.any((e) => e['cat'] == c)) ...[
                  SectionLabel(catLabel(c)),
                  Container(
                    decoration: cardDeco(16),
                    clipBehavior: Clip.antiAlias,
                    child: Column(children: [
                      for (final (i, e) in l.where((e) => e['cat'] == c).indexed) ...[
                        if (i > 0) const Divider(height: 1, color: C.line),
                        _stockRow(context, e),
                      ]
                    ]),
                  ),
                ],
            ]);
          },
        ),
      );

  Widget _stockRow(BuildContext context, Map<String, dynamic> e) {
    final q = _n(e['qty']);
    final low = q <= _n(e['low']);
    Widget btn(IconData ic, double d) => InkWell(
          customBorder: const CircleBorder(),
          onTap: () async {
            e['qty'] = max(0, q + d);
            await bz.put('stock', e);
          },
          child: Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0xFFC9D2DE))),
            child: Icon(ic, size: 18, color: C.nv),
          ),
        );
    return InkWell(
      onTap: () => editStock(context, e),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${e['name']}', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5)),
              if (low)
                const Text('Low stock', style: TextStyle(fontSize: 12, color: C.red, fontWeight: FontWeight.w600))
              else if ('${e['note'] ?? ''}'.isNotEmpty)
                Text('${e['note']}', style: const TextStyle(fontSize: 12, color: C.mute)),
            ]),
          ),
          btn(Icons.remove_rounded, -1),
          SizedBox(
            width: 62,
            child: Column(children: [
              Text(trimNum(q), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: low ? C.red : C.nv)),
              Text('${e['unit']}', style: const TextStyle(fontSize: 11, color: C.mute)),
            ]),
          ),
          btn(Icons.add_rounded, 1),
        ]),
      ),
    );
  }
}

/// Roll types with standard widths (ft), lengths (m) and GSM / grade.
const rollSpecs = <String, (List<String>, List<String>, List<String>)>{
  'Normal Flex': (['3.2', '4', '5', '6', '8', '10'], ['50', '70', '100'], ['190 GSM', '200 GSM', '220 GSM', '240 GSM', '280 GSM', '340 GSM', '440 GSM Star']),
  'Backlit Flex': (['3.2', '4', '5', '6', '8', '10'], ['45', '50', '70'], ['440 GSM', '470 GSM', '510 GSM', '610 GSM']),
  'Vinyl': (['3', '3.5', '4', '4.5', '5'], ['30', '50'], ['80 µm', '100 µm', '120 µm']),
  'Black Back Flex': (['3.2', '4', '5', '6', '8', '10'], ['50', '70'], ['260 GSM', '280 GSM', '300 GSM', '340 GSM', '440 GSM', '510 GSM']),
  'Star Flex': (['3.2', '4', '5', '6', '8', '10'], ['50', '70'], ['240 GSM', '260 GSM', '280 GSM', '300 GSM', '340 GSM', '440 GSM']),
  'Clear Film': (['2', '3', '3.5', '4', '4.5', '5'], ['30', '50'], ['75 µm', '100 µm', '125 µm']),
  'Black Star Flex': (['3.2', '4', '5', '6', '8', '10'], ['50'], ['280 GSM', '300 GSM', '320 GSM', '340 GSM']),
  'One-Way Vision': (['3.25', '3.5', '4.16', '4.5', '5'], ['50'], ['120 µm', '140 µm', '160 µm']),
  'Highway Radium': (['2', '4'], ['45.7', '50'], ['Commercial', 'EGP Type I', 'HIP Type IV', 'DG3 Type XI']),
};
/// The roll types offered when adding, in this order.
const flexTypes = [
  'Normal Flex', 'Black Back Flex', 'Star Flex', 'Backlit Flex', 'Vinyl', 'One-Way Vision', 'Highway Radium', 'Clear Film', 'Cloth'
];
// 'Black Star Flex' is no longer offered; rolls already saved under it stay.
const stockCats = [...flexTypes, 'Black Star Flex', 'Inks', 'Other'];
// Cloth is counted in pieces or packets, everything else here in rolls and feet.
final rollTypes = [for (final c in flexTypes) if (rollSpecs.containsKey(c)) c];
String catLabel(String c) => switch (c) { 'Highway Radium' => 'Radium', 'One-Way Vision' => 'One Way Vision', _ => c };
String gradeLabel(String c) => c == 'Highway Radium'
    ? 'Grade'
    : (const ['Vinyl', 'One-Way Vision', 'Clear Film'].contains(c) ? 'Thickness' : 'GSM');
bool isRoll(Map e) => rollSpecs.containsKey(e['cat']) || e['cat'] == 'Rolls';

Future<void> editStock(BuildContext context, [Map<String, dynamic>? old, String start = 'Normal Flex']) async {
  final e = old == null
      ? <String, dynamic>{
          'id': _id(),
          'cat': start,
          'unit': start == 'Inks' ? 'Cans' : (start == 'Other' ? 'Pcs' : 'Rolls'),
        }
      : Map<String, dynamic>.from(old);
  var cat = '${e['cat']}';
  if (cat == 'Cloth' && e['unit'] == 'Rolls') e['unit'] = 'Pieces';
  final sp0 = rollSpecs[cat];
  var width = old != null && _n(e['w']) > 0 ? trimNum(_n(e['w'])) : (sp0?.$1[4] ?? '8');
  var lenM = old != null && _n(e['lenM']) > 0 ? trimNum(_n(e['lenM'])) : (sp0?.$2.first ?? '50');
  var gsm = '${e['gsm'] ?? (sp0?.$3.first ?? '')}';
  final (c0, l0) = inkOf(e);
  var color = c0.isEmpty ? 'Cyan' : c0, size = l0 > 0 ? '${trimNum(l0)} L' : '5 L';
  final name = TextEditingController(text: '${e['name'] ?? ''}');
  final qty = TextEditingController(text: old == null ? '' : trimNum(_n(e['qty'])));
  final low = TextEditingController(text: old == null ? '1' : trimNum(_n(e['low'])));

  String auto() {
    if (rollSpecs.containsKey(cat)) return '${catLabel(cat)} · $width ft · $lenM m · $gsm';
    if (cat == 'Inks') return color == 'Solvent' ? 'Solvent · $size' : '$color ink · $size';
    if (cat == 'Cloth') return 'Cloth';
    return name.text.trim();
  }

  void setCat(String v) {
    cat = v;
    final sp = rollSpecs[v];
    if (sp != null) {
      width = sp.$1.contains(width) ? width : sp.$1[sp.$1.length > 4 ? 4 : sp.$1.length - 1];
      lenM = sp.$2.first;
      gsm = sp.$3.first;
    }
    e['unit'] = switch (v) { 'Inks' => 'Cans', 'Other' => 'Pcs', 'Cloth' => 'Pieces', _ => 'Rolls' };
  }

  double sqft() => _n(width) * _n(lenM) * 3.28084;

  Widget chips(List<String> o, String v, void Function(String) on, {String suf = ''}) => Wrap(spacing: 6, runSpacing: 6, children: [
        for (final x in o)
          ChoiceChip(
            visualDensity: VisualDensity.compact,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            padding: const EdgeInsets.symmetric(horizontal: 2),
            label: Text('${catLabel(x)}$suf'),
            selected: v == x,
            showCheckmark: false,
            selectedColor: C.nv,
            labelStyle: TextStyle(color: v == x ? Colors.white : C.ink, fontWeight: FontWeight.w600, fontSize: 13),
            backgroundColor: Colors.white,
            side: BorderSide(color: v == x ? C.nv : const Color(0xFFC9D2DE)),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            onSelected: (_) => on(x),
          ),
      ]);
  Widget lab(String t) => Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 8),
      child: Text(t, style: const TextStyle(fontSize: 13, color: Color(0xFF1B2434), fontWeight: FontWeight.w600)));
  Widget sec(List<Widget> ch) => Container(
        margin: const EdgeInsets.only(top: 12),
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8F0))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: ch),
      );
  TextField num(TextEditingController c, String l, [ValueChanged<String>? ch]) => TextField(
      controller: c,
      onChanged: ch,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [AmountFmt()],
      decoration: InputDecoration(labelText: l));

  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (c) => StatefulBuilder(
      builder: (c, set) {
        final spec = rollSpecs[cat];
        return Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(c).viewInsets.bottom),
          child: SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * .92),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text(old != null ? 'Edit stock' : (start == 'Inks' ? 'Add ink' : (start == 'Other' ? 'Add item' : 'Add flex')),
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Color(0xFF111827))),
                  const SizedBox(height: 14),
                  // a new ink or other item has nothing to choose here
                  if (old == null && start == 'Normal Flex')
                    sec([lab('Type'), chips(flexTypes, cat, (v) => set(() => setCat(v)))])
                  else if (old != null)
                    pickField(context, 'Category', cat, () async {
                      final x = await pickSheet(context, 'Category', stockCats, cat,
                          labels: [for (final x in stockCats) catLabel(x)]);
                      if (x != null) set(() => setCat(x));
                    }),
                  if (spec != null) ...[
                    sec([lab('Width'), chips(spec.$1, width, (v) => set(() => width = v), suf: ' ft')]),
                    sec([lab('Length'), chips(spec.$2, lenM, (v) => set(() => lenM = v), suf: ' m')]),
                    sec([
                      lab(gradeLabel(cat)),
                      chips(spec.$3, gsm, (v) => set(() => gsm = v)),
                    ]),
                  ],
                  if (cat == 'Inks') ...[
                    sec([
                      lab('Colour'),
                      chips(['Cyan', 'Magenta', 'Yellow', 'Black', 'Light cyan', 'Light magenta', 'Solvent'], color,
                          (v) => set(() {
                                color = v;
                                if (v != 'Solvent' && const ['10 L', '20 L', '25 L'].contains(size)) size = '5 L';
                              })),
                    ]),
                    sec([lab('Can size'), chips(['1 L', '3 L', '5 L', '8 L', if (color == 'Solvent') ...['10 L', '20 L', '25 L']], size, (v) => set(() => size = v))]),
                  ],
                  if (cat == 'Cloth')
                    sec([
                      lab('Count in'),
                      chips(const ['Pieces', 'Packets'], '${e['unit']}', (v) => set(() => e['unit'] = v)),
                    ]),
                  if (cat == 'Other') ...[
                    const SizedBox(height: 14),
                    TextField(controller: name, decoration: const InputDecoration(labelText: 'Item name')),
                  ],
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(colors: [Color(0xFF0F2A78), Color(0xFF0B1D4D)]),
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: const [BoxShadow(color: Color(0x330B1D4D), blurRadius: 14, offset: Offset(0, 6))],
                    ),
                    child: spec == null
                        ? Text(auto().isEmpty ? 'Item' : auto(),
                            style: const TextStyle(fontWeight: FontWeight.w700, color: Colors.white, fontSize: 16))
                        : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                              Expanded(
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Text('$width ft roll',
                                      style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: Colors.white)),
                                  const SizedBox(height: 2),
                                  Text('${catLabel(cat)} · $lenM m · $gsm',
                                      style: const TextStyle(fontSize: 12.5, color: Color(0xFFC9D4F2))),
                                ]),
                              ),
                              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                                Text(trimNum(sqft().roundToDouble()),
                                    style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: Color(0xFF86EFAC))),
                                const Text('sq.ft / roll', style: TextStyle(fontSize: 12, color: Color(0xFFC9D4F2))),
                              ]),
                            ]),
                            if (_n(qty.text) > 0) ...[
                              const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 10), child: Divider(height: 1, color: Colors.white24)),
                              Row(children: [
                                Text('${trimNum(_n(qty.text))} rolls in shop',
                                    style: const TextStyle(fontSize: 13.5, color: Colors.white, fontWeight: FontWeight.w600)),
                                const Spacer(),
                                Text('Total ${trimNum((sqft() * _n(qty.text)).roundToDouble())} sq.ft',
                                    style: const TextStyle(fontSize: 14, color: Colors.white, fontWeight: FontWeight.w700)),
                              ]),
                            ],
                          ]),
                  ),
                  const SizedBox(height: 16),
                  Row(children: [
                    Expanded(
                        child: num(qty, cat == 'Inks'
                                ? 'Cans in shop'
                                : (cat == 'Cloth' ? '${e['unit']} in shop' : (cat == 'Other' ? 'Pieces in shop' : 'Rolls in shop')),
                            (_) => set(() {}))),
                    const SizedBox(width: 12),
                    Expanded(child: num(low, 'Alert below')),
                  ]),
                  const SizedBox(height: 18),
                  PrimaryBtn('Save', color: C.nv, onTap: () async {
                    final nm = auto();
                    if (nm.isEmpty) {
                      toast(c, 'Enter item name');
                      return;
                    }
                    e['name'] = nm;
                    e['cat'] = cat;
                    e['qty'] = _n(qty.text);
                    e['low'] = _n(low.text);
                    if (rollSpecs.containsKey(cat)) {
                      e['w'] = _n(width);
                      e['lenM'] = _n(lenM);
                      e['len'] = _n(lenM) * 3.28084;
                      e['gsm'] = gsm;
                    } else {
                      ['w', 'lenM', 'len', 'gsm'].forEach(e.remove);
                    }
                    await bz.put('stock', e);
                    if (c.mounted) Navigator.pop(c);
                  }),
                  if (old != null)
                    TextButton(
                      onPressed: () async {
                        await bz.remove('stock', e);
                        if (c.mounted) Navigator.pop(c);
                      },
                      child: const Text('Delete item', style: TextStyle(color: C.red, fontWeight: FontWeight.w600)),
                    ),
                ]),
              ),
            ),
          ),
        );
      },
    ),
  );
}

/* ======================= SMALL WIDGETS ======================= */

class SectionLabel extends StatelessWidget {
  final String t;
  const SectionLabel(this.t, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(2, 18, 2, 8),
        child: Text(t, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: Color(0xFF111827))),
      );
}

Widget _kv(String k, String v, {Color? c, bool big = false, bool bold = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
            child: Text(k,
                style: TextStyle(
                    fontSize: big ? 15 : 13.5, color: big ? C.ink : C.mute, fontWeight: big ? FontWeight.w700 : FontWeight.w500))),
        const SizedBox(width: 10),
        Flexible(
          child: Text(v,
              textAlign: TextAlign.right,
              style: TextStyle(
                  fontSize: big ? 19 : 14, fontWeight: big || bold ? FontWeight.w800 : FontWeight.w600, color: c ?? C.ink)),
        ),
      ]),
    );


/// Width in feet of a roll stock item (from its name, e.g. "10 ft").
/* ---- stock by roll width and by ink ---- */

const flexWidths = [4.0, 5.0, 6.0, 8.0, 10.0];

/// sq.ft printed by one 5 L tin. Yellow runs out sooner.
double tinSqft(String colour) => colour == 'Yellow' ? 800 : 1000;
const inkColours = <(String, Color)>[
  ('Cyan', Color(0xFF00A6D6)),
  ('Magenta', Color(0xFFD6188B)),
  ('Yellow', Color(0xFFF2C200)),
  ('Black', Color(0xFF111827)),
];

bool isFlexRoll(Map e) =>
    isRoll(e) && ('${e['cat']}'.contains('Flex') || e['cat'] == 'Rolls') && rollWidth(e) > 0;

/// Standard widths plus any other width kept in the shop (3.2 ft …).
List<double> stockWidths() =>
    ({...flexWidths, for (final e in bz.of('stock').where(isFlexRoll)) if (_n(e['qty']) > 0) rollWidth(e)}.toList()..sort());

bool isFlexType(String c) => c.contains('Flex') || c == 'Rolls';
double _rollFt(Map e) => rollWidth(e) * (_n(e['len']) > 0 ? _n(e['len']) : 164);
Iterable<Map<String, dynamic>> _rollsOf(String c) =>
    bz.of('stock').where((e) => e['cat'] == c && isRoll(e) && _n(e['qty']) > 0 && rollWidth(e) > 0);

/// Which roll a bill line is printed on, read from its work type.
/// A flex that is not in the shop is taken from Normal Flex, else from any flex there is.
String stockTypeOf(Item i) {
  final d = i.d.toLowerCase();
  bool has(List<String> l) => l.any(d.contains);
  final t = has(['one way', 'one-way', 'oneway'])
      ? 'One-Way Vision'
      : has(['radium'])
          ? 'Highway Radium'
          : has(['clear'])
              ? 'Clear Film'
              : has(['cloth', 'canvas'])
                  ? 'Cloth'
                  : has(['vinyl', 'vynyl', 'sticker'])
                      ? 'Vinyl'
                      : has(['backlit', 'back lit'])
                          ? 'Backlit Flex'
                          : has(['black'])
                              ? 'Black Back Flex'
                              : has(['star'])
                                  ? 'Star Flex'
                                  : 'Normal Flex';
  if (!isFlexType(t) || _rollsOf(t).isNotEmpty) return t;
  return ['Normal Flex', ...flexTypes.where(isFlexType), 'Black Star Flex', 'Rolls']
      .firstWhere((c) => _rollsOf(c).isNotEmpty, orElse: () => t);
}

/// The narrowest roll of that type a board fits on. Boards wider than every roll are joined from the widest one.
double widthIn(String type, Item i) {
  final side = min(i.w, i.h);
  var l = ({for (final e in _rollsOf(type)) rollWidth(e)}.toList()..sort());
  if (l.isEmpty) l = isFlexType(type) ? stockWidths() : [for (final w in rollSpecs[type]?.$1 ?? const ['4']) _n(w)];
  return l.firstWhere((w) => side <= w + .01, orElse: () => l.last);
}

/// Printing counted before widths were tracked: taken from every flex width in proportion.
double _oldUse() => max(
    0.0,
    bz.usedSq -
        bz.usedW.values.fold(0.0, (a, b) => a + b) -
        bz.usedT.entries.where((e) => !isFlexType(e.key.split('|').first)).fold(0.0, (a, e) => a + e.value));

/// Rolls of one type and width: feet bought and feet left.
class TypeLine {
  final double w, qty, have, left;
  final Map<double, double> parts; // feet in one roll -> how many such rolls
  const TypeLine(this.w, this.qty, this.have, this.left, this.parts);
  double get used => have - left;
}

List<TypeLine> typeLines(String c) {
  final parts = <double, Map<double, double>>{};
  for (final e in _rollsOf(c)) {
    final m = parts[rollWidth(e)] ??= {}, one = _rollFt(e).roundToDouble();
    m[one] = (m[one] ?? 0) + _n(e['qty']);
  }
  double sum(Iterable<Map> l) => l.fold(0.0, (a, e) => a + _rollFt(e).roundToDouble() * _n(e['qty']));
  final flex = bz.of('stock').where((e) => isFlexRoll(e) && _n(e['qty']) > 0).toList();
  final all = sum(flex);
  final ws = parts.keys.toList()..sort();
  return [
    for (final w in ws)
      () {
        final k = trimNum(w), m = parts[w]!;
        final have = m.entries.fold(0.0, (a, e) => a + e.key * e.value);
        var use = bz.usedT['$c|$k'] ?? 0;
        if (isFlexType(c)) {
          // use counted before types were tracked is shared by the flexes of this width
          final here = sum(flex.where((e) => rollWidth(e) == w));
          final typed = bz.usedT.entries
              .where((e) => e.key.endsWith('|$k') && isFlexType(e.key.split('|').first))
              .fold(0.0, (a, e) => a + e.value);
          final shared = max(0.0, (bz.usedW[k] ?? 0) - typed) + (all > 0 ? _oldUse() * here / all : 0);
          if (here > 0) use += shared * have / here;
        }
        return TypeLine(w, m.values.fold(0.0, (a, b) => a + b), have, max(0.0, have - use), m);
      }(),
  ];
}

/// Colour and litres of an ink entry, read from its name ("Cyan ink · 5 L").
(String, double) inkOf(Map e) {
  final m = RegExp(r'^(.+?)(?: ink)? · ([\d.]+) L').firstMatch('${e['name'] ?? ''}');
  return m == null ? ('', 0) : (m.group(1)!, _n(m.group(2)));
}

class StockLine {
  final String name;
  final Color? dot;
  final double have, order;
  final int? rolls; // rolls or tins left, an opened one counts as one
  const StockLine(this.name, this.have, this.order, {this.dot, this.rolls, this.perRoll = 0, this.can = '', this.litres});
  final String can; // tin size shown after an ink's name
  final double? litres; // solvent is counted in litres, not in ft
  final double perRoll; // sq.ft in one full roll or 5 L tin
  double get need => max(0.0, order - have);
}

/// (flex by width, ink by colour) — in stock, needed for pending orders, all in sq.ft.
(List<StockLine>, List<StockLine>) stockLines() {
  final ws = stockWidths();
  final have = {for (final w in ws) w: 0.0}, order = {for (final w in ws) w: 0.0}, qty = {for (final w in ws) w: 0.0};
  for (final e in bz.of('stock').where(isFlexRoll)) {
    final w = rollWidth(e);
    if (!have.containsKey(w)) continue;
    have[w] = have[w]! + w * (_n(e['len']) > 0 ? _n(e['len']) : 164) * _n(e['qty']);
    qty[w] = qty[w]! + _n(e['qty']);
  }
  final all = have.values.fold(0.0, (a, b) => a + b);
  final old = _oldUse();
  var ordered = 0.0;
  final did = <String, double>{};
  for (final e in bz.of('print')) {
    if (e['x'] != 1 && e['k'] != null) did['${e['k']}'] = (did['${e['k']}'] ?? 0) + numOf('${e['q']}');
  }
  for (final b in Store.i.bills.where((b) => !b.done && !b.estimate)) {
    for (final j in jobsOf(b)) {
      final ft = max(0.0, j.q - (did[j.k] ?? 0)) * j.one, i = Item(d: j.t, sz: j.sz, q: '1');
      ordered += ft;
      final t = stockTypeOf(i);
      if (!isFlexType(t)) continue; // vinyl, films and cloth are not flex rolls
      final w = widthIn(t, i);
      order[w] = (order[w] ?? 0) + ft;
    }
  }
  final litres = <String, double>{};
  final cans = <double>{};
  var solvents = 0.0;
  for (final e in bz.of('stock').where((e) => e['cat'] == 'Inks')) {
    final (c, l) = inkOf(e);
    litres[c] = (litres[c] ?? 0) + l * _n(e['qty']);
    if (c == 'Solvent' && _n(e['qty']) > 0) {
      cans.add(l);
      solvents += _n(e['qty']);
    }
  }
  double ink(String c) => max(0.0, (litres[c] ?? 0) * tinSqft(c) / 5 - bz.usedInk);
  double left(double w) => max(0.0, have[w]! - (bz.usedW[trimNum(w)] ?? 0) - (all > 0 ? old * have[w]! / all : 0));
  int rolls(double w) => have[w]! <= 0 ? 0 : (left(w) / (have[w]! / qty[w]!) - .001).ceil();
  return (
    [
      for (final w in ws) StockLine('${trimNum(w)} ft', left(w), order[w]!, rolls: rolls(w), perRoll: qty[w]! > 0 ? have[w]! / qty[w]! : w * 164),
    ],
    [
      for (final (c, col) in inkColours)
        StockLine(c, ink(c), ordered,
            dot: col, perRoll: tinSqft(c), can: '5 L', rolls: (ink(c) / tinSqft(c) - .001).ceil()),
      StockLine('Solvent', 0, 0,
          dot: const Color(0xFF94A3B8),
          rolls: solvents.ceil(),
          can: cans.isEmpty ? '5 L' : (cans.length == 1 ? '${trimNum(cans.first)} L' : ''),
          litres: litres['Solvent'] ?? 0),
    ],
  );
}

double rollWidth(Map e) {
  if (_n(e['w']) > 0) return _n(e['w']);
  final m = RegExp(r'(\d+(?:\.\d+)?)\s*ft').firstMatch('${e['name']}');
  return m == null ? 0 : double.parse(m.group(1)!);
}


/* ======================= BUSINESS: PAYMENT HISTORY ======================= */

/// Everything paid to labour, suppliers and shop rent, one month at a time.
class PayHistoryBox extends StatefulWidget {
  const PayHistoryBox({super.key});
  @override
  State<PayHistoryBox> createState() => _PayHistoryBoxState();
}

class _PayHistoryBoxState extends State<PayHistoryBox> {
  String mv = todayStr().substring(0, 7);

  void _shift(int n) {
    final d = DateTime(int.parse(mv.substring(0, 4)), int.parse(mv.substring(5, 7)) + n);
    setState(() => mv = ymd(d).substring(0, 7));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: bz,
        builder: (_, __) {
          final y = int.parse(mv.substring(0, 4)), mo = int.parse(mv.substring(5, 7));
          final rows = <(Mod, Map<String, dynamic>, Map)>[
            for (final m in [labourMod, supplierMod, rentMod])
              for (final e in bz.of(m.key))
                // newest first, also for payments made on the same day
                for (final p in _list(e, 'pays').reversed)
                  if ('${p['d']}'.startsWith(mv)) (m, e, p),
          ]..sort((a, b) => '${b.$3['d']}'.compareTo('${a.$3['d']}'));
          final tot = rows.fold(0.0, (s, r) => s + _n(r.$3['a']));
          return Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFE8EDF5)),
              boxShadow: const [BoxShadow(color: Color(0x140B2A6B), blurRadius: 12, offset: Offset(0, 5))],
            ),
            child: Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
                child: Row(children: [
                  const Expanded(
                    child: Text('Payment history',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: C.ink)),
                  ),
                  const SizedBox(width: 8),
                  MonthPick(
                    label: y == DateTime.now().year ? monFull[mo - 1] : '${monShort[mo - 1]} $y',
                    onPrev: () => _shift(-1),
                    onNext: mv.compareTo(todayStr().substring(0, 7)) < 0 ? () => _shift(1) : null,
                  ),
                ]),
              ),
              Container(
                margin: const EdgeInsets.fromLTRB(14, 0, 14, 8),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                decoration: BoxDecoration(color: const Color(0xFFE9F7EF), borderRadius: BorderRadius.circular(12)),
                child: Row(children: [
                  Expanded(
                    child: Text('Paid · ${rows.length} ${rows.length == 1 ? 'payment' : 'payments'}',
                        style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500, color: C.ink)),
                  ),
                  Text(inr0(tot),
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Color(0xFF0F7A3A))),
                ]),
              ),
              if (rows.isEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
                  child: Text('No payments in ${monFull[mo - 1]}', style: const TextStyle(fontSize: 13.5, color: C.mute)),
                ),
              for (final (i, r) in rows.indexed) ...[
                if (i > 0) const Divider(height: 1, indent: 14, endIndent: 14, color: C.line),
                InkWell(
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => RecPage(r.$1, '${r.$2['id']}'))),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                    child: Row(children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(color: r.$1.tint, borderRadius: BorderRadius.circular(10)),
                        child: Icon(r.$1.icon, color: r.$1.color, size: 18),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(_s(r.$2, r.$1.nameKey),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: C.ink)),
                          Text('${nice('${r.$3['d']}')} · ${'${r.$3['n'] ?? ''}'.isEmpty ? r.$1.title : r.$3['n']}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12, color: C.mute)),
                        ]),
                      ),
                      const SizedBox(width: 8),
                      Text(inr0(_n(r.$3['a'])),
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Color(0xFF0F7A3A))),
                    ]),
                  ),
                ),
              ],
              const SizedBox(height: 6),
            ]),
          );
        },
      );
}

/* ======================= HOME: TO PAY ======================= */

/// "To pay" line that opens downwards, like Stock on the Home page.
class ToPayBox extends StatefulWidget {
  const ToPayBox({super.key});
  @override
  State<ToPayBox> createState() => _ToPayBoxState();
}

class _ToPayBoxState extends State<ToPayBox> {
  bool open = false;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: bz,
        builder: (_, __) {
          final rows = <(Mod, Map<String, dynamic>, double)>[];
          for (final m in [labourMod, supplierMod, rentMod]) {
            for (final e in bz.of(m.key)) {
              final b = balOf(m, e);
              if (b > 0) rows.add((m, e, b));
            }
          }
          if (rows.isEmpty) return const SizedBox.shrink();
          rows.sort((a, b) => b.$3.compareTo(a.$3));
          final tot = rows.fold(0.0, (s, r) => s + r.$3);
          const red = Color(0xFFB91C1C);
          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFE8EDF5)),
              boxShadow: const [BoxShadow(color: Color(0x140B2A6B), blurRadius: 12, offset: Offset(0, 5))],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(17),
              child: Material(
                type: MaterialType.transparency,
                child: Column(children: [
                  InkWell(
                    onTap: () => setState(() => open = !open),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                      child: Row(children: [
                        const Icon(Icons.outbox_outlined, size: 21, color: C.nv),
                        const SizedBox(width: 9),
                        const Expanded(
                          child: Text('To pay', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: C.nv)),
                        ),
                        Text(inr0(tot), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: red)),
                        const SizedBox(width: 10),
                        Container(
                          width: 34,
                          height: 30,
                          decoration: BoxDecoration(
                              color: const Color(0xFFF3F6FC),
                              borderRadius: BorderRadius.circular(9),
                              border: Border.all(color: const Color(0xFFDDE4EF))),
                          child: AnimatedRotation(
                            turns: open ? .5 : 0,
                            duration: const Duration(milliseconds: 180),
                            child: const Icon(Icons.keyboard_arrow_down_rounded, size: 22, color: C.nv),
                          ),
                        ),
                      ]),
                    ),
                  ),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 260),
                    curve: Curves.easeOutCubic,
                    alignment: Alignment.topCenter,
                    child: !open
                        ? const SizedBox(width: double.infinity)
                        : Column(children: [
                            Container(
                              color: const Color(0xFFEAF0FC),
                              padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
                              child: const Row(children: [
                                Expanded(child: Text('Name', style: _payHead)),
                                Text('Balance', style: _payHead),
                                SizedBox(width: 70),
                              ]),
                            ),
                            for (final (i, r) in rows.indexed) ...[
                              if (i > 0) const Divider(height: 1, color: Color(0xFFD5DDEA)),
                              InkWell(
                                onTap: () => Navigator.push(
                                    context, MaterialPageRoute(builder: (_) => RecPage(r.$1, '${r.$2['id']}'))),
                                child: Padding(
                                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
                                  child: Row(children: [
                                    Expanded(
                                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                        Text(_s(r.$2, r.$1.nameKey),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                                fontSize: 14.5, height: 1.3, fontWeight: FontWeight.w600, color: C.ink)),
                                        Text(
                                            r.$1.key == 'labour'
                                                ? 'Labour · ${_s(r.$2, 'work')}'
                                                : (r.$1.key == 'rent'
                                                    ? 'Shop rent · this month'
                                                    : 'Material · ${_s(r.$2, 'type')}'),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(fontSize: 12, height: 1.3, color: C.mute)),
                                      ]),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(inr0(r.$3),
                                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: red)),
                                    const SizedBox(width: 12),
                                    SizedBox(
                                      width: 58,
                                      height: 32,
                                      child: FilledButton(
                                        style: FilledButton.styleFrom(
                                          backgroundColor: r.$1.color,
                                          padding: EdgeInsets.zero,
                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                        ),
                                        onPressed: () => payFlow(context, r.$1, r.$2, r.$3),
                                        child: const Text('Pay', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                                      ),
                                    ),
                                  ]),
                                ),
                              ),
                            ],
                          ]),
                  ),
                ]),
              ),
            ),
          );
        },
      );
}

const _payHead = TextStyle(fontSize: 12.5, height: 1.3, fontWeight: FontWeight.w700, color: C.ink);


/* ======================= HOME: STOCK STATS ROW ======================= */

/// "Stock" line at the bottom of the home card. Tapping it slides the same card open downwards.
class StockStatsRow extends StatefulWidget {
  const StockStatsRow({super.key});
  @override
  State<StockStatsRow> createState() => _StockStatsRowState();
}

class _StockStatsRowState extends State<StockStatsRow> {
  bool open = false;

  @override
  void initState() {
    super.initState();
    bz.load();
  }

  double _room = 300; // height left on the screen under this line, above the bottom bar

  void _drop() {
    final box = context.findRenderObject() as RenderBox?;
    if (!open && box != null) {
      final mq = MediaQuery.of(context);
      final bottom = box.localToGlobal(Offset.zero).dy + box.size.height;
      _room = max(190.0, mq.size.height - bottom - mq.viewPadding.bottom - 62 - 34);
    }
    setState(() => open = !open);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([bz, Store.i]),
        builder: (_, __) {
          Future.microtask(bz.syncUsage);
          final (flex, ink) = stockLines();
          final need = [...flex, ...ink].where((x) => x.need >= 1).length;
          final col = need > 0 ? const Color(0xFFFFCACA) : const Color(0xFFA6F5C3) /* on the blue box */;
          final bar = InkWell(
            borderRadius: open ? null : const BorderRadius.vertical(bottom: Radius.circular(24)),
            onTap: _drop,
            child: Column(children: [
              const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16), child: Divider(height: 1, color: Color(0x2EFFFFFF))),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: Row(children: [
                  const Icon(Icons.inventory_2_outlined, size: 19, color: Colors.white),
                  const SizedBox(width: 8),
                  const Text('Stock', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: Colors.white)),
                  const Spacer(),
                  Text(need > 0 ? '$need to buy' : 'Enough',
                      style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: col)),
                  const SizedBox(width: 10),
                  Container(
                    width: 34,
                    height: 30,
                    decoration: BoxDecoration(
                        color: const Color(0x26FFFFFF), borderRadius: BorderRadius.circular(9)),
                    child: AnimatedRotation(
                      turns: open ? .5 : 0,
                      duration: const Duration(milliseconds: 180),
                      child: const Icon(Icons.keyboard_arrow_down_rounded, size: 22, color: Colors.white),
                    ),
                  ),
                ]),
              ),
            ]),
          );
          return Column(mainAxisSize: MainAxisSize.min, children: [
            bar,
            AnimatedSize(
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: open
                  ? ConstrainedBox(constraints: BoxConstraints(maxHeight: _room), child: ColoredBox(color: Colors.white, child: _StockPanel(flex, ink)))
                  : const SizedBox(width: double.infinity),
            ),
          ]);
        },
      );
}

/// Flex first; ink is its own drop below it. Opening one closes the other, so the card stays small.
class _StockPanel extends StatefulWidget {
  final List<StockLine> flex, ink;
  final bool? onlyInk; // on the Stock page: just the flex (false) or the ink (true) table
  const _StockPanel(this.flex, this.ink, {this.onlyInk});
  @override
  State<_StockPanel> createState() => _StockPanelState();
}

class _StockPanelState extends State<_StockPanel> {
  bool inkOpen = false;

  static const _ok = Color(0xFF0F7A3A);

  Widget _cells(Widget name, List<Widget> v) => Row(children: [
        Expanded(flex: 18, child: name),
        for (final x in v) Expanded(flex: 10, child: Align(alignment: Alignment.centerRight, child: x)),
      ]);

  Widget _drop(String t, List<StockLine> lines, bool open) {
    final need = lines.where((x) => x.need >= 1).length;
    return Material(
      color: const Color(0xFFEAF0FC),
      child: InkWell(
        onTap: () => setState(() => inkOpen = !inkOpen),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 22, 8),
          child: Row(children: [
            Text(t, style: const TextStyle(fontSize: 13.5, height: 1.3, fontWeight: FontWeight.w600, color: C.nv)),
            const SizedBox(width: 10),
            for (final x in lines)
              if (x.dot != null)
                Container(
                    width: 11,
                    height: 11,
                    margin: const EdgeInsets.only(right: 4),
                    decoration: BoxDecoration(color: x.dot, shape: BoxShape.circle)),
            const Spacer(),
            if (!open && need > 0)
              Text('$need to buy',
                  style: const TextStyle(fontSize: 12, height: 1.3, fontWeight: FontWeight.w500, color: C.red)),
            const SizedBox(width: 6),
            AnimatedRotation(
              turns: open ? .5 : 0,
              duration: const Duration(milliseconds: 180),
              child: const Icon(Icons.keyboard_arrow_down_rounded, size: 22, color: C.nv),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _head(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
        child: _cells(Text(t, style: const TextStyle(fontSize: 11.5, height: 1.3, fontWeight: FontWeight.w500, color: C.ink)), [
          for (final h in const ['In stock', 'Orders', 'Need'])
            Text(h, style: const TextStyle(fontSize: 11.5, height: 1.3, fontWeight: FontWeight.w500, color: C.ink)),
        ]),
      );

  Widget _num(double v, Color c, [String unit = 'ft']) => FittedBox(
        fit: BoxFit.scaleDown,
        child: Text.rich(TextSpan(style: const TextStyle(height: 1.3), children: [
          TextSpan(text: trimNum(v.roundToDouble()), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: c)),
          TextSpan(text: ' $unit', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w400, color: c)),
        ])),
      );

  Widget _row(StockLine x) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
        child: _cells(
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (x.dot != null) ...[
                Container(width: 12, height: 12, decoration: BoxDecoration(color: x.dot, shape: BoxShape.circle)),
                const SizedBox(width: 7),
              ],
              Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text.rich(
                  TextSpan(text: x.dot == null ? '${x.name} roll ' : '${x.name} ', children: [
                    if (x.can.isNotEmpty) TextSpan(text: '${x.can} ', style: const TextStyle(fontSize: 11.5)),
                    TextSpan(text: '× ${x.rolls ?? 0}', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w400)),
                  ]),
                  style: const TextStyle(fontSize: 13, height: 1.3, fontWeight: FontWeight.w500, color: C.ink),
                ),
                if (x.litres == null)
                  Text('1 ${x.dot == null ? 'roll' : 'tin'} = ${trimNum(x.perRoll.roundToDouble())} ft',
                      style: const TextStyle(
                          fontSize: 10, height: 1.3, letterSpacing: 0, fontWeight: FontWeight.w400, color: C.mute)),
              ]),
            ]),
          ),
          x.litres != null
              ? [_num(x.litres!, _ok, 'L'), for (var i = 0; i < 2; i++) const Text('–', style: TextStyle(color: C.mute))]
              : [
                  _num(x.have, _ok),
                  _num(x.order, const Color(0xFFB45309)),
                  _num(x.need, x.need >= 1 ? C.red : _ok),
                ],
        ),
      );

  Widget _body(String t, List<StockLine> lines, bool open) => AnimatedSize(
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: !open
            ? const SizedBox(width: double.infinity)
            : Column(children: [
                _head(t),
                for (final x in lines) ...[
                  const Divider(height: 1, color: Color(0xFFD5DDEA)),
                  _row(x),
                ],
                const SizedBox(height: 2),
              ]),
      );

  @override
  Widget build(BuildContext context) => switch (widget.onlyInk) {
        true => _body('Colour', widget.ink, true),
        false => _body('Roll', widget.flex, true),
        null => _both(context),
      };

  Widget _both(BuildContext context) => ClipRRect(
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(23)),
        child: SingleChildScrollView(
          physics: const ClampingScrollPhysics(),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _drop('Flex stock', widget.flex, !inkOpen),
            _body('Roll', widget.flex, !inkOpen),
            const Divider(height: 1, color: Colors.white),
            _drop('Ink stock', widget.ink, inkOpen),
            _body('Colour', widget.ink, inkOpen),
            Container(
              color: const Color(0xFFF3F6FC),
              padding: const EdgeInsets.fromLTRB(16, 2, 4, 2),
              child: Row(children: [
                const Expanded(
                    child: Text('ft = sq.ft', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: C.ink))),
                TextButton(
                    onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const StockPage(add: true))),
                    child: const Text('Add stock', style: TextStyle(fontWeight: FontWeight.w700))),
              ]),
            ),
          ]),
        ),
      );
}

/* ======================= BUSINESS PAGE ======================= */

double bizToPay() {
  var t = 0.0;
  for (final m in [labourMod, supplierMod, rentMod]) {
    for (final e in bz.of(m.key)) {
      t += balOf(m, e);
    }
  }
  return t;
}

class BusinessPage extends StatelessWidget {
  const BusinessPage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFFF6F8FC),
        appBar: _bar(context, 'Business'),
        body: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 30), children: [
          Stack(clipBehavior: Clip.none, children: [
            Positioned(
              left: -16,
              right: -16,
              top: 0,
              height: 70,
              child: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFF0F2A78), Color(0xFF081A52)],
                  ),
                  borderRadius: BorderRadius.vertical(bottom: Radius.elliptical(1000, 12)),
                ),
              ),
            ),
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: BizGrid(staffCard: SizedBox.shrink()),
            ),
          ]),
          const SizedBox(height: 12),
          const ToPayBox(),
          const PayHistoryBox(),
        ]),
      );
}

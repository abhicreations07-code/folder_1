import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

double numOf(Object? v) {
  if (v == null) return 0;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString().replaceAll(',', '').trim()) ?? 0;
}

String ymd(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
String todayStr() => ymd(DateTime.now());
DateTime parseYmd(String s) {
  final p = s.split('-');
  if (p.length != 3) return DateTime.now();
  return DateTime(int.parse(p[0]), int.parse(p[1]), int.parse(p[2]));
}

String addDays(String s, int n) => ymd(parseYmd(s).add(Duration(days: n)));

const monShort = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const monFull = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December'
];
/// The shop is closed on Sundays.
bool isSunday(String d) => parseYmd(d).weekday == DateTime.sunday;

const weekDays = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

String fmtD(String s) {
  if (s.isEmpty) return '—';
  final p = s.split('-');
  if (p.length != 3) return s;
  return '${p[2]}/${p[1]}/${p[0]}';
}

/// 29 December
String longDate(String s) {
  if (s.isEmpty) return '';
  final d = parseYmd(s);
  return '${d.day} ${monFull[d.month - 1]}${d.year == DateTime.now().year ? '' : ' ${d.year}'}';
}

String nice(String s) {
  if (s.isEmpty) return '';
  final d = parseYmd(s);
  return '${d.day} ${monShort[d.month - 1]}';
}

String _group(int n) => _groupC(n); // 30 Dec 2026: commas on every amount (₹37,285)

/// Indian commas: 1,25,000
String _groupC(int n) {
  final s = n.toString();
  if (s.length <= 3) return s;
  final last3 = s.substring(s.length - 3);
  var rest = s.substring(0, s.length - 3);
  final parts = <String>[];
  while (rest.length > 2) {
    parts.insert(0, rest.substring(rest.length - 2));
    rest = rest.substring(0, rest.length - 2);
  }
  if (rest.isNotEmpty) parts.insert(0, rest);
  return '${parts.join(',')},$last3';
}

String inr0(double v) => '₹${v < 0 ? '-' : ''}${_group(v.abs().round())}';

/// Amount with commas, for the Home page.
String inrC(double v) => '₹${v < 0 ? '-' : ''}${_groupC(v.abs().round())}';
String inr(double v) {
  final neg = v < 0;
  final a = v.abs();
  final r = (a * 100).round();
  final whole = r ~/ 100;
  final paise = (r % 100).toString().padLeft(2, '0');
  // paise only when there are some: ₹124, ₹124.50
  return '₹${neg ? '-' : ''}${_group(whole)}${r % 100 == 0 ? '' : '.$paise'}';
}

String trimNum(double v) {
  if (v == v.roundToDouble()) return v.toInt().toString();
  return double.parse(v.toStringAsFixed(2)).toString();
}

String words(double value) {
  var n = value.abs().floor();
  if (n == 0) return 'Zero';
  const a = [
    '', 'One', 'Two', 'Three', 'Four', 'Five', 'Six', 'Seven', 'Eight', 'Nine', 'Ten', 'Eleven',
    'Twelve', 'Thirteen', 'Fourteen', 'Fifteen', 'Sixteen', 'Seventeen', 'Eighteen', 'Nineteen'
  ];
  const b = ['', '', 'Twenty', 'Thirty', 'Forty', 'Fifty', 'Sixty', 'Seventy', 'Eighty', 'Ninety'];
  String two(int x) => x < 20 ? a[x] : b[x ~/ 10] + (x % 10 > 0 ? ' ${a[x % 10]}' : '');
  String three(int x) =>
      (x >= 100 ? '${a[x ~/ 100]} Hundred${x % 100 > 0 ? ' ' : ''}' : '') + (x % 100 > 0 ? two(x % 100) : '');
  final cr = n ~/ 10000000, l = (n ~/ 100000) % 100, th = (n ~/ 1000) % 100, h = n % 1000;
  var s = '';
  if (cr > 0) s += '${three(cr)} Crore ';
  if (l > 0) s += '${two(l)} Lakh ';
  if (th > 0) s += '${two(th)} Thousand ';
  if (h > 0) s += three(h);
  return s.trim();
}

class Item {
  String d, sz, r, k, q;

  /// What the banner is for (Birthday - Ravi, Shop opening...); printed above the work name on the bill.
  String m;

  /// 'pc': r is the price of one flex. 'sq': r is ₹/sq.ft, kept for bills made before quantity was added.
  String u;

  /// The design charge of this work: its size (empty = the flex size) and its price.
  String dz, dp;
  String dq; // how many designs (empty = 1); [dp] is the price of one
  bool don; // design charge switched on
  bool con; // its charges switched on

  /// Charges that belong to this work: frame, fitting, gumming...
  List<Charge> ch;

  /// Offset work: copies, paper, sides... by the names in [offsetSpecs].
  Map<String, String> o;
  Item({this.d = '', this.sz = '', this.r = '', this.k = 'flex', this.q = '', this.u = 'pc', this.m = '', this.dz = '', this.dp = '', this.dq = '', bool? don, bool? con, List<Charge>? ch, Map<String, String>? o})
      : don = don ?? dp.isNotEmpty,
        con = workNames.containsKey(k) || (con ?? (ch ?? const []).isNotEmpty),
        ch = ch ?? [],
        o = o ?? {};
  bool get perSqft => !offset && u == 'sq';

  /// How many flexes of this size (left empty = 1).
  double get pieces => offset || perSqft || q.trim().isEmpty ? 1 : numOf(q);
  bool get offset => k == 'offset';
  bool get mic => k == 'mic';
  bool get auto => k == 'auto'; // frame and flex on an auto, without the mic
  bool get parts => workNames.containsKey(k); // everything typed is in [o]
  bool get isFlex => !offset && !parts;

  double get designs => numOf(dq) > 0 ? numOf(dq) : 1;
  double get design => don ? numOf(dp) * designs : 0;
  String get designSize => dz.trim().isEmpty ? sz.trim() : dz.trim();
  double get charges => !con ? 0 : ch.fold(0.0, (s, c) => s + c.amount) + micLines.fold(0.0, (s, l) => s + l.amount);

  /// This work with its design and charges.
  double get total => amount + design + charges;

  /// Nothing typed in it yet.
  bool get empty => parts
      ? m.trim().isEmpty && (o['type'] ?? '').trim().isEmpty && total == 0
      : offset
      ? m.trim().isEmpty && numOf(q) == 0 && numOf(r) == 0 && total == 0
      : d.trim().isEmpty && m.trim().isEmpty && sz.trim().isEmpty && numOf(r) == 0 && total == 0;

  /// "Birthday - Ravi (Flex Banner)"
  String get title {
    final w = d.trim().isEmpty ? (offset ? 'Offset printing' : 'Flex printing') : d.trim();
    return m.trim().isEmpty ? w : '${m.trim()} ($w)';
  }
  double get w => _parse().$1;
  double get h => _parse().$2;
  (double, double) _parse() {
    final m = RegExp(r'([\d.]+)\s*(?:[x×X*/,-]|\s)\s*([\d.]+)').firstMatch(sz);
    if (m != null) return (numOf(m.group(1)), numOf(m.group(2)));
    final o = RegExp(r'[\d.]+').firstMatch(sz);
    return (o != null ? numOf(o.group(0)) : 0, 0);
  }

  double get area => offset ? 0 : w * h * pieces;
  /// The price typed is for all of them together (1000 cards for 450), not for one.
  bool get lot => offset && u == 'lot';

  // ---- mic announcement: everything typed is in [o] ----
  double _o(String k) => numOf(o[k]);
  double get _autos => _o('aq') > 0 ? _o('aq') : 1;
  double get micDays => _o('ad') > 0 ? _o('ad') : 1;
  bool get micOwn => o['own'] == '1';
  bool get micFlex => o['flex'] != '0';
  double get autos => _autos;
  int get micSides => min(12, _o('sides').round());

  /// Days that the frame setup is out: the auto's days unless something else is typed.
  double get setupDays => _o('sd') > 0 ? _o('sd') : micDays;

  /// One flex on the auto, as a work of its own (for its size and its feet).
  Item sideFlex(int n) => Item(d: 'Flex Banner', sz: o['s${n}z'] ?? '', q: o['s${n}q'] ?? (auto ? trimNum(_autos) : '1'), r: o['s${n}r'] ?? '', dp: o['s${n}d'] ?? '');

  /// What a cutout is made of.
  bool made(String what) => (o['made'] ?? '').split(',').contains(what);

  /// The flex or vinyl of a cutout, for the stock.
  Item? get cutPrint => k != 'cutout' || !(made('Flex') || made('Vinyl'))
      ? null
      : Item(d: made('Vinyl') ? 'Vinyl Printing' : 'Flex Banner', sz: o['sz'] ?? '', q: o['q'] ?? '1');

  /// The lines of led work, cutouts, placards and a selfie booth.
  List<MicLine> get _workLines {
    MicLine one(String name, String key) => MicLine(name, const [], '1', _o(key), _o(key));
    final sz = Item(sz: o['sz'] ?? '', q: o['q'] ?? '1', r: o['r'] ?? ''), type = (o['type'] ?? '').trim();
    final l = [
      if (k == 'selfie') ...[
        for (final x in boothItems)
          if (o['on $x'] == '1') one(x, 'it $x'),
      ] else
        MicLine(type.isEmpty ? d : type,
            [if (k == 'cutout') (o['made'] ?? '').split(',').where((x) => x.isNotEmpty).join(', ')], trimNum(sz.pieces), numOf(sz.r), sz.amount, sz),
      one('Design', 'des'),
      if (k == 'led' || k == 'selfie') ...[one('Transport', 'tra'), one('Fitting', 'fit')],
      if (k == 'placard') one('Making', 'mak'),
      if (k == 'cutout') ...[
        one('Pasting', 'pas'),
        if (made('Wood')) one('Carpenter', 'car'),
        if (made('Iron')) one('Welding', 'wel'),
        MicLine('Wooden poles rent', ['${trimNum(_n('pd'))} ${_n('pd') == 1 ? 'day' : 'days'}'], trimNum(_n('pq')), _o('pr'), _n('pq') * _n('pd') * _o('pr')),
        MicLine('Auto transport', ['${trimNum(_n('tq'))} ${_n('tq') == 1 ? 'trip' : 'trips'}'], trimNum(_n('tq')), _o('tr'), _n('tq') * _o('tr')),
        one('Installation', 'ins'),
        one('Extra labour', 'lab'),
      ],
    ];
    return l.where((x) => x.amount > 0).toList();
  }

  double _n(String k) => _o(k) > 0 ? _o(k) : 1;

  List<MicLine> get micLines {
    if (!parts) return const [];
    if (!mic && !auto) return _workLines;
    String days(double d) => '${trimNum(d)} ${d == 1 ? 'day' : 'days'}';
    final autos = _autos > 1 ? '${trimNum(_autos)} autos' : '';
    final voice = switch (o['voice']) { 'Both' => 'Male and female voice', null || '' => '', _ => '${o['voice']} voice' };
    final sides = micSides > 0 ? '$micSides ${micSides == 1 ? 'side' : 'sides'}' : '';
    final many = auto ? _autos : 1.0; // here the frame is paid for every auto
    final l = [
      if (mic) ...[
      MicLine('Voice recording', [voice, if (_o('mins') > 0) '${trimNum(_o('mins'))} ${_o('mins') == 1 ? 'minute' : 'minutes'}'], '1', _o('vr'), _o('vr')),
      MicLine('Pendrive', [if ((o['pf'] ?? '').isNotEmpty) '${o['pf']} format'], trimNum(max(1, _o('pq'))), _o('pr'), max(1, _o('pq')) * _o('pr')),
      MicLine('Auto rent', [autos], days(micDays), _o('ar'), _autos * micDays * _o('ar')),
      ],
      micOwn
          ? MicLine('Auto frame setup', [sides], trimNum(many), _o('sp'), many * _o('sp'))
          : MicLine('Auto frame setup rent', [sides, if (auto) autos], days(setupDays), _o('sr'), many * setupDays * _o('sr')),
      if (micFlex)
        for (var n = 1; n <= micSides; n++)
          MicLine('Auto flex, side $n', [if (sideFlex(n).design > 0) 'Design ₹${trimNum(sideFlex(n).design)}'],
              trimNum(sideFlex(n).pieces), numOf(sideFlex(n).r), sideFlex(n).amount + sideFlex(n).design, sideFlex(n)),
      if (mic) ...[
      MicLine('Battery rent', [autos], days(micDays), _o('bat'), _autos * micDays * _o('bat')),
      MicLine('Driver bata', [autos], days(micDays), _o('drv'), _autos * micDays * _o('drv')),
      MicLine('Fuel', const [], '1', _o('fuel'), _o('fuel')),
      ],
    ];
    return l.where((x) => x.amount > 0).toList();
  }
  OffsetSpec? get spec => offset ? offsetSpecs[d.trim()] : null;

  /// Offset size as it is printed: "A4", "3.5 × 2 in".
  String get offSize {
    final p = RegExp(r'([\d.]+)\s*[x×X*]\s*([\d.]+)').firstMatch(sz);
    return p == null ? sz.trim() : '${p.group(1)} × ${p.group(2)} in';
  }

  /// Last number of the bill books: 10 books of 50 from 101 go up to 600.
  int get lastNo {
    final a = numOf(o['no']).round(), n = (numOf(q) * numOf(o['sets'])).round();
    return a > 0 && n > 0 ? a + n - 1 : 0;
  }

  /// What was chosen for this offset work, two on a line, for the bill.
  List<String> get offLines {
    final fs = [for (final row in spec?.rows ?? const <List<OffsetField>>[]) ...row];
    final l = <String>[
      for (final f in fs)
        if (f.k != 'sz' && (o[f.k] ?? '').trim().isNotEmpty && !(f.k == 'paper' && (o['gsm'] ?? '').isNotEmpty))
          f.k == 'gsm' && (o['paper'] ?? '').isNotEmpty
              ? '${o['paper']!.trim()} ${o['gsm']!.trim()} GSM'
              : f.k == 'no' && lastNo > 0 ? 'No. ${o['no']!.trim()} to $lastNo' : f.show.replaceAll('%', o[f.k]!.trim()),
      // boxes that earlier bills had
      if (offset && spec != null)
        for (final e in _oldShow.entries)
          if (!fs.any((f) => f.k == e.key) && (o[e.key] ?? '').trim().isNotEmpty) e.value.replaceAll('%', o[e.key]!.trim()),
    ];
    return [for (var i = 0; i < l.length; i += 2) l.skip(i).take(2).join(', ')];
  }

  double get amount => lot ? numOf(r) : offset ? numOf(q) * numOf(r) : (perSqft ? area : pieces) * numOf(r);
  // A price for all is also written as a price for one, so that an older app shows the same total.
  // The mic work goes as an offset work with its parts as charges: an older app shows the same total.
  Map<String, dynamic> toJson() => parts
      ? {'d': workNames[k], 'sz': '', 'r': '', 'k': 'offset', 'q': '', 'u': 'pc', 'o': o, if (m.isNotEmpty) 'm': m, 'don': false, 'con': true,
          'ch': [for (final l in micLines) Charge(t: workCharges[k]!.contains(l.name) && !mic && !auto ? '${l.name} ' : l.name, r: '${l.amount}').toJson(), for (final c in ch) c.toJson()]}
      : {'d': d, 'sz': sz, 'r': lot && numOf(q) > 0 ? '${numOf(r) / numOf(q)}' : r, 'k': k,
        'q': lot && numOf(q) == 0 ? '1' : q, 'u': lot ? 'pc' : u, if (lot) 'lot': r, if (o.isNotEmpty) 'o': o, if (m.isNotEmpty) 'm': m,
        if (dz.isNotEmpty) 'dz': dz, if (dp.isNotEmpty) 'dp': designs == 1 ? dp : trimNum(numOf(dp) * designs), // an older app knows only the whole amount
        if (dp.isNotEmpty && designs != 1) ...{'du': dp, 'dq': dq}, 'don': don, if (ch.isNotEmpty) 'con': con, if (ch.isNotEmpty) 'ch': ch.map((e) => e.toJson()).toList()};
  factory Item.fromJson(Map m) {
    var sz = (m['sz'] ?? '').toString();
    if (sz.isEmpty && (m['w'] ?? '').toString().isNotEmpty) sz = '${m['w']} x ${m['h'] ?? ''}';
    final o = {for (final e in ((m['o'] as Map?) ?? {}).entries) '${e.key}': '${e.value}'};
    if (m['k'] == 'offset' && workNames.containsValue(m['d'])) {
      final k = workNames.entries.firstWhere((e) => e.value == m['d']).key;
      return Item(
          k: k, d: '${m['d']}', m: (m['m'] ?? '').toString(), o: o,
          ch: ((m['ch'] as List?) ?? [])
              .map((e) => Charge.fromJson(e as Map))
              .where((c) => k == 'mic' ? !MicLine.owns(c.t) : k == 'auto' ? !c.t.startsWith('Auto f') : workCharges[k]!.contains(c.t))
              .toList());
    }
    // the first offset bills had the weight in the paper box
    final g = RegExp(r'^(\d+) GSM$').firstMatch(o['paper'] ?? '');
    if (g != null && !o.containsKey('gsm')) {
      o['gsm'] = g.group(1)!;
      o.remove('paper');
    }
    return Item(
        d: (m['d'] ?? '').toString(),
        sz: sz,
        r: (m['lot'] ?? m['r'] ?? '').toString(),
        k: (m['k'] ?? 'flex').toString(),
        q: (m['q'] ?? '').toString(),
        u: m['lot'] != null ? 'lot' : (m['u'] ?? 'sq').toString(),
        o: o,
        m: (m['m'] ?? '').toString(),
        dz: (m['dz'] ?? '').toString(),
        dp: (m['du'] ?? m['dp'] ?? '').toString(),
        dq: (m['dq'] ?? '').toString(),
        don: m['don'] is bool ? m['don'] as bool : null,
        con: m['con'] is bool ? m['con'] as bool : null,
        ch: ((m['ch'] as List?) ?? []).map((e) => Charge.fromJson(e as Map)).toList());
  }
}

/// One box of an offset work. [show] is how it is printed on the bill, % being what was chosen.
class OffsetField {
  final String k, label, show;
  final List<String> opts; // empty: typed
  final bool number;
  const OffsetField(this.k, this.label, {this.show = '%', this.opts = const [], this.number = false});
}

/// Which boxes each offset work needs.
class OffsetSpec {
  final String who, qty, one; // "Printed for", "Books", "book"
  final bool lot; // one price for all
  final List<List<OffsetField>> rows;
  final Map<String, String> first; // filled in at the start
  final bool bind; // has a binding charge box
  const OffsetSpec(this.who, this.qty, this.one, this.rows, {this.lot = false, this.bind = false, this.first = const {}});

  /// Charges with a box of their own.
  List<String> get money => ['Transport', 'UV coating', if (bind) 'Binding'];
}

/// Names always look neat, however they were typed: kalam greetings SHOP becomes Kalam Greetings Shop.
/// Short words in capitals stay (SVS, LED), and so does anything with a digit, a dot or an @ in it.
String neat(String s) => s.replaceAllMapped(RegExp(r'\S+'), (m) {
      final w = m[0]!;
      if (RegExp(r'[@\d/]|\.\w').hasMatch(w)) return w;
      final i = w.indexOf(RegExp(r'[A-Za-z]'));
      if (i < 0) return w;
      final rest = w.substring(i + 1);
      return w.substring(0, i) + w[i].toUpperCase() + (w.length - i > 4 ? rest.toLowerCase() : rest);
    });

const micName = 'Mic announcement';
const autoName = 'Auto Publicity';

/// The kinds of work of a bill, in the order they are printed.
const kinds = {
  'flex': 'Flex', 'offset': 'Offset', 'mic': 'Mic', 'auto': autoName, //
  'led': 'LED Work', 'cutout': 'Cutout Work', 'placard': 'Placards', 'selfie': 'Selfie Booth'
};

/// The kinds that have boxes of their own, by the name that is saved and printed.
const workNames = {
  'mic': micName, 'auto': autoName, //
  'led': 'LED Work', 'cutout': 'Cutout Work', 'placard': 'Placards', 'selfie': 'Selfie Booth'
};
const _newWorks = ['led', 'cutout', 'placard', 'selfie'];

/// What can be ticked for a selfie booth.
const boothItems = ['Iron frame', 'Flex print', 'Vinyl print', 'Cutouts', 'LED lights', 'Flowers', 'Balloons', 'Props', 'Red carpet'];

/// One line of a mic announcement on the bill.
class MicLine {
  final String name, qty;
  final List<String> _more;
  final double rate, amount;
  final Item? flex;
  const MicLine(this.name, this._more, this.qty, this.rate, this.amount, [this.flex]);
  String get detail => _more.where((x) => x.isNotEmpty).join(', ');
  static bool owns(String t) =>
      t.startsWith('Auto ') || const ['Voice recording', 'Pendrive', 'Battery rent', 'Driver bata', 'Fuel'].contains(t);
}

const _colours = ['Single colour', 'Two colour', 'Multi colour'];
const _sides = ['One side', 'Both sides'];
const _sheetSizes = ['A3', 'A4', 'A5', 'A6'];
const _paper = OffsetField('paper', 'Paper',
    opts: ['Art paper', 'Art card', 'Maplitho', 'Bond paper', 'Executive bond', 'Ivory board', 'Duplex board', 'Texture paper', 'NCR paper']);
const _gsm = OffsetField('gsm', 'GSM', show: '% GSM', opts: ['60', '70', '80', '90', '100', '130', '170', '220', '250', '300', '350']);
const _lam = OffsetField('lam', 'Lamination', show: '% lamination', opts: ['Gloss', 'Matt', 'Velvet', 'Thermal']);
const _fold = OffsetField('fold', 'Fold', opts: ['No fold', '2 fold', '3 fold', '4 fold']);

/// How the boxes that are gone now are printed on earlier bills.
const _oldShow = {'col': '%', 'side': '%', 'fin': '%', 'model': 'Model no. %', 'env': '%', 'type': '% calendar', 'year': 'Year %'};

const offsetSpecs = <String, OffsetSpec>{
  'Bill Books': OffsetSpec('Printed for (shop name)', 'Books', 'book', [
    [
      OffsetField('sz', 'Size', opts: ['A4', 'A5', 'A6', '1/3', '1/4', '1/5', '1/6', '1/8']),
      OffsetField('copy', 'Copies', show: '% copy', opts: ['Single', '1 + 1', '1 + 2', '1 + 3'])
    ],
    [
      OffsetField('sets', 'Sets per book', show: '% sets per book', opts: ['25', '50', '100']),
      OffsetField('no', 'Number from', show: 'No. from %', number: true)
    ],
    [_paper, _gsm],
  ], bind: true, first: {'sz': 'A4', 'copy': '1 + 1', 'sets': '50'}),
  'Visiting Cards': OffsetSpec('Name', 'Cards', 'card', [
    [OffsetField('sz', 'Size (inch)'), OffsetField('side', 'Sides', opts: _sides)],
    [_paper, _gsm],
    [_lam],
  ], lot: true, first: {'sz': '3.5 x 2'}),
  'Wedding Cards': OffsetSpec('Names', 'Cards', 'card', [
    [OffsetField('sz', 'Size (inch)'), _fold],
    [_paper, _gsm],
    [_lam, OffsetField('cover', 'Cover printing', show: 'Cover printing: %', opts: ['Yes', 'No'])],
  ]),
  'Occasion Cards': OffsetSpec('Printed for', 'Cards', 'card', [
    [OffsetField('sz', 'Size (inch)'), _gsm],
  ], bind: true),
  'Calendars': OffsetSpec('Printed for (shop name)', 'Calendars', 'calendar', [
    [
      OffsetField('sz', 'Size (inch)'),
      OffsetField('sheet', 'Sheets', opts: ['1 sheet', '4 sheets', '6 sheets', '12 sheets'])
    ],
    [_paper, _gsm],
  ]),
  'Pamphlets': OffsetSpec('Printed for', 'Quantity', 'pamphlet', [
    [OffsetField('sz', 'Size', opts: _sheetSizes), OffsetField('side', 'Sides', opts: _sides)],
    [_paper, _gsm],
  ], lot: true),
  'Brochures': OffsetSpec('Printed for', 'Quantity', 'brochure', [
    [OffsetField('sz', 'Size', opts: _sheetSizes), _fold],
    [_paper, _gsm],
    [_lam],
  ], lot: true),
  'Letter Heads': OffsetSpec('Printed for', 'Quantity', 'letter head', [
    [OffsetField('sz', 'Size', opts: _sheetSizes), OffsetField('col', 'Colour', opts: _colours)],
    [_paper, _gsm],
  ], lot: true, bind: true),
  'Envelopes': OffsetSpec('Printed for', 'Quantity', 'envelope', [
    [
      OffsetField('sz', 'Size (inch)', opts: ['9 x 4', '10 x 4.5', '11 x 5', '10 x 8', '12 x 10', '16 x 12']),
      OffsetField('col', 'Colour', opts: _colours)
    ],
    [_paper, _gsm],
  ], lot: true),
  'ID Cards': OffsetSpec('School / office', 'Cards', 'card', [
    [OffsetField('type', 'Type', opts: ['PVC', 'Paper laminated', 'Plastic pouch']), OffsetField('sz', 'Size (inch)')],
    [
      OffsetField('tag', 'Tag', opts: ['With tag', 'With tag and holder', 'With holder', 'Card only']),
      OffsetField('tagn', 'Name on tag (optional)', show: 'Name on tag: %')
    ],
  ]),
  'Stickers': OffsetSpec('Printed for', 'Quantity', 'sticker', [
    [
      OffsetField('sz', 'Paper size (inch)'),
      OffsetField('shape', 'Shape', opts: ['Square', 'Round', 'Oval', 'Die cut'])
    ],
    [OffsetField('mat', 'Material', opts: ['Paper', 'Vinyl', 'Transparent']), _gsm],
  ], lot: true, bind: true),
  'Wedding Car Stickers': OffsetSpec('Names', 'Quantity', 'sticker', [
    [OffsetField('type', 'Type', opts: ['Vinyl', 'Radium', 'Transparent', 'Paper']), OffsetField('sz', 'Size (inch)')],
    [_gsm],
  ]),
  'Posters': OffsetSpec('Printed for', 'Quantity', 'poster', [
    [
      OffsetField('sz', 'Paper size (inch)', opts: ['12 x 18', '18 x 23', '19 x 25', '20 x 30']),
      OffsetField('side', 'Sides', opts: _sides)
    ],
    [_paper, _gsm],
  ], lot: true, bind: true),
  'Badges': OffsetSpec('Printed for', 'Quantity', 'badge', [
    [
      OffsetField('type', 'Type', opts: ['Pin badge', 'Magnet badge', 'Button badge', 'Ribbon badge', 'Metal badge']),
      OffsetField('sz', 'Size (inch)')
    ],
  ], bind: true),
};

/// Boxes of an offset work that is not in the list, and of old bills.
const offsetOther = OffsetSpec('Details (what is it for?)', 'Quantity', 'piece', [
  [OffsetField('sz', 'Size'), _gsm],
  [_paper],
], bind: true);

/// Charges of offset work that have no box of their own.
const offsetCharges = ['Packing', 'Cutting', 'Folding', 'Lamination', 'Plate', 'Urgent work', 'Other'];
const autoCharges = ['Fitting', 'Removing', 'Transport', 'Auto rent', 'Labour work', 'Iron frame', 'Other'];
const micCharges = ['Fitting', 'Removing', 'Transport', 'Labour work', 'Iron frame', 'Other'];

/// The charges that can be added to each of these works.
const workCharges = {
  'mic': micCharges, 'auto': autoCharges, //
  'led': ['Extra fitting'], 'cutout': ['Other'], 'placard': ['Other'], 'selfie': ['Item']
};
String micCharge(String t) => switch (t) { 'Fitting' => 'Fitting charges', 'Iron frame' => 'Welding charges', _ => chargeNames[t] ?? '$t charges' };

class Charge {
  String t, sz, q, r, d;
  String m; // which banner it is for (may be empty)
  Charge({this.t = 'Iron frame', this.sz = '', this.q = '1', this.r = '', this.d = '1', this.m = ''});
  bool get isRent => t == 'Rent';
  bool get isSticks => t == 'Sticks rent'; // wooden poles on rent
  bool get isAuto => t == 'Auto rent';
  bool get perDay => isSticks || isAuto; // how many × days × price
  bool get perBanner => const ['Fitting', 'Installation', 'Flex joint', 'Gumming', 'Punching', 'Rivets'].contains(t);
  bool get isPoleBuy => t == 'Sticks buy'; // wooden poles sold
  bool get hasSize => t == 'Iron frame' || t == 'Wooden frame' || t == 'Fitting' || t == 'Extra fitting' || t == 'Welding' || t == 'Installation' || t == 'Gumming' || t == 'Vinyl pasting' || t == 'Punching' || t == 'Rivets' || t == 'Cutout' || t == 'Flex joint';
  /// The same charge again for another size: it belongs in the box of the one before it.
  bool sameAs(Charge c) => hasSize && t == c.t && m.trim() == c.m.trim();
  double get qty => numOf(q) > 0 ? numOf(q) : 1;
  double get days => numOf(d) > 0 ? numOf(d) : 1;
  double get amount => qty * numOf(r) * (perDay ? days : 1);
  String get label => switch (t) {
        'Other' => 'Other charges',
        'Iron frame' => 'Frame making (welding) charges',
        'Wooden frame' => 'Wooden frame making charges',
        'Fitting' => 'Flex board fitting charges',
        'Installation' => 'Flex board installation charges',
        'Gumming' => 'Flex gumming charges',
        'Punching' => 'Flex punching charges',
        'Rivets' => 'Flex rivets & labour charges',
        'Sticks rent' => 'Wooden poles (Rent)',
        'Sticks buy' => 'Wooden poles (Buy)',
        'Labour work' => 'Labour work charges',
        'Rent' => 'Frame rent charges',
        _ => '$t charges',
      };
  String get qtyText => isRent
      ? '${trimNum(qty)} days'
      : isAuto
          ? '${trimNum(qty)} ${qty == 1 ? 'auto' : 'autos'} × ${trimNum(days)} days'
          : (isSticks ? '${trimNum(qty)} poles × ${trimNum(days)} days' : '${trimNum(qty)} nos');
  // An older app does not know the days of an auto: it gets autos × days as the quantity.
  Map<String, dynamic> toJson() => {'t': t, 'sz': sz, 'q': isAuto ? trimNum(qty * days) : q, if (isAuto) 'a': q, 'r': r, 'd': d, if (m.isNotEmpty) 'm': m};
  factory Charge.fromJson(Map m) => Charge(
      t: (m['t'] ?? 'Other').toString(),
      sz: (m['sz'] ?? '').toString(),
      q: (m['a'] ?? m['q'] ?? '1').toString(),
      r: (m['r'] ?? '').toString(),
      d: (m['d'] ?? '1').toString(),
      m: (m['m'] ?? '').toString());
}

/// Flex charges as the owner calls them, then the rest.
const labourTypes = [
  'Transport', 'Flex joint', 'Punching', 'Installation', 'Fitting', 'Iron frame', 'Welding', 'Extra fitting', 'Sticks rent', 'Rent', 'Auto rent', 'Gumming', 'Vinyl pasting', 'Removing', 'Labour work' //
];
const moreCharges = ['Cutout', 'Rivets', 'Wooden frame', 'Reinstall'];
const chargeTypes = [...labourTypes, ...moreCharges, 'Other'];
const chargeNames = {
  'Iron frame': 'Frame making (welding) charges',
  'Wooden frame': 'Wooden frame making',
  'Auto rent': 'Auto rent charges',
  'Welding': 'Welding charges',
  'Extra fitting': 'Extra fitting charges',
  'Item': 'Item',
  'UV coating': 'UV coating charges',
  'Cutout': 'Cutout charges',
  'Fitting': 'Flex board fitting charges',
  'Installation': 'Flex board installation charges',
  'Gumming': 'Flex gumming charges',
  'Vinyl pasting': 'Vinyl pasting charges',
  'Punching': 'Flex punching charges',
  'Rivets': 'Flex rivets & labour charges',
  'Flex joint': 'Flex joint charges',
  'Sticks rent': 'Wooden poles rent charges',
  'Sticks buy': 'Wooden poles buy',
  'Transport': 'Transport charges',
  'Packing': 'Packing charges',
  'Binding': 'Binding charges',
  'Lamination': 'Lamination charges',
  'Cutting': 'Cutting charges',
  'Folding': 'Folding charges',
  'Plate': 'Plate charges',
  'Urgent work': 'Urgent work charges',
  'Labour work': 'Labour work charges',
  'Rent': 'Frame rent charges',
  'Removing': 'Removing charges',
  'Reinstall': 'Reinstall charges',
  'Design': 'Design charges',
  'Other': 'Other charges',
};

class Pay {
  double a;
  String d;
  String m; // Cash or PhonePe, empty on older ones
  Pay(this.a, this.d, [this.m = '']);
  Map<String, dynamic> toJson() => {'a': a, 'd': d, if (m.isNotEmpty) 'm': m};
  factory Pay.fromJson(Map m) => Pay(numOf(m['a']), (m['d'] ?? '').toString(), (m['m'] ?? '').toString());
}

class Totals {
  final double flex, iron, other, sub, rate, gst, grand, adv, rec, design, ch;
  Totals(this.flex, this.iron, this.other, this.sub, this.rate, this.gst, this.grand, this.adv, this.rec,
      [this.design = 0, this.ch = 0]);
  double get paid => adv + rec;
  double get bal => max(0, grand - paid);
}

/// Bills of one customer that were made separately, as one bill. It is only for the PDF and is never saved,
/// so nothing is counted twice.
class Joined {
  final List<Bill> all;
  Joined(Iterable<Bill> l) : all = l.toList()..sort((a, b) => a.created.compareTo(b.created));

  late final Totals t = () {
    double sum(double Function(Totals) f) => all.fold(0.0, (s, b) => s + f(b.t));
    final rates = {for (final b in all) if (b.t.gst > 0) b.t.rate};
    return Totals(sum((t) => t.flex), sum((t) => t.iron), sum((t) => t.other), sum((t) => t.sub),
        rates.length == 1 ? rates.first : 0, sum((t) => t.gst), sum((t) => t.grand), sum((t) => t.adv), sum((t) => t.rec),
        sum((t) => t.design), sum((t) => t.ch));
  }();

  String get numbers =>
      all.length > 5 ? '${all.first.billNo} - ${all.last.billNo} (${all.length} bills)' : all.map((b) => b.billNo).join(', ');

  /// The top of the bill: the customer, the bill numbers and today's date.
  late final Bill bill = () {
    final n = all.last, d = DateTime.now(), occ = {for (final b in all) b.occasion.trim()};
    String two(int v) => '$v'.padLeft(2, '0');
    return Bill(
      id: 'joined',
      billNo: numbers,
      billDate: '${d.year}-${two(d.month)}-${two(d.day)}',
      cName: n.cName,
      cPhone: n.cPhone,
      cGstin: all.map((b) => b.cGstin.trim()).lastWhere((g) => g.isNotEmpty, orElse: () => ''),
      occasion: occ.length == 1 ? occ.first : '',
      gstOn: t.gst > 0,
      sigOn: all.any((b) => b.sigOn),
      showFt: all.any((b) => b.showFt),
      offOn: true,
      micOn: true,
      autoOn: true,
      works: {'led', 'cutout', 'placard', 'selfie'},
      items: [for (final b in all) ...b.items.where(b.useItem)],
    );
  }();
}

class Bill {
  String id, billNo, billDate, cName, cPhone, dDate, dTime, status, iron, frame, other, design, sgst, cGstin, adv, pMode, notes, promise, occasion;
  /// The design charge: which flex it is for, its size, and how many designs (empty = 1).
  String dName, dSize, dQty;
  bool gstOn, sigOn, estimate, flexOn, offOn, micOn, autoOn;
  final Set<String> works; // led, cutout, placard, selfie: the ones that are switched on
  bool showFt; // print "12 × 8 = 96 ft" and the total feet (off unless the owner turns it on)
  int created;
  List<Item> items;
  List<Charge> charges;
  List<Pay> pays;

  Bill({
    required this.id,
    this.billNo = '',
    this.billDate = '',
    this.cName = '',
    this.cPhone = '',
    this.dDate = '',
    this.dTime = '',
    this.status = 'Pending',
    this.iron = '',
    this.frame = 'Iron frame',
    this.design = '',
    this.dName = '',
    this.dSize = '',
    this.dQty = '',
    this.other = '',
    this.sgst = '2.5',
    this.cGstin = '',
    this.adv = '',
    this.pMode = 'Cash',
    this.notes = '',
    this.promise = '',
    this.occasion = '',
    this.gstOn = false,
    this.sigOn = true,
    this.estimate = false,
    this.flexOn = true,
    this.offOn = false,
    this.micOn = false,
    this.autoOn = false,
    this.showFt = false,
    this.created = 0,
    Set<String>? works,
    List<Item>? items,
    List<Pay>? pays,
    List<Charge>? charges,
  })  : works = works ?? {},
        items = items ?? [Item()],
        charges = charges ?? [],
        pays = pays ?? [];

  bool get done => status == 'Completed';
  /// Feet of all the flexes together: size × quantity.
  double get flexFt => items.where((i) => useItem(i)).fold(0.0, (s, i) => s + i.area);
  bool useItem(Item i) => on(kindOf(i));
  bool on(String kind) => switch (kind) { 'flex' => flexOn, 'offset' => offOn, 'mic' => micOn, 'auto' => autoOn, _ => works.contains(kind) };
  void setOn(String kind, bool v) {
    switch (kind) {
      case 'flex':
        flexOn = v;
      case 'offset':
        offOn = v;
      case 'mic':
        micOn = v;
      case 'auto':
        autoOn = v;
      default:
        v ? works.add(kind) : works.remove(kind);
    }
  }

  bool get _hasNew => items.any((i) => _newWorks.contains(i.k));
  bool get _newOn => items.any((i) => works.contains(i.k));
  bool get _hasMic => items.any((i) => i.mic);
  bool get _hasAuto => items.any((i) => i.auto);

  /// What the bill is called in a list: its only kind of work, or a full bill.
  String get oneKind => used.length == 1 ? used.first : 'full';

  static String kindOf(Item i) => i.isFlex ? 'flex' : i.k;

  /// The works of one kind that count, and what they come to.
  Iterable<Item> of(String kind) => items.where((i) => kindOf(i) == kind && useItem(i));
  double sumOf(String kind) => of(kind).fold(0.0, (s, i) => s + i.total);
  List<String> get used => kinds.keys.where((k) => sumOf(k) > 0).toList();

  /// A bill of only one kind of work, for its own PDF. The payments belong to the full bill.
  Bill only(String kind) {
    final c = copy();
    c.items = c.items.where((i) => kindOf(i) == kind).toList();
    c.charges = [];
    c.pays = [];
    c.adv = c.iron = c.other = c.design = '';
    for (final k in kinds.keys) {
      c.setOn(k, k == kind);
    }
    return c;
  }

  /// Every flex that is printed for this bill, the ones on the auto too: for the stock.
  Iterable<Item> get printed sync* {
    for (final i in items.where(useItem)) {
      if (i.area > 0) yield i;
      if ((i.cutPrint?.area ?? 0) > 0) yield i.cutPrint!;
      if (!i.parts || !i.micFlex) continue;
      for (var n = 1; n <= i.micSides; n++) {
        if (i.sideFlex(n).area > 0) yield i.sideFlex(n);
      }
    }
  }

  double get designs => numOf(dQty) > 0 ? numOf(dQty) : 1;

  /// With only one flex on the bill, the design is for that one unless something else is typed.
  Item? get _only {
    final l = items.where((i) => useItem(i) && (i.d.trim().isNotEmpty || i.sz.trim().isNotEmpty)).toList();
    return l.length == 1 ? l.first : null;
  }

  String get designFor => dName.trim().isNotEmpty ? dName.trim() : (_only?.title ?? '');
  String get designSize => dSize.trim().isNotEmpty ? dSize.trim() : (dName.trim().isEmpty ? (_only?.sz.trim() ?? '') : '');

  /// Bills made before charges were kept with their flex: puts them there. The total stays the same.
  void tidy() {
    final l = items.where(useItem).toList();
    if (l.isEmpty) {
      if (numOf(design) > 0) charges.add(Charge(t: 'Design', q: trimNum(designs), r: design, sz: dSize, m: dName));
    } else {
      Item of(String name) => l.firstWhere((i) => name.trim().isNotEmpty && (i.title == name.trim() || i.m.trim() == name.trim()),
          orElse: () => l.first);
      if (numOf(design) > 0) {
        final it = of(dName);
        if (it.design == 0) {
          it.don = true;
          it.dp = trimNum(numOf(design) * designs);
          it.dz = dSize.trim() == it.sz.trim() ? '' : dSize.trim();
        } else {
          charges.add(Charge(t: 'Design', q: trimNum(designs), r: design, sz: dSize, m: dName));
        }
      }
      for (final c in charges.toList()) {
        if (c.t == 'Design') continue;
        charges.remove(c);
        final it = of(c.m);
        if (c.m.trim() == it.title || c.m.trim() == it.m.trim()) c.m = '';
        it.ch.add(c);
        it.con = true;
      }
    }
    design = dName = dSize = dQty = '';
  }

  Totals get t {
    final flex = items.where(useItem).fold<double>(0, (s, i) => s + i.amount);
    final ir = numOf(iron), ot = numOf(other), ds = numOf(design) * designs + items.where(useItem).fold(0.0, (s, i) => s + i.design);
    final ch = charges.fold<double>(0, (s, c) => s + c.amount) + items.where(useItem).fold(0.0, (s, i) => s + i.charges);
    final sub = flex + ir + ot + ds + ch;
    final rate = gstOn ? numOf(sgst) : 0.0;
    final gst = (sub * rate * 2).round() / 100; // SGST + CGST (same rate each)
    final grand = (sub + gst).roundToDouble();
    final rec = pays.fold<double>(0, (s, p) => s + p.a);
    return Totals(flex, ir, ot, sub, rate, gst, grand, numOf(adv), rec, ds, ch);
  }

  Map<String, dynamic> toJson() => {
        'id': id, 'billNo': billNo, 'billDate': billDate, 'cName': cName, 'cPhone': cPhone, 'dDate': dDate, 'dTime': dTime,
        'status': status, 'iron': iron, 'frame': frame, 'other': other, 'design': design, 'dName': dName, 'dSize': dSize, 'dQty': dQty, 'sgst': sgst, 'cGstin': cGstin, 'adv': adv,
        'pMode': pMode, 'notes': notes, 'promise': promise, 'occasion': occasion, 'gstOn': gstOn, 'sigOn': sigOn, 'estimate': estimate, 'flexOn': flexOn, 'offOn': offOn || (micOn && _hasMic) || (autoOn && _hasAuto) || _newOn,
        // to an app that does not know auto publicity it is an offset work
        if (_hasMic || _hasAuto || _hasNew || (!offOn && items.any((i) => i.offset))) 'offX': offOn || (autoOn && _hasAuto) || _newOn,
        if (_hasAuto || _hasNew) 'offY': offOn || _newOn, if (_hasNew) 'offZ': offOn, if (_hasNew) 'works': works.toList(), if (_hasAuto) 'autoOn': autoOn, if (_hasMic) 'micOn': micOn, 'showFt': showFt, 'created': created,
        'charges': charges.map((e) => e.toJson()).toList(),
        'items': items.map((e) => e.toJson()).toList(), 'pays': pays.map((e) => e.toJson()).toList(),
      };

  factory Bill.fromJson(Map m) => Bill(
        id: (m['id'] ?? '').toString(),
        billNo: (m['billNo'] ?? '').toString(),
        billDate: (m['billDate'] ?? '').toString(),
        cName: neat((m['cName'] ?? '').toString()),
        cPhone: (m['cPhone'] ?? '').toString(),
        dDate: (m['dDate'] ?? '').toString(),
        dTime: (m['dTime'] ?? '').toString(),
        status: (m['status'] ?? 'Pending').toString(),
        iron: (m['iron'] ?? '').toString(),
        frame: (m['frame'] ?? 'Iron frame').toString(),
        design: (m['design'] ?? '').toString(),
        dName: (m['dName'] ?? '').toString(),
        dSize: (m['dSize'] ?? '').toString(),
        dQty: (m['dQty'] ?? '').toString(),
        other: (m['other'] ?? '').toString(),
        sgst: (m['sgst'] ?? '2.5').toString(),
        cGstin: (m['cGstin'] ?? '').toString(),
        adv: (m['adv'] ?? '').toString(),
        pMode: (m['pMode'] ?? 'Cash').toString(),
        notes: (m['notes'] ?? '').toString(),
        promise: (m['promise'] ?? '').toString(),
        occasion: neat((m['occasion'] ?? '').toString()),
        gstOn: m['gstOn'] == true,
        sigOn: m['sigOn'] != false,
        estimate: m['estimate'] == true,
        flexOn: m['flexOn'] != false,
        showFt: m['showFt'] == true,
        offOn: m['offZ'] is bool
            ? m['offZ'] as bool
            : m['offY'] is bool
            ? m['offY'] as bool
            : m['offX'] is bool
                ? m['offX'] as bool
                : ((m['items'] as List?) ?? []).any((e) => (e as Map)['k'] == 'offset' && !workNames.containsValue(e['d'])) ||
                    (m['offOn'] == true && !((m['items'] as List?) ?? []).any((e) => workNames.containsValue((e as Map)['d']))),
        works: m['works'] is List
            ? {for (final k in m['works'] as List) '$k'}
            : {
                for (final k in _newWorks)
                  if (((m['items'] as List?) ?? []).any((e) => (e as Map)['d'] == workNames[k])) k
              },
        autoOn: m['autoOn'] is bool ? m['autoOn'] as bool : ((m['items'] as List?) ?? []).any((e) => (e as Map)['d'] == autoName),
        micOn: m['micOn'] is bool ? m['micOn'] as bool : ((m['items'] as List?) ?? []).any((e) => (e as Map)['d'] == micName),
        charges: ((m['charges'] as List?) ?? []).map((e) => Charge.fromJson(e as Map)).toList(),
        created: (m['created'] is int) ? m['created'] as int : 0,
        items: ((m['items'] as List?) ?? []).map((e) => Item.fromJson(e as Map)).toList(),
        pays: ((m['pays'] as List?) ?? []).map((e) => Pay.fromJson(e as Map)).toList(),
      );

  Bill copy() => Bill.fromJson(jsonDecode(jsonEncode(toJson())) as Map);

  String get phoneDigits => cPhone.replaceAll(RegExp(r'\D'), '');
  String get custKey {
    final p = phoneDigits;
    return p.length >= 6 ? 'p:$p' : 'n:${cName.trim().toLowerCase()}';
  }
}

class Shop {
  String owner, addr, phone, gstin, mail;
  /// Bank details printed on the bill, one per line. Typed in Profile: never written in this code, which is public.
  String pay = '';
  Uint8List? sig;
  Uint8List? photo;
  Shop({
    this.owner = 'P. Nagaraju',
    this.addr = 'Five Lamps Centre, Ongole Bustand, Trunk Road, KAVALI - 524 201',
    this.phone = '9849883021',
    this.gstin = '37BPGPP9692P1ZM',
    this.mail = 'mrflex1982@gmail.com',
    this.sig,
  });
}

/// A bill that was started but not saved. It stays on this phone and is in no total.
class Draft {
  final Bill bill;
  final bool isNew;
  final int at;
  Draft(this.bill, this.isNew, this.at);
}

class Store extends ChangeNotifier {
  static final Store i = Store._();
  Store._();

  final List<Bill> bills = [];
  final Shop shop = Shop();
  late SharedPreferences _p;
  bool loaded = false;
  final List<Draft> drafts = [];

  Future<void> _saveDrafts() => _p.setString(
      'drafts', jsonEncode([for (final d in drafts) {'b': d.bill.toJson(), 'new': d.isNew, 'at': d.at}]));

  /// Called again and again while a bill is being typed; nothing on the screens changes.
  Future<void> keepDraft(Bill b, bool isNew) async {
    drafts.removeWhere((d) => d.bill.id == b.id);
    drafts.insert(0, Draft(b.copy(), isNew, DateTime.now().millisecondsSinceEpoch));
    await _saveDrafts();
  }

  Future<void> dropDraft(String id) async {
    final n = drafts.length;
    drafts.removeWhere((d) => d.bill.id == id);
    if (drafts.length == n) return;
    await _saveDrafts();
    notifyListeners();
  }

  bool damaged = false; // some saved bills could not be read; then nothing counts as deleted

  /// Bills that came from the owner's other phone.
  Future<void> applyCloud(List<Bill> put, Set<String> del) async {
    if (put.isEmpty && del.isEmpty) return;
    bills.removeWhere((b) => del.contains(b.id));
    for (final b in put) {
      final i = bills.indexWhere((x) => x.id == b.id);
      if (i >= 0) {
        bills[i] = b;
      } else {
        bills.add(b);
      }
    }
    await _saveBills();
    notifyListeners();
  }

  Future<void> load() async {
    _p = await SharedPreferences.getInstance();
    final raw = _p.getString('bills');
    if (raw != null) {
      try {
        final l = jsonDecode(raw) as List;
        bills.clear();
        for (final e in l) {
          try {
            bills.add(Bill.fromJson(e as Map));
          } catch (_) {
            damaged = true; // the other bills still open
          }
        }
      } catch (_) {
        damaged = true;
      }
      // keep the text as it was, before anything is written over it
      if (damaged) await _p.setString('bills_damaged', raw);
    }
    drafts.clear();
    try {
      for (final e in jsonDecode(_p.getString('drafts') ?? '[]') as List) {
        drafts.add(Draft(Bill.fromJson((e as Map)['b'] as Map), e['new'] != false, e['at'] is int ? e['at'] as int : 0));
      }
    } catch (_) {}
    final s = _p.getString('shop');
    if (s != null) {
      try {
        final m = jsonDecode(s) as Map;
        shop.owner = (m['owner'] ?? shop.owner).toString();
        shop.addr = (m['addr'] ?? shop.addr).toString();
        shop.phone = (m['phone'] ?? shop.phone).toString();
        shop.gstin = (m['gstin'] ?? shop.gstin).toString();
        shop.mail = (m['mail'] ?? shop.mail).toString();
        shop.pay = (m['pay'] ?? shop.pay).toString();
        final sg = m['sig'];
        if (sg is String && sg.isNotEmpty) shop.sig = base64Decode(sg);
        final pf = m['photo'];
        if (pf is String && pf.isNotEmpty) shop.photo = base64Decode(pf);
      } catch (_) {}
    }
    loaded = true;
    notifyListeners();
  }

  Future<void> _saveBills() async => _p.setString('bills', jsonEncode(bills.map((e) => e.toJson()).toList()));

  Future<void> saveShop() async {
    await _p.setString(
        'shop',
        jsonEncode({
          'owner': shop.owner,
          'addr': shop.addr,
          'phone': shop.phone,
          'gstin': shop.gstin,
          'mail': shop.mail,
          'pay': shop.pay,
          'sig': shop.sig == null ? '' : base64Encode(shop.sig!),
          'photo': shop.photo == null ? '' : base64Encode(shop.photo!),
        }));
    notifyListeners();
  }

  Future<void> put(Bill b) async {
    final i = bills.indexWhere((x) => x.id == b.id);
    if (i >= 0) {
      bills[i] = b;
    } else {
      bills.add(b);
    }
    await _saveBills();
    notifyListeners();
  }

  Future<void> remove(String id) async {
    bills.removeWhere((x) => x.id == id);
    await _saveBills();
    notifyListeners();
  }

  Bill? byId(String id) {
    for (final b in bills) {
      if (b.id == id) return b;
    }
    return null;
  }

  String nextNo() {
    var m = 100;
    for (final b in bills) {
      final n = int.tryParse(b.billNo) ?? 0;
      if (n > m) m = n;
    }
    return '${m + 1}';
  }

  Bill newBill() {
    final t = todayStr();
    return Bill(
      id: DateTime.now().microsecondsSinceEpoch.toRadixString(36) + Random().nextInt(9999).toString(),
      created: DateTime.now().millisecondsSinceEpoch,
      billNo: nextNo(),
      billDate: t,
      dDate: addDays(t, 2),
    );
  }

  List<Bill> sorted(Iterable<Bill> l) {
    final r = l.toList();
    r.sort((a, b) {
      final c = b.billDate.compareTo(a.billDate);
      if (c != 0) return c;
      // on one day the bill numbers stand in their order
      final n = (int.tryParse(b.billNo) ?? 0).compareTo(int.tryParse(a.billNo) ?? 0);
      return n != 0 ? n : b.created.compareTo(a.created);
    });
    return r;
  }

  /// Money received in a period (prefix like 2026-12 or 2026-12-20).
  double receivedIn(String prefix) {
    var s = 0.0;
    for (final b in bills) {
      final t = b.t;
      if (b.billDate.startsWith(prefix)) s += min(t.adv, t.grand);
      for (final p in b.pays) {
        if (p.d.startsWith(prefix)) s += p.a;
      }
    }
    return s;
  }

  String exportJson() => const JsonEncoder.withIndent(' ').convert({
        'app': 'maniraj',
        'v': 1,
        'saved': DateTime.now().toIso8601String(),
        'bills': bills.map((e) => e.toJson()).toList(),
      });

  /// Returns how many bills were added or updated.
  Future<int> importJson(String raw) async {
    final m = jsonDecode(raw);
    final list = (m is Map ? m['bills'] : m) as List;
    var n = 0;
    for (final e in list) {
      final b = Bill.fromJson(e as Map);
      if (b.id.isEmpty) continue;
      final i = bills.indexWhere((x) => x.id == b.id);
      if (i >= 0) {
        bills[i] = b;
      } else {
        bills.add(b);
      }
      n++;
    }
    await _saveBills();
    await _p.setString('lastBackupRestore', DateTime.now().toIso8601String());
    notifyListeners();
    return n;
  }

  Future<void> clearAll() async {
    await _p.setString('bills_before_clear', jsonEncode(bills.map((e) => e.toJson()).toList()));
    bills.clear();
    await _saveBills();
    notifyListeners();
  }

  bool get hasCleared => (_p.getString('bills_before_clear') ?? '').length > 2;
  Future<int> undoClear() async {
    final raw = _p.getString('bills_before_clear') ?? '[]';
    final n = await importJson(raw);
    await _p.remove('bills_before_clear');
    return n;
  }

  List<Bill> custBills(Bill b) => sorted(bills.where((x) => x.custKey == b.custKey));
}

import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// ---------------- models ----------------

String newId() => '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}${(DateTime.now().millisecond * 7919 % 1000).toRadixString(36)}';

DateTime _d(dynamic v) => v is String ? (DateTime.tryParse(v) ?? DateTime.now()) : DateTime.now();
double _n(dynamic v) => v is num ? v.toDouble() : (double.tryParse('$v') ?? 0);

/// customer or supplier
class Party {
  String id, name, phone, kind; // kind: 'c' customer, 's' supplier
  DateTime created;
  DateTime? due; // reminder date to collect / pay
  Party({required this.id, required this.name, this.phone = '', this.kind = 'c', DateTime? created, this.due}) : created = created ?? DateTime.now();
  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'phone': phone, 'kind': kind, 'created': created.toIso8601String(), 'due': due?.toIso8601String()};
  factory Party.fromJson(Map m) => Party(
      id: m['id'], name: m['name'] ?? '', phone: m['phone'] ?? '', kind: m['kind'] ?? 'c', created: _d(m['created']), due: m['due'] == null ? null : _d(m['due']));
}

/// one ledger line. gave = you gave (they owe you more), got = you got
class Entry {
  String id, partyId, type, note; // type: 'gave' | 'got'
  double amount;
  DateTime date;
  Entry({required this.id, required this.partyId, required this.type, required this.amount, this.note = '', DateTime? date}) : date = date ?? DateTime.now();
  Map<String, dynamic> toJson() => {'id': id, 'p': partyId, 't': type, 'a': amount, 'n': note, 'd': date.toIso8601String()};
  factory Entry.fromJson(Map m) => Entry(id: m['id'], partyId: m['p'], type: m['t'], amount: _n(m['a']), note: m['n'] ?? '', date: _d(m['d']));
}

/// cashbook line
class Cash {
  String id, type, note, cat; // type: 'in' | 'out'
  double amount;
  DateTime date;
  Cash({required this.id, required this.type, required this.amount, this.note = '', this.cat = '', DateTime? date}) : date = date ?? DateTime.now();
  Map<String, dynamic> toJson() => {'id': id, 't': type, 'a': amount, 'n': note, 'c': cat, 'd': date.toIso8601String()};
  factory Cash.fromJson(Map m) => Cash(id: m['id'], type: m['t'], amount: _n(m['a']), note: m['n'] ?? '', cat: m['c'] ?? '', date: _d(m['d']));
}

/// an employee
class Staff {
  String id, name, phone, role;
  double salary; // per month
  int payDay; // day of month salary is due (1-28)
  DateTime joined;
  Staff({required this.id, required this.name, this.phone = '', this.role = '', this.salary = 0, this.payDay = 1, DateTime? joined}) : joined = joined ?? DateTime.now();
  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'phone': phone, 'role': role, 'salary': salary, 'payDay': payDay, 'joined': joined.toIso8601String()};
  factory Staff.fromJson(Map m) => Staff(
      id: m['id'],
      name: m['name'] ?? '',
      phone: m['phone'] ?? '',
      role: m['role'] ?? '',
      salary: _n(m['salary']),
      payDay: (m['payDay'] as num?)?.toInt() ?? 1,
      joined: _d(m['joined']));
}

/// salary book line: kind 'bonus' (+), 'cut' (−), 'advance' (−), 'paid' (−)
class StaffEntry {
  String id, staffId, kind, note, month; // month 'YYYY-MM'
  double amount;
  DateTime date;
  StaffEntry({required this.id, required this.staffId, required this.kind, required this.amount, required this.month, this.note = '', DateTime? date})
      : date = date ?? DateTime.now();
  Map<String, dynamic> toJson() => {'id': id, 's': staffId, 'k': kind, 'a': amount, 'm': month, 'n': note, 'd': date.toIso8601String()};
  factory StaffEntry.fromJson(Map m) =>
      StaffEntry(id: m['id'], staffId: m['s'], kind: m['k'], amount: _n(m['a']), month: m['m'] ?? monthKey(DateTime.now()), note: m['n'] ?? '', date: _d(m['d']));
}

/// family income line (who earned how much, which month)
class Income {
  String id, who, note, month;
  double amount;
  DateTime date;
  Income({required this.id, required this.who, required this.amount, required this.month, this.note = '', DateTime? date}) : date = date ?? DateTime.now();
  Map<String, dynamic> toJson() => {'id': id, 'w': who, 'a': amount, 'm': month, 'n': note, 'd': date.toIso8601String()};
  factory Income.fromJson(Map m) =>
      Income(id: m['id'], who: m['w'] ?? '', amount: _n(m['a']), month: m['m'] ?? monthKey(DateTime.now()), note: m['n'] ?? '', date: _d(m['d']));
}

/// a monthly payment the family must make (rent, EMI, school fee, chit…)
class Bill {
  String id, name, cat;
  double amount;
  int dueDay; // 1-28
  int? months; // how many months in total (EMI); null = every month
  DateTime start;
  Set<String> paid; // month keys paid
  Bill({required this.id, required this.name, required this.amount, this.cat = '', this.dueDay = 5, this.months, DateTime? start, Set<String>? paid})
      : start = start ?? DateTime.now(),
        paid = paid ?? {};
  Map<String, dynamic> toJson() =>
      {'id': id, 'name': name, 'cat': cat, 'a': amount, 'due': dueDay, 'months': months, 'start': start.toIso8601String(), 'paid': paid.toList()};
  factory Bill.fromJson(Map m) => Bill(
      id: m['id'],
      name: m['name'] ?? '',
      cat: m['cat'] ?? '',
      amount: _n(m['a']),
      dueDay: (m['due'] as num?)?.toInt() ?? 5,
      months: (m['months'] as num?)?.toInt(),
      start: _d(m['start']),
      paid: Set<String>.from(m['paid'] ?? const []));

  /// is this bill due in the given month?
  bool activeIn(String mk) {
    final s = monthKey(start);
    if (mk.compareTo(s) < 0) return false;
    if (months == null) return true;
    return monthsBetween(s, mk) < months!;
  }

  int paidCount() => paid.length;
}

String monthKey(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}';
DateTime monthStart(String mk) => DateTime(int.parse(mk.substring(0, 4)), int.parse(mk.substring(5, 7)));
String addMonths(String mk, int n) {
  final d = monthStart(mk);
  return monthKey(DateTime(d.year, d.month + n));
}

int monthsBetween(String a, String b) {
  final x = monthStart(a), y = monthStart(b);
  return (y.year - x.year) * 12 + y.month - x.month;
}

/// ---------------- store ----------------

class Store extends ChangeNotifier {
  Store._();
  static final I = Store._();

  List<Party> parties = [];
  List<Entry> entries = [];
  List<Cash> cash = [];
  List<Staff> staff = [];
  List<StaffEntry> staffEntries = [];
  List<Income> incomes = [];
  List<Bill> bills = [];
  List<String> members = []; // family members who earn
  String business = '';
  String owner = '';
  bool telugu = true;
  bool loaded = false;

  File? _file;

  Future<void> load() async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      _file = File('${dir.path}/mana_khata.json');
      if (await _file!.exists()) fromJson(jsonDecode(await _file!.readAsString()) as Map);
    } catch (_) {}
    loaded = true;
    notifyListeners();
  }

  void fromJson(Map m) {
    List l(String k) => (m[k] as List?) ?? const [];
    parties = l('parties').map((e) => Party.fromJson(e as Map)).toList();
    entries = l('entries').map((e) => Entry.fromJson(e as Map)).toList();
    cash = l('cash').map((e) => Cash.fromJson(e as Map)).toList();
    staff = l('staff').map((e) => Staff.fromJson(e as Map)).toList();
    staffEntries = l('staffEntries').map((e) => StaffEntry.fromJson(e as Map)).toList();
    incomes = l('incomes').map((e) => Income.fromJson(e as Map)).toList();
    bills = l('bills').map((e) => Bill.fromJson(e as Map)).toList();
    members = l('members').map((e) => '$e').toList();
    business = m['business'] ?? '';
    owner = m['owner'] ?? '';
    telugu = m['telugu'] ?? true;
  }

  Map<String, dynamic> toJson() => {
        'v': 1,
        'parties': parties.map((e) => e.toJson()).toList(),
        'entries': entries.map((e) => e.toJson()).toList(),
        'cash': cash.map((e) => e.toJson()).toList(),
        'staff': staff.map((e) => e.toJson()).toList(),
        'staffEntries': staffEntries.map((e) => e.toJson()).toList(),
        'incomes': incomes.map((e) => e.toJson()).toList(),
        'bills': bills.map((e) => e.toJson()).toList(),
        'members': members,
        'business': business,
        'owner': owner,
        'telugu': telugu,
      };

  Future<void> save() async {
    notifyListeners();
    try {
      final f = _file;
      if (f == null) return;
      final tmp = File('${f.path}.tmp');
      await tmp.writeAsString(jsonEncode(toJson()), flush: true);
      await tmp.rename(f.path);
    } catch (_) {}
  }

  /// backup text (shared as a file) and restore
  String backup() => const JsonEncoder.withIndent(' ').convert(toJson());
  bool restore(String text) {
    try {
      final m = jsonDecode(text);
      if (m is! Map || m['parties'] == null) return false;
      fromJson(m);
      save();
      return true;
    } catch (_) {
      return false;
    }
  }

  void setTelugu(bool v) {
    telugu = v;
    save();
  }

  // ---------- khata ----------
  Party? party(String id) {
    for (final p in parties) {
      if (p.id == id) return p;
    }
    return null;
  }

  List<Entry> entriesOf(String pid) => entries.where((e) => e.partyId == pid).toList()..sort((a, b) => b.date.compareTo(a.date));

  /// + : you will get (they owe you), − : you will give
  double balance(String pid) {
    var b = 0.0;
    for (final e in entries) {
      if (e.partyId != pid) continue;
      b += e.type == 'gave' ? e.amount : -e.amount;
    }
    return b;
  }

  DateTime? lastActivity(String pid) {
    DateTime? d;
    for (final e in entries) {
      if (e.partyId == pid && (d == null || e.date.isAfter(d))) d = e.date;
    }
    return d;
  }

  /// totals for one kind: (you will get, you will give)
  (double, double) totals(String kind) {
    var get = 0.0, give = 0.0;
    for (final p in parties.where((p) => p.kind == kind)) {
      final b = balance(p.id);
      if (b > 0) get += b;
      if (b < 0) give -= b;
    }
    return (get, give);
  }

  Party addParty(String name, String phone, String kind) {
    final p = Party(id: newId(), name: name.trim(), phone: phone.trim(), kind: kind);
    parties.add(p);
    save();
    return p;
  }

  void deleteParty(String id) {
    parties.removeWhere((p) => p.id == id);
    entries.removeWhere((e) => e.partyId == id);
    save();
  }

  void addEntry(Entry e) {
    entries.add(e);
    save();
  }

  void deleteEntry(String id) {
    entries.removeWhere((e) => e.id == id);
    save();
  }

  // ---------- cashbook ----------
  double cashBalance() => cash.fold(0.0, (s, c) => s + (c.type == 'in' ? c.amount : -c.amount));
  (double, double) cashOn(DateTime day) {
    var i = 0.0, o = 0.0;
    for (final c in cash) {
      if (c.date.year == day.year && c.date.month == day.month && c.date.day == day.day) {
        if (c.type == 'in') {
          i += c.amount;
        } else {
          o += c.amount;
        }
      }
    }
    return (i, o);
  }

  void addCash(Cash c) {
    cash.add(c);
    save();
  }

  void deleteCash(String id) {
    cash.removeWhere((c) => c.id == id);
    save();
  }

  // ---------- staff ----------
  Staff? staffBy(String id) {
    for (final s in staff) {
      if (s.id == id) return s;
    }
    return null;
  }

  List<StaffEntry> staffEntriesOf(String sid, String month) =>
      staffEntries.where((e) => e.staffId == sid && e.month == month).toList()..sort((a, b) => b.date.compareTo(a.date));

  double staffSum(String sid, String month, String kind) =>
      staffEntries.where((e) => e.staffId == sid && e.month == month && e.kind == kind).fold(0.0, (s, e) => s + e.amount);

  /// what is still to be paid this month
  double staffDue(Staff s, String month) =>
      s.salary + staffSum(s.id, month, 'bonus') - staffSum(s.id, month, 'cut') - staffSum(s.id, month, 'advance') - staffSum(s.id, month, 'paid');

  void addStaff(Staff s) {
    staff.add(s);
    save();
  }

  void deleteStaff(String id) {
    staff.removeWhere((s) => s.id == id);
    staffEntries.removeWhere((e) => e.staffId == id);
    save();
  }

  void addStaffEntry(StaffEntry e) {
    staffEntries.add(e);
    save();
  }

  void deleteStaffEntry(String id) {
    staffEntries.removeWhere((e) => e.id == id);
    save();
  }

  // ---------- family ----------
  double incomeIn(String month, [String? who]) =>
      incomes.where((i) => i.month == month && (who == null || i.who == who)).fold(0.0, (s, i) => s + i.amount);
  List<Bill> billsIn(String month) => bills.where((b) => b.activeIn(month)).toList()..sort((a, b) => a.dueDay.compareTo(b.dueDay));
  double billsTotal(String month) => billsIn(month).fold(0.0, (s, b) => s + b.amount);
  double billsPaid(String month) => billsIn(month).where((b) => b.paid.contains(month)).fold(0.0, (s, b) => s + b.amount);

  void addIncome(Income i) {
    if (i.who.isNotEmpty && !members.contains(i.who)) members.add(i.who);
    incomes.add(i);
    save();
  }

  void deleteIncome(String id) {
    incomes.removeWhere((i) => i.id == id);
    save();
  }

  void addBill(Bill b) {
    bills.add(b);
    save();
  }

  void deleteBill(String id) {
    bills.removeWhere((b) => b.id == id);
    save();
  }

  void togglePaid(Bill b, String month) {
    b.paid.contains(month) ? b.paid.remove(month) : b.paid.add(month);
    save();
  }

  // ---------- reminders ----------
  /// everything that needs attention, soonest first
  List<Reminder> reminders() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final mk = monthKey(now);
    final r = <Reminder>[];
    for (final p in parties) {
      final b = balance(p.id);
      if (b == 0) continue;
      if (p.due != null) {
        r.add(Reminder('party', p.id, p.name, b.abs(), DateTime(p.due!.year, p.due!.month, p.due!.day), b > 0 ? 'collect' : 'pay'));
      }
    }
    for (final s in staff) {
      final due = staffDue(s, mk);
      if (s.salary > 0 && due > 0) r.add(Reminder('staff', s.id, s.name, due, DateTime(now.year, now.month, s.payDay.clamp(1, 28)), 'salary'));
    }
    for (final b in billsIn(mk)) {
      if (!b.paid.contains(mk)) r.add(Reminder('bill', b.id, b.name, b.amount, DateTime(now.year, now.month, b.dueDay.clamp(1, 28)), 'bill'));
    }
    r.sort((a, b) => a.date.compareTo(b.date));
    for (final x in r) {
      x.days = x.date.difference(today).inDays;
    }
    return r;
  }
}

class Reminder {
  final String kind, id, title, what; // what: collect | pay | salary | bill
  final double amount;
  final DateTime date;
  int days = 0; // < 0 overdue, 0 today
  Reminder(this.kind, this.id, this.title, this.amount, this.date, this.what);
}

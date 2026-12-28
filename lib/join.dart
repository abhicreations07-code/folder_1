import 'package:flutter/material.dart';

import 'data.dart';
import 'editor.dart';
import 'newbill.dart';
import 'staff.dart';
import 'ui.dart';

/// Full bill: the bills of one customer that were made separately, put together as one bill.
class JoinPage extends StatefulWidget {
  const JoinPage({super.key});

  /// Every customer with a bill, the newest first, each with the bills (newest first).
  static List<List<Bill>> customers() {
    final m = <String, List<Bill>>{};
    final l = Store.i.bills
        .where((b) => !b.estimate && b.t.grand > 0 && (b.cName.trim().isNotEmpty || b.phoneDigits.length >= 6))
        .toList()
      ..sort((a, b) => b.created.compareTo(a.created));
    for (final b in l) {
      (m[b.custKey] ??= []).add(b);
    }
    return m.values.toList();
  }

  @override
  State<JoinPage> createState() => _JoinPageState();
}

class _JoinPageState extends State<JoinPage> {
  late List<Bill> bills;
  final ticked = <String>{};

  @override
  void initState() {
    super.initState();
    _use(JoinPage.customers().first);
  }

  /// The bills that are not paid yet are ticked already.
  void _use(List<Bill> l) {
    bills = l;
    ticked
      ..clear()
      ..addAll([for (final b in l) if (b.t.bal > 0) b.id]);
  }

  static String _name(Bill b) => b.cName.trim().isEmpty ? b.cPhone : b.cName.trim();

  Future<void> _change() async {
    final all = JoinPage.customers();
    var q = '';
    final v = await showModalBottomSheet<List<Bill>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
      builder: (c) => StatefulBuilder(builder: (c, set) {
        final l = all
            .where((x) => x.any((b) => b.cName.toLowerCase().contains(q) || (q.isNotEmpty && b.cPhone.contains(q))))
            .toList();
        return Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(c).viewInsets.bottom),
          child: SizedBox(
            height: MediaQuery.of(c).size.height * .7,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Padding(
                  padding: EdgeInsets.fromLTRB(18, 0, 18, 12),
                  child: Text('Choose customer', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: C.ink))),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 8),
                child: TextField(
                  onChanged: (x) => set(() => q = x.trim().toLowerCase()),
                  decoration: const InputDecoration(hintText: 'Name or mobile', prefixIcon: Icon(Icons.search_rounded)),
                ),
              ),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.only(bottom: 16),
                  itemCount: l.length,
                  itemBuilder: (_, i) => ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 18),
                    leading: Avatar(_name(l[i].first)),
                    title: Text(_name(l[i].first),
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: C.nv)),
                    subtitle: Text('${l[i].length} ${l[i].length == 1 ? 'bill' : 'bills'}',
                        style: const TextStyle(fontSize: 13, color: Color(0xFF475569))),
                    trailing: Text(inrC(l[i].fold(0.0, (s, b) => s + b.t.grand)),
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: C.nv)),
                    onTap: () => Navigator.pop(c, l[i]),
                  ),
                ),
              ),
            ]),
          ),
        );
      }),
    );
    if (v != null && mounted) setState(() => _use(v));
  }

  void _new() => Navigator.pushReplacement(
      context, MaterialPageRoute(builder: (_) => EditorPage(bill: Store.i.newBill(), isNew: true, kind: 'full')));

  Widget _bill(Bill b) {
    final on = ticked.contains(b.id);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: on ? const Color(0xFFF3F7FF) : Colors.white,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(17),
            side: BorderSide(color: on ? C.v : const Color(0xFFDDE4F0), width: 1.3)),
        child: InkWell(
          borderRadius: BorderRadius.circular(17),
          onTap: () => setState(() => on ? ticked.remove(b.id) : ticked.add(b.id)),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(11, 10, 14, 10),
            child: Row(children: [
              Icon(on ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded,
                  size: 28, color: on ? const Color(0xFF15803D) : const Color(0xFF94A3B8)),
              const SizedBox(width: 9),
              KindIcon(b.oneKind, size: 48),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(billTitle(b), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: C.nv)),
                  Text('Bill ${b.billNo} · ${nice(b.billDate)}${b.t.bal <= 0 ? ' · Paid' : ''}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13, color: Color(0xFF475569))),
                ]),
              ),
              const SizedBox(width: 8),
              Text(inrC(b.t.grand), style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700, color: C.nv)),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _sum(String l, String v, Color c, {bool big = false}) => Padding(
        padding: const EdgeInsets.only(bottom: 5),
        child: Row(children: [
          Expanded(
              child: Text(l,
                  style: TextStyle(fontSize: big ? 17 : 14.5, fontWeight: big ? FontWeight.w700 : FontWeight.w500, color: big ? C.nv : C.ink))),
          Text(v, style: TextStyle(fontSize: big ? 23 : 15, fontWeight: big ? FontWeight.w800 : FontWeight.w700, color: c)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final j = Joined(bills.where((b) => ticked.contains(b.id))), n = j.all.length, c = bills.first;
    return Scaffold(
      backgroundColor: const Color(0xFFF6F8FD),
      appBar: blueBar('Full Bill'),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 20), children: [
        Material(
          color: Colors.white,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(17), side: const BorderSide(color: Color(0xFFDDE4F0), width: 1.3)),
          child: InkWell(
            borderRadius: BorderRadius.circular(17),
            onTap: _change,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(13, 12, 16, 12),
              child: Row(children: [
                Avatar(_name(c)),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(_name(c),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: C.ink)),
                    if (c.cPhone.isNotEmpty && c.cName.trim().isNotEmpty)
                      Text(c.cPhone, style: const TextStyle(fontSize: 13.5, color: Color(0xFF475569))),
                  ]),
                ),
                const Text('Change', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: C.v)),
              ]),
            ),
          ),
        ),
        const Padding(
            padding: EdgeInsets.fromLTRB(3, 18, 0, 10),
            child: Text('Tick the bills to add',
                style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: Color(0xFF475569)))),
        for (final b in bills) _bill(b),
        TextButton(
            onPressed: _new,
            child: const Text('+ New full bill', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: C.v))),
      ]),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: C.line))),
        padding: EdgeInsets.fromLTRB(18, 13, 18, 12 + MediaQuery.of(context).padding.bottom),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          _sum(n == 1 ? '1 bill total' : '$n bills total', inrC(j.t.grand), C.nv),
          if (j.t.paid > 0) _sum(j.t.rec > 0 ? 'Paid' : 'Advance paid', '− ${inrC(j.t.paid)}', const Color(0xFF15803D)),
          _sum('Balance', inrC(j.t.bal), C.nv, big: true),
          const SizedBox(height: 6),
          PrimaryBtn('Make the bill',
              color: const Color(0xFF15803D),
              onTap: n == 0
                  ? null
                  : () => Navigator.push(context, MaterialPageRoute(builder: (_) => JoinedPage(j)))),
        ]),
      ),
    );
  }
}

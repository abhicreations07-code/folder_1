import 'package:flutter/material.dart';

import 'data.dart';
import 'ui.dart';

/// All the boxes of one mic announcement: voice, pendrive, auto, frame setup with its flexes, battery, driver and fuel.
class MicForm extends StatelessWidget {
  final Item it;
  final FocusNode? first;
  final VoidCallback changed;
  final TextEditingController adv; // the advance of the whole bill
  final ValueChanged<String> onAdv;
  final double bal;
  final bool alone; // nothing else is on this bill
  final List<Widget> extra; // the added charges
  const MicForm(
      {super.key,
      required this.it,
      this.first,
      required this.changed,
      required this.adv,
      required this.onAdv,
      required this.bal,
      required this.alone,
      required this.extra});

  InputDecoration _dec(String l, [String h = '']) => InputDecoration(
      labelText: l,
      hintText: h,
      floatingLabelBehavior: FloatingLabelBehavior.always,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14));

  void _put(String k, String v) {
    v.trim().isEmpty ? it.o.remove(k) : it.o[k] = v;
    changed();
  }

  Widget _f(String k, String l, {String hint = '', bool text = false}) => TextFormField(
        key: ValueKey('mic-$k'),
        initialValue: it.o[k] ?? '',
        onChanged: (v) => _put(k, v),
        autocorrect: false,
        enableSuggestions: false,
        keyboardType: text ? TextInputType.visiblePassword : const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: text ? null : [AmountFmt()],
        decoration: _dec(l, hint),
      );

  Widget _row(List<Widget> l) => Padding(
        padding: const EdgeInsets.only(top: 16),
        child: Row(children: [
          for (final (i, w) in l.indexed) ...[if (i > 0) const SizedBox(width: 9), Expanded(child: w)],
        ]),
      );

  Widget _pick(List<(String, String)> l, String cur, ValueChanged<String> on) => Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Row(children: [
          for (final (i, (v, t)) in l.indexed) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => on(v),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  height: 45,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(
                    color: v == cur ? C.nv : Colors.white,
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(color: v == cur ? C.nv : const Color(0xFFCBD5E1), width: 1.1),
                  ),
                  child: FittedBox(
                    child: Text(t,
                        style: TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w600, color: v == cur ? Colors.white : const Color(0xFF334155))),
                  ),
                ),
              ),
            ),
          ],
        ]),
      );

  Widget _part(String t, double v, List<Widget> l) => Container(
        margin: const EdgeInsets.only(top: 13),
        padding: const EdgeInsets.fromLTRB(10, 13, 10, 13),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFD5DEEC)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _head(t, v, 16),
          ...l,
        ]),
      );

  Widget _head(String t, double v, double size) => Row(children: [
        Expanded(child: Text(t, style: TextStyle(fontSize: size, fontWeight: FontWeight.w700, color: C.nv))),
        Text(inr0(v), style: TextStyle(fontSize: size, fontWeight: FontWeight.w800, color: C.nv)),
      ]);

  Widget _small(String t) =>
      Padding(padding: const EdgeInsets.only(top: 13), child: Text(t, style: const TextStyle(fontSize: 13.5, color: Color(0xFF475569))));

  Future<void> _typeSides(BuildContext context) async {
    final c = TextEditingController(text: '${it.micSides}');
    final v = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('How many sides?'),
        content: TextField(
            controller: c, autofocus: true, keyboardType: TextInputType.number, onSubmitted: (t) => Navigator.pop(d, t)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(d, c.text), child: const Text('OK')),
        ],
      ),
    );
    final n = numOf(v).round();
    if (n > 0) _put('sides', '${n > 12 ? 12 : n}');
  }

  @override
  Widget build(BuildContext context) {
    final l = it.micLines;
    double of(bool Function(String n) f) => l.where((x) => f(x.name)).fold(0.0, (a, x) => a + x.amount);
    final sides = it.micSides, three = const [2, 3, 4].contains(sides);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TextFormField(
        key: const ValueKey('mic-for'),
        initialValue: it.m,
        focusNode: first,
        onChanged: (v) {
          it.m = v;
          changed();
        },
        textCapitalization: TextCapitalization.sentences,
        autocorrect: false,
        enableSuggestions: false,
        decoration: _dec(it.auto ? 'Publicity for' : 'Announcement for', 'Sri Sai Medicals - Opening'),
      ),
      if (it.auto) _row([_f('aq', 'Autos', hint: '1'), _f('ad', 'Days', hint: '1')]) else ...[
      _part('Voice recording', of((n) => n == 'Voice recording'), [
        _pick(const [('Male', 'Male'), ('Female', 'Female'), ('Both', 'Both')], it.o['voice'] ?? '', (v) => _put('voice', v)),
        _row([_f('mins', 'Time (minutes)', hint: '2'), _f('vr', 'Price (₹)', hint: '0')]),
      ]),
      _part('Pendrive', of((n) => n == 'Pendrive'), [
        _row([_f('pf', 'Format', hint: 'MP3', text: true), _f('pq', 'Qty', hint: '1'), _f('pr', 'Price (₹)', hint: '0')]),
      ]),
      _part('Auto rent per day', of((n) => n == 'Auto rent'), [
        _row([_f('aq', 'Autos', hint: '1'), _f('ad', 'Days', hint: '1'), _f('ar', '₹ / day', hint: '0')]),
      ]),
      ],
      _part('Auto frame setup', of((n) => n.startsWith('Auto f')), [
        _small('How many sides?'),
        _pick([
          ('2', '2 sides'),
          ('3', '3 sides'),
          ('4', '4 sides'),
          ('x', three || sides == 0 ? 'Type' : '$sides ${sides == 1 ? 'side' : 'sides'}')
        ], three ? '$sides' : sides == 0 ? '' : 'x', (v) => v == 'x' ? _typeSides(context) : _put('sides', v)),
        _pick(const [('1', 'With flex'), ('0', 'Without flex')], it.micFlex ? '1' : '0', (v) => _put('flex', v)),
        _small('Full setup'),
        _pick(const [('0', 'Rent'), ('1', 'Own')], it.micOwn ? '1' : '0', (v) => _put('own', v)),
        if (it.micOwn)
          _row([_f('sp', 'Setup price (₹)', hint: '0')])
        else if (it.auto)
          _row([_f('sr', 'Setup rent ₹/day', hint: '0')])
        else
          _row([_f('sd', 'Days', hint: trimNum(it.micDays)), _f('sr', 'Setup rent ₹/day', hint: '0')]),
        if (it.auto && it.autos > 1) _small('For ${trimNum(it.autos)} autos${it.micOwn ? '' : ' × ${trimNum(it.micDays)} days'}'),
        if (it.micFlex)
          for (var n = 1; n <= sides; n++)
            Container(
              key: ValueKey('side$n'),
              margin: const EdgeInsets.only(top: 13),
              padding: const EdgeInsets.fromLTRB(9, 11, 9, 12),
              decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFF),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFDDE4F0))),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                _head('Side $n flex', it.sideFlex(n).amount + it.sideFlex(n).design, 14.5),
                _row([_f('s${n}z', 'Size (ft)', hint: '4 x 3', text: true), _f('s${n}q', 'Qty', hint: it.auto ? trimNum(it.autos) : '1')]),
                _row([_f('s${n}r', 'Price (₹)', hint: '0'), _f('s${n}d', 'Design (₹)')]),
              ]),
            ),
      ]),
      if (it.mic) _part('Battery, driver, fuel', of((n) => const ['Battery rent', 'Driver bata', 'Fuel'].contains(n)), [
        _row([_f('bat', 'Battery ₹/day', hint: '0'), _f('drv', 'Driver ₹/day', hint: '0')]),
        _row([_f('fuel', 'Fuel (₹) optional')]),
      ]),
      _part('Add charges', it.ch.fold(0.0, (a, c) => a + c.amount), extra),
      Container(
        margin: const EdgeInsets.only(top: 14),
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
        decoration: BoxDecoration(color: C.nv, borderRadius: BorderRadius.circular(16)),
        child: Row(children: [
          const Text('Total', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: Colors.white)),
          const SizedBox(width: 12),
          Expanded(
            child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Text(inr(it.total),
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Colors.white))),
          ),
        ]),
      ),
      _row([
        TextField(
          controller: adv,
          onChanged: onAdv,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [AmountFmt()],
          decoration: _dec(alone ? 'Advance (₹)' : 'Bill advance (₹)', '0'),
        ),
        InputDecorator(
          decoration: _dec(alone ? 'Balance (₹)' : 'Bill balance (₹)'),
          child: Text(trimNum(bal), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: C.red)),
        ),
      ]),
    ]);
  }
}

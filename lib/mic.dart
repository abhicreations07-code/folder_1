import 'package:flutter/material.dart';

import 'data.dart';
import 'ui.dart';

/// All the boxes of one mic announcement: voice, pendrive, auto, frame setup with its flexes, battery, driver and fuel.
abstract class _Boxes extends StatelessWidget {
  final Item it;
  final FocusNode? first;
  final VoidCallback changed;
  final TextEditingController adv; // the advance of the whole bill
  final ValueChanged<String> onAdv;
  final double bal;
  final bool alone; // nothing else is on this bill
  final List<Widget> extra; // the added charges
  const _Boxes(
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
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: BoxDecoration(
                    color: v == cur ? C.nv : Colors.white,
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(color: v == cur ? C.nv : const Color(0xFFCBD5E1), width: 1.1),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(t,
                        style: TextStyle(
                            fontSize: l.length > 3 ? 11.5 : 15, // four in a line: smaller, so nothing touches the edge
                            letterSpacing: 0, fontWeight: FontWeight.w600, color: v == cur ? Colors.white : const Color(0xFF334155))),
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

  double _sum(bool Function(String n) f) => it.micLines.where((x) => f(x.name)).fold(0.0, (a, x) => a + x.amount);

  Widget _who(String label) => TextFormField(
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
        decoration: _dec(label, 'Sri Sai Medicals - Opening'),
      );

  /// The total, then the advance and balance of the bill.
  List<Widget> _tail() => [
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
      ];
}

class MicForm extends _Boxes {
  const MicForm(
      {super.key,
      required super.it,
      super.first,
      required super.changed,
      required super.adv,
      required super.onAdv,
      required super.bal,
      required super.alone,
      required super.extra});

  @override
  Widget build(BuildContext context) {
    final of = _sum;
    final sides = it.micSides, three = const [2, 3, 4].contains(sides);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _who(it.auto ? 'Publicity for' : 'Announcement for'),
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
      ..._tail(),
    ]);
  }
}

/// LED work, cutouts, placards and a selfie booth.
class WorkForm extends _Boxes {
  const WorkForm(
      {super.key,
      required super.it,
      super.first,
      required super.changed,
      required super.adv,
      required super.onAdv,
      required super.bal,
      required super.alone,
      required super.extra});

  static const _charge = {
    'des': 'Design', 'tra': 'Transport', 'fit': 'Fitting', 'mak': 'Making', 'pas': 'Pasting', 'car': 'Carpenter', //
    'wel': 'Welding', 'ins': 'Installation', 'lab': 'Extra labour'
  };

  Widget _charges(List<String> keys) => _part('Charges', _sum((n) => [for (final k in keys) _charge[k]].contains(n)), [
        for (var i = 0; i < keys.length; i += 2)
          _row([for (final k in keys.skip(i).take(2)) _f(k, '${_charge[k]} (₹)')]),
      ]);

  Widget _tick(String x) {
    final on = it.o['on $x'] == '1';
    return Container(
      height: 50,
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFE6EBF3)))),
      child: Row(children: [
        Expanded(
          child: InkWell(
            onTap: () => _put('on $x', on ? '' : '1'),
            child: Row(children: [
              Icon(on ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded,
                  size: 26, color: on ? const Color(0xFF15803D) : const Color(0xFF94A3B8)),
              const SizedBox(width: 10),
              Expanded(child: Text(x, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w500, color: C.ink))),
            ]),
          ),
        ),
        if (on)
          SizedBox(
            width: 104,
            height: 42,
            child: TextFormField(
              key: ValueKey('it $x'),
              initialValue: it.o['it $x'] ?? '',
              onChanged: (v) => _put('it $x', v),
              textAlign: TextAlign.right,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [AmountFmt()],
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: C.nv),
              decoration: const InputDecoration(
                  prefixText: '₹ ', hintText: '0', contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8)),
            ),
          ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final k = it.k, added = it.ch.fold(0.0, (a, c) => a + c.amount);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _who('Work for'),
      if (k == 'selfie')
        _row([_f('sz', 'Size (ft)', hint: '8 x 8', text: true), _f('days', 'Days', hint: '1')])
      else ...[
        _row([
          TextFormField(
            key: const ValueKey('mic-type'),
            initialValue: it.o['type'] ?? '',
            onChanged: (v) => _put('type', v),
            textCapitalization: TextCapitalization.sentences,
            autocorrect: false,
            enableSuggestions: false,
            decoration: _dec('Type',
                switch (k) { 'led' => 'LED letters board', 'cutout' => 'Full size photo cutout', _ => 'Sun board with stick' }),
          ),
        ]),
        if (k == 'cutout')
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Row(children: [
              for (final (i, x) in const ['Flex', 'Vinyl', 'Wood', 'Iron'].indexed) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(child: _toggle(x)),
              ],
            ]),
          ),
        _row([_f('sz', 'Size (ft)', hint: '6 x 3', text: true), _f('q', 'Qty', hint: '1'), _f('r', 'Price (₹)', hint: '0')]),
      ],
      if (k == 'selfie')
        _part('Choose items', _sum(boothItems.contains) + added, [
          const SizedBox(height: 4),
          for (final x in boothItems) _tick(x),
          ...extra,
        ]),
      _charges(switch (k) {
        'cutout' => ['des', 'pas', if (it.made('Wood')) 'car', if (it.made('Iron')) 'wel', 'ins', 'lab'],
        'placard' => const ['des', 'mak'],
        _ => const ['des', 'tra', 'fit'],
      }),
      if (k == 'cutout') ...[
        _part('Wooden poles rent', _sum((n) => n == 'Wooden poles rent'),
            [_row([_f('pq', 'Poles', hint: '1'), _f('pd', 'Days', hint: '1'), _f('pr', '₹ / day', hint: '0')])]),
        _part('Auto transport', _sum((n) => n == 'Auto transport'),
            [_row([_f('tq', 'Trips', hint: '1'), _f('tr', '₹ / trip', hint: '0')])]),
      ],
      if (k != 'selfie') _part(k == 'led' ? 'Extra fitting, tools' : 'Other charges', added, extra),
      ..._tail(),
    ]);
  }

  Widget _toggle(String x) {
    final on = it.made(x);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        final l = [for (final y in const ['Flex', 'Vinyl', 'Wood', 'Iron']) if (y == x ? !on : it.made(y)) y];
        _put('made', l.join(','));
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        height: 45,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: on ? C.nv : Colors.white,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: on ? C.nv : const Color(0xFFCBD5E1), width: 1.1),
        ),
        child: Text(x, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: on ? Colors.white : const Color(0xFF334155))),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'data.dart';

/// ---------------- language ----------------
/// t('తెలుగు', 'English') — chosen in More → Language
String t(String te, String en) => Store.I.telugu ? te : en;

/// ---------------- colours ----------------
class C {
  static const bg = Color(0xFF0B1220);
  static const bg2 = Color(0xFF0F182B);
  static const card = Color(0xFF131D33);
  static const card2 = Color(0xFF1A2540);
  static const line = Color(0xFF223052);
  static const text = Color(0xFFF2F5FB);
  static const sub = Color(0xFF93A0BD);
  static const dim = Color(0xFF64708C);
  static const gold = Color(0xFFE9B949);
  static const goldDeep = Color(0xFFB8861F);
  static const green = Color(0xFF22C55E);
  static const greenDeep = Color(0xFF15803D);
  static const red = Color(0xFFF0566A);
  static const redDeep = Color(0xFFB91C3B);
  static const blue = Color(0xFF5B8CFF);
  static const violet = Color(0xFF8B7CF6);
}

const kGoldGrad = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFF5D27A), Color(0xFFD9A030)]);
const kHeroGrad = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF1C2B52), Color(0xFF111A31)]);

/// ---------------- money / dates ----------------
/// Indian grouping: 12,34,567
String money(double v, {bool sign = false}) {
  final neg = v < 0;
  final a = v.abs();
  final whole = a.truncate();
  final paise = ((a - whole) * 100).round();
  var s = whole.toString();
  if (s.length > 3) {
    final last3 = s.substring(s.length - 3);
    var rest = s.substring(0, s.length - 3);
    final parts = <String>[];
    while (rest.length > 2) {
      parts.insert(0, rest.substring(rest.length - 2));
      rest = rest.substring(0, rest.length - 2);
    }
    if (rest.isNotEmpty) parts.insert(0, rest);
    s = '${parts.join(',')},$last3';
  }
  final p = paise > 0 ? '.${paise.toString().padLeft(2, '0')}' : '';
  return '${neg && sign ? '−' : ''}₹$s$p';
}

const _mEn = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const _mTe = ['జన', 'ఫిబ్ర', 'మార్చి', 'ఏప్రి', 'మే', 'జూన్', 'జూలై', 'ఆగ', 'సెప్టెం', 'అక్టో', 'నవం', 'డిసెం'];
const _mTeFull = ['జనవరి', 'ఫిబ్రవరి', 'మార్చి', 'ఏప్రిల్', 'మే', 'జూన్', 'జూలై', 'ఆగస్టు', 'సెప్టెంబర్', 'అక్టోబర్', 'నవంబర్', 'డిసెంబర్'];
const _mEnFull = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];

String dateStr(DateTime d) => '${d.day} ${(Store.I.telugu ? _mTe : _mEn)[d.month - 1]} ${d.year}';
String dateShort(DateTime d) => '${d.day} ${(Store.I.telugu ? _mTe : _mEn)[d.month - 1]}';
String timeStr(DateTime d) {
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  return '$h:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'AM' : 'PM'}';
}

String monthName(String mk) {
  final d = monthStart(mk);
  return '${(Store.I.telugu ? _mTeFull : _mEnFull)[d.month - 1]} ${d.year}';
}

String agoStr(DateTime? d) {
  if (d == null) return t('ఇంకా లావాదేవీలు లేవు', 'No entries yet');
  final now = DateTime.now();
  final days = DateTime(now.year, now.month, now.day).difference(DateTime(d.year, d.month, d.day)).inDays;
  if (days <= 0) return t('ఈరోజు', 'Today');
  if (days == 1) return t('నిన్న', 'Yesterday');
  if (days < 30) return t('$days రోజుల క్రితం', '$days days ago');
  return dateStr(d);
}

/// ---------------- widgets ----------------

class Pressable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  const Pressable({super.key, required this.child, this.onTap, this.onLongPress});
  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) => setState(() => _down = false),
      onTap: widget.onTap == null
          ? null
          : () {
              HapticFeedback.selectionClick();
              widget.onTap!();
            },
      onLongPress: widget.onLongPress,
      child: AnimatedScale(scale: _down ? .97 : 1, duration: const Duration(milliseconds: 110), child: widget.child),
    );
  }
}

/// round letter avatar with a colour picked from the name
class Avatar extends StatelessWidget {
  final String name;
  final double size;
  const Avatar(this.name, {super.key, this.size = 44});
  static const _cols = [
    [Color(0xFF6D8BFF), Color(0xFF3F5BD8)],
    [Color(0xFF34D399), Color(0xFF0F9D6E)],
    [Color(0xFFF59E8B), Color(0xFFE05A4E)],
    [Color(0xFFF7C76B), Color(0xFFD38E1C)],
    [Color(0xFFB79CFF), Color(0xFF7B5CE6)],
    [Color(0xFF5ED3E6), Color(0xFF1A93B0)],
  ];
  @override
  Widget build(BuildContext context) {
    final n = name.trim();
    final c = _cols[n.isEmpty ? 0 : n.runes.first % _cols.length];
    final letter = n.isEmpty ? '?' : String.fromCharCode(n.runes.first).toUpperCase();
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: c)),
      child: Text(letter, style: TextStyle(color: Colors.white, fontSize: size * .42, fontWeight: FontWeight.w700, height: 1.1)),
    );
  }
}

class GlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final Gradient? gradient;
  final Color? color;
  const GlassCard({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.gradient, this.color});
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: gradient == null ? (color ?? C.card) : null,
        gradient: gradient,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withOpacity(.06)),
        boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 24, offset: Offset(0, 12), spreadRadius: -10)],
      ),
      child: child,
    );
  }
}

/// "you will get / you will give" pair used on top of lists
class TwoTotals extends StatelessWidget {
  final String leftLabel, rightLabel;
  final double left, right;
  const TwoTotals({super.key, required this.leftLabel, required this.left, required this.rightLabel, required this.right});
  @override
  Widget build(BuildContext context) {
    Widget one(String l, double v, Color c) => Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(l, style: const TextStyle(color: C.sub, fontSize: 12.5, fontWeight: FontWeight.w500)),
            const SizedBox(height: 6),
            FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(money(v), style: TextStyle(color: c, fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: -.3))),
          ]),
        );
    return GlassCard(
      gradient: kHeroGrad,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Row(children: [
        one(leftLabel, left, C.green),
        Container(width: 1, height: 40, color: C.line, margin: const EdgeInsets.symmetric(horizontal: 14)),
        one(rightLabel, right, C.red),
      ]),
    );
  }
}

class EmptyNote extends StatelessWidget {
  final IconData icon;
  final String title, sub;
  const EmptyNote({super.key, required this.icon, required this.title, this.sub = ''});
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(30, 50, 30, 30),
      child: Column(children: [
        Container(
          width: 74,
          height: 74,
          decoration: BoxDecoration(shape: BoxShape.circle, color: C.card2, border: Border.all(color: C.line)),
          child: Icon(icon, size: 34, color: C.gold),
        ),
        const SizedBox(height: 16),
        Text(title, textAlign: TextAlign.center, style: const TextStyle(color: C.text, fontSize: 16, fontWeight: FontWeight.w600)),
        if (sub.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(sub, textAlign: TextAlign.center, style: const TextStyle(color: C.sub, fontSize: 13, height: 1.4)),
        ],
      ]),
    );
  }
}

class SectionLabel extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const SectionLabel(this.text, {super.key, this.trailing});
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 20, 14, 8),
      child: Row(children: [
        Expanded(child: Text(text, style: const TextStyle(color: C.text, fontSize: 16.5, fontWeight: FontWeight.w600, letterSpacing: -.2))),
        if (trailing != null) trailing!,
      ]),
    );
  }
}

/// big pill button (gold, green, red)
class BigButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final Gradient gradient;
  final Color fg;
  final VoidCallback onTap;
  const BigButton({super.key, required this.label, required this.onTap, this.icon, this.gradient = kGoldGrad, this.fg = const Color(0xFF231703)});
  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: Container(
        height: 52,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: gradient,
          borderRadius: BorderRadius.circular(14),
          boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 18, offset: Offset(0, 8), spreadRadius: -8)],
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 20, color: fg), const SizedBox(width: 8)],
          Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: fg, fontSize: 15, fontWeight: FontWeight.w700))),
        ]),
      ),
    );
  }
}

LinearGradient gradOf(Color a, Color b) => LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [a, b]);

/// text field in the premium dark style
class Field extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final TextInputType? keyboard;
  final IconData? icon;
  final bool autofocus;
  final bool big;
  final List<TextInputFormatter>? formatters;
  final String? prefix;
  const Field(this.controller, this.label,
      {super.key, this.keyboard, this.icon, this.autofocus = false, this.big = false, this.formatters, this.prefix});
  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: keyboard,
      autofocus: autofocus,
      inputFormatters: formatters,
      cursorColor: C.gold,
      style: TextStyle(color: C.text, fontSize: big ? 26 : 16, fontWeight: big ? FontWeight.w700 : FontWeight.w500),
      decoration: InputDecoration(
        labelText: label,
        prefixText: prefix,
        prefixStyle: TextStyle(color: C.gold, fontSize: big ? 26 : 16, fontWeight: FontWeight.w700),
        labelStyle: const TextStyle(color: C.sub),
        floatingLabelStyle: const TextStyle(color: C.gold),
        prefixIcon: icon == null ? null : Icon(icon, color: C.sub, size: 20),
        filled: true,
        fillColor: C.bg2,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: C.line)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: C.gold, width: 1.4)),
      ),
    );
  }
}

final amountFormatter = FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}'));
final digitsOnly = FilteringTextInputFormatter.digitsOnly;

/// bottom sheet with the premium look
Future<T?> sheet<T>(BuildContext context, Widget Function(BuildContext) builder) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: C.card,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (c) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(c).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 22),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Center(child: Container(width: 40, height: 4, margin: const EdgeInsets.only(bottom: 16), decoration: BoxDecoration(color: C.line, borderRadius: BorderRadius.circular(4)))),
            builder(c),
          ]),
        ),
      ),
    ),
  );
}

Future<bool> confirm(BuildContext context, String title, String body, {String yes = ''}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (d) => AlertDialog(
      backgroundColor: C.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(title, style: const TextStyle(color: C.text, fontSize: 18, fontWeight: FontWeight.w600)),
      content: Text(body, style: const TextStyle(color: C.sub, height: 1.4)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d, false), child: Text(t('వద్దు', 'Cancel'), style: const TextStyle(color: C.sub))),
        TextButton(onPressed: () => Navigator.pop(d, true), child: Text(yes.isEmpty ? t('తొలగించు', 'Delete') : yes, style: const TextStyle(color: C.red))),
      ],
    ),
  );
  return r == true;
}

void toast(BuildContext context, String msg) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(msg, style: const TextStyle(color: C.text, fontWeight: FontWeight.w500)),
      behavior: SnackBarBehavior.floating,
      backgroundColor: C.card2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 20),
      duration: const Duration(milliseconds: 1800),
    ));
}

Future<DateTime?> pickDate(BuildContext context, DateTime initial, {DateTime? first, DateTime? last}) {
  return showDatePicker(
    context: context,
    initialDate: initial,
    firstDate: first ?? DateTime(2015),
    lastDate: last ?? DateTime(2100),
    builder: (c, child) => Theme(
      data: Theme.of(c).copyWith(
        colorScheme: const ColorScheme.dark(primary: C.gold, onPrimary: Color(0xFF231703), surface: C.card, onSurface: C.text),
        dialogTheme: const DialogThemeData(backgroundColor: C.card),
      ),
      child: child!,
    ),
  );
}

/// page header used by every tab
class TopBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final String? sub;
  final List<Widget> actions;
  final bool back;
  const TopBar(this.title, {super.key, this.sub, this.actions = const [], this.back = false});
  @override
  Size get preferredSize => const Size.fromHeight(64);
  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: SizedBox(
        height: 64,
        child: Row(children: [
          if (back)
            IconButton(onPressed: () => Navigator.maybePop(context), icon: const Icon(Icons.arrow_back_rounded, color: C.text))
          else
            const SizedBox(width: 18),
          Expanded(
            child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.text, fontSize: 21, fontWeight: FontWeight.w700, letterSpacing: -.4)),
              if (sub != null && sub!.isNotEmpty)
                Text(sub!, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.sub, fontSize: 12.5)),
            ]),
          ),
          ...actions,
          const SizedBox(width: 6),
        ]),
      ),
    );
  }
}

/// month switcher ‹ December 2026 ›
class MonthBar extends StatelessWidget {
  final String month;
  final ValueChanged<String> onChanged;
  const MonthBar({super.key, required this.month, required this.onChanged});
  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      height: 46,
      decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(14), border: Border.all(color: C.line)),
      child: Row(children: [
        IconButton(onPressed: () => onChanged(addMonths(month, -1)), icon: const Icon(Icons.chevron_left_rounded, color: C.sub)),
        Expanded(child: Text(monthName(month), textAlign: TextAlign.center, style: const TextStyle(color: C.text, fontSize: 15, fontWeight: FontWeight.w600))),
        IconButton(onPressed: () => onChanged(addMonths(month, 1)), icon: const Icon(Icons.chevron_right_rounded, color: C.sub)),
      ]),
    );
  }
}

/// one line in a summary card: label ............ amount
class SumLine extends StatelessWidget {
  final String label;
  final double value;
  final Color color;
  final String prefix;
  final bool bold;
  const SumLine(this.label, this.value, {super.key, this.color = C.text, this.prefix = '', this.bold = false});
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(children: [
        Expanded(child: Text(label, style: TextStyle(color: bold ? C.text : C.sub, fontSize: bold ? 15 : 14, fontWeight: bold ? FontWeight.w600 : FontWeight.w400))),
        Text('$prefix${money(value)}', style: TextStyle(color: color, fontSize: bold ? 18 : 14.5, fontWeight: bold ? FontWeight.w700 : FontWeight.w600)),
      ]),
    );
  }
}

Route<T> fadeRoute<T>(Widget page) => PageRouteBuilder<T>(
      transitionDuration: const Duration(milliseconds: 280),
      reverseTransitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (_, __, ___) => page,
      transitionsBuilder: (_, a, __, child) {
        final c = CurvedAnimation(parent: a, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
        return FadeTransition(opacity: c, child: ScaleTransition(scale: Tween(begin: .965, end: 1.0).animate(c), child: child));
      },
    );

Future<T?> go<T>(BuildContext context, Widget page) => Navigator.of(context).push<T>(fadeRoute<T>(page));

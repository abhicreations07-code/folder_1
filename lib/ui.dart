import 'dart:math';

import 'package:animations/animations.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

const darkIcons = SystemUiOverlayStyle(
  statusBarColor: Colors.transparent,
  statusBarIconBrightness: Brightness.dark,
  statusBarBrightness: Brightness.light,
  systemNavigationBarColor: Colors.white,
  systemNavigationBarIconBrightness: Brightness.dark,
);

class C {
  static const bg = Color(0xFFF6F8FC);
  static const ink = Color(0xFF0F172A);
  static const mute = Color(0xFF1B2434);
  static const line = Color(0xFFE9EEF6);
  static const v = Color(0xFF1D4ED8);
  static const nv = Color(0xFF0B2A6B);
  static const red = Color(0xFFD61F26);
  static const ok = Color(0xFF15803D);
  static const gold = Color(0xFFF5B400);
  static const heroGrad = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF163A9E), Color(0xFF0B2A6B), Color(0xFF071A45)],
  );
}

const shadow = <BoxShadow>[BoxShadow(color: Color(0x120B2A6B), blurRadius: 10, offset: Offset(0, 4))];

BoxDecoration cardDeco([double r = 14]) => BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(r),
      border: Border.all(color: C.line),
      boxShadow: shadow,
    );

ThemeData appTheme() {
  final base = ThemeData(
    useMaterial3: true,
    fontFamily: 'Inter',
    colorScheme: ColorScheme.fromSeed(seedColor: C.nv, primary: C.nv, surface: Colors.white),
    scaffoldBackgroundColor: C.bg,
    switchTheme: SwitchThemeData(
      thumbColor: const WidgetStatePropertyAll(Colors.white),
      trackColor: WidgetStateProperty.resolveWith(
          (st) => st.contains(WidgetState.selected) ? const Color(0xFF15803D) : const Color(0xFFCBD5E1)),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: SoftFadeTransitions(),
    }),
  );
  return base.copyWith(
    bottomSheetTheme: const BottomSheetThemeData(surfaceTintColor: Colors.transparent),
    appBarTheme: base.appBarTheme.copyWith(
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      systemOverlayStyle: const SystemUiOverlayStyle(
        statusBarColor: Color(0xFF0F2A78),
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: Colors.white,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFC9D2DE), width: 1.2)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFC9D2DE), width: 1.2)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: C.v, width: 1.5)),
      labelStyle: const TextStyle(color: C.mute, fontWeight: FontWeight.w400),
      hintStyle: const TextStyle(color: Color(0xFF7B8597), fontWeight: FontWeight.w400),
    ),
    textTheme: base.textTheme
        .apply(bodyColor: C.ink, displayColor: C.ink)
        .copyWith(bodyLarge: base.textTheme.bodyLarge?.copyWith(color: C.ink, fontWeight: FontWeight.w500)),
  );
}

void toast(BuildContext c, String m) {
  ScaffoldMessenger.of(c)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(m, style: const TextStyle(fontWeight: FontWeight.w600)),
      behavior: SnackBarBehavior.floating,
      backgroundColor: C.nv,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 90),
      duration: const Duration(milliseconds: 1800),
    ));
}

Future<void> openUrl(String u) async {
  try {
    await launchUrl(Uri.parse(u), mode: LaunchMode.externalApplication);
  } catch (_) {}
}

/// Opens PhonePe directly with the UPI payment filled in; falls back to any UPI app.
Future<void> openUpiPay(String upiLink) async {
  final q = upiLink.substring(upiLink.indexOf('?'));
  for (final u in ['phonepe://pay$q', upiLink]) {
    try {
      if (await launchUrl(Uri.parse(u), mode: LaunchMode.externalApplication)) return;
    } catch (_) {}
  }
}

String waNum(String phone) {
  final p = phone.replaceAll(RegExp(r'\D'), '');
  return p.length == 10 ? '91$p' : p;
}

class SecTitle extends StatelessWidget {
  final String t;
  final Widget? trailing;
  final double top;
  const SecTitle(this.t, {super.key, this.trailing, this.top = 24});
  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(2, top, 2, 12),
        child: Row(children: [
          Container(
            width: 4,
            height: 16,
            decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(2),
                gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [C.red, C.v])),
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(t, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: Color(0xFF111827)))),
          if (trailing != null) trailing!,
        ]),
      );
}

class Chip2 extends StatelessWidget {
  final String t;
  final Color bg, fg;
  const Chip2(this.t, this.bg, this.fg, {super.key});
  static Chip2 due(String t) => Chip2(t, const Color(0xFFFDE8E8), const Color(0xFFB91C1C));
  static Chip2 paid(String t) => Chip2(t, const Color(0xFFE6F6EC), C.ok);
  static Chip2 pend(String t) => Chip2(t, const Color(0xFFFFF4D6), const Color(0xFF8A5A00));
  static Chip2 prom(String t) => Chip2(t, const Color(0xFFE8EFFF), C.v);
  static Chip2 overdue(String t) => Chip2(t, const Color(0xFFB91C1C), Colors.white);
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(top: 4),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
        child: Text(t, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: fg)),
      );
}

class Avatar extends StatelessWidget {
  final String name;
  final bool red;
  const Avatar(this.name, {super.key, this.red = false});
  @override
  Widget build(BuildContext context) {
    final ch = name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase();
    return Container(
      width: 40,
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(
          color: red ? const Color(0xFFFDE8E8) : const Color(0xFFE8EFFF), borderRadius: BorderRadius.circular(12)),
      child: Text(ch,
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: red ? const Color(0xFFB91C1C) : C.nv)),
    );
  }
}

class PrimaryBtn extends StatelessWidget {
  final String t;
  final VoidCallback? onTap;
  final Color? color;
  final Color? fg;
  final bool outline;
  final Widget? icon;
  const PrimaryBtn(this.t, {super.key, this.onTap, this.color, this.fg, this.outline = false, this.icon});
  @override
  Widget build(BuildContext context) => SizedBox(
        width: double.infinity,
        height: 50,
        child: outline
            ? OutlinedButton(
                onPressed: onTap,
                style: OutlinedButton.styleFrom(
                  foregroundColor: fg ?? C.nv,
                  side: BorderSide(color: fg ?? C.nv, width: 1.5),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                child: Text(t, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
              )
            : FilledButton(
                onPressed: onTap,
                style: FilledButton.styleFrom(
                  backgroundColor: color ?? C.nv,
                  foregroundColor: fg ?? Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (icon != null) ...[icon!, const SizedBox(width: 8)],
                  Text(t, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
                ]),
              ),
      );
}

/// Bottom sheet wrapper with a title row and close button.
Future<T?> sheet<T>(BuildContext context, {required String title, String? sub, required List<Widget> children}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
    builder: (c) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(c).viewInsets.bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * .88),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: Color(0xFF111827))),
                  if (sub != null)
                    Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(sub, style: const TextStyle(fontSize: 13.5, color: C.mute))),
                ]),
              ),
              IconButton(onPressed: () => Navigator.pop(c), icon: const Icon(Icons.close_rounded)),
            ]),
            const SizedBox(height: 14),
            ...children,
          ]),
        ),
      ),
    ),
  );
}

class Trio extends StatelessWidget {
  final double total, paid, bal;
  final String l1;
  const Trio(this.total, this.paid, this.bal, {super.key, this.l1 = 'Total'});
  @override
  Widget build(BuildContext context) {
    Widget cell(String l, String v, [Color? c]) => Expanded(
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: const Color(0xFFF4F7FD), borderRadius: BorderRadius.circular(14)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(l, style: const TextStyle(fontSize: 12, color: C.mute, fontWeight: FontWeight.w500)),
              const SizedBox(height: 2),
              FittedBox(
                  child: Text(v, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: c ?? C.ink))),
            ]),
          ),
        );
    return Row(children: [
      cell(l1, _r(total)),
      const SizedBox(width: 8),
      cell('Paid', _r(paid)),
      const SizedBox(width: 8),
      cell('Balance', _r(bal), const Color(0xFFB91C1C)),
    ]);
  }

  String _r(double v) {
    final s = v.round().toString();
    final b = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      final left = s.length - i;
      b.write(s[i]);
      if (left > 1 && (left == 4 || (left > 4 && (left - 4) % 2 == 0))) b.write(',');
    }
    return '₹$b';
  }
}


/// Round green chat-with-phone icon for WhatsApp buttons.
class WaIcon extends StatelessWidget {
  final double size;
  final bool onGreen;
  const WaIcon({super.key, this.size = 22, this.onGreen = true});
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: onGreen ? Colors.white : const Color(0xFF25D366),
        ),
        child: Icon(Icons.call_rounded, size: size * .58, color: onGreen ? const Color(0xFF25D366) : Colors.white),
      );
}


/// Plain fade between pages: the blue top bar stays in place, nothing slides or gets cut.
class SoftFadeTransitions extends PageTransitionsBuilder {
  const SoftFadeTransitions();
  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext context, Animation<double> animation,
          Animation<double> secondaryAnimation, Widget child) =>
      FadeTransition(opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut), child: child);
}

/* ---------- neat bottom-sheet picker (used everywhere instead of small dropdowns) ---------- */

Future<String?> pickSheet(BuildContext context, String title, List<String> list, String cur, {List<String>? labels}) =>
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
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(color: const Color(0xFFE6EBF3), borderRadius: BorderRadius.circular(9))),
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
                gradient: const LinearGradient(colors: [Color(0xFFDC2626), Color(0xFF2563EB), Color(0x002563EB)]),
              ),
            ),
            Flexible(
              child: ListView(shrinkWrap: true, padding: const EdgeInsets.only(bottom: 12), children: [
                for (var i = 0; i < list.length; i++) ...[
                  if (i > 0) const Divider(height: 1, indent: 20, endIndent: 20, color: Color(0xFFE6EBF3)),
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                    title: Text(labels == null ? list[i] : labels[i],
                        style: TextStyle(
                            fontSize: 16,
                            fontWeight: list[i] == cur ? FontWeight.w700 : FontWeight.w500,
                            color: list[i] == cur ? const Color(0xFF0B2A6B) : const Color(0xFF111827))),
                    trailing: list[i] == cur ? const Icon(Icons.check_rounded, color: Color(0xFF0B2A6B)) : null,
                    tileColor: list[i] == cur ? const Color(0xFFEEF3FF) : null,
                    onTap: () => Navigator.pop(c, list[i]),
                  ),
                ],
              ]),
            ),
          ]),
        ),
      ),
    );

Widget pickField(BuildContext context, String label, String shown, VoidCallback tap) => InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () {
        FocusScope.of(context).unfocus();
        tap();
      },
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: const Icon(Icons.keyboard_arrow_down_rounded, color: Color(0xFF0B2A6B), size: 28),
        ),
        child: Text(shown.isEmpty ? 'Select' : shown,
            style: TextStyle(
                fontSize: 16,
                fontWeight: shown.isEmpty ? FontWeight.w400 : FontWeight.w500,
                color: shown.isEmpty ? const Color(0xFF94A3B8) : const Color(0xFF111827))),
      ),
    );


/// Amount typing: digits and one dot only (no commas)
class AmountFmt extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue o, TextEditingValue n) {
    var t = n.text.replaceAll(RegExp(r'[^\d.]'), '');
    final dot = t.indexOf('.');
    var whole = dot < 0 ? t : t.substring(0, dot);
    final frac = dot < 0 ? '' : '.${t.substring(dot + 1).replaceAll('.', '')}';
    whole = whole.replaceFirst(RegExp(r'^0+(?=\d)'), '');
    String g = whole;
    if (false && whole.length > 3) {
      final last3 = whole.substring(whole.length - 3);
      var rest = whole.substring(0, whole.length - 3);
      final parts = <String>[];
      while (rest.length > 2) {
        parts.insert(0, rest.substring(rest.length - 2));
        rest = rest.substring(0, rest.length - 2);
      }
      if (rest.isNotEmpty) parts.insert(0, rest);
      g = '${parts.join(',')},$last3';
    }
    final out = g + frac;
    return TextEditingValue(text: out, selection: TextSelection.collapsed(offset: out.length));
  }
}

/// Small box with an arrow on each side to change the month.
class MonthPick extends StatelessWidget {
  final String label;
  final VoidCallback onPrev;
  final VoidCallback? onNext; // null on the current month
  const MonthPick({super.key, required this.label, required this.onPrev, this.onNext});

  Widget _arrow(IconData ic, VoidCallback? f) => InkResponse(
        onTap: f,
        radius: 20,
        child: SizedBox(
            width: 34, height: 34, child: Icon(ic, size: 22, color: f == null ? const Color(0xFFC3CCDA) : C.nv)),
      );

  @override
  Widget build(BuildContext context) => Container(
        height: 36,
        decoration: cardDeco(11),
        child: Material(
          color: Colors.transparent,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            _arrow(Icons.chevron_left_rounded, onPrev),
            SizedBox(
              width: 82,
              child: Text(label,
                  maxLines: 1,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: C.nv)),
            ),
            _arrow(Icons.chevron_right_rounded, onNext),
          ]),
        ),
      );
}

/// Scrolling of the home page: moves freely with the finger and glides like every Android list. At both ends the page
/// gives a little under the finger, never far, and comes back softly in one movement.
class SoftEnds extends ScrollPhysics {
  const SoftEnds({super.parent});
  static const most = 64.0; // the page never moves further than this past its end

  @override
  SoftEnds applyTo(ScrollPhysics? ancestor) => SoftEnds(parent: buildParent(ancestor));

  @override
  double applyPhysicsToUserOffset(ScrollMetrics position, double offset) {
    if (!position.outOfRange) return offset;
    final over = max(position.minScrollExtent - position.pixels, position.pixels - position.maxScrollExtent);
    final back = (position.pixels < position.minScrollExtent && offset < 0) || (position.pixels > position.maxScrollExtent && offset > 0);
    if (back) return offset; // on the way back it goes with the finger
    return offset * .42 * pow(1 - (over / most).clamp(0.0, 1.0), 1.6);
  }

  @override
  double applyBoundaryConditions(ScrollMetrics position, double value) {
    // Only a move further away is held back; when the page became shorter it must be free to come back.
    final lo = min(position.pixels, position.minScrollExtent - most), hi = max(position.pixels, position.maxScrollExtent + most);
    if (value < lo) return value - lo;
    if (value > hi) return value - hi;
    return 0;
  }

  @override
  Simulation? createBallisticSimulation(ScrollMetrics position, double velocity) {
    final t = toleranceFor(position);
    if (velocity.abs() < t.velocity && !position.outOfRange) return null;
    return _SoftGlide(position.pixels, velocity, position.minScrollExtent, position.maxScrollExtent, t);
  }

  @override
  bool get allowImplicitScrolling => false;
}

/// Android's glide until the end of the list, then a soft spring there.
class _SoftGlide extends Simulation {
  _SoftGlide(double from, double speed, double lo, double hi, Tolerance t) : super(tolerance: t) {
    if (from < lo || from > hi) {
      _end(0, from, speed, from < lo ? lo : hi);
      return;
    }
    final g = _glide = ClampingScrollSimulation(position: from, velocity: speed, tolerance: t);
    final edge = speed < 0 ? lo : hi;
    bool past(double x) => speed < 0 ? g.x(x) <= lo : g.x(x) >= hi;
    if (!past(20)) return; // stops before the end
    var a = 0.0, b = 20.0;
    for (var i = 0; i < 40; i++) {
      final m = (a + b) / 2;
      past(m) ? b = m : a = m;
    }
    _end(b, edge, g.dx(b), edge);
  }

  ClampingScrollSimulation? _glide;
  SpringSimulation? _spring;
  double _at = double.infinity;

  void _end(double when, double from, double speed, double to) {
    _at = when;
    _spring = SpringSimulation(
        SpringDescription.withDampingRatio(mass: 1, stiffness: 210, ratio: 1), from, to, speed.clamp(-900.0, 900.0),
        tolerance: tolerance);
  }

  @override
  double x(double time) => time < _at ? _glide!.x(time) : _spring!.x(time - _at);
  @override
  double dx(double time) => time < _at ? _glide!.dx(time) : _spring!.dx(time - _at);
  @override
  bool isDone(double time) => time < _at ? _glide!.isDone(time) : _spring!.isDone(time - _at);
}

/// A row that shows one of two halves: it always comes to rest at its first or its last margin, never in between,
/// and never goes past them.
class TwoStops extends ClampingScrollPhysics {
  const TwoStops({super.parent});
  @override
  TwoStops applyTo(ScrollPhysics? ancestor) => TwoStops(parent: buildParent(ancestor));

  @override
  Simulation? createBallisticSimulation(ScrollMetrics position, double velocity) {
    final lo = position.minScrollExtent, hi = position.maxScrollExtent, t = toleranceFor(position);
    final to = velocity > 180
        ? hi
        : velocity < -180
            ? lo
            : position.pixels > (lo + hi) / 2
                ? hi
                : lo;
    if ((position.pixels - to).abs() < t.distance) return null;
    return ScrollSpringSimulation(
        SpringDescription.withDampingRatio(mass: 1, stiffness: 170, ratio: 1.05), position.pixels, to, velocity.clamp(-2600.0, 2600.0),
        tolerance: t);
  }

  @override
  bool get allowImplicitScrolling => false;
}

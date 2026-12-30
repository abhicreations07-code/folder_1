import 'dart:async';
import 'dart:math';

import 'package:animations/animations.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'data.dart' show neat;
import 'pc.dart';

const darkIcons = SystemUiOverlayStyle(
  statusBarColor: Colors.transparent,
  statusBarIconBrightness: Brightness.dark,
  statusBarBrightness: Brightness.light,
  systemNavigationBarColor: Colors.white,
  systemNavigationBarIconBrightness: Brightness.dark,
);

class C {
  static const bg = Color(0xFFF6F8FC);
  static const ink = Color(0xFF0A0A0C);
  static const mute = Color(0xFF1B2434);
  static const line = Color(0xFFE9EEF6);
  static const v = Color(0xFF1D4ED8);
  static const nv = Color(0xFF0B2A6B);
  static const red = Color(0xFFD61F26);
  static const ok = Color(0xFF15803D);
  static const save = Color(0xFF0B5A2A); // every Save button: deep green
  static const gold = Color(0xFFF5B400);
  static const heroGrad = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF163A9E), Color(0xFF0B2A6B), Color(0xFF071A45)],
  );
}

const shadow = <BoxShadow>[BoxShadow(color: Color(0x120B2A6B), blurRadius: 10, offset: Offset(0, 4))];

/// Stands behind a blue bar at the top. As on the home page: when the page has gone up under the bar,
/// a clear white band shows below the blue, so that the boxes do not stick to it.
class UnderBar extends StatefulWidget {
  final Widget? child;
  const UnderBar({super.key, this.child});
  @override
  State<UnderBar> createState() => _UnderBarState();
}

class _UnderBarState extends State<UnderBar> {
  ScrollNotificationObserverState? _obs;
  final _v = ValueNotifier(0.0);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _obs?.removeListener(_on);
    _obs = ScrollNotificationObserver.maybeOf(context)?..addListener(_on);
  }

  @override
  void dispose() {
    _obs?.removeListener(_on);
    _v.dispose();
    super.dispose();
  }

  void _on(ScrollNotification n) {
    if (n is! ScrollUpdateNotification && n is! ScrollEndNotification || n.metrics.axis != Axis.vertical) return;
    final me = context.findRenderObject(), it = n.context?.findRenderObject();
    if (me is! RenderBox || it is! RenderBox || !me.attached || !it.attached || !me.hasSize) return;
    // only a page that begins right under the bar
    final gap = it.localToGlobal(Offset.zero).dy - me.localToGlobal(Offset(0, me.size.height)).dy;
    if (gap.abs() > 2) return;
    _v.value = ((n.metrics.pixels - 10) / 16).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) => Stack(clipBehavior: Clip.none, fit: StackFit.expand, children: [
        Positioned(
          left: 0,
          right: 0,
          bottom: -14,
          height: 15,
          child: IgnorePointer(
            child: ValueListenableBuilder(
              valueListenable: _v,
              child: const DecoratedBox(
                  decoration: BoxDecoration(color: Colors.white, boxShadow: [BoxShadow(color: Color(0x1A0B2A6B), blurRadius: 7, offset: Offset(0, 3))])),
              builder: (_, v, child) => Opacity(opacity: v, child: child),
            ),
          ),
        ),
        widget.child ?? const ColoredBox(color: Color(0xFF0F2A78)),
        if (widget.child == null) const Positioned(left: 0, right: 0, bottom: -1, height: 2, child: ColoredBox(color: Color(0xFF0F2A78))), // no seam
      ]);
}

/// The white boxes of the home page: no line round them, only a soft shadow.
const homeBox = BoxDecoration(
  color: Colors.white,
  borderRadius: BorderRadius.all(Radius.circular(20)),
  boxShadow: [BoxShadow(color: Color(0x1A0B2A6B), blurRadius: 12, offset: Offset(0, 4)), BoxShadow(color: Color(0x0D0B2A6B), blurRadius: 3, offset: Offset(0, 1))],
);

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
    // no colour runs over a box when it is tapped: the page simply opens
    splashFactory: NoSplash.splashFactory,
    splashColor: Colors.transparent,
    highlightColor: Colors.transparent,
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

void toast(BuildContext c, String m, {Color color = C.nv}) {
  ScaffoldMessenger.of(c)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(m, style: const TextStyle(fontWeight: FontWeight.w600)),
      behavior: SnackBarBehavior.floating,
      backgroundColor: color,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      margin: pcOpen.value ? null : const EdgeInsets.fromLTRB(16, 0, 16, 90),
      width: pcOpen.value ? 440 : null,
      duration: const Duration(milliseconds: 1800),
    ));
}

/// On a computer the pages stand in the middle, not wider than is good to read. On a phone nothing changes.
class PcFrame extends StatelessWidget {
  final Widget child;
  const PcFrame(this.child, {super.key});
  @override
  Widget build(BuildContext context) {
    final q = MediaQuery.of(context);
    if (!(kIsWeb || pcTest) || q.size.width <= 700) return child;
    if (q.size.width >= 1000) {
      // the same place in the tree for both, so nothing is lost when the login becomes the shop
      return ValueListenableBuilder(
          valueListenable: pcOpen, child: child, builder: (_, open, c) => PcFront(c!, open: open));
    }
    final w = min(860.0, q.size.width);
    return ColoredBox(
      color: const Color(0xFFDDE5F3),
      child: Center(
        child: DecoratedBox(
          decoration: const BoxDecoration(boxShadow: [BoxShadow(color: Color(0x330B2A6B), blurRadius: 30)]),
          child: SizedBox(width: w, child: ClipRect(child: MediaQuery(data: q.copyWith(size: Size(w, q.size.height)), child: child))),
        ),
      ),
    );
  }
}

/// Yes or No, before a bill is deleted. A tap beside the box is a No.
Future<bool> askDeleteBill(BuildContext context, String no) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: Colors.white,
        title: Text('Delete bill $no?'),
        content: const Text('The whole bill will be deleted.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Yes', style: TextStyle(color: C.red, fontWeight: FontWeight.w700))),
          FilledButton(onPressed: () => Navigator.pop(c, false), child: const Text('No')),
        ],
      ),
    ) ==
    true;

/// A small box in the middle with a green tick; it goes away by itself and nothing has to be tapped.
void donePop(BuildContext c, String m) => donePopOn(Overlay.of(c, rootOverlay: true), m);
void donePopOn(OverlayState o, String m) {
  HapticFeedback.mediumImpact();
  late final OverlayEntry e;
  e = OverlayEntry(
    builder: (_) => IgnorePointer(
      child: Center(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 320),
          curve: Curves.easeOutBack,
          builder: (_, v, child) => Opacity(opacity: v.clamp(0.0, 1.0), child: Transform.scale(scale: .8 + .2 * v, child: child)),
          child: Material(
            color: Colors.white,
            elevation: 18,
            shadowColor: const Color(0x660B2A6B),
            borderRadius: BorderRadius.circular(26),
            child: Container(
              width: 236,
              padding: const EdgeInsets.fromLTRB(18, 26, 18, 24),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Container(
                  width: 74,
                  height: 74,
                  decoration: const BoxDecoration(color: Color(0xFF16A34A), shape: BoxShape.circle),
                  child: const Icon(Icons.check_rounded, size: 48, color: Colors.white),
                ),
                const SizedBox(height: 16),
                Text(m,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 19, height: 1.25, fontWeight: FontWeight.w800, color: C.ink, letterSpacing: -.3)),
              ]),
            ),
          ),
        ),
      ),
    ),
  );
  o.insert(e);
  Timer(const Duration(milliseconds: 1500), e.remove);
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

/// How the money was given: each way in its own colour with its sign.
class PayWays extends StatelessWidget {
  final List<String> l;
  final String at;
  final ValueChanged<String> on;
  const PayWays(this.l, this.at, this.on, {super.key});
  static (IconData, Color) look(String x) => switch (x) {
        'PhonePe' => (Icons.phone_android_rounded, const Color(0xFF5F259F)),
        'Bank' => (Icons.account_balance_rounded, const Color(0xFF163A9E)),
        _ => (Icons.payments_rounded, const Color(0xFF15803D)),
      };
  @override
  Widget build(BuildContext context) => Row(children: [
        for (final (i, x) in l.indexed) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(child: _one(x, x == at, look(x))),
        ],
      ]);

  // the chosen one deep blue with white letters; the other white with grey letters
  static const _blue = Color(0xFF163A9E), _grey = Color(0xFF475569);
  /// A box with a round inside: filled blue when chosen. Each way keeps its own sign and colour.
  Widget _one(String x, bool sel, (IconData, Color) k0) {
    final c = x == 'PhonePe' ? const Color(0xFF5F259F) : _blue;
    return Material(
      color: sel ? const Color(0xFFEEF3FC) : Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => on(x),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: 52,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14), border: Border.all(color: sel ? _blue : const Color(0xFFE2E8F0), width: sel ? 1.4 : 1)),
          child: Row(children: [
            // the round that shows the choice
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: sel ? _blue : Colors.white,
                border: Border.all(color: sel ? _blue : const Color(0xFFCBD5E1), width: 1.6),
              ),
              child: sel ? const Icon(Icons.check_rounded, size: 15, color: Colors.white) : null,
            ),
            const SizedBox(width: 10),
            // PhonePe: a purple tile with a white phone sign; Cash its own blue sign
            x == 'PhonePe'
                ? Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(7)),
                    child: const Icon(Icons.phone_iphone_rounded, size: 16, color: Colors.white),
                  )
                : Icon(k0.$1, size: 20, color: c),
            const SizedBox(width: 6),
            Flexible(
                child: Text(x,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: sel ? _blue : _grey))),
          ]),
        ),
      ),
    );
  }
}

/// The money a customer gives is typed from here; when nothing is due it only says so.
class PaidBar extends StatelessWidget {
  final double due;
  final String text; // the due as it is written on that page
  final VoidCallback on;
  const PaidBar(this.due, this.text, this.on, {super.key});
  @override
  Widget build(BuildContext context) {
    const blue = Color(0xFF163A9E);
    return Container(
      height: 54,
      padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
      decoration: BoxDecoration(color: const Color(0xFFF7F9FE), borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFFD3DDF1))),
      child: due > 0
          ? Row(children: [
              Expanded(
                child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Due', style: TextStyle(fontSize: 11.5, height: 1.15, fontWeight: FontWeight.w500, color: Color(0xFF475569))),
                  const SizedBox(height: 1),
                  Flexible(
                    child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(text, style: const TextStyle(fontSize: 17, height: 1.2, fontWeight: FontWeight.w700, letterSpacing: -.2, color: Color(0xFFB91C1C)))),
                  ),
                ]),
              ),
              const SizedBox(width: 10),
              DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF2450C4), Color(0xFF12307F)]),
                  boxShadow: const [BoxShadow(color: Color(0x33163A9E), blurRadius: 8, offset: Offset(0, 3))],
                ),
                child: SizedBox(
                  height: 42,
                  child: TextButton(
                    style: TextButton.styleFrom(
                        foregroundColor: Colors.white,
                        minimumSize: const Size(0, 42),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                    onPressed: on,
                    child: const Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.currency_rupee_rounded, size: 17),
                      SizedBox(width: 6),
                      Text('Paid amount', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600)),
                    ]),
                  ),
                ),
              ),
            ])
          : Row(children: [
              const Icon(Icons.verified_rounded, size: 23, color: blue),
              const SizedBox(width: 9),
              const Text('Paid', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: blue)),
              const Spacer(),
              Text('Due $text', style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: Color(0xFF475569))),
              const SizedBox(width: 8),
            ]),
    );
  }
}

class SecTitle extends StatelessWidget {
  final String t;
  final Widget? trailing;
  final double top;
  const SecTitle(this.t, {super.key, this.trailing, this.top = 26});
  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(2, top, 2, 13),
        child: Row(children: [
          Expanded(
              child: Text(t,
                  style: const TextStyle(fontSize: 19, height: 1.2, fontWeight: FontWeight.w600, letterSpacing: -.3, color: Color(0xFF0B1220)))),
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
        constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * .9),
        child: SingleChildScrollView(
          // the phone's own keys at the bottom must not cover the last line
          padding: EdgeInsets.fromLTRB(18, 0, 18, 34 + MediaQuery.viewPaddingOf(c).bottom),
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
    // one deep blue card, the three amounts side by side with thin lines between
    Widget cell(String l, String v, Color c, [Color? dot]) => Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                if (dot != null) ...[
                  Container(width: 7, height: 7, decoration: BoxDecoration(color: dot, shape: BoxShape.circle)),
                  const SizedBox(width: 6),
                ],
                Flexible(child: Text(l, maxLines: 1, style: const TextStyle(fontSize: 12, color: Color(0xFFC9D6F0), fontWeight: FontWeight.w500))),
              ]),
              const SizedBox(height: 4),
              FittedBox(child: Text(v, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: c))),
            ]),
          ),
        );
    Widget line() => Container(width: 1, height: 38, color: const Color(0x26FFFFFF));
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: const LinearGradient(
            begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF1D47B8), Color(0xFF0C2670), Color(0xFF051238)], stops: [0, .6, 1]),
      ),
      child: Row(children: [
        cell(l1, _r(total), Colors.white),
        line(),
        cell('Paid', _r(paid), const Color(0xFF86EFAC), const Color(0xFF4ADE80)),
        line(),
        cell('Balance', _r(bal), const Color(0xFFFCA5A5), const Color(0xFFF87171)),
      ]),
    );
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
      // the new page comes over the old one: a soft zoom and a fade, nothing slides, nothing is cut
      ScaleTransition(
        scale: Tween(begin: 1.0, end: 1.04).animate(CurvedAnimation(parent: secondaryAnimation, curve: Curves.easeOutCubic)),
        child: FadeTransition(
          opacity: CurvedAnimation(parent: animation, curve: const Interval(0, .75, curve: Curves.easeOut), reverseCurve: Curves.easeIn),
          child: ScaleTransition(
            scale: Tween(begin: .94, end: 1.0).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic)),
            child: child,
          ),
        ),
      );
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


/// A name while it is typed: every word begins with a capital. See neat().
class NameFmt extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue o, TextEditingValue n) {
    final t = neat(n.text);
    return t == n.text || t.length != n.text.length ? n : n.copyWith(text: t);
  }
}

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
            width: 34, height: 34, child: Icon(ic, size: 22, color: f == null ? const Color(0xFFA9B6CA) : C.nv)),
      );

  @override
  Widget build(BuildContext context) => Container(
        height: 38,
        // round ends, no line round it: the soft shadow sets it off
        decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(19),
            boxShadow: const [BoxShadow(color: Color(0x290B2A6B), blurRadius: 12, offset: Offset(0, 4))]),
        child: Material(
          color: Colors.transparent,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            _arrow(Icons.chevron_left_rounded, onPrev),
            SizedBox(
              width: 82,
              child: Text(label,
                  maxLines: 1,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: C.ink)),
            ),
            _arrow(Icons.chevron_right_rounded, onNext),
          ]),
        ),
      );
}

/// A row that shows one of two halves and never rests in between. It moves and ends exactly as the page
/// does when it is scrolled: it stops at its margin, goes no further, and the picture there stretches a
/// little and swings back (with [Swing] round it).
class TwoStops extends ClampingScrollPhysics {
  const TwoStops({super.parent});
  @override
  TwoStops applyTo(ScrollPhysics? ancestor) => TwoStops(parent: buildParent(ancestor));

  @override
  Simulation? createBallisticSimulation(ScrollMetrics position, double velocity) {
    final lo = position.minScrollExtent, hi = position.maxScrollExtent, t = toleranceFor(position);
    if (position.outOfRange) return super.createBallisticSimulation(position, velocity);
    final to = velocity > 180
        ? hi
        : velocity < -180
            ? lo
            : position.pixels > (lo + hi) / 2
                ? hi
                : lo;
    // a throw that reaches the margin by itself: the same movement as scrolling
    if (velocity.abs() > 180) {
      final throwIt = ClampingScrollSimulation(position: position.pixels, velocity: velocity, tolerance: t);
      final end = throwIt.x(10);
      if (velocity > 0 ? end > hi : end < lo) return throwIt;
    }
    if ((position.pixels - to).abs() < t.distance) return null;
    return ScrollSpringSimulation(SpringDescription.withDampingRatio(mass: 1, stiffness: 150, ratio: 1.05), position.pixels, to, velocity, tolerance: t);
  }

  @override
  bool get allowImplicitScrolling => false;
}

/// The stretch at the ends of a row that is swiped, the same as at the ends of the page.
class Swing extends StatelessWidget {
  final Widget child;
  const Swing({super.key, required this.child});
  @override
  Widget build(BuildContext context) => StretchingOverscrollIndicator(
      axisDirection: AxisDirection.right, child: ScrollConfiguration(behavior: ScrollConfiguration.of(context).copyWith(overscroll: false), child: child));
}

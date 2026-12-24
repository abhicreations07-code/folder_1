import 'package:flutter/material.dart';

/// Colours: near-black surfaces, warm gold accent.
class K {
  static const bg = Color(0xFF0A0B0E), panel = Color(0xFF14161C), card = Color(0xFF1D2028), line = Color(0xFF2A2E39);
  static const text = Color(0xFFF3F4F7), dim = Color(0xFF9AA1B1), gold = Color(0xFFFFC247), ink = Color(0xFF1B1300);
  static const violet = Color(0xFF7B61FF), teal = Color(0xFF17A398), red = Color(0xFFFF5D5D), voice = Color(0xFF3E7BFA);
}

ThemeData theme() => ThemeData(
      brightness: Brightness.dark,
      fontFamily: 'Outfit',
      fontFamilyFallback: const ['NotoTelugu'],
      scaffoldBackgroundColor: K.bg,
      colorScheme: const ColorScheme.dark(primary: K.gold, onPrimary: K.ink, surface: K.panel, onSurface: K.text, error: K.red),
      splashFactory: InkSparkle.splashFactory,
      sliderTheme: const SliderThemeData(
        trackHeight: 3, activeTrackColor: K.gold, inactiveTrackColor: K.line, thumbColor: Colors.white,
        overlayColor: Color(0x22FFC247), thumbShape: RoundSliderThumbShape(enabledThumbRadius: 9), showValueIndicator: ShowValueIndicator.never,
      ),
      snackBarTheme: const SnackBarThemeData(backgroundColor: K.card, contentTextStyle: TextStyle(color: K.text, fontFamily: 'Outfit'), behavior: SnackBarBehavior.floating),
    );

void toast(BuildContext c, String s) => ScaffoldMessenger.of(c)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(s), duration: const Duration(seconds: 3)));

/// Icon over a short label, used in every toolbar.
class Tool extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool on;
  final Color? color;
  const Tool(this.icon, this.label, this.onTap, {super.key, this.on = false, this.color});
  @override
  Widget build(BuildContext context) {
    final c = onTap == null ? K.dim.withValues(alpha: 0.45) : (on ? K.gold : color ?? K.text);
    return Semantics(
      button: true,
      child: InkResponse(
        onTap: onTap,
        radius: 38,
        child: SizedBox(
          width: 66,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, size: 23, color: c),
            const SizedBox(height: 6),
            Text(label, maxLines: 1, overflow: TextOverflow.fade, softWrap: false, style: TextStyle(fontSize: 11.5, color: c == K.text ? const Color(0xFFCBD0DB) : c)),
          ]),
        ),
      ),
    );
  }
}

class Pill extends StatelessWidget {
  final String label;
  final bool on;
  final VoidCallback onTap;
  const Pill(this.label, this.on, this.onTap, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: Material(
          color: on ? K.gold : K.card,
          borderRadius: BorderRadius.circular(20),
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: onTap,
            child: Container(
              constraints: const BoxConstraints(minWidth: 48, minHeight: 36),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Center(widthFactor: 1, heightFactor: 1, child: Text(label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: on ? K.ink : K.text))),
            ),
          ),
        ),
      );
}

/// Name, slider, value.
class Bar extends StatelessWidget {
  final String label, shown;
  final double v, min, max;
  final double? mid; // double tap returns here
  final ValueChanged<double> onChanged;
  final VoidCallback onStart, onEnd;
  const Bar(this.label, this.v, this.min, this.max, this.shown, {super.key, this.mid, required this.onChanged, required this.onStart, required this.onEnd});
  @override
  Widget build(BuildContext context) => SizedBox(
        height: 44,
        child: Row(children: [
          SizedBox(width: 78, child: Text(label, maxLines: 1, style: const TextStyle(color: K.dim, fontSize: 13))),
          Expanded(
            child: GestureDetector(
              onDoubleTap: mid == null
                  ? null
                  : () {
                      onStart();
                      onChanged(mid!);
                      onEnd();
                    },
              child: Slider(value: v.clamp(min, max), min: min, max: max, onChangeStart: (_) => onStart(), onChanged: onChanged, onChangeEnd: (_) => onEnd()),
            ),
          ),
          SizedBox(width: 50, child: Text(shown, textAlign: TextAlign.right, style: const TextStyle(fontSize: 13, fontFeatures: [FontFeature.tabularFigures()]))),
        ]),
      );
}

/// A sheet with a few choices; each has an icon, a name and one line about it.
Future<void> choose(BuildContext context, String title, List<(IconData, String, String, VoidCallback)> l) => showModalBottomSheet(
      context: context,
      backgroundColor: K.panel,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (c) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 14),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(padding: const EdgeInsets.fromLTRB(10, 0, 10, 8), child: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700))),
            for (final (i, t, sub, f) in l)
              ListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                leading: Icon(i, color: K.gold, size: 27),
                title: Text(t, style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: sub.isEmpty ? null : Text(sub, style: const TextStyle(color: K.dim, fontSize: 12.5)),
                onTap: () {
                  Navigator.pop(c);
                  f();
                },
              ),
          ]),
        ),
      ),
    );

/// The big gold button of a page.
class Gold extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  const Gold(this.icon, this.label, this.onTap, {super.key});
  @override
  Widget build(BuildContext context) => SizedBox(
        height: 54,
        child: FilledButton.icon(
          onPressed: onTap,
          style: FilledButton.styleFrom(backgroundColor: K.gold, foregroundColor: K.ink, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)), padding: const EdgeInsets.symmetric(horizontal: 12)),
          icon: Icon(icon, size: 22),
          label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
        ),
      );
}

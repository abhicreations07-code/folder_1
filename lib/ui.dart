import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart' show SpringDescription;

import 'cloud.dart';
import 'data.dart';

/// యాప్ రంగులు — Bujji Badi లాగానే
class C {
  /// true = తెల్లని (light) theme. Profile లో switch.
  static bool light = false;
  static Color _p(int dark, int lite) => Color(light ? lite : dark);

  static Color get bg => _p(0xFF0A0F1E, 0xFFF4F6FB);
  static Color get nav => _p(0xFF070B16, 0xFFFFFFFF);
  static Color get card => _p(0xFF121A2E, 0xFFFFFFFF);
  static Color get card2 => _p(0xFF141C31, 0xFFEDF1F8);
  static Color get text => _p(0xFFF2F4F8, 0xFF161E33);
  static Color get sub => _p(0xFF9AA3B2, 0xFF667087);
  static Color get dim => _p(0xFF8C96AA, 0xFF7C869B);
  static Color get line => _p(0x1FFFFFFF, 0x1F0F1E3C);
  static Color get head => _p(0xFFD9DEE8, 0xFF232C45); // వరుస పేర్లు
  static Color get icon => _p(0xFFE4E9F2, 0xFF2A3350); // పేజీ మీద icons
  static Color get soft => _p(0x1AFFFFFF, 0x0F0F1E3C); // గుండ్రని icon వెనుక
  static Color get soft2 => _p(0x14FFFFFF, 0x1F0F1E3C); // సన్నని అంచులు
  static Color get chip => _p(0xFF1C2333, 0xFFFFFFFF);
  static Color get chipText => _p(0xFFD5DBE6, 0xFF3A4360);
  static Color get sel => _p(0xFFFFFFFF, 0xFF161E33); // ఎంచుకున్న chip
  static Color get onSel => _p(0xFF0A0F1E, 0xFFFFFFFF);
  static Color get shadow => _p(0x00000000, 0x140F1E3C); // light లో cards కింద నీడ

  static const gold = Color(0xFFE8A33D);
  static const blue = Color(0xFF4C7BEA);
  static const deepBlue = Color(0xFF2B55C4);
  static const viewAll = Color(0xFF6F8BC2);
  static const red = Color(0xFFE53935);
  static const green = Color(0xFF3FD48F);
}

const kRadius = 4.0; // బాక్సుల మూలలు — Hotstar లాగా చిన్న curve

/// బొమ్మల సైజు: 700 × 1000 (అన్ని thumbnails)
const kThumbAspect = 700 / 1000;

/// Player పైన cover: చతురస్రం (1 × 1) — swipe చేయడానికి
const kCoverAspect = 1.0;

/// Ramabhadra font — తెలుగు శీర్షికలకు
const kRam = 'Ramabhadra';

const _emojiStyle = TextStyle(fontFamilyFallback: ['Noto Color Emoji']);

/// గ్రేడియంట్ + చిన్న నక్షత్రాలు ఉన్న background
class ArtBox extends StatelessWidget {
  final String color;
  final Widget? child;
  final double radius;
  const ArtBox({super.key, required this.color, this.child, this.radius = kRadius});

  @override
  Widget build(BuildContext context) {
    final p = kPal[color] ?? kPal['teal']!;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: DecoratedBox(
        decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: p)),
        child: CustomPaint(painter: _StarGlow(), child: child ?? const SizedBox.expand()),
      ),
    );
  }
}

class _StarGlow extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    // మసక / fade ఏమీ లేదు — బొమ్మ స్పష్టంగా
    final dot = Paint()..color = Colors.white.withOpacity(.6);
    for (final o in const [Offset(.18, .22), Offset(.82, .14), Offset(.70, .38), Offset(.30, .48), Offset(.90, .56)]) {
      canvas.drawCircle(Offset(o.dx * s.width, o.dy * s.height), 1.2, dot);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Admin లో పెట్టిన బొమ్మ ఉంటే అది, లేకపోతే రంగుల బొమ్మ
class SongArt extends StatelessWidget {
  final Song song;
  final double emojiSize;
  final double radius;
  final Widget? overlay;
  final bool cover;
  const SongArt(this.song, {super.key, this.emojiSize = 44, this.radius = kRadius, this.overlay, this.cover = false});

  @override
  Widget build(BuildContext context) {
    final t = cover ? song.coverImage : song.image;
    if (t != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Stack(fit: StackFit.expand, children: [
          pathImage(t, cacheWidth: cover ? 700 : 420),
          if (overlay != null) overlay!,
        ]),
      );
    }
    final e = song.emoji;
    return ArtBox(
      color: song.color,
      radius: radius,
      child: Stack(fit: StackFit.expand, children: [
        Align(
          alignment: const Alignment(0, -.22),
          child: e.isNotEmpty
              ? Text(e, style: _emojiStyle.copyWith(fontSize: emojiSize, shadows: const [Shadow(color: Colors.black38, blurRadius: 12, offset: Offset(0, 6))]))
              : Text(song.glyph,
                  style: TextStyle(
                      fontSize: emojiSize * 1.05, fontWeight: FontWeight.w800, color: Colors.white, shadows: const [Shadow(color: Colors.black38, blurRadius: 10, offset: Offset(0, 4))])),
        ),
        if (overlay != null) overlay!,
      ]),
    );
  }
}

/// ఒక పాట బాక్సు (3 × 3.3): బొమ్మ + కింద పేరు + పైన play
class SongTile extends StatelessWidget {
  final Song song;
  final VoidCallback onTap;
  final double emojiSize;
  final bool active;
  final bool liked;
  final bool inTitle; // బొమ్మ లేకపోతే పేరు లోపల
  final double aspect; // బాల గేయాలు: 700 × 1000
  const SongTile(this.song, {super.key, required this.onTap, this.emojiSize = 42, this.active = false, this.liked = false, this.inTitle = true, this.aspect = kThumbAspect});

  @override
  Widget build(BuildContext context) {
    final hasImg = song.image != null;
    return Pressable(
      onTap: onTap,
      child: AspectRatio(
        aspectRatio: aspect,
        child: Stack(children: [
          Positioned.fill(
            child: SongArt(
              song,
              emojiSize: emojiSize,
              overlay: Stack(children: [
                if (!hasImg && inTitle)
                  Positioned(
                    left: 6,
                    right: 6,
                    bottom: 9,
                    child: Text(song.title,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w700, height: 1.2, shadows: [Shadow(color: Colors.black54, blurRadius: 6)])),
                  ),
              ]),
            ),
          ),
          if (active)
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(decoration: BoxDecoration(borderRadius: BorderRadius.circular(kRadius), border: Border.all(color: C.gold, width: 2))),
              ),
            ),
        ]),
      ),
    );
  }
}

/// నొక్కినప్పుడు కొంచెం లోపలికి నొక్కుకునే effect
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
      onTapUp: (_) => setState(() => _down = false),
      onTapCancel: () => setState(() => _down = false),
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      child: AnimatedScale(scale: _down ? .97 : 1, duration: const Duration(milliseconds: 150), child: widget.child),
    );
  }
}

/// పెద్ద విభాగం పేరు — "బాల గేయాలు", "పద్యాలు"
class SectionTitle extends StatelessWidget {
  final String title;
  const SectionTitle(this.title, {super.key});
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
      child: Row(children: [
        Container(width: 4, height: 22, decoration: BoxDecoration(color: C.gold, borderRadius: BorderRadius.circular(2))),
        const SizedBox(width: 9),
        Text(title, style: TextStyle(color: C.head, fontSize: 21, fontWeight: FontWeight.w700, fontFamily: kRam)),
      ]),
    );
  }
}

/// వరుస పేరు + view all
class RowHeader extends StatelessWidget {
  final String title;
  final VoidCallback? onAll;
  final double top;
  final Widget? lead; // పేరు ముందు చిన్న రంగు icon (▶, పుస్తకం …)
  const RowHeader(this.title, {super.key, this.onAll, this.top = 22, this.lead});
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(14, top, 14, 7), // పై వరుస నుంచి కొంచెం కిందికి
      child: Row(children: [
        if (lead != null) ...[lead!, const SizedBox(width: 8)],
        Expanded(child: Text(title, style: TextStyle(color: C.head, fontSize: 19, fontWeight: FontWeight.w600, letterSpacing: -.2))),
        if (onAll != null)
          // See all › — box లేకుండా, neat గా
          Pressable(
            onTap: onAll,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 6, 0, 6),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text('See all', style: TextStyle(color: C.sub, fontSize: 13.5, fontWeight: FontWeight.w400)),
                const SizedBox(width: 2),
                Icon(Icons.chevron_right_rounded, size: 20, color: C.sub),
              ]),
            ),
          ),
      ]),
    );
  }
}

/// లోపలి పేజీల పైభాగం
class PageHead extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final bool back;
  final List<Widget> actions;
  final bool groove;
  const PageHead(this.title, {super.key, this.back = true, this.actions = const [], this.groove = false});
  @override
  Size get preferredSize => Size.fromHeight(groove ? 64 : 58);
  @override
  Widget build(BuildContext context) {
    return AppBar(
      backgroundColor: C.bg,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      automaticallyImplyLeading: false,
      titleSpacing: back ? 0 : 14,
      leading: back ? IconButton(icon: Icon(Icons.arrow_back_rounded, size: 23, color: C.text), onPressed: () => Navigator.maybePop(context)) : null,
      toolbarHeight: 58,
      title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: C.text, fontSize: 19, fontWeight: FontWeight.w700, letterSpacing: .1)),
      actions: actions,
      bottom: groove ? const PreferredSize(preferredSize: Size.fromHeight(6), child: Groove()) : null,
    );
  }
}

/// లోపలికి నొక్కినట్టు ఉండే సన్నని గాడి
class Groove extends StatelessWidget {
  const Groove({super.key});
  @override
  Widget build(BuildContext context) {
    Widget line(Color c) => Container(
          height: 1,
          decoration: BoxDecoration(gradient: LinearGradient(colors: [c.withOpacity(0), c, c, c.withOpacity(0)], stops: const [0, .12, .88, 1])),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 2, 14, 3),
      child: Column(mainAxisSize: MainAxisSize.min, children: [line(C.light ? const Color(0xFFDCE1EB) : const Color(0xFF03050B)), line(C.light ? const Color(0xFFFFFFFF) : const Color(0xFF1F2A44))]),
    );
  }
}

/// 3 వరుసల grid (3 × 3.3 బాక్సులు)
class Grid3 extends StatelessWidget {
  final List<Widget> children;
  final int cols;
  final double gap;
  const Grid3({super.key, required this.children, this.cols = 3, this.gap = 5}); // Home లాగా దగ్గరగా
  @override
  Widget build(BuildContext context) {
    return GridView.count(
      crossAxisCount: cols,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      mainAxisSpacing: gap,
      crossAxisSpacing: gap,
      childAspectRatio: kThumbAspect,
      children: children,
    );
  }
}

/// విభాగం బాక్సు (తెలుగు పాటలు / Rhymes / పద్యాలు)
class SecTile extends StatelessWidget {
  final Sec s;
  final int count;
  final VoidCallback onTap;
  const SecTile(this.s, {super.key, required this.onTap, this.count = 0});
  @override
  Widget build(BuildContext context) {
    final g = s.grad;
    return Pressable(
      onTap: onTap,
      child: Column(children: [
        AspectRatio(
          aspectRatio: 1,
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: g),
              border: Border.all(color: Colors.white.withOpacity(.25)),
              boxShadow: [BoxShadow(color: g[1].withOpacity(.55), blurRadius: 10, offset: const Offset(0, 5), spreadRadius: -6)],
            ),
            child: Image.asset(s.icon, fit: BoxFit.contain),
          ),
        ),
        const SizedBox(height: 7),
        Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: C.text, fontSize: 13, fontWeight: FontWeight.w600)),
        Text('$count songs', style: TextStyle(color: C.dim, fontSize: 11)),
      ]),
    );
  }
}

/// గీత మధ్య వజ్రం
class DiamondDivider extends StatelessWidget {
  const DiamondDivider({super.key});
  @override
  Widget build(BuildContext context) {
    Widget line(bool left) => Expanded(
          child: Container(
            height: 1,
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: left ? [const Color(0x008FB4FF), const Color(0x738FB4FF)] : [const Color(0x738FB4FF), const Color(0x008FB4FF)]),
            ),
          ),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 14, 24, 0),
      child: Row(children: [
        line(true),
        const SizedBox(width: 10),
        Transform.rotate(angle: .785, child: Container(width: 6, height: 6, decoration: BoxDecoration(color: const Color(0xCC5F739C), borderRadius: BorderRadius.circular(1.5)))),
        const SizedBox(width: 10),
        line(false),
      ]),
    );
  }
}

/// తరగతి ఎంపిక: 1 2 3 4 5 — పక్కకి swipe, blinking లేదు
class ClassPicker extends StatelessWidget {
  final int value;
  final ValueChanged<int> onChanged;
  final bool special; // చివర ★ Special Songs — అదే బాక్సు సైజు
  final bool padyalu; // Special పక్కన పద్యాలు box (Home లో మాత్రమే)
  final bool patalu; // మొదట పాటలు box (బాల గేయాలు)
  const ClassPicker({super.key, required this.value, required this.onChanged, this.special = false, this.padyalu = false, this.patalu = false});

  // పెద్ద అంకె, కింద "తరగతి" — అన్ని బాక్సులు సమానంగా
  @override
  Widget build(BuildContext context) {
    // Home: మొదట బాల గేయాలు box, తర్వాత 1–5, ★ Special, పద్యాలు
    final items = [if (patalu) -2, 1, 2, 3, 4, 5, if (special) 0, if (padyalu) -1];
    if (items.length <= 6) {
      // స్క్రీన్ వెడల్పుకి సరిగ్గా — రెండు వైపులా సమాన margin, మధ్యలో సమాన gap
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Row(children: [
          for (var k = 0; k < items.length; k++) ...[
            if (k > 0) const SizedBox(width: 8),
            Expanded(child: _box(items[k])),
          ],
        ]),
      );
    }
    // 7 boxes — పక్కకి swipe: 6 కనిపిస్తాయి, 7వది కొంచెం
    return LayoutBuilder(builder: (_, c) {
      // Home: గీత తీసేసి — ఆ చోటు వరకు boxes పెద్దవి
      // ముందులాగే దాదాపు చతురస్రం — కొంచెం పెద్దగా
      final bw = (c.maxWidth - 14 - 9 * 5) / 5.35;
      return SizedBox(
        height: bw + 10,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
          itemCount: items.length,
          separatorBuilder: (_, __) => const SizedBox(width: 9),
          itemBuilder: (_, k) => SizedBox(width: bw, child: _box(items[k], big: true, bh: bw)), // పద్యాలు box కూడా Special అంతే
        ),
      );
    });
  }

  Widget _box(int c, {bool big = false, double? bh}) {
    final on = c == value;
    final h = bh ?? 56.0;
    final numSize = big ? 24.0 : 21.0;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onChanged(c),
      // నొక్కగానే వెంటనే తెల్లగా — blink / animation లేదు
      child: Container(
        height: h,
        decoration: BoxDecoration(
          color: on ? C.sel : C.chip,
          gradient: on
              ? null
              : big
                  ? LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [C.chip, Color.lerp(C.chip, Colors.black, .18)!])
                  : null,
          borderRadius: BorderRadius.circular(big ? 11 : 11),
          border: Border.all(color: on ? C.sel : C.soft2, width: 1.2),
          boxShadow: [
            BoxShadow(color: on ? const Color(0x33000000) : C.shadow, blurRadius: 12, offset: const Offset(0, 4)),
          ],
        ),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, mainAxisSize: MainAxisSize.min, children: [
          c == -1 || c == -2
              ? Icon(c == -1 ? Icons.menu_book_rounded : Icons.music_note_rounded, size: numSize, color: on ? C.onSel : C.text)
              : Text(c == 0 ? '★' : '$c', style: TextStyle(color: on ? C.onSel : C.text, fontSize: numSize, fontWeight: FontWeight.w800, height: 1.0)),
          SizedBox(height: big ? 5 : 4),
          // పాటలు / పద్యాలు కూడా తరగతి అంతే సైజు — చిన్నగా కుదించం
          Text(c == 0 ? 'Special' : (c == -1 ? 'పద్యాలు' : (c == -2 ? 'పాటలు' : 'తరగతి')),
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.visible,
              style: TextStyle(color: on ? C.onSel.withOpacity(.75) : C.sub, fontSize: big ? 11.5 : 10.5, fontWeight: FontWeight.w600, height: 1.0)),
        ]),
      ),
    );
  }
}

/// కింద వచ్చే message — deep green, తెల్లని అక్షరాలు, round circle icon (తప్పు అయితే deep red)
void toast(BuildContext context, String msg, {bool? ok}) {
  final m = msg.toLowerCase();
  final good = ok ?? !(m.startsWith('no ') || m.contains('wrong') || m.contains('could not') || m.contains('failed') || m.startsWith('enter '));
  final bg = good ? const Color(0xFF0B7A3E) : const Color(0xFFB3261E);
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      behavior: SnackBarBehavior.floating,
      backgroundColor: bg,
      elevation: 6,
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 18),
      padding: const EdgeInsets.fromLTRB(12, 10, 16, 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      duration: const Duration(milliseconds: 2200),
      content: Row(children: [
        Container(
          width: 30,
          height: 30,
          decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white),
          child: Icon(good ? Icons.check_rounded : Icons.close_rounded, size: 20, color: bg),
        ),
        const SizedBox(width: 12),
        Expanded(child: Text(msg, style: const TextStyle(color: Colors.white, fontSize: 14.5, fontWeight: FontWeight.w600))),
      ]),
    ));
}

/// పేజీ transition: swipe లాగా పక్కకి జరుగుతుంది (వెనక్కి swipe కూడా)
Route<T> slideRoute<T>(Widget page) => MaterialPageRoute<T>(builder: (_) => page);

/// Hotstar లాగా — కొత్త page పైన మెల్లగా fade + కొంచెం zoom (slide లేదు); back నొక్కితే అలాగే మాయం
class FadeScaleTransitions extends PageTransitionsBuilder {
  const FadeScaleTransitions();
  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation, Widget child) {
    final a = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
    return FadeTransition(
      opacity: a,
      child: ScaleTransition(scale: Tween(begin: .965, end: 1.0).animate(a), child: child),
    );
  }
}

/// Player — Hotstar లాగా కింద నుంచి పైకి వస్తుంది, back కి కిందకి దిగుతుంది
Route<T> playerRoute<T>(Widget page) => PageRouteBuilder<T>(
      transitionDuration: const Duration(milliseconds: 380),
      reverseTransitionDuration: const Duration(milliseconds: 280),
      pageBuilder: (_, __, ___) => page,
      transitionsBuilder: (_, animation, __, child) {
        final a = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
        return SlideTransition(
          position: Tween(begin: const Offset(0, .12), end: Offset.zero).animate(a),
          child: FadeTransition(opacity: a, child: child),
        );
      },
    );


/// కింద చివర మెత్తని bounce, పైన లాగితే కిందికి రాదు
class SoftBounce extends BouncingScrollPhysics {
  const SoftBounce({super.parent});

  @override
  SoftBounce applyTo(ScrollPhysics? ancestor) => SoftBounce(parent: buildParent(ancestor));

  @override
  double applyBoundaryConditions(ScrollMetrics position, double value) {
    if (value < position.pixels && position.pixels <= position.minScrollExtent) return value - position.pixels;
    if (value < position.minScrollExtent && position.minScrollExtent < position.pixels) return value - position.minScrollExtent;
    return 0.0;
  }
}

/// Android stretch / glow effect వద్దు
class NoStretchBehavior extends MaterialScrollBehavior {
  const NoStretchBehavior();
  @override
  Widget buildOverscrollIndicator(BuildContext context, Widget child, ScrollableDetails details) => child;
}

/// పొడవైన పేరు — కుడి నుంచి ఎడమకి మెల్లగా జారుతుంది, మళ్లీ మొదట్లో సరిగ్గా ఆగుతుంది.
/// సరిపోతే మామూలుగా నిలబడి ఉంటుంది.
class MarqueeText extends StatefulWidget {
  final String text;
  final TextStyle style;
  final double gap; // రెండు ప్రతుల మధ్య ఖాళీ
  final double speed; // pixels / second
  const MarqueeText(this.text, {super.key, required this.style, this.gap = 56, this.speed = 32});
  @override
  State<MarqueeText> createState() => _MarqueeTextState();
}

class _MarqueeTextState extends State<MarqueeText> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this);
  static const _pauseMs = 2000.0;
  double _tw = -1;
  bool _run = false;
  double _pause = 0;

  void _restart() {
    if (!mounted) return;
    _c.stop();
    _c.value = 0;
    if (!_run) return;
    final moveMs = (_tw + widget.gap) / widget.speed * 1000;
    _pause = _pauseMs / (moveMs + _pauseMs);
    _c.duration = Duration(milliseconds: (moveMs + _pauseMs).round());
    _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, cons) {
      final tp = TextPainter(
        text: TextSpan(text: widget.text, style: widget.style),
        textDirection: TextDirection.ltr,
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 1,
      )..layout();
      final run = tp.width > cons.maxWidth + .5;
      if (run != _run || (tp.width - _tw).abs() > .5) {
        _run = run;
        _tw = tp.width;
        WidgetsBinding.instance.addPostFrameCallback((_) => _restart());
      }
      final txt = Text(widget.text, maxLines: 1, softWrap: false, style: widget.style);
      if (!run) return txt;
      return SizedBox(
        height: tp.height,
        child: ClipRect(
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, child) {
              final v = _c.value;
              final p = (_pause >= 1 || v < _pause) ? 0.0 : Curves.linear.transform((v - _pause) / (1 - _pause));
              final moving = p > 0;
              return ShaderMask(
                blendMode: BlendMode.dstIn,
                shaderCallback: (r) => LinearGradient(
                  colors: [moving ? const Color(0x00000000) : const Color(0xFF000000), const Color(0xFF000000), const Color(0xFF000000), const Color(0x00000000)],
                  stops: const [0, .05, .86, 1],
                ).createShader(r),
                child: Transform.translate(offset: Offset(-p * (_tw + widget.gap), 0), child: child),
              );
            },
            child: OverflowBox(
              alignment: Alignment.centerLeft,
              minWidth: 0,
              maxWidth: double.infinity,
              child: Row(mainAxisSize: MainAxisSize.min, children: [txt, SizedBox(width: widget.gap), txt]),
            ),
          ),
        ),
      );
    });
  }
}

/// Theme మార్చగానే అన్ని పేజీలు కొత్త రంగులతో మళ్లీ గీయడానికి
void repaintAll() {
  void walk(Element e) {
    e.markNeedsBuild();
    e.visitChildren(walk);
  }

  WidgetsBinding.instance.rootElement?.visitChildren(walk);
}

/// phone లోని file అయినా, server link అయినా — ఒకే బొమ్మ widget (server బొమ్మలు phone cache లో, మళ్లీ download కావు)
Widget pathImage(String p, {BoxFit fit = BoxFit.cover, int? cacheWidth, Alignment alignment = Alignment.center, FilterQuality? filterQuality, bool fade = true, bool clearPlaceholder = false}) {
  if (p.startsWith('asset:')) {
    return Image.asset(p.substring(6), fit: fit, alignment: alignment, cacheWidth: cacheWidth, gaplessPlayback: true, filterQuality: filterQuality ?? FilterQuality.medium);
  }
  if (Song.isUrl(p)) {
    return CachedNetworkImage(
      imageUrl: p,
      fit: fit,
      alignment: alignment,
      memCacheWidth: cacheWidth,
      filterQuality: filterQuality ?? FilterQuality.low,
      fadeInDuration: fade ? const Duration(milliseconds: 180) : Duration.zero,
      fadeOutDuration: fade ? const Duration(milliseconds: 1000) : Duration.zero,
      placeholder: (_, __) => clearPlaceholder ? const SizedBox.shrink() : const ColoredBox(color: Color(0x14FFFFFF)),
      errorWidget: (_, __, ___) => const ColoredBox(color: Color(0x14FFFFFF)),
    );
  }
  return Image.file(File(p), fit: fit, alignment: alignment, cacheWidth: cacheWidth, gaplessPlayback: true, filterQuality: filterQuality ?? FilterQuality.medium);
}

/// Upload జరుగుతున్నప్పుడు — శాతం (%) తో popup. పని అయిపోగానే మూసేస్తుంది.
Future<T> withUploadPopup<T>(BuildContext context, String label, Future<T> Function(void Function(double) progress) job) async {
  final p = ValueNotifier<double>(0);
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => PopScope(
      canPop: false,
      child: Dialog(
        backgroundColor: const Color(0xFF0B7A3E),
        insetPadding: const EdgeInsets.symmetric(horizontal: 34),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(26, 30, 26, 24),
          child: ValueListenableBuilder<double>(
            valueListenable: p,
            builder: (_, v, __) => Column(mainAxisSize: MainAxisSize.min, children: [
              // తెల్లని circle లో % — చుట్టూ తిరిగే ring
              SizedBox(
                width: 84,
                height: 84,
                child: Stack(alignment: Alignment.center, children: [
                  Container(decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white)),
                  SizedBox(
                    width: 70,
                    height: 70,
                    child: CircularProgressIndicator(value: v <= 0 ? null : v, strokeWidth: 5, color: const Color(0xFF0B7A3E), backgroundColor: const Color(0x220B7A3E)),
                  ),
                  Text('${(v * 100).round()}%', style: const TextStyle(color: Color(0xFF0B7A3E), fontSize: 17, fontWeight: FontWeight.w800)),
                ]),
              ),
              const SizedBox(height: 18),
              Text(label, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              const Text('Please keep the app open', style: TextStyle(color: Color(0xD9FFFFFF), fontSize: 13)),
            ]),
          ),
        ),
      ),
    ),
  );
  try {
    return await job((x) => p.value = x.clamp(0.0, 1.0));
  } finally {
    if (context.mounted) Navigator.of(context, rootNavigator: true).pop();
  }
}

/// పని అయిపోయాక — ఆకుపచ్చ popup, తెల్లని అక్షరాలు: "Successfully …" (కొద్ది సెకన్లలో తనంతట అదే మూసుకుంటుంది)
Future<void> showDone(BuildContext context, String title, {String? message, bool ok = true}) async {
  var open = true;
  final bg = ok ? const Color(0xFF0B7A3E) : const Color(0xFFB3261E); // deep green / deep red
  final f = showDialog<void>(
    context: context,
    builder: (_) => Dialog(
      backgroundColor: bg,
      insetPadding: const EdgeInsets.symmetric(horizontal: 34),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(26, 32, 26, 22),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: .4, end: 1),
            duration: const Duration(milliseconds: 420),
            curve: Curves.elasticOut,
            builder: (_, v, child) => Transform.scale(scale: v, child: child),
            child: Container(
              width: 78,
              height: 78,
              decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white, boxShadow: [BoxShadow(color: Colors.black.withOpacity(.15), blurRadius: 12)]),
              child: Icon(ok ? Icons.check_rounded : Icons.close_rounded, size: 50, color: bg),
            ),
          ),
          const SizedBox(height: 18),
          Text(title, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 20.5, fontWeight: FontWeight.w700, height: 1.25)),
          if (message != null) ...[
            const SizedBox(height: 6),
            Text(message, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xE6FFFFFF), fontSize: 14.5, height: 1.4)),
          ],
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 46,
            child: TextButton(
              onPressed: () => Navigator.of(context, rootNavigator: true).pop(),
              style: TextButton.styleFrom(backgroundColor: const Color(0x33FFFFFF), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
              child: const Text('OK', style: TextStyle(color: Colors.white, fontSize: 15.5, fontWeight: FontWeight.w700)),
            ),
          ),
        ]),
      ),
    ),
  ).then((_) => open = false);
  Future.delayed(const Duration(milliseconds: 2400), () {
    if (open && context.mounted) Navigator.of(context, rootNavigator: true).pop();
  });
  await f;
}

/// పైనుంచి కిందికి లాగితే — server నుంచి కొత్త పాటలు (Home నుంచి Admin వరకు అన్ని చోట్ల)
class PullRefresh extends StatelessWidget {
  final Widget child;
  final double top; // పైన header ఉంటే దాని కింద spinner
  const PullRefresh({super.key, required this.child, this.top = 0});

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      color: C.gold,
      backgroundColor: C.card,
      edgeOffset: top,
      onRefresh: () async {
        final ok = await Cloud.refresh();
        if (!context.mounted) return;
        toast(context, ok ? 'Updated ✓' : 'No internet — showing saved songs');
      },
      child: child,
    );
  }
}

/// బొమ్మను ముందే load చేసి ఉంచు — screen తెరవగానే వెంటనే కనిపిస్తుంది
/// warmImage, warmImg రెండూ ఇదే provider వాడతాయి — ముందే memory లో ఉంటే వెంటనే కనిపిస్తుంది
ImageProvider imgProvider(String p, {int? width}) {
  final ImageProvider base = p.startsWith('asset:') ? AssetImage(p.substring(6)) : Song.isUrl(p) ? CachedNetworkImageProvider(p) : FileImage(File(p)) as ImageProvider;
  return ResizeImage.resizeIfNeeded(width, null, base);
}

void warmImage(BuildContext context, String? p, {int? width}) {
  if (p == null || p.isEmpty) return;
  try {
    precacheImage(imgProvider(p, width: width), context).catchError((_) {});
  } catch (_) {}
}

/// ముందే warm చేసిన బొమ్మ — placeholder లేకుండా వెంటనే
Widget warmImg(String p, {int? width, BoxFit fit = BoxFit.cover}) => Image(
      image: imgProvider(p, width: width),
      fit: fit,
      gaplessPlayback: true,
      filterQuality: FilterQuality.medium,
      errorBuilder: (_, __, ___) => const ColoredBox(color: Color(0x14FFFFFF)),
    );

/// Audio time line — వేలితో అటూ ఇటూ లాగొచ్చు (పెద్ద touch చోటు, వెంటనే పట్టుకుంటుంది)
class SeekBar extends StatefulWidget {
  final double value; // 0..1
  final double thick;
  final bool enabled;
  final VoidCallback? onStart;
  final ValueChanged<double>? onChanged;
  final ValueChanged<double>? onEnd;
  final Color color; // నిండిన భాగం రంగు
  final bool youtube; // YouTube reels లాగా: line కిందకి అతుక్కుని, తాకినప్పుడే round knob
  final bool knob; // youtube లో — pause అయినప్పుడు కూడా round చూపించు
  const SeekBar({super.key, required this.value, this.thick = 6, this.enabled = true, this.onStart, this.onChanged, this.onEnd, this.color = Colors.white, this.youtube = false, this.knob = false});
  @override
  State<SeekBar> createState() => _SeekBarState();
}

const double _ytPad = 11;

/// Reels కింది bar రంగు — నీలం కలిసిన నలుపు
const kReelBar = Color(0xFF070D1F);

/// Reels swipe — Instagram లాగా: వేలితో పాటు కదిలి, వదలగానే చురుగ్గా (సుమారు 0.3 sec), ఊగకుండా ఆగుతుంది
class ReelPhysics extends ScrollPhysics {
  const ReelPhysics({super.parent});
  @override
  ReelPhysics applyTo(ScrollPhysics? ancestor) => ReelPhysics(parent: buildParent(ancestor));
  @override
  SpringDescription get spring => const SpringDescription(mass: 1, stiffness: 520, damping: 46);
}

class _SeekBarState extends State<SeekBar> {
  bool _down = false;
  double? _v;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (_, c) {
      final w = c.maxWidth;
      final v = (_v ?? widget.value).clamp(0.0, 1.0);
      double at(double x) => (x / w).clamp(0.0, 1.0);
      void start(double x) {
        if (!widget.enabled) return;
        setState(() {
          _down = true;
          _v = at(x);
        });
        widget.onStart?.call();
        widget.onChanged?.call(_v!);
      }

      void move(double x) {
        if (!widget.enabled || !_down) return;
        setState(() => _v = at(x));
        widget.onChanged?.call(_v!);
      }

      void end() {
        if (!_down) return;
        final f = _v ?? widget.value;
        setState(() {
          _down = false;
          _v = null;
        });
        widget.onEnd?.call(f);
      }

      final t = _down ? widget.thick + 2 : widget.thick;
      final r = _down ? 10.0 : 7.0;
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        dragStartBehavior: DragStartBehavior.down,
        onHorizontalDragDown: (d) => start(d.localPosition.dx),
        onHorizontalDragUpdate: (d) => move(d.localPosition.dx),
        onHorizontalDragEnd: (_) => end(),
        onHorizontalDragCancel: end,
        onTapUp: (_) => end(),
        child: SizedBox(
          height: 40,
          child: widget.youtube
              ? Stack(clipBehavior: Clip.none, alignment: Alignment.bottomLeft, children: [
                  // గీత కింద చిన్న నల్లని పట్టీ — ఎర్ర round navigation bar లో కట్ అవ్వకుండా పూర్తిగా కనిపిస్తుంది
                  const Positioned(left: 0, right: 0, bottom: 0, height: _ytPad, child: ColoredBox(color: kReelBar)),
                  Positioned(left: 0, right: 0, bottom: _ytPad, child: Container(height: t, color: const Color(0x4DFFFFFF))),
                  Positioned(left: 0, bottom: _ytPad, child: Container(width: w * v, height: t, color: widget.color)),
                  if (_down || widget.knob)
                    Positioned(
                      left: (w * v - r).clamp(0.0, w - 2 * r),
                      bottom: _ytPad + t / 2 - r,
                      child: Container(width: 2 * r, height: 2 * r, decoration: BoxDecoration(color: widget.color, shape: BoxShape.circle, boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 5)])),
                    ),
                ])
              : Stack(clipBehavior: Clip.none, alignment: Alignment.centerLeft, children: [
            Container(height: t, decoration: BoxDecoration(color: const Color(0x59FFFFFF), borderRadius: BorderRadius.circular(t))),
            Container(width: w * v, height: t, decoration: BoxDecoration(color: widget.color, borderRadius: BorderRadius.circular(t))),
            Positioned(
              left: (w * v - r).clamp(0.0, w - 2 * r),
              child: Container(width: 2 * r, height: 2 * r, decoration: BoxDecoration(color: widget.color, shape: BoxShape.circle, boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 5)])),
            ),
          ]),
        ),
      );
    });
  }
}

int _warmed = -1;

/// అన్ని పాటల, పాఠాల thumbnails phone memory లోకి ముందే — class మార్చినా, swipe చేసినా ఆలస్యం లేకుండా
void warmAllThumbs(BuildContext context) {
  final songs = [for (final l in Store.I.lib.values) ...l];
  final n = songs.length + Store.I.lessons.length;
  if (n == _warmed) return;
  _warmed = n;
  for (final s in songs) {
    if (s.image != null) warmImage(context, s.image, width: 420);
  }
  for (final l in Store.I.lessons.values) {
    if (Lesson.isSrc(l.thumb)) warmImage(context, l.thumb, width: l.grp == 'bn' ? 1000 : 400);
  }
}


/// Section పేరు ముందు ఎర్ర ▶ (YouTube లాగా)
class RedPlay extends StatelessWidget {
  const RedPlay({super.key});
  @override
  Widget build(BuildContext context) => CustomPaint(size: const Size(15, 17), painter: _TriPainter());
}

class _TriPainter extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final p = Path()
      ..moveTo(2, 1.2)
      ..lineTo(s.width - .8, s.height / 2 - .9)
      ..quadraticBezierTo(s.width + .4, s.height / 2, s.width - .8, s.height / 2 + .9)
      ..lineTo(2, s.height - 1.2)
      ..quadraticBezierTo(.6, s.height - .4, .6, s.height - 2)
      ..lineTo(.6, 2)
      ..quadraticBezierTo(.6, .4, 2, 1.2)
      ..close();
    c.drawPath(p, Paint()..color = const Color(0xFFFF1E2D));
  }

  @override
  bool shouldRepaint(covariant CustomPainter o) => false;
}

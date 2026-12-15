import 'dart:io';

import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/material.dart';

import 'data.dart';

/// యాప్ రంగులు — web version లాగానే
class C {
  static const bg = Color(0xFF0A0F1E);
  static const nav = Color(0xFF070B16);
  static const card = Color(0xFF121A2E);
  static const card2 = Color(0xFF141C31);
  static const text = Color(0xFFF2F4F8);
  static const sub = Color(0xFF9AA3B2);
  static const dim = Color(0xFF8C96AA);
  static const line = Color(0x1FFFFFFF);
  static const gold = Color(0xFFE8A33D);
  static const blue = Color(0xFF4C7BEA);
  static const deepBlue = Color(0xFF2B55C4);
  static const deepBlue2 = Color(0xFF1A3A94);
  static const viewAll = Color(0xFF6F8BC2);
  static const red = Color(0xFFE53935);
}

const kRadius = 4.0; // చిన్నారి లాగా — Hotstar లాంటి చిన్న curve

const Map<String, List<Color>> kMp3Bg = {
  'assets/icons/songs.png': [Color(0xFFD9619F), Color(0xFF8E1F5C)],
  'assets/icons/rhymes.png': [Color(0xFF4E9FE0), Color(0xFF1A4E9A)],
  'assets/icons/special.png': [Color(0xFF8A6CE8), Color(0xFF40229A)],
  'assets/icons/padyalu.png': [Color(0xFFE0904A), Color(0xFF93421A)],
};

/// emoji కి రంగుల font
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
        decoration: BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: p),
        ),
        child: CustomPaint(
          painter: _StarGlow(),
          child: child ?? const SizedBox.expand(),
        ),
      ),
    );
  }
}

class _StarGlow extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final glow = Paint()
      ..shader = RadialGradient(colors: [Colors.white.withOpacity(.22), Colors.white.withOpacity(0)])
          .createShader(Rect.fromCircle(center: Offset(s.width / 2, 0), radius: s.width * .9));
    canvas.drawRect(Offset.zero & s, glow);
    final shade = Paint()
      ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.black.withOpacity(0), Colors.black.withOpacity(.28)], stops: const [.55, 1])
          .createShader(Offset.zero & s);
    canvas.drawRect(Offset.zero & s, shade);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Admin లో పెట్టిన బొమ్మ ఉంటే అది, లేకపోతే రంగుల బొమ్మ
class ThumbBox extends StatelessWidget {
  final String itemKey;
  final String color;
  final String emoji;
  final String glyph;
  final double emojiSize;
  final double radius;
  final Widget? overlay;
  const ThumbBox({super.key, required this.itemKey, required this.color, this.emoji = '', this.glyph = '', this.emojiSize = 44, this.radius = kRadius, this.overlay});

  @override
  Widget build(BuildContext context) {
    final t = Store.I.thumb(itemKey);
    if (t != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Stack(fit: StackFit.expand, children: [
          Image.file(File(t), fit: BoxFit.cover, cacheWidth: 600),
          if (overlay != null) overlay!,
        ]),
      );
    }
    return ArtBox(
      color: color,
      radius: radius,
      child: Stack(fit: StackFit.expand, children: [
        Align(
          alignment: const Alignment(0, -.18),
          child: emoji.isNotEmpty
              ? Text(emoji, style: _emojiStyle.copyWith(fontSize: emojiSize, shadows: const [Shadow(color: Colors.black38, blurRadius: 12, offset: Offset(0, 6))]))
              : Text(glyph, style: TextStyle(fontSize: emojiSize * 1.05, fontWeight: FontWeight.w800, color: Colors.white, shadows: const [Shadow(color: Colors.black38, blurRadius: 10, offset: Offset(0, 4))])),
        ),
        if (overlay != null) overlay!,
      ]),
    );
  }
}

/// ఒక బాక్సు: బొమ్మ + కింద పేరు + పైన play / lock / tag
class Tile extends StatelessWidget {
  final String itemKey;
  final String title;
  final String color;
  final String emoji;
  final String glyph;
  final bool lock;
  final bool play;
  final String? tag;
  final VoidCallback onTap;
  final double aspect;
  final double emojiSize;
  final bool showTitle;
  const Tile({
    super.key,
    required this.itemKey,
    required this.title,
    required this.color,
    required this.onTap,
    this.emoji = '',
    this.glyph = '',
    this.lock = false,
    this.play = true,
    this.tag,
    this.aspect = 7 / 10, // అన్ని containers 700 × 1000
    this.emojiSize = 42,
    this.showTitle = true,
  });

  @override
  Widget build(BuildContext context) {
    final hasImg = Store.I.thumb(itemKey) != null;
    return Pressable(
      onTap: onTap,
      child: AspectRatio(
        aspectRatio: aspect,
        child: ThumbBox(
          itemKey: itemKey,
          color: color,
          emoji: emoji,
          glyph: glyph,
          emojiSize: emojiSize,
          overlay: Stack(children: [
            if (showTitle && !hasImg)
              Positioned(
                left: 6,
                right: 6,
                bottom: 9,
                child: Text(title,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w700, height: 1.2, shadows: [Shadow(color: Colors.black54, blurRadius: 6)])),
              ),
            // upload చేసిన బొమ్మ ఉంటే దాని మీద ఏమీ రాదు (premium lock తప్ప)
            if (tag != null && !hasImg)
              Positioned(
                left: 6,
                top: 6,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(color: Colors.black.withOpacity(.38), borderRadius: BorderRadius.circular(5), border: Border.all(color: Colors.white24)),
                  child: Text(tag!, style: const TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.w600)),
                ),
              ),
            if (lock || (play && !hasImg))
              Positioned(
                right: 6,
                top: 6,
                child: Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: lock ? Colors.black.withOpacity(.38) : Colors.white.withOpacity(.26),
                    border: Border.all(color: Colors.white.withOpacity(.35)),
                  ),
                  child: Icon(lock ? Icons.lock_outline_rounded : Icons.play_arrow_rounded, size: lock ? 13 : 15, color: lock ? const Color(0xFFFFD48A) : Colors.white),
                ),
              ),
          ]),
        ),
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

/// వరుస పేరు + view all
class RowHeader extends StatelessWidget {
  final String title;
  final VoidCallback? onAll;
  final double top;
  const RowHeader(this.title, {super.key, this.onAll, this.top = 10}); // boxes కింద heading కి తక్కువ gap
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(14, top, 14, 7),
      // చిన్నారి లాగా — heading 19 semibold, కుడివైపు "See all ›"
      child: Row(children: [
        Expanded(child: Text(title, style: const TextStyle(color: C.text, fontSize: 19, fontWeight: FontWeight.w600, letterSpacing: -.2))),
        if (onAll != null)
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onAll,
            child: const Padding(
              padding: EdgeInsets.fromLTRB(10, 6, 0, 6),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text('See all', style: TextStyle(color: Color(0xFF9AA4B8), fontSize: 13.5, fontWeight: FontWeight.w400)),
                SizedBox(width: 2),
                Icon(Icons.chevron_right_rounded, size: 20, color: Color(0xFF9AA4B8)),
              ]),
            ),
          ),
      ]),
    );
  }
}

/// లోపలి పేజీల పైభాగం: back + title + కింద గీత
class PageHead extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final bool back;
  final List<Widget> actions;
  /// true: పైన time line దగ్గర నలుపు; false: పేజీ రంగే పైకి
  final bool blackTop;
  const PageHead(this.title, {super.key, this.back = true, this.actions = const [], this.blackTop = false, this.groove = false});
  /// true: శీర్షిక కింద లోపలికి నొక్కినట్టు ఉండే సన్నని గాడి
  final bool groove;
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
      leading: back
          ? IconButton(icon: const Icon(Icons.arrow_back_rounded, size: 23, color: C.text), onPressed: () => Navigator.maybePop(context))
          : null,
      toolbarHeight: 58,
      flexibleSpace: blackTop
          ? Align(
              alignment: Alignment.topCenter,
              child: SizedBox(height: MediaQuery.of(context).padding.top, width: double.infinity, child: const ColoredBox(color: Colors.black)),
            )
          : null,
      title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.text, fontSize: 17, fontWeight: FontWeight.w500, letterSpacing: .1)),
      actions: actions,
      bottom: groove ? const PreferredSize(preferredSize: Size.fromHeight(6), child: Groove()) : null,
    );
  }
}

/// లోపలికి నొక్కినట్టు ఉండే సన్నని గాడి (పైన చీకటి గీత, కింద వెలుగు గీత, చివర్లు మసకగా)
class Groove extends StatelessWidget {
  const Groove({super.key});
  @override
  Widget build(BuildContext context) {
    Widget line(Color c) => Container(
          height: 1,
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: [c.withOpacity(0), c, c, c.withOpacity(0)], stops: const [0, .12, .88, 1]),
          ),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 2, 14, 3),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        line(const Color(0xFF03050B)),
        line(const Color(0xFF1F2A44)),
      ]),
    );
  }
}

/// 3 వరుసల grid (లోపలి పేజీలు) — Home లాగే 5 gap
class Grid3 extends StatelessWidget {
  final List<Widget> children;
  final int cols;
  final double gap;
  const Grid3({super.key, required this.children, this.cols = 3, this.gap = 5});
  @override
  Widget build(BuildContext context) {
    return GridView.count(
      crossAxisCount: cols,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      mainAxisSpacing: gap,
      crossAxisSpacing: gap,
      childAspectRatio: 7 / 10,
      children: children,
    );
  }
}

/// పైన 4 MP3 బాక్సులు
class Mp3Tile extends StatelessWidget {
  final Section s;
  final VoidCallback onTap;
  const Mp3Tile(this.s, {super.key, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final g = kMp3Bg[s.icon] ?? [const Color(0xFF4E9FE0), const Color(0xFF1A4E9A)];
    return Pressable(
      onTap: onTap,
      child: Column(children: [
        AspectRatio(
          aspectRatio: 1,
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(11),
              gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: g),
              border: Border.all(color: Colors.white.withOpacity(.25)),
              boxShadow: [BoxShadow(color: g[1].withOpacity(.55), blurRadius: 10, offset: const Offset(0, 5), spreadRadius: -6)],
            ),
            child: s.icon != null ? Image.asset(s.icon!, fit: BoxFit.contain) : const SizedBox(),
          ),
        ),
        const SizedBox(height: 7),
        Text(s.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xFFC9D0DC), fontSize: 11.5, fontWeight: FontWeight.w400)),
      ]),
    );
  }
}

/// గీత మధ్య వజ్రం
class DiamondDivider extends StatelessWidget {
  const DiamondDivider({super.key});
  /// మధ్యలో చిన్న, సన్నని గీత మాత్రమే
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Center(
        child: Container(
          width: 150, // Pre Primary 1 పైన గీత — పొడవుగా
          height: 1.4,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(2),
            gradient: const LinearGradient(colors: [Color(0x008FB4FF), Color(0x998FB4FF), Color(0x008FB4FF)]),
          ),
        ),
      ),
    );
  }
}

void toast(BuildContext context, String msg) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(msg),
      behavior: SnackBarBehavior.floating,
      backgroundColor: const Color(0xFF1B2440),
      duration: const Duration(seconds: 2),
    ));
}

/// పేజీ transition — చిన్నారి లాగా: పైన మెల్లగా fade + కొంచెం zoom (slide లేదు)
Route<T> slideRoute<T>(Widget page) {
  return PageRouteBuilder<T>(
    transitionDuration: const Duration(milliseconds: 280),
    reverseTransitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (_, __, ___) => page,
    transitionsBuilder: (_, a, __, child) {
      final c = CurvedAnimation(parent: a, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
      return FadeTransition(opacity: c, child: ScaleTransition(scale: Tween(begin: .965, end: 1.0).animate(c), child: child));
    },
  );
}

/// Player — చిన్నారి / Hotstar లాగా కింద నుంచి పైకి వస్తుంది
Route<T> playerRoute<T>(Widget page) => PageRouteBuilder<T>(
      transitionDuration: const Duration(milliseconds: 380),
      reverseTransitionDuration: const Duration(milliseconds: 280),
      pageBuilder: (_, __, ___) => page,
      transitionsBuilder: (_, animation, __, child) {
        final a = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
        return SlideTransition(position: Tween(begin: const Offset(0, .12), end: Offset.zero).animate(a), child: FadeTransition(opacity: a, child: child));
      },
    );

class FadeScaleTransitions extends PageTransitionsBuilder {
  const FadeScaleTransitions();
  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation, Widget child) {
    final a = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
    return FadeTransition(opacity: a, child: ScaleTransition(scale: Tween(begin: .965, end: 1.0).animate(a), child: child));
  }
}


/// Download button: ⬇️ → తిరిగే గుండ్రం → ✓ Downloaded
class DownloadButton extends StatefulWidget {
  final String itemKey;
  /// true: Reels లాగా icon + కింద పేరు; false: చిన్న గుండ్రటి button
  final bool reel;
  const DownloadButton({super.key, required this.itemKey, this.reel = true});
  @override
  State<DownloadButton> createState() => _DownloadButtonState();
}

class _DownloadButtonState extends State<DownloadButton> {
  bool _busy = false;

  Future<void> _tap() async {
    final k = widget.itemKey;
    if (_busy) return;
    if (Store.I.downloaded(k)) {
      final rm = await showModalBottomSheet<bool>(
        context: context,
        backgroundColor: C.card,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
        builder: (c) => SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const SizedBox(height: 10),
            Container(width: 38, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2))),
            const ListTile(
              leading: Icon(Icons.download_done_rounded, color: Color(0xFF3FD48F)),
              title: Text('Download అయింది', style: TextStyle(color: C.text, fontWeight: FontWeight.w600)),
              subtitle: Text('Internet లేకపోయినా యాప్‌లో play అవుతుంది', style: TextStyle(color: C.sub, fontSize: 12.5)),
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline_rounded, color: C.red),
              title: const Text('Downloads నుంచి తీసేయండి', style: TextStyle(color: C.text)),
              onTap: () => Navigator.pop(c, true),
            ),
            const SizedBox(height: 6),
          ]),
        ),
      );
      if (rm == true) {
        Store.I.removeDownload(k);
        if (mounted) setState(() {});
      }
      return;
    }
    setState(() => _busy = true);
    await Future.delayed(const Duration(milliseconds: 900));
    final ok = Store.I.download(k);
    if (!mounted) return;
    setState(() => _busy = false);
    toast(context, ok ? 'Download అయింది ✓  యాప్‌లోనే ఉంటుంది' : 'ఇది ఇంకా అందుబాటులో లేదు');
  }

  @override
  Widget build(BuildContext context) {
    final done = Store.I.downloaded(widget.itemKey);
    final icon = AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
      child: _busy
          ? const SizedBox(key: ValueKey('b'), width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
          : Icon(
              done ? Icons.download_done_rounded : Icons.download_rounded,
              key: ValueKey(done),
              size: widget.reel ? 26 : 22,
              color: done ? const Color(0xFF3FD48F) : (widget.reel ? Colors.white : C.text),
              shadows: widget.reel ? const [Shadow(color: Colors.black54, blurRadius: 8)] : null,
            ),
    );
    if (!widget.reel) {
      return Pressable(
        onTap: _tap,
        child: Container(
          width: 40,
          height: 40,
          margin: const EdgeInsets.only(right: 10),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: done ? const Color(0x223FD48F) : const Color(0x14FFFFFF),
            border: Border.all(color: done ? const Color(0x663FD48F) : Colors.white12),
          ),
          alignment: Alignment.center,
          child: icon,
        ),
      );
    }
    return GestureDetector(
      onTap: _tap,
      child: Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Column(children: [
          SizedBox(width: 28, height: 28, child: Center(child: icon)),
          const SizedBox(height: 3),
          Text(_busy ? '...' : (done ? 'Saved' : 'Download'),
              style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w400, shadows: [Shadow(color: Colors.black54, blurRadius: 6)])),
        ]),
      ),
    );
  }
}

/// బొమ్మను ముందే load చేసి ఉంచు — screen తెరవగానే వెంటనే కనిపిస్తుంది
void warmThumb(BuildContext context, String key) {
  final t = Store.I.thumb(key);
  if (t == null) return;
  precacheImage(ResizeImage(FileImage(File(t)), width: 600), context).catchError((_) {});
}

/// Audio time line — వేలితో అటూ ఇటూ లాగొచ్చు (పెద్ద touch చోటు, వెంటనే పట్టుకుంటుంది)
class SeekBar extends StatefulWidget {
  final double value; // 0..1
  final double thick;
  final bool enabled;
  final VoidCallback? onStart;
  final ValueChanged<double>? onChanged;
  final ValueChanged<double>? onEnd;
  const SeekBar({super.key, required this.value, this.thick = 6, this.enabled = true, this.onStart, this.onChanged, this.onEnd});
  @override
  State<SeekBar> createState() => _SeekBarState();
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
          child: Stack(clipBehavior: Clip.none, alignment: Alignment.centerLeft, children: [
            Container(height: t, decoration: BoxDecoration(color: const Color(0x59FFFFFF), borderRadius: BorderRadius.circular(t))),
            Container(width: w * v, height: t, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(t))),
            Positioned(
              left: (w * v - r).clamp(0.0, w - 2 * r),
              child: Container(width: 2 * r, height: 2 * r, decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle, boxShadow: [BoxShadow(color: Colors.black38, blurRadius: 5)])),
            ),
          ]),
        ),
      );
    });
  }
}

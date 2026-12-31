import 'dart:async';

import 'package:flutter/material.dart';

// Chinnari నుంచి అదే banner deck

/// ఒక banner card: బొమ్మ, పేరు, చిన్న line, బటన్లు
class DeckItem {
  final ImageProvider? image;
  final String title, sub;
  final String? button; // null అయితే బటన్లు లేవు (video లేని బొమ్మ)
  final IconData icon, sideIcon;
  final Color sideColor;
  final double titleSize;
  final VoidCallback onTap;
  final VoidCallback? onSide; // కుడి చిన్న బటన్ — లేకపోతే అదే onTap
  const DeckItem({required this.image, required this.title, required this.sub, required this.onTap, this.button, this.icon = Icons.play_arrow_rounded, this.sideIcon = Icons.arrow_forward_rounded, this.sideColor = Colors.white, this.titleSize = 27, this.onSide});
}

/// పేర్చిన banners: ముందు పెద్ద card, కుడివైపు వెనుక రెండు cards అంచులు, ఎడమవైపు ముందటి card అంచు.
/// పక్కకి swipe చేస్తే ముందు card జరిగి, వెనుకది ముందుకు వస్తుంది.
class BannerDeck extends StatefulWidget {
  static const kW = 349 / 412; // screen వెడల్పులో card వెడల్పు
  static const kRatio = 442 / 349; // ఎత్తు / వెడల్పు
  final List<DeckItem> items;
  final Color bg; // page రంగు — వెనుక cards కింద ఇందులో కలిసిపోతాయి
  const BannerDeck({super.key, required this.items, required this.bg});
  static double heightOf(BuildContext context) => MediaQuery.of(context).size.width * kW * kRatio;
  @override
  State<BannerDeck> createState() => _BannerDeckState();
}

class _BannerDeckState extends State<BannerDeck> {
  static const _base = 1000;
  final _pc = PageController(initialPage: _base);

  DeckItem _at(int p) => widget.items[(p - _base) % widget.items.length];

  // banners లాగా తనంతట తానే — 4 సెకన్లకి ఒకసారి; వేలితో తాకితే మళ్ళీ మొదటి నుంచి లెక్క
  Timer? _auto;
  void _startAuto() {
    _auto?.cancel();
    _auto = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!mounted || widget.items.length < 2 || !_pc.hasClients) return;
      if (!(ModalRoute.of(context)?.isCurrent ?? true)) return; // వేరే page తెరిచి ఉంటే ఆగు
      _pc.nextPage(duration: const Duration(milliseconds: 650), curve: Curves.easeInOutCubic);
    });
  }

  @override
  void initState() {
    super.initState();
    _startAuto();
  }

  @override
  void dispose() {
    _auto?.cancel();
    _pc.dispose();
    super.dispose();
  }

  /// వెనుక cards (e = 1): మధ్య నుంచి మెల్లగా ముదురై, కింద background లో పూర్తిగా కలిసిపోతాయి. e = 0: మామూలుగా
  Widget _fade(double e, Widget child) {
    Color d(double a) => widget.bg.withOpacity(a * e);
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (r) => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Colors.white, Colors.white, Colors.white.withOpacity(1 - e), Colors.white.withOpacity(1 - e)],
        stops: const [0, .78, .99, 1],
      ).createShader(r),
      child: Stack(fit: StackFit.expand, children: [
        child,
        IgnorePointer(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(25 * MediaQuery.of(context).size.width / 412),
            child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [d(0), d(0), d(.3), d(.65), d(.85)], stops: const [0, .55, .75, .9, 1]))),
          ),
        ),
      ]),
    );
  }

  void _go(int d) {
    _startAuto();
    const t = Duration(milliseconds: 420);
    d > 0 ? _pc.nextPage(duration: t, curve: Curves.easeOutCubic) : _pc.previousPage(duration: t, curve: Curves.easeOutCubic);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.items.isEmpty) return const SizedBox.shrink();
    final w = MediaQuery.of(context).size.width;
    final k = w / 412;
    final cw = w * BannerDeck.kW, h = BannerDeck.heightOf(context);
    // స్థానాలు: -1 (ఎడమ అంచు), 0 (ముందు), 1, 2 (వెనుక), 3 (పూర్తిగా వెనుక) — కుడి అంచు, పైన gap, సైజు
    final rights = [8 * k, 366 * k, 383 * k, 399 * k, 399 * k];
    final tops = [0.0, 0.0, 12 * k, 23 * k, 30 * k];
    const scales = [1.0, 1.0, .948, .896, .86];
    double at(List<double> xs, double t) {
      final u = (t + 1).clamp(0.0, 4.0);
      final i = u.floor().clamp(0, 3);
      return xs[i] + (xs[i + 1] - xs[i]) * (u - i);
    }

    return SizedBox(
      height: h,
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned.fill(
          child: AnimatedBuilder(
            animation: _pc,
            builder: (_, __) {
              final v = (_pc.hasClients && _pc.position.haveDimensions) ? (_pc.page ?? _base.toDouble()) : _base.toDouble();
              final kids = <Widget>[];
              // వెనుక నుంచి ముందుకు గీస్తాం
              for (var p = v.floor() + 3; p >= v.floor() - 1; p--) {
                final t = p - v;
                if (t >= 3 || t <= -2) continue;
                if (widget.items.length < 2 && p != _base) continue; // ఒక్కటే banner అయితే వెనుక cards లేవు
                final sc = at(scales, t);
                // -1 దాటాక ఇంకా ఎడమకి పూర్తిగా బయటికి
                final right = t < -1 ? 8 * k + (t + 1) * 20 * k : at(rights, t);
                kids.add(Positioned(
                  key: ValueKey(p),
                  left: right - cw * sc,
                  top: at(tops, t),
                  width: cw,
                  height: h,
                  child: Transform.scale(
                    scale: sc,
                    alignment: Alignment.topLeft,
                    child: Opacity(
                      opacity: t > 2 ? (3 - t).clamp(0.0, 1.0) : 1,
                      // వెనుక cards: కింది భాగం background లో కలిసిపోతుంది, బటన్లు / పేరు కనిపించవు — ముందుకు వచ్చేకొద్దీ వస్తాయి
                      child: _fade(
                        t > 0 ? t.clamp(0.0, 1.0) : ((-t - .7) / .3).clamp(0.0, 1.0),
                        RepaintBoundary(child: _DeckCard(it: _at(p), radius: 25 * k, info: t > 0 ? (1 - t * 1.7).clamp(0.0, 1.0) : 1)),
                      ),
                    ),
                  ),
                ));
              }
              return Stack(clipBehavior: Clip.none, children: kids);
            },
          ),
        ),
        // swipe + tap కోసం కనిపించని పొర
        Positioned.fill(
          child: Listener(
            onPointerDown: (_) => _auto?.cancel(), // వేలు పెట్టి ఉన్నంతసేపు ఆగు
            onPointerUp: (_) => _startAuto(),
            onPointerCancel: (_) => _startAuto(),
            child: PageView.builder(
            controller: _pc,
            physics: widget.items.length < 2 ? const NeverScrollableScrollPhysics() : const PageScrollPhysics(parent: ClampingScrollPhysics()),
            itemBuilder: (_, p) => GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (d) {
                final x = d.localPosition.dx;
                if (widget.items.length > 1 && x < 12 * k) {
                  _go(-1);
                } else if (widget.items.length > 1 && x > 366 * k) {
                  _go(1);
                } else {
                  final it = _at(p), y = d.localPosition.dy;
                  // కుడి చిన్న బటన్ (♡) — దాని పని వేరు
                  final side = it.onSide != null && x > 366 * k - 14 - 50 && y > h - 13 - 50;
                  side ? it.onSide!() : it.onTap();
                }
              },
              child: const SizedBox.expand(),
            ),
          ),
          ),
        ),
      ]),
    );
  }
}

class _DeckCard extends StatelessWidget {
  final DeckItem it;
  final double radius;
  final double info; // పేరు, బటన్లు ఎంత కనిపించాలి (ముందు card = 1, వెనుకవి = 0)
  const _DeckCard({required this.it, required this.radius, this.info = 1});

  Widget _glass(Widget child, {double? width}) => SizedBox(
        width: width,
        height: 46,
        child: CustomPaint(painter: const _GlassPainter(), child: Center(child: child)),
      );

  @override
  Widget build(BuildContext context) {
    final img = it.image;
    final te = it.title.runes.any((c) => c >= 0x0C00 && c <= 0x0C7F);
    Widget pic() => Image(image: img!, fit: BoxFit.fitWidth, gaplessPlayback: true, filterQuality: FilterQuality.medium, errorBuilder: (_, __, ___) => const SizedBox.shrink());
    return Container(
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(radius), boxShadow: const [BoxShadow(color: Color(0x8C000000), blurRadius: 16, spreadRadius: -4, offset: Offset(5, 0))]),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: ColoredBox(
          color: Colors.black,
          child: Stack(fit: StackFit.expand, children: [
            if (img == null)
              const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(colors: [Color(0xFF233A6B), Color(0xFF0E1630)], begin: Alignment.topLeft, end: Alignment.bottomRight)))
            else
              // బొమ్మ వెడల్పు మొత్తం — పేరు పక్కల కట్ కాదు. card కంటే పొట్టి బొమ్మ (1000×1000, 1000×1080) అయితే
              // కింద అదే బొమ్మ తలకిందులుగా — fade లో అంచు కనిపించదు
              OverflowBox(
                alignment: Alignment.topCenter,
                minHeight: 0,
                maxHeight: double.infinity,
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [pic(), Transform.flip(flipY: true, child: pic())]),
              ),
            // Hotstar banner నుంచి కొలిచిన fade, అచ్చంగా అవే విలువలు: 32% దగ్గర మొదలై, 60% దగ్గర సగం; button వెనుక పూర్తి నలుపు కాదు, poster కొద్దిగా కనిపించాలి
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x00000000), Color(0x1A000000), Color(0x30000000), Color(0x4C000000), Color(0x6B000000), Color(0x82000000), Color(0x99000000), Color(0xB2000000), Color(0xBD000000), Color(0xC7000000), Color(0xCC000000), Color(0xDB000000)],
                  stops: [.32, .40, .45, .50, .55, .60, .65, .70, .76, .81, .88, 1],
                ),
              ),
            ),
            Positioned(
              left: 14,
              right: 14,
              bottom: 13,
              child: Opacity(
                opacity: info,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  if (it.title.isNotEmpty)
                    Text(it.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontFamily: te ? 'Ramabhadra' : null, color: Colors.white, fontSize: te ? it.titleSize - 4 : it.titleSize - 4, fontWeight: te ? FontWeight.w400 : FontWeight.w700, height: 1.35, shadows: const [Shadow(color: Colors.black54, blurRadius: 8)])),
                  const SizedBox(height: 3),
                  Text(it.sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xFFB9BDCB), fontSize: 13.5, fontWeight: FontWeight.w500, height: 1.4)),
                  const SizedBox(height: 12),
                  if (it.button != null)
                    Row(children: [
                      Expanded(
                        child: _glass(Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                          Icon(it.icon, color: Colors.white, size: 21),
                          const SizedBox(width: 9),
                          Text(it.button!, maxLines: 1, style: const TextStyle(color: Colors.white, fontSize: 15.5, fontWeight: FontWeight.w600)),
                        ])),
                      ),
                      const SizedBox(width: 9),
                      _glass(Icon(it.sideIcon, color: it.sideColor, size: 22), width: 46),
                    ]),
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Hotstar "Watch Now" box నుంచి కొలిచిన అద్దం: వెనుక poster కనిపిస్తూ, లోపల పైన ముదురు → కింద లేత;
/// అంచు పైన వెలుగుగా మొదలై కిందికి కలిసిపోతుంది — అందుకే poster లోపలే ఉన్నట్టు కనిపిస్తుంది
class _GlassPainter extends CustomPainter {
  const _GlassPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    LinearGradient g(List<Color> c) => LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: c);
    canvas.drawRRect(
      RRect.fromRectAndRadius(r.deflate(1), const Radius.circular(13)),
      Paint()..shader = g(const [Color(0x17FFFFFF), Color(0x26FFFFFF), Color(0x3AFFFFFF)]).createShader(r),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(r.deflate(.5), const Radius.circular(13.5)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..shader = g(const [Color(0x50FFFFFF), Color(0x3AFFFFFF), Color(0x29FFFFFF)]).createShader(r),
    );
  }

  @override
  bool shouldRepaint(_GlassPainter old) => false;
}

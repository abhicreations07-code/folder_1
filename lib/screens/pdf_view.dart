import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdfx/pdfx.dart';

import '../data.dart';
import '../ui.dart';

/// PDF ని reels లాగా — full screen, ఒక్కో page పక్కకి slide
class PdfViewer extends StatefulWidget {
  final String title;
  final String path;
  const PdfViewer({super.key, required this.title, required this.path});
  @override
  State<PdfViewer> createState() => _PdfViewerState();
}

class _PdfViewerState extends State<PdfViewer> {
  PdfDocument? _doc;
  int _n = 0, _i = 0;
  final _pc = PageController();
  final Map<int, Future<PdfPageImage?>> _cache = {};
  String? _err;

  @override
  void initState() {
    super.initState();
    _open();
  }

  Future<void> _open() async {
    try {
      final d = await PdfDocument.openFile(widget.path);
      if (!mounted) return;
      setState(() {
        _doc = d;
        _n = d.pagesCount;
      });
    } catch (e) {
      if (mounted) setState(() => _err = 'PDF తెరవడం కుదరలేదు');
    }
  }

  Future<PdfPageImage?> _page(int i) => _cache[i] ??= () async {
        final p = await _doc!.getPage(i + 1);
        final w = MediaQuery.of(context).size.width * MediaQuery.of(context).devicePixelRatio;
        final scale = (w / p.width).clamp(1.0, 4.0);
        final img = await p.render(width: p.width * scale, height: p.height * scale, format: PdfPageImageFormat.jpeg, backgroundColor: '#FFFFFF', quality: 92);
        await p.close();
        return img;
      }();

  @override
  void dispose() {
    _pc.dispose();
    _doc?.close();
    super.dispose();
  }

  void _go(int d) {
    final t = (_i + d).clamp(0, _n - 1);
    _pc.animateToPage(t, duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic);
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    final bottom = MediaQuery.of(context).padding.bottom;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(statusBarColor: Colors.transparent, statusBarIconBrightness: Brightness.light, systemNavigationBarColor: Colors.black),
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(children: [
          if (_err != null)
            Center(child: Text(_err!, style: const TextStyle(color: Colors.white70)))
          else if (_doc == null)
            const Center(child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5))
          else
            PageView.builder(
              controller: _pc,
              allowImplicitScrolling: true,
              itemCount: _n,
              onPageChanged: (i) {
                setState(() => _i = i);
                if (i + 1 < _n) _page(i + 1); // తర్వాతి page ముందే
              },
              itemBuilder: (_, i) => Padding(
                padding: EdgeInsets.fromLTRB(10, top + 58, 10, bottom + 86),
                child: FutureBuilder<PdfPageImage?>(
                  future: _page(i),
                  builder: (_, snap) {
                    final img = snap.data;
                    if (img == null) return const Center(child: CircularProgressIndicator(color: Colors.white54, strokeWidth: 2));
                    return InteractiveViewer(
                      maxScale: 4,
                      child: Center(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: Image.memory(img.bytes, fit: BoxFit.contain, gaplessPlayback: true),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          // పైన పేరు
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Container(
              padding: EdgeInsets.fromLTRB(4, top + 4, 14, 10),
              decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xE6000000), Color(0x00000000)])),
              child: Row(children: [
                IconButton(icon: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 26), onPressed: () => Navigator.maybePop(context)),
                Expanded(child: Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w600))),
              ]),
            ),
          ),
          // కింద page గీత + సంఖ్య
          if (_n > 0)
            Positioned(
              left: 18,
              right: 18,
              bottom: bottom + 18,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                LayoutBuilder(builder: (_, c) {
                  final f = _n <= 1 ? 1.0 : (_i + 1) / _n;
                  return Stack(children: [
                    Container(height: 4, decoration: BoxDecoration(color: const Color(0x40FFFFFF), borderRadius: BorderRadius.circular(3))),
                    AnimatedContainer(duration: const Duration(milliseconds: 250), width: c.maxWidth * f, height: 4, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(3))),
                  ]);
                }),
                const SizedBox(height: 8),
                Row(children: [
                  _nav(Icons.chevron_left_rounded, _i > 0 ? () => _go(-1) : null),
                  Expanded(child: Center(child: Text('${_i + 1} / $_n', style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600)))),
                  _nav(Icons.chevron_right_rounded, _i < _n - 1 ? () => _go(1) : null),
                ]),
              ]),
            ),
        ]),
      ),
    );
  }

  Widget _nav(IconData ic, VoidCallback? f) => Pressable(
        onTap: f ?? () {},
        child: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(shape: BoxShape.circle, color: f == null ? const Color(0x14FFFFFF) : const Color(0x33FFFFFF)),
          child: Icon(ic, color: f == null ? Colors.white24 : Colors.white, size: 26),
        ),
      );
}

/// PDF మొదటి page ని బొమ్మగా (thumbnail) + pages సంఖ్య — admin లో upload చేసినప్పుడు
Future<(String?, int)> pdfCover(String path) async {
  try {
    final d = await PdfDocument.openFile(path);
    final n = d.pagesCount;
    final p = await d.getPage(1);
    final w = 700.0;
    final img = await p.render(width: w, height: w * p.height / p.width, format: PdfPageImageFormat.jpeg, backgroundColor: '#FFFFFF', quality: 88);
    await p.close();
    await d.close();
    if (img == null) return (null, n);
    final f = File('${File(path).parent.path}/pdfcover_${DateTime.now().millisecondsSinceEpoch}.jpg');
    await f.writeAsBytes(img.bytes);
    return (f.path, n);
  } catch (_) {
    return (null, 0);
  }
}

/// Library box నొక్కితే: PDF ఉంటే PDF, లేకపోతే video
bool hasLibContent(Item it) => Store.I.pdf(it.key) != null || Store.I.media(it.key) != null;

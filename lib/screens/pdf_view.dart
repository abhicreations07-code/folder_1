import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdfx/pdfx.dart';

import '../data.dart';
import '../main.dart';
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

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    final bottom = MediaQuery.of(context).padding.bottom;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(statusBarColor: Colors.transparent, statusBarIconBrightness: Brightness.light, systemNavigationBarColor: Colors.black),
      child: Scaffold(
        backgroundColor: Colors.black,
        bottomNavigationBar: const BottomBar(), // reels లాగా కింద navigation bar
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
                padding: EdgeInsets.only(top: top), // పైన status bar కింద నుంచి, కింద navigation bar వరకు
                child: FutureBuilder<PdfPageImage?>(
                  future: _page(i),
                  builder: (_, snap) {
                    final img = snap.data;
                    if (img == null) return const Center(child: CircularProgressIndicator(color: Colors.white54, strokeWidth: 2));
                    return InteractiveViewer(
                      maxScale: 4,
                      child: LayoutBuilder(builder: (_, c) {
                        // video లాగా: page ఆకారం screen కి దగ్గరగా ఉంటే (9:16 PDF) screen మొత్తం నిండుతుంది, లేకపోతే పూర్తి page కనిపించేలా
                        final pageAsp = img.width! / img.height!;
                        final scrAsp = c.maxWidth / c.maxHeight;
                        final fill = (pageAsp / scrAsp - 1).abs() < .30;
                        return SizedBox.expand(child: Image.memory(img.bytes, fit: fill ? BoxFit.cover : BoxFit.contain, gaplessPlayback: true));
                      }),
                    );
                  },
                ),
              ),
            ),
          // పైన చిన్న back button మాత్రమే — page కి అడ్డు రాకుండా
          Positioned(
            top: top + 8,
            left: 10,
            child: Pressable(
              onTap: () => Navigator.maybePop(context),
              child: Container(
                width: 38,
                height: 38,
                decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0x59000000)),
                child: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 22),
              ),
            ),
          ),
        ]),
      ),
    );
  }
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

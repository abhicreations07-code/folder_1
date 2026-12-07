import 'dart:io';

import 'package:flutter/material.dart';

import '../data.dart';
import '../ui.dart';
import 'extras.dart';
import 'lists.dart';

/// Search — పైన వెతికే box, కింద రంగుల category tiles
class SearchTab extends StatefulWidget {
  const SearchTab({super.key});
  @override
  State<SearchTab> createState() => _SearchTabState();
}

class _Cat {
  final String name;
  final List<Color> colors;
  final String? asset; // section బొమ్మ
  final String? big; // class number
  final List<Pick> Function() picks;
  const _Cat(this.name, this.colors, this.picks, {this.asset, this.big});
}

class _SearchTabState extends State<SearchTab> {
  final _q = TextEditingController();
  final _f = FocusNode();
  bool _focus = false;

  @override
  void initState() {
    super.initState();
    _f.addListener(() => setState(() => _focus = _f.hasFocus));
    _q.addListener(() => setState(() {}));
    Store.I.addListener(_r);
  }

  void _r() => mounted ? setState(() {}) : null;

  @override
  void dispose() {
    Store.I.removeListener(_r);
    _q.dispose();
    _f.dispose();
    super.dispose();
  }

  List<Pick> get _all => [for (var c = 0; c <= 5; c++) ...classPicks(c)];

  List<Pick> _find(String q) {
    final t = q.trim().toLowerCase();
    if (t.isEmpty) return [];
    return _all.where((p) {
      final s = p.song;
      return s.title.toLowerCase().contains(t) ||
          s.subtitle.toLowerCase().contains(t) ||
          (kSecShort[p.sec] ?? '').toLowerCase().contains(t) ||
          clsName(p.cls).toLowerCase().contains(t);
    }).toList();
  }

  List<_Cat> get _cats => [
        _Cat('ప్రత్యేక పాటలు', const [Color(0xFFF3B23A), Color(0xFF9A4A10)], () => classPicks(0), big: '★'),
        _Cat('తెలుగు పాటలు', const [Color(0xFFE0457B), Color(0xFF7B1F7A)], () => [for (var c = 1; c <= 5; c++) ...picksOf(c, 'te')],
            asset: 'assets/icons/songs.png'),
        _Cat('Rhymes', const [Color(0xFF2F8BFF), Color(0xFF3B2DB8)], () => [for (var c = 1; c <= 5; c++) ...picksOf(c, 'en')],
            asset: 'assets/icons/rhymes.png'),
        _Cat('పద్యాలు', const [Color(0xFFFF9A3C), Color(0xFFB8321F)], () => [for (var c = 1; c <= 5; c++) ...picksOf(c, 'pa')],
            asset: 'assets/icons/padyalu.png'),
        _Cat('Class 1', const [Color(0xFF1FC8A0), Color(0xFF0B6B7A)], () => classPicks(1), big: '1'),
        _Cat('Class 2', const [Color(0xFF8E5CFF), Color(0xFF4A1F9E)], () => classPicks(2), big: '2'),
        _Cat('Class 3', const [Color(0xFFFF5E62), Color(0xFF9E1F3A)], () => classPicks(3), big: '3'),
        _Cat('Class 4', const [Color(0xFF34C3FF), Color(0xFF145A9E)], () => classPicks(4), big: '4'),
        _Cat('Class 5', const [Color(0xFFD4C21F), Color(0xFF8A5A0E)], () => classPicks(5), big: '5'),
      ];

  void _submit(String q) {
    Store.I.addSearch(q);
  }

  void _back() {
    _q.clear();
    _f.unfocus();
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    final q = _q.text;
    final searching = _focus || q.isNotEmpty;
    return ColoredBox(
        color: C.bg,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          // పైన "Search" పేరు — వెతుకుతున్నప్పుడు మెల్లగా దాగిపోతుంది
          AnimatedSize(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOut,
            child: SizedBox(
              height: searching ? top + 10 : null,
              child: searching
                  ? null
                  : Padding(
                      padding: EdgeInsets.fromLTRB(16, top + 12, 16, 10),
                      child: const Text('Search', style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w700)),
                    ),
            ),
          ),
          Padding(padding: const EdgeInsets.fromLTRB(14, 0, 14, 10), child: _field(searching)),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 240),
              child: q.trim().isNotEmpty
                  ? _results(q)
                  : (_focus ? _history() : _grid()),
            ),
          ),
        ]),
    );
  }

  Widget _field(bool searching) {
    return Container(
      height: 48,
      decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(24), border: Border.all(color: const Color(0x14FFFFFF))),
      child: Row(children: [
        const SizedBox(width: 4),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: searching
              ? IconButton(
                  key: const ValueKey('b'),
                  icon: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 22),
                  onPressed: _back,
                )
              : const Padding(
                  key: ValueKey('s'),
                  padding: EdgeInsets.symmetric(horizontal: 12),
                  child: Icon(Icons.search_rounded, color: C.sub, size: 22),
                ),
        ),
        Expanded(
          child: TextField(
            controller: _q,
            focusNode: _f,
            textInputAction: TextInputAction.search,
            onSubmitted: _submit,
            cursorColor: Colors.white,
            style: const TextStyle(color: Colors.white, fontSize: 15),
            decoration: const InputDecoration(
              isCollapsed: true,
              border: InputBorder.none,
              hintText: 'Songs, rhymes, padyalu',
              hintStyle: TextStyle(color: C.sub, fontSize: 14.5),
            ),
          ),
        ),
        if (_q.text.isNotEmpty)
          IconButton(icon: const Icon(Icons.close_rounded, color: C.sub, size: 20), onPressed: () => _q.clear())
        else
          const SizedBox(width: 14),
      ]),
    );
  }

  /// రంగుల tiles — 2 వరుసలుగా
  Widget _grid() {
    final cats = _cats;
    return GridView.builder(
      key: const ValueKey('grid'),
      physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: 1.75),
      itemCount: cats.length,
      itemBuilder: (_, i) => _tile(cats[i]),
    );
  }

  Widget _tile(_Cat c) {
    final picks = c.picks();
    String? img;
    for (final p in picks) {
      img ??= p.song.coverImage;
    }
    return Pressable(
      onTap: () => Navigator.push(context, slideRoute(PickListPage(title: c.name, picks: c.picks()))),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Stack(fit: StackFit.expand, children: [
          DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: c.colors))),
          if (img != null)
            Positioned(
              right: -10,
              top: -6,
              bottom: -6,
              width: 110,
              child: ShaderMask(
                shaderCallback: (r) => const LinearGradient(colors: [Color(0x00000000), Color(0xCC000000)]).createShader(r),
                blendMode: BlendMode.dstIn,
                child: Image.file(File(img), fit: BoxFit.cover, cacheWidth: 300),
              ),
            )
          else if (c.asset != null)
            Positioned(
              right: -8,
              bottom: -10,
              child: Transform.rotate(angle: .3, child: Opacity(opacity: .55, child: Image.asset(c.asset!, width: 82, height: 82))),
            )
          else if (c.big != null)
            Positioned(
              right: 8,
              bottom: -22,
              child: Text(c.big!, style: const TextStyle(color: Color(0x40FFFFFF), fontSize: 96, fontWeight: FontWeight.w900, height: 1)),
            ),
          Positioned(
            left: 12,
            bottom: 10,
            child: Text(c.name, style: const TextStyle(color: Colors.white, fontSize: 15.5, fontWeight: FontWeight.w700, shadows: [Shadow(color: Color(0x66000000), blurRadius: 6)])),
          ),
        ]),
      ),
    );
  }

  /// box నొక్కిన వెంటనే — ఇంతకుముందు వెతికినవి
  Widget _history() {
    final h = Store.I.searches;
    if (h.isEmpty) {
      return const Center(
        key: ValueKey('h0'),
        child: Text('Search by song name, class or section', style: TextStyle(color: C.sub, fontSize: 13.5)),
      );
    }
    return ListView(
      key: const ValueKey('h'),
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 6, 16, 6),
          child: Text('Search history', style: TextStyle(color: Color(0xFFD9DEE8), fontSize: 14, fontWeight: FontWeight.w600)),
        ),
        for (final s in h)
          InkWell(
            onTap: () {
              _q.text = s;
              _q.selection = TextSelection.collapsed(offset: s.length);
            },
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 6, 4),
              child: Row(children: [
                const Icon(Icons.history_rounded, color: C.sub, size: 20),
                const SizedBox(width: 14),
                Expanded(child: Text(s, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.text, fontSize: 14.5))),
                IconButton(icon: const Icon(Icons.close_rounded, color: C.sub, size: 18), onPressed: () => Store.I.removeSearch(s)),
                IconButton(
                  icon: const Icon(Icons.north_west_rounded, color: C.sub, size: 18),
                  onPressed: () {
                    _q.text = s;
                    _q.selection = TextSelection.collapsed(offset: s.length);
                  },
                ),
              ]),
            ),
          ),
      ],
    );
  }

  Widget _results(String q) {
    final r = _find(q);
    if (r.isEmpty) {
      return Center(
        key: const ValueKey('r0'),
        child: Text('No songs found for "$q"', style: const TextStyle(color: C.sub, fontSize: 13.5)),
      );
    }
    return ListView.builder(
      key: const ValueKey('r'),
      physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.only(top: 2, bottom: 24),
      itemCount: r.length,
      itemBuilder: (_, i) => SongRow(r[i], onTap: () {
        Store.I.addSearch(q);
        _f.unfocus();
        openPlayer(context, 'Search', r, i);
      }),
    );
  }
}

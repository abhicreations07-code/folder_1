import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'engine.dart';
import 'formats.dart';
import 'library.dart';
import 'models.dart';
import 'overs.dart';
import 'state.dart';
import 'ui.dart';

/// A ready slideshow style: everything the app chooses by itself.
class Look {
  final String id, name, sub, tune, filter, title;
  final List<Color> art;
  final List<String> trs; // transitions, used in turn
  final double secs; // for one photo
  final int trMs, fx, titleStyle, titleAnim, deco, decoColor;
  final double fxi;
  final List<String> fxs; // sounds for the transitions, in turn
  final String font;
  const Look(this.id, this.name, this.sub, this.tune, this.title, this.art, this.trs,
      {this.filter = '', this.secs = 3.4, this.trMs = 900, this.fx = 0, this.fxi = 0.6, this.titleStyle = 4, this.titleAnim = 25, this.deco = 3, this.decoColor = 0xFFFFC247, this.fxs = const ['whoosh1', 'whoosh3'], this.font = 'Ramabhadra'});
}

const looks = <Look>[
  Look('cinema', 'Cinematic', 'Slow and grand', 'gnapakam', 'మధుర జ్ఞాపకాలు', [Color(0xFF0B1B2B), Color(0xFFB7772C)], ['xlenspush', 'xfilmdissolve', 'burn', 'xbokehdissolve', 'xglowdissolve', 'flare'],
      filter: 'teal', secs: 4.2, trMs: 1200, fx: 36, fxi: 0.7, deco: 2, fxs: ['whoosh3', 'riser', 'whoosh3', 'boom'], font: 'NotoSerifTelugu'),
  Look('wedding', 'Wedding', 'Gold and petals', 'kalyanam', 'మా పెళ్లి వేడుక', [Color(0xFF7A0A18), Color(0xFFFFC247)], ['xkolam', 'xpetalgust', 'xgoldenhour', 'heart', 'xskylanterns', 'xbloomdissolve'],
      filter: 'golden', secs: 3.8, trMs: 1200, fx: 30, fxi: 0.75, fxs: ['shimmer', 'whoosh1', 'sparkle']),
  Look('birthday', 'Birthday', 'Balloons, confetti', 'birthday', 'పుట్టినరోజు శుభాకాంక్షలు', [Color(0xFFB12A8E), Color(0xFFFFB13B)], ['xchampagne', 'star', 'xzoominout', 'cube', 'xsparkler', 'bounce'],
      filter: 'vivid', secs: 2.9, trMs: 800, fx: 26, fxi: 0.9, titleStyle: 5, titleAnim: 26, deco: 4, fxs: ['pop', 'sparkle', 'whoosh2'], font: 'BalooTammudu2'),
  Look('festival', 'Festival', 'Marigold and lights', 'pandaga', 'పండుగ శుభాకాంక్షలు', [Color(0xFFD9480F), Color(0xFFFFD43B)], ['xkolam', 'xskylanterns', 'xsparkcurtain', 'xflowerwipe', 'xcurtains', 'xblossom'],
      filter: 'vivid', secs: 2.9, trMs: 1000, fx: 42, fxi: 0.85, titleAnim: 22, deco: 6, fxs: ['bell', 'whoosh1', 'sparkle'], font: 'Ramaraja'),
  Look('love', 'Love story', 'Hearts, soft light', 'prema', 'మన ప్రేమ కథ', [Color(0xFF8E1540), Color(0xFFFF8FB1)], ['heart', 'xbokehdissolve', 'xpetalgust', 'xglintdissolve', 'dzoom', 'xwatercolordissolve'],
      filter: 'rose', secs: 4.0, trMs: 1200, fx: 25, fxi: 0.6, titleStyle: 7, titleAnim: 24, deco: 1, decoColor: 0xFFFF4FA0, fxs: ['shimmer', 'whoosh3'], font: 'Sirivennela'),
  Look('travel', 'Travel', 'Fast and fresh', 'santosham', 'మా విహారయాత్ర', [Color(0xFF0B6E8A), Color(0xFF7CE0C3)], ['whipL', 'xwarpspeed', 'whipU', 'spin', 'xslashsplit', 'whipR'],
      filter: 'clear', secs: 2.4, trMs: 600, titleStyle: 1, titleAnim: 21, deco: 2, decoColor: 0xFF35B6FF, fxs: ['whoosh2', 'whoosh1', 'shutter'], font: 'AnekTelugu'),
  Look('action', 'Beat', 'Hits on every cut', 'party', 'సందడే సందడి', [Color(0xFF1B0F3B), Color(0xFFFF2E93)], ['xkicksnare', 'xcamerashake', 'glitch1', 'xlightningflash', 'xzoominout', 'xsnap'],
      filter: 'movie', secs: 1.9, trMs: 500, fx: 6, fxi: 0.45, titleStyle: 8, titleAnim: 30, deco: 2, decoColor: 0xFF22D3FF, fxs: ['hit', 'whoosh2', 'glitch'], font: 'Dhurjati'),
  Look('devotion', 'Devotional', 'Bells and rays', 'gudi', 'దైవ దర్శనం', [Color(0xFF7C2D12), Color(0xFFFFE08A)], ['rays', 'xgoldenhour', 'xkolam', 'xglowdissolve', 'fade'],
      filter: 'golden', secs: 4.6, trMs: 1300, fx: 40, fxi: 0.55, titleAnim: 23, deco: 6, fxs: ['bell', 'shimmer'], font: 'SreeKrushna'),
  Look('memory', 'Old memories', 'Film look', 'manasu', 'ఆ రోజులు', [Color(0xFF3B2A1A), Color(0xFFD9B98A)], ['xfilmstrip', 'xphotodevelop', 'page', 'xbookflip', 'burn'],
      filter: 'retro', secs: 3.8, trMs: 1000, fx: 18, fxi: 0.35, titleStyle: 0, titleAnim: 20, deco: 0, fxs: ['page', 'shutter'], font: 'Gurajada'),
  Look('business', 'Business', 'Clean, for a shop', 'deepavali', 'మా సేవలు', [Color(0xFF0F172A), Color(0xFF6C7BFF)], ['xdirectionaleased', 'xstickysplit', 'xreededglass', 'xechoslide', 'xfacetedglass'],
      filter: 'clear', secs: 3.0, trMs: 800, titleStyle: 6, titleAnim: 28, deco: 1, decoColor: 0xFF6C5BFF, fxs: ['whoosh1', 'whoosh2'], font: 'HindGuntur-Bold'),
  Look('kids', 'Kids', 'Bubbles and fun', 'birthday', 'చిట్టి చిన్నారి', [Color(0xFF2BAAE2), Color(0xFFFFE14D)], ['xgooeywipe', 'bounce', 'drop', 'xliquidfill', 'star', 'circle'],
      filter: 'soft', secs: 2.8, trMs: 800, fx: 31, fxi: 0.8, titleStyle: 5, titleAnim: 22, deco: 4, fxs: ['pop', 'sparkle'], font: 'RaviPrakash'),
  Look('village', 'Village', 'Folk beat', 'palle', 'మన పల్లె', [Color(0xFF14532D), Color(0xFFE9C46A)], ['xpetalgust', 'xcurtainrise', 'page', 'xfoldx', 'xtidalbands', 'swap'],
      filter: 'nature', secs: 2.8, trMs: 900, fx: 36, fxi: 0.6, titleAnim: 21, deco: 3, fxs: ['whoosh1', 'page'], font: 'Mandali'),
];

String _tr(String id, int i) => id == 'xfoldx' ? 'xpaperfold' : id;

/// Builds the whole slideshow: cover, photos with movement, transitions, their sounds, texts, logo, music.
Future<Project> makeSlides({required List<Map> media, required Look look, required String ratio, String title = '', String line = '', String ending = '', Map? logo, Map? song, double? secs}) async {
  final p = Project(name: title.trim().isEmpty ? look.name : title.trim().replaceAll('\n', ' '))..ratio = ratio;
  final each = ((secs ?? look.secs) * 1000).round();
  final cover = title.trim().isNotEmpty || line.trim().isNotEmpty;
  final covMs = cover ? math.max(3800, each) : 0;

  Shot shot(Map m, int i, int ms) {
    final c = Shot.fromJson({...m, 'id': newId()});
    if (c.image) {
      c.inMs = 0;
      c.outMs = ms;
    } else {
      c.outMs = math.min(c.srcMs, math.max(ms, 1500) * 2);
    }
    // photos that nearly match the screen fill it, others keep a soft background
    final k = (c.w / math.max(1, c.h)) / p.aspect;
    c.fit = k > 0.62 && k < 1.6 ? 'fill' : 'fit';
    c.bg = 1;
    c.move = c.image ? const [1, 3, 2, 4, 5, 1, 6, 2][i % 8] : 0;
    c.filter = look.filter;
    c.fi = 0.7;
    c.fx = look.fx;
    c.fxi = look.fxi;
    return c;
  }

  if (cover) {
    final c = shot(media.first, 0, covMs)
      ..move = 1
      ..ain = 1
      ..aind = 0.8;
    c.adj[0] = -0.22;
    c.adj[9] = 0.6;
    p.clips.add(c);
  }
  for (var i = 0; i < media.length; i++) {
    final c = shot(media[i], i + 1, each);
    if (p.clips.isNotEmpty) {
      c.tr = _tr(look.trs[i % look.trs.length], i);
      c.trMs = math.min(look.trMs, (each * 0.6).round());
    }
    p.clips.add(c);
  }
  if (ending.trim().isNotEmpty) {
    final c = shot(media.last, 1, math.max(3600, each))
      ..move = 2
      ..tr = look.trs.first
      ..trMs = look.trMs
      ..aout = 1
      ..aoutd = 1.0;
    c.adj[0] = -0.25;
    c.adj[9] = 0.6;
    p.clips.add(c);
  } else {
    p.clips.last
      ..aout = 1
      ..aoutd = 0.9;
  }
  final total = p.durMs;

  Over text(String s, double y, double scale, int from, int to, {bool main = true}) {
    final o = Over.fromJson({'text': s.trim(), 'y': y, 'font': look.font, 'startMs': from, 'endMs': to});
    applyStyle(o, textStyles[main ? look.titleStyle : 0]);
    // long titles get smaller so they never leave the screen
    final longest = s.trim().split('\n').map((x) => x.characters.length).fold(1, math.max);
    o.scale = (scale * math.min(1.0, 13 / longest)).clamp(0.45, 2.2);
    o.ain = main ? look.titleAnim : 24;
    o.aout = 1;
    if (main) {
      o.deco = look.deco;
      o.decoColor = look.decoColor;
      o.loop = look.titleStyle == 4 ? 7 : 0;
    }
    return o;
  }

  final wide = p.aspect > 1.2 ? 0.62 : 1.0;
  if (title.trim().isNotEmpty) p.overs.add(text(title, line.trim().isEmpty ? 0.5 : 0.45, 1.75 * wide, 350, covMs - 100));
  if (line.trim().isNotEmpty) p.overs.add(text(line, title.trim().isEmpty ? 0.5 : (p.aspect > 1.2 ? 0.66 : 0.58), 0.80 * wide, title.trim().isEmpty ? 350 : 1200, covMs - 100, main: false));
  if (ending.trim().isNotEmpty) p.overs.add(text(ending, 0.5, 1.4 * wide, total - p.clips.last.durMs + look.trMs, total - 200));
  if (logo != null) {
    final a = (logo['w'] as num) / math.max(1, logo['h'] as num);
    final corner = Over.fromJson({'kind': 'photo', 'uri': logo['uri'], 'aspect': a, 'shadow': false, 'startMs': covMs, 'endMs': total, 'ain': 1, 'aout': 1});
    // the same area for wide and tall logos
    double size(double part) => part * math.sqrt(a) * 2 * (p.aspect > 1.2 ? 0.6 : 1);
    corner
      ..scale = size(0.15)
      ..x = 1 - corner.scale * 0.25 - 0.035
      ..y = 0.035 + corner.scale * 0.25 / a * p.aspect;
    if (covMs < total) p.overs.add(corner);
    if (cover) {
      p.overs.add(Over.fromJson({...corner.toJson(), 'id': newId(), 'startMs': 200, 'endMs': covMs, 'x': 0.5, 'y': p.aspect > 1.2 ? 0.20 : 0.24, 'scale': size(0.25), 'ain': 2}));
    }
  }
  // music, again and again until the end
  final m = song ?? await Library.tune(look.tune);
  final from = (m['inMs'] as num?)?.toInt() ?? 0, to = (m['outMs'] as num?)?.toInt() ?? (m['srcMs'] as num).toInt();
  for (var at = 0; at < total - 1200;) {
    final n = math.min(to - from, total - at);
    p.audio.add(Audio.fromJson({'uri': m['uri'], 'name': m['name'], 'srcMs': m['srcMs'], 'startMs': at, 'inMs': from, 'outMs': from + n, 'volume': 0.9, 'fadeIn': at == 0 ? 300 : 0, 'fadeOut': at + n >= total - 5 ? math.min(2200, n ~/ 2) : 0}));
    at += n;
    if (n < 1000) break;
  }
  // a sound on every transition, started a little early so its loudest moment falls on the change
  if (cover) {
    p.audio.add(await _sound('boom', 300, 0.55));
  }
  for (var i = 1; i < p.clips.length; i++) {
    if (p.clips[i].tr.isEmpty) continue;
    final id = look.fxs[(i - 1) % look.fxs.length];
    final lead = const {'riser': 2150, 'hit': 460, 'whoosh1': 330, 'whoosh2': 180, 'whoosh3': 560, 'shimmer': 300}[id] ?? 0;
    p.audio.add(await _sound(id, p.startOf(i) + p.clips[i].trMs ~/ 3 - lead, id == 'bell' || id == 'boom' ? 0.4 : 0.5));
  }
  return p;
}

Future<Audio> _sound(String id, int at, double v) async {
  final m = await Library.tune(id);
  return Audio.fromJson({'uri': m['uri'], 'name': m['name'], 'srcMs': m['srcMs'], 'startMs': math.max(0, at), 'inMs': 0, 'outMs': m['srcMs'], 'volume': v, 'kind': 'sfx'});
}

// ---------------------------------------------------------------- pages

InputDecoration _dec(String t, String hint, IconData i) => InputDecoration(
      labelText: t,
      hintText: hint,
      hintStyle: const TextStyle(color: Color(0xFF666D7C)),
      prefixIcon: Icon(i, color: K.gold),
      filled: true,
      fillColor: K.panel,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
    );

Widget _field(TextEditingController c, String t, String hint, IconData i, {int lines = 1}) =>
    Padding(padding: const EdgeInsets.only(bottom: 10), child: TextField(controller: c, minLines: 1, maxLines: lines, decoration: _dec(t, hint, i)));

Widget _head(String s) => Padding(padding: const EdgeInsets.fromLTRB(2, 14, 0, 10), child: Text(s, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)));

/// A row that shows what was chosen, with a change button.
Widget _pickRow(IconData i, String t, String sub, VoidCallback tap, {VoidCallback? clear}) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: K.panel,
        borderRadius: BorderRadius.circular(14),
        child: ListTile(
          onTap: tap,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          leading: Icon(i, color: K.gold),
          title: Text(t, style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: K.dim)),
          trailing: clear == null ? const Icon(Icons.chevron_right_rounded) : IconButton(onPressed: clear, icon: const Icon(Icons.close_rounded), tooltip: 'Remove'),
        ),
      ),
    );

class _Shots extends StatelessWidget {
  final List<Map> l;
  final VoidCallback add;
  final void Function(int) remove;
  final void Function(int, int) move;
  const _Shots(this.l, this.add, this.remove, this.move);
  @override
  Widget build(BuildContext context) => SizedBox(
        height: 104,
        child: Row(children: [
          Semantics(
            button: true,
            label: 'Add photos',
            child: GestureDetector(
              onTap: add,
              child: Container(
                width: 82,
                height: 96,
                margin: const EdgeInsets.only(right: 8),
                decoration: BoxDecoration(color: K.gold, borderRadius: BorderRadius.circular(14)),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [const Icon(Icons.add_photo_alternate_rounded, color: K.ink, size: 30), const SizedBox(height: 4), Text(l.isEmpty ? 'Photos' : 'Add more', style: const TextStyle(color: K.ink, fontSize: 12, fontWeight: FontWeight.w700))]),
              ),
            ),
          ),
          Expanded(
            child: l.isEmpty
                ? const Align(alignment: Alignment.centerLeft, child: Text('Choose as many photos and videos as you like.', style: TextStyle(color: K.dim)))
                : ReorderableListView.builder(
                    scrollDirection: Axis.horizontal,
                    buildDefaultDragHandles: true,
                    proxyDecorator: (c, _, __) => Material(color: Colors.transparent, child: c),
                    itemCount: l.length,
                    onReorder: move,
                    itemBuilder: (_, i) => Stack(key: ValueKey('${l[i]['uri']}$i'), children: [
                      Container(
                        width: 78,
                        height: 96,
                        margin: const EdgeInsets.only(right: 7),
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(color: K.card, borderRadius: BorderRadius.circular(12)),
                        child: ListenableBuilder(
                          listenable: Thumbs.changed,
                          builder: (_, __) {
                            final im = Thumbs.get(l[i]['uri'], l[i]['type'] == 'image', 0);
                            return im == null ? const SizedBox() : RawImage(image: im, fit: BoxFit.cover);
                          },
                        ),
                      ),
                      Positioned(
                        right: 5,
                        top: -2,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => remove(i),
                          child: const Padding(padding: EdgeInsets.all(6), child: CircleAvatar(radius: 10, backgroundColor: Color(0xCC000000), child: Icon(Icons.close_rounded, size: 14, color: Colors.white, semanticLabel: 'Remove'))),
                        ),
                      ),
                    ]),
                  ),
          ),
        ]),
      );
}

class SlidesPage extends StatefulWidget {
  final String look;
  const SlidesPage({super.key, this.look = 'cinema'});
  @override
  State<SlidesPage> createState() => SlidesPageState();
}

class SlidesPageState extends State<SlidesPage> {
  final media = <Map>[];
  late Look look = looks.firstWhere((l) => l.id == widget.look);
  late final title = TextEditingController(text: look.title);
  final line = TextEditingController(), ending = TextEditingController();
  Map? logo, song;
  double? secs;
  Fmt fmt = formats[1];
  bool busy = false;

  Future<void> _add() async {
    final l = await Engine.pick('media');
    if (mounted) setState(() => media.addAll(l));
  }

  Future<void> make() async {
    if (media.isEmpty) {
      await _add();
      if (media.isEmpty) return;
    }
    if (!mounted) return;
    setState(() => busy = true);
    final p = await makeSlides(media: media, look: look, ratio: fmt.ratio, title: title.text, line: line.text, ending: ending.text, logo: logo, song: song, secs: secs);
    Store.save(p);
    if (mounted) Navigator.of(context).pop(p);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(backgroundColor: K.bg, title: const Text('Photo slideshow', style: TextStyle(fontWeight: FontWeight.w600))),
        body: SafeArea(
          child: Column(children: [
            Expanded(
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 6, 16, 10), children: [
                _Shots(media, _add, (i) => setState(() => media.removeAt(i)), (a, b) => setState(() => media.insert(b > a ? b - 1 : b, media.removeAt(a)))),
                if (media.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text('${media.length} chosen. Hold one to move it.', style: const TextStyle(color: K.dim, fontSize: 12.5))),
                _head('Style'),
                SizedBox(
                  height: 158,
                  child: ListView(scrollDirection: Axis.horizontal, children: [
                    for (final l in looks)
                      GestureDetector(
                        onTap: () => setState(() {
                          if (title.text.trim().isEmpty || looks.any((x) => x.title == title.text)) title.text = l.title;
                          look = l;
                          secs = null;
                        }),
                        child: LookCard(l, l == look),
                      ),
                  ]),
                ),
                _head('Text on the cover'),
                _field(title, 'Title', look.title, Icons.title_rounded, lines: 2),
                _field(line, 'Small line below (optional)', '24 డిసెంబర్ 2026', Icons.short_text_rounded, lines: 2),
                _field(ending, 'Last message (optional)', 'ధన్యవాదాలు', Icons.favorite_border_rounded, lines: 2),
                _pickRow(Icons.branding_watermark_rounded, 'Logo', logo == null ? 'PNG or JPG (optional)' : '${logo!['name']}', () async {
                  final l = await Engine.pick('photo');
                  if (l.isNotEmpty && mounted) setState(() => logo = l.first);
                }, clear: logo == null ? null : () => setState(() => logo = null)),
                _head('Music'),
                _pickRow(Icons.music_note_rounded, song == null ? 'Matches the style' : '${song!['name']}', 'Tap to choose or upload another', () async {
                  final l = await Navigator.of(context).push<List<Map>>(MaterialPageRoute(builder: (_) => const MusicPage()));
                  if (l != null && l.isNotEmpty && mounted) setState(() => song = l.first);
                }, clear: song == null ? null : () => setState(() => song = null)),
                _head('Time and size'),
                Bar('One photo', secs ?? look.secs, 1, 8, '${(secs ?? look.secs).toStringAsFixed(1)}s', onStart: () {}, onEnd: () {}, onChanged: (v) => setState(() => secs = (v * 10).round() / 10)),
                const SizedBox(height: 6),
                SizedBox(
                  height: 40,
                  child: ListView(scrollDirection: Axis.horizontal, children: [
                    for (final f in formats.where((f) => const {'Reels', 'YouTube', 'Instagram post', 'Instagram feed'}.contains(f.name))) Pill(f.name, fmt.name == f.name, () => setState(() => fmt = f)),
                    Pill(fmt.name == 'Custom' ? fmt.ratio.replaceAll('x', ' × ') : 'Custom', fmt.name == 'Custom', () async {
                      final v = await askSize(context, fmt.ratio);
                      if (v != null) setState(() => fmt = Fmt('Custom', '', '${v.$1}x${v.$2}', v.$1, v.$2));
                    }),
                  ]),
                ),
              ]),
            ),
            _go(busy ? 'Making it…' : (media.isEmpty ? 'Choose photos' : 'Make video'), busy ? null : make),
          ]),
        ),
      );
}

Widget _go(String t, VoidCallback? tap) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
      child: SizedBox(
        width: double.infinity,
        height: 56,
        child: FilledButton(
          onPressed: tap,
          style: FilledButton.styleFrom(backgroundColor: K.gold, foregroundColor: K.ink, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
          child: Text(t, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        ),
      ),
    );

/// A small moving picture of a style: its first transition, its colours and its title font.
class LookCard extends StatelessWidget {
  final Look l;
  final bool on;
  const LookCard(this.l, this.on, {super.key});
  @override
  Widget build(BuildContext context) => Container(
        width: 116,
        margin: const EdgeInsets.only(right: 10),
        foregroundDecoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: on ? K.gold : Colors.transparent, width: 2.5)),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: l.art)),
        clipBehavior: Clip.antiAlias,
        child: Stack(fit: StackFit.expand, children: [
          Image.asset('assets/th/t_${l.trs.first}.webp', fit: BoxFit.cover, color: l.art.last.withValues(alpha: 0.25), colorBlendMode: BlendMode.softLight, gaplessPlayback: true),
          DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [l.art.first.withValues(alpha: 0.15), l.art.first.withValues(alpha: 0.95)]))),
          Padding(
            padding: const EdgeInsets.all(10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.end, children: [
              Text(l.title, maxLines: 2, style: TextStyle(fontFamily: l.font, fontSize: 15, height: 1.2, color: l.art.last, shadows: const [Shadow(blurRadius: 6)])),
              const SizedBox(height: 5),
              Text(l.name, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
              Text(l.sub, maxLines: 1, style: const TextStyle(fontSize: 10.5, color: Color(0xCCFFFFFF))),
            ]),
          ),
        ]),
      );
}

// ---------------------------------------------------------------- invitations

class Invite {
  final String id, name, tune;
  final List<String> bgs;
  final bool dark; // light letters
  final List<(String, String, IconData)> ask; // label, example, icon
  final int fx;
  const Invite(this.id, this.name, this.tune, this.bgs, this.ask, this.fx, {this.dark = true});
}

const invites = <Invite>[
  Invite('wedding', 'Wedding', 'pelli', ['wed1', 'wed2', 'wed4', 'wed3'], [
    ('Blessing on top', 'శ్రీరస్తు  శుభమస్తు  అవిఘ్నమస్తు', Icons.temple_hindu_rounded), ('Bride', 'చి.ల.సౌ. సీత', Icons.woman_rounded), ('Groom', 'చి. రాము', Icons.man_rounded),
    ('Date and time', '24 ఫిబ్రవరి 2027, బుధవారం\nఉదయం 10:15 గంటలకు', Icons.event_rounded), ('Place', 'శ్రీ వెంకటేశ్వర కళ్యాణ మండపం', Icons.place_rounded), ('From', 'ఇట్లు\nబంధుమిత్రులు', Icons.groups_rounded),
  ], 42),
  Invite('birthday', 'Birthday', 'birthday', ['bday1', 'bday2'], [
    ('Line on top', 'పుట్టినరోజు ఆహ్వానం', Icons.cake_rounded), ('Name', 'చి. ఆద్య', Icons.child_care_rounded), ('Which birthday', '1వ పుట్టినరోజు', Icons.looks_one_rounded),
    ('Date and time', '24 డిసెంబర్ 2026\nసాయంత్రం 6:00 గంటలకు', Icons.event_rounded), ('Place', 'మా స్వగృహం', Icons.place_rounded), ('From', 'మీ రాక కోసం ఎదురుచూస్తూ\nఅమ్మ, నాన్న', Icons.groups_rounded),
  ], 26),
  Invite('home', 'Housewarming', 'gudi', ['home1', 'home2'], [
    ('Blessing on top', 'శ్రీ గణేశాయ నమః', Icons.temple_hindu_rounded), ('Heading', 'గృహప్రవేశ ఆహ్వానం', Icons.home_rounded), ('Family', 'శ్రీ రాము, సీత దంపతులు', Icons.groups_rounded),
    ('Date and time', '10 జనవరి 2027, ఆదివారం\nఉదయం 7:30 గంటలకు', Icons.event_rounded), ('Address', 'ఇంటి నం. 1-23, మెయిన్ రోడ్', Icons.place_rounded), ('From', 'సకుటుంబ సపరివారంగా\nవిచ్చేయండి', Icons.favorite_rounded),
  ], 42),
];

/// Three or four scenes: blessing and names, photos, date and place, closing.
Future<Project> makeInvite({required Invite v, required String bg, required List<String> say, List<Map> photos = const [], Map? template, Map? song}) async {
  final p = Project(name: '${v.name} invitation')..ratio = '9:16';
  final light = bg == 'wed3' || bg == 'home2';
  final gold = Map.of(textStyles[4]), plain = {'color': light ? 0xFF5A1010 : 0xFFFFFFFF, 'shadow': !light};
  if (light) gold.addAll({'color': 0xFFB3261E, 'color2': 0xFF6E0F14, 'stroke': 0.0});
  Map back() => template ?? {};
  final b = template == null ? {'uri': await Library.file('assets/bg/$bg.jpg'), 'type': 'image', 'mime': 'image/jpeg', 'name': bg, 'srcMs': 4000, 'w': 1080, 'h': 1920, 'hasAudio': false} : back();
  if (template != null) p.sizeFrom(template);

  void scene(int ms, {String tr = '', int move = 1}) {
    final c = Shot.fromJson({...b, 'id': newId(), 'fit': 'fill'});
    if (c.image) {
      c.inMs = 0;
      c.outMs = ms;
      c.move = move;
    } else {
      c.outMs = math.min(c.srcMs, ms);
      c.mute = song != null;
    }
    if (p.clips.isNotEmpty) {
      c.tr = tr;
      c.trMs = 1200;
    }
    if (template == null) {
      c.fx = v.fx;
      c.fxi = 0.75;
    }
    p.clips.add(c);
  }

  void put(String s, double y, double scale, int from, int to, Map<String, dynamic> st, int anim, {String font = 'Ramabhadra', int deco = 0, int loop = 0}) {
    if (s.trim().isEmpty) return;
    final longest = s.trim().split('\n').map((x) => x.characters.length).fold(1, math.max);
    final o = Over.fromJson({'text': s.trim(), 'y': y, 'font': font, 'startMs': from, 'endMs': to, 'ain': anim, 'aout': 1, 'deco': deco, 'loop': loop});
    applyStyle(o, st);
    o.scale = (scale * math.min(1.0, 15 / longest)).clamp(0.42, 2.0);
    p.overs.add(o);
  }

  if (template != null && template['type'] == 'video') {
    // the uploaded video is kept as it is, with the texts spread over it
    scene((template['srcMs'] as num).toInt());
    final d = p.durMs, part = d ~/ 3;
    put(say[0], 0.20, 0.7, 300, part, plain, 24, font: 'Mandali');
    put(say[1], 0.42, 1.5, 700, part, gold, 25, loop: 7, deco: 3);
    put(say[2], 0.58, 1.5, 1100, part, gold, 25, loop: 7);
    put(say[3], 0.42, 1.0, part + 200, part * 2, plain, 23);
    put(say[4], 0.58, 1.0, part + 600, part * 2, gold, 23);
    put(say[5], 0.5, 1.1, part * 2 + 200, d - 200, gold, 21, loop: 7);
  } else {
    scene(5200);
    put(say[0], 0.20, 0.72, 300, 5000, plain, 24, font: 'Mandali');
    final wed = v.id == 'wedding';
    put(say[1], wed ? 0.38 : 0.42, wed ? 1.55 : 1.7, 800, 5000, gold, 25, loop: 7, deco: 3);
    if (wed) put('❤', 0.49, 0.8, 1500, 5000, {'color': 0xFFFF4F6D, 'glow': 0xFFFF2E60}, 2);
    put(say[2], wed ? 0.60 : 0.58, wed ? 1.55 : 1.05, 1300, 5000, wed ? gold : plain, wed ? 25 : 21, loop: wed ? 7 : 0);
    const trs = ['xkolam', 'xpetalgust', 'xcurtains', 'xskylanterns', 'xgoldenhour', 'xflowerwipe'];
    for (var i = 0; i < photos.length; i++) {
      final at = p.durMs;
      scene(3600, tr: trs[i % trs.length], move: i.isEven ? 2 : 1);
      final m = photos[i], a = (m['w'] as num) / math.max(1, m['h'] as num);
      // photo as a framed card, as large as fits
      final wFrac = math.min(0.78, 0.56 * a / p.aspect);
      p.overs.add(Over.fromJson({'kind': 'photo', 'uri': m['uri'], 'aspect': a, 'shadow': false, 'x': 0.5, 'y': 0.5, 'scale': wFrac / 0.5, 'frame': 1, 'startMs': at + 250, 'endMs': at + 3600, 'ain': i.isEven ? 5 : 3, 'aout': 1, 'loop': 3}));
    }
    var at = p.durMs;
    scene(5200, tr: trs[photos.length % trs.length]);
    put(say[3], 0.36, 1.0, at + 700, at + 5000, plain, 23);
    put(say[4], 0.56, 1.15, at + 1400, at + 5000, gold, 25, loop: 7, deco: 1);
    at = p.durMs;
    scene(4200, tr: trs[(photos.length + 1) % trs.length], move: 2);
    put(say[5], 0.48, 1.2, at + 600, at + 4000, gold, 21, loop: 7, deco: 3);
  }
  p.clips.last
    ..aout = 1
    ..aoutd = 0.8;
  if (template == null || template['type'] != 'video' || song != null || template['hasAudio'] != true) {
    final m = song ?? await Library.tune(v.tune);
    final from = (m['inMs'] as num?)?.toInt() ?? 0, to = (m['outMs'] as num?)?.toInt() ?? (m['srcMs'] as num).toInt(), total = p.durMs;
    for (var at = 0; at < total - 1000;) {
      final n = math.min(to - from, total - at);
      p.audio.add(Audio.fromJson({'uri': m['uri'], 'name': m['name'], 'srcMs': m['srcMs'], 'startMs': at, 'inMs': from, 'outMs': from + n, 'fadeOut': at + n >= total - 5 ? math.min(2000, n ~/ 2) : 0}));
      at += n;
      if (n < 1000) break;
    }
    for (var i = 1; i < p.clips.length; i++) {
      p.audio.add(await _sound('shimmer', p.startOf(i), 0.45));
    }
  }
  return p;
}

class InvitePage extends StatefulWidget {
  final String kind;
  const InvitePage({super.key, this.kind = 'wedding'});
  @override
  State<InvitePage> createState() => _InvitePageState();
}

class _InvitePageState extends State<InvitePage> {
  late Invite v = invites.firstWhere((x) => x.id == widget.kind);
  late String bg = v.bgs.first;
  late var say = [for (final a in v.ask) TextEditingController(text: a.$2)];
  final photos = <Map>[];
  Map? template, song;
  bool busy = false;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(backgroundColor: K.bg, title: Text('${v.name} invitation', style: const TextStyle(fontWeight: FontWeight.w600))),
        body: SafeArea(
          child: Column(children: [
            Expanded(
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 6, 16, 10), children: [
                SizedBox(
                  height: 40,
                  child: ListView(scrollDirection: Axis.horizontal, children: [
                    for (final x in invites)
                      Pill(x.name, x == v, () => setState(() {
                            v = x;
                            bg = x.bgs.first;
                            say = [for (final a in x.ask) TextEditingController(text: a.$2)];
                          })),
                  ]),
                ),
                _head('Design'),
                SizedBox(
                  height: 170,
                  child: ListView(scrollDirection: Axis.horizontal, children: [
                    for (final b in v.bgs)
                      GestureDetector(
                        onTap: () => setState(() {
                          bg = b;
                          template = null;
                        }),
                        child: Container(
                          width: 96,
                          margin: const EdgeInsets.only(right: 10),
                          foregroundDecoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: template == null && bg == b ? K.gold : Colors.transparent, width: 3)),
                          child: ClipRRect(borderRadius: BorderRadius.circular(14), child: Image.asset('assets/bg/$b.jpg', fit: BoxFit.cover, cacheWidth: 280)),
                        ),
                      ),
                    GestureDetector(
                      onTap: () async {
                        final l = await Engine.pick('media');
                        if (l.isNotEmpty && mounted) setState(() => template = l.first);
                      },
                      child: Container(
                        width: 108,
                        decoration: BoxDecoration(color: K.card, borderRadius: BorderRadius.circular(14), border: Border.all(color: template != null ? K.gold : K.line, width: template != null ? 3 : 1)),
                        clipBehavior: Clip.antiAlias,
                        child: template == null
                            ? const Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.upload_file_rounded, color: K.gold, size: 32), SizedBox(height: 8), Text('Upload my\ntemplate', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13))])
                            : ListenableBuilder(
                                listenable: Thumbs.changed,
                                builder: (_, __) {
                                  final im = Thumbs.get(template!['uri'], template!['type'] == 'image', 0, 420);
                                  return im == null ? const SizedBox() : RawImage(image: im, fit: BoxFit.cover);
                                },
                              ),
                      ),
                    ),
                  ]),
                ),
                _head('Details'),
                for (var i = 0; i < v.ask.length; i++) _field(say[i], v.ask[i].$1, v.ask[i].$2, v.ask[i].$3, lines: 3),
                if (template?['type'] != 'video') ...[
                  _head('Photos (optional)'),
                  _Shots(photos, () async {
                    final l = await Engine.pick('media');
                    if (mounted) setState(() => photos.addAll(l.where((m) => m['type'] == 'image')));
                  }, (i) => setState(() => photos.removeAt(i)), (a, b) => setState(() => photos.insert(b > a ? b - 1 : b, photos.removeAt(a)))),
                ],
                _head('Music'),
                _pickRow(Icons.music_note_rounded, song == null ? 'Matches the invitation' : '${song!['name']}', 'Tap to choose or upload another', () async {
                  final l = await Navigator.of(context).push<List<Map>>(MaterialPageRoute(builder: (_) => const MusicPage()));
                  if (l != null && l.isNotEmpty && mounted) setState(() => song = l.first);
                }, clear: song == null ? null : () => setState(() => song = null)),
              ]),
            ),
            _go(busy ? 'Making it…' : 'Make invitation', busy
                ? null
                : () async {
                    setState(() => busy = true);
                    final p = await makeInvite(v: v, bg: bg, say: [for (final s in say) s.text], photos: photos, template: template, song: song);
                    Store.save(p);
                    if (context.mounted) Navigator.of(context).pop(p);
                  }),
          ]),
        ),
      );
}

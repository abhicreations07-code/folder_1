import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'ui.dart';

/// A ready video size. [ratio] '' means "the same as the video".
class Fmt {
  final String name, sub, ratio;
  final int w, h;
  const Fmt(this.name, this.sub, this.ratio, this.w, this.h);
}

const formats = <Fmt>[
  Fmt('Original', 'Same as your video', '', 0, 0),
  Fmt('Reels', 'Instagram, Shorts', '9:16', 1080, 1920),
  Fmt('YouTube', 'Wide video', '16:9', 1920, 1080),
  Fmt('Instagram post', 'Square', '1:1', 1080, 1080),
  Fmt('Instagram feed', 'Tall post', '4:5', 1080, 1350),
  Fmt('Facebook feed', 'Tall post', '4:5', 1080, 1350),
  Fmt('Facebook video', 'Wide video', '16:9', 1920, 1080),
  Fmt('WhatsApp status', 'Full screen', '9:16', 1080, 1920),
  Fmt('Portrait', 'Photo size', '3:4', 1080, 1440),
  Fmt('Old TV', 'Classic', '4:3', 1440, 1080),
  Fmt('Cinema', 'Film look', '2.35:1', 1920, 816),
];

/// All sizes as cards, and one where the numbers are typed.
class FormatGrid extends StatelessWidget {
  final String ratio;
  final String? name; // the chosen card, when several have the same shape
  final bool original;
  final void Function(Fmt) onPick;
  const FormatGrid({super.key, required this.ratio, this.name, this.original = true, required this.onPick});

  bool get _custom => ratio.contains('x');

  @override
  Widget build(BuildContext context) {
    final l = [for (final f in formats) if (original || f.ratio.isNotEmpty) f];
    final first = l.where((f) => f.ratio == ratio).firstOrNull;
    return GridView(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 128, mainAxisExtent: 136, crossAxisSpacing: 10, mainAxisSpacing: 10),
      children: [
        for (final f in l) _card(f.name, f.w == 0 ? f.sub : '${f.w} × ${f.h}', f.w == 0 ? 0 : f.w / f.h, name == null ? f == first : f.name == name, () => onPick(f)),
        _card('Custom', _custom ? ratio.replaceAll('x', ' × ') : 'Type the size', -1, _custom, () async {
          final v = await askSize(context, ratio);
          if (v != null) onPick(Fmt('Custom', '', '${v.$1}x${v.$2}', v.$1, v.$2));
        }),
      ],
    );
  }

  Widget _card(String name, String sub, double a, bool on, VoidCallback tap) => Material(
        color: on ? const Color(0xFF2C2C30) : K.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: on ? K.gold : Colors.transparent, width: 2)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: tap,
          child: Column(children: [
            Expanded(
              child: Center(
                child: a <= 0
                    ? Icon(a == 0 ? Icons.movie_filter_rounded : Icons.edit_rounded, size: 34, color: on ? K.gold : K.text)
                    : Container(
                        width: 50 * math.min(1, a),
                        height: 50 / math.max(1, a),
                        decoration: BoxDecoration(borderRadius: BorderRadius.circular(5), border: Border.all(color: on ? K.gold : K.text, width: 2)),
                      ),
              ),
            ),
            Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: on ? K.gold : K.text)),
            const SizedBox(height: 3),
            Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: K.dim)),
            const SizedBox(height: 11),
          ]),
        ),
      );
}

Future<(int, int)?> askSize(BuildContext context, String now) {
  final p = now.split('x').map(int.tryParse).toList();
  final w = TextEditingController(text: '${p.length == 2 ? p[0] ?? 1080 : 1080}'), h = TextEditingController(text: '${p.length == 2 ? p[1] ?? 1920 : 1920}');
  String? bad;
  return showDialog<(int, int)>(
    context: context,
    builder: (c) => StatefulBuilder(builder: (c, set) {
      Widget box(String t, TextEditingController k) => Expanded(
            child: TextField(
              controller: k,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(4)],
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
              decoration: InputDecoration(labelText: t, filled: true, fillColor: K.card, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none)),
            ),
          );
      return AlertDialog(
        backgroundColor: K.panel,
        title: const Text('Custom size'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            box('Width', w),
            IconButton(
              tooltip: 'Swap',
              onPressed: () {
                final x = w.text;
                w.text = h.text;
                h.text = x;
              },
              icon: const Icon(Icons.swap_horiz_rounded, color: K.gold),
            ),
            box('Height', h),
          ]),
          const SizedBox(height: 10),
          Text(bad ?? 'From 240 to 3840', style: TextStyle(fontSize: 12.5, color: bad == null ? K.dim : K.red)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
          TextButton(
            onPressed: () {
              final a = int.tryParse(w.text) ?? 0, b = int.tryParse(h.text) ?? 0;
              if (a < 240 || b < 240 || a > 3840 || b > 3840) {
                set(() => bad = 'Each number must be from 240 to 3840.');
              } else if (a / b > 4 || b / a > 4) {
                set(() => bad = 'One side can be at most 4 times the other.');
              } else {
                Navigator.pop(c, (a ~/ 2 * 2, b ~/ 2 * 2));
              }
            },
            child: const Text('OK'),
          ),
        ],
      );
    }),
  );
}

/// First step of a new video: its size.
class NewVideoPage extends StatefulWidget {
  const NewVideoPage({super.key});
  @override
  State<NewVideoPage> createState() => _NewVideoPageState();
}

class _NewVideoPageState extends State<NewVideoPage> {
  Fmt f = formats[1];
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(backgroundColor: K.bg, title: const Text('Video size', style: TextStyle(fontWeight: FontWeight.w600))),
        body: SafeArea(
          child: Column(children: [
            Expanded(child: FormatGrid(ratio: f.ratio, name: f.name, onPick: (x) => setState(() => f = x))),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
              child: SizedBox(
                width: double.infinity,
                height: 56,
                child: FilledButton(
                  onPressed: () => Navigator.of(context).pop(f),
                  style: FilledButton.styleFrom(backgroundColor: K.gold, foregroundColor: K.ink, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                  child: const Text('Choose videos', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                ),
              ),
            ),
          ]),
        ),
      );
}

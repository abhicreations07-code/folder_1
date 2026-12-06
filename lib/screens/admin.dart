import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../data.dart';
import '../ui.dart';

Future<String?> _pickImage() async {
  // 700 × 1000 బొమ్మ / 5 × 3.3 cover
  final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1400, imageQuality: 92);
  if (x == null) return null;
  return Store.I.keepFile(x.path);
}

Future<String?> _pickAudio() async {
  const group = XTypeGroup(label: 'audio', mimeTypes: ['audio/*'], extensions: ['mp3', 'm4a', 'aac', 'wav', 'ogg']);
  final XFile? x = await openFile(acceptedTypeGroups: [group]);
  if (x == null) return null;
  return Store.I.keepXFile(x);
}

/// Admin: PIN తో తెరుచుకుంటుంది
class AdminTab extends StatefulWidget {
  const AdminTab({super.key});
  @override
  State<AdminTab> createState() => _AdminTabState();
}

class _AdminTabState extends State<AdminTab> {
  bool _open = false;
  final _pinC = TextEditingController();

  @override
  void dispose() {
    _pinC.dispose();
    super.dispose();
  }

  void _submit() {
    final p = _pinC.text.trim();
    if (p.length < 4) {
      toast(context, '4 అంకెల PIN ఇవ్వండి');
      return;
    }
    if (Store.I.pin == null) {
      Store.I.pin = p;
      Store.I.save();
      setState(() => _open = true);
    } else if (Store.I.pin == p) {
      setState(() => _open = true);
    } else {
      toast(context, 'PIN తప్పు');
    }
    _pinC.clear();
  }

  @override
  Widget build(BuildContext context) {
    if (_open) return const _AdminPanel();
    final first = Store.I.pin == null;
    return Scaffold(
      appBar: const PageHead('Admin', back: false, groove: true),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 74,
              height: 74,
              decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: [Color(0xFFF4B752), Color(0xFFC9771D)])),
              child: const Icon(Icons.lock_rounded, size: 34, color: Color(0xFF2A1604)),
            ),
            const SizedBox(height: 18),
            Text(first ? 'కొత్త PIN పెట్టండి' : 'PIN ఇవ్వండి', style: const TextStyle(color: C.text, fontSize: 20, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Text(first ? 'పిల్లలు పాటలు మార్చకుండా Admin కి 4 అంకెల PIN' : 'పాటలు, MP3, బొమ్మలు మార్చడానికి',
                textAlign: TextAlign.center, style: const TextStyle(color: C.sub, fontSize: 13)),
            const SizedBox(height: 20),
            SizedBox(
              width: 200,
              child: TextField(
                controller: _pinC,
                keyboardType: TextInputType.number,
                obscureText: true,
                maxLength: 6,
                textAlign: TextAlign.center,
                style: const TextStyle(color: C.text, fontSize: 24, letterSpacing: 10, fontWeight: FontWeight.w700),
                decoration: InputDecoration(
                  counterText: '',
                  filled: true,
                  fillColor: C.card,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0x22FFFFFF))),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0x22FFFFFF))),
                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: C.gold, width: 1.5)),
                ),
                onSubmitted: (_) => _submit(),
              ),
            ),
            const SizedBox(height: 16),
            Pressable(
              onTap: _submit,
              child: Container(
                width: 200,
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                child: Text(first ? 'PIN సేవ్ చేయండి' : 'తెరవండి', style: const TextStyle(color: C.bg, fontSize: 15.5, fontWeight: FontWeight.w700)),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _AdminPanel extends StatefulWidget {
  const _AdminPanel();
  @override
  State<_AdminPanel> createState() => _AdminPanelState();
}

class _AdminPanelState extends State<_AdminPanel> {
  int _cls = 1;
  String _sec = 'te';
  bool _banners = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: PageHead('Admin Panel', back: false, groove: true, actions: [
        TextButton(
          onPressed: () => setState(() => _banners = !_banners),
          child: Text(_banners ? 'పాటలు' : 'బ్యానర్లు', style: const TextStyle(color: C.gold, fontWeight: FontWeight.w600)),
        ),
        const SizedBox(width: 6),
      ]),
      floatingActionButton: _banners
          ? null
          : FloatingActionButton.extended(
              backgroundColor: C.gold,
              foregroundColor: const Color(0xFF2A1604),
              onPressed: _add,
              icon: const Icon(Icons.add_rounded),
              label: const Text('పాట జోడించండి', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
      body: ListenableBuilder(listenable: Store.I, builder: (context, _) => _banners ? const _BannerAdmin() : _songs()),
    );
  }

  Widget _songs() {
    final list = Store.I.songs(_cls, _sec);
    return Column(children: [
      const SizedBox(height: 6),
      ClassPicker(value: _cls, onChanged: (c) => setState(() => _cls = c)),
      const SizedBox(height: 10),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Row(children: [
          for (var i = 0; i < kSecs.length; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(
              child: Pressable(
                onTap: () => setState(() => _sec = kSecs[i].id),
                child: Container(
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(11),
                    gradient: LinearGradient(colors: _sec == kSecs[i].id ? kSecs[i].grad : const [C.card2, C.card]),
                    border: Border.all(color: _sec == kSecs[i].id ? const Color(0x40FFFFFF) : const Color(0x14FFFFFF)),
                  ),
                  child: Text(kSecs[i].name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.text, fontSize: 13, fontWeight: FontWeight.w600)),
                ),
              ),
            ),
          ],
        ]),
      ),
      const Padding(
        padding: EdgeInsets.fromLTRB(16, 12, 16, 4),
        child: Text('Thumbnail 700 × 1000  •  Cover 5 × 3.3 (1000 × 660).  వరుస మార్చడానికి ☰ పట్టుకుని జరపండి.', style: TextStyle(color: C.dim, fontSize: 11.5)),
      ),
      Expanded(
        child: list.isEmpty
            ? const Center(child: Text('ఈ విభాగంలో పాటలు లేవు', style: TextStyle(color: C.sub)))
            : ReorderableListView.builder(
                buildDefaultDragHandles: false,
                padding: const EdgeInsets.fromLTRB(14, 4, 14, 90),
                itemCount: list.length,
                onReorder: (a, b) => Store.I.move(_cls, _sec, a, b),
                itemBuilder: (_, i) => _row(list[i], i),
              ),
      ),
    ]);
  }

  Widget _row(Song s, int i) {
    return Container(
      key: ValueKey(s.id),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0x12FFFFFF))),
      child: Row(children: [
        SizedBox(width: 49, child: AspectRatio(aspectRatio: kThumbAspect, child: SongArt(s, emojiSize: 22, radius: 6))),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.text, fontSize: 15, fontWeight: FontWeight.w600)),
            if (s.subtitle.isNotEmpty)
              Text(s.subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.sub, fontSize: 12)),
            const SizedBox(height: 3),
            Row(children: [
              Icon(s.hasAudio ? Icons.check_circle_rounded : Icons.error_outline_rounded, size: 14, color: s.hasAudio ? C.green : C.gold),
              const SizedBox(width: 4),
              Text(s.hasAudio ? 'MP3 ఉంది' : 'MP3 లేదు', style: TextStyle(color: s.hasAudio ? C.green : C.gold, fontSize: 12)),
            ]),
          ]),
        ),
        _ic(Icons.library_music_rounded, s.hasAudio ? 'MP3 మార్చండి' : 'MP3 జోడించండి', () async {
          final p = await _pickAudio();
          if (p == null) return;
          s.media = p;
          Store.I.save();
          if (mounted) toast(context, 'MP3 జోడించాం ✓');
        }),
        _ic(Icons.image_outlined, 'Thumbnail (700 × 1000)', () async {
          final p = await _pickImage();
          if (p == null) return;
          s.thumb = p;
          Store.I.save();
          if (mounted) toast(context, 'Thumbnail పెట్టాం ✓');
        }),
        _ic(Icons.panorama_rounded, 'Cover (5 × 3.3)', () async {
          final p = await _pickImage();
          if (p == null) return;
          s.cover = p;
          Store.I.save();
          if (mounted) toast(context, 'Cover పెట్టాం ✓');
        }),
        PopupMenuButton<String>(
          color: C.card2,
          icon: const Icon(Icons.more_vert_rounded, color: C.sub),
          onSelected: (v) async {
            if (v == 'name') {
              final r = await _askTwo('పాట పేరు, subtitle', s.title, s.subtitle);
              if (r != null && r[0].isNotEmpty) {
                s.title = r[0];
                s.subtitle = r[1];
                Store.I.save();
              }
            } else if (v == 'cover') {
              s.cover = null;
              Store.I.save();
            } else if (v == 'img') {
              s.thumb = null;
              Store.I.save();
            } else if (v == 'del') {
              final ok = await showDialog<bool>(
                context: context,
                builder: (c) => AlertDialog(
                  backgroundColor: C.card,
                  title: const Text('పాట తీసేయాలా?', style: TextStyle(color: C.text)),
                  content: Text('"${s.title}" తీసేస్తే తిరిగి రాదు.', style: const TextStyle(color: C.sub)),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('వద్దు')),
                    TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('తీసేయండి', style: TextStyle(color: C.red))),
                  ],
                ),
              );
              if (ok == true) Store.I.removeSong(_cls, _sec, s);
            }
          },
          itemBuilder: (_) => [
            const PopupMenuItem(value: 'name', child: Text('Title / Subtitle మార్చండి')),
            if (s.cover != null) const PopupMenuItem(value: 'cover', child: Text('Cover తీసేయండి')),
            if (s.thumb != null) const PopupMenuItem(value: 'img', child: Text('బొమ్మ తీసేయండి')),
            const PopupMenuItem(value: 'del', child: Text('పాట తీసేయండి', style: TextStyle(color: C.red))),
          ],
        ),
        ReorderableDragStartListener(index: i, child: const Padding(padding: EdgeInsets.all(4), child: Icon(Icons.drag_handle_rounded, color: C.dim))),
      ]),
    );
  }

  Widget _ic(IconData ic, String tip, VoidCallback onTap) =>
      IconButton(tooltip: tip, visualDensity: VisualDensity.compact, icon: Icon(ic, color: C.text, size: 22), onPressed: onTap);

  Future<String?> _ask(String title, String init) {
    final c = TextEditingController(text: init);
    return showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        backgroundColor: C.card,
        title: Text(title, style: const TextStyle(color: C.text, fontSize: 18)),
        content: TextField(
          controller: c,
          autofocus: true,
          style: const TextStyle(color: C.text),
          decoration: const InputDecoration(hintText: 'పాట పేరు', hintStyle: TextStyle(color: C.dim)),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('వద్దు')),
          TextButton(onPressed: () => Navigator.pop(d, c.text.trim()), child: const Text('సరే', style: TextStyle(color: C.gold))),
        ],
      ),
    );
  }

  Future<List<String>?> _askTwo(String head, String t0, String s0) {
    final t = TextEditingController(text: t0);
    final st = TextEditingController(text: s0);
    InputDecoration dec(String h) => InputDecoration(
          labelText: h,
          labelStyle: const TextStyle(color: C.dim),
          filled: true,
          fillColor: C.card2,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
        );
    return showDialog<List<String>>(
      context: context,
      builder: (d) => AlertDialog(
        backgroundColor: C.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(head, style: const TextStyle(color: C.text, fontSize: 17)),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: t, autofocus: true, style: const TextStyle(color: C.text, fontFamily: kRam, fontSize: 17), decoration: dec('Title (పాట పేరు)')),
          const SizedBox(height: 10),
          TextField(controller: st, style: const TextStyle(color: C.text), decoration: dec('Subtitle (ఉదా: చిన్నారి గేయం)')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('వద్దు')),
          TextButton(onPressed: () => Navigator.pop(d, [t.text.trim(), st.text.trim()]), child: const Text('సరే', style: TextStyle(color: C.gold))),
        ],
      ),
    );
  }

  Future<void> _add() async {
    final r = await _askTwo('${kClassNames[_cls - 1]}  •  ${secOf(_sec).name}', '', '');
    if (r == null || r[0].isEmpty) return;
    final t = r[0];
    Store.I.addSong(_cls, _sec, t, subtitle: r[1]);
    final s = Store.I.songs(_cls, _sec).last;
    final p = await _pickAudio();
    if (p != null) {
      s.media = p;
      Store.I.save();
    }
    if (mounted) toast(context, p != null ? '"$t" జోడించాం ✓' : '"$t" జోడించాం — MP3 తర్వాత పెట్టొచ్చు');
  }
}

class _BannerAdmin extends StatelessWidget {
  const _BannerAdmin();
  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        const Padding(
          padding: EdgeInsets.only(bottom: 10),
          child: Text('హోమ్ పైన బ్యానర్లు. బొమ్మ మార్చండి, ఆన్ / ఆఫ్ చేయండి. సరైన size: 1080 × 1080.', style: TextStyle(color: C.sub, fontSize: 12.5)),
        ),
        for (var i = 0; i < kBanners.length; i++)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.white10)),
            child: Column(children: [
              ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
                child: AspectRatio(
                  aspectRatio: 16 / 9,
                  child: () {
                    final c = Store.I.bannerImg['$i'] as String?;
                    return (c != null && File(c).existsSync())
                        ? Image.file(File(c), fit: BoxFit.cover, alignment: Alignment.topCenter)
                        : Image.asset(kBanners[i].asset, fit: BoxFit.cover, alignment: Alignment.topCenter);
                  }(),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${i + 1}. ${Store.I.bTitle(i)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.text, fontWeight: FontWeight.w600)),
                      if (Store.I.bSub(i).isNotEmpty)
                        Text(Store.I.bSub(i), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.sub, fontSize: 12)),
                    ]),
                  ),
                  IconButton(
                    tooltip: 'Title / Subtitle',
                    icon: const Icon(Icons.edit_rounded, color: C.text),
                    onPressed: () async {
                      final t = TextEditingController(text: Store.I.bTitle(i));
                      final st = TextEditingController(text: Store.I.bSub(i));
                      final ok = await showDialog<bool>(
                        context: context,
                        builder: (d) => AlertDialog(
                          backgroundColor: C.card,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                          title: const Text('Banner Title / Subtitle', style: TextStyle(color: C.text, fontSize: 17)),
                          content: Column(mainAxisSize: MainAxisSize.min, children: [
                            TextField(controller: t, style: const TextStyle(color: C.text, fontFamily: kRam, fontSize: 17), decoration: const InputDecoration(labelText: 'Title')),
                            const SizedBox(height: 8),
                            TextField(controller: st, style: const TextStyle(color: C.text), decoration: const InputDecoration(labelText: 'Subtitle')),
                          ]),
                          actions: [
                            TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('వద్దు')),
                            TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('సరే', style: TextStyle(color: C.gold))),
                          ],
                        ),
                      );
                      if (ok == true) {
                        Store.I.bannerTitle['$i'] = t.text.trim();
                        Store.I.bannerSub['$i'] = st.text.trim();
                        Store.I.save();
                      }
                    },
                  ),
                  Switch(
                    value: Store.I.bannerOn[i],
                    activeColor: C.gold,
                    onChanged: (v) {
                      Store.I.bannerOn[i] = v;
                      Store.I.save();
                    },
                  ),
                  IconButton(
                    tooltip: 'బొమ్మ మార్చండి',
                    icon: const Icon(Icons.image_outlined, color: C.text),
                    onPressed: () async {
                      final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1440, imageQuality: 92);
                      if (x == null) return;
                      Store.I.bannerImg['$i'] = await Store.I.keepFile(x.path);
                      Store.I.save();
                    },
                  ),
                  if (Store.I.bannerImg['$i'] != null)
                    IconButton(
                      tooltip: 'అసలు బొమ్మ',
                      icon: const Icon(Icons.restore_rounded, color: C.sub),
                      onPressed: () {
                        Store.I.bannerImg.remove('$i');
                        Store.I.save();
                      },
                    ),
                ]),
              ),
            ]),
          ),
      ],
    );
  }
}

import 'package:video_compress/video_compress.dart';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:pdfx/pdfx.dart';
import 'package:path_provider/path_provider.dart';

import '../cloud.dart';
import '../faststart.dart';
import '../data.dart';
import '../ui.dart';
import 'learn.dart';
import 'show_hide_admin.dart';

/// Admin: తరగతి పాఠాలు — Videos + PDF (Readiness / Subjects / Picture Dictionary)
class LessonsAdmin extends StatefulWidget {
  final int cls;
  // Work Book lesson లోని worksheets కోసం: grp 'ws', subj = ఆ lesson id
  final String? fixedGrp, fixedSubj, fixedTitle;
  const LessonsAdmin({super.key, this.cls = 1, this.fixedGrp, this.fixedSubj, this.fixedTitle});
  @override
  State<LessonsAdmin> createState() => _LessonsAdminState();
}

class _LessonsAdminState extends State<LessonsAdmin> {
  late int _cls = widget.cls;
  late String _grp = widget.fixedGrp ?? groupsOf(widget.cls).first;
  late String _subj = widget.fixedSubj ?? (kGroups[_grp] ?? kGroups['sub']!).first.id;
  bool get _fixed => widget.fixedGrp != null;
  String? _busy; // ఏ పాఠం upload అవుతోంది
  double _prog = 0;
  bool _packing = false; // video చిన్నగా చేస్తోంది

  List<Subj> get _subs => _grp == 'bn' ? kBannerSubj : (kGroups[_grp] ?? kGroups['sub']!);

  void _setCls(int c) {
    setState(() {
      _cls = c;
      if (!(_grp == 'bn' && c > 0) && !groupsOf(c).contains(_grp)) _grp = groupsOf(c).first;
      if (!_subs.any((x) => x.id == _subj)) _subj = _subs.first.id;
    });
  }

  Future<void> _save(Lesson l) async {
    try {
      await Cloud.setLesson(l.id, l.toMap());
    } catch (_) {
      if (mounted) toast(context, 'Save కాలేదు — Admin login / internet చూడండి', ok: false);
    }
  }

  Future<String?> _up(Lesson l, String local, String folder) async {
    setState(() {
      _busy = l.id;
      _prog = 0;
    });
    try {
      final url = await Cloud.upload(local, folder, onProgress: (p) {
        if (mounted) setState(() => _prog = p);
      });
      return url;
    } catch (e) {
      if (mounted) _showErr(e);
      return null;
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  // Upload ఎందుకు కాలేదో అసలు కారణం చూపిస్తుంది (Firebase code తో)
  void _showErr(Object e) {
    final m = e.toString();
    String why = 'Internet చూసి మళ్ళీ try చేయండి.';
    if (m.contains('unauthorized') || m.contains('permission')) {
      why = 'Firebase Storage rules upload ని ఆపుతున్నాయి (permission లేదు). Admin login అయ్యారో చూడండి.';
    } else if (m.contains('bucket-not-found') || m.contains('project-not-found') || m.contains('billing') || m.contains('Blaze') || m.contains('402')) {
      why = 'Firebase Storage on లో లేదు / Blaze plan కావాలి — Firebase console లో Storage చూడండి.';
    } else if (m.contains('quota')) {
      why = 'Firebase Storage limit అయిపోయింది.';
    } else if (m.contains('canceled') || m.contains('cancelled')) {
      why = 'Upload మధ్యలో ఆగిపోయింది — app ని మూయకుండా మళ్ళీ try చేయండి.';
    }
    showDialog(
      context: context,
      builder: (d) => AlertDialog(
        backgroundColor: C.card,
        title: Text('Upload కాలేదు', style: TextStyle(color: C.text, fontSize: 16)),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(why, style: TextStyle(color: C.text, fontSize: 14)),
          const SizedBox(height: 10),
          SelectableText(m.length > 300 ? m.substring(0, 300) : m, style: TextStyle(color: C.sub, fontSize: 11)),
        ]),
        actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('OK'))],
      ),
    );
  }

  Future<void> _add() async {
    final c = TextEditingController();
    if (_fixed) c.text = 'Worksheet ${Store.I.realLessonsOf(_cls, _grp, _subj).length + 1}';
    final t = await _ask(_fixed ? 'కొత్త worksheet' : 'కొత్త పాఠం', c);
    if (t == null || t.isEmpty) return;
    final list = Store.I.realLessonsOf(_cls, _grp, _subj);
    final l = Lesson(
      id: 'L${DateTime.now().millisecondsSinceEpoch}',
      cls: _cls,
      grp: _grp,
      subj: _subj,
      title: t,
      order: list.isEmpty ? 0 : list.last.order + 1,
    );
    Store.I.lessons[l.id] = l;
    setState(() {});
    await _save(l);
  }

  Future<String?> _ask(String title, TextEditingController c) => showDialog<String>(
        context: context,
        builder: (d) => AlertDialog(
          backgroundColor: C.card,
          title: Text(title, style: TextStyle(color: C.text, fontSize: 16)),
          content: TextField(controller: c, autofocus: true, style: TextStyle(color: C.text), decoration: const InputDecoration(hintText: 'పాఠం పేరు')),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')),
            TextButton(onPressed: () => Navigator.pop(d, c.text.trim()), child: const Text('Save')),
          ],
        ),
      );

  Future<void> _thumb(Lesson l) async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 700, imageQuality: 85);
    if (x == null) return;
    final u = await _up(l, x.path, 'lessons/thumbs');
    if (u == null) return;
    l.thumb = u;
    await _save(l);
    if (mounted) toast(context, 'Thumbnail ✓');
  }

  Future<void> _video(Lesson l) async {
    final x = await ImagePicker().pickVideo(source: ImageSource.gallery);
    if (x == null) return;
    // ముందు video ని 720p కి చిన్నగా చేస్తాం — upload వేగంగా, app లో YouTube లాగా త్వరగా play
    var path = x.path;
    setState(() {
      _busy = l.id;
      _prog = 0;
      _packing = true;
    });
    final sub = VideoCompress.compressProgress$.subscribe((p) {
      if (mounted) setState(() => _prog = (p / 100).clamp(0.0, 1.0));
    });
    try {
      final info = await VideoCompress.compressVideo(x.path, quality: VideoQuality.Res1280x720Quality, deleteOrigin: false, includeAudio: true, frameRate: 30);
      final f = info?.file;
      if (f != null && await f.exists() && await f.length() > 0 && await f.length() < await File(x.path).length()) path = f.path;
    } catch (_) {
      // చిన్నగా చేయలేకపోతే అసలు video నే పంపుతాం
    } finally {
      sub.unsubscribe();
      if (mounted) setState(() => _packing = false);
    }
    // index (moov) ని ముందుకి — YouTube లాగా మొదటి కొన్ని seconds రాగానే play
    path = await fastStart(path);
    final u = await _up(l, path, 'lessons/videos');
    if (u == null) return;
    l.video = u;
    await _save(l);
    if (mounted) toast(context, 'Video ✓');
  }

  // Tables → Audio: mp3 / m4a (app లో video లాగే play అవుతుంది)
  Future<void> _audio(Lesson l) async {
    final x = await openFile(acceptedTypeGroups: [const XTypeGroup(label: 'audio', extensions: ['mp3', 'm4a', 'aac', 'wav'])]);
    if (x == null) return;
    // phone లోకి copy (సరైన extension తో — upload type కోసం)
    final ext = x.name.contains('.') ? x.name.substring(x.name.lastIndexOf('.')).toLowerCase() : '.mp3';
    final local = '${(await getTemporaryDirectory()).path}/audio_${DateTime.now().millisecondsSinceEpoch}$ext';
    await File(local).writeAsBytes(await x.readAsBytes());
    final u = await _up(l, local, 'lessons/audio');
    if (u == null) return;
    l.video = u;
    await _save(l);
    if (mounted) toast(context, 'Audio ✓');
  }

  Future<void> _pdf(Lesson l) async {
    final x = await openFile(acceptedTypeGroups: [const XTypeGroup(label: 'pdf', extensions: ['pdf'], mimeTypes: ['application/pdf'])]);
    if (x == null) return;
    // phone లోకి copy (పేరులో .pdf తో)
    final dir = await getTemporaryDirectory();
    final local = '${dir.path}/lesson_${DateTime.now().millisecondsSinceEpoch}.pdf';
    await File(local).writeAsBytes(await x.readAsBytes());
    // pages సంఖ్య + thumbnail లేకపోతే మొదటి page బొమ్మ
    String? cover;
    try {
      final d = await PdfDocument.openFile(local);
      l.pages = d.pagesCount;
      if (!Song.isUrl(l.thumb) && l.grp != 'ws') { // worksheet కి thumbnail లేకపోతే పేరే కనిపించాలి
        final p = await d.getPage(1);
        final img = await p.render(width: 700, height: 700 * p.height / p.width, format: PdfPageImageFormat.jpeg, backgroundColor: '#FFFFFF', quality: 85);
        await p.close();
        if (img != null) {
          cover = '${dir.path}/lesson_cover_${DateTime.now().millisecondsSinceEpoch}.jpg';
          await File(cover).writeAsBytes(img.bytes);
        }
      }
      await d.close();
    } catch (_) {}
    final u = await _up(l, local, 'lessons/pdfs');
    if (u == null) return;
    l.pdf = u;
    if (cover != null) {
      final cu = await _up(l, cover, 'lessons/thumbs');
      if (cu != null) l.thumb = cu;
    }
    await _save(l);
    if (mounted) toast(context, 'PDF ✓  (${l.pages} pages)');
  }

  Future<void> _rename(Lesson l) async {
    final t = await _ask('పేరు మార్చండి', TextEditingController(text: l.title));
    if (t == null || t.isEmpty) return;
    l.title = t;
    setState(() {});
    await _save(l);
  }

  Future<void> _delete(Lesson l) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        backgroundColor: C.card,
        title: Text('"${l.title}" తీసేయాలా?', style: TextStyle(color: C.text, fontSize: 16)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('Delete', style: TextStyle(color: Color(0xFFFF6B6B)))),
        ],
      ),
    );
    if (ok != true) return;
    Store.I.lessons.remove(l.id);
    setState(() {});
    try {
      await Cloud.setLesson(l.id, {'deleted': true});
    } catch (_) {}
  }

  Future<void> _move(Lesson l, int dir) async {
    final list = Store.I.realLessonsOf(_cls, _grp, _subj);
    final i = list.indexWhere((x) => x.id == l.id);
    final j = i + dir;
    if (i < 0 || j < 0 || j >= list.length) return;
    final o = list[j].order;
    list[j].order = l.order;
    l.order = o == l.order ? o + dir : o;
    setState(() {});
    await _save(l);
    await _save(list[j]);
  }

  Widget _chip(String t, bool on, VoidCallback f) => GestureDetector(
        onTap: f,
        child: Container(
          margin: const EdgeInsets.only(right: 6),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(color: on ? C.blue : C.card, borderRadius: BorderRadius.circular(16)),
          child: Text(t, style: TextStyle(color: on ? Colors.white : C.sub, fontSize: 12, fontWeight: FontWeight.w600)),
        ),
      );

  Widget _btn(IconData ic, String t, bool done, VoidCallback f) => Expanded(
        child: GestureDetector(
          onTap: f,
          child: Container(
            height: 34,
            margin: const EdgeInsets.only(right: 5),
            decoration: BoxDecoration(color: done ? const Color(0x2622C55E) : C.card2, borderRadius: BorderRadius.circular(8), border: Border.all(color: done ? const Color(0x6622C55E) : const Color(0x14FFFFFF))),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(done ? Icons.check_rounded : ic, size: 14, color: done ? const Color(0xFF22C55E) : C.sub),
              const SizedBox(width: 4),
              Text(t, style: TextStyle(color: C.text, fontSize: 11)),
            ]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: PageHead(_fixed ? 'Worksheets · ${widget.fixedTitle ?? ''}' : 'Lessons (Video / PDF)', actions: [
        if (!_fixed)
          TextButton(
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ShowHideAdmin())),
            child: const Text('Show/Hide', style: TextStyle(color: C.gold, fontWeight: FontWeight.w600)),
          ),
      ]),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: C.gold,
        onPressed: _add,
        icon: const Icon(Icons.add_rounded, color: Color(0xFF2A1604)),
        label: Text(_fixed ? 'Add worksheet' : 'Add lesson', style: const TextStyle(color: Color(0xFF2A1604), fontWeight: FontWeight.w700)),
      ),
      body: ListenableBuilder(
        listenable: Store.I,
        builder: (context, _) {
          final list = Store.I.realLessonsOf(_cls, _grp, _subj);
          return ListView(padding: const EdgeInsets.fromLTRB(14, 6, 14, 100), children: [
            if (!_fixed) ...[
            SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [for (var c = 1; c <= 5; c++) _chip('Class $c', _cls == c, () => _setCls(c)), _chip('Learn more', _cls == 0, () => _setCls(0))])),
            const SizedBox(height: 8),
            SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [for (final g in [...groupsOf(_cls), if (_cls > 0) 'bn']) _chip(kGrpNames[g]!, _grp == g, () => setState(() {
                        _grp = g;
                        if (!_subs.any((x) => x.id == _subj)) _subj = _subs.first.id;
                      }))])),
            const SizedBox(height: 8),
            SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [for (final s in _subs) _chip(s.name, _subj == s.id, () => setState(() => _subj = s.id))])),
            const SizedBox(height: 6),
            ],
            Text(_grp == 'wb' ? 'Lesson కి Thumbnail పెట్టి, "Sheets" నొక్కి worksheets (PDF) add చేయండి' : 'Thumbnail 700 × 1000  ·  Video MP4  ·  PDF page 1080 × 2080', style: TextStyle(color: C.sub, fontSize: 10.5)),
            const SizedBox(height: 10),
            if (list.isEmpty)
              Padding(padding: const EdgeInsets.only(top: 40), child: Center(child: Text('ఇంకా పాఠాలు లేవు — "Add lesson" నొక్కండి', style: TextStyle(color: C.sub)))),
            for (var i = 0; i < list.length; i++)
              Builder(builder: (context) {
                final l = list[i];
                final up = _busy == l.id;
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(10)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: SizedBox(width: 38, height: 54, child: Song.isUrl(l.thumb) ? pathImage(l.thumb!, cacheWidth: 120) : Container(color: C.card2, child: Icon(Icons.image_outlined, color: C.sub, size: 18))),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('${i + 1}. ${l.title}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: C.text, fontSize: 13, fontWeight: FontWeight.w500)),
                          const SizedBox(height: 3),
                          Text(up ? (_packing ? 'Video చిన్నగా చేస్తోంది… ${(_prog * 100).round()}%' : 'Uploading… ${(_prog * 100).round()}%') : [if (l.hasVideo) 'Video', if (l.hasPdf) 'PDF ${l.pages}p'].join(' · ').ifEmpty('No video / PDF yet'),
                              style: TextStyle(color: up ? C.gold : (l.ready ? const Color(0xFF22C55E) : C.sub), fontSize: 10.5)),
                        ]),
                      ),
                      if (l.ready)
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          icon: Icon(Icons.play_circle_outline_rounded, color: C.text, size: 22),
                          onPressed: () => openLesson(context, [l], 0),
                        ),
                      IconButton(visualDensity: VisualDensity.compact, icon: Icon(Icons.arrow_upward_rounded, color: C.sub, size: 18), onPressed: i == 0 ? null : () => _move(l, -1)),
                      IconButton(visualDensity: VisualDensity.compact, icon: Icon(Icons.arrow_downward_rounded, color: C.sub, size: 18), onPressed: i == list.length - 1 ? null : () => _move(l, 1)),
                    ]),
                    if (up) Padding(padding: const EdgeInsets.only(top: 6), child: LinearProgressIndicator(value: _prog, minHeight: 3, color: C.gold, backgroundColor: C.card2)),
                    const SizedBox(height: 8),
                    Row(children: [
                      _btn(Icons.image_rounded, 'Thumb', Song.isUrl(l.thumb), () => _thumb(l)),
                      if (_grp == 'wb')
                        _btn(Icons.description_rounded, 'Sheets ${Store.I.realLessonsOf(_cls, 'ws', l.id).length}', false,
                            () => Navigator.push(context, MaterialPageRoute(builder: (_) => LessonsAdmin(cls: _cls, fixedGrp: 'ws', fixedSubj: l.id, fixedTitle: l.title))))
                      else ...[
                        if (_grp == 'tb' && _subj == 'au')
                          _btn(Icons.audiotrack_rounded, 'Audio', l.hasVideo, () => _audio(l))
                        else if (_grp != 'ws')
                          _btn(Icons.videocam_rounded, 'Video', l.hasVideo, () => _video(l)),
                        _btn(Icons.picture_as_pdf_rounded, 'PDF', l.hasPdf, () => _pdf(l)),
                      ],
                      _btn(Icons.edit_rounded, 'Name', false, () => _rename(l)),
                      _btn(Icons.delete_outline_rounded, 'Delete', false, () => _delete(l)),
                    ]),
                  ]),
                );
              }),
          ]);
        },
      ),
    );
  }
}

extension on String {
  String ifEmpty(String other) => isEmpty ? other : this;
}

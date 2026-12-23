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
      if (mounted) toast(context, 'Not saved — check admin login / internet', ok: false);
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
    String why = 'Check the internet and try again.';
    if (m.contains('unauthorized') || m.contains('permission')) {
      why = 'Storage rules blocked the upload (no permission). Check that you are logged in as admin.';
    } else if (m.contains('bucket-not-found') || m.contains('project-not-found') || m.contains('billing') || m.contains('Blaze') || m.contains('402')) {
      why = 'Firebase Storage is off / needs the Blaze plan — check Storage in the Firebase console.';
    } else if (m.contains('Server 412') || m.contains('Server 404')) {
      why = 'Firebase Storage bucket is not set up. Open Firebase console → Storage and press "Get started".';
    } else if (m.contains('Server ')) {
      why = m;
    } else if (m.contains('quota')) {
      why = 'Firebase Storage limit reached.';
    } else if (m.contains('canceled') || m.contains('cancelled')) {
      why = 'Upload stopped midway — keep the app open and try again.';
    }
    showDialog(
      context: context,
      builder: (d) => AlertDialog(
        backgroundColor: C.card,
        title: Text('Upload failed', style: TextStyle(color: C.text, fontSize: 16)),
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
    final t = await _ask(_fixed ? 'New worksheet' : 'New lesson', c);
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
          content: TextField(controller: c, autofocus: true, style: TextStyle(color: C.text), decoration: const InputDecoration(hintText: 'Lesson name')),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')),
            TextButton(onPressed: () => Navigator.pop(d, c.text.trim()), child: const Text('Save')),
          ],
        ),
      );

  Future<void> _thumb(Lesson l) async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: _grp == 'bn' ? 1000 : 700, imageQuality: _grp == 'bn' ? 88 : 85);
    if (x == null) return;
    final u = await _up(l, x.path, 'lessons/thumbs');
    if (u == null) return;
    l.thumb = u;
    await _save(l);
    if (mounted) toast(context, 'Thumbnail ✓');
  }

  // ఈ పాఠం class పైన banners లో కనిపించేలా — banner బొమ్మ
  Future<void> _banner(Lesson l) async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1000, imageQuality: 88);
    if (x == null) return;
    final u = await _up(l, x.path, 'banners');
    if (u == null) return;
    l.banner = u;
    await _save(l);
    if (mounted) toast(context, l.hasVideo ? 'Banner ✓ — shown at the top of Class $_cls' : 'Banner ✓ — shows at the top once a video is uploaded');
  }

  Future<void> _noBanner(Lesson l) async {
    l.banner = null;
    await _save(l);
    if (mounted) toast(context, 'Banner removed');
  }

  Future<void> _video(Lesson l) async {
    try {
      await _videoRun(l);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = null;
          _packing = false;
        });
        _showErr(e);
      }
    }
  }

  Future<void> _videoRun(Lesson l) async {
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
      // 4 నిమిషాల్లో కాకపోతే ఆపేసి అసలు video నే పంపుతాం (ఆగిపోకుండా)
      final info = await VideoCompress.compressVideo(x.path, quality: VideoQuality.Res1280x720Quality, deleteOrigin: false, includeAudio: true, frameRate: 30).timeout(const Duration(minutes: 4), onTimeout: () {
        VideoCompress.cancelCompression();
        return null;
      });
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
    try {
      await _audioRun(l);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = null;
          _packing = false;
        });
        _showErr(e);
      }
    }
  }

  Future<void> _audioRun(Lesson l) async {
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
    try {
      await _pdfRun(l);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = null;
          _packing = false;
        });
        _showErr(e);
      }
    }
  }

  Future<void> _pdfRun(Lesson l) async {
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
    final t = await _ask('Rename', TextEditingController(text: l.title));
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
        title: Text('Delete "${l.title}"?', style: TextStyle(color: C.text, fontSize: 16)),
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

  final Set<String> _openRows = {}; // ▼ నొక్కి తెరిచిన పాఠాలు

  // Audio admin లాగే: చిన్న వరుస — నొక్కితే కింద upload buttons తెరుచుకుంటాయి
  Widget _row(Lesson l, int i, int n, bool up) {
    final open = _openRows.contains(l.id) || up;
    Widget act(IconData ic, String label, bool done, VoidCallback f) => Expanded(
          child: Pressable(
            onTap: f,
            child: Container(
              height: 50,
              decoration: BoxDecoration(
                color: done ? C.green.withOpacity(.10) : C.soft,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: done ? C.green.withOpacity(.55) : C.soft2),
              ),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(done ? Icons.check_circle_rounded : ic, size: 18, color: done ? C.green : C.text),
                const SizedBox(height: 3),
                FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1, style: TextStyle(color: done ? C.green : C.sub, fontSize: 11, fontWeight: FontWeight.w700))),
              ]),
            ),
          ),
        );
    final status = up ? (_packing ? 'Compressing video… ${(_prog * 100).round()}%' : 'Uploading… ${(_prog * 100).round()}%') : [if (l.hasVideo) 'Video', if (l.hasPdf) 'PDF ${l.pages}p', if (Song.isUrl(l.banner)) 'Banner'].join(' · ').ifEmpty('No video / PDF yet');
    final canBanner = _cls > 0 && _grp != 'bn' && _grp != 'ws';
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: C.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: open ? C.gold.withOpacity(.5) : C.soft2),
        boxShadow: [BoxShadow(color: C.shadow, blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Column(children: [
        InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => setState(() => _openRows.contains(l.id) ? _openRows.remove(l.id) : _openRows.add(l.id)),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 4, 8),
            child: Row(children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(7),
                child: SizedBox(width: 40, height: 57, child: Song.isUrl(l.thumb) ? pathImage(l.thumb!, cacheWidth: 120) : Container(color: C.soft, child: Icon(Icons.image_outlined, color: C.sub, size: 18))),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${i + 1}. ${l.title}', maxLines: 2, style: TextStyle(color: C.text, fontSize: 14.5, fontWeight: FontWeight.w700, height: 1.3)),
                  const SizedBox(height: 3),
                  Row(children: [
                    Icon(up ? Icons.cloud_upload_rounded : (l.ready ? Icons.check_circle_rounded : Icons.error_outline_rounded), size: 13, color: up ? C.gold : (l.ready ? C.green : C.gold)),
                    const SizedBox(width: 4),
                    Flexible(child: Text(status, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: up ? C.gold : (l.ready ? C.green : C.gold), fontSize: 11.5, fontWeight: FontWeight.w600))),
                  ]),
                ]),
              ),
              if (l.ready)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: () => openLesson(context, [l], 0),
                  icon: Container(width: 34, height: 34, decoration: BoxDecoration(shape: BoxShape.circle, color: C.soft), child: Icon(Icons.play_arrow_rounded, size: 21, color: C.text)),
                ),
              AnimatedRotation(turns: open ? .5 : 0, duration: const Duration(milliseconds: 220), child: Icon(Icons.keyboard_arrow_down_rounded, size: 26, color: C.sub)),
              const SizedBox(width: 4),
            ]),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          alignment: Alignment.topCenter,
          child: !open
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 10),
                  child: Column(children: [
                    if (up) Padding(padding: const EdgeInsets.only(bottom: 8), child: LinearProgressIndicator(value: _prog, minHeight: 3, color: C.gold, backgroundColor: C.soft)),
                    Row(children: [
                      if (_grp == 'wb')
                        act(Icons.description_rounded, 'Sheets ${Store.I.realLessonsOf(_cls, 'ws', l.id).length}', false,
                            () => Navigator.push(context, MaterialPageRoute(builder: (_) => LessonsAdmin(cls: _cls, fixedGrp: 'ws', fixedSubj: l.id, fixedTitle: l.title))))
                      else if (_grp == 'tb' && _subj == 'au')
                        act(Icons.library_music_rounded, 'Audio', l.hasVideo, () => _audio(l))
                      else if (_grp != 'ws')
                        act(Icons.videocam_rounded, 'Video', l.hasVideo, () => _video(l)),
                      if (_grp != 'wb') ...[const SizedBox(width: 6), act(Icons.picture_as_pdf_rounded, 'PDF', l.hasPdf, () => _pdf(l))],
                      const SizedBox(width: 6),
                      act(Icons.image_outlined, 'Thumbnail', Song.isUrl(l.thumb), () => _thumb(l)),
                      if (canBanner) ...[const SizedBox(width: 6), act(Icons.crop_square_rounded, 'Banner', Song.isUrl(l.banner), () => _banner(l))],
                      const SizedBox(width: 2),
                      PopupMenuButton<String>(
                        color: C.card2,
                        icon: Icon(Icons.more_vert_rounded, color: C.sub),
                        onSelected: (v) {
                          if (v == 'name') _rename(l);
                          if (v == 'bn') _noBanner(l);
                          if (v == 'up') _move(l, -1);
                          if (v == 'dn') _move(l, 1);
                          if (v == 'del') _delete(l);
                        },
                        itemBuilder: (_) => [
                          const PopupMenuItem(value: 'name', child: Text('Rename')),
                          if (i > 0) const PopupMenuItem(value: 'up', child: Text('Move up')),
                          if (i < n - 1) const PopupMenuItem(value: 'dn', child: Text('Move down')),
                          if (Song.isUrl(l.banner)) const PopupMenuItem(value: 'bn', child: Text('Remove banner')),
                          const PopupMenuItem(value: 'del', child: Text('Delete', style: TextStyle(color: C.red))),
                        ],
                      ),
                    ]),
                    Padding(
                      padding: const EdgeInsets.only(top: 6, left: 2),
                      child: SizedBox(
                        width: double.infinity,
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          if (_grp != 'wb') const Text('PDF page: 1080 × 2080', style: TextStyle(color: C.gold, fontSize: 13, fontWeight: FontWeight.w700)),
                          Text(_grp == 'bn' ? 'Banner image 1000 × 1270 (use Thumbnail)' : canBanner ? 'Thumbnail 700 × 1000  ·  Banner 1000 × 1270' : 'Thumbnail 700 × 1000', style: TextStyle(color: C.sub, fontSize: 11.5)),
                        ]),
                      ),
                    ),
                  ]),
                ),
        ),
      ]),
    );
  }

  // Class లోపలి ఈ subject box బొమ్మ (Telugu, English … containers)
  String get _boxKey => 'c$_cls|$_grp|$_subj';
  bool _boxBusy = false;
  Widget _boxThumb() {
    final u = Store.I.hubImg[_boxKey];
    final m = _subs.where((x) => x.id == _subj);
    final name = m.isEmpty ? '' : m.first.name;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(10)),
      child: Row(children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: SizedBox(width: 42, height: 60, child: u != null ? pathImage(u, cacheWidth: 140) : Container(color: C.card2, child: Icon(Icons.image_outlined, color: C.sub, size: 18))),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Class $_cls · $name box image', style: TextStyle(color: C.text, fontSize: 13, fontWeight: FontWeight.w600)),
            const SizedBox(height: 3),
            Text(_boxBusy ? 'Uploading…' : (_grp == 'sub' ? '750 × 1000' : '700 × 1000') + '  ·  box inside the class page', style: TextStyle(color: _boxBusy ? C.gold : C.sub, fontSize: 10.5)),
          ]),
        ),
        if (u != null)
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFFF6B6B), size: 20),
            onPressed: () async {
              try {
                await Cloud.setBoxImg(_boxKey, null);
                Store.I.hubImg.remove(_boxKey);
                Store.I.applyHub(Map<String, dynamic>.from(Store.I.hubImg));
              } catch (_) {
                if (mounted) toast(context, 'Could not remove', ok: false);
              }
            },
          ),
        TextButton(
          onPressed: _boxBusy
              ? null
              : () async {
                  final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1000, imageQuality: 88);
                  if (x == null) return;
                  final key = _boxKey;
                  setState(() => _boxBusy = true);
                  try {
                    final url = await Cloud.upload(x.path, 'banners');
                    await Cloud.setBoxImg(key, url);
                    Store.I.hubImg[key] = url;
                    Store.I.applyHub(Map<String, dynamic>.from(Store.I.hubImg));
                    if (mounted) toast(context, 'Box image ✓');
                  } catch (e) {
                    if (mounted) _showErr(e);
                  } finally {
                    if (mounted) setState(() => _boxBusy = false);
                  }
                },
          child: Text(u != null ? 'Change' : 'Upload', style: const TextStyle(color: C.gold, fontWeight: FontWeight.w700)),
        ),
      ]),
    );
  }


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
            if (!_fixed && _cls > 0 && _grp != 'bn') _boxThumb(),
            Text(_grp == 'wb' ? 'Add a thumbnail to the lesson, then press "Sheets" to add worksheets (PDF)' : 'Tap a lesson to upload Video, PDF, Thumbnail or Banner', style: TextStyle(color: C.sub, fontSize: 10.5)),
            const SizedBox(height: 4),
            const Text('PDF page size: 1080 × 2080 px', style: TextStyle(color: C.gold, fontSize: 13, fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            if (list.isEmpty)
              Padding(padding: const EdgeInsets.only(top: 40), child: Center(child: Text('No lessons yet — press "Add lesson"', style: TextStyle(color: C.sub)))),
            for (var i = 0; i < list.length; i++)
              Builder(builder: (context) {
                final l = list[i];
                final up = _busy == l.id;
                return _row(l, i, list.length, up);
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

// Used only by the test phone on GitHub (--dart-define=DEMO=true). It works the real app and reports with "PC:" lines.
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'editor.dart';
import 'engine.dart';
import 'export.dart';
import 'formats.dart';
import 'library.dart';
import 'looks.dart';
import 'models.dart';
import 'overs.dart';
import 'transitions.dart';
import 'ui.dart';
import 'panels.dart';
import 'state.dart';

Future<void> _shot(String n) async {
  await Future.delayed(const Duration(milliseconds: 1500));
  debugPrint('PC:SHOT $n');
  final ack = File('${Engine.dir}/ack_$n'); // written by ci/emu.sh when the picture is taken
  for (var i = 0; i < 100 && !ack.existsSync(); i++) {
    await Future.delayed(const Duration(milliseconds: 250));
  }
}

Future<void> runDemo(GlobalKey<NavigatorState> nav) async {
  final part = File('${Engine.dir}/part');
  for (var i = 0; i < 40 && !part.existsSync(); i++) {
    await Future.delayed(const Duration(milliseconds: 250));
  }
  if (part.existsSync() && part.readAsStringSync().trim() == '2') return runLooks(nav);
  final log = <String>[];
  void ok(String n, bool b, [Object? x]) {
    log.add('${b ? 'PASS' : 'FAIL'} $n ${x ?? ''}');
    debugPrint('PC:${log.last}');
  }

  try {
    Engine.events.listen((e) {
      if (e['ev'] == 'error' || e['ev'] == 'exportError') debugPrint('PC:EVENT $e');
    });
    await _shot('01_home_empty');
    nav.currentState!.push(MaterialPageRoute(builder: (_) => const NewVideoPage()));
    await _shot('01b_new_size');
    nav.currentState!.pop();
    final z = Project()..ratio = '1000x700';
    final z2 = Project()..sizeFrom({'w': 1080, 'h': 1920}), z3 = Project()..sizeFrom({'w': 886, 'h': 1920});
    ok('sizes', z.canvas(700) == (1000, 700) && z2.ratio == '9:16' && z3.ratio == '886x1920' && z3.canvas(886) == (886, 1920), '${z.canvas(700)} ${z.canvas(1080)} ${z2.ratio} ${z3.ratio}');
    final d = Directory('${Engine.dir}/media')..createSync(recursive: true);
    final uri = <String>[];
    for (final n in ['v1.mp4', 'v2.mp4', 'p1.jpg', 'v3.mp4', 'song.mp3']) {
      final f = File('${d.path}/$n');
      f.writeAsBytesSync((await rootBundle.load('assets/demo/$n')).buffer.asUint8List());
      uri.add(Uri.file(f.path).toString());
    }
    final m = [for (final u in uri) await Engine.probe(u)];
    ok('probe', m.every((x) => x != null), m.map((x) => '${x?['type']} ${x?['w']}x${x?['h']} ${x?['srcMs']}').join(' | '));
    final p = Project(name: 'My village trip');
    Store.save(p);
    nav.currentState!.push(MaterialPageRoute(builder: (_) => EditorPage(p)));
    await Future.delayed(const Duration(seconds: 2));
    Ed? e;
    void find(Element x) {
      if (x is StatefulElement && x.state is EditorPageState) e = (x.state as EditorPageState).ed;
      x.visitChildren(find);
    }

    for (var i = 0; i < 60 && e == null; i++) {
      find(nav.currentContext! as Element);
      await Future.delayed(const Duration(milliseconds: 300));
    }
    final ed = e!;
    await ed.addMedia([for (final x in m.take(4)) x!]);
    final w0 = Stopwatch()..start();
    while (!ed.ready.value && w0.elapsed.inSeconds < 40) {
      await Future.delayed(const Duration(milliseconds: 200));
    }
    ok('preview frame', ed.ready.value, '${w0.elapsedMilliseconds} ms');
    await Future.delayed(const Duration(seconds: 2));
    ok('ratio from first clip', ed.p.ratio == '9:16', ed.p.ratio);
    ed.addAudio([m[4]!]);
    ed.select(Sel.none);
    ed.edit(() {
      ed.p.clips[1].tr = 'cube';
      ed.p.clips[1].trMs = 1000;
      ed.p.clips[2].tr = 'whipL';
      ed.p.clips[2].trMs = 700;
      ed.p.clips[3].tr = 'burn';
      ed.p.clips[3].trMs = 800;
      ed.p.clips[0].filter = 'c_teal_orange_cinema';
      ed.p.clips[3].fx = 19;
      ed.p.clips[3].speed = 2;
    });
    ed.addOver({'text': 'మన ఊరు\nమన పండుగ', 'y': 0.22, 'font': 'Ramabhadra'});
    ed.edit(() {
      applyStyle(ed.over!, cinema[10].$3);
      ed.over!.endMs = 4500;
      ed.over!.loop = 1;
    });
    ed.addOver({'kind': 'emoji', 'text': '🔥', 'shadow': false, 'x': 0.8, 'y': 0.7});
    ed.edit(() {
      ed.over!.startMs = 1500;
      ed.over!.endMs = 6000;
    });
    ed.select(Sel.none);
    ed.seek(1800);
    await Future.delayed(const Duration(seconds: 3));
    await _shot('02_editor');
    ed.select(Sel.clip, ed.p.clips[0].id);
    await _shot('03_clip_selected');
    ed.open('filter');
    await _shot('04_filters');
    ed.open('adjust');
    ed.clip!.adj[2] = 0.6;
    ed.live();
    await _shot('05_adjust');
    ed.edit(() => ed.clip!.adj[33] = 0.9);
    ed.select(Sel.clip, ed.p.clips[1].id);
    ed.open('transition');
    ed.seek(ed.p.startOf(1) + 430);
    await _shot('06_transition_cube');
    ed.open('');
    ed.select(Sel.none);
    ed.seek(ed.p.startOf(2) + 300);
    await _shot('07_transition_whip');
    ed.select(Sel.clip, ed.p.clips[3].id);
    ed.open('effect');
    ed.seek(ed.p.startOf(3) + 1500);
    await _shot('08_effects');
    ed.open('speed');
    await _shot('09_speed');
    ed.select(Sel.over, ed.p.overs[0].id);
    ed.seek(1500);
    await _shot('10_text_selected');
    ed.open('text');
    await _shot('11_text_panel');
    ed.select(Sel.audio, ed.p.audio[0].id);
    await _shot('12_audio');
    ed.select(Sel.none);
    // play from the start and see that time moves
    ed.seek(0);
    await Future.delayed(const Duration(seconds: 1));
    ed.toggle();
    await Future.delayed(const Duration(seconds: 5));
    final t = ed.t.value;
    ok('playback moves', t > 300, '${t.round()} ms after 5 s');
    await Engine.pause();
    // real fingers: drag the timeline, trim by the handle, hold and drag a clip, move a song
    final dpr = WidgetsBinding.instance.platformDispatcher.views.first.devicePixelRatio;
    Rect? box(String key) {
      Rect? r;
      void look(Element x) {
        if (x.widget.key == ValueKey(key)) {
          final b = x.findRenderObject() as RenderBox;
          r = b.localToGlobal(Offset.zero) & b.size;
        }
        x.visitChildren(look);
      }

      look(nav.currentContext! as Element);
      return r == null ? null : Rect.fromLTRB(r!.left * dpr, r!.top * dpr, r!.right * dpr, r!.bottom * dpr);
    }

    Future<void> finger(String kind, Offset a, Offset b, int ms) async {
      final ack = File('${Engine.dir}/ack_in');
      if (ack.existsSync()) ack.deleteSync();
      debugPrint('PC:${kind == 'hold' ? 'HOLD' : 'INPUT $kind'} ${a.dx.round()} ${a.dy.round()} ${b.dx.round()} ${b.dy.round()} $ms');
      for (var i = 0; i < 100 && !ack.existsSync(); i++) {
        await Future.delayed(const Duration(milliseconds: 200));
      }
      await Future.delayed(const Duration(milliseconds: 2500));
    }

    ed.seek(1000);
    await Future.delayed(const Duration(seconds: 2));
    var q = box(ed.p.clips[0].id)!;
    final wide = MediaQuery.sizeOf(nav.currentContext!).width * dpr;
    final mid = Offset(wide * 0.6, q.center.dy);
    await finger('swipe', mid, mid - const Offset(300, 0), 900);
    ok('finger: timeline scroll', ed.t.value > 1800, ed.t.value.round());
    ed.seek(ed.p.clips[0].durMs.toDouble() - 200);
    ed.select(Sel.clip, ed.p.clips[0].id);
    await Future.delayed(const Duration(seconds: 2));
    final d0 = ed.p.clips[0].durMs;
    await finger('swipe', box('cr')!.center, box('cr')!.center - const Offset(200, 0), 900);
    ok('finger: trim', ed.p.clips[0].durMs < d0 - 500, '$d0 to ${ed.p.clips[0].durMs}');
    await _shot('12b_trimmed');
    ed.undo();
    ed.select(Sel.none);
    ed.seek(1000);
    await Future.delayed(const Duration(seconds: 2));
    final s0 = ed.p.audio[0].startMs;
    q = box(ed.p.audio[0].id)!;
    await finger('hold', Offset(wide * 0.6, q.center.dy), Offset(wide * 0.6 + 260, q.center.dy), 1500);
    ok('finger: drag song', (ed.p.audio[0].startMs - s0 - 260 / dpr / 64 * 1000).abs() < 400, '$s0 to ${ed.p.audio[0].startMs}');
    ed.undo();
    ed.select(Sel.none);
    final c0 = ed.p.clips[0].id;
    q = box(c0)!;
    await finger('hold', Offset(wide * 0.6, q.center.dy), Offset(wide - 20, q.center.dy), 1500);
    ok('finger: reorder clip', ed.p.clips[0].id != c0, ed.p.clips.indexWhere((x) => x.id == c0));
    if (ed.p.clips[0].id != c0) ed.undo();
    ed.select(Sel.none);
    ed.seek(ed.p.startOf(3) + 1000);
    await Future.delayed(const Duration(seconds: 2));
    q = box(ed.p.clips[3].id)!;
    await finger('swipe', Offset(wide * 0.62, q.center.dy), Offset(wide * 0.62, q.center.dy), 60);
    ok('finger: tap last clip', ed.clip?.id == ed.p.clips[3].id);
    ed.select(Sel.none);
    // layers: two videos over the main one and two more songs, all from 00:00
    ed.ready.value = false;
    ed.addLayers([m[3]!, m[1]!]);
    ed.addAudio([m[4]!, m[4]!]);
    ok('all start at 00:00', ed.p.layers.every((x) => x.startMs == 0) && ed.p.audio.every((x) => x.startMs == 0), '${ed.p.layers.length} videos, ${ed.p.audio.length} songs');
    ed.edit(() {
      ed.p.layers[1].ang = 12;
      ed.p.layers[1].filter = 'bw';
      ed.p.layers[1].ain = 1;
    });
    ed.select(Sel.layer, ed.p.layers[0].id);
    ed.seek(2000);
    final w1 = Stopwatch()..start();
    while (!ed.ready.value && w1.elapsed.inSeconds < 150) {
      await Future.delayed(const Duration(milliseconds: 200));
    }
    ok('layers preview', ed.ready.value && ed.error.value == null, '${w1.elapsedMilliseconds} ms ${ed.error.value ?? ''}');
    await Future.delayed(const Duration(seconds: 4));
    await _shot('12c_layers');
    ed.edit(() => ed.layer!.oy = 0.0);
    await Future.delayed(const Duration(seconds: 3));
    await _shot('12d_layer_moved');
    ed.edit(() => ed.layer!.oy = -0.26);
    ed.edit(() => ed.layer!.adj[4] = 0.4);
    ed.open('adjust');
    await Future.delayed(const Duration(seconds: 2));
    final b0 = box('all')!.center;
    await finger('swipe', b0, b0, 60);
    ok('finger: apply to all', [...ed.p.clips, ...ed.p.layers].every((x) => x.adj[4] == 0.4), '${ed.p.clips.length + ed.p.layers.length} videos');
    await _shot('12i_applied_all');
    ed.undo();
    ed.open('');
    ed.edit(() {
      ed.p.audio[1].volume = 3;
      ed.p.audio[1].snd = 2;
      ed.p.audio[2].volume = 0.5;
      ed.p.audio[2].snd = 6;
    });
    ed.select(Sel.audio, ed.p.audio[1].id);
    ed.open('volume');
    await _shot('12e_volume');
    ed.open('sound');
    await _shot('12f_sound_fx');
    ed.select(Sel.none);
    await _shot('12g_rows');
    q = box(ed.p.layers[0].id)!;
    await finger('hold', Offset(wide * 0.6, q.center.dy), Offset(wide * 0.6 + 260, q.center.dy), 1500);
    ok('finger: drag layer', (ed.p.layers[0].startMs - 260 / dpr / 64 * 1000).abs() < 400, ed.p.layers[0].startMs);
    // magnet: the second video is cut short and the first is dropped a little after it
    ed.edit(() {
      final a = ed.p.layers[1];
      a.outMs = a.inMs + 2000;
      ed.p.layers[0].startMs = 700;
    });
    q = box(ed.p.layers[0].id)!;
    final want = (2300 - 700) * 64 / 1000 * dpr; // would end 0.3 s after the other one
    await finger('hold', Offset(wide * 0.6, q.center.dy), Offset(wide * 0.6 + want, q.center.dy), 1500);
    ok('finger: magnet joins two videos', ed.p.layers[0].startMs == ed.p.layers[1].endMs, '${ed.p.layers[1].endMs} and ${ed.p.layers[0].startMs}');
    await _shot('12h_magnet');
    ed.undo();
    ed.undo();
    ed.seek(500);
    await Future.delayed(const Duration(seconds: 2));
    final t1 = ed.t.value;
    ed.toggle();
    final w9 = Stopwatch()..start();
    while (ed.t.value <= t1 + 300 && w9.elapsed.inSeconds < 75) {
      await Future.delayed(const Duration(milliseconds: 200));
    }
    ok('layers play', ed.t.value > t1 + 100 && ed.error.value == null, '${(ed.t.value - t1).round()} ms after ${w9.elapsed.inSeconds} s');
    await Engine.pause();
    ed.select(Sel.none);
    // split, undo, redo, reorder, delete
    final n = ed.p.clips.length;
    ed.t.value = 1500;
    ed.split();
    ok('split', ed.p.clips.length == n + 1);
    ed.undo();
    ok('undo', ed.p.clips.length == n);
    ed.redo();
    ed.undo();
    final dur = ed.p.durMs, first = ed.p.clips.first.id;
    ed.moveClip(0, 2);
    ok('reorder', ed.p.clips[2].id == first && ed.p.durMs == dur);
    ed.undo();
    await Future.delayed(const Duration(seconds: 2));
    // exports
    for (final (s, f) in const [(720, 30)]) {
      final st = GlobalKey<ExportPageState>();
      await Engine.pause();
      nav.currentState!.push(MaterialPageRoute(builder: (_) => ExportPage(ed.p, key: st)));
      for (var i = 0; i < 60 && st.currentState?.caps == null; i++) {
        await Future.delayed(const Duration(milliseconds: 500));
      }
      final x = st.currentState!;
      x.setState(() {
        x.size = s;
        x.fps = f;
      });
      debugPrint('PC:CAPS ${x.caps}');
      if (math.max<int>(x.caps!['h264'], x.caps!['h265']) < s) {
        log.add('SKIP export $s: this test phone has no encoder for it ${x.caps}');
        debugPrint('PC:${log.last}');
        nav.currentState!.pop();
        await Future.delayed(const Duration(seconds: 1));
        continue;
      }
      await _shot('13_export_$s');
      final sw = Stopwatch()..start();
      await x.start();
      while (x.step == 'work' && sw.elapsed < const Duration(minutes: 20)) {
        await Future.delayed(const Duration(seconds: 1));
        if (sw.elapsed.inSeconds % 30 == 0) debugPrint('PC:PCT ${x.pct}');
      }
      ok('export $s', x.step == 'done', '${x.res} in ${sw.elapsed.inSeconds}s, length ${ed.p.durMs}');
      if (x.step == 'done') File(x.res['path']).copySync('${Engine.dir}/out_$s.mp4');
      if (x.step == 'work') await Engine.cancelExport();
      await _shot('14_export_done_$s');
      nav.currentState!.pop();
      await Future.delayed(const Duration(seconds: 1));
    }
    ed.sync(force: true);
    await _shot('15_back_in_editor');
    nav.currentState!.popUntil((r) => r.isFirst);
    await _shot('16_home');
    ok('project saved', Store.all().any((q) => q.id == p.id && q.clips.length == n));
  } catch (x, st) {
    log.add('FAIL crash $x');
    debugPrint('PC:FAIL crash $x\n$st');
  }
  File('${Engine.dir}/result.txt').writeAsStringSync(log.join('\n'));
  debugPrint('PC:END ${math.max(0, log.where((x) => x.startsWith('FAIL')).length)}');
}

/// Second test phone: every colour look, the cinema titles, the home page.
Future<void> runLooks(GlobalKey<NavigatorState> nav) async {
  final log = <String>[];
  void ok(String n, bool b, [Object? x]) {
    log.add('${b ? 'PASS' : 'FAIL'} $n ${x ?? ''}');
    debugPrint('PC:${log.last}');
  }

  String? bad;
  Engine.events.listen((e) {
    if (e['ev'] == 'error') {
      bad = '${e['msg']}';
      debugPrint('PC:EVENT $e');
    }
  });
  try {
    final m = <Map>[for (final n in ['big1.jpg', 'big2.jpg']) (await Engine.probe(await Library.file('assets/demo/$n')))!];
    final p = Project(name: 'Looks')..clips = [for (final x in m) Shot.fromJson({...x, 'id': newId()})];
    Store.save(p);
    nav.currentState!.push(MaterialPageRoute(builder: (_) => EditorPage(p)));
    await Future.delayed(const Duration(seconds: 6));
    Ed? e;
    void find(Element x) {
      if (x is StatefulElement && x.state is EditorPageState) e = (x.state as EditorPageState).ed;
      x.visitChildren(find);
    }

    find(nav.currentContext! as Element);
    final ed = e!;
    ed.seek(1200);
    ed.select(Sel.clip, ed.p.clips[0].id);
    ed.open('filter');
    await _shot('50_look_none');
    final broken = <String>[];
    var n = 0;
    for (final f in filters.where((f) => f.table)) {
      bad = null;
      ed.edit(() {
        ed.p.clips[0].filter = f.id;
        ed.p.clips[0].fi = 1;
      });
      await Future.delayed(const Duration(milliseconds: 900));
      if (bad != null || ed.error.value != null) broken.add('${f.id}: ${bad ?? ed.error.value}');
      if (n++ % 10 == 0) await _shot('51_${f.id}');
    }
    ok('$n looks on the phone', n > 80 && broken.isEmpty, broken.join(' | '));
    ed.addOver({'text': 'మన ఊరు', 'y': 0.4});
    ed.open('text');
    ed.seek(2500);
    await _shot('60_cinema_titles');
    ed.open('');
    ed.select(Sel.none);
    await _shot('61_editor');
    nav.currentState!.popUntil((r) => r.isFirst);
    await _shot('62_home');
  } catch (x, st) {
    log.add('FAIL crash $x');
    debugPrint('PC:FAIL crash $x\n$st');
  }
  File('${Engine.dir}/result.txt').writeAsStringSync(log.join('\n'));
  debugPrint('PC:END ${log.where((x) => x.startsWith('FAIL')).length}');
}

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'engine.dart';
import 'models.dart';

/// Saves and lists projects.
class Store {
  static Directory get _d => Directory('${Engine.dir}/projects')..createSync(recursive: true);
  static List<Project> all() {
    final l = <Project>[];
    for (final f in _d.listSync().whereType<File>()) {
      if (!f.path.endsWith('.json')) continue;
      try {
        l.add(Project.fromJson(jsonDecode(f.readAsStringSync())));
      } catch (_) {}
    }
    return l..sort((a, b) => b.updated - a.updated);
  }

  static void save(Project p) {
    p.updated = DateTime.now().millisecondsSinceEpoch;
    final f = File('${_d.path}/${p.id}.tmp')..writeAsStringSync(jsonEncode(p.toJson()), flush: true);
    f.renameSync('${_d.path}/${p.id}.json');
  }

  static void delete(Project p) {
    final f = File('${_d.path}/${p.id}.json');
    if (f.existsSync()) f.deleteSync();
  }
}

enum Sel { none, clip, audio, over, layer }

/// The open project: selection, time, undo, and keeping the preview up to date.
class Ed extends ChangeNotifier {
  Project p;
  Ed(this.p) {
    _sub = Engine.events.listen(_event);
  }

  late final StreamSubscription _sub;
  final t = ValueNotifier<double>(0); // playhead, ms
  final playing = ValueNotifier<bool>(false);
  final ready = ValueNotifier<bool>(false);
  final error = ValueNotifier<String?>(null);
  int? textureId;
  Sel sel = Sel.none;
  String selId = '';
  String panel = ''; // the open panel
  bool dragging = false;
  final _undo = <String>[], _redo = <String>[];
  bool _dead = false;

  /// The preview is a little smaller when several videos play at once; the saved video is not.
  int get previewShort => p.layers.isEmpty ? 720 : 540;

  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;
  /// The chosen video: on the main track or on a layer.
  Shot? get clip => sel == Sel.clip ? p.clips.where((c) => c.id == selId).firstOrNull : layer;
  Shot? get layer => sel == Sel.layer ? p.layers.where((c) => c.id == selId).firstOrNull : null;
  int get clipStart => layer?.startMs ?? p.startOf(clipIndex);
  Audio? get audio => sel == Sel.audio ? p.audio.where((c) => c.id == selId).firstOrNull : null;
  Over? get over => sel == Sel.over ? p.overs.where((c) => c.id == selId).firstOrNull : null;
  int get clipIndex => p.clips.indexWhere((c) => c.id == selId);

  void refresh() => notifyListeners();

  void select(Sel s, [String id = '']) {
    if (s != sel || (s == Sel.over && id != selId)) panel = '';
    sel = s;
    selId = id;
    if (s == Sel.none) panel = '';
    notifyListeners();
  }

  void open(String name) {
    panel = name;
    notifyListeners();
  }

  // ---- changes ----
  String? _before;

  /// Call before a change that continues (a slider or a drag); [commit] ends it.
  void begin() => _before ??= jsonEncode(p.toJson());

  void commit() {
    final b = _before;
    _before = null;
    if (b == null) return;
    final a = Map.of(jsonDecode(b) as Map)..remove('updated');
    final n = p.toJson()..remove('updated');
    if (jsonEncode(a) != jsonEncode(n)) {
      _undo.add(b);
      if (_undo.length > 60) _undo.removeAt(0);
      _redo.clear();
    }
    save();
    notifyListeners();
    sync();
  }

  void edit(void Function() f) {
    begin();
    f();
    commit();
  }

  /// While a slider moves: show it at once.
  void live() {
    notifyListeners();
    _looks();
  }

  void _restore(String s) {
    p = Project.fromJson(jsonDecode(s));
    if (clip == null && audio == null && over == null) {
      sel = Sel.none;
      panel = '';
    }
    save();
    notifyListeners();
    sync();
  }

  void undo() {
    if (_undo.isEmpty) return;
    _redo.add(jsonEncode(p.toJson()));
    _restore(_undo.removeLast());
  }

  void redo() {
    if (_redo.isEmpty) return;
    _undo.add(jsonEncode(p.toJson()));
    _restore(_redo.removeLast());
  }

  Timer? _saveT;
  void save() {
    _saveT?.cancel();
    _saveT = Timer(const Duration(milliseconds: 400), () => Store.save(p));
  }

  /// Writes to the phone now, before leaving.
  void flush() {
    _saveT?.cancel();
    Store.save(p);
  }

  // ---- preview ----
  String _shown = '', _shownLooks = '', _ratio = '';
  Timer? _syncT;

  void sync({bool force = false}) {
    if (force) _shown = '';
    _syncT?.cancel();
    _syncT = Timer(const Duration(milliseconds: 30), _sync);
  }

  Future<void> _sync() async {
    if (_dead) return;
    if (p.clips.isEmpty) {
      _shown = '';
      ready.value = false;
      t.value = 0;
      await Engine.close();
      return;
    }
    if (_ratio != '${p.ratio} $previewShort') {
      _ratio = '${p.ratio} $previewShort';
      final (w, h) = p.canvas(previewShort);
      textureId = await Engine.texture(w, h);
      notifyListeners();
    }
    final s = p.structure;
    if (s != _shown) {
      _shown = s;
      final j = p.engine(previewShort);
      _shownLooks = jsonEncode(j);
      error.value = null;
      t.value = math.min(t.value, p.durMs.toDouble());
      await Engine.load(j, math.min(t.value.round(), p.durMs - 1));
    } else {
      _looks();
    }
  }

  void _looks() {
    if (p.clips.isEmpty || p.structure != _shown) return;
    final j = p.engine(previewShort), s = jsonEncode(j);
    if (s == _shownLooks) return;
    _shownLooks = s;
    Engine.looks(j);
  }

  void _event(Map e) {
    switch (e['ev']) {
      case 'pos':
        if (!dragging && playing.value) t.value = (e['ms'] as num).toDouble().clamp(0, p.durMs.toDouble());
      case 'playing':
        playing.value = e['on'];
      case 'state':
        if (e['s'] == 4 && !dragging) t.value = p.durMs.toDouble();
      case 'texture':
        textureId = e['id'];
        notifyListeners();
      case 'frame':
        ready.value = true;
      case 'error':
        playing.value = false;
        _shown = '';
        error.value = '${e['msg'] ?? 'Could not play this video'}';
    }
  }

  void toggle() {
    if (p.clips.isEmpty) return;
    if (playing.value) {
      Engine.pause();
    } else {
      if (t.value >= p.durMs - 40) {
        t.value = 0;
        Engine.seek(0);
      }
      playing.value = true;
      Engine.play();
    }
  }

  bool _wait = false;
  int? _next;

  /// Moves the playhead and shows that frame; many calls in a row are joined.
  void seek(double ms) {
    t.value = ms.clamp(0, p.durMs.toDouble());
    _next = math.min(t.value.round(), math.max(0, p.durMs - 1));
    if (_wait) return;
    _wait = true;
    () async {
      while (_next != null) {
        final n = _next!;
        _next = null;
        await Engine.seek(n);
        await Future.delayed(const Duration(milliseconds: 45));
      }
      _wait = false;
    }();
  }

  void dragStart() {
    dragging = true;
    if (playing.value) Engine.pause();
    playing.value = false;
    Engine.scrub(true);
  }

  void dragEnd() {
    dragging = false;
    Engine.scrub(false);
    seek(t.value);
  }

  // ---- tools ----
  Future<void> addMedia(List<Map> items) async {
    if (items.isEmpty) return;
    edit(() {
      if (p.clips.isEmpty) {
        p.sizeFrom(items.first);
      }
      var at = p.clips.length;
      if (p.clips.isNotEmpty) {
        final i = p.clipAt(t.value.round());
        at = t.value - p.startOf(i) < p.clips[i].durMs / 2 ? i : i + 1;
      }
      final before = p.clips.isEmpty ? '' : p.clips.first.id;
      for (final m in items) {
        final c = Shot.fromJson({...m, 'id': newId()});
        p.clips.insert(at++, c);
        sel = Sel.clip;
        selId = c.id;
      }
      if (before.isEmpty) sel = Sel.none;
      _fix();
    });
  }

  void _fix() {
    if (p.clips.isNotEmpty) p.clips.first.tr = '';
  }

  void split() {
    if (sel == Sel.audio) {
      final a = audio!;
      final d = t.value.round() - a.startMs;
      if (d < 100 || d > a.durMs - 100) return;
      edit(() {
        final b = Audio.fromJson({...a.toJson(), 'id': newId()});
        b.inMs = a.inMs + (d * a.speed).round();
        b.startMs = a.startMs + d;
        b.fadeIn = 0;
        a.outMs = b.inMs;
        a.fadeOut = 0;
        p.audio.add(b);
        selId = b.id;
      });
      return;
    }
    if (p.clips.isEmpty) return;
    final ly = layer;
    final i = p.clipAt(t.value.round());
    final c = ly ?? p.clips[i];
    final d = t.value.round() - (ly?.startMs ?? p.startOf(i));
    if (d < 100 || d > c.durMs - 100) {
      HapticFeedback.heavyImpact();
      return;
    }
    edit(() {
      final b = Shot.fromJson({...c.toJson(), 'id': newId(), 'tr': '', 'trMs': 0});
      final cut = c.inMs + (c.image ? d : (d * c.speed).round());
      b.inMs = cut;
      c.outMs = cut;
      b.fadeIn = 0;
      c.fadeOut = 0;
      b.ain = 0;
      c.aout = 0;
      if (c.image) {
        b.outMs -= b.inMs;
        b.inMs = 0;
      }
      if (ly != null) {
        b.startMs = ly.startMs + d;
        p.layers.insert(p.layers.indexOf(ly) + 1, b);
      } else {
        p.clips.insert(i + 1, b);
        sel = Sel.clip;
      }
      selId = b.id;
    });
    HapticFeedback.mediumImpact();
  }

  void remove() {
    edit(() {
      switch (sel) {
        case Sel.clip:
          p.clips.removeWhere((c) => c.id == selId);
        case Sel.audio:
          p.audio.removeWhere((c) => c.id == selId);
        case Sel.over:
          p.overs.removeWhere((c) => c.id == selId);
        case Sel.layer:
          p.layers.removeWhere((c) => c.id == selId);
        case Sel.none:
      }
      sel = Sel.none;
      panel = '';
      _fix();
      t.value = math.min(t.value, p.durMs.toDouble());
    });
  }

  void duplicate() {
    edit(() {
      switch (sel) {
        case Sel.clip:
          final i = clipIndex;
          final c = Shot.fromJson({...p.clips[i].toJson(), 'id': newId(), 'tr': '', 'trMs': 0});
          p.clips.insert(i + 1, c);
          selId = c.id;
        case Sel.audio:
          final a = Audio.fromJson({...audio!.toJson(), 'id': newId()});
          a.startMs = audio!.endMs;
          p.audio.add(a);
          selId = a.id;
        case Sel.over:
          final o = Over.fromJson({...over!.toJson(), 'id': newId()});
          o.x = math.min(0.9, o.x + 0.05);
          o.y = math.min(0.9, o.y + 0.05);
          p.overs.add(o);
          selId = o.id;
        case Sel.layer:
          final l = Shot.fromJson({...layer!.toJson(), 'id': newId()});
          l.ox = math.min(0.4, l.ox + 0.06);
          l.oy = math.min(0.4, l.oy + 0.06);
          p.layers.add(l);
          selId = l.id;
        case Sel.none:
      }
    });
  }

  void moveClip(int from, int to) {
    if (from == to) return;
    edit(() {
      final c = p.clips.removeAt(from);
      p.clips.insert(to, c);
      _fix();
      t.value = p.startOf(to).toDouble();
    });
    seek(t.value);
  }

  Future<void> freeze() async {
    final i = p.clipAt(t.value.round());
    final c = p.clips[i];
    if (c.image) return;
    final d = t.value.round() - p.startOf(i);
    final u = await Engine.freeze(c.uri, c.inMs + (d * c.speed).round());
    if (u == null) return;
    final m = await Engine.probe(u);
    if (m == null) return;
    edit(() {
      final f = Shot.fromJson({...c.toJson(), ...m, 'id': newId(), 'inMs': 0, 'outMs': 2000, 'speed': 1, 'tr': '', 'trMs': 0, 'ain': 0, 'aout': 0});
      var at = i + 1;
      if (d > 100 && d < c.durMs - 100) {
        final b = Shot.fromJson({...c.toJson(), 'id': newId(), 'tr': '', 'trMs': 0, 'ain': 0});
        b.inMs = c.inMs + (d * c.speed).round();
        c.outMs = b.inMs;
        c.aout = 0;
        p.clips.insert(at, b);
      } else if (d <= 100) {
        at = i;
      }
      p.clips.insert(at, f);
      _fix();
      sel = Sel.clip;
      selId = f.id;
    });
  }

  void addAudio(List<Map> items, {String kind = 'music'}) {
    edit(() {
      // Songs all begin at 00:00, one row under another. A voice begins where it was recorded.
      for (final m in items) {
        var at = kind == 'music' && m['sfx'] != true ? 0 : t.value.round();
        if (at >= p.durMs - 200) at = 0;
        if (m['type'] == 'image' || m['hasAudio'] == false) continue;
        final a = Audio.fromJson({'uri': m['uri'], 'name': m['name'], 'srcMs': m['srcMs'], 'kind': kind, 'startMs': at, 'inMs': m['inMs'] ?? 0, 'outMs': m['outMs'] ?? m['srcMs']});
        if (kind == 'music' && at + a.durMs > p.durMs) {
          a.outMs = math.max(500, p.durMs - at);
          a.fadeOut = math.min(1000, a.durMs ~/ 3);
        }
        p.audio.add(a);
        sel = Sel.audio;
        selId = a.id;
      }
    });
  }

  /// Lip sync: finds where the song is heard in each video and puts the clean song exactly there.
  /// Returns how many videos fitted, and how many were tried.
  Future<(int, int)> lipSync(Audio song) async {
    final todo = [for (final c in p.clips) if (!c.image && c.hasAudio && c.speed == 1 && c.durMs > 1500) c];
    final found = <(Shot, double)>[];
    for (final c in todo) {
      final r = await Engine.sSync(c.uri, c.inMs, c.outMs, song.uri);
      if (r != null && (r['sure'] as num) >= 8) found.add((c, (r['songMs'] as num).toDouble()));
    }
    if (found.isEmpty || _dead) return (0, todo.length);
    edit(() {
      p.audio.removeWhere((a) => a.id == song.id);
      for (final (c, at) in found) {
        final i = p.clips.indexOf(c);
        if (i < 0) continue;
        final from = p.startOf(i), late = math.max(0, -at).round();
        final a = Audio.fromJson({...song.toJson(), 'id': newId(), 'speed': 1, 'fadeIn': 0, 'fadeOut': 0});
        a.startMs = from + late;
        a.inMs = math.max(0, at).round();
        a.outMs = math.min(a.srcMs, a.inMs + c.durMs - late);
        if (a.outMs - a.inMs < 200) continue;
        c.mute = true;
        // a take that goes on where the last one stopped keeps one unbroken song
        final b = p.audio.lastOrNull;
        if (b != null && b.uri == a.uri && (b.endMs - a.startMs).abs() < 3 && (b.outMs - a.inMs).abs() < 12) {
          b.outMs = a.outMs;
          selId = b.id;
        } else {
          p.audio.add(a);
          selId = a.id;
        }
        sel = Sel.audio;
      }
    });
    return (found.length, todo.length);
  }

  /// Videos and photos over the main video. Everything begins at 00:00, one row for each.
  void addLayers(List<Map> items) {
    if (items.isEmpty || p.clips.isEmpty) return;
    edit(() {
      const spots = [(0.22, -0.26), (-0.22, -0.26), (0.22, 0.26), (-0.22, 0.26)];
      for (final m in items) {
        final (x, y) = spots[p.layers.length % 4];
        final c = Shot.fromJson({...m, 'id': newId(), 'startMs': 0, 'zoom': 0.45, 'ox': x, 'oy': y});
        if (c.image) {
          c.outMs = math.max(300, p.durMs);
        } else if (c.durMs > p.durMs) {
          c.outMs = math.max(300, p.durMs);
        }
        p.layers.add(c);
        sel = Sel.layer;
        selId = c.id;
      }
    });
    if (t.value > (layer?.durMs ?? 0)) seek(0);
  }

  /// Puts another file in place of the chosen video or sound; its look, place and length stay.
  void replace(Map m) {
    edit(() {
      final c = clip, a = audio;
      if (c != null) {
        final len = c.durMs;
        final n = Shot.fromJson({...c.toJson(), ...m, 'id': newId(), 'inMs': 0, 'outMs': m['srcMs'], 'speed': m['type'] == 'image' ? 1 : c.speed});
        n.outMs = n.image ? len : math.min(n.srcMs, (len * n.speed).round());
        final l = layer != null ? p.layers : p.clips;
        l[l.indexOf(c)] = n;
        selId = n.id;
      } else if (a != null) {
        final n = Audio.fromJson({...a.toJson(), 'id': newId(), 'uri': m['uri'], 'name': m['name'], 'srcMs': m['srcMs'], 'inMs': m['inMs'] ?? 0, 'outMs': m['outMs'] ?? m['srcMs']});
        n.outMs = math.min(n.outMs, n.inMs + ((a.outMs - a.inMs) / a.speed * n.speed).round());
        p.audio[p.audio.indexOf(a)] = n;
        selId = n.id;
      }
    });
  }

  void addOver(Map m) {
    edit(() {
      var s = t.value.round();
      if (s > p.durMs - 500) s = math.max(0, p.durMs - 3000);
      final o = Over.fromJson({...m, 'id': newId(), 'startMs': s, 'endMs': math.min(math.max(p.durMs, s + 500), s + 3000)});
      p.overs.add(o);
      sel = Sel.over;
      selId = o.id;
    });
  }

  @override
  void dispose() {
    _dead = true;
    _syncT?.cancel();
    if (_saveT?.isActive ?? false) {
      _saveT!.cancel();
      Store.save(p);
    }
    _sub.cancel();
    Engine.close();
    super.dispose();
  }
}

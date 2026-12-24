import 'package:flutter/material.dart';

import 'engine.dart';
import 'export.dart';
import 'library.dart';
import 'models.dart';
import 'panels.dart';
import 'preview.dart';
import 'state.dart';
import 'timeline.dart';
import 'ui.dart';

class EditorPage extends StatefulWidget {
  final Project p;
  final bool sync; // a reel filmed with a song: put the song under the lips at once
  const EditorPage(this.p, {super.key, this.sync = false});
  @override
  State<EditorPage> createState() => EditorPageState();
}

class EditorPageState extends State<EditorPage> {
  late final ed = Ed(widget.p);

  @override
  void initState() {
    super.initState();
    ed.sync();
    if (widget.sync) WidgetsBinding.instance.addPostFrameCallback((_) => lipSync());
  }

  @override
  void dispose() {
    ed.dispose();
    super.dispose();
  }

  bool _syncing = false;

  Future<void> lipSync() async {
    final song = ed.audio ?? ed.p.audio.where((a) => a.kind == 'music').firstOrNull;
    if (song == null || _syncing) return;
    setState(() => _syncing = true);
    try {
      final (ok, all) = await ed.lipSync(song);
      if (!mounted) return;
      toast(context, all == 0
          ? 'Lip sync needs a video in which the song can be heard.'
          : ok == 0
              ? 'This song was not heard in the video. Play it loudly while filming, or move it by hand.'
              : ok < all
                  ? 'Song matched to $ok of $all videos.'
                  : 'The song now matches the lips.');
    } catch (_) {
      if (mounted) toast(context, 'Lip sync could not read this file.');
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  Future<void> _add() async {
    final l = await Engine.pick('media');
    await ed.addMedia(l);
  }

  Future<void> _layers() async {
    final l = await Engine.pick('media');
    ed.addLayers(l);
  }

  bool _swap = false;

  Future<void> _replace() async {
    if (ed.audio != null) {
      _swap = true;
      await _music();
      _swap = false;
      return;
    }
    final l = await Engine.pick('media');
    if (l.isNotEmpty) ed.replace(l.first);
  }

  Future<void> _music() async {
    final l = await Navigator.of(context).push<List<Map>>(MaterialPageRoute(builder: (_) => const MusicPage()));
    if (l == null || l.isEmpty) return;
    ed.audio != null && _swap ? ed.replace(l.first) : ed.addAudio(l);
  }

  Future<void> export() async {
    if (ed.p.clips.isEmpty) return toast(context, 'Add a video or photo first.');
    await Engine.pause();
    ed.select(Sel.none);
    Store.save(ed.p);
    if (!mounted) return;
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => ExportPage(ed.p)));
    ed.sync(force: true); // the preview was closed to give the phone's full power to the export
  }

  void _needClip(String panel) {
    if (ed.p.clips.isEmpty) return;
    if (ed.clip == null) ed.select(Sel.clip, ed.p.clips[ed.p.clipAt(ed.t.value.round())].id);
    ed.open(panel);
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        onPopInvokedWithResult: (did, _) {
          if (did) return;
          if (ed.panel.isNotEmpty) {
            ed.open('');
          } else if (ed.sel != Sel.none) {
            ed.select(Sel.none);
          } else {
            ed.flush();
            Navigator.of(context).pop();
          }
        },
        child: Scaffold(
          backgroundColor: K.bg,
          body: SafeArea(
            child: AnimatedBuilder(
              animation: ed,
              builder: (context, _) => LayoutBuilder(builder: (context, box) {
                final keys = MediaQuery.viewInsetsOf(context).bottom > 0;
                final low = (box.maxHeight * 0.42).clamp(250.0, 400.0);
                final open = ed.panel.isNotEmpty;
                return Column(children: [
                  if (!keys) _top(),
                  Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), child: ed.p.clips.isEmpty ? _empty() : _screen())),
                  if (!keys) _transport(),
                  SizedBox(
                    height: keys ? (box.maxHeight * 0.55).clamp(150.0, low) : low,
                    child: Stack(children: [
                      Column(children: [
                        Expanded(child: ColoredBox(color: const Color(0xFF0F1116), child: Timeline(ed, onAdd: _add))),
                        SizedBox(height: 74, child: _tools()),
                      ]),
                      Positioned.fill(
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 220),
                          switchInCurve: Curves.easeOutCubic,
                          transitionBuilder: (c, a) => SlideTransition(position: Tween(begin: const Offset(0, 1), end: Offset.zero).animate(a), child: c),
                          child: open ? Panel(ed, key: ValueKey(ed.panel)) : const SizedBox(),
                        ),
                      ),
                    ]),
                  ),
                ]);
              }),
            ),
          ),
        ),
      );

  Widget _screen() => ValueListenableBuilder<String?>(
        valueListenable: ed.error,
        builder: (_, e, __) => Stack(fit: StackFit.expand, children: [
          Preview(ed),
          if (e != null)
            Center(
              child: Container(
                margin: const EdgeInsets.all(20),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: const Color(0xEE14161C), borderRadius: BorderRadius.circular(16)),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Text('This file could not be shown. It may be deleted from the Gallery.', textAlign: TextAlign.center),
                  const SizedBox(height: 6),
                  Text(e, maxLines: 2, style: const TextStyle(color: K.dim, fontSize: 10)),
                  TextButton(onPressed: () => ed.sync(force: true), child: const Text('Try again')),
                ]),
              ),
            ),
        ]),
      );

  Widget _empty() => Center(
        child: GestureDetector(
          onTap: _add,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(width: 88, height: 88, decoration: BoxDecoration(color: K.gold, borderRadius: BorderRadius.circular(26)), child: const Icon(Icons.add_rounded, size: 52, color: K.ink)),
            const SizedBox(height: 16),
            const Text('Add videos or photos', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
          ]),
        ),
      );

  Widget _top() => SizedBox(
        height: 52,
        child: Row(children: [
          IconButton(onPressed: () {
              ed.flush();
              Navigator.of(context).pop();
            }, icon: const Icon(Icons.close_rounded), tooltip: 'Close'),
          Expanded(child: Text(ed.p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15.5))),
          TextButton(
            onPressed: ed.p.clips.isEmpty ? null : () => ed.open('ratio'),
            style: TextButton.styleFrom(backgroundColor: K.card, foregroundColor: K.text, minimumSize: const Size(58, 38)),
            child: Text(ed.p.ratio.replaceAll('x', '×')),
          ),
          const SizedBox(width: 8),
          FilledButton.icon(
            onPressed: export,
            style: FilledButton.styleFrom(backgroundColor: K.gold, foregroundColor: K.ink, minimumSize: const Size(98, 38), padding: const EdgeInsets.symmetric(horizontal: 14)),
            icon: const Icon(Icons.ios_share_rounded, size: 18),
            label: const Text('Export', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
          const SizedBox(width: 10),
        ]),
      );

  Widget _transport() => SizedBox(
        height: 48,
        child: Row(children: [
          const SizedBox(width: 14),
          SizedBox(
            width: 106,
            child: ValueListenableBuilder<double>(
              valueListenable: ed.t,
              builder: (_, t, __) => Text.rich(
                TextSpan(text: mmss(t), children: [TextSpan(text: ' / ${mmss(ed.p.durMs)}', style: const TextStyle(color: K.dim))]),
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, fontFeatures: [FontFeature.tabularFigures()]),
              ),
            ),
          ),
          Expanded(
            child: Center(
              child: ValueListenableBuilder<bool>(
                valueListenable: ed.playing,
                builder: (_, on, __) => IconButton(onPressed: ed.toggle, iconSize: 34, tooltip: on ? 'Pause' : 'Play', icon: Icon(on ? Icons.pause_rounded : Icons.play_arrow_rounded)),
              ),
            ),
          ),
          SizedBox(
            width: 120,
            child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              IconButton(onPressed: ed.canUndo ? ed.undo : null, icon: const Icon(Icons.undo_rounded), tooltip: 'Undo'),
              IconButton(onPressed: ed.canRedo ? ed.redo : null, icon: const Icon(Icons.redo_rounded), tooltip: 'Redo'),
            ]),
          ),
          const SizedBox(width: 6),
        ]),
      );

  Widget _tools() {
    final has = ed.p.clips.isNotEmpty;
    VoidCallback? f(VoidCallback v) => has ? v : null;
    List<Widget> l;
    if (ed.clip != null) {
      final c = ed.clip!;
      l = [
        Tool(Icons.content_cut_rounded, 'Split', ed.split),
        if (!c.image) Tool(Icons.speed_rounded, 'Speed', () => ed.open('speed')),
        if (!c.image) Tool(Icons.volume_up_rounded, 'Volume', () => ed.open('volume')),
        if (!c.image && c.hasAudio) Tool(Icons.equalizer_rounded, 'Sound FX', () => ed.open('sound')),
        if (!c.image && c.hasAudio) Tool(Icons.noise_aware_rounded, 'Noise', () => ed.open('noise')),
        Tool(Icons.person_remove_alt_1_rounded, 'Green screen', () => ed.open('key')),
        if (ed.layer == null && ed.clipIndex > 0) Tool(Icons.auto_awesome_motion_rounded, 'Transition', () => ed.open('transition')),
        Tool(Icons.gradient_rounded, 'Fade', () => ed.open('fade')),
        Tool(Icons.animation_rounded, 'Animation', () => ed.open('clipanim')),
        Tool(Icons.auto_fix_high_rounded, 'Effects', () => ed.open('effect')),
        Tool(Icons.filter_vintage_rounded, 'Filters', () => ed.open('filter')),
        Tool(Icons.tune_rounded, 'Adjust', () => ed.open('adjust')),
        Tool(Icons.crop_rotate_rounded, 'Position', () => ed.open('place')),
        if (ed.layer != null) Tool(Icons.opacity_rounded, 'Opacity', () => ed.open('opacity')),
        if (ed.layer != null)
          Tool(Icons.flip_to_front_rounded, 'To front', () => ed.edit(() {
                ed.p.layers.remove(c);
                ed.p.layers.add(c);
              })),
        if (ed.layer == null) Tool(Icons.wallpaper_rounded, 'Background', () => ed.open('background')),
        if (!c.image && ed.layer == null) Tool(Icons.ac_unit_rounded, 'Freeze', ed.freeze),
        if (!c.image && c.hasAudio) Tool(c.mute ? Icons.volume_off_rounded : Icons.volume_mute_rounded, c.mute ? 'Unmute' : 'Mute', () => ed.edit(() => c.mute = !c.mute)),
        if (!c.image && c.hasAudio && !c.mute) Tool(Icons.link_off_rounded, 'Unlink audio', () => _takeSound(c)),
        Tool(Icons.find_replace_rounded, 'Replace', _replace),
        Tool(Icons.copy_rounded, 'Copy', ed.duplicate),
        Tool(Icons.delete_outline_rounded, 'Delete', ed.remove, color: K.red),
      ];
    } else if (ed.audio != null) {
      l = [
        Tool(Icons.volume_up_rounded, 'Volume', () => ed.open('volume')),
        if (ed.audio?.kind == 'music') Tool(_syncing ? Icons.hourglass_top_rounded : Icons.record_voice_over_rounded, _syncing ? 'Working' : 'Lip sync', _syncing ? null : lipSync, color: K.gold),
        Tool(Icons.equalizer_rounded, 'Sound FX', () => ed.open('sound')),
        Tool(Icons.noise_aware_rounded, 'Noise', () => ed.open('noise')),
        Tool(Icons.content_cut_rounded, 'Split', ed.split),
        Tool(Icons.speed_rounded, 'Speed', () => ed.open('speed')),
        Tool(Icons.find_replace_rounded, 'Replace', _replace),
        Tool(Icons.copy_rounded, 'Copy', ed.duplicate),
        Tool(Icons.delete_outline_rounded, 'Delete', ed.remove, color: K.red),
      ];
    } else if (ed.over != null) {
      final o = ed.over!;
      l = [
        if (o.kind == 'text') Tool(Icons.edit_rounded, 'Edit', () => ed.open('text')),
        Tool(Icons.animation_rounded, 'Animation', () => ed.open('overanim')),
        Tool(Icons.opacity_rounded, 'Opacity', () => ed.open('opacity')),
        Tool(Icons.flip_to_front_rounded, 'To front', () => ed.edit(() {
              ed.p.overs.remove(o);
              ed.p.overs.add(o);
            })),
        Tool(Icons.all_inclusive_rounded, 'Full length', () => ed.edit(() {
              o.startMs = 0;
              o.endMs = ed.p.durMs;
            })),
        Tool(Icons.copy_rounded, 'Copy', ed.duplicate),
        Tool(Icons.delete_outline_rounded, 'Delete', ed.remove, color: K.red),
      ];
    } else {
      l = [
        Tool(Icons.content_cut_rounded, 'Edit', f(() => ed.select(Sel.clip, ed.p.clips[ed.p.clipAt(ed.t.value.round())].id))),
        Tool(Icons.picture_in_picture_alt_rounded, 'Add layer', f(_layers)),
        Tool(Icons.music_note_rounded, 'Audio', f(_music)),
        Tool(Icons.mic_rounded, 'Voice', f(() => ed.open('voice'))),
        Tool(Icons.title_rounded, 'Text', f(() {
          ed.addOver({'text': 'Your text', 'y': 0.5});
          ed.open('text');
        })),
        Tool(Icons.emoji_emotions_rounded, 'Stickers', f(() => ed.open('sticker'))),
        Tool(Icons.auto_fix_high_rounded, 'Effects', f(() => _needClip('effect'))),
        Tool(Icons.filter_vintage_rounded, 'Filters', f(() => _needClip('filter'))),
        Tool(Icons.tune_rounded, 'Adjust', f(() => _needClip('adjust'))),
        Tool(Icons.aspect_ratio_rounded, 'Size', f(() => ed.open('ratio'))),
        Tool(Icons.wallpaper_rounded, 'Background', f(() => _needClip('background'))),
      ];
    }
    return Row(children: [
      if (ed.sel != Sel.none)
        InkWell(
          onTap: () => ed.select(Sel.none),
          child: Container(width: 40, color: K.card, alignment: Alignment.center, child: const Icon(Icons.keyboard_arrow_left_rounded, semanticLabel: 'Back')),
        ),
      Expanded(child: ListView(key: ValueKey(ed.sel), scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 4), children: l)),
    ]);
  }

  void _takeSound(Shot c) => ed.edit(() {
        final a = Audio.fromJson({'uri': c.uri, 'name': 'Sound of clip', 'srcMs': c.srcMs, 'startMs': ed.clipStart, 'inMs': c.inMs, 'outMs': c.outMs, 'speed': c.speed, 'volume': c.volume, 'snd': c.snd});
        c.mute = true;
        ed.p.audio.add(a);
        ed.sel = Sel.audio;
        ed.selId = a.id;
      });
}

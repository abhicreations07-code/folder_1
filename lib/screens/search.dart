import 'package:flutter/material.dart';

import '../data.dart';
import '../main.dart';
import '../ui.dart';
import 'lists.dart';
import 'player.dart';
import 'premium.dart';
import 'reels.dart';

/// ఒక search ఫలితం
class _Hit {
  final Section section;
  final int index; // -1 అంటే విభాగమే
  final String group; // MP3 పాటలు, Pre Primary 1 ...
  final bool audio;
  const _Hit(this.section, this.index, this.group, this.audio);
  Item? get item => index >= 0 ? section.items[index] : null;
}

/// యాప్ లోపల వెతకడం: పాటలు, రైమ్స్, కథలు, పాఠాలు
class SearchPage extends StatefulWidget {
  const SearchPage({super.key});
  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final _c = TextEditingController();
  String _q = '';

  static final List<_Hit> _all = () {
    final out = <_Hit>[];
    void add(List<Section> list, String group, bool audio) {
      for (final s in list) {
        out.add(_Hit(s, -1, group, audio));
        for (var i = 0; i < s.items.length && i < 9; i++) {
          out.add(_Hit(s, i, group, audio));
        }
      }
    }

    add(Catalog.audio, 'MP3 పాటలు', true);
    add(Catalog.pp1, 'Pre Primary 1', false);
    add(Catalog.pp2, 'Pre Primary 2', false);
    add(Catalog.stories, 'Story World', false);
    return out;
  }();

  static const _chips = ['చందమామ', 'Twinkle', 'కథలు', 'గణితం', 'English', 'పద్యాలు', 'Rhymes', 'జంతువులు'];

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  List<_Hit> get _results {
    final q = _q.trim().toLowerCase();
    if (q.isEmpty) return const [];
    return _all.where((h) {
      final t = (h.item?.title ?? h.section.name).toLowerCase();
      final extra = '${h.section.name} ${h.section.label} ${h.group}'.toLowerCase();
      return t.contains(q) || extra.contains(q);
    }).toList();
  }

  void _open(_Hit h) {
    FocusScope.of(context).unfocus();
    final s = h.section;
    if (h.index < 0) {
      h.audio ? openAudioList(context, Catalog.audio.indexOf(s)) : openSection(context, s);
      return;
    }
    final it = h.item!;
    if (it.lock && !Store.I.premium) {
      Navigator.push(context, slideRoute(const PremiumPage()));
      return;
    }
    if (h.audio) {
      Navigator.push(context, playerRoute(PlayerPage(section: s, start: h.index)));
    } else {
      Navigator.push(context, slideRoute(ReelsViewer(title: s.name, items: Store.I.itemsOf(s), start: Store.I.itemsOf(s).indexWhere((x) => x.key == h.item?.key).clamp(0, 99))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final res = _results;
    return Scaffold(
      bottomNavigationBar: const BottomBar(),
      appBar: AppBar(
        backgroundColor: C.bg,
        surfaceTintColor: Colors.transparent,
        automaticallyImplyLeading: false,
        titleSpacing: 0,
        toolbarHeight: 64,
        leading: IconButton(icon: const Icon(Icons.arrow_back_rounded, size: 23, color: C.text), onPressed: () => Navigator.maybePop(context)),
        title: Padding(
          padding: const EdgeInsets.only(right: 14),
          child: Container(
            height: 46,
            decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(23), border: Border.all(color: Colors.white12)),
            child: Row(children: [
              const SizedBox(width: 14),
              const Icon(Icons.search_rounded, color: C.sub, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _c,
                  autofocus: true,
                  cursorColor: C.blue,
                  style: const TextStyle(color: C.text, fontSize: 15.5),
                  textInputAction: TextInputAction.search,
                  decoration: const InputDecoration(
                    isCollapsed: true,
                    border: InputBorder.none,
                    hintText: 'పాటలు, కథలు, పాఠాలు వెతకండి...',
                    hintStyle: TextStyle(color: C.dim, fontSize: 14.5),
                  ),
                  onChanged: (v) => setState(() => _q = v),
                ),
              ),
              if (_q.isNotEmpty)
                IconButton(
                  icon: const Icon(Icons.close_rounded, color: C.sub, size: 20),
                  onPressed: () => setState(() {
                    _c.clear();
                    _q = '';
                  }),
                )
              else
                const SizedBox(width: 12),
            ]),
          ),
        ),
      ),
      body: _q.trim().isEmpty ? _suggest() : (res.isEmpty ? _empty() : _list(res)),
    );
  }

  Widget _suggest() {
    return ListView(padding: const EdgeInsets.fromLTRB(16, 14, 16, 24), children: [
      const Text('ఎక్కువగా వెతికేవి', style: TextStyle(color: C.text, fontSize: 16, fontWeight: FontWeight.w700)),
      const SizedBox(height: 12),
      Wrap(spacing: 8, runSpacing: 10, children: [
        for (final c in _chips)
          Pressable(
            onTap: () => setState(() {
              _c.text = c;
              _c.selection = TextSelection.collapsed(offset: c.length);
              _q = c;
            }),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.white12)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.trending_up_rounded, size: 15, color: C.gold),
                const SizedBox(width: 6),
                Text(c, style: const TextStyle(color: C.text, fontSize: 13.5)),
              ]),
            ),
          ),
      ]),
      const SizedBox(height: 26),
      const Text('విభాగాలు', style: TextStyle(color: C.text, fontSize: 16, fontWeight: FontWeight.w700)),
      const SizedBox(height: 10),
      for (final h in _all.where((h) => h.index < 0)) _row(h),
    ]);
  }

  Widget _empty() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(30),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(color: C.card, shape: BoxShape.circle, border: Border.all(color: Colors.white10)),
            child: const Icon(Icons.search_off_rounded, size: 40, color: C.sub),
          ),
          const SizedBox(height: 16),
          Text('"${_q.trim()}" దొరకలేదు', textAlign: TextAlign.center, style: const TextStyle(color: C.text, fontSize: 16, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          const Text('వేరే పేరుతో వెతకండి', style: TextStyle(color: C.sub, fontSize: 13.5)),
        ]),
      ),
    );
  }

  Widget _list(List<_Hit> res) {
    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text('${res.length} ఫలితాలు', style: const TextStyle(color: C.sub, fontSize: 13)),
      ),
      for (final h in res) _row(h),
    ]);
  }

  Widget _row(_Hit h) {
    final it = h.item;
    final title = it?.title ?? h.section.name;
    final sub = it == null ? '${h.group}  •  విభాగం' : '${h.group}  •  ${h.section.name}';
    final lock = (it?.lock ?? h.section.lock) && !Store.I.premium;
    return Pressable(
      onTap: () => _open(h),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.white10)),
        child: Row(children: [
          SizedBox(
            width: 46,
            height: 62,
            child: ThumbBox(
              itemKey: it?.key ?? h.section.key,
              color: it?.color ?? h.section.color,
              emoji: it?.emoji ?? h.section.emoji,
              glyph: it?.glyph ?? '',
              emojiSize: 22,
              radius: 6,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.text, fontSize: 15, fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.sub, fontSize: 12.5)),
            ]),
          ),
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(shape: BoxShape.circle, color: lock ? const Color(0x22E8A33D) : const Color(0x224C7BEA)),
            child: Icon(
              lock ? Icons.lock_outline_rounded : (it == null ? Icons.chevron_right_rounded : (h.audio ? Icons.music_note_rounded : Icons.play_arrow_rounded)),
              size: 19,
              color: lock ? C.gold : const Color(0xFFCFE0FF),
            ),
          ),
          const SizedBox(width: 4),
        ]),
      ),
    );
  }
}

/// Notifications పేజీ
class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});
  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  late final Set<String> _unread;

  @override
  void initState() {
    super.initState();
    // తెరిచినప్పుడు ఏవి కొత్తవో గుర్తు పెట్టుకుని, అన్నీ చదివినట్టు మార్చు
    _unread = {for (final n in Store.I.notes) if (!Store.I.readNotes.contains(n['id'])) n['id'] as String};
    WidgetsBinding.instance.addPostFrameCallback((_) => Store.I.markAllRead());
  }

  static String _ago(int t) {
    final d = DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(t));
    if (d.inMinutes < 1) return 'ఇప్పుడే';
    if (d.inHours < 1) return '${d.inMinutes} ని. క్రితం';
    if (d.inDays < 1) return '${d.inHours} గం. క్రితం';
    if (d.inDays == 1) return 'నిన్న';
    return '${d.inDays} రోజుల క్రితం';
  }

  static (IconData, List<Color>) _look(String k) {
    switch (k) {
      case 'audio':
        return (Icons.music_note_rounded, const [Color(0xFFD9619F), Color(0xFF8E1F5C)]);
      case 'story':
        return (Icons.auto_stories_rounded, const [Color(0xFF5CC27F), Color(0xFF1A5F41)]);
      case 'premium':
        return (Icons.workspace_premium_rounded, const [Color(0xFFF2A541), Color(0xFFA9431F)]);
      case 'hello':
        return (Icons.celebration_rounded, const [Color(0xFF8A6CE8), Color(0xFF40229A)]);
      default:
        return (Icons.campaign_rounded, const [Color(0xFF4E9FE0), Color(0xFF1A4E9A)]);
    }
  }

  void _tap(Map<String, dynamic> n) {
    switch (n['kind']) {
      case 'audio':
        openAudioList(context, 0);
        break;
      case 'story':
        openSections(context, 'Story World', Catalog.stories);
        break;
      case 'premium':
        Navigator.push(context, slideRoute(const PremiumPage()));
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const PageHead('Notifications', blackTop: false),
      bottomNavigationBar: const BottomBar(),
      body: ListenableBuilder(
        listenable: Store.I,
        builder: (context, _) {
          final notes = Store.I.notes;
          if (notes.isEmpty) {
            return const Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.notifications_off_outlined, size: 54, color: C.sub),
                SizedBox(height: 12),
                Text('ఇంకా notifications లేవు', style: TextStyle(color: C.text, fontSize: 16, fontWeight: FontWeight.w600)),
              ]),
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 24),
            children: [
              for (final n in notes) _card(n),
            ],
          );
        },
      ),
    );
  }

  Widget _card(Map<String, dynamic> n) {
    final (icon, g) = _look(n['kind'] as String? ?? '');
    final isNew = _unread.contains(n['id']);
    return Pressable(
      onTap: () => _tap(n),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
        decoration: BoxDecoration(
          color: isNew ? const Color(0xFF16213C) : C.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: isNew ? const Color(0x554C7BEA) : Colors.white10),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: g),
            ),
            child: Icon(icon, color: Colors.white, size: 23),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(
                  child: Text(n['title'] as String? ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.text, fontSize: 15, fontWeight: FontWeight.w700)),
                ),
                if (isNew)
                  Container(
                    margin: const EdgeInsets.only(left: 6),
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(color: C.red, borderRadius: BorderRadius.circular(10)),
                    child: const Text('కొత్తది', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700)),
                  ),
              ]),
              const SizedBox(height: 5),
              Text(n['body'] as String? ?? '', style: const TextStyle(color: Color(0xFFB8C0CE), fontSize: 13, height: 1.45)),
              const SizedBox(height: 7),
              Text(_ago((n['time'] as num?)?.toInt() ?? 0), style: const TextStyle(color: C.dim, fontSize: 11.5)),
            ]),
          ),
        ]),
      ),
    );
  }
}

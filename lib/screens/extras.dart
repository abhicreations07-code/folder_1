import 'package:flutter/material.dart';

import '../data.dart';
import '../ui.dart';
import 'lists.dart';

/// 'c1|te#id' → Pick
Pick? pickFromRef(String ref) {
  final m = RegExp(r'^c(\d)\|(\w+)#').firstMatch(ref);
  final s = Store.I.find(ref);
  if (m == null || s == null) return null;
  return Pick(int.parse(m.group(1)!), m.group(2)!, s);
}

bool _isTe(String t) => t.runes.any((c) => c >= 0x0C00 && c <= 0x0C7F);

/// ఒక వరుస: చిన్న బొమ్మ + పేరు + subtitle
class SongRow extends StatelessWidget {
  final Pick pick;
  final VoidCallback onTap;
  final Widget? trailing;
  const SongRow(this.pick, {super.key, required this.onTap, this.trailing});

  @override
  Widget build(BuildContext context) {
    final s = pick.song;
    final te = _isTe(s.title);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
        child: Row(children: [
          SizedBox(width: 50, height: 50, child: SongArt(s, emojiSize: 22, radius: 8, cover: true)),
          const SizedBox(width: 13),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontFamily: te ? kRam : null,
                      color: C.text,
                      fontSize: te ? 15.5 : 14.5,
                      fontWeight: te ? FontWeight.w400 : FontWeight.w600,
                      height: 1.25)),
              const SizedBox(height: 2),
              Text(s.subtitle.isNotEmpty ? s.subtitle : '${clsName(pick.cls)}  •  ${kSecShort[pick.sec]}',
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: C.sub, fontSize: 12)),
            ]),
          ),
          trailing ?? Icon(Icons.play_circle_fill_rounded, color: C.icon, size: 30),
        ]),
      ),
    );
  }
}

/// History / Downloads — ఒకే రకం జాబితా పేజీ
class _RefListPage extends StatelessWidget {
  final String title;
  final List<String> Function() refs;
  final String empty;
  const _RefListPage({required this.title, required this.refs, required this.empty});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: C.bg,
      appBar: PageHead(title),
      body: ListenableBuilder(
        listenable: Store.I,
        builder: (context, _) {
          final list = [for (final r in refs()) pickFromRef(r)].whereType<Pick>().toList();
          if (list.isEmpty) return EmptyNote(empty);
          return ListView.builder(
            padding: const EdgeInsets.only(top: 6, bottom: 24),
            itemCount: list.length,
            itemBuilder: (_, i) => SongRow(list[i], onTap: () => openPlayer(context, title, list, i)),
          );
        },
      ),
    );
  }
}

class HistoryPage extends StatelessWidget {
  const HistoryPage({super.key});
  @override
  Widget build(BuildContext context) =>
      _RefListPage(title: 'History', refs: () => Store.I.recent, empty: 'No history yet.\nSongs you play will show here.');
}

class DownloadsPage extends StatelessWidget {
  const DownloadsPage({super.key});
  @override
  Widget build(BuildContext context) =>
      _RefListPage(title: 'Downloads', refs: () => Store.I.downloads, empty: 'No downloads yet.\nTap download in the player to save a song.');
}

/// Profile — number, చిన్న లెక్కలు, Subscribe
class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  Widget _stat(String n, String label, IconData ic) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(14), boxShadow: [BoxShadow(color: C.shadow, blurRadius: 14, offset: const Offset(0, 4))]),
        child: Column(children: [
          Icon(ic, size: 20, color: C.icon),
          const SizedBox(height: 8),
          Text(n, style: TextStyle(color: C.text, fontSize: 22, fontWeight: FontWeight.w700)),
          const SizedBox(height: 2),
          Text(label, style: TextStyle(color: C.sub, fontSize: 11.5)),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: C.bg,
      appBar: const PageHead('Profile'),
      body: ListenableBuilder(
        listenable: Store.I,
        builder: (context, _) {
          final st = Store.I;
          final ph = st.phone;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
            children: [
              Center(
                child: Container(
                  width: 92,
                  height: 92,
                  padding: const EdgeInsets.all(3),
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(colors: [Color(0xFFE8A33D), Color(0xFFE53958)]),
                  ),
                  child: Container(
                    decoration: BoxDecoration(shape: BoxShape.circle, color: C.card2),
                    child: Icon(Icons.person_rounded, size: 48, color: C.icon),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Center(
                child: Text(ph == null ? 'Guest' : '+91 ${ph.substring(0, 5)} ${ph.substring(5)}',
                    style: TextStyle(color: C.text, fontSize: 19, fontWeight: FontWeight.w700, letterSpacing: .4)),
              ),
              const SizedBox(height: 4),
              Center(child: Text('Chinnari listener', style: TextStyle(color: C.sub, fontSize: 12.5))),
              const SizedBox(height: 22),
              Row(children: [
                _stat('${st.recent.length}', 'Played', Icons.history_rounded),
                const SizedBox(width: 10),
                _stat('${st.likes.length}', 'Liked', Icons.favorite_rounded),
                const SizedBox(width: 10),
                _stat('${st.downloads.length}', 'Downloads', Icons.download_rounded),
              ]),
              const SizedBox(height: 12),
              _themeRow(),
              const SizedBox(height: 12),
              Pressable(
                onTap: st.toggleSub,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  height: 50,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: st.subscribed ? C.card : C.red, borderRadius: BorderRadius.circular(14)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(st.subscribed ? Icons.notifications_active_rounded : Icons.notifications_none_rounded, color: st.subscribed ? C.text : Colors.white, size: 20),
                    const SizedBox(width: 8),
                    Text(st.subscribed ? 'Subscribed' : 'Subscribe',
                        style: TextStyle(color: st.subscribed ? C.text : Colors.white, fontSize: 15, fontWeight: FontWeight.w700)),
                  ]),
                ),
              ),
              const SizedBox(height: 10),
              _link(context, Icons.history_rounded, 'History', 'Songs you played', const HistoryPage()),
              _link(context, Icons.download_rounded, 'Downloads', 'Saved songs', const DownloadsPage()),
              const SizedBox(height: 22),
              Pressable(
                onTap: () => _logout(context),
                child: Container(
                  height: 50,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0x59E53935)),
                  ),
                  child: const Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.logout_rounded, color: Color(0xFFFF6B6B), size: 20),
                    SizedBox(width: 8),
                    Text('Log out', style: TextStyle(color: Color(0xFFFF6B6B), fontSize: 15, fontWeight: FontWeight.w700)),
                  ]),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  /// Dark / Light switch
  Widget _themeRow() {
    final dark = !C.light;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 6, 8, 6),
      decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(14), boxShadow: [BoxShadow(color: C.shadow, blurRadius: 14, offset: const Offset(0, 4))]),
      child: Row(children: [
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          transitionBuilder: (c, a) => RotationTransition(turns: Tween(begin: .75, end: 1.0).animate(a), child: FadeTransition(opacity: a, child: c)),
          child: Icon(dark ? Icons.dark_mode_rounded : Icons.light_mode_rounded,
              key: ValueKey(dark), color: dark ? const Color(0xFF9DB8FF) : const Color(0xFFF2A93B), size: 22),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(dark ? 'Dark theme' : 'Light theme', style: TextStyle(color: C.text, fontSize: 14.5, fontWeight: FontWeight.w600)),
            Text('Switch between dark and light', style: TextStyle(color: C.sub, fontSize: 12)),
          ]),
        ),
        Switch(
          value: dark,
          activeColor: Colors.white,
          activeTrackColor: C.deepBlue,
          inactiveThumbColor: Colors.white,
          inactiveTrackColor: const Color(0xFFF2A93B),
          trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
          onChanged: (v) {
            C.light = !v;
            Store.I.light = C.light;
            Store.I.save();
            repaintAll();
          },
        ),
      ]),
    );
  }

  Future<void> _logout(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: C.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text('Log out?', style: TextStyle(color: C.text, fontSize: 18, fontWeight: FontWeight.w700)),
        content: Text('You will need your mobile number and OTP to log in again.', style: TextStyle(color: C.sub, fontSize: 14)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text('Cancel', style: TextStyle(color: C.sub))),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Log out', style: TextStyle(color: Color(0xFFFF6B6B), fontWeight: FontWeight.w700))),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    Navigator.of(context).popUntil((r) => r.isFirst);
    Store.I.logout();
  }

  Widget _link(BuildContext context, IconData ic, String t, String sub, Widget page) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Pressable(
        onTap: () => Navigator.push(context, slideRoute(page)),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(14), boxShadow: [BoxShadow(color: C.shadow, blurRadius: 14, offset: const Offset(0, 4))]),
          child: Row(children: [
            Icon(ic, color: C.icon, size: 22),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t, style: TextStyle(color: C.text, fontSize: 14.5, fontWeight: FontWeight.w600)),
                Text(sub, style: TextStyle(color: C.sub, fontSize: 12)),
              ]),
            ),
            Icon(Icons.chevron_right_rounded, color: C.sub),
          ]),
        ),
      ),
    );
  }
}

/// ఏ జాబితా అయినా (Search లో category నొక్కితే)
class PickListPage extends StatelessWidget {
  final String title;
  final List<Pick> picks;
  const PickListPage({super.key, required this.title, required this.picks});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: C.bg,
      appBar: PageHead(title),
      body: picks.isEmpty
          ? const EmptyNote('No songs yet.\nAdd songs in Admin.')
          : ListView.builder(
              padding: const EdgeInsets.only(top: 6, bottom: 24),
              itemCount: picks.length,
              itemBuilder: (_, i) => SongRow(picks[i], onTap: () => openPlayer(context, title, picks, i)),
            ),
    );
  }
}

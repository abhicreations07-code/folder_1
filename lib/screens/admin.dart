import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_compress/video_compress.dart';

import '../audio.dart';
import '../cloud.dart';
import '../cloud_config.dart';
import '../data.dart';
import '../faststart.dart';
import '../ui.dart';
import 'lessons_admin.dart';
import 'show_hide_admin.dart';
import 'stats.dart';

Future<String?> _pickImage([double maxW = 1080, int q = 85]) async {
  // చిన్న file — upload వేగంగా, app లో వెంటనే కనిపిస్తుంది (thumbnail 700 / cover 1000 / reels 1080 వెడల్పు)
  final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: maxW, imageQuality: q);
  if (x == null) return null;
  return Store.I.keepFile(x.path);
}

Future<String?> _pickAudio() async {
  // కొన్ని phones లో mp3 'audio/*' గా రాదు — అందుకే అన్ని files చూపిస్తాం
  const group = XTypeGroup(label: 'audio', mimeTypes: ['audio/*', 'application/octet-stream', '*/*']);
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

  bool _sent = false; // OTP పంపామా
  bool _useKey = true; // admin key దారి (R2) — OTP అవసరం లేదు
  String? _otpErr;

  void _sendOtp() {
    setState(() {
      _busy = true;
      _otpErr = null;
    });
    Cloud.sendAdminOtp(
      onSent: () {
        if (!mounted) return;
        setState(() {
          _busy = false;
          _sent = true;
        });
        toast(context, 'OTP sent to 8184995371');
      },
      onError: (e) {
        if (!mounted) return;
        setState(() {
          _busy = false;
          _otpErr = e;
        });
      },
      onDone: () {
        if (!mounted) return;
        setState(() => _busy = false);
        toast(context, 'Admin unlocked ✓  LIVE');
      },
    );
  }

  Future<void> _verifyOtp() async {
    final c = _pinC.text.trim();
    if (c.length < 6) {
      setState(() => _otpErr = 'Enter the 6-digit OTP');
      return;
    }
    setState(() {
      _busy = true;
      _otpErr = null;
    });
    final ok = await Cloud.verifyAdminOtp(c);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (!ok) _otpErr = 'Wrong OTP. Please try again.';
    });
    _pinC.clear();
    if (ok) toast(context, 'Admin unlocked ✓  LIVE');
  }

  Widget _keyView() {
    final step = _useKey ? 'key' : (_sent ? 'otp' : 'send');
    String title = 'Admin login';
    String note = 'An SMS OTP will be sent to your number 8184995371.';
    if (step == 'otp') note = 'Type the 6-digit OTP sent to 8184995371.';
    if (step == 'key') note = 'Enter the admin key once.';
    final btn = step == 'send' ? 'Send OTP' : (step == 'otp' ? 'Verify OTP' : 'Open Admin Panel');
    final onBtn = step == 'send' ? _sendOtp : (step == 'otp' ? _verifyOtp : _claim);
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
              child: Icon(step == 'key' ? Icons.key_rounded : Icons.sms_rounded, size: 34, color: const Color(0xFF2A1604)),
            ),
            const SizedBox(height: 18),
            Text(title, style: TextStyle(color: C.text, fontSize: 20, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Text(note, textAlign: TextAlign.center, style: TextStyle(color: C.sub, fontSize: 13, height: 1.4)),
            const SizedBox(height: 20),
            if (step != 'send')
              SizedBox(
                width: 240,
                child: TextField(
                  controller: _pinC,
                  obscureText: step == 'key',
                  keyboardType: step == 'otp' ? TextInputType.number : TextInputType.text,
                  maxLength: step == 'otp' ? 6 : null,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: C.text, fontSize: 22, letterSpacing: step == 'otp' ? 8 : 2, fontWeight: FontWeight.w700),
                  decoration: InputDecoration(
                    counterText: '',
                    hintText: step == 'otp' ? '••••••' : 'Admin key',
                    filled: true,
                    fillColor: C.card,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                  ),
                  onSubmitted: (_) => onBtn(),
                ),
              ),
            if (_otpErr != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(_otpErr!, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFE53935), fontSize: 12.5)),
              ),
            const SizedBox(height: 16),
            Pressable(
              onTap: _busy ? null : onBtn,
              child: Container(
                width: 240,
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: C.gold, borderRadius: BorderRadius.circular(12)),
                child: _busy
                    ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Color(0xFF2A1604)))
                    : Text(btn, style: const TextStyle(color: Color(0xFF2A1604), fontSize: 15.5, fontWeight: FontWeight.w800)),
              ),
            ),
            const SizedBox(height: 10),
            if (step == 'otp')
              TextButton(onPressed: _busy ? null : _sendOtp, child: Text('Resend OTP', style: TextStyle(color: C.sub))),
            TextButton(
              onPressed: () => setState(() {
                _useKey = !_useKey;
                _otpErr = null;
                _pinC.clear();
              }),
              child: Text(_useKey ? 'Use SMS OTP' : 'Use admin key instead', style: TextStyle(color: C.sub, fontSize: 12.5)),
            ),
          ]),
        ),
      ),
    );
  }

  void _submit() {
    final p = _pinC.text.trim();
    if (p.length < 4) {
      toast(context, 'Enter a 4-digit PIN');
      return;
    }
    if (Store.I.pin == null) {
      Store.I.pin = p;
      Store.I.save();
      setState(() => _open = true);
    } else if (Store.I.pin == p) {
      setState(() => _open = true);
    } else {
      toast(context, 'Wrong PIN');
    }
    _pinC.clear();
  }

  bool _busy = false;

  /// Admin number తో login అయిన phone — మొదటిసారి admin key ఒక్కసారి
  Future<void> _claim() async {
    final k = _pinC.text.trim();
    if (k.isEmpty) return;
    setState(() => _busy = true);
    final ok = await Cloud.claimAdmin(k);
    if (!mounted) return;
    setState(() => _busy = false);
    _pinC.clear();
    toast(context, ok ? 'Admin unlocked ✓  LIVE' : 'Wrong admin key');
  }

  @override
  Widget build(BuildContext context) {
    if (Cloud.ready && Cloud.admin) return const _AdminPanel(); // server admin — నేరుగా
    if (_open) return const _AdminPanel();
    if (Cloud.ready && kAdminPhones.contains(Store.I.phone)) return _keyView();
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
            Text(first ? 'Set a new PIN' : 'Enter PIN', style: TextStyle(color: C.text, fontSize: 20, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Text(first ? 'A 4-digit PIN so children cannot change songs' : 'To manage songs, MP3s and images',
                textAlign: TextAlign.center, style: TextStyle(color: C.sub, fontSize: 13)),
            const SizedBox(height: 20),
            SizedBox(
              width: 200,
              child: TextField(
                controller: _pinC,
                keyboardType: TextInputType.number,
                obscureText: true,
                maxLength: 6,
                textAlign: TextAlign.center,
                style: TextStyle(color: C.text, fontSize: 24, letterSpacing: 10, fontWeight: FontWeight.w700),
                decoration: InputDecoration(
                  counterText: '',
                  filled: true,
                  fillColor: C.card,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: C.soft2)),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: C.soft2)),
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
                decoration: BoxDecoration(color: C.sel, borderRadius: BorderRadius.circular(12)),
                child: Text(first ? 'Save PIN' : 'Open', style: TextStyle(color: C.onSel, fontSize: 15.5, fontWeight: FontWeight.w700)),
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
  final Set<String> _openRows = {}; // ▼ నొక్కి తెరిచిన పాటలు
  final _ap = Audio(); // Admin లోనే పాట విని చూడడానికి
  String? _playingId;

  @override
  void initState() {
    super.initState();
    _ap.onPlayerComplete.listen((_) {
      if (mounted) setState(() => _playingId = null);
    });
  }

  @override
  void dispose() {
    _ap.dispose();
    super.dispose();
  }

  Future<void> _preview(Song s) async {
    if (!s.hasAudio) return;
    if (_playingId == s.id) {
      await _ap.stop();
      setState(() => _playingId = null);
      return;
    }
    await _ap.stop();
    setState(() => _playingId = s.id);
    try {
      await _ap.playSrc(s.media!);
    } catch (_) {
      if (mounted) setState(() => _playingId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: PageHead('Admin Panel', back: false, groove: true, actions: [
        IconButton(
          tooltip: 'Lessons',
          icon: Icon(Icons.video_library_rounded, color: C.text),
          onPressed: () => Navigator.push(context, slideRoute(const LessonsAdmin())),
        ),
        IconButton(
          tooltip: 'Stats',
          icon: Icon(Icons.bar_chart_rounded, color: C.text),
          onPressed: () => Navigator.push(context, slideRoute(const StatsPage())),
        ),
        // LIVE: server కి connect అయి ఉంటే ఆకుపచ్చ, లేకపోతే phone లో మాత్రమే
        Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: Cloud.ready ? const Color(0x2622C55E) : const Color(0x26E53935),
              borderRadius: BorderRadius.circular(99),
              border: Border.all(color: Cloud.ready ? const Color(0xFF22C55E) : const Color(0xFFE53935)),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Container(width: 8, height: 8, decoration: BoxDecoration(shape: BoxShape.circle, color: Cloud.ready ? const Color(0xFF22C55E) : const Color(0xFFE53935))),
              const SizedBox(width: 6),
              Text(Cloud.ready ? 'LIVE' : 'OFFLINE',
                  style: TextStyle(color: Cloud.ready ? const Color(0xFF22C55E) : const Color(0xFFE53935), fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: .8)),
            ]),
          ),
        ),
        TextButton(
          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ShowHideAdmin())),
          child: const Text('Show/Hide', style: TextStyle(color: C.gold, fontWeight: FontWeight.w600)),
        ),
        TextButton(
          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const HubThumbsAdmin())),
          child: const Text('Home', style: TextStyle(color: C.gold, fontWeight: FontWeight.w600)),
        ),
        TextButton(
          onPressed: () => setState(() => _banners = !_banners),
          child: Text(_banners ? 'Songs' : 'Banners', style: const TextStyle(color: C.gold, fontWeight: FontWeight.w600)),
        ),
        const SizedBox(width: 6),
      ]),
      floatingActionButton: _banners
          ? FloatingActionButton.extended(
              backgroundColor: C.gold,
              foregroundColor: const Color(0xFF2A1604),
              // ఉన్న పాటల్లోంచి ఒకటి ఎంచుకుంటే — ఆ పాట బొమ్మ, పేరుతో కొత్త banner
              onPressed: () async {
                final id = await _BannerAdmin._pickSong(context, null, title: 'Add banner — choose a song');
                if (id == null) return;
                Store.I.addBanner();
                final n = Store.I.bannerCount - 1;
                Store.I.bannerSong['$n'] = id;
                final ls = _BannerAdmin._linkedSong(n);
                if (ls != null) Store.I.bannerTitle['$n'] = ls.title;
                Store.I.putBanners();
                if (context.mounted) showDone(context, 'Banner added', message: 'It shows that song\'s image and plays it.');
              },
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add banner', style: TextStyle(fontWeight: FontWeight.w700)),
            )
          : FloatingActionButton.extended(
              backgroundColor: C.gold,
              foregroundColor: const Color(0xFF2A1604),
              onPressed: _add,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add song', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
      // const వద్దు — Store మారగానే banner list కూడా వెంటనే మారాలి
      body: ListenableBuilder(listenable: Store.I, builder: (context, _) => _banners ? _BannerAdmin() : _songs()),
    );
  }

  // పాటలు box కాకపోతే — బాల గేయాలు విభాగం చూపించం
  List<Sec> get _secsHere => [for (final x in kSecs) if (x.id != 'bg') x];

  Widget _songs() {
    final list = Store.I.songs(_cls, _sec);
    // పైన 1 2 3 4 5 మాత్రమే ఆగి ఉంటాయి — కింద అంతా (విభాగాలు, sizes, పాటలు) కలిసి scroll
    return Column(children: [
      const SizedBox(height: 6),
      ClassPicker(
        value: _cls,
        special: true,
        patalu: true,
        onChanged: (c) => setState(() {
          _cls = c;
          if (c == -2) {
            _sec = 'bg'; // పాటలు box = బాల గేయాలు మాత్రమే
          } else if (_sec == 'bg') {
            _sec = 'te';
          }
        }),
      ),
      const SizedBox(height: 10),
      Expanded(
        child: PullRefresh(
          child: ReorderableListView.builder(
            buildDefaultDragHandles: false,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(0, 0, 0, 90),
            header: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            // విభాగాలు — పూర్తి పేర్లు, పక్కకి swipe; అక్షరాలు కట్ కావు
            if (_cls != -2) SizedBox(
              height: 44,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                itemCount: _secsHere.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) {
                  final on = _sec == _secsHere[i].id;
                  return Pressable(
                    onTap: () => setState(() => _sec = _secsHere[i].id),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(22),
                        gradient: LinearGradient(colors: on ? _secsHere[i].grad : [C.card2, C.card]),
                        border: Border.all(color: on ? const Color(0x40FFFFFF) : C.soft2),
                        boxShadow: on ? [BoxShadow(color: _secsHere[i].grad.last.withOpacity(.45), blurRadius: 12, offset: const Offset(0, 4))] : null,
                      ),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Text(_secsHere[i].name, maxLines: 1, style: TextStyle(color: on ? Colors.white : C.text, fontSize: 13.5, fontWeight: FontWeight.w600)),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                          decoration: BoxDecoration(color: on ? const Color(0x33FFFFFF) : C.soft, borderRadius: BorderRadius.circular(10)),
                          child: Text('${Store.I.songs(_cls, _secsHere[i].id).length}', style: TextStyle(color: on ? Colors.white : C.sub, fontSize: 11.5, fontWeight: FontWeight.w700)),
                        ),
                      ]),
                    ),
                  );
                },
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(14, 10, 14, 0),
              child: SizeGuide(items: [
                GuideItem('Thumbnail', '700 × 1000', 'Home rows, See all, Search', 700 / 1000),
                GuideItem('Cover', '1000 × 1000', 'Audio player', 1),
                GuideItem('Reels', '1080 × 2340', 'Music Flow (9:19.5)', 1080 / 2340),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
              child: Text('Tap to open · Hold & drag to reorder · Swipe to move', maxLines: 1, style: TextStyle(color: C.dim, fontSize: 10)),
            ),
              if (list.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(30),
                  child: Text('No songs in this section', textAlign: TextAlign.center, style: TextStyle(color: C.sub)),
                ),
            ]),
            itemCount: list.length,
            onReorder: (a, b) => Store.I.move(_cls, _sec, a, b),
            itemBuilder: (_, i) => Padding(
              key: ValueKey(list[i].id),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: _row(list[i], i),
            ),
          ),
        ),
      ),
    ]);
  }

  Widget _row(Song s, int i) {
    // పట్టుకుని (long-press) పైకి / కిందకి జరపవచ్చు; పక్కకి swipe చేస్తే వేరే తరగతి / విభాగంలోకి మార్చవచ్చు
    return ReorderableDelayedDragStartListener(
      key: ValueKey(s.id),
      index: i,
      child: Dismissible(
        key: ValueKey('sw_${s.id}'),
        direction: DismissDirection.horizontal,
        background: _swipeBg(Alignment.centerLeft),
        secondaryBackground: _swipeBg(Alignment.centerRight),
        confirmDismiss: (_) async {
          await _moveSheet(s);
          return false;
        },
        child: _rowBody(s, i),
      ),
    );
  }

  Widget _swipeBg(Alignment a) => Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 18),
        alignment: a,
        decoration: BoxDecoration(color: C.gold.withOpacity(.25), borderRadius: BorderRadius.circular(12)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.swap_horiz_rounded, color: C.gold),
          const SizedBox(width: 6),
          Text('Move', style: TextStyle(color: C.gold, fontWeight: FontWeight.w700)),
        ]),
      );

  /// వేరే తరగతి / విభాగం ఎంచుకుని మార్చడం
  Future<void> _moveSheet(Song s) async {
    var toC = _cls == -1 ? 1 : _cls;
    var toS = _sec;
    final ok = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: C.card,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
      builder: (ctx) => StatefulBuilder(builder: (ctx, set) {
        Widget chip(String t, bool on, VoidCallback f) => Padding(
              padding: const EdgeInsets.only(right: 8, bottom: 8),
              child: ChoiceChip(label: Text(t), selected: on, onSelected: (_) => set(f)),
            );
        return Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Move "${s.title}"', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: C.text, fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 14),
            Text('Class', style: TextStyle(color: C.sub, fontSize: 12.5)),
            const SizedBox(height: 6),
            Wrap(children: [
              chip('♪ Patalu', toC == -2, () {
                toC = -2;
                toS = 'bg';
              }),
              for (var c = 1; c <= 5; c++)
                chip('Class $c', toC == c, () {
                  toC = c;
                  if (toS == 'bg') toS = 'te';
                }),
              chip('★ Special', toC == 0, () {
                toC = 0;
                if (toS == 'bg') toS = 'te';
              }),
            ]),
            if (toC != -2) ...[
              const SizedBox(height: 8),
              Text('Section', style: TextStyle(color: C.sub, fontSize: 12.5)),
              const SizedBox(height: 6),
              Wrap(children: [for (final x in kSecs) if (x.id != 'bg') chip(kSecShort[x.id]!, toS == x.id, () => toS = x.id)]),
            ],
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton(
                style: FilledButton.styleFrom(backgroundColor: C.gold, foregroundColor: const Color(0xFF2A1604)),
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Move here', style: TextStyle(fontWeight: FontWeight.w800)),
              ),
            ),
          ]),
        );
      }),
    );
    if (ok == true) {
      Store.I.transfer(_cls, _sec, s, toC, toS);
      if (mounted) {
        setState(() {});
        toast(context, toC == -2 ? 'Moved to Patalu' : 'Moved to ${clsName(toC)} - ${kSecShort[toS]}');
      }
    }
  }

  Widget _rowBody(Song s, int i) {
    Future<void> upMp3() async {
      final had = s.hasAudio;
      final p = await _send(await _pickAudio(), 'audio');
      if (p == null) return;
      s.media = p;
      await _save(s, had ? 'Successfully replaced MP3' : 'Successfully uploaded MP3');
    }

    Future<void> upThumb() async {
      final had = s.thumb != null;
      final p = await _send(await _pickImage(700, 85), 'thumbs');
      if (p == null) return;
      s.thumb = p;
      await _save(s, had ? 'Successfully replaced thumbnail' : 'Successfully uploaded thumbnail');
    }

    Future<void> upCover() async {
      final had = s.cover != null;
      final p = await _send(await _pickImage(1000, 85), 'covers');
      if (p == null) return;
      s.cover = p;
      await _save(s, had ? 'Successfully replaced cover' : 'Successfully uploaded cover');
    }

    Future<void> upReel() async {
      final had = s.reel != null;
      final p = await _send(await _pickImage(1080, 82), 'reels');
      if (p == null) return;
      s.reel = p;
      await _save(s, had ? 'Successfully replaced reels image' : 'Successfully uploaded reels image');
    }

    // పాట video — 720p కి చిన్నగా చేసి, మొదటి seconds రాగానే play అయ్యేలా పంపుతుంది
    Future<void> upVideo() async {
      if (Cloud.ready && !Cloud.admin) {
        await _send('', 'videos');
        return;
      }
      final x = await ImagePicker().pickVideo(source: ImageSource.gallery);
      if (x == null || !mounted) return;
      final had = s.video != null;
      var path = x.path;
      try {
        path = await withUploadPopup(context, 'Preparing video…', (progress) async {
          final sub = VideoCompress.compressProgress$.subscribe((p) => progress((p / 100).clamp(0.0, 1.0).toDouble()));
          try {
            final info = await VideoCompress.compressVideo(x.path, quality: VideoQuality.Res1280x720Quality, deleteOrigin: false, includeAudio: true, frameRate: 30).timeout(const Duration(minutes: 6), onTimeout: () {
              VideoCompress.cancelCompression();
              return null;
            });
            final f = info?.file;
            if (f != null && await f.exists() && await f.length() > 0 && await f.length() < await File(x.path).length()) return f.path;
          } catch (_) {
            // చిన్నగా చేయలేకపోతే అసలు video నే
          } finally {
            sub.unsubscribe();
          }
          return x.path;
        });
        path = await fastStart(path);
      } catch (_) {}
      // internet లేకపోతే ఈ phone లోనే ఉంచుతాం
      if (!Cloud.ready) path = await Store.I.keepFile(path);
      final p = await _send(path, 'videos');
      if (p == null) return;
      s.video = p;
      await _save(s, had ? 'Successfully replaced video' : 'Successfully uploaded video');
    }

    // ఒక్కో పని — icon + పేరు, ఉంటే ఆకుపచ్చ ✓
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

    final open = _openRows.contains(s.id);
    final playing = _playingId == s.id;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: C.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: open ? C.gold.withOpacity(.5) : C.soft2),
        boxShadow: [BoxShadow(color: C.shadow, blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Column(children: [
        // చిన్న వరుస — నొక్కితే కింద అన్నీ తెరుచుకుంటాయి
        InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => setState(() => open ? _openRows.remove(s.id) : _openRows.add(s.id)),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 4, 8),
            child: Row(children: [
              SizedBox(width: 40, child: AspectRatio(aspectRatio: 700 / 1000, child: SongArt(s, emojiSize: 18, radius: 7))),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s.title, maxLines: 2, style: TextStyle(color: C.text, fontSize: 14.5, fontWeight: FontWeight.w700, height: 1.3)),
                  const SizedBox(height: 3),
                  Row(children: [
                    Icon(s.hasAudio ? Icons.graphic_eq_rounded : Icons.error_outline_rounded, size: 13, color: s.hasAudio ? C.green : C.gold),
                    const SizedBox(width: 4),
                    Text(s.hasAudio ? 'MP3 ready' : 'No MP3 yet', style: TextStyle(color: s.hasAudio ? C.green : C.gold, fontSize: 11.5, fontWeight: FontWeight.w600)),
                  ]),
                ]),
              ),
              // పాట విని చూడడానికి ▶
              if (s.hasAudio)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: () => _preview(s),
                  icon: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: playing ? C.gold : C.soft),
                    child: Icon(playing ? Icons.stop_rounded : Icons.play_arrow_rounded, size: 21, color: playing ? const Color(0xFF2A1604) : C.text),
                  ),
                ),
              // ▼ తెరవడం
              AnimatedRotation(
                turns: open ? .5 : 0,
                duration: const Duration(milliseconds: 220),
                child: Icon(Icons.keyboard_arrow_down_rounded, size: 26, color: C.sub),
              ),
              ReorderableDragStartListener(index: i, child: Padding(padding: const EdgeInsets.fromLTRB(6, 8, 6, 8), child: Icon(Icons.drag_indicator_rounded, color: C.dim))),
            ]),
          ),
        ),
        // తెరిస్తే — upload buttons, edit / delete
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          alignment: Alignment.topCenter,
          child: !open
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 10),
                  child: Column(children: [
                    if (s.subtitle.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(left: 2, bottom: 8),
                        child: Align(alignment: Alignment.centerLeft, child: Text(s.subtitle, style: TextStyle(color: C.sub, fontSize: 12.5))),
                      ),
                    Row(children: [
                      act(Icons.library_music_rounded, 'MP3', s.hasAudio, upMp3),
                      const SizedBox(width: 6),
                      act(Icons.image_outlined, 'Thumbnail', s.thumb != null, upThumb),
                      const SizedBox(width: 6),
                      act(Icons.crop_square_rounded, 'Cover', s.cover != null, upCover),
                      const SizedBox(width: 6),
                      act(Icons.smartphone_rounded, 'Reels', s.reel != null, upReel),
                      const SizedBox(width: 6),
                      act(Icons.smart_display_outlined, 'Video', s.video != null, upVideo),
                      const SizedBox(width: 2),
                        PopupMenuButton<String>(
                          color: C.card2,
                          icon: Icon(Icons.more_vert_rounded, color: C.sub),
                          onSelected: (v) async {
                            if (v == 'name') {
                              final r = await _askTwo('Title & Subtitle', s.title, s.subtitle);
                              if (r != null && r[0].isNotEmpty) {
                                setState(() {
                                  s.title = r[0];
                                  s.subtitle = r[1];
                                });
                                await _save(s, 'Successfully updated title');
                              }
                            } else if (v == 'cover') {
                              s.cover = null;
                              Store.I.putSong(_cls, _sec, s);
                            } else if (v == 'video') {
                              s.video = null;
                              await _save(s, 'Video removed');
                            } else if (v == 'img') {
                              s.thumb = null;
                              Store.I.putSong(_cls, _sec, s);
                            } else if (v == 'del') {
                              final ok = await showDialog<bool>(
                                context: context,
                                builder: (c) => AlertDialog(
                                  backgroundColor: C.card,
                                  title: Text('Delete this song?', style: TextStyle(color: C.text)),
                                  content: Text('"${s.title}" will be removed.', style: TextStyle(color: C.sub)),
                                  actions: [
                                    TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
                                    TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete', style: TextStyle(color: C.red))),
                                  ],
                                ),
                              );
                              if (ok == true) Store.I.removeSong(_cls, _sec, s);
                            }
                          },
                          itemBuilder: (_) => [
                            const PopupMenuItem(value: 'name', child: Text('Edit title / subtitle')),
                            if (s.cover != null) const PopupMenuItem(value: 'cover', child: Text('Remove cover')),
                            if (s.thumb != null) const PopupMenuItem(value: 'img', child: Text('Remove thumbnail')),
                            if (s.video != null) const PopupMenuItem(value: 'video', child: Text('Remove video')),
                            const PopupMenuItem(value: 'del', child: Text('Delete song', style: TextStyle(color: C.red))),
                          ],
                        ),
                    ]),
                    Padding(
                      padding: const EdgeInsets.only(top: 6, left: 2),
                      child: Text('Thumbnail 700×1000  ·  Cover 1000×1000  ·  Reels 1080×2340', maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: C.dim, fontSize: 10.5)),
                    ),
                  ]),
                ),
        ),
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
        title: Text(title, style: TextStyle(color: C.text, fontSize: 18)),
        content: TextField(
          controller: c,
          autofocus: true,
          style: TextStyle(color: C.text),
          decoration: InputDecoration(hintText: 'Song title', hintStyle: TextStyle(color: C.dim)),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(d, c.text.trim()), child: const Text('OK', style: TextStyle(color: C.gold))),
        ],
      ),
    );
  }

  Future<List<String>?> _askTwo(String head, String t0, String s0) {
    final t = TextEditingController(text: t0);
    final st = TextEditingController(text: s0);
    InputDecoration dec(String h) => InputDecoration(
          labelText: h,
          labelStyle: TextStyle(color: C.dim),
          filled: true,
          fillColor: C.card2,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
        );
    return showDialog<List<String>>(
      context: context,
      builder: (d) => AlertDialog(
        backgroundColor: C.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(head, style: TextStyle(color: C.text, fontSize: 17)),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: t, autofocus: true, style: TextStyle(color: C.text, fontFamily: kRam, fontSize: 17), decoration: dec('Title')),
          const SizedBox(height: 10),
          TextField(controller: st, style: TextStyle(color: C.text), decoration: dec('Subtitle')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(d, [t.text.trim(), st.text.trim()]), child: const Text('OK', style: TextStyle(color: C.gold))),
        ],
      ),
    );
  }

  /// Server ఉంటే: ఫైల్ server కి (% popup తో), phone లో ఉంచం
  Future<String?> _send(String? local, String folder) async {
    if (local == null) return null;
    if (!Cloud.ready) return local; // internet లేకపోతే ఈ phone లో
    if (!Cloud.admin) {
      await showDone(context, 'Admin login needed', message: 'Login with the admin number OTP to upload to the server.', ok: false);
      return null;
    }
    try {
      final url = await withUploadPopup(context, folder == 'audio' ? 'Uploading MP3…' : folder == 'videos' ? 'Uploading video…' : 'Uploading image…',
          (progress) => Cloud.upload(local, folder, onProgress: progress));
      try {
        await File(local).delete();
      } catch (_) {}
      return url;
    } catch (e) {
      final m = '$e';
      final why = m.contains('unauthorized') || m.contains('permission')
          ? 'Server permission denied — Firebase Storage rules block this upload.'
          : m.contains('Server 412') || m.contains('Server 404')
              ? 'Firebase Storage bucket is not set up. Open Firebase console → Storage and press "Get started".\n\n$m'
              : (m.contains('network') || m.contains('host') ? 'No internet. Check internet and try again.' : m);
      if (mounted) await showDone(context, 'Upload failed', message: why, ok: false);
      return null;
    }
  }

  /// పాట మార్పు server లో సేవ్ — అయ్యాక ఆకుపచ్చ "Successfully" popup
  Future<void> _save(Song s, String done) async {
    try {
      await Store.I.putSong(_cls, _sec, s);
      if (mounted) setState(() {});
      if (mounted) await showDone(context, done);
    } catch (_) {
      if (mounted) await showDone(context, 'Could not save', message: 'Check internet and try again.', ok: false);
    }
  }

  Future<void> _add() async {
    final r = await _askTwo('${clsName(_cls)}  •  ${secOf(_sec).name}', '', '');
    if (r == null || r[0].isEmpty) return;
    final t = r[0];
    final s = Store.I.addSong(_cls, _sec, t, subtitle: r[1]);
    final p = await _send(await _pickAudio(), 'audio');
    if (p != null) {
      s.media = p;
      await _save(s, 'Successfully added "$t"');
    } else if (mounted) {
      toast(context, '"$t" added — add MP3 later');
    }
  }
}

class _BannerAdmin extends StatelessWidget {
  // ignore: prefer_const_constructors_in_immutables
  _BannerAdmin({super.key});

  static Song? _linkedSong(int i) {
    final id = Store.I.bannerSong['$i'] as String?;
    if (id == null) return null;
    for (final c in [-2, 1, 2, 3, 4, 5, 0]) {
      for (final s in kSecs) {
        for (final x in Store.I.songs(c, s.id)) {
          if (x.id == id) return x;
        }
      }
    }
    return null;
  }

  static String? _linkedName(int i) {
    final id = Store.I.bannerSong['$i'] as String?;
    if (id == null) return null;
    for (final c in [-2, 1, 2, 3, 4, 5, 0]) {
      for (final s in kSecs) {
        for (final x in Store.I.songs(c, s.id)) {
          if (x.id == id) return '${x.title}  •  ${clsName(c)}';
        }
      }
    }
    return null;
  }

  /// banner నొక్కితే ఏ పాట play అవ్వాలి — అన్ని పాటల list
  static Future<String?> _pickSong(BuildContext context, String? cur, {String title = 'Banner — song to play'}) {
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: C.card,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (d) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: .75,
        maxChildSize: .95,
        builder: (_, sc) => ListView(controller: sc, padding: const EdgeInsets.fromLTRB(8, 14, 8, 24), children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
            child: Text(title, style: TextStyle(color: C.text, fontSize: 17, fontWeight: FontWeight.w700)),
          ),
          for (final c in [-2, 1, 2, 3, 4, 5, 0])
            for (final s in kSecs)
              if (Store.I.songs(c, s.id).isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 12, 10, 4),
                  child: Text('${clsName(c)}  •  ${kSecShort[s.id] ?? s.name}', style: const TextStyle(color: C.gold, fontSize: 12.5, fontWeight: FontWeight.w700)),
                ),
                for (final x in Store.I.songs(c, s.id))
                  ListTile(
                    dense: true,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    selected: x.id == cur,
                    selectedTileColor: C.soft,
                    leading: ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: SizedBox(width: 40, height: 40, child: x.image != null ? pathImage(x.image!, fit: BoxFit.cover, cacheWidth: 120) : ColoredBox(color: C.card2)),
                    ),
                    title: Text(x.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: C.text, fontFamily: kRam, fontSize: 15.5)),
                    trailing: x.id == cur ? const Icon(Icons.check_circle_rounded, color: C.gold) : null,
                    onTap: () => Navigator.pop(d, x.id),
                  ),
              ],
        ]),
      ),
    );
  }
  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 90),
      children: [
        const SizeGuide(items: [
          GuideItem('Banner', '1000 × 1270', 'Home top banner', 1000 / 1270),
        ]),
        Padding(
          padding: const EdgeInsets.fromLTRB(2, 10, 2, 10),
          child: Text('Change image, title, subtitle, or turn on / off. Keep faces and text in the top half — the title and button come at the bottom.',
              style: TextStyle(color: C.sub, fontSize: 12.5, height: 1.35)),
        ),
        for (var i = 0; i < Store.I.bannerCount; i++)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(12), border: Border.all(color: C.soft2)),
            child: Column(children: [
              ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
                child: AspectRatio(
                  aspectRatio: 1000 / 1270,
                  child: () {
                    final c = Store.I.bannerImg['$i'] as String?;
                    final a = Store.I.bData(i)?.asset;
                    final ls = _linkedSong(i);
                    final art = ls == null ? null : (Song.ok(ls.cover) ? ls.cover : (Song.ok(ls.thumb) ? ls.thumb : null));
                    return Song.ok(c)
                        ? pathImage(c!, alignment: Alignment.topCenter)
                        : a != null
                            ? Image.asset(a, fit: BoxFit.cover, alignment: Alignment.topCenter)
                            : art != null
                            ? pathImage(art, alignment: Alignment.topCenter)
                            : Container(
                                color: C.soft,
                                alignment: Alignment.center,
                                child: Column(mainAxisSize: MainAxisSize.min, children: [
                                  Icon(Icons.add_photo_alternate_outlined, size: 40, color: C.sub),
                                  const SizedBox(height: 6),
                                  Text('Tap the image icon below to add', style: TextStyle(color: C.sub, fontSize: 12.5)),
                                ]),
                              );
                  }(),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 6, 4),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${i + 1}. ${Store.I.bTitle(i)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: C.text, fontWeight: FontWeight.w600)),
                      if (Store.I.bSub(i).isNotEmpty)
                        Text(Store.I.bSub(i), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: C.sub, fontSize: 12)),
                      Text('▶ ${_linkedName(i) ?? 'Tap ♪ to choose the song'}',
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: _linkedName(i) == null ? C.dim : C.gold, fontSize: 12)),
                    ]),
                  ),
                  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  IconButton(
                    tooltip: 'Song to play',
                    icon: Icon(Icons.music_note_rounded, color: C.text),
                    onPressed: () async {
                      final id = await _pickSong(context, Store.I.bannerSong['$i'] as String?);
                      if (id == null) return;
                      Store.I.bannerSong['$i'] = id;
                      Store.I.putBanners();
                      if (context.mounted) await showDone(context, 'Successfully linked song');
                    },
                  ),
                  IconButton(
                    tooltip: 'Title / Subtitle',
                    icon: Icon(Icons.edit_rounded, color: C.text),
                    onPressed: () async {
                      final t = TextEditingController(text: Store.I.bTitle(i));
                      final st = TextEditingController(text: Store.I.bSub(i));
                      final ok = await showDialog<bool>(
                        context: context,
                        builder: (d) => AlertDialog(
                          backgroundColor: C.card,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                          title: Text('Banner Title / Subtitle', style: TextStyle(color: C.text, fontSize: 17)),
                          content: Column(mainAxisSize: MainAxisSize.min, children: [
                            TextField(controller: t, style: TextStyle(color: C.text, fontFamily: kRam, fontSize: 17), decoration: const InputDecoration(labelText: 'Title')),
                            const SizedBox(height: 8),
                            TextField(controller: st, style: TextStyle(color: C.text), decoration: const InputDecoration(labelText: 'Subtitle')),
                          ]),
                          actions: [
                            TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
                            TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('OK', style: TextStyle(color: C.gold))),
                          ],
                        ),
                      );
                      if (ok == true) {
                        Store.I.bannerTitle['$i'] = t.text.trim();
                        Store.I.bannerSub['$i'] = st.text.trim();
                        Store.I.putBanners();
                        if (context.mounted) await showDone(context, 'Successfully updated title');
                      }
                    },
                  ),
                  Switch(
                    value: Store.I.bannerOn[i],
                    activeColor: C.gold,
                    onChanged: (v) {
                      Store.I.bannerOn[i] = v;
                      Store.I.putBanners();
                    },
                  ),
                  IconButton(
                    tooltip: 'Change image',
                    icon: Icon(Icons.image_outlined, color: C.text),
                    onPressed: () async {
                      final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1440, imageQuality: 92);
                      if (x == null) return;
                      var p = await Store.I.keepFile(x.path);
                      if (Cloud.ready && Cloud.admin && context.mounted) {
                        try {
                          final local = p;
                          final u = await withUploadPopup(context, 'Uploading banner…', (progress) => Cloud.upload(local, 'banners', onProgress: progress));
                          try {
                            await File(local).delete();
                          } catch (_) {}
                          p = u;
                        } catch (_) {
                          if (context.mounted) await showDone(context, 'Upload failed', message: 'Check internet and try again.', ok: false);
                          return;
                        }
                      }
                      Store.I.bannerImg['$i'] = p;
                      Store.I.putBanners();
                      if (context.mounted) await showDone(context, 'Successfully updated banner');
                    },
                  ),
                  if (Store.I.bannerImg['$i'] != null && Store.I.bData(i) != null)
                    IconButton(
                      tooltip: 'Original image',
                      icon: Icon(Icons.restore_rounded, color: C.sub),
                      onPressed: () {
                        Store.I.bannerImg.remove('$i');
                        Store.I.putBanners();
                      },
                    ),
                  IconButton(
                    tooltip: 'Delete banner',
                    icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFE5534B)),
                    onPressed: () async {
                      final ok = await showDialog<bool>(
                        context: context,
                        builder: (d) => AlertDialog(
                          backgroundColor: C.card,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                          title: Text('Delete this banner?', style: TextStyle(color: C.text, fontSize: 17)),
                          content: Text(Store.I.bTitle(i), style: TextStyle(color: C.sub)),
                          actions: [
                            TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
                            TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('Delete', style: TextStyle(color: Color(0xFFE5534B)))),
                          ],
                        ),
                      );
                      if (ok == true) Store.I.removeBanner(i);
                    },
                  ),
                  ]),
                ]),
              ),
            ]),
          ),
      ],
    );
  }
}

/// Admin లో బొమ్మల సైజులు — ఆకారం చూపిస్తూ
class GuideItem {
  final String name, size, where;
  final double aspect; // width / height
  const GuideItem(this.name, this.size, this.where, this.aspect);
}

class SizeGuide extends StatelessWidget {
  final List<GuideItem> items;
  const SizeGuide({super.key, required this.items});

  // ఒక్క చిన్న వరుస — పేరు + సైజు మాత్రమే (పెద్ద box లేదు)
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 32,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: items.length,
        separatorBuilder: (_, __) => const SizedBox(width: 6),
        itemBuilder: (_, i) {
          final g = items[i];
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            alignment: Alignment.center,
            decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(8), border: Border.all(color: C.soft2)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Container(
                width: 10 * (g.aspect > 1 ? 1 : g.aspect),
                height: 10 / (g.aspect > 1 ? g.aspect : 1),
                decoration: BoxDecoration(color: C.gold.withOpacity(.85), borderRadius: BorderRadius.circular(1.5)),
              ),
              const SizedBox(width: 6),
              Text('${g.name} ', style: TextStyle(color: C.sub, fontSize: 11.5, fontWeight: FontWeight.w600)),
              Text(g.size, style: const TextStyle(color: C.gold, fontSize: 11.5, fontWeight: FontWeight.w800)),
            ]),
          );
        },
      ),
    );
  }
}


/// Admin: మొదటి page boxes — Audio + Class 1–5 కి సొంత thumbnails (700 × 1000)
class HubThumbsAdmin extends StatelessWidget {
  const HubThumbsAdmin({super.key});

  static String _name(int i) => switch (i) { 0 => 'Audio', 6 => 'మంచి మాటలు', 7 => 'GK', 8 => 'Spoken English', 9 => 'Tables', _ => 'Class $i' };

  Future<void> _upload(BuildContext context, int i) async {
    if (!Cloud.ready || !Cloud.admin) {
      await showDone(context, 'Admin login needed', message: 'Login as admin with internet on, then try again.', ok: false);
      return;
    }
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1000, imageQuality: 90);
    if (x == null || !context.mounted) return;
    try {
      final u = await withUploadPopup(context, 'Uploading ${_name(i)} thumbnail…', (progress) => Cloud.upload(x.path, 'banners', onProgress: progress));
      await Cloud.setHub(i, u);
      Store.I.hubImg['$i'] = u;
      Store.I.applyHub(Map<String, dynamic>.from(Store.I.hubImg));
      if (context.mounted) await showDone(context, '${_name(i)} thumbnail ✓', message: 'It shows on the home page now.');
    } catch (_) {
      if (context.mounted) await showDone(context, 'Upload failed', message: 'Check internet and try again.', ok: false);
    }
  }

  Future<void> _remove(BuildContext context, int i) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        backgroundColor: C.card,
        title: Text('Remove ${_name(i)} image?', style: TextStyle(color: C.text, fontSize: 16)),
        content: Text('The default image will show again.', style: TextStyle(color: C.sub, fontSize: 13)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('Remove', style: TextStyle(color: Color(0xFFFF6B6B)))),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await Cloud.setHub(i, null);
      final m = Map<String, dynamic>.from(Store.I.hubImg)..remove('$i');
      Store.I.applyHub(m);
    } catch (_) {
      if (context.mounted) await showDone(context, 'Could not remove', message: 'Check admin login / internet.', ok: false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const PageHead('Home page thumbnails'),
      body: ListenableBuilder(
        listenable: Store.I,
        builder: (context, _) => ListView(padding: const EdgeInsets.fromLTRB(14, 6, 14, 30), children: [
          Text('Audio, Class 1–5: 1000 × 1270 — keep faces and text in the top half (the name and button come at the bottom)\nమంచి మాటలు, GK, Spoken English, Tables: 600 × 650  ·  JPG / PNG', style: TextStyle(color: C.sub, fontSize: 11)),
          const SizedBox(height: 12),
          GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 12,
            crossAxisSpacing: 10,
            childAspectRatio: .52,
            children: [
              for (var i = 0; i < 10; i++)
                Builder(builder: (context) {
                  final u = Store.I.hubImg['$i'];
                  return Column(children: [
                    AspectRatio(
                      aspectRatio: i < 6 ? 1000 / 1270 : 600 / 650,
                      child: GestureDetector(
                        onTap: () => _upload(context, i),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: u != null
                              ? pathImage(u, cacheWidth: 300)
                              : Container(
                                  color: C.card2,
                                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                                    Icon(Icons.add_photo_alternate_outlined, color: C.sub, size: 26),
                                    const SizedBox(height: 4),
                                    Text('Upload', style: TextStyle(color: C.sub, fontSize: 11)),
                                  ]),
                                ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(_name(i), style: TextStyle(color: C.text, fontSize: 12.5, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 4),
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      GestureDetector(onTap: () => _upload(context, i), child: Icon(Icons.upload_rounded, color: C.gold, size: 20)),
                      if (u != null) ...[
                        const SizedBox(width: 14),
                        GestureDetector(onTap: () => _remove(context, i), child: const Icon(Icons.delete_outline_rounded, color: Color(0xFFFF6B6B), size: 20)),
                      ],
                    ]),
                  ]);
                }),
            ],
          ),
        ]),
      ),
    );
  }
}

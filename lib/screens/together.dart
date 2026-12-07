import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../cloud.dart';
import '../data.dart';
import '../room_sync.dart';
import '../ui.dart';

/// Listen Together — ఒకే పాట అందరూ కలిసి వినడానికి room
class TogetherPage extends StatefulWidget {
  const TogetherPage({super.key});
  @override
  State<TogetherPage> createState() => _TogetherPageState();
}

class _TogetherPageState extends State<TogetherPage> {
  bool _create = true;
  late final _name = TextEditingController(text: Store.I.userName ?? '');
  final _code = TextEditingController();

  void _r() => mounted ? setState(() {}) : null;

  @override
  void initState() {
    super.initState();
    Store.I.addListener(_r);
    _name.addListener(_r);
    _code.addListener(_r);
  }

  @override
  void dispose() {
    Store.I.removeListener(_r);
    _name.dispose();
    _code.dispose();
    super.dispose();
  }

  String _newCode() {
    const ch = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final r = Random.secure();
    return List.generate(6, (_) => ch[r.nextInt(ch.length)]).join();
  }

  bool _busy = false;

  Future<void> _doCreate() async {
    final n = _name.text.trim();
    if (n.isEmpty || _busy) return;
    FocusScope.of(context).unfocus();
    final code = _newCode();
    if (Cloud.ready) {
      setState(() => _busy = true);
      final err = await Cloud.createRoom(code, n, Store.I.autoApprove);
      if (!mounted) return;
      setState(() => _busy = false);
      if (err != null) {
        toast(context, err);
        return;
      }
    }
    Store.I.startRoom(n, code, host: true);
    RoomSync.watch(code);
  }

  Future<void> _doJoin() async {
    final n = _name.text.trim();
    final c = _code.text.trim().toUpperCase();
    if (n.isEmpty || c.length != 6 || _busy) return;
    FocusScope.of(context).unfocus();
    if (Cloud.ready) {
      setState(() => _busy = true);
      final err = await Cloud.joinRoom(c, n);
      if (!mounted) return;
      setState(() => _busy = false);
      if (err != null) {
        toast(context, err);
        return;
      }
    }
    Store.I.startRoom(n, c, host: false);
    RoomSync.watch(c);
  }

  void _leave() {
    final st = Store.I;
    if (st.room != null) Cloud.leaveRoom(st.room!, host: st.roomHost);
    RoomSync.stop();
    st.leaveRoom();
  }

  @override
  Widget build(BuildContext context) {
    final room = Store.I.room;
    return Scaffold(
      backgroundColor: C.bg,
      appBar: PageHead('Listen Together', actions: [
        if (room != null)
          TextButton(
            onPressed: _leave,
            child: Text('Disconnect', style: TextStyle(color: C.light ? C.deepBlue : const Color(0xFF9DB8FF), fontSize: 13.5, fontWeight: FontWeight.w600)),
          ),
        const SizedBox(width: 4),
      ]),
      body: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(14, 4, 14, 28),
        children: [
          // గమనిక — చిన్న card లో, ఎడమ వైపు icon
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.fromLTRB(12, 11, 14, 11),
            decoration: BoxDecoration(color: const Color(0x1A4C7BEA), borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0x334C7BEA))),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Padding(padding: EdgeInsets.only(top: 2), child: Icon(Icons.info_outline_rounded, size: 18, color: Color(0xFF9DB8FF))),
              const SizedBox(width: 10),
              Expanded(child: Text('రూమ్ లో ఉన్న అందరికీ ఒకే పాట ఒకేసారి వినిపిస్తుంది. కలిసి వింటున్నంత సేపు యాప్ తెరిచే ఉంచండి.', style: _te)),
            ]),
          ),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 280),
            child: room == null ? _setup() : _inRoom(room),
          ),
          const SizedBox(height: 12),
          _settings(),
          const SizedBox(height: 12),
          _how(),
        ],
      ),
    );
  }

  Widget _box({required Widget child, Key? key}) => Container(
        key: key,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(16), boxShadow: [BoxShadow(color: C.shadow, blurRadius: 14, offset: const Offset(0, 4))]),
        child: child,
      );

  Widget _seg(String t, IconData ic, bool on, VoidCallback f) => Expanded(
        child: GestureDetector(
          onTap: f,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            height: 40,
            decoration: BoxDecoration(color: on ? C.sel : Colors.transparent, borderRadius: BorderRadius.circular(12)),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(ic, size: 17, color: on ? C.onSel : C.text),
              const SizedBox(width: 6),
              Text(t, style: TextStyle(color: on ? C.onSel : C.text, fontSize: 14, fontWeight: FontWeight.w600)),
            ]),
          ),
        ),
      );

  Widget _input(TextEditingController c, String hint, IconData ic, {bool caps = false}) => Container(
        height: 50,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: C.soft2)),
        child: Row(children: [
          Icon(ic, color: C.sub, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: TextField(
              controller: c,
              cursorColor: C.text,
              textCapitalization: caps ? TextCapitalization.characters : TextCapitalization.words,
              inputFormatters: caps ? [LengthLimitingTextInputFormatter(6), FilteringTextInputFormatter.allow(RegExp('[A-Za-z0-9]'))] : null,
              style: TextStyle(color: C.text, fontSize: 15, letterSpacing: caps ? 3 : 0),
              decoration: InputDecoration(isCollapsed: true, border: InputBorder.none, hintText: hint, hintStyle: TextStyle(color: C.sub, fontSize: 14.5, letterSpacing: 0)),
            ),
          ),
        ]),
      );

  Widget _mainBtn(String t, IconData ic, bool enabled, VoidCallback f) => Pressable(
        onTap: enabled ? f : () {},
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          height: 48,
          decoration: BoxDecoration(
            color: enabled ? C.blue : C.soft,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(ic, size: 19, color: enabled ? Colors.white : C.sub),
            const SizedBox(width: 8),
            Text(t, style: TextStyle(color: enabled ? Colors.white : C.sub, fontSize: 15, fontWeight: FontWeight.w700)),
          ]),
        ),
      );

  Widget _setup() {
    final hasName = _name.text.trim().isNotEmpty;
    return _box(
      key: const ValueKey('setup'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(color: C.soft, borderRadius: BorderRadius.circular(14)),
          child: Row(children: [
            _seg('Create', Icons.add_rounded, _create, () => setState(() => _create = true)),
            _seg('Join', Icons.login_rounded, !_create, () => setState(() => _create = false)),
          ]),
        ),
        const SizedBox(height: 14),
        _input(_name, 'Your name', Icons.person_outline_rounded),
        AnimatedSize(
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOut,
          child: _create
              ? const SizedBox(width: double.infinity)
              : Padding(padding: const EdgeInsets.only(top: 10), child: _input(_code, 'Room code', Icons.groups_outlined, caps: true)),
        ),
        const SizedBox(height: 14),
        _create
            ? _mainBtn('Create room', Icons.add_rounded, hasName, _doCreate)
            : _mainBtn('Join room', Icons.login_rounded, hasName && _code.text.trim().length == 6, _doJoin),
      ]),
    );
  }

  Widget _inRoom(String room) {
    final st = Store.I;
    return _box(
      key: const ValueKey('room'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Container(
            width: 10,
            height: 10,
            decoration: const BoxDecoration(color: C.green, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Text(st.roomHost ? 'You are the host' : 'Joined room', style: TextStyle(color: C.text, fontSize: 14.5, fontWeight: FontWeight.w600)),
        ]),
        const SizedBox(height: 4),
        Text(
            st.roomHost
                ? 'ఈ కోడ్ పంపండి. ఎవరైనా చేరగానే కింద వాళ్ల పేర్లు కనిపిస్తాయి. మీరు ఏ పాట ప్లే చేసినా అందరికీ వినిపిస్తుంది.'
                : st.roomWaiting
                    ? 'హోస్ట్ ఒప్పుకోగానే మీరు రూమ్ లో చేరతారు. కొంచెం ఆగండి.'
                    : 'హోస్ట్ పాట ప్లే చేయగానే మీకూ అదే పాట వినిపిస్తుంది.',
            style: _te),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(vertical: 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            gradient: const LinearGradient(colors: [Color(0xFF2B55C4), Color(0xFF6A3FC8)]),
          ),
          child: Column(children: [
            const Text('Room code', style: TextStyle(color: Color(0xCCFFFFFF), fontSize: 12)),
            const SizedBox(height: 4),
            Text(room, style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w800, letterSpacing: 6)),
          ]),
        ),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            child: _smallBtn(Icons.copy_rounded, 'Copy', () {
              Clipboard.setData(ClipboardData(text: room));
              toast(context, 'Room code copied');
            }),
          ),
          const SizedBox(width: 10),
          Expanded(child: _smallBtn(Icons.share_rounded, 'Invite', () => Share.share('Listen together with me on Chinnari! Room code: $room'))),
        ]),
        const SizedBox(height: 16),
        Text('People in this room', style: TextStyle(color: C.head, fontSize: 13.5, fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        if (st.roomPeople.isEmpty)
          for (final m in st.roomMembers) _member(m, isMe: m == st.userName)
        else
          for (final e in st.roomPeople.entries) _member(e.value, isMe: e.key == Cloud.uid, id: e.key),
        if (st.roomHost && st.roomPending.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text('Join requests', style: TextStyle(color: C.head, fontSize: 13.5, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          for (final e in st.roomPending.entries) _member(e.value, isMe: false, id: e.key, pending: true),
        ],
        const SizedBox(height: 10),
        Pressable(
          onTap: _leave,
          child: Container(
            height: 46,
            alignment: Alignment.center,
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0x59E53935))),
            child: Text(st.roomHost ? 'End room' : 'Leave room',
                style: const TextStyle(color: Color(0xFFFF6B6B), fontSize: 14.5, fontWeight: FontWeight.w700)),
          ),
        ),
      ]),
    );
  }

  Widget _smallBtn(IconData ic, String t, VoidCallback f) => Pressable(
        onTap: f,
        child: Container(
          height: 42,
          decoration: BoxDecoration(color: C.soft, borderRadius: BorderRadius.circular(12)),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(ic, size: 17, color: C.text),
            const SizedBox(width: 6),
            Text(t, style: TextStyle(color: C.text, fontSize: 13.5, fontWeight: FontWeight.w600)),
          ]),
        ),
      );

  Widget _member(String name, {required bool isMe, String? id, bool pending = false}) {
    final st = Store.I;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(children: [
        CircleAvatar(
          radius: 17,
          backgroundColor: const Color(0xFF26324F),
          child: Text(name.isEmpty ? '?' : name[0].toUpperCase(), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
        ),
        const SizedBox(width: 12),
        Expanded(child: Text(isMe ? '$name (you)' : name, style: TextStyle(color: C.text, fontSize: 14.5))),
        if (isMe && st.roomHost)
          const Text('Host', style: TextStyle(color: C.gold, fontSize: 12, fontWeight: FontWeight.w700))
        else if (st.roomHost && !isMe) ...[
          if (pending && id != null)
            IconButton(
              tooltip: 'Accept',
              icon: const Icon(Icons.check_circle_rounded, color: C.green, size: 22),
              onPressed: () => Cloud.approve(st.room!, id, name),
            ),
          IconButton(
            tooltip: 'Remove',
            icon: const Icon(Icons.person_remove_rounded, color: Color(0xFFFF6B6B), size: 20),
            onPressed: () => id != null && Cloud.ready ? Cloud.removeMember(st.room!, id) : st.removeMember(name),
          ),
        ],
      ]),
    );
  }

  Widget _settings() {
    final st = Store.I;
    return _box(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Settings', style: TextStyle(color: C.text, fontSize: 15, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        Row(children: [
          Icon(Icons.verified_user_outlined, color: C.sub, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Auto-approve join requests', style: TextStyle(color: C.text, fontSize: 14)),
              Text('మిమ్మల్ని అడగకుండానే ఎవరైనా చేరవచ్చు', style: _te),
            ]),
          ),
          Switch(
            value: st.autoApprove,
            onChanged: (_) {
              st.toggleAutoApprove();
              if (st.room != null && st.roomHost) Cloud.setAutoApprove(st.room!, st.autoApprove);
            },
            activeColor: Colors.white,
            activeTrackColor: C.blue,
          ),
        ]),
      ]),
    );
  }

  /// తెలుగు వివరణలు — ఒకే రకం, చదవడానికి సులువుగా
  TextStyle get _te => TextStyle(color: C.light ? const Color(0xFF4A536A) : const Color(0xFFB9C1CF), fontSize: 13.5, height: 1.45, letterSpacing: 0, wordSpacing: 0);

  Widget _how() {
    // అంకె బొట్టు + English heading + కింద తెలుగు వివరణ
    Widget step(int n, String t, String d) => Padding(
          padding: const EdgeInsets.only(top: 14),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 26,
              height: 26,
              alignment: Alignment.center,
              decoration: const BoxDecoration(color: Color(0x264C7BEA), shape: BoxShape.circle),
              child: Text('$n', style: const TextStyle(color: Color(0xFF9DB8FF), fontSize: 13, fontWeight: FontWeight.w800)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text(t, style: TextStyle(color: C.text, fontSize: 14.5, fontWeight: FontWeight.w700)),
                ),
                const SizedBox(height: 5),
                Text(d, style: _te),
              ]),
            ),
          ]),
        );
    return _box(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('How it works', style: TextStyle(color: C.text, fontSize: 16, fontWeight: FontWeight.w700)),
        step(1, 'Create a room', 'మీ పేరు టైప్ చేసి క్రియేట్ రూమ్ నొక్కండి. వచ్చిన 6 అక్షరాల కోడ్ ని స్నేహితులకు, తరగతి పిల్లలకు పంపండి.'),
        step(2, 'Join a friend', 'జాయిన్ నొక్కి, మీ పేరు, వాళ్లు పంపిన కోడ్ టైప్ చేసి జాయిన్ రూమ్ నొక్కండి.'),
        step(3, 'Listen together', 'రూమ్ పెట్టినవాళ్లు పాట ప్లే చేస్తారు. రూమ్ లో ఉన్న అందరికీ అదే పాట ఒకేసారి వినిపిస్తుంది.'),
      ]),
    );
  }
}

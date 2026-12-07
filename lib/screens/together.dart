import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../data.dart';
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

  void _doCreate() {
    final n = _name.text.trim();
    if (n.isEmpty) return;
    FocusScope.of(context).unfocus();
    Store.I.startRoom(n, _newCode(), host: true);
  }

  void _doJoin() {
    final n = _name.text.trim();
    final c = _code.text.trim().toUpperCase();
    if (n.isEmpty || c.length != 6) return;
    FocusScope.of(context).unfocus();
    Store.I.startRoom(n, c, host: false);
  }

  @override
  Widget build(BuildContext context) {
    final room = Store.I.room;
    return Scaffold(
      backgroundColor: C.bg,
      appBar: PageHead('Listen Together', actions: [
        if (room != null)
          TextButton(
            onPressed: Store.I.leaveRoom,
            child: Text('Disconnect', style: TextStyle(color: C.light ? C.deepBlue : const Color(0xFF9DB8FF), fontSize: 13.5, fontWeight: FontWeight.w600)),
          ),
        const SizedBox(width: 4),
      ]),
      body: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(14, 4, 14, 28),
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(6, 0, 6, 12),
            child: Text('గమనిక: Room లో ఉన్న అందరికీ ఒకే పాట ఒకేసారి వినిపిస్తుంది. కలిసి వింటున్నంత సేపు app తెరిచే ఉంచండి.',
                textAlign: TextAlign.center, style: TextStyle(color: C.sub, fontSize: 12, height: 1.55)),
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
        Text(st.roomHost ? 'ఈ code ని పంపండి. వాళ్లు చేరగానే కింద పేర్లు కనిపిస్తాయి.' : 'Host పాట ప్లే చేయగానే మీకూ వినిపిస్తుంది.',
            style: TextStyle(color: C.sub, fontSize: 12, height: 1.5)),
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
        for (final m in st.roomMembers) _member(m, isMe: m == st.userName),
        const SizedBox(height: 10),
        Pressable(
          onTap: st.leaveRoom,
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

  Widget _member(String name, {required bool isMe}) {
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
        else if (st.roomHost && !isMe)
          IconButton(
            tooltip: 'Remove',
            icon: const Icon(Icons.person_remove_rounded, color: Color(0xFFFF6B6B), size: 20),
            onPressed: () => st.removeMember(name),
          ),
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
              Text('మిమ్మల్ని అడగకుండానే ఎవరైనా room లో చేరవచ్చు', style: TextStyle(color: C.sub, fontSize: 12, height: 1.5)),
            ]),
          ),
          Switch(
            value: st.autoApprove,
            onChanged: (_) => st.toggleAutoApprove(),
            activeColor: Colors.white,
            activeTrackColor: C.blue,
          ),
        ]),
      ]),
    );
  }

  Widget _how() {
    Widget step(String t, String d) => Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t, style: TextStyle(color: C.text, fontSize: 14, fontWeight: FontWeight.w600)),
            const SizedBox(height: 2),
            Text(d, style: TextStyle(color: C.sub, fontSize: 12.5, height: 1.6)),
          ]),
        );
    return _box(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('How it works', style: TextStyle(color: C.text, fontSize: 16, fontWeight: FontWeight.w700)),
        step('1. Create a room', 'మీ పేరు టైప్ చేసి "Create room" నొక్కండి. వచ్చిన 6 అక్షరాల room code ని Copy లేదా Invite తో స్నేహితులకు, తరగతి పిల్లలకు పంపండి.'),
        step('2. Join a friend', 'పైన "Join" నొక్కి, మీ పేరు, వాళ్లు పంపిన room code టైప్ చేసి "Join room" నొక్కండి.'),
        step('3. Listen together', 'Room పెట్టిన వాళ్లు (Host) పాట ప్లే చేస్తారు. Room లో ఉన్న అందరికీ అదే పాట ఒకేసారి వినిపిస్తుంది. Host ఎవరినైనా room నుంచి తీసేయవచ్చు.'),
      ]),
    );
  }
}

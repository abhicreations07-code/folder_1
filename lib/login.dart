import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'cloud.dart';
import 'data.dart';
import 'face.dart';
import 'main.dart';
import 'ui.dart';
import 'workers.dart';

/// The page the app opens on: the shop for the owner, the attendance page for staff, or the login.
Widget startPage() => switch (cloud.role) {
      'owner' => const Shell(),
      'staff' => const StaffHome(),
      _ => const LoginPage(),
    };

void _goStart(BuildContext context) {
  cloud.start();
  Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => startPage()), (_) => false);
}

Future<void> signOutAsk(BuildContext context) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('Sign out?'),
      content: const Text('You will need the password to open this again on this phone.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Sign out')),
      ],
    ),
  );
  if (ok != true || !context.mounted) return;
  await cloud.signOut();
  if (context.mounted) _goStart(context);
}

/* ---------------- LOGIN ---------------- */

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  bool staff = !cloud.hadApp;
  final email = TextEditingController(), sid = TextEditingController(), pw = TextEditingController();
  bool busy = false;
  String? err;

  Future<void> _login() async {
    FocusScope.of(context).unfocus();
    setState(() {
      busy = true;
      err = null;
    });
    try {
      staff ? await cloud.staffLogin(sid.text.trim(), pw.text) : await cloud.ownerLogin(email.text.trim(), pw.text);
      if (mounted) _goStart(context);
    } on CloudErr catch (e) {
      if (mounted) setState(() => err = e.msg);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _google() async {
    setState(() {
      busy = true;
      err = null;
    });
    final g = GoogleSignIn(
        scopes: const ['email'], serverClientId: '1022738899031-29ga95esgkdksj08evv2eh81r4msnmk8.apps.googleusercontent.com');
    try {
      await g.signOut(); // so that the account can be chosen
      final a = await g.signIn();
      if (a == null) return;
      final t = (await a.authentication).idToken;
      if (t == null) throw CloudErr(1, 'Google login did not finish. Use email and password.');
      await cloud.ownerGoogle(t);
      if (mounted) _goStart(context);
    } on CloudErr catch (e) {
      if (mounted) setState(() => err = e.msg);
    } on PlatformException catch (e) {
      if (mounted) {
        setState(() => err = e.code == 'network_error'
            ? 'No internet. Check and try again.'
            : 'Google login is not switched on yet. Use email and password.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: darkIcons.copyWith(statusBarIconBrightness: Brightness.light, statusBarBrightness: Brightness.dark),
        child: Scaffold(
          backgroundColor: const Color(0xFFF5F8FD),
          body: Stack(children: [
            const Positioned(left: 0, right: 0, top: 0, height: 330, child: CustomPaint(painter: _TopPainter())),
            Center(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(26, 40 + MediaQuery.of(context).padding.top, 26, 30),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(22, 28, 22, 22),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(26),
                      border: Border.all(color: const Color(0xFFE8EDF6)),
                      boxShadow: const [BoxShadow(color: Color(0x260B2A6B), blurRadius: 28, offset: Offset(0, 12))],
                    ),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Image.asset('assets/img/logo.png', height: 50),
                      const SizedBox(height: 24),
                      Container(
                        height: 46,
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(color: const Color(0xFFEEF2F9), borderRadius: BorderRadius.circular(15)),
                        child: Row(children: [
                          for (final s in const [false, true])
                            Expanded(
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () => setState(() {
                                  staff = s;
                                  err = null;
                                  pw.clear();
                                }),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 180),
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: staff == s ? Colors.white : Colors.transparent,
                                    borderRadius: BorderRadius.circular(12),
                                    boxShadow: staff == s
                                        ? const [BoxShadow(color: Color(0x240B2A6B), blurRadius: 6, offset: Offset(0, 2))]
                                        : null,
                                  ),
                                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                                    Icon(s ? Icons.person_rounded : Icons.storefront_rounded,
                                        size: 18, color: staff == s ? C.nv : const Color(0xFF64748B)),
                                    const SizedBox(width: 7),
                                    Text(s ? 'Staff' : 'Owner',
                                        style: TextStyle(
                                            fontSize: 13.5, fontWeight: FontWeight.w500, color: staff == s ? C.nv : const Color(0xFF475569))),
                                  ]),
                                ),
                              ),
                            ),
                        ]),
                      ),
                      const SizedBox(height: 7),
                      staff
                          ? LoginField(sid, 'Staff ID', Icons.person_outline_rounded, key: const ValueKey('id'), kb: TextInputType.number)
                          : LoginField(email, 'Email', Icons.mail_outline_rounded, key: const ValueKey('em'), kb: TextInputType.emailAddress),
                      LoginField(pw, 'Password', Icons.lock_outline_rounded, secret: true, onDone: _login),
                      Align(
                        alignment: Alignment.centerRight,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: () => Navigator.push(
                              context, MaterialPageRoute(builder: (_) => staff ? ForgotPage(id: sid.text.trim()) : const ShopCodePage())),
                          child: const Padding(
                            padding: EdgeInsets.fromLTRB(10, 11, 3, 8),
                            child: Text('Forgot password?', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w400, color: C.nv)),
                          ),
                        ),
                      ),
                      if (err != null) ErrLine(err!),
                      const SizedBox(height: 8),
                      Row(children: [
                        Expanded(child: BigBtn('Login', busy: busy, onTap: _login)),
                        if (!staff) ...[
                          const SizedBox(width: 11),
                          Tooltip(
                            message: 'Login with Google',
                            child: InkWell(
                              borderRadius: BorderRadius.circular(8),
                              onTap: busy ? null : _google,
                              // Google's own button picture, put in by the build
                              child: Image.asset('assets/img/google.png',
                                  height: 48,
                                  width: 48,
                                  semanticLabel: 'Login with Google',
                                  errorBuilder: (_, __, ___) => const SizedBox(
                                      width: 48,
                                      child: Center(child: Text('Google', style: TextStyle(fontSize: 12.5, color: C.nv))))),
                            ),
                          ),
                        ],
                      ]),
                      const SizedBox(height: 8),
                      if (staff) ...[
                        const SizedBox(height: 4),
                        SizedBox(
                          width: double.infinity,
                          height: 48,
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                                foregroundColor: kGreen,
                                side: const BorderSide(color: Color(0xFFBFE0CB)),
                                backgroundColor: const Color(0xFFF4FBF6),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                            onPressed: busy ? null : () => faceAttendance(context),
                            icon: const Icon(Icons.face_rounded, size: 22),
                            label: const Text('Face Attendance', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500)),
                          ),
                        ),
                        const SizedBox(height: 6),
                        _link('New staff?  ', 'Create ID',
                            () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CreateIdPage()))),
                      ] else
                        _link('New here?  ', 'Sign up',
                            () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ShopCodePage(signUp: true)))),
                      if (!staff && cloud.hadApp)
                        TextButton(
                          onPressed: () => Navigator.of(context)
                              .pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const Shell()), (_) => false),
                          child: const Text('Open without login', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w400, color: C.ink)),
                        ),
                    ]),
                  ),
                ),
              ),
            ),
          ]),
        ),
      );

  Widget _link(String a, String b, VoidCallback f) => TextButton(
        onPressed: f,
        child: Text.rich(
            TextSpan(children: [
              TextSpan(text: a, style: const TextStyle(color: C.ink, fontWeight: FontWeight.w400)),
              TextSpan(text: b, style: const TextStyle(color: C.nv, fontWeight: FontWeight.w500)),
            ]),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13)),
      );
}

class _TopPainter extends CustomPainter {
  const _TopPainter();
  @override
  void paint(Canvas c, Size s) {
    final edge = Path()
      ..moveTo(0, s.height - 42)
      ..quadraticBezierTo(s.width / 2, s.height + 8, s.width, s.height - 42);
    final area = Path.from(edge)
      ..lineTo(s.width, 0)
      ..lineTo(0, 0)
      ..close();
    c.drawPath(area, Paint()..color = const Color(0xFF0C2468));
    c.save();
    c.clipPath(area);
    for (final r in const [120.0, 165.0, 210.0]) {
      c.drawCircle(Offset(s.width - 48, 30), r, Paint()
        ..style = PaintingStyle.stroke
        ..color = const Color(0x10FFFFFF));
    }
    c.restore();
    c.drawPath(edge, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = const Color(0xFFD9B65C));
  }

  @override
  bool shouldRepaint(_TopPainter o) => false;
}

class ErrLine extends StatelessWidget {
  final String t;
  const ErrLine(this.t, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 13),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.error_outline_rounded, size: 19, color: Color(0xFFDC2626)),
          const SizedBox(width: 8),
          Expanded(child: Text(t, style: const TextStyle(fontSize: 13.5, height: 1.35, color: Color(0xFFB91C1C)))),
        ]),
      );
}

class LoginField extends StatefulWidget {
  final TextEditingController c;
  final String l;
  final IconData ic;
  final TextInputType? kb;
  final bool secret;
  final TextCapitalization cap;
  final VoidCallback? onDone;
  const LoginField(this.c, this.l, this.ic,
      {super.key, this.kb, this.secret = false, this.cap = TextCapitalization.none, this.onDone});
  @override
  State<LoginField> createState() => _LoginFieldState();
}

class _LoginFieldState extends State<LoginField> {
  bool hide = true;
  @override
  Widget build(BuildContext context) {
    OutlineInputBorder b(Color c) => OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide(color: c, width: 1.1));
    return Padding(
      padding: const EdgeInsets.only(top: 13),
      child: TextField(
        controller: widget.c,
        keyboardType: widget.kb,
        obscureText: widget.secret && hide,
        autocorrect: false,
        enableSuggestions: !widget.secret,
        textCapitalization: widget.cap,
        textInputAction: widget.onDone == null ? TextInputAction.next : TextInputAction.done,
        onSubmitted: widget.onDone == null ? null : (_) => widget.onDone!(),
        style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w400, color: C.ink),
        decoration: InputDecoration(
          labelText: widget.l,
          labelStyle: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w400, color: Color(0xFF334155)),
          fillColor: const Color(0xFFF6F8FC),
          prefixIcon: Icon(widget.ic, size: 21, color: C.nv),
          suffixIcon: widget.secret
              ? IconButton(
                  onPressed: () => setState(() => hide = !hide),
                  icon: Icon(hide ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 21, color: const Color(0xFF64748B)))
              : null,
          enabledBorder: b(const Color(0xFFE0E7F2)),
          focusedBorder: b(C.nv),
        ),
      ),
    );
  }
}

class BigBtn extends StatelessWidget {
  final String t;
  final IconData? ic;
  final bool busy;
  final VoidCallback? onTap;
  final Color? color;
  const BigBtn(this.t, {super.key, this.ic, this.busy = false, this.onTap, this.color});
  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: color == null
              ? const LinearGradient(
                  begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF17408F), Color(0xFF0B2A6B), Color(0xFF081F55)])
              : null,
          color: color,
          boxShadow: const [BoxShadow(color: Color(0x2E0B2A6B), blurRadius: 10, offset: Offset(0, 4))],
        ),
        child: SizedBox(
          width: double.infinity,
          height: 48,
          child: TextButton(
            style: TextButton.styleFrom(
                foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
            onPressed: busy ? null : onTap,
            child: busy
                ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
                : Row(mainAxisSize: MainAxisSize.min, children: [
                    if (ic != null) ...[Icon(ic, size: 21, color: Colors.white), const SizedBox(width: 9)],
                    Text(t, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: Colors.white)),
                  ]),
          ),
        ),
      );
}

/* ---------------- OWNER: SHOP CODE ---------------- */

class ShopCodePage extends StatefulWidget {
  final bool signUp; // the first time; otherwise a forgotten password
  const ShopCodePage({super.key, this.signUp = false});
  @override
  State<ShopCodePage> createState() => _ShopCodePageState();
}

class _ShopCodePageState extends State<ShopCodePage> {
  final code = TextEditingController(), email = TextEditingController(), pw = TextEditingController();
  bool busy = false;
  String? err;

  Future<void> _go() async {
    FocusScope.of(context).unfocus();
    setState(() {
      busy = true;
      err = null;
    });
    try {
      if (!widget.signUp && code.text.trim().isEmpty) throw CloudErr(1, 'Enter the shop code.');
      await cloud.ownerSetup(widget.signUp ? '' : code.text, email.text.trim(), pw.text);
      if (mounted) _goStart(context);
    } on CloudErr catch (e) {
      if (mounted) setState(() => err = e.msg);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.white,
        appBar: whiteBar(context, widget.signUp ? 'Owner sign up' : 'New password'),
        body: ListView(padding: const EdgeInsets.fromLTRB(26, 10, 26, 30), children: [
          Text(
              widget.signUp
                  ? 'Choose your email and password. This opens the shop on the server and saves your bills there.'
                  : 'Type the shop code that you kept safe, then choose a new password.',
              style: const TextStyle(fontSize: 14.5, height: 1.45, color: C.ink)),
          const SizedBox(height: 8),
          if (!widget.signUp) LoginField(code, 'Shop code', Icons.key_rounded, cap: TextCapitalization.characters),
          LoginField(email, 'Email', Icons.mail_outline_rounded, kb: TextInputType.emailAddress),
          LoginField(pw, 'New password (6+ letters)', Icons.lock_outline_rounded, secret: true, onDone: _go),
          if (err != null) ErrLine(err!),
          const SizedBox(height: 22),
          BigBtn(widget.signUp ? 'Sign up' : 'Save and open', busy: busy, onTap: _go),
        ]),
      );
}

/* ---------------- STAFF: FORGOT PASSWORD ---------------- */

/// ID, email and the person's own face are enough to choose a new password.
class ForgotPage extends StatefulWidget {
  final String id;
  const ForgotPage({super.key, this.id = ''});
  @override
  State<ForgotPage> createState() => _ForgotPageState();
}

class _ForgotPageState extends State<ForgotPage> {
  late final sid = TextEditingController(text: widget.id);
  final email = TextEditingController(), pw = TextEditingController();
  bool busy = false;
  String? err;

  Future<void> _go() async {
    FocusScope.of(context).unfocus();
    final e = sid.text.trim().isEmpty
        ? 'Enter your staff ID.'
        : email.text.trim().isEmpty
            ? 'Enter the email you gave when you made the ID.'
            : pw.text.length < 6
                ? 'Password must have 6 letters or more.'
                : null;
    setState(() => err = e);
    if (e != null) return;
    final s = await Navigator.push<FaceShots>(
        context, MaterialPageRoute(builder: (_) => const FaceScanPage(register: false, title: 'Show your face')));
    if (s == null || !mounted) return;
    setState(() => busy = true);
    try {
      await cloud.forgot(sid.text.trim(), email.text.trim(), pw.text, s.emb.first);
      if (mounted) _goStart(context);
    } on CloudErr catch (e) {
      if (mounted) setState(() => err = e.status == 403 ? 'ID, email or face did not match. Check and try again.' : e.msg);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.white,
        appBar: whiteBar(context, 'New password'),
        body: ListView(padding: const EdgeInsets.fromLTRB(26, 10, 26, 30), children: [
          const Text('Choose a new password yourself. Your face shows that it is you.',
              style: TextStyle(fontSize: 14.5, height: 1.45, color: C.ink)),
          const SizedBox(height: 8),
          LoginField(sid, 'Staff ID', Icons.badge_outlined, kb: TextInputType.number),
          LoginField(email, 'Email', Icons.mail_outline_rounded, kb: TextInputType.emailAddress),
          LoginField(pw, 'New password (6+ letters)', Icons.lock_outline_rounded, secret: true, onDone: _go),
          if (err != null) ErrLine(err!),
          const SizedBox(height: 22),
          BigBtn('Show face and save', ic: Icons.face_rounded, busy: busy, onTap: _go),
        ]),
      );
}

/* ---------------- STAFF: CREATE ID ---------------- */

class CreateIdPage extends StatefulWidget {
  const CreateIdPage({super.key});
  @override
  State<CreateIdPage> createState() => _CreateIdPageState();
}

class _CreateIdPageState extends State<CreateIdPage> {
  final name = TextEditingController(), phone = TextEditingController(), email = TextEditingController(), pw = TextEditingController();
  String role = 'Helper';
  bool agree = false, busy = false;
  FaceShots? shots;
  String? err;

  Future<void> _go() async {
    FocusScope.of(context).unfocus();
    final e = name.text.trim().isEmpty
        ? 'Enter the name.'
        : phone.text.replaceAll(RegExp(r'\D'), '').length < 10
            ? 'Enter the 10 digit phone number.'
            : !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email.text.trim())
                ? 'Email is not correct.'
                : pw.text.length < 6
                    ? 'Password must have 6 letters or more.'
                    : !agree
                        ? 'Please agree to save the face photos.'
                        : null;
    setState(() => err = e);
    if (e != null) return;
    shots ??= await Navigator.push<FaceShots>(
        context, MaterialPageRoute(builder: (_) => FaceScanPage(register: true, title: 'Face registration', name: name.text.trim())));
    if (shots == null || !mounted) return;
    setState(() => busy = true);
    try {
      await cloud.register({
        'name': name.text.trim(),
        'phone': phone.text.trim(),
        'email': email.text.trim(),
        'password': pw.text,
        'role': role,
        'agree': true,
      }, shots!.photos, shots!.emb);
      if (mounted) _goStart(context);
    } on CloudErr catch (e) {
      if (mounted) setState(() => err = e.msg);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.white,
        appBar: whiteBar(context, 'Create ID'),
        body: ListView(padding: const EdgeInsets.fromLTRB(26, 4, 26, 30), children: [
          LoginField(name, 'Name', Icons.person_outline_rounded, cap: TextCapitalization.words),
          LoginField(phone, 'Phone number', Icons.call_outlined, kb: TextInputType.phone),
          LoginField(email, 'Email', Icons.mail_outline_rounded, kb: TextInputType.emailAddress),
          LoginField(pw, 'New password (6+ letters)', Icons.lock_outline_rounded, secret: true),
          const Padding(
              padding: EdgeInsets.fromLTRB(2, 18, 2, 9),
              child: Text('Work', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500, color: C.ink))),
          Row(children: [
            for (final r in workerRoles) ...[
              Expanded(
                child: GestureDetector(
                  onTap: () => setState(() => role = r),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: role == r ? C.nv : Colors.white,
                      borderRadius: BorderRadius.circular(13),
                      border: Border.all(color: role == r ? C.nv : const Color(0xFFD5DEEC)),
                    ),
                    child: Text(r, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: role == r ? Colors.white : C.ink)),
                  ),
                ),
              ),
              if (r != workerRoles.last) const SizedBox(width: 9),
            ],
          ]),
          const SizedBox(height: 14),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            activeColor: kGreen,
            value: agree,
            onChanged: (v) => setState(() => agree = v ?? false),
            title: const Text('I agree: my face photos are saved online and shown to the owner, only for attendance.',
                style: TextStyle(fontSize: 13.5, height: 1.4, color: C.ink)),
          ),
          if (err != null) ErrLine(err!),
          const SizedBox(height: 18),
          BigBtn(shots == null ? 'Next: face photos' : 'Send to owner', ic: shots == null ? Icons.photo_camera_outlined : null, busy: busy, onTap: _go),
        ]),
      );
}

/* ---------------- STAFF: ATTENDANCE ---------------- */

class StaffHome extends StatefulWidget {
  const StaffHome({super.key});
  @override
  State<StaffHome> createState() => _StaffHomeState();
}

class _StaffHomeState extends State<StaffHome> {
  Map? me;
  String? err;
  bool busy = false;
  Timer? t;

  @override
  void initState() {
    super.initState();
    FaceNet.load().ignore(); // so that the scan opens at once
    _load();
    t = Timer.periodic(const Duration(seconds: 12), (_) {
      if (me?['status'] != 'ok') _load();
    });
  }

  @override
  void dispose() {
    t?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final m = await cloud.api('GET', '/me');
      if (mounted) {
        setState(() {
          me = m;
          err = null;
        });
      }
    } on CloudErr catch (e) {
      if (e.status == 401) {
        await cloud.signOut();
        if (mounted) _goStart(context);
        return;
      }
      if (mounted) setState(() => err = e.msg);
    }
  }

  Future<void> _mark(String kind) async {
    final s = await Navigator.push<FaceShots>(
        context,
        MaterialPageRoute(
            builder: (_) => FaceScanPage(register: false, title: kind == 'in' ? 'Login' : 'Logout', name: '${me!['name']}')));
    if (s == null || !mounted) return;
    setState(() {
      busy = true;
      err = null;
    });
    try {
      final r = await cloud.api('POST', '/att', {'kind': kind, 'emb': s.emb.first});
      final ms = ((r['rec'] as Map)[kind] as num).toInt();
      await _load();
      if (mounted) {
        await Navigator.push(context, MaterialPageRoute(builder: (_) => _DonePage(kind: kind, name: '${me!['name']}', id: cloud.id ?? '', ms: ms)));
      }
    } on CloudErr catch (e) {
      HapticFeedback.heavyImpact();
      _load();
      if (mounted) {
        setState(() => busy = false);
        if (await _failSheet(context, e) && mounted) Future.microtask(() => _mark(kind));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _again() async {
    final s = await Navigator.push<FaceShots>(
        context, MaterialPageRoute(builder: (_) => FaceScanPage(register: true, title: 'Register again', name: '${me!['name']}')));
    if (s == null || !mounted) return;
    setState(() => busy = true);
    try {
      await cloud.registerAgain(s.photos, s.emb);
      if (mounted) toast(context, 'Sent. The owner must say OK.');
      await _load();
    } on CloudErr catch (e) {
      if (mounted) setState(() => err = e.msg);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = me;
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: whiteBar(context, 'My attendance', back: false, actions: [
        PopupMenuButton<int>(
          color: Colors.white,
          iconColor: C.nv,
          onSelected: (v) => v == 0 ? _again() : signOutAsk(context),
          itemBuilder: (_) => [
            if (m != null) const PopupMenuItem(value: 0, child: Text('Register face again')),
            const PopupMenuItem(value: 1, child: Text('Sign out')),
          ],
        ),
      ]),
      body: m == null
          ? Center(
              child: err == null
                  ? const CircularProgressIndicator(color: C.nv)
                  : Padding(
                      padding: const EdgeInsets.all(30),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Text(err!, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, color: C.ink)),
                        const SizedBox(height: 18),
                        BigBtn('Try again', onTap: _load),
                      ])))
          : RefreshIndicator(color: C.nv, onRefresh: _load, child: m['status'] == 'ok' ? _ok(m) : _wait(m)),
    );
  }

  Widget _idCard(Map m) => Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 20),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFE),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: const Color(0xFFE6ECF7)),
          boxShadow: shadow,
        ),
        child: Column(children: [
          Text('${m['name']}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: C.ink)),
          const SizedBox(height: 4),
          Text('${m['role']}', style: const TextStyle(fontSize: 14.5, color: C.ink)),
          const SizedBox(height: 18),
          const Text('Your staff ID', style: TextStyle(fontSize: 13.5, color: C.ink)),
          Text('${m['id']}', style: const TextStyle(fontSize: 54, height: 1.25, fontWeight: FontWeight.w600, letterSpacing: 2, color: C.nv)),
        ]),
      );

  Widget _wait(Map m) => ListView(padding: const EdgeInsets.fromLTRB(24, 18, 24, 30), children: [
        _idCard(m),
        const SizedBox(height: 30),
        Icon(m['status'] == 'rejected' ? Icons.block_rounded : Icons.hourglass_top_rounded, size: 46, color: const Color(0xFFB08A35)),
        const SizedBox(height: 14),
        Text(m['status'] == 'rejected' ? 'The owner did not accept this' : 'Waiting for owner OK',
            textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: C.ink)),
        const SizedBox(height: 8),
        Text(
            m['status'] == 'rejected'
                ? 'Talk to the owner. You can send new face photos from the menu at the top.'
                : 'Remember your ID and password. Login and logout open here after the owner says OK.',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 14.5, height: 1.5, color: C.ink)),
        if (err != null) ErrLine(err!),
      ]);

  Widget _ok(Map m) {
    final today = '${m['today']}', days = (m['days'] as Map?) ?? {}, r = (days[today] as Map?) ?? {};
    final a = (r['in'] as num?)?.toInt(), b = (r['out'] as num?)?.toInt();
    final d = parseYmd(today), list = days.keys.map((e) => '$e').toList()..sort((x, y) => y.compareTo(x));
    Widget time(String l, int? ms) => Expanded(
          child: Column(children: [
            Text(l, style: const TextStyle(fontSize: 13.5, color: C.ink)),
            const SizedBox(height: 5),
            Text(ms == null ? '– –' : clock(ms), style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w600, color: C.ink)),
          ]),
        );
    return ListView(padding: const EdgeInsets.fromLTRB(20, 12, 20, 30), children: [
      Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFE),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: const Color(0xFFE6ECF7)),
          boxShadow: shadow,
        ),
        child: Column(children: [
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${m['name']}', style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w600, color: C.ink)),
                const SizedBox(height: 4),
                Text('${m['role']} · ID ${m['id']}', style: const TextStyle(fontSize: 14, color: C.ink)),
              ]),
            ),
            Column(children: [
              Text('${d.day}', style: const TextStyle(fontSize: 34, height: 1.1, fontWeight: FontWeight.w600, color: C.nv)),
              Text('${monShort[d.month - 1]} ${d.year}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: Color(0xFFA67F2C))),
            ]),
          ]),
          const Padding(padding: EdgeInsets.symmetric(vertical: 16), child: Divider(height: 1, color: Color(0xFFDDE5F2))),
          Row(children: [time('Login', a), Container(width: 1, height: 36, color: const Color(0xFFD5DEEC)), time('Logout', b)]),
        ]),
      ),
      if (err != null) ErrLine(err!),
      const SizedBox(height: 18),
      if (a == null)
        BigBtn('Login with face', ic: Icons.face_rounded, busy: busy, color: kGreen, onTap: () => _mark('in'))
      else if (b == null)
        BigBtn('Logout with face', ic: Icons.face_rounded, busy: busy, onTap: () => _mark('out'))
      else
        const Center(
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: 10),
            child: Text('Today is finished', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: kGreen)),
          ),
        ),
      if (m['again'] == true)
        const Padding(
          padding: EdgeInsets.only(top: 14),
          child: Text('Your new face photos are waiting for the owner. The old ones work until then.',
              textAlign: TextAlign.center, style: TextStyle(fontSize: 13, height: 1.4, color: C.ink)),
        ),
      const SizedBox(height: 26),
      Text('${monFull[d.month - 1]} · ${list.length} days', style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600, color: C.ink)),
      const SizedBox(height: 10),
      for (final k in list) DayLine(k, (days[k] as Map)['in'] as num?, (days[k] as Map)['out'] as num?),
    ]);
  }
}

class DayLine extends StatelessWidget {
  final String day;
  final num? a, b;
  const DayLine(this.day, this.a, this.b, {super.key});
  @override
  Widget build(BuildContext context) {
    const s = TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500, color: C.ink);
    final mins = a != null && b != null ? ((b! - a!) / 60000).round() : null;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 11),
      decoration: const BoxDecoration(border: Border(top: BorderSide(color: Color(0xFFE6EBF4)))),
      child: Row(children: [
        SizedBox(width: 66, child: Text(nice(day), style: s.copyWith(fontWeight: FontWeight.w600))),
        Expanded(child: Text(a == null ? '– –' : clock(a!.toInt()), style: s)),
        Expanded(child: Text(b == null ? '– –' : clock(b!.toInt()), style: s)),
        Text(mins == null ? '' : '${mins ~/ 60}h ${mins % 60}m', style: s),
      ]),
    );
  }
}

/// Nothing to type: the face says who it is, and the login or logout is saved. The phone does not stay signed in.
Future<void> faceAttendance(BuildContext context) async {
  final nav = Navigator.of(context);
  final s = await nav.push<FaceShots>(
      MaterialPageRoute(builder: (_) => const FaceScanPage(register: false, title: 'Face Attendance')));
  if (s == null || !context.mounted) return;
  showDialog<void>(
      context: context, barrierDismissible: false, builder: (_) => const Center(child: CircularProgressIndicator(color: Colors.white)));
  var wait = true;
  void close() {
    if (wait) nav.pop();
    wait = false;
  }

  try {
    final r = await cloud.api('POST', '/face', {'emb': s.emb.first});
    final rec = r['rec'] as Map, name = '${r['name']}', pass = '${r['token']}';
    var kind = 'in';
    if (rec['out'] != null) {
      close();
      throw CloudErr(409, '$name, your login and logout are already done today.');
    }
    if (rec['in'] != null) {
      close();
      if (!context.mounted) return;
      final out = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          backgroundColor: Colors.white,
          title: Text(name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
          content: Text('Login was at ${clock((rec['in'] as num).toInt())}. Logout now?', style: const TextStyle(fontSize: 15)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('No')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Logout')),
          ],
        ),
      );
      if (out != true) return;
      kind = 'out';
    }
    final a = await cloud.api('POST', '/att', {'kind': kind, 'emb': s.emb.first}, pass);
    close();
    if (cloud.owner) cloud.sync();
    await nav.push(MaterialPageRoute(
        builder: (_) => _DonePage(kind: kind, name: name, id: '${r['id']}', ms: ((a['rec'] as Map)[kind] as num).toInt())));
  } on CloudErr catch (e) {
    close();
    HapticFeedback.heavyImpact();
    if (context.mounted && await _failSheet(context, e) && context.mounted) await faceAttendance(context);
  }
}

/// Says why the face login did not work and what to do; true = try again now.
Future<bool> _failSheet(BuildContext context, CloudErr e) async {
  final face = e.status == 422, net = e.status == 0, again = face || net || e.status >= 500;
  Widget tip(IconData ic, String t) => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Row(children: [
          Icon(ic, size: 21, color: C.nv),
          const SizedBox(width: 12),
          Expanded(child: Text(t, style: const TextStyle(fontSize: 14.5, height: 1.35, color: C.ink))),
        ]),
      );
  final r = await showModalBottomSheet<bool>(
    context: context,
    backgroundColor: Colors.white,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
    builder: (c) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 26, 24, 20),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 74,
            height: 74,
            decoration: const BoxDecoration(color: Color(0xFFFDF0F0), shape: BoxShape.circle),
            child: Icon(face ? Icons.face_retouching_off_rounded : net ? Icons.wifi_off_rounded : Icons.info_outline_rounded,
                size: 38, color: const Color(0xFFDC2626)),
          ),
          const SizedBox(height: 16),
          Text(face ? 'Face did not match' : net ? 'No internet' : 'Not done',
              style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w600, color: C.ink)),
          const SizedBox(height: 6),
          if (face) ...[
            tip(Icons.wb_sunny_outlined, 'Stand where light falls on your face'),
            tip(Icons.remove_red_eye_outlined, 'Remove cap, mask or dark glasses'),
            tip(Icons.support_agent_rounded, 'Still not working? The owner can mark you present'),
          ] else
            Text(net ? 'Your attendance is not saved yet. Turn on the internet and try again.' : e.msg,
                textAlign: TextAlign.center, style: const TextStyle(fontSize: 15, height: 1.45, color: C.ink)),
          const SizedBox(height: 22),
          BigBtn(again ? 'Try again' : 'OK', onTap: () => Navigator.pop(c, again)),
          if (again) TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Close', style: TextStyle(color: C.ink))),
        ]),
      ),
    ),
  );
  return r == true;
}

class _DonePage extends StatelessWidget {
  final String kind, name, id;
  final int ms;
  const _DonePage({required this.kind, required this.name, required this.id, required this.ms});
  @override
  Widget build(BuildContext context) {
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(26, 20, 26, 26),
          child: Column(children: [
            const Spacer(),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 900),
              curve: Curves.elasticOut,
              builder: (_, v, child) => Transform.scale(scale: v, child: child),
              child: Container(
                width: 150,
                height: 150,
                padding: const EdgeInsets.all(15),
                decoration: const BoxDecoration(
                  color: Color(0xFFF3FAF5),
                  shape: BoxShape.circle,
                  boxShadow: [BoxShadow(color: Color(0x240E8439), blurRadius: 16, offset: Offset(0, 6))],
                ),
                child: Container(
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                        begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF17A04A), kGreen, Color(0xFF0A6E2F)]),
                  ),
                  child: const Icon(Icons.check_rounded, size: 74, color: Colors.white),
                ),
              ),
            ),
            const SizedBox(height: 24),
            Text(kind == 'in' ? 'You are present' : 'Logout done', style: const TextStyle(fontSize: 29, fontWeight: FontWeight.w600, color: kGreen)),
            const SizedBox(height: 6),
            Text(name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: C.ink)),
            const SizedBox(height: 26),
            Text(clock(ms), style: const TextStyle(fontSize: 36, fontWeight: FontWeight.w600, color: C.nv)),
            const SizedBox(height: 6),
            Text('${d.day} ${monFull[d.month - 1]} ${d.year} · ID $id', style: const TextStyle(fontSize: 15, color: C.ink)),
            const Spacer(flex: 2),
            BigBtn('Done', onTap: () => Navigator.pop(context)),
          ]),
        ),
      ),
    );
  }
}

/* ---------------- OWNER: APPROVALS ---------------- */

class ApprovalsPage extends StatelessWidget {
  const ApprovalsPage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFFF6F8FC),
        appBar: whiteBar(context, 'Approvals'),
        body: ListenableBuilder(
          listenable: cloud,
          builder: (_, __) => cloud.waiting.isEmpty
              ? const Center(child: Text('Nobody is waiting', style: TextStyle(fontSize: 16, color: C.ink)))
              : ListView(padding: const EdgeInsets.all(16), children: [
                  for (final m in cloud.waiting) _Ask(m, key: ValueKey('${m.id}${m.again}')),
                ]),
        ),
      );
}

class _Ask extends StatefulWidget {
  final Member m;
  const _Ask(this.m, {super.key});
  @override
  State<_Ask> createState() => _AskState();
}

class _AskState extends State<_Ask> {
  bool busy = false;
  Worker? link;

  static String _last10(String s) {
    final d = s.replaceAll(RegExp(r'\D'), '');
    return d.length > 10 ? d.substring(d.length - 10) : d;
  }

  List<Worker> get _free => ws.list.where((w) => w.code.isEmpty).toList();

  @override
  void initState() {
    super.initState();
    for (final w in _free) {
      if (w.phone.isNotEmpty && _last10(w.phone) == _last10(widget.m.phone)) link = w;
    }
  }

  Future<void> _do(bool ok) async {
    setState(() => busy = true);
    try {
      await cloud.approve(widget.m, ok, link);
      if (mounted) toast(context, ok ? 'Approved' : 'Rejected');
    } on CloudErr catch (e) {
      if (mounted) toast(context, e.msg);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget _pic(String set, int n, [String? l]) => Column(children: [
        ClipOval(
          child: Image.network('$kCloud/owner/photo?id=${widget.m.id}&set=$set&n=$n',
              headers: cloud.authHeader,
              width: 86,
              height: 86,
              fit: BoxFit.cover,
              alignment: const Alignment(0, -.4),
              gaplessPlayback: true,
              errorBuilder: (_, __, ___) => Container(
                  width: 86, height: 86, color: const Color(0xFFE8EFFC), child: const Icon(Icons.person_rounded, size: 40, color: Color(0xFF8FA9DB)))),
        ),
        if (l != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(l, style: const TextStyle(fontSize: 13, color: C.ink))),
      ]);

  @override
  Widget build(BuildContext context) {
    final m = widget.m;
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: cardDeco(20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(m.name, style: const TextStyle(fontSize: 18.5, fontWeight: FontWeight.w600, color: C.ink)),
              const SizedBox(height: 4),
              Text('${m.role} · ID ${m.id}', style: const TextStyle(fontSize: 14, color: C.ink)),
            ]),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
                color: m.again ? const Color(0xFFFAF3E3) : const Color(0xFFE8EFFC), borderRadius: BorderRadius.circular(9)),
            child: Text(m.again ? 'Register again' : 'New staff',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: m.again ? const Color(0xFF8A6A1F) : C.nv)),
          ),
        ]),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: m.again
              ? [_pic('now', 0, 'Old photo'), const Icon(Icons.arrow_forward_rounded, color: C.nv), _pic('new', 0, 'New photo')]
              : [for (var i = 0; i < 3; i++) _pic('now', i)],
        ),
        const SizedBox(height: 14),
        InkWell(
          onTap: () => openUrl('tel:${m.phone}'),
          child: Row(children: [
            const Icon(Icons.call_outlined, size: 20, color: C.ink),
            const SizedBox(width: 9),
            Text(m.phone, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: C.ink)),
          ]),
        ),
        if (!m.again && _free.isNotEmpty) ...[
          const SizedBox(height: 14),
          DropdownButtonFormField<String>(
            initialValue: link?.id ?? '',
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Who is this in My Staff?'),
            items: [
              const DropdownMenuItem(value: '', child: Text('New person')),
              for (final w in _free) DropdownMenuItem(value: w.id, child: Text(w.name.isEmpty ? 'No name' : w.name)),
            ],
            onChanged: (v) => link = v == null || v.isEmpty ? null : ws.list.firstWhere((w) => w.id == v),
          ),
        ],
        const SizedBox(height: 16),
        Row(children: [
          for (final ok in const [false, true]) ...[
            Expanded(
              child: SizedBox(
                height: 48,
                child: TextButton.icon(
                  style: TextButton.styleFrom(
                      foregroundColor: ok ? Colors.white : const Color(0xFFDC2626),
                      backgroundColor: ok ? kGreen : const Color(0xFFFDF0F0),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                  onPressed: busy ? null : () => _do(ok),
                  icon: Icon(ok ? Icons.check_rounded : Icons.close_rounded, size: 20),
                  label: Text(ok ? 'Approve' : 'Reject', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                ),
              ),
            ),
            if (!ok) const SizedBox(width: 11),
          ],
        ]),
      ]),
    );
  }
}

/// A small cloud on the home page: are the bills safe on the server?
class SavedSign extends StatelessWidget {
  const SavedSign({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: cloud,
        builder: (_, __) {
          final p = cloud.problem;
          final (ic, col, msg) = !cloud.owner
              ? (Icons.cloud_off_rounded, const Color(0xFFFFC9C9), 'Bills are only on this phone. Login as owner to save them on the server.')
              : p == null && cloud.saved == null
                  ? (Icons.cloud_sync_rounded, Colors.white, 'Saving...')
                  : p == null
                      ? (Icons.cloud_done_rounded, const Color(0xFF9BE8B4), 'All bills are saved on the server · ${clock(cloud.saved!.millisecondsSinceEpoch)}')
                      : p.status == 0
                          ? (Icons.cloud_off_rounded, const Color(0xFFFFE08A), 'No internet. Bills are safe on this phone and go to the server when internet comes.')
                          : (Icons.cloud_off_rounded, const Color(0xFFFFC9C9), p.status == 401 ? 'Please login again to save bills on the server.' : p.msg);
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              if (!cloud.owner || p?.status == 401) {
                Navigator.push(context, MaterialPageRoute(builder: (_) => const LoginPage()));
              } else {
                cloud.sync();
              }
              toast(context, msg);
            },
            child: Padding(padding: const EdgeInsets.all(5), child: Icon(ic, size: 23, color: col)),
          );
        },
      );
}

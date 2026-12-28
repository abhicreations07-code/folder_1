import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'package:shared_preferences/shared_preferences.dart';

import 'cloud.dart';
import 'data.dart';
import 'face.dart';
import 'main.dart';
import 'staff.dart';
import 'trip.dart';
import 'ui.dart';
import 'workers.dart';

/// Owner or staff first; then every day starts with the face. A phone that already holds the shop's bills
/// can always be opened without a login.
Widget startPage() => switch (cloud.role) {
      'staff' => const StaffHome(),
      'owner' => const OwnerGate(),
      _ => cloud.noLogin ? const Shell() : const WhoPage(),
    };

Future<FaceShots?> scanFace(BuildContext context, {bool register = false, required String title, String name = ''}) =>
    Navigator.push<FaceShots>(
        context, MaterialPageRoute(builder: (_) => FaceScanPage(register: register, title: title, name: name)));

void goStart(BuildContext context) {
  cloud.start();
  Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => startPage()), (_) => false);
}

Future<void> signOutAsk(BuildContext context) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('Logout?'),
      content: const Text('You will need the password to open this again on this phone.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Logout')),
      ],
    ),
  );
  if (ok != true || !context.mounted) return;
  if (cloud.role == 'staff') await Track.i.logout(); // nothing is seen after a logout
  await cloud.signOut();
  if (context.mounted) goStart(context);
}

/* ---------------- WHO ARE YOU ---------------- */

class WhoPage extends StatelessWidget {
  const WhoPage({super.key});

  @override
  Widget build(BuildContext context) {
    Widget one(bool staff, String t, String sub) => Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Material(
            color: Colors.white,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(22), side: const BorderSide(color: Color(0xFFDDE4F0), width: 1.6)),
            child: InkWell(
              borderRadius: BorderRadius.circular(22),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => LoginPage(staff: staff))),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 11, 12, 11),
                child: Row(children: [
                  roundFace(staff, size: 62, frame: false),
                  const SizedBox(width: 17),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(t, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: C.nv)),
                      const SizedBox(height: 1),
                      if (sub.isNotEmpty) Text(sub, style: const TextStyle(fontSize: 14, color: Color(0xFF475569))),
                    ]),
                  ),
                  const Icon(Icons.chevron_right_rounded, size: 28, color: C.nv),
                ]),
              ),
            ),
          ),
        );
    return BluePage(
      high: 226,
      back: Navigator.canPop(context),
      head: Padding(
          padding: const EdgeInsets.only(top: 14), child: Image.asset('assets/img/splash_logo.png', width: 160, fit: BoxFit.contain)),
      children: [
        Panel(
          pad: const EdgeInsets.fromLTRB(18, 26, 18, 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const FaceStart(),
            const OrLine(),
            one(false, 'Owner login', 'For daily attendance'),
            one(true, 'Staff login', 'For daily attendance'),
          ]),
        ),
        if (!Navigator.canPop(context))
          ListenableBuilder(
            listenable: Store.i,
            builder: (_, __) => cloud.hadApp || Store.i.bills.isNotEmpty
                ? Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: TextButton(
                        onPressed: () async {
                          await cloud.openPlain();
                          if (context.mounted) goStart(context);
                        },
                        child: const Text('Open without login',
                            style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: C.v))),
                  )
                : const SizedBox(),
          ),
      ],
    );
  }
}

/// The big round button for the daily login and logout: the face says who it is.
class FaceStart extends StatelessWidget {
  const FaceStart({super.key});

  /// Who registers: the owner (one person, one email) or a staff member.
  Future<void> _register(BuildContext context) async {
    final staff = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
      builder: (c) {
        Widget one(bool staff, String t, String sub) => Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Material(
                color: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20), side: const BorderSide(color: Color(0xFFDDE4F0), width: 1.5)),
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => Navigator.pop(c, staff),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(13, 11, 12, 11),
                    child: Row(children: [
                      roundFace(staff, size: 56, frame: false),
                      const SizedBox(width: 15),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(t, style: const TextStyle(fontSize: 17.5, fontWeight: FontWeight.w700, color: C.nv)),
                          if (sub.isNotEmpty) Text(sub, style: const TextStyle(fontSize: 13.5, color: Color(0xFF475569))),
                        ]),
                      ),
                      const Icon(Icons.chevron_right_rounded, color: C.nv),
                    ]),
                  ),
                ),
              ),
            );
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Text('Face registration', style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: C.nv, letterSpacing: -.3)),
              one(false, 'Owner', ''),
              one(true, 'Staff', ''),
            ]),
          ),
        );
      },
    );
    if (staff == null || !context.mounted) return;
    Navigator.push(context, MaterialPageRoute(builder: (_) => staff ? const CreateIdPage() : const ShopCodePage(signUp: true)));
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Center(
          child: GestureDetector(
            onTap: () => faceAttendance(context),
            child: const ScanSign(),
          ),
        ),
        const SizedBox(height: 13),
        const Text('Face Attendance',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: C.nv, letterSpacing: -.3)),
        const SizedBox(height: 14),
        BigBtn('Scan face', onTap: () => faceAttendance(context)),
        const SizedBox(height: 10),
        SizedBox(
          height: 50,
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
                foregroundColor: C.nv,
                backgroundColor: Colors.white,
                side: const BorderSide(color: Color(0xFFB9C7E0), width: 1.4),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
            onPressed: () => _register(context),
            icon: const Icon(Icons.person_add_alt_1_outlined, size: 21),
            label: const Text('Face registration', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600)),
          ),
        ),
      ]);
}

class OrLine extends StatelessWidget {
  const OrLine({super.key});
  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.symmetric(vertical: 15),
        child: Row(children: [
          Expanded(child: Divider(height: 1, color: Color(0xFFE2E8F0))),
          Padding(
              padding: EdgeInsets.symmetric(horizontal: 12), child: Text('or', style: TextStyle(fontSize: 14, color: Color(0xFF64748B)))),
          Expanded(child: Divider(height: 1, color: Color(0xFFE2E8F0))),
        ]),
      );
}

/// The blue page with the round picture that every sign-in form sits on.
class _FormPage extends StatelessWidget {
  final bool staff;
  final String title;
  final List<Widget> children;
  const _FormPage({required this.staff, required this.title, required this.children});
  @override
  Widget build(BuildContext context) => BluePage(high: 176, face: roundFace(staff), children: [
        Panel(
          pad: const EdgeInsets.fromLTRB(20, 62, 20, 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(title,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w800, color: C.nv, letterSpacing: -.3)),
            const SizedBox(height: 7),
            ...children,
          ]),
        ),
      ]);
}

Widget _link(String a, String b, VoidCallback f) => TextButton(
      onPressed: f,
      child: Text.rich(
          TextSpan(children: [
            TextSpan(text: a, style: const TextStyle(color: Color(0xFF475569), fontWeight: FontWeight.w400)),
            TextSpan(text: b, style: const TextStyle(color: C.v, fontWeight: FontWeight.w700)),
          ]),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 14.5)),
    );

const _noteStyle = TextStyle(fontSize: 13, height: 1.45, color: Color(0xFF475569));

/* ---------------- SIGN IN ---------------- */

class LoginPage extends StatefulWidget {
  final bool staff;
  const LoginPage({super.key, this.staff = false});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final email = TextEditingController(), pw = TextEditingController();
  bool busy = false;
  String? err;

  Future<void> _login() async {
    FocusScope.of(context).unfocus();
    setState(() {
      busy = true;
      err = null;
    });
    try {
      widget.staff ? await cloud.staffLogin(email.text.trim(), pw.text) : await cloud.ownerLogin(email.text.trim(), pw.text);
      if (mounted) goStart(context);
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
      if (mounted) goStart(context);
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
  Widget build(BuildContext context) {
    final staff = widget.staff;
    void open(Widget p) => Navigator.push(context, MaterialPageRoute(builder: (_) => p));
    return _FormPage(staff: staff, title: staff ? 'Staff sign in' : 'Owner sign in', children: [
      const SizedBox(height: 11),
      BigBtn('Login with face', color: kAdv, onTap: busy ? null : () => faceAttendance(context)),
      const OrLine(),
      LoginField(email, 'Email', Icons.mail_outline_rounded, kb: TextInputType.emailAddress),
      LoginField(pw, 'Password', Icons.lock_outline_rounded, secret: true, onDone: _login),
      Align(
        alignment: Alignment.centerRight,
        child: TextButton(
          onPressed: () => open(staff ? ForgotPage(email: email.text.trim()) : const ShopCodePage()),
          child: const Text('Forgot password?', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: C.v)),
        ),
      ),
      if (err != null) Padding(padding: const EdgeInsets.only(bottom: 12), child: ErrLine(err!)),
      BigBtn('Sign in', busy: busy, onTap: _login),
      if (!staff) const OrLine(),
      if (!staff)
      SizedBox(
        height: 50,
        child: OutlinedButton(
          style: OutlinedButton.styleFrom(
              foregroundColor: C.ink,
              side: const BorderSide(color: Color(0xFFD5DEEC), width: 1.4),
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
          onPressed: busy ? null : _google,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
              // Google's own picture, put in by the build
              Image.asset('assets/img/google.png', height: 34, errorBuilder: (_, __, ___) => const SizedBox()),
            const SizedBox(width: 9),
            const Text('Sign in with Google', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600)),
          ]),
        ),
      ),
      const SizedBox(height: 8),
      _link(staff ? 'New staff? ' : 'New here? ', 'Sign up', () => open(staff ? const CreateIdPage() : const ShopCodePage(signUp: true))),
    ]);
  }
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
      if (widget.signUp && mounted) await _face();
      if (mounted) goStart(context);
    } on CloudErr catch (e) {
      if (mounted) setState(() => err = e.msg);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  /// The owner's face right after the email, and the first login with it. Skipped or no internet: it is asked on the next page.
  Future<void> _face() async {
    final s = await scanFace(context, register: true, title: 'Face registration', name: ownerName());
    if (s == null) return;
    try {
      await cloud.api('POST', '/owner/face', {'emb': s.emb});
      final r = await cloud.api('POST', '/owner/att', {'kind': 'in', 'emb': s.emb.first});
      (await SharedPreferences.getInstance()).setString('owner_day', todayStr());
      if (!mounted) return;
      await Navigator.push(context,
          MaterialPageRoute(builder: (_) => DonePage(kind: 'in', name: ownerName(), staff: false, rec: r['rec'] as Map, pic: s.pic)));
    } on CloudErr catch (_) {}
  }

  @override
  Widget build(BuildContext context) => _FormPage(staff: false, title: widget.signUp ? 'Owner registration' : 'New password', children: [
        Text(
            widget.signUp
                ? 'Only one owner, with one email. Your face is registered next.'
                : 'Type the shop code that you kept safe, then choose a new password.',
            textAlign: TextAlign.center,
            style: _noteStyle),
        if (!widget.signUp) LoginField(code, 'Shop code', Icons.key_rounded, cap: TextCapitalization.characters),
        LoginField(email, 'Email', Icons.mail_outline_rounded, kb: TextInputType.emailAddress),
        LoginField(pw, 'New password (6+ letters)', Icons.lock_outline_rounded, secret: true, onDone: _go),
        if (err != null) ErrLine(err!),
        const SizedBox(height: 18),
        BigBtn(widget.signUp ? 'Next: Face registration' : 'Save and open', busy: busy, onTap: _go),
        const SizedBox(height: 6),
        _link('Already signed up? ', 'Sign in', () => Navigator.pop(context)),
      ]);
}

/* ---------------- STAFF: FORGOT PASSWORD ---------------- */

/// The email and the person's own face are enough to choose a new password.
class ForgotPage extends StatefulWidget {
  final String email;
  const ForgotPage({super.key, this.email = ''});
  @override
  State<ForgotPage> createState() => _ForgotPageState();
}

class _ForgotPageState extends State<ForgotPage> {
  late final email = TextEditingController(text: widget.email);
  final pw = TextEditingController();
  bool busy = false;
  String? err;

  Future<void> _go() async {
    FocusScope.of(context).unfocus();
    final e = email.text.trim().isEmpty
            ? 'Enter the email you signed up with.'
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
      await cloud.forgot(email.text.trim(), pw.text, s.emb.first);
      if (mounted) goStart(context);
    } on CloudErr catch (e) {
      if (mounted) setState(() => err = e.status == 403 ? 'Email or face did not match. Check and try again.' : e.msg);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => _FormPage(staff: true, title: 'New password', children: [
        const Text('Choose a new password yourself. Your face shows that it is you.', textAlign: TextAlign.center, style: _noteStyle),
        LoginField(email, 'Email', Icons.mail_outline_rounded, kb: TextInputType.emailAddress),
        LoginField(pw, 'New password (6+ letters)', Icons.lock_outline_rounded, secret: true, onDone: _go),
        if (err != null) ErrLine(err!),
        const SizedBox(height: 18),
        BigBtn('Show face and save', ic: Icons.face_rounded, busy: busy, onTap: _go),
      ]);
}

/* ---------------- STAFF: SIGN UP ---------------- */

class CreateIdPage extends StatefulWidget {
  const CreateIdPage({super.key});
  @override
  State<CreateIdPage> createState() => _CreateIdPageState();
}

class _CreateIdPageState extends State<CreateIdPage> {
  final name = TextEditingController(), phone = TextEditingController(), email = TextEditingController(), pw = TextEditingController(), pw2 = TextEditingController();
  String role = 'Helper';
  bool busy = false;
  FaceShots? shots;
  String? err;

  Future<void> _go() async {
    FocusScope.of(context).unfocus();
    final e = name.text.trim().isEmpty
        ? 'Enter the name.'
        : phone.text.replaceAll(RegExp(r'\D'), '').length < 10
            ? 'Enter the 10 digit mobile number.'
            : !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email.text.trim())
                ? 'Email is not correct.'
                : pw.text.length < 6
                    ? 'Password must have 6 letters or more.'
                    : pw.text != pw2.text
                        ? 'The two passwords are not the same.'
                        : null;
    setState(() => err = e);
    if (e != null) return;
    if (shots == null && await _last() != true) return;
    if (!mounted) return;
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
      if (mounted) goStart(context);
    } on CloudErr catch (e) {
      if (mounted) setState(() => err = e.msg);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  /// The kind of work and the yes to the face photos, just before the camera opens.
  Future<bool?> _last() {
    var agree = false;
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
      builder: (c) => StatefulBuilder(
        builder: (c, set) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 18),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Text('Your work', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: C.nv)),
              const SizedBox(height: 13),
              Row(children: [
                for (final r in workerRoles) ...[
                  Expanded(
                    child: GestureDetector(
                      onTap: () => set(() => role = r),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        height: 46,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: role == r ? C.nv : Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: role == r ? C.nv : const Color(0xFFD5DEEC), width: 1.3),
                        ),
                        child: Text(r,
                            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: role == r ? Colors.white : C.ink)),
                      ),
                    ),
                  ),
                  if (r != workerRoles.last) const SizedBox(width: 9),
                ],
              ]),
              const SizedBox(height: 12),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                activeColor: kAdv,
                value: agree,
                onChanged: (v) => set(() => agree = v ?? false),
                title: const Text('I agree: my face photos are saved online and shown to the owner, only for attendance.',
                    style: TextStyle(fontSize: 13.5, height: 1.4, color: C.ink)),
              ),
              const SizedBox(height: 14),
              BigBtn('Next: face photos', onTap: agree ? () => Navigator.pop(c, true) : null, color: agree ? null : const Color(0xFFCBD5E1)),
            ]),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => _FormPage(staff: true, title: 'Staff sign up', children: [
        LoginField(name, 'Name', Icons.person_outline_rounded, cap: TextCapitalization.words),
        LoginField(phone, 'Mobile number', Icons.smartphone_rounded, kb: TextInputType.phone),
        LoginField(email, 'Email', Icons.mail_outline_rounded, kb: TextInputType.emailAddress),
        LoginField(pw, 'Password', Icons.lock_outline_rounded, secret: true),
        LoginField(pw2, 'Password again', Icons.lock_outline_rounded, secret: true, onDone: _go),
        if (err != null) ErrLine(err!),
        const SizedBox(height: 18),
        BigBtn(shots == null ? 'Sign up' : 'Send to owner', busy: busy, onTap: _go),
        const SizedBox(height: 13),
        const Text('The owner checks and approves. After that, sign in with this email and password.',
            textAlign: TextAlign.center, style: _noteStyle),
        const SizedBox(height: 4),
        _link('Already signed up? ', 'Sign in', () => Navigator.pop(context)),
      ]);
}

/* ---------------- FACE ATTENDANCE ---------------- */

/// Nothing to type: the face says who it is, and the login or logout is saved. The phone does not stay signed in.
Future<void> faceAttendance(BuildContext context) async {
  final nav = Navigator.of(context);
  final s = await nav.push<FaceShots>(MaterialPageRoute(
      builder: (_) => FaceScanPage(
          register: false, title: 'Face Attendance', find: (e) async {
            final r = await cloud.api('POST', '/face', {'emb': e, if (cloud.role == null) 'devs': cloud.devs});
            return (r['open'] as Map?)?['role'] == 'owner' ? {...r, 'name': ownerName()} : r;
          })));
  if (s == null || !context.mounted) return;
  var wait = false;
  void close() {
    if (wait) nav.pop();
    wait = false;
  }

  try {
    if (s.found == null) throw s.err is CloudErr ? s.err as CloudErr : CloudErr(0, 'No internet');
    final r = s.found!, rec = r['rec'] as Map, name = '${r['name']}', pass = '${r['token']}';
    var kind = 'in';
    if (r['open'] != null && cloud.role == null) {
      // this phone knows the person: login for the day if it is not done yet, and the own page opens
      await cloud.openAs(r['open'] as Map);
      final own = cloud.owner;
      if (rec['in'] == null) {
        try {
          final a = await cloud.api('POST', own ? '/owner/att' : '/att', {'kind': 'in', 'emb': s.emb.first});
          if (own) (await SharedPreferences.getInstance()).setString('owner_day', todayStr());
          await nav.push(MaterialPageRoute(
              builder: (_) => DonePage(kind: 'in', name: name, staff: !own, rec: a['rec'] as Map, pic: s.pic)));
        } on CloudErr catch (_) {} // the page itself asks again
      }
      if (nav.context.mounted) goStart(nav.context);
      return;
    }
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
          title: Row(children: [
            if (s.pic != null) ...[TickPhoto(s.pic!, size: 58), const SizedBox(width: 13)],
            Expanded(child: Text(name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600))),
          ]),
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
    if (!context.mounted) return;
    wait = true;
    showDialog<void>(
        context: context, barrierDismissible: false, builder: (_) => const Center(child: CircularProgressIndicator(color: Colors.white)));
    final a = await cloud.api('POST', '/att', {'kind': kind, 'emb': s.emb.first}, pass);
    close();
    if (cloud.owner) cloud.sync();
    await nav.push(MaterialPageRoute(
        builder: (_) => DonePage(kind: kind, name: name, rec: a['rec'] as Map, pic: s.pic)));
    if (cloud.role == null && nav.context.mounted) toast(nav.context, 'To open your page here, login with email once');
  } on CloudErr catch (e) {
    close();
    HapticFeedback.heavyImpact();
    if (context.mounted && await failSheet(context, e, cloud.role == null) && context.mounted) await faceAttendance(context);
  }
}

/// Says why the face login did not work and what to do; true = try again now.
Future<bool> failSheet(BuildContext context, CloudErr e, [bool first = false]) async {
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
            first
                ? tip(Icons.mail_outline_rounded, 'First time on this phone? Login with email once, then face is enough')
                : tip(Icons.support_agent_rounded, 'Still not working? The owner can mark you present'),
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

/* ---------------- OWNER: APPROVALS ---------------- */

/// On the owner's home page: somebody registered and waits for a yes.
class WaitingCard extends StatelessWidget {
  const WaitingCard({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: cloud,
        builder: (_, __) {
          final l = cloud.waiting;
          if (!cloud.owner || l.isEmpty) return const SizedBox.shrink();
          return Container(
            margin: const EdgeInsets.only(bottom: 14),
            decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: const Color(0xFFBFE0CB), width: 1.4),
                boxShadow: const [BoxShadow(color: Color(0x140B2A6B), blurRadius: 10, offset: Offset(0, 3))]),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(22),
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ApprovalsPage())),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
                  child: Row(children: [
                    const CircleAvatar(
                        radius: 23, backgroundColor: Color(0xFFE7F6EC), child: Icon(Icons.how_to_reg_outlined, size: 25, color: kGreen)),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(l.length == 1 ? l.first.name : '${l.length} staff',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700, color: C.nv)),
                        Text(l.length == 1 ? '${l.first.role} · waiting for you' : 'Waiting for you',
                            style: const TextStyle(fontSize: 13.5, color: Color(0xFF475569))),
                      ]),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 10),
                      decoration: BoxDecoration(color: kGreen, borderRadius: BorderRadius.circular(13)),
                      child: const Text('Approve', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: Colors.white)),
                    ),
                  ]),
                ),
              ),
            ),
          );
        },
      );
}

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
              Text('${m.role} · ${m.email}', style: const TextStyle(fontSize: 14, color: C.ink)),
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
  final bool onWhite; // deeper colours, to be seen on white
  const SavedSign({super.key, this.onWhite = false});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: cloud,
        builder: (_, __) {
          final p = cloud.problem;
          if (!cloud.owner) return const SizedBox(); // no online saving on this phone
          final (ic, col, msg) = p == null && cloud.saved == null
                  ? (Icons.cloud_sync_rounded, onWhite ? const Color(0xFF64748B) : Colors.white, 'Saving...')
                  : p == null
                      ? (Icons.cloud_done_rounded, onWhite ? const Color(0xFF16A34A) : const Color(0xFF9BE8B4), 'All bills are saved on the server · ${clock(cloud.saved!.millisecondsSinceEpoch)}')
                      : p.status == 0
                          ? (Icons.cloud_off_rounded, onWhite ? const Color(0xFFD97706) : const Color(0xFFFFE08A), 'No internet. Bills are safe on this phone and go to the server when internet comes.')
                          : (Icons.cloud_off_rounded, onWhite ? const Color(0xFFDC2626) : const Color(0xFFFFC9C9), p.status == 401 ? 'Please login again to save bills on the server.' : p.msg);
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              if (p?.status == 401) {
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

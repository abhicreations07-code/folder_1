import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../cloud_config.dart';
import '../data.dart';
import '../ui.dart';

/// Login: Email + Password (Sign in / Sign up) లేదా Google — OTP లేదు.
/// Accounts మన Cloudflare server లో (password లు hash గా మాత్రమే).
class LoginPage extends StatefulWidget {
  final VoidCallback onDone;
  const LoginPage({super.key, required this.onDone});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> with SingleTickerProviderStateMixin {
  late final AnimationController _wing = AnimationController(vsync: this, duration: const Duration(milliseconds: 700))..repeat(reverse: true);
  final _name = TextEditingController();
  final _mail = TextEditingController();
  final _pass = TextEditingController();
  bool _up = false; // Sign up page
  bool _show = false; // password చూపించు
  bool _busy = false;
  bool _gBusy = false; // Google తో login అవుతోంది
  String? _err;

  // తెల్లని premium theme
  static const _ink = Color(0xFF14203F);
  static const _sub = Color(0xFF6B7690);
  static const _fill = Color(0xFFF5F7FB);
  static const _line = Color(0xFFE1E6EF);
  static const _r = 16.0; // అన్ని boxes కి ఒకే curve
  static const _h = 52.0;

  @override
  void dispose() {
    _wing.dispose();
    _name.dispose();
    _mail.dispose();
    _pass.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final email = _mail.text.trim().toLowerCase();
    final pass = _pass.text;
    if (_up && _name.text.trim().isEmpty) return setState(() => _err = 'పేరు ఇవ్వండి');
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$').hasMatch(email)) return setState(() => _err = 'Email సరిగ్గా ఇవ్వండి');
    if (pass.length < 6) return setState(() => _err = 'Password కనీసం 6 అక్షరాలు');
    setState(() {
      _err = null;
      _busy = true;
    });
    var ok = false;
    try {
      ok = await _finish(_up ? 'signup' : 'signin', {'name': _name.text.trim(), 'email': email, 'password': pass});
    } catch (_) {
      if (mounted) setState(() => _err = 'Internet చూడండి, మళ్ళీ ప్రయత్నించండి');
    } finally {
      // login అయితే spinner అలాగే — తర్వాతి page వచ్చేవరకు button మారి blink అవ్వకుండా
      if (mounted && !ok) setState(() => _busy = false);
    }
  }

  /// server కి పంపి, సరైతే login పూర్తి
  Future<bool> _finish(String what, Map<String, dynamic> body) async {
    final c = HttpClient()..connectionTimeout = const Duration(seconds: 20);
    try {
      final rq = await c.postUrl(Uri.parse('$kFilesBase/auth/$what'));
      rq.headers.contentType = ContentType.json;
      rq.write(jsonEncode(body));
      final rs = await rq.close().timeout(const Duration(seconds: 30));
      final txt = await rs.transform(utf8.decoder).join();
      if (rs.statusCode != 200) {
        if (mounted) setState(() => _err = txt.length < 120 ? txt : 'Login కాలేదు (${rs.statusCode})');
        return false;
      }
      final m = jsonDecode(txt) as Map;
      final sp = await SharedPreferences.getInstance();
      await sp.setString('auth_token', '${m['token']}');
      await sp.setString('auth_name', '${m['name']}');
      Store.I.phone = '${m['email']}'; // login అయిన account (email)
      Store.I.save();
      widget.onDone();
      return true;
    } finally {
      c.close();
    }
  }

  Future<void> _google() async {
    if (_busy) return;
    FocusScope.of(context).unfocus(); // keyboard వల్ల page కదలకుండా
    setState(() {
      _err = null;
      _busy = _gBusy = true;
    });
    var ok = false;
    try {
      final g = GoogleSignIn(scopes: const ['email'], serverClientId: kGoogleWebClientId);
      try {
        await g.signOut(); // ప్రతిసారి account ఎంచుకునేలా
      } catch (_) {}
      final acc = await g.signIn();
      if (acc == null) {
        // వెనక్కి వెళ్ళారు, లేదా Google login ఆపింది — ఏమీ చెప్పకుండా ఉండకూడదు
        if (mounted) setState(() => _err = 'Google login పూర్తి కాలేదు — account ఎంచుకుని మళ్ళీ ప్రయత్నించండి');
        return;
      }
      final idToken = (await acc.authentication).idToken;
      if (idToken == null) {
        if (mounted) setState(() => _err = 'Google login కాలేదు — మళ్ళీ ప్రయత్నించండి');
        return;
      }
      ok = await _finish('google', {'idToken': idToken});
    } on PlatformException catch (e) {
      if (mounted) setState(() => _err = e.code == 'network_error' ? 'Internet చూడండి' : 'Google login కాలేదు (${e.code})');
    } catch (_) {
      if (mounted) setState(() => _err = 'Google login కాలేదు — మళ్ళీ ప్రయత్నించండి');
    } finally {
      if (mounted && !ok) setState(() => _busy = _gBusy = false);
    }
  }
  void _forgot() => toast(context, 'Password మార్చడానికి admin ని సంప్రదించండి — త్వరలో email link వస్తుంది');

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(statusBarColor: Colors.transparent, statusBarIconBrightness: Brightness.dark, statusBarBrightness: Brightness.light),
      child: Scaffold(
        backgroundColor: Colors.white,
        body: Stack(children: [
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(32, 16, 32, 24),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Center(child: _logo()),
                  const SizedBox(height: 8),
                  const Center(
                    child: Text('CHINNARI', style: TextStyle(color: _ink, fontSize: 14, fontWeight: FontWeight.w600, letterSpacing: 5, height: 1.1)),
                  ),
                  const SizedBox(height: 26),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 260),
                    // ఎడమ వైపుకి సమానంగా (boxes తో ఒకే వరుస)
                    layoutBuilder: (cur, prev) => Stack(alignment: Alignment.centerLeft, children: [...prev, if (cur != null) cur]),
                    child: Column(key: ValueKey(_up), crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(_up ? 'Sign up' : 'Sign in', style: const TextStyle(color: _ink, fontSize: 24, fontWeight: FontWeight.w600, letterSpacing: -.2)),
                      const SizedBox(height: 2),
                      Text(_up ? 'Create your Chinnari account' : 'Welcome back', style: const TextStyle(color: _sub, fontSize: 13.5)),
                    ]),
                  ),
                  const SizedBox(height: 14),
                  if (_up) ...[_field(_name, Icons.person_outline_rounded, 'Name', type: TextInputType.name), const SizedBox(height: 10)],
                  _field(_mail, Icons.mail_outline_rounded, 'Email', type: TextInputType.emailAddress),
                  const SizedBox(height: 10),
                  _field(_pass, Icons.lock_outline_rounded, 'Password', pass: true),
                  if (!_up)
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: _forgot,
                        style: TextButton.styleFrom(foregroundColor: const Color(0xFF7D8AA8), padding: const EdgeInsets.fromLTRB(8, 10, 0, 4)),
                        child: const Text('Forgot password?', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500)),
                      ),
                    )
                  else
                    const SizedBox(height: 14),
                  if (_err != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Text(_err!, style: const TextStyle(color: Color(0xFFD93A3A), fontSize: 12.5, fontWeight: FontWeight.w500)),
                    ),
                  _mainBtn(),
                  const SizedBox(height: 18),
                  Row(children: const [
                    Expanded(child: Divider(color: _line, height: 1)),
                    Padding(padding: EdgeInsets.symmetric(horizontal: 12), child: Text('or', style: TextStyle(color: _sub, fontSize: 12.5))),
                    Expanded(child: Divider(color: _line, height: 1)),
                  ]),
                  const SizedBox(height: 18),
                  _googleBtn(),
                  const SizedBox(height: 20),
                  Center(
                    child: GestureDetector(
                      onTap: () => setState(() {
                        _up = !_up;
                        _err = null;
                      }),
                      child: Text.rich(
                        TextSpan(
                          text: _up ? 'Already have an account? ' : "Don't have an account? ",
                          style: const TextStyle(color: _sub, fontSize: 13),
                          children: [TextSpan(text: _up ? 'Sign in' : 'Sign up', style: const TextStyle(color: _ink, fontWeight: FontWeight.w700))],
                        ),
                      ),
                    ),
                  ),
                ]),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  // గుండ్రం లేకుండా — logo మాత్రమే, సీతాకోకచిలుక రెక్కలు ఆడుతూ
  Widget _logo() => SizedBox(
        width: 118,
        child: Stack(clipBehavior: Clip.none, children: [
          Image.asset('assets/splash/logo.png', width: 118, fit: BoxFit.contain),
          Positioned(
            left: 75,
            top: 0,
            width: 30,
            child: AnimatedBuilder(
              animation: _wing,
              builder: (_, child) => Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()..scale(.72 + .28 * Curves.easeInOut.transform(_wing.value), 1.0),
                child: child,
              ),
              child: Image.asset('assets/splash/butterfly.png'),
            ),
          ),
        ]),
      );

  Widget _field(TextEditingController c, IconData icon, String hint, {bool pass = false, TextInputType? type}) {
    return Container(
      height: _h,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(color: _fill, borderRadius: BorderRadius.circular(_r), border: Border.all(color: _line)),
      child: Row(children: [
        Icon(icon, size: 21, color: const Color(0xFF7D8AA8)),
        const SizedBox(width: 12),
        Expanded(
          child: TextField(
            controller: c,
            obscureText: pass && !_show,
            keyboardType: type,
            autocorrect: false,
            enableSuggestions: !pass,
            cursorColor: _ink,
            style: const TextStyle(color: _ink, fontSize: 15.5, fontWeight: FontWeight.w500),
            decoration: InputDecoration(border: InputBorder.none, isCollapsed: true, hintText: hint, hintStyle: const TextStyle(color: Color(0xFF9AA4BA), fontWeight: FontWeight.w400)),
            onSubmitted: (_) => _submit(),
          ),
        ),
        if (pass)
          GestureDetector(
            onTap: () => setState(() => _show = !_show),
            child: Icon(_show ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 21, color: const Color(0xFF7D8AA8)),
          ),
      ]),
    );
  }

  Widget _mainBtn() => GestureDetector(
        onTap: _busy ? null : _submit,
        child: Container(
          height: _h,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(_r),
            gradient: const LinearGradient(colors: [Color(0xFF3557C8), Color(0xFF233F9E)]),
            boxShadow: const [BoxShadow(color: Color(0x30233F9E), blurRadius: 14, offset: Offset(0, 6), spreadRadius: -6)],
          ),
          child: _busy && !_gBusy
              ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
              : Text(_up ? 'Create account' : 'Sign in', style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w500)),
        ),
      );

  Widget _googleBtn() => GestureDetector(
        onTap: _google,
        child: Container(
          height: _h,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(_r),
            border: Border.all(color: _line),
            boxShadow: const [BoxShadow(color: Color(0x0C14203F), blurRadius: 10, offset: Offset(0, 4), spreadRadius: -4)],
          ),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            if (_gBusy) const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Color(0xFF3557C8))) else const _GoogleG(),
            const SizedBox(width: 12),
            const Text('Google', style: TextStyle(color: _ink, fontSize: 16, fontWeight: FontWeight.w600)),
          ]),
        ),
      );
}

/// Google రంగుల "G"
class _GoogleG extends StatelessWidget {
  const _GoogleG();
  @override
  Widget build(BuildContext context) => const SizedBox(width: 22, height: 22, child: CustomPaint(painter: _GPainter()));
}

class _GPainter extends CustomPainter {
  const _GPainter();
  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width * .2;
    final r = Rect.fromLTWH(w / 2, w / 2, s.width - w, s.height - w);
    Paint p(Color c) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = w;
    const d = 3.14159265 / 180;
    canvas.drawArc(r, -40 * d, -95 * d, false, p(const Color(0xFFEA4335)));
    canvas.drawArc(r, -135 * d, -90 * d, false, p(const Color(0xFFFBBC05)));
    canvas.drawArc(r, -225 * d, -90 * d, false, p(const Color(0xFF34A853)));
    canvas.drawArc(r, -315 * d, -50 * d, false, p(const Color(0xFF4285F4)));
    canvas.drawRect(Rect.fromLTWH(s.width * .5, s.height * .5 - w / 2, s.width * .5 - w / 2 + 1, w), Paint()..color = const Color(0xFF4285F4));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

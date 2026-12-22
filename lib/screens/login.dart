import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
  String? _err;

  // తెల్లని premium theme
  static const _ink = Color(0xFF14203F);
  static const _sub = Color(0xFF6B7690);
  static const _fill = Color(0xFFF5F7FB);
  static const _line = Color(0xFFE1E6EF);
  static const _r = 16.0; // అన్ని boxes కి ఒకే curve
  static const _h = 54.0;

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
    try {
      final c = HttpClient()..connectionTimeout = const Duration(seconds: 20);
      final rq = await c.postUrl(Uri.parse('$kFilesBase/auth/${_up ? 'signup' : 'signin'}'));
      rq.headers.contentType = ContentType.json;
      rq.write(jsonEncode({'name': _name.text.trim(), 'email': email, 'password': pass}));
      final rs = await rq.close().timeout(const Duration(seconds: 30));
      final body = await rs.transform(utf8.decoder).join();
      c.close();
      if (rs.statusCode != 200) {
        setState(() => _err = body.length < 120 ? body : 'Login కాలేదు (${rs.statusCode})');
        return;
      }
      final m = jsonDecode(body) as Map;
      final sp = await SharedPreferences.getInstance();
      await sp.setString('auth_token', '${m['token']}');
      await sp.setString('auth_name', '${m['name']}');
      Store.I.phone = '${m['email']}'; // login అయిన account (email)
      Store.I.save();
      widget.onDone();
    } catch (_) {
      setState(() => _err = 'Internet చూడండి, మళ్ళీ ప్రయత్నించండి');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _google() => toast(context, 'Google login త్వరలో వస్తుంది — ఇప్పటికి Email తో చేయండి');
  void _forgot() => toast(context, 'Password మార్చడానికి admin ని సంప్రదించండి — త్వరలో email link వస్తుంది');

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(statusBarColor: Colors.transparent, statusBarIconBrightness: Brightness.dark, statusBarBrightness: Brightness.light),
      child: Scaffold(
        backgroundColor: Colors.white,
        body: Stack(children: [
          // పైన లేత రంగుల వెలుగు
          const Positioned(
            top: -120,
            left: -60,
            right: -60,
            height: 420,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(colors: [Color(0x1F7C8CFF), Color(0x0FFF8FC8), Color(0x00FFFFFF)], stops: [0, .45, 1]),
                ),
              ),
            ),
          ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(38, 16, 38, 24),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Center(child: _logo()),
                  const SizedBox(height: 26),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 260),
                    child: Column(key: ValueKey(_up), crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(_up ? 'Sign up' : 'Sign in', style: const TextStyle(color: _ink, fontSize: 25, fontWeight: FontWeight.w700, letterSpacing: -.3)),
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
                        style: TextButton.styleFrom(foregroundColor: const Color(0xFFE0663A), padding: const EdgeInsets.fromLTRB(8, 10, 0, 4)),
                        child: const Text('Forgot password?', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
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
        width: 150,
        child: Stack(clipBehavior: Clip.none, children: [
          Image.asset('assets/splash/logo.png', width: 150, fit: BoxFit.contain),
          Positioned(
            left: 95,
            top: 0,
            width: 38,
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
            gradient: const LinearGradient(colors: [Color(0xFFFFB84D), Color(0xFFFF7AB6)]),
            boxShadow: const [BoxShadow(color: Color(0x40FF7AB6), blurRadius: 22, offset: Offset(0, 10), spreadRadius: -6)],
          ),
          child: _busy
              ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
              : Text(_up ? 'Create account' : 'Sign in', style: const TextStyle(color: Color(0xFF1A1033), fontSize: 16, fontWeight: FontWeight.w700)),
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
            boxShadow: const [BoxShadow(color: Color(0x1214203F), blurRadius: 14, offset: Offset(0, 6), spreadRadius: -4)],
          ),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: const [
            _GoogleG(),
            SizedBox(width: 12),
            Text('Google', style: TextStyle(color: _ink, fontSize: 16, fontWeight: FontWeight.w600)),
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

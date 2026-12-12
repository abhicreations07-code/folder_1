import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data.dart';
import '../ui.dart';

/// Login: Mobile number → OTP (4 అంకెలు)
/// గమనిక: SMS server లేదు కాబట్టి OTP స్క్రీన్‌పై చూపిస్తుంది (demo).
class LoginPage extends StatefulWidget {
  final VoidCallback onDone;
  const LoginPage({super.key, required this.onDone});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> with SingleTickerProviderStateMixin {
  // logo మీద సీతాకోకచిలుక — మెల్లగా రెక్కలు
  late final AnimationController _wing = AnimationController(vsync: this, duration: const Duration(milliseconds: 700))..repeat(reverse: true);
  final _phone = TextEditingController();
  final _otp = TextEditingController();
  final _otpFocus = FocusNode();
  String? _code;
  String? _err;

  @override
  void dispose() {
    _wing.dispose();
    _phone.dispose();
    _otp.dispose();
    _otpFocus.dispose();
    super.dispose();
  }

  void _send() {
    final p = _phone.text.trim();
    if (!RegExp(r'^[6-9]\d{9}$').hasMatch(p)) {
      setState(() => _err = 'Enter a valid 10-digit mobile number');
      return;
    }
    setState(() {
      _err = null;
      _code = (1000 + Random().nextInt(9000)).toString();
      _otp.clear();
    });
    Future.delayed(const Duration(milliseconds: 350), () => _otpFocus.requestFocus());
  }

  void _verify() {
    if (_otp.text == _code) {
      Store.I.phone = _phone.text.trim();
      Store.I.save();
      widget.onDone();
    } else {
      setState(() => _err = 'Wrong OTP. Please try again.');
    }
  }

  // splash లాంటి తెల్లని theme రంగులు
  static const _ink = Color(0xFF14203F);
  static const _sub = Color(0xFF6B7690);
  static const _fill = Color(0xFFF6F8FC);
  static const _line = Color(0xFFDCE2EC);
  static const _blue = Color(0xFF1E3A8A);

  @override
  Widget build(BuildContext context) {
    final otpStep = _code != null;
    final top = MediaQuery.of(context).padding.top;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(statusBarColor: Colors.transparent, statusBarIconBrightness: Brightness.light, statusBarBrightness: Brightness.dark),
      child: Scaffold(
      backgroundColor: const Color(0xFFF4EEF7),
      body: Stack(children: [
        // splash లోని అదే బొమ్మ
        Positioned.fill(child: Image.asset('assets/splash/splash_bg.jpg', fit: BoxFit.cover)),
        // పైన ఆకాశం కొంచెం నీలంగా
        const Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: 380,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x8C6FAEEA), Color(0x4D8EC3F2), Color(0x00A9D2F5)],
                  stops: [0, .45, 1],
                ),
              ),
            ),
          ),
        ),
        // పైన time అక్షరాలు తెల్లగా కనిపించడానికి
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: top + 26,
          child: const IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x59203A5C), Color(0x00203A5C)])),
            ),
          ),
        ),
        SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(22, 20, 22, 24),
              child: Column(children: [
                SizedBox(
                  width: 128,
                  child: Stack(clipBehavior: Clip.none, children: [
                    Image.asset('assets/splash/logo.png', width: 128, fit: BoxFit.contain),
                    // logo లో ఉన్నట్టే — అక్షరాల పైన సీతాకోకచిలుక
                    Positioned(
                      left: 81,
                      top: 0,
                      width: 32.4,
                      child: AnimatedBuilder(
                        animation: _wing,
                        builder: (_, child) => Transform(
                          alignment: Alignment.center,
                          transform: Matrix4.identity()
                            ..scale(.72 + .28 * Curves.easeInOut.transform(_wing.value), 1.0),
                          child: child,
                        ),
                        child: Image.asset('assets/splash/butterfly.png'),
                      ),
                    ),
                  ]),
                ),
                const SizedBox(height: 6),
                const Text('CHINNARI',
                    style: TextStyle(color: Color(0xFF14203F), fontSize: 14.5, fontWeight: FontWeight.w600, letterSpacing: 4.5, height: 1.1)),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.fromLTRB(22, 26, 22, 24),
                  decoration: BoxDecoration(
                    color: const Color(0xF5FFFFFF),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: const Color(0xFFFFFFFF), width: 1.2),
                    boxShadow: const [
                      BoxShadow(color: Color(0x2914203F), blurRadius: 48, offset: Offset(0, 22), spreadRadius: -12),
                      BoxShadow(color: Color(0x0F14203F), blurRadius: 6, offset: Offset(0, 2)),
                    ],
                  ),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 320),
                    switchInCurve: Curves.easeOut,
                    child: otpStep ? _otpView() : _phoneView(),
                  ),
                ),
                const SizedBox(height: 16),
                const Text('By continuing you agree to use Chinnari safely with your child.',
                    textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF55607A), fontSize: 11.5)),
              ]),
            ),
          ),
        ),
      ]),
    ),
    );
  }

  Widget _phoneView() {
    return Column(key: const ValueKey('phone'), crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Login', style: TextStyle(color: _ink, fontSize: 25, fontWeight: FontWeight.w700, letterSpacing: -.3)),
      const SizedBox(height: 6),
      const Text('Enter your mobile number to get an OTP', style: TextStyle(color: _sub, fontSize: 13.5, height: 1.35)),
      const SizedBox(height: 20),
      Container(
        height: 56,
        decoration: BoxDecoration(color: _fill, borderRadius: BorderRadius.circular(14), border: Border.all(color: _line)),
        child: Row(children: [
          const SizedBox(width: 14),
          const Text('🇮🇳  +91', style: TextStyle(color: _ink, fontSize: 16, fontWeight: FontWeight.w600)),
          Container(width: 1, height: 26, margin: const EdgeInsets.symmetric(horizontal: 12), color: _line),
          Expanded(
            child: TextField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              maxLength: 10,
              cursorColor: _blue,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: const TextStyle(color: _ink, fontSize: 18, fontWeight: FontWeight.w600, letterSpacing: 1.5),
              decoration: const InputDecoration(
                counterText: '',
                border: InputBorder.none,
                hintText: '98765 43210',
                hintStyle: TextStyle(color: Color(0xFFB3BBCB), letterSpacing: 1.5),
              ),
              onSubmitted: (_) => _send(),
            ),
          ),
        ]),
      ),
      _errText(),
      const SizedBox(height: 18),
      _mainBtn('Get OTP', _send),
    ]);
  }

  Widget _otpView() {
    final p = _phone.text.trim();
    return Column(key: const ValueKey('otp'), crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Pressable(
          onTap: () => setState(() {
            _code = null;
            _err = null;
          }),
          child: const SizedBox(width: 36, height: 36, child: Icon(Icons.arrow_back_rounded, size: 22, color: _ink)),
        ),
        const SizedBox(width: 12),
        const Text('Verify OTP', style: TextStyle(color: _ink, fontSize: 23, fontWeight: FontWeight.w700, letterSpacing: -.3)),
      ]),
      const SizedBox(height: 8),
      Text('Sent to +91 ${p.substring(0, 5)} ${p.substring(5)}', style: const TextStyle(color: _sub, fontSize: 13.5)),
      const SizedBox(height: 20),
      // 4 బాక్సులు — ఒకే hidden TextField
      GestureDetector(
        onTap: () => _otpFocus.requestFocus(),
        child: Stack(children: [
          Opacity(
            opacity: 0,
            child: TextField(
              controller: _otp,
              focusNode: _otpFocus,
              keyboardType: TextInputType.number,
              maxLength: 4,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              onChanged: (v) {
                setState(() => _err = null);
                if (v.length == 4) _verify();
              },
            ),
          ),
          Row(children: [
            for (var i = 0; i < 4; i++) ...[
              if (i > 0) const SizedBox(width: 12),
              Expanded(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  height: 58,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: _otp.text.length == i ? Colors.white : _fill,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: _otp.text.length == i ? _blue : _line, width: _otp.text.length == i ? 1.6 : 1),
                    boxShadow: _otp.text.length == i ? const [BoxShadow(color: Color(0x221E3A8A), blurRadius: 14, offset: Offset(0, 6), spreadRadius: -4)] : null,
                  ),
                  child: Text(_otp.text.length > i ? _otp.text[i] : '', style: const TextStyle(color: _ink, fontSize: 24, fontWeight: FontWeight.w700)),
                ),
              ),
            ],
          ]),
        ]),
      ),
      _errText(),
      const SizedBox(height: 14),
      // Demo OTP
      Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(color: const Color(0xFFEEF2FB), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFDCE3F3))),
        child: Row(children: [
          const Icon(Icons.sms_rounded, size: 18, color: _blue),
          const SizedBox(width: 8),
          Expanded(child: Text('Your OTP is $_code', style: const TextStyle(color: _ink, fontSize: 13.5, fontWeight: FontWeight.w600))),
          GestureDetector(
            onTap: _send,
            child: const Text('Resend', style: TextStyle(color: _blue, fontSize: 13, fontWeight: FontWeight.w700)),
          ),
        ]),
      ),
      const SizedBox(height: 18),
      _mainBtn('Verify & Continue', _verify),
    ]);
  }

  Widget _errText() => _err == null
      ? const SizedBox(height: 0)
      : Padding(padding: const EdgeInsets.only(top: 8), child: Text(_err!, style: const TextStyle(color: Color(0xFFD93636), fontSize: 12.5)));

  Widget _mainBtn(String label, VoidCallback onTap) {
    return Pressable(
      onTap: onTap,
      child: Container(
        height: 54,
        width: double.infinity,
        alignment: Alignment.center,
        // కొంచెం ముదురు navy — premium
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF27449A), Color(0xFF14286A)]),
          border: Border.all(color: const Color(0x33FFFFFF)),
          boxShadow: const [BoxShadow(color: Color(0x5514286A), blurRadius: 22, offset: Offset(0, 10), spreadRadius: -8)],
        ),
        child: Text(label, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600, letterSpacing: .3)),
      ),
    );
  }
}

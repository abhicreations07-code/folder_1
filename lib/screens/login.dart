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

class _LoginPageState extends State<LoginPage> {
  final _phone = TextEditingController();
  final _otp = TextEditingController();
  final _otpFocus = FocusNode();
  String? _code;
  String? _err;

  @override
  void dispose() {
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

  @override
  Widget build(BuildContext context) {
    final otpStep = _code != null;
    return Scaffold(
      backgroundColor: C.bg,
      body: Stack(children: [
        // మెత్తని రంగు వెలుగు
        Positioned(
          top: -120,
          left: -80,
          right: -80,
          height: 420,
          child: const DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(colors: [Color(0x552B55C4), Color(0x1A2B55C4), Colors.transparent], stops: [0, .5, 1]),
            ),
          ),
        ),
        SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(22, 24, 22, 24),
              child: Column(children: [
                Image.asset('assets/icons/logo_full.png', height: 70, fit: BoxFit.contain),
                const SizedBox(height: 26),
                Container(
                  padding: const EdgeInsets.fromLTRB(20, 22, 20, 22),
                  decoration: BoxDecoration(
                    color: C.card,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: const Color(0x14FFFFFF)),
                    boxShadow: const [BoxShadow(color: Color(0x99000000), blurRadius: 40, offset: Offset(0, 22), spreadRadius: -18)],
                  ),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 320),
                    switchInCurve: Curves.easeOut,
                    child: otpStep ? _otpView() : _phoneView(),
                  ),
                ),
                const SizedBox(height: 18),
                const Text('By continuing you agree to use Chinnari safely with your child.',
                    textAlign: TextAlign.center, style: TextStyle(color: C.dim, fontSize: 11.5)),
              ]),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _phoneView() {
    return Column(key: const ValueKey('phone'), crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Login', style: TextStyle(color: C.text, fontSize: 24, fontWeight: FontWeight.w800)),
      const SizedBox(height: 4),
      const Text('Enter your mobile number to get an OTP', style: TextStyle(color: C.sub, fontSize: 13.5)),
      const SizedBox(height: 20),
      Container(
        height: 56,
        decoration: BoxDecoration(color: C.card2, borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0x1FFFFFFF))),
        child: Row(children: [
          const SizedBox(width: 14),
          const Text('🇮🇳  +91', style: TextStyle(color: C.text, fontSize: 16, fontWeight: FontWeight.w600)),
          Container(width: 1, height: 26, margin: const EdgeInsets.symmetric(horizontal: 12), color: const Color(0x26FFFFFF)),
          Expanded(
            child: TextField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              maxLength: 10,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: const TextStyle(color: C.text, fontSize: 18, fontWeight: FontWeight.w600, letterSpacing: 1.5),
              decoration: const InputDecoration(
                counterText: '',
                border: InputBorder.none,
                hintText: '98765 43210',
                hintStyle: TextStyle(color: Color(0x55FFFFFF), letterSpacing: 1.5),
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
          child: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(color: C.card2, borderRadius: BorderRadius.circular(10)),
            child: const Icon(Icons.arrow_back_rounded, size: 20, color: C.text),
          ),
        ),
        const SizedBox(width: 12),
        const Text('Verify OTP', style: TextStyle(color: C.text, fontSize: 22, fontWeight: FontWeight.w800)),
      ]),
      const SizedBox(height: 8),
      Text('Sent to +91 ${p.substring(0, 5)} ${p.substring(5)}', style: const TextStyle(color: C.sub, fontSize: 13.5)),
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
                    color: C.card2,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: _otp.text.length == i ? C.blue : const Color(0x1FFFFFFF),
                      width: _otp.text.length == i ? 1.6 : 1,
                    ),
                  ),
                  child: Text(_otp.text.length > i ? _otp.text[i] : '',
                      style: const TextStyle(color: C.text, fontSize: 24, fontWeight: FontWeight.w800)),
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
        decoration: BoxDecoration(color: const Color(0x1AE8A33D), borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          const Icon(Icons.sms_rounded, size: 18, color: C.gold),
          const SizedBox(width: 8),
          Expanded(child: Text('Your OTP is $_code', style: const TextStyle(color: C.gold, fontSize: 13.5, fontWeight: FontWeight.w600))),
          GestureDetector(
            onTap: _send,
            child: const Text('Resend', style: TextStyle(color: C.text, fontSize: 13, fontWeight: FontWeight.w700)),
          ),
        ]),
      ),
      const SizedBox(height: 18),
      _mainBtn('Verify & Continue', _verify),
    ]);
  }

  Widget _errText() => _err == null
      ? const SizedBox(height: 0)
      : Padding(padding: const EdgeInsets.only(top: 8), child: Text(_err!, style: const TextStyle(color: Color(0xFFFF7A7A), fontSize: 12.5)));

  Widget _mainBtn(String label, VoidCallback onTap) {
    return Pressable(
      onTap: onTap,
      child: Container(
        height: 52,
        width: double.infinity,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          gradient: const LinearGradient(colors: [Color(0xFF4C7BEA), Color(0xFF2B55C4)]),
          boxShadow: const [BoxShadow(color: Color(0x802B55C4), blurRadius: 18, offset: Offset(0, 8), spreadRadius: -8)],
        ),
        child: Text(label, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700)),
      ),
    );
  }
}

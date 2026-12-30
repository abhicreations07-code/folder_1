import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:shared_preferences/shared_preferences.dart';

import 'avatar.dart';
import 'cloud.dart';
import 'data.dart';
import 'face.dart';
import 'lock.dart';
import 'main.dart';
import 'printing.dart' show softBox;
import 'staff.dart';
import 'trip.dart';
import 'ui.dart';
import 'workers.dart';

/// Owner or staff first; then every day starts with the face. A phone that already holds the shop's bills
/// can always be opened without a login.
Widget startPage() => switch (cloud.role) {
      'staff' => const StaffHome(),
      'owner' => const Shell(),
      _ => cloud.noLogin ? const Shell() : const HelloPage(),
    };

Future<FaceShots?> scanFace(BuildContext context, {bool register = false, required String title, String name = ''}) =>
    Navigator.push<FaceShots>(
        context, MaterialPageRoute(builder: (_) => FaceScanPage(register: register, title: title, name: name)));

void goStart(BuildContext context) {
  cloud.start();
  Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => startPage()), (_) => false);
}

/// The green tick, and then the login page: the person logs in with the new face or email.
void registered(BuildContext context, String m) {
  final nav = Navigator.of(context, rootNavigator: true);
  cloud.start();
  nav.pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const HelloPage()), (_) => false);
  // over the new page, not under it
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (nav.overlay != null) donePopOn(nav.overlay!, m);
  });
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
  final bool plain; // a large scan box stands there instead of the round picture
  const _FormPage({required this.staff, required this.title, required this.children, this.plain = false});
  @override
  Widget build(BuildContext context) => BluePage(white: true, high: plain ? 92 : 156, face: plain ? null : roundFace(staff), children: [
        Panel(
          flat: true,
          pad: EdgeInsets.fromLTRB(20, plain ? 0 : 62, 20, 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(title,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w800, color: C.ink, letterSpacing: -.3)),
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

Widget _round(String label, VoidCallback? f, Widget child) => Semantics(
      button: true,
      label: 'Sign in with $label',
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 64,
          height: 64,
          decoration: const BoxDecoration(shape: BoxShape.circle, boxShadow: [
            BoxShadow(color: Color(0x260B2A6B), blurRadius: 16, offset: Offset(0, 6)),
            BoxShadow(color: Color(0x140B2A6B), blurRadius: 3, offset: Offset(0, 1)),
          ]),
          child: Material(
            color: Colors.white,
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(onTap: f, child: child),
          ),
        ),
        const SizedBox(height: 8),
        Text(label, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500, color: Color(0xFF334155))),
      ]),
    );

/// What every opening of the app begins with: a new phone chooses Owner or Staff and registers;
/// after that only the login of that person is here, with the face or the finger.
class HelloPage extends StatefulWidget {
  const HelloPage({super.key});
  @override
  State<HelloPage> createState() => _HelloPageState();
}

class _HelloPageState extends State<HelloPage> {
  bool busy = false;
  bool get noOwner => cloud.noOwner.value && cloud.role != 'staff';
  String? as; // who registers: Owner or Staff

  @override
  void initState() {
    super.initState();
    AutoLock.i.shut = true; // nothing is open yet, so there is nothing to lock
    // the owner's registration shows only while the shop has no owner, and never on a staff member's phone
    cloud.noOwner.addListener(_heard);
    if (!kIsWeb && cloud.role != 'staff') cloud.askOpen();
    if (!kIsWeb) Finger.look();
  }

  void _heard() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    cloud.noOwner.removeListener(_heard);
    AutoLock.i.shut = false;
    super.dispose();
  }

  /// Somebody registered or signed in on this phone before: the face is the way in.
  bool get _known => !noOwner && (cloud.role != null || cloud.devs.isNotEmpty); // a shop without an owner: registration first

  Future<void> _mail() => Navigator.push(context, MaterialPageRoute(builder: (_) => const LoginPage()));

  Future<void> _faceIn() async {
    if (cloud.role == null) {
      await faceAttendance(context, open: true);
      return;
    }
    if (await AutoLock.i.face() == null) return _mail(); // no face kept on this phone yet: email and password
    // signed in on this phone: the face opens it, also without internet
    final ok = mounted && await sameFace(context);
    if (!mounted) return;
    if (ok) return goStart(context);
    await _mail(); // the other way in
  }

  Future<void> _touch() async {
    await Finger.look();
    if (!mounted) return;
    if (!Finger.ready.value) return toast(context, 'First add your fingerprint in the phone settings');
    if (await Finger.ask() && mounted) goStart(context);
  }

  /// Registering: photo, face and details. A phone that somebody is signed in on would be logged out by it, so that is said first.
  Future<void> _signUp(bool owner) async {
    // the shop has its owner: on a new phone he only logs in, nobody can register in his place
    if (owner && !noOwner && !cloud.owner) {
      toast(context, 'The owner is registered already. Login with email once.');
      return _mail();
    }
    if (cloud.role != null && !(owner && cloud.owner)) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(owner ? 'Register the owner here?' : 'Register new staff here?'),
          content: Text('${cloud.owner ? ownerName() : cloud.name ?? ''} will be logged out on this phone after the registration.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Register')),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }
    // the owner is signed in here: his face first, so that nobody who only holds his phone takes the shop
    if (owner && cloud.owner && await AutoLock.i.face() != null && (!mounted || !await sameFace(context))) return;
    if (!mounted) return;
    await Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => owner ? const OwnerPage() : const CreateIdPage()));
  }

  /// One of the two square boxes that stand half on the blue.
  Widget _big(double h, String t, String sub, Widget sign, Color tint, VoidCallback f, [double tile = 88]) => Expanded(
        child: Container(
          height: h,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(28),
            boxShadow: const [
              BoxShadow(color: Color(0x290B2A6B), blurRadius: 26, offset: Offset(0, 12)),
              BoxShadow(color: Color(0x0F0B2A6B), blurRadius: 4, offset: Offset(0, 1)),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(28),
              onTap: busy ? null : f,
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Container(
                  width: tile,
                  height: tile,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: tint, borderRadius: BorderRadius.circular(26)),
                  child: sign,
                ),
                const SizedBox(height: 14),
                FittedBox(
                    child: Text(t, style: TextStyle(fontSize: tile > 88 ? 23 : 17.5, height: 1.2, fontWeight: FontWeight.w600, letterSpacing: -.3, color: C.ink))),
                const SizedBox(height: 3),
                Text(sub, style: const TextStyle(fontSize: 13, height: 1.2, color: Color(0xFF526077))),
              ]),
            ),
          ),
        ),
      );

  /// One of the small squares under the face.
  Widget _square(String t, IconData ic, Color c, VoidCallback f) => Expanded(
        child: AspectRatio(
          aspectRatio: 1,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              boxShadow: const [BoxShadow(color: Color(0x1F0B2A6B), blurRadius: 18, offset: Offset(0, 8))],
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(24),
                onTap: busy ? null : f,
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Container(
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(color: const Color(0xFFE8EEFC), borderRadius: BorderRadius.circular(18)),
                    child: Icon(ic, size: 31, color: c),
                  ),
                  const SizedBox(height: 10),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: FittedBox(
                        child: Text(t, style: const TextStyle(fontSize: 14.5, height: 1.2, fontWeight: FontWeight.w600, letterSpacing: -.2, color: C.ink))),
                  ),
                ]),
              ),
            ),
          ),
        ),
      );

  /// Registration: who it is from the list, then Register.
  Widget _panel() {
    final all = const ['Owner', 'Staff'];
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: const Color(0xFFE9EEF8), borderRadius: BorderRadius.circular(26)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(4, 0, 4, 11),
          child: Text('Registration', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: C.ink, letterSpacing: -.2)),
        ),
        Row(children: [
          Expanded(
            child: SizedBox(
              height: 54,
              // the list opens right under the box, never over it
              child: LayoutBuilder(
                builder: (_, bx) => PopupMenuButton<String>(
                  enabled: !busy,
                  tooltip: '',
                  position: PopupMenuPosition.under,
                  offset: const Offset(0, 6),
                  color: Colors.white,
                  surfaceTintColor: Colors.transparent,
                  elevation: 10,
                  shadowColor: const Color(0x550B2A6B),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  constraints: BoxConstraints(minWidth: bx.maxWidth, maxWidth: bx.maxWidth),
                  onSelected: (v) => setState(() => as = v),
                  itemBuilder: (_) => [
                    for (final t in all)
                      PopupMenuItem(
                        value: t,
                        height: 50,
                        child: Row(children: [
                          Icon(t == 'Owner' ? Icons.storefront_outlined : Icons.badge_outlined, size: 21, color: C.nv),
                          const SizedBox(width: 12),
                          Expanded(child: Text(t, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w500, color: C.ink))),
                          if (as == t) const Icon(Icons.check_rounded, size: 20, color: C.v),
                        ]),
                      ),
                  ],
                  child: Container(
                    height: 54,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                        color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFFD5DEEC), width: 1.2)),
                    child: Row(children: [
                      Expanded(
                          child: Text(as ?? 'Who are you?',
                              style: TextStyle(fontSize: as == null ? 15 : 15.5, fontWeight: as == null ? FontWeight.w400 : FontWeight.w500, color: as == null ? const Color(0xFF526077) : C.ink))),
                      const Icon(Icons.keyboard_arrow_down_rounded, color: C.nv),
                    ]),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            height: 54,
            child: FilledButton(
              style: FilledButton.styleFrom(
                  backgroundColor: C.nv,
                  padding: const EdgeInsets.symmetric(horizontal: 22),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
              onPressed: busy ? null : () => as == null ? toast(context, 'Choose owner or staff') : _signUp(as == 'Owner'),
              child: const Text('Register', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600)),
            ),
          ),
        ]),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (kIsWeb) return const LoginPage();
    final top = MediaQuery.of(context).padding.top;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        backgroundColor: const Color(0xFFF7F9FD),
        body: LayoutBuilder(
          builder: (_, box) {
            // a tall phone: the space left over is shared out between the parts
            final x = ((box.maxHeight - top - MediaQuery.of(context).padding.bottom - (_known ? 610 : 578)) / 6.5).clamp(0.0, 34.0);
            return SingleChildScrollView(
            physics: const ClampingScrollPhysics(),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight),
              child: Stack(children: [
                Positioned(left: 0, right: 0, top: 0, height: top + 318 + x * 3.3, child: const CustomPaint(painter: _HelloTop())),
                Padding(
                  padding: EdgeInsets.fromLTRB(20, top + 22 + x * .8, 20, MediaQuery.of(context).padding.bottom + 14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    const Center(
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        OwnerAvatar(size: 50),
                        SizedBox(width: 12),
                        Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('మణిరాజ్', style: TextStyle(fontFamily: 'Ramabhadra', fontSize: 29, height: 1, color: Colors.white)),
                          SizedBox(height: 4),
                          Text('FLEX & OFFSET',
                              style: TextStyle(fontSize: 9.3, height: 1.1, letterSpacing: 1.9, fontWeight: FontWeight.w600, color: Color(0xFFDCE6FF))),
                        ]),
                      ]),
                    ),
                    SizedBox(height: 26 + x),
                    Text('Welcome',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 29, height: 1.2, fontWeight: FontWeight.w700, color: Colors.white, letterSpacing: -.6)),
                    const SizedBox(height: 4),
                    Text(longDay(), textAlign: TextAlign.center, style: const TextStyle(fontSize: 14.5, color: Color(0xFFDCE6FF))),
                    SizedBox(height: 28 + x * .9),
                    if (_known) ...[
                      _FaceHero(262 + x * 1.6, busy ? null : _faceIn),
                      const SizedBox(height: 14),
                      // three squares of one size: finger, email and, apart from the login, the attendance
                      Row(children: [
                        // the finger opens only a phone where the person is signed in
                        if (cloud.role != null) ...[
                          _square('Fingerprint', Icons.fingerprint_rounded, const Color(0xFF2A5BD0), _touch),
                          const SizedBox(width: 12),
                        ],
                        _square('Email', Icons.mail_outline_rounded, const Color(0xFF2A5BD0), _mail),
                        const SizedBox(width: 12),
                        _square('Attendance', Icons.how_to_reg_outlined, const Color(0xFF2A5BD0), () => faceAttendance(context)),
                      ]),
                    ] else
                      Row(children: [
                        _big(186 + x * 1.2, 'Login', 'Email, password', const Icon(Icons.lock_person_outlined, size: 46, color: C.nv), const Color(0xFFE8EEFC), _mail),
                        const SizedBox(width: 14),
                        _big(186 + x * 1.2, 'Face Attendance', 'In and out', const ScanSign(size: 54), const Color(0xFFE8EEFC), () => faceAttendance(context)),
                      ]),
                    // nobody is registered on this phone: that comes here
                    if (!_known) ...[SizedBox(height: 24 + x * .6), _panel()],
                    SizedBox(height: 8 + x * .4),
                    ListenableBuilder(
                      listenable: Store.i,
                      builder: (_, __) => cloud.role == null && (cloud.hadApp || Store.i.bills.isNotEmpty)
                          ? _word('Open without login', () async {
                              await cloud.openPlain();
                              if (context.mounted) goStart(context);
                            })
                          : const SizedBox(),
                    ),
                  ]),
                ),
              ]),
            ),
            );
          },
        ),
      ),
    );
  }
}

/// The face login: a large box, soft rings that go out from the face, and a fine light that goes over it.
class _FaceHero extends StatefulWidget {
  final double height;
  final VoidCallback? on;
  const _FaceHero(this.height, this.on);
  @override
  State<_FaceHero> createState() => _FaceHeroState();
}

class _FaceHeroState extends State<_FaceHero> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 3200))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Container(
        height: widget.height,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(30),
          boxShadow: const [
            BoxShadow(color: Color(0x330B2A6B), blurRadius: 30, offset: Offset(0, 14)),
            BoxShadow(color: Color(0x0F0B2A6B), blurRadius: 4, offset: Offset(0, 1)),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: widget.on,
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              RepaintBoundary(
                child: SizedBox(
                  width: 176,
                  height: 176,
                  child: AnimatedBuilder(animation: _c, builder: (_, __) => CustomPaint(painter: _HeroPainter(_c.value))),
                ),
              ),
              const SizedBox(height: 6),
              const Text('Face login', style: TextStyle(fontSize: 25, height: 1.2, fontWeight: FontWeight.w700, letterSpacing: -.5, color: C.ink)),
              const SizedBox(height: 3),
              const Text('Tap and look at the camera', style: TextStyle(fontSize: 13.5, height: 1.2, color: Color(0xFF526077))),
            ]),
          ),
        ),
      );
}

class _HeroPainter extends CustomPainter {
  final double t;
  const _HeroPainter(this.t);
  @override
  void paint(Canvas c, Size z) {
    final m = z.center(Offset.zero);
    const r = 60.0;
    // two rings go out and fade
    for (final p in [t, (t + .5) % 1]) {
      c.drawCircle(m, r + 28 * p, Paint()..color = const Color(0xFF2F62E0).withAlpha((46 * (1 - p)).round()));
    }
    final round = Rect.fromCircle(center: m, radius: r);
    c.drawCircle(
        m,
        r,
        Paint()
          ..shader = const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF3E74F2), Color(0xFF163A9E), Color(0xFF0A2468)], stops: [0, .55, 1])
              .createShader(round));
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 3.4
      ..color = Colors.white;
    // the four corners
    const h = 34.0, k = 13.0, e = 9.0;
    for (final (x, y) in [(-1.0, -1.0), (1.0, -1.0), (1.0, 1.0), (-1.0, 1.0)]) {
      c.drawPath(
          Path()
            ..moveTo(m.dx + x * h, m.dy + y * (h - k))
            ..lineTo(m.dx + x * h, m.dy + y * (h - e))
            ..quadraticBezierTo(m.dx + x * h, m.dy + y * h, m.dx + x * (h - e), m.dy + y * h)
            ..lineTo(m.dx + x * (h - k), m.dy + y * h),
          line);
    }
    // the person
    c.drawCircle(m.translate(0, -8.5), 9.5, line);
    c.drawPath(
        Path()
          ..moveTo(m.dx - 18, m.dy + 21)
          ..cubicTo(m.dx - 16, m.dy + 4, m.dx + 16, m.dy + 4, m.dx + 18, m.dy + 21),
        line);
    // the light goes down and up again
    final s = t < .5 ? t * 2 : 2 - t * 2, y = m.dy - 29 + 58 * Curves.easeInOut.transform(s);
    c.drawRRect(
        RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(m.dx, y), width: 78, height: 2.4), const Radius.circular(2)),
        Paint()
          ..shader = const LinearGradient(colors: [Color(0x007FE3FF), Color(0xFF9BEBFF), Color(0x007FE3FF)]).createShader(Rect.fromCenter(center: Offset(m.dx, y), width: 78, height: 3)));
  }

  @override
  bool shouldRepaint(_HeroPainter o) => o.t != t;
}

/// The blue top of the opening page: it ends in a very light curve.
class _HelloTop extends CustomPainter {
  const _HelloTop();
  @override
  void paint(Canvas c, Size z) {
    final p = Path()
      ..lineTo(0, z.height - 26)
      ..quadraticBezierTo(z.width / 2, z.height, z.width, z.height - 26)
      ..lineTo(z.width, 0)
      ..close();
    c.save();
    c.clipPath(p);
    c.drawRect(
        Offset.zero & z,
        Paint()
          ..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1D45B8), Color(0xFF0B2A6B), Color(0xFF051238)], stops: [0, .55, 1])
              .createShader(Offset.zero & z));
    c.restore();
  }

  @override
  bool shouldRepaint(_HelloTop o) => false;
}

/// Behind the Login box: email and password, Google or the face. Who it is, owner or staff, the server knows.
class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final email = TextEditingController(), pw = TextEditingController();
  bool busy = false;
  String? err;
  bool get noOwner => cloud.noOwner.value; // a new shop without an owner; otherwise nobody can register as the owner

  @override
  void initState() {
    super.initState();
    cloud.noOwner.addListener(_heard);
    cloud.askOpen();
  }

  void _heard() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    cloud.noOwner.removeListener(_heard);
    super.dispose();
  }

  Future<void> _login() async {
    FocusScope.of(context).unfocus();
    if (email.text.trim().isEmpty || pw.text.isEmpty) return setState(() => err = 'Enter email and password');
    setState(() {
      busy = true;
      err = null;
    });
    try {
      await cloud.signIn(email.text.trim(), pw.text);
      if (mounted) goStart(context);
    } on CloudErr catch (e) {
      if (mounted) setState(() => err = e.msg);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  /// The owner's password comes back with his face on a phone he used before, the one of a staff member with the face.
  void _forgot() => showModalBottomSheet<void>(
        context: context,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
        builder: (c) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 20, 12, 12),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(12, 0, 12, 6),
                child: Text('Forgot password?', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: C.ink, letterSpacing: -.3)),
              ),
              for (final (t, ic, p) in [
                ('Staff: with my face', Icons.face_outlined, ForgotPage(email: email.text.trim()) as Widget),
                if (cloud.role != 'staff') ('Owner: with my face', Icons.workspace_premium_outlined, const OwnerPage(forgot: true)),
              ])
                ListTile(
                  leading: Icon(ic, color: C.nv),
                  title: Text(t, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w500, color: C.ink)),
                  onTap: () {
                    Navigator.pop(c);
                    Navigator.push(context, MaterialPageRoute(builder: (_) => p));
                  },
                ),
            ]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    void open(Widget p) => Navigator.push(context, MaterialPageRoute(builder: (_) => p));
    final back = Navigator.canPop(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: darkIcons,
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: LayoutBuilder(
            builder: (_, box) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: box.maxHeight),
                child: IntrinsicHeight(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: box.maxWidth > 600 ? (box.maxWidth - 420) / 2 : 26),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      SizedBox(
                          height: 48,
                          child: back
                              ? Align(
                                  alignment: Alignment.centerLeft,
                                  child: IconButton(
                                      onPressed: () => Navigator.maybePop(context),
                                      icon: const Icon(Icons.arrow_back_rounded, color: C.nv)))
                              : null),
                      const Spacer(flex: 4),
                      Text(longDay(),
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w500, color: Color(0xFF475569))),
                      const SizedBox(height: 3),
                      Text('Welcome',
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 31, height: 1.2, fontWeight: FontWeight.w800, color: C.ink, letterSpacing: -.8)),
                      const SizedBox(height: 14),
                      LoginField(email, 'Email', Icons.mail_outline_rounded, kb: TextInputType.emailAddress),
                      LoginField(pw, 'Password', Icons.lock_outline_rounded, secret: true, onDone: _login),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: _forgot,
                          child: const Text('Forgot password?', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: C.v)),
                        ),
                      ),
                      if (err != null) Padding(padding: const EdgeInsets.only(bottom: 12), child: ErrLine(err!)),
                      BigBtn('Sign in', busy: busy, onTap: _login),
                      if (!kIsWeb) ...[
                      const OrLine(),
                      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        _round('Face', busy ? null : () => faceAttendance(context, open: true), const Center(child: ScanSign(size: 34))),
                      ]),
                      ],
                      const SizedBox(height: 18),
                      if (!kIsWeb) _link('New here? ', 'Sign up', () => open(const CreateIdPage())),
                      if (noOwner) _link('New shop? ', 'Register the owner', () => open(const OwnerPage())),
                      const Spacer(flex: 5),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Widget _word(String t, VoidCallback f) => TextButton(
      onPressed: f,
      style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 15), minimumSize: const Size(48, 48)),
      child: Text(t, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500, color: C.v)),
    );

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
        inputFormatters: widget.cap == TextCapitalization.words ? [NameFmt()] : null,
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
          color: color ?? const Color(0xFF163A9E), // one plain blue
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

/* ---------------- OWNER: SIGN UP, NEW PASSWORD ---------------- */

/// The face, email and password together, like the staff. Nobody else becomes the owner: the server checks it.
class OwnerPage extends StatefulWidget {
  final bool forgot; // the same page for a forgotten password
  const OwnerPage({super.key, this.forgot = false});
  @override
  State<OwnerPage> createState() => _OwnerPageState();
}

class _OwnerPageState extends State<OwnerPage> {
  final email = TextEditingController(), pw = TextEditingController(), pw2 = TextEditingController();
  bool busy = false;
  String? err;
  FaceShots? shots;

  bool second = false, made = false; // [second]: the face page; [made]: the account is there, only the face is left

  /// First the email and password. In a shop without an owner the account is made at once.
  Future<void> _mail() async {
    FocusScope.of(context).unfocus();
    final e = !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email.text.trim())
        ? 'Email is not correct.'
        : pw.text.length < 6
            ? 'Password must have 6 letters or more.'
            : pw.text != pw2.text
                ? 'The two passwords are not the same.'
                : null;
    setState(() => err = e);
    if (e != null) return;
    setState(() => busy = true);
    try {
      if (!widget.forgot) {
        await cloud.ownerSetup(email.text.trim(), pw.text);
        made = true;
      }
      if (mounted) setState(() => second = true);
    } on CloudErr catch (e) {
      // the shop has an owner: his face on this phone decides, with the next page
      if (mounted) setState(() => e.status == 409 && cloud.devs.isNotEmpty ? second = true : err = e.msg);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  /// Then the face, and it is done.
  Future<void> _face() async {
    final s = await Navigator.push<FaceShots>(context,
        MaterialPageRoute(builder: (_) => FaceScanPage(register: true, title: 'Face registration', name: ownerName())));
    if (s == null || !mounted) return;
    setState(() {
      shots = s;
      busy = true;
      err = null;
    });
    try {
      if (!made) await cloud.ownerSetup(email.text.trim(), pw.text, s.emb.first);
      made = true;
      await cloud.api('POST', '/owner/face', {'emb': s.emb});
      await AutoLock.i.keep(s.emb.first);
      if (!mounted) return;
      registered(context, widget.forgot ? 'New password saved' : 'Registration successful');
    } on CloudErr catch (e) {
      if (mounted) setState(() => err = e.msg);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.forgot ? 'New password' : 'Owner sign up';
    if (second) {
      return _FormPage(staff: false, plain: true, title: title, children: [
        SquareScan(shots, busy ? null : _face, title: widget.forgot ? 'Owner face' : 'Face registration'),
        if (busy) const Padding(padding: EdgeInsets.all(18), child: Center(child: CircularProgressIndicator(color: C.nv))),
        if (err != null) ErrLine(err!),
        const HowTo(faceSteps),
        const SizedBox(height: 4),
        if (made)
          _word('Later', () => registered(context, 'Registration successful'))
        else
          _word('Back to email', () => setState(() {
                second = false;
                err = null;
              })),
      ]);
    }
    return _FormPage(staff: false, plain: true, title: title, children: [
      const SizedBox(height: 2),
      LoginField(email, 'Email', Icons.mail_outline_rounded, kb: TextInputType.emailAddress),
      LoginField(pw, 'Password', Icons.lock_outline_rounded, secret: true),
      LoginField(pw2, 'Password again', Icons.lock_outline_rounded, secret: true, onDone: _mail),
      if (err != null) ErrLine(err!),
      const SizedBox(height: 8),
      BigBtn('Next: face', busy: busy, onTap: _mail),
      _link('Already signed up? ', 'Sign in', () => Navigator.pop(context)),
      const HowTo(['మీ ఈమెయిల్ టైప్ చేయండి', 'పాస్‌వర్డ్ పెట్టండి, కనీసం 6 అక్షరాలు', 'అదే పాస్‌వర్డ్ మళ్లీ టైప్ చేయండి', 'Next: face నొక్కండి']),
    ]);
  }
}

const faceSteps = ['మంచి వెలుతురులో నిలబడండి', 'టోపీ, కళ్లద్దాలు తీసేయండి', 'కెమెరా వైపు నేరుగా చూడండి', 'కళ్లు ఆర్పి, 6 సెకన్లు కదలకుండా ఉండండి'];

/// What to do on this page, step by step.
class HowTo extends StatelessWidget {
  final List<String> steps;
  const HowTo(this.steps, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
        // plain words on the page, without a box
        padding: const EdgeInsets.fromLTRB(10, 26, 10, 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('ఎలా చేయాలి', style: TextStyle(fontSize: 16.5, height: 1.3, fontWeight: FontWeight.w500, color: C.ink)),
          const SizedBox(height: 6),
          for (var i = 0; i < steps.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(width: 24, child: Text('${i + 1}.', style: const TextStyle(fontSize: 14.5, height: 1.4, fontWeight: FontWeight.w500, color: C.ink))),
                Expanded(child: Text(steps[i], style: const TextStyle(fontSize: 14.5, height: 1.4, color: C.ink))),
              ]),
            ),
        ]),
      );
}

/// Face registration: a large square, like the one of the attendance.
class SquareScan extends StatelessWidget {
  final FaceShots? shots;
  final VoidCallback? onTap;
  final String title;
  const SquareScan(this.shots, this.onTap, {super.key, this.title = 'Face registration'});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 6),
        child: AspectRatio(
          aspectRatio: 1,
          child: Container(
            decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: shots == null ? const Color(0xFFE3E9F4) : const Color(0xFFBFE0CB), width: 1.3),
                boxShadow: const [
                  BoxShadow(color: Color(0x1F0B2A6B), blurRadius: 24, offset: Offset(0, 10)),
                  BoxShadow(color: Color(0x0F0B2A6B), blurRadius: 4, offset: Offset(0, 1)),
                ]),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(28),
                onTap: onTap,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
                  child: Column(children: [
                    Expanded(
                        child: Center(
                            child: FittedBox(child: shots?.pic != null ? TickPhoto(shots!.pic!, size: 150) : const ScanSign(size: 122)))),
                    const SizedBox(height: 12),
                    Text(shots == null ? title : 'Face taken',
                        style: const TextStyle(fontSize: 21, height: 1.2, fontWeight: FontWeight.w600, color: C.ink, letterSpacing: -.3)),
                    const SizedBox(height: 16),
                    // one plain blue, no shading, white letters
                    BigBtn(shots == null ? 'Scan face' : 'Scan again', onTap: onTap),
                  ]),
                ),
              ),
            ),
          ),
        ),
      );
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
    if (shots == null) return setState(() => second = true);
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
      await AutoLock.i.keep(shots!.emb.first);
      if (mounted) registered(context, 'Registration successful');
    } on CloudErr catch (e) {
      if (mounted) setState(() => err = e.msg);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  bool second = false;

  Future<void> _face() async {
    if (await _last() != true || !mounted) return;
    final s = await Navigator.push<FaceShots>(
        context, MaterialPageRoute(builder: (_) => FaceScanPage(register: true, title: 'Face registration', name: name.text.trim())));
    if (s == null || !mounted) return;
    setState(() => shots = s);
    await _go();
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
              const Text('Your work', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: C.ink)),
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
  Widget build(BuildContext context) => second
      ? _FormPage(staff: true, plain: true, title: 'Staff sign up', children: [
          SquareScan(shots, busy ? null : _face),
          if (err != null) ErrLine(err!),
          const HowTo(faceSteps),
          const SizedBox(height: 8),
          if (shots != null) BigBtn('Send to owner', busy: busy, onTap: _go),
          _word('Back to details', () => setState(() {
                second = false;
                err = null;
              })),
        ])
      : _FormPage(staff: true, plain: true, title: 'Staff sign up', children: [
        LoginField(name, 'Name', Icons.person_outline_rounded, cap: TextCapitalization.words),
        LoginField(phone, 'Mobile number', Icons.smartphone_rounded, kb: TextInputType.phone),
        LoginField(email, 'Email', Icons.mail_outline_rounded, kb: TextInputType.emailAddress),
        LoginField(pw, 'Password', Icons.lock_outline_rounded, secret: true),
        LoginField(pw2, 'Password again', Icons.lock_outline_rounded, secret: true, onDone: _go),
        if (err != null) ErrLine(err!),
        const SizedBox(height: 8),
        BigBtn('Next: face', busy: busy, onTap: _go),
        _link('Already signed up? ', 'Sign in', () => Navigator.pop(context)),
        const HowTo(['మీ పేరు, మొబైల్, ఈమెయిల్ నింపండి', 'పాస్‌వర్డ్ పెట్టండి, కనీసం 6 అక్షరాలు', 'Next: face నొక్కి ముఖం స్కాన్ చేయండి', 'ఓనర్ ఒప్పుకున్నాక లాగిన్ అవ్వండి']),
      ]);
}

/* ---------------- FACE ATTENDANCE ---------------- */

/// Nothing to type: the face says who it is, and the login or logout is saved. The phone does not stay signed in.
/// [open]: the face opens the own page (on a phone that knows the person). Otherwise it only writes the attendance.
Future<bool> faceAttendance(BuildContext context, {bool open = false}) async {
  final nav = Navigator.of(context);
  final s = await nav.push<FaceShots>(MaterialPageRoute(
      builder: (_) => FaceScanPage(
          register: false, title: open ? 'Face login' : 'Face Attendance', find: (e) async {
            final r = await cloud.api('POST', '/face', {'emb': e, 'devs': cloud.devs});
            return (r['open'] as Map?)?['role'] == 'owner' ? {...r, 'name': ownerName()} : r;
          })));
  if (s == null || !context.mounted) return false;
  var wait = false;
  void close() {
    if (wait) nav.pop();
    wait = false;
  }

  try {
    if (s.found == null) throw s.err is CloudErr ? s.err as CloudErr : CloudErr(0, 'No internet');
    final r = s.found!, rec = r['rec'] as Map, name = '${r['name']}', mine = r['open'] as Map?, pass = '${mine?['token'] ?? r['token']}';
    final own = mine?['role'] == 'owner';
    var kind = 'in';
    if (open && mine != null) {
      // this phone knows the person: the own page opens. Attendance is given there.
      await cloud.openAs(mine);
      await AutoLock.i.keep(s.emb.first);
      if (nav.context.mounted) goStart(nav.context);
      return true;
    }
    if (rec['out'] != null) {
      close();
      throw CloudErr(409, '$name, both attendances are already done today.');
    }
    if (rec['in'] != null) {
      close();
      if (!context.mounted) return false;
      final out = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          backgroundColor: Colors.white,
          title: Row(children: [
            if (s.pic != null) ...[TickPhoto(s.pic!, size: 58), const SizedBox(width: 13)],
            Expanded(child: Text(name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600))),
          ]),
          content: Text('Morning attendance ${clock((rec['in'] as num).toInt())}. Give evening attendance now?', style: const TextStyle(fontSize: 15)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Later')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Yes')),
          ],
        ),
      );
      if (out != true) return true;
      kind = 'out';
    }
    if (!context.mounted) return true;
    wait = true;
    showDialog<void>(
        context: context, barrierDismissible: false, builder: (_) => const Center(child: CircularProgressIndicator(color: Colors.white)));
    final a = await cloud.api('POST', own ? '/owner/att' : '/att', {'kind': kind, 'emb': s.emb.first}, pass);
    close();
    if (own && cloud.owner) cloud.ownerDone(a['rec'] as Map);
    if (cloud.owner) cloud.sync();
    await nav.push(MaterialPageRoute(
        builder: (_) => DonePage(kind: kind, name: name, staff: !own, rec: a['rec'] as Map, pic: s.pic)));
    if (open && nav.context.mounted) toast(nav.context, 'To open your page here, login with email once');
    return true;
  } on CloudErr catch (e) {
    close();
    HapticFeedback.heavyImpact();
    if (context.mounted && await failSheet(context, e, cloud.role == null) && context.mounted) return faceAttendance(context, open: open);
    return e.status == 409;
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

/// Everything that waits for the owner, on one page right after the login. It closes itself when all is done.
class TodayPage extends StatelessWidget {
  const TodayPage({super.key});
  static bool get any => cloud.owner && (AttendanceCard.open || cloud.waiting.isNotEmpty);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: cloud,
        builder: (context, __) {
          if (!any) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (context.mounted && ModalRoute.of(context)?.isCurrent == true && Navigator.canPop(context)) Navigator.pop(context);
            });
          }
          return AnnotatedRegion<SystemUiOverlayStyle>(
            value: darkIcons,
            child: Scaffold(
              backgroundColor: const Color(0xFFF6F8FC),
              body: SafeArea(
                child: Column(children: [
                  Expanded(
                    child: ListView(padding: const EdgeInsets.fromLTRB(16, 26, 16, 16), children: [
                      Text(longDay(), style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500, color: Color(0xFF475569))),
                      const SizedBox(height: 2),
                      Text('Welcome', style: const TextStyle(fontSize: 27, fontWeight: FontWeight.w800, color: C.ink, letterSpacing: -.6)),
                      const SizedBox(height: 18),
                      const AttendanceCard(big: true),
                      if (cloud.waiting.isNotEmpty) ...[
                        Padding(
                          padding: const EdgeInsets.fromLTRB(2, 10, 2, 12),
                          child: Text('Approvals (${cloud.waiting.length})',
                              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: C.ink)),
                        ),
                        for (final m in cloud.waiting) _Ask(m, key: ValueKey('${m.id}${m.again}')),
                      ],
                    ]),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 14),
                    child: BigBtn('Go to Home', onTap: () => Navigator.maybePop(context)),
                  ),
                ]),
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
  final bool full; // everything about one person; otherwise one line in the list
  const _Ask(this.m, {super.key, this.full = false});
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
      if (mounted && widget.full) Navigator.pop(context);
    } on CloudErr catch (e) {
      if (mounted) toast(context, e.msg);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void _open() => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: const Color(0xFFF6F8FC),
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
        builder: (c) => SafeArea(
            child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(16, 20, 16, 4), child: _Ask(widget.m, full: true))),
      );

  /// One line for one person, so that all who wait are seen together. A tap shows the photos and the rest.
  Widget _line() {
    final m = widget.m;
    // is it somebody of My Staff whose number does not say so? Then that is asked first.
    final ask = !m.again && link == null && _free.isNotEmpty;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: cardDeco(20),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: _open,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 11, 10, 11),
            child: Row(children: [
              ClipOval(child: _face(m.again ? 'new' : 'now', 0, 54)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(m.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: C.ink, letterSpacing: -.2)),
                  const SizedBox(height: 1),
                  Text(m.again ? 'New face photos' : m.role, style: const TextStyle(fontSize: 13, color: Color(0xFF475569))),
                  Text(m.phone, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: C.ink)),
                ]),
              ),
              IconButton(
                tooltip: 'Reject',
                onPressed: busy ? null : _open,
                icon: const Icon(Icons.close_rounded, size: 22, color: Color(0xFFDC2626)),
              ),
              TextButton(
                style: TextButton.styleFrom(
                    foregroundColor: Colors.white,
                    backgroundColor: kGreen,
                    minimumSize: const Size(0, 42),
                    padding: const EdgeInsets.symmetric(horizontal: 15),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13))),
                onPressed: busy ? null : ask ? _open : () => _do(true),
                child: Text(busy ? '...' : 'Approve', style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600)),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _face(String set, int n, double size) => Image.network('$kCloud/owner/photo?id=${widget.m.id}&set=$set&n=$n',
      headers: cloud.authHeader,
      width: size,
      height: size,
      fit: BoxFit.cover,
      alignment: const Alignment(0, -.4),
      gaplessPlayback: true,
      errorBuilder: (_, __, ___) => Container(
          width: size,
          height: size,
          color: const Color(0xFFE8EFFC),
          child: Icon(Icons.person_rounded, size: size * .47, color: const Color(0xFF8FA9DB))));

  Widget _pic(String set, int n, [String? l]) => Column(children: [
        ClipOval(child: _face(set, n, 86)),
        if (l != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(l, style: const TextStyle(fontSize: 13, color: C.ink))),
      ]);

  @override
  Widget build(BuildContext context) {
    if (!widget.full) return _line();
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

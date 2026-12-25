import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';
import 'cloud.dart';
import 'data.dart';
import 'login.dart';
import 'ui.dart';

/* ---------------- DATA ---------------- */

/// kind: adv = advance (cut from this month's salary), sal = salary paid,
/// loan = loan given by owner, rep = loan repaid (monthly cut)
class WTx {
  String date, kind, note;
  double amt;
  WTx(this.date, this.kind, this.amt, [this.note = '']);
  Map<String, dynamic> toJson() => {'d': date, 'k': kind, 'a': amt, 'n': note};
  factory WTx.fromJson(Map m) =>
      WTx('${m['d']}', '${m['k']}', (m['a'] as num?)?.toDouble() ?? 0, '${m['n'] ?? ''}');
}

class Worker {
  String id, name, phone, upi, role;
  double salary, emi;
  Uint8List? photo;
  Map<String, String> att; // ymd -> P / A / H
  String code; // staff ID of the login; empty when this person has none
  Map<String, String> times; // ymd -> login|logout, in milliseconds
  List<WTx> tx;
  Worker({
    required this.id,
    this.name = '',
    this.phone = '',
    this.upi = '',
    this.role = '',
    this.salary = 0,
    this.emi = 0,
    this.photo,
    this.code = '',
    Map<String, String>? att,
    Map<String, String>? times,
    List<WTx>? tx,
  })  : att = att ?? {},
        times = times ?? {},
        tx = tx ?? [];

  Map<String, dynamic> toJson() => {
        'id': id, 'name': name, 'phone': phone, 'upi': upi, 'role': role, 'salary': salary, 'emi': emi,
        'photo': photo == null ? null : base64Encode(photo!), 'att': att, 'code': code, 'times': times,
        'tx': tx.map((e) => e.toJson()).toList(),
      };

  factory Worker.fromJson(Map m) => Worker(
        id: '${m['id']}',
        name: '${m['name'] ?? ''}',
        phone: '${m['phone'] ?? ''}',
        upi: '${m['upi'] ?? ''}',
        role: '${m['role'] ?? ''}',
        salary: (m['salary'] as num?)?.toDouble() ?? 0,
        emi: (m['emi'] as num?)?.toDouble() ?? 0,
        photo: m['photo'] == null ? null : base64Decode('${m['photo']}'),
        att: (m['att'] as Map?)?.map((k, v) => MapEntry('$k', '$v')) ?? {},
        code: '${m['code'] ?? ''}',
        times: (m['times'] as Map?)?.map((k, v) => MapEntry('$k', '$v')) ?? {},
        tx: ((m['tx'] as List?) ?? []).map((e) => WTx.fromJson(e as Map)).toList(),
      );

  double sum(String kind, [String? month]) =>
      tx.where((t) => t.kind == kind && (month == null || t.date.startsWith(month))).fold(0.0, (s, t) => s + t.amt);

  /// Login or logout time of a day, or null.
  int? came(String d) => int.tryParse((times[d] ?? '|').split('|').first);
  int? went(String d) => int.tryParse((times[d] ?? '|').split('|').last);

  /// What to show today: with a login of their own, nobody by noon means absent so far.
  String? mark(String d) => att[d] ?? (code.isNotEmpty && d == todayStr() && DateTime.now().hour >= 12 ? 'A' : null);

  double get loanLeft => max(0, sum('loan') - sum('rep'));

  WMonth month(String m) {
    final y = int.parse(m.substring(0, 4)), mo = int.parse(m.substring(5, 7));
    final days = DateTime(y, mo + 1, 0).day;
    var p = 0, a = 0, h = 0;
    att.forEach((d, v) {
      if (!d.startsWith(m)) return;
      if (v == 'P') p++;
      if (v == 'A') a++;
      if (v == 'H') h++;
    });
    final perDay = salary / days;
    final earned = (p + h * .5) * perDay;
    final adv = sum('adv', m), paid = sum('sal', m), cut = sum('rep', m);
    final left = earned - adv - paid - cut;
    return WMonth(days, p, a, h, perDay, earned, adv, paid, cut, left);
  }
}

class WMonth {
  final int days, p, a, h;
  final double perDay, earned, adv, paid, cut, left;
  WMonth(this.days, this.p, this.a, this.h, this.perDay, this.earned, this.adv, this.paid, this.cut, this.left);
}

class WStore extends ChangeNotifier {
  static final WStore i = WStore._();
  WStore._();
  List<Worker> list = [];
  bool loaded = false;
  Worker? byCode(String c) => list.where((w) => w.code == c).firstOrNull;

  Future<void> load() async {
    if (loaded) return;
    final sp = await SharedPreferences.getInstance();
    final s = sp.getString('workers');
    if (s != null) {
      try {
        list = (jsonDecode(s) as List).map((e) => Worker.fromJson(e as Map)).toList();
      } catch (_) {}
    }
    if (list.isEmpty && sp.getBool('workers_demo') != true) {
      final t = DateTime.now();
      Map<String, String> att(int miss) => {
            for (var d = 1; d <= t.day; d++)
              ymd(DateTime(t.year, t.month, d)): d % miss == 0 ? 'A' : (d % (miss + 3) == 0 ? 'H' : 'P'),
          };
      list = [
        Worker(id: 'demo1', name: 'Mangala Ajay Kumar', role: 'Operator', phone: '9000000001', salary: 15000, att: att(9)),
        Worker(id: 'demo2', name: 'Suresh', role: 'Designer', phone: '9000000002', salary: 13000, att: att(11),
            tx: [WTx(todayStr(), 'adv', 1000, 'Advance')]),
        Worker(id: 'demo3', name: 'Ramesh', role: 'Helper', phone: '9000000003', salary: 9000, emi: 1000, att: att(7),
            tx: [WTx(todayStr(), 'loan', 5000, 'Borrow taken earlier')]),
      ];
      await sp.setBool('workers_demo', true);
      await sp.setString('workers', jsonEncode(list.map((e) => e.toJson()).toList()));
    }
    loaded = true;
    notifyListeners();
  }

  Future<void> save() async {
    final sp = await SharedPreferences.getInstance();
    await sp.setString('workers', jsonEncode(list.map((e) => e.toJson()).toList()));
    notifyListeners();
  }

  Future<void> put(Worker w) async {
    final i = list.indexWhere((x) => x.id == w.id);
    if (i >= 0) {
      list[i] = w;
    } else {
      list.add(w);
    }
    await save();
  }

  Future<void> remove(Worker w) async {
    list.removeWhere((x) => x.id == w.id);
    await save();
  }
}

WStore get ws => WStore.i;

/* ---------------- HELPERS ---------------- */

const workerRoles = ['Operator', 'Designer', 'Helper'];

const _green = Color(0xFF16A34A), _amber = Color(0xFFD97706), _red = Color(0xFFDC2626);

Color attColor(String? v) => v == 'P' ? _green : v == 'A' ? _red : v == 'H' ? _amber : const Color(0xFFCBD5E1);
String attLabel(String? v) => v == 'P' ? 'Present' : v == 'A' ? 'Absent' : v == 'H' ? 'Half day' : 'Not marked';

class WAvatar extends StatelessWidget {
  final Worker w;
  final double size;
  const WAvatar(this.w, {super.key, this.size = 48});
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0xFFD5DCE6))),
        child: ClipOval(
          child: w.photo != null
              ? Image.memory(w.photo!, fit: BoxFit.cover, width: size, height: size)
              : Container(
                  color: const Color(0xFFE8EFFF),
                  alignment: Alignment.center,
                  child: Text(w.name.trim().isEmpty ? '?' : w.name.trim()[0].toUpperCase(),
                      style: TextStyle(fontSize: size * .4, fontWeight: FontWeight.w700, color: C.nv)),
                ),
        ),
      );
}

/// Rectangular staff photo (2 : 2.5)
class WPhoto extends StatelessWidget {
  final Worker w;
  final double width;
  const WPhoto(this.w, {super.key, this.width = 72});
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          width: width,
          height: width * 1.25,
          child: w.photo != null
              ? Image.memory(w.photo!, fit: BoxFit.cover)
              : Container(
                  color: const Color(0xFFE8EFFF),
                  alignment: Alignment.center,
                  child: Text(w.name.trim().isEmpty ? '?' : w.name.trim()[0].toUpperCase(),
                      style: TextStyle(fontSize: width * .42, fontWeight: FontWeight.w700, color: C.nv)),
                ),
        ),
      );
}

Widget phoneLine(String phone, {double size = 14}) =>
    Text(phone, style: TextStyle(fontSize: size, fontWeight: FontWeight.w700, color: C.ink, letterSpacing: .3));

Widget phoneRow(String phone) => Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      decoration: BoxDecoration(color: const Color(0xFFF4F7FC), borderRadius: BorderRadius.circular(12)),
      child: Row(children: [
        const Icon(Icons.smartphone_rounded, color: C.nv, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Mobile', style: TextStyle(fontSize: 11.5, color: C.mute)),
            Text(phone,
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: C.ink, letterSpacing: .5)),
          ]),
        ),
        callBtn(phone, size: 42),
      ]),
    );

Widget callBtn(String phone, {double size = 40}) => InkWell(
      customBorder: const CircleBorder(),
      onTap: () => openUrl('tel:$phone'),
      child: Container(
        width: size,
        height: size,
        decoration: const BoxDecoration(color: Color(0xFF16A34A), shape: BoxShape.circle),
        child: Icon(Icons.call_rounded, color: Colors.white, size: size * .5),
      ),
    );

Future<Uint8List?> pickWorkerPhoto(BuildContext context) async {
  final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1600);
  if (x == null) return null;
  final bytes = await x.readAsBytes();
  final src = img.decodeImage(bytes);
  if (src == null || !context.mounted) return null;
  final r = await Navigator.of(context).push<Rect>(MaterialPageRoute(
    fullscreenDialog: true,
    builder: (_) => PhotoAdjustPage(bytes: bytes, iw: src.width, ih: src.height),
  ));
  if (r == null) return null;
  final cx = r.left.round().clamp(0, src.width - 1);
  final cy = r.top.round().clamp(0, src.height - 1);
  final cw = r.width.round().clamp(1, src.width - cx);
  final ch = r.height.round().clamp(1, src.height - cy);
  final cut = img.copyCrop(src, x: cx, y: cy, width: cw, height: ch);
  return Uint8List.fromList(img.encodeJpg(img.copyResize(cut, width: 400, height: 500), quality: 88));
}

class _GridPainter extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()
      ..color = Colors.white.withValues(alpha: .55)
      ..strokeWidth = 1;
    for (var i = 1; i < 3; i++) {
      c.drawLine(Offset(s.width * i / 3, 0), Offset(s.width * i / 3, s.height), p);
      c.drawLine(Offset(0, s.height * i / 3), Offset(s.width, s.height * i / 3), p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

/// Move + pinch-zoom the photo inside a 2 : 2.5 frame and choose how much shows.
class PhotoAdjustPage extends StatefulWidget {
  final Uint8List bytes;
  final int iw, ih;
  const PhotoAdjustPage({super.key, required this.bytes, required this.iw, required this.ih});
  @override
  State<PhotoAdjustPage> createState() => _PhotoAdjustPageState();
}

class _PhotoAdjustPageState extends State<PhotoAdjustPage> {
  final tc = TransformationController();
  double fw = 0, fh = 0, s0 = 1;
  bool ready = false;

  void _setup(double w, double h) {
    if (ready) return;
    fw = w;
    fh = h;
    s0 = max(fw / widget.iw, fh / widget.ih);
    final cw = widget.iw * s0, ch = widget.ih * s0;
    tc.value = Matrix4.identity()..translate(-(cw - fw) / 2, -(ch - fh) / 2);
    ready = true;
  }

  void _zoom(double f) {
    final k = tc.value.getMaxScaleOnAxis();
    final nk = (k * f).clamp(1.0, 6.0);
    final t = tc.value.getTranslation();
    // keep frame centre fixed
    final px = (fw / 2 - t.x) / k, py = (fh / 2 - t.y) / k;
    var nx = fw / 2 - px * nk, ny = fh / 2 - py * nk;
    nx = nx.clamp(fw - widget.iw * s0 * nk, 0.0);
    ny = ny.clamp(fh - widget.ih * s0 * nk, 0.0);
    setState(() => tc.value = Matrix4.identity()
      ..translate(nx, ny)
      ..scale(nk));
  }

  void _done() {
    final k = tc.value.getMaxScaleOnAxis();
    final t = tc.value.getTranslation();
    final sc = k * s0;
    Navigator.pop(context, Rect.fromLTWH(-t.x / sc, -t.y / sc, fw / sc, fh / sc));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B1220),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F2A78),
        foregroundColor: Colors.white,
        title: const Text('Adjust photo', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
        actions: [
          TextButton(
              onPressed: _done,
              child: const Text('Done', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700))),
        ],
      ),
      body: SafeArea(
        child: Column(children: [
          const SizedBox(height: 18),
          const Text('Drag to move  •  Pinch to zoom',
              style: TextStyle(color: Color(0xFFCBD5E1), fontSize: 13.5)),
          const SizedBox(height: 16),
          Expanded(
            child: LayoutBuilder(builder: (c, bc) {
              var w = bc.maxWidth - 64;
              var h = w * 1.25;
              if (h > bc.maxHeight - 10) {
                h = bc.maxHeight - 10;
                w = h / 1.25;
              }
              _setup(w, h);
              return Center(
                child: Container(
                  width: w + 4,
                  height: h + 4,
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.white, width: 2),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Stack(children: [
                      InteractiveViewer(
                        transformationController: tc,
                        constrained: false,
                        minScale: 1,
                        maxScale: 6,
                        boundaryMargin: EdgeInsets.zero,
                        child: Image.memory(widget.bytes,
                            width: widget.iw * s0, height: widget.ih * s0, fit: BoxFit.fill, gaplessPlayback: true),
                      ),
                      Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _GridPainter()))),
                    ]),
                  ),
                ),
              );
            }),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 14, 24, 18),
            child: Row(children: [
              _zb(Icons.zoom_out_rounded, 'Smaller', () => _zoom(1 / 1.15)),
              const SizedBox(width: 12),
              _zb(Icons.zoom_in_rounded, 'Bigger', () => _zoom(1.15)),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF16A34A),
                      minimumSize: const Size(0, 50),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                  onPressed: _done,
                  child: const Text('Use photo', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600)),
                ),
              ),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _zb(IconData ic, String t, VoidCallback f) => OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
            foregroundColor: Colors.white,
            side: const BorderSide(color: Color(0xFF475569)),
            minimumSize: const Size(0, 50),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
        onPressed: f,
        icon: Icon(ic, size: 20),
        label: Text(t),
      );
}

Future<bool> removeWorkerAsk(BuildContext context, Worker w) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text('Delete ${w.name.isEmpty ? 'this worker' : w.name}?'),
      content: const Text('All attendance and payment records of this worker will be deleted. This cannot be undone.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
        FilledButton(
            style: FilledButton.styleFrom(backgroundColor: C.red),
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Delete')),
      ],
    ),
  );
  if (ok != true) return false;
  if (w.code.isNotEmpty) {
    // the login and the face photos go too
    try {
      await cloud.removeMember(w.code);
    } on CloudErr catch (e) {
      if (context.mounted) toast(context, e.msg);
      return false;
    }
  }
  await ws.remove(w);
  return true;
}

String _upiLink(Worker w, double amt, String note) {
  final q = {
    'pa': w.upi.trim(),
    'pn': w.name.trim().isEmpty ? 'Worker' : w.name.trim(),
    'am': amt.toStringAsFixed(2),
    'cu': 'INR',
    'tn': note.isEmpty ? 'Maniraj Flex' : note,
  };
  return 'upi://pay?${q.entries.map((e) => '${e.key}=${Uri.encodeComponent(e.value)}').join('&')}';
}

/* ---------------- WORKERS LIST PAGE ---------------- */

class WorkersPage extends StatefulWidget {
  const WorkersPage({super.key});
  @override
  State<WorkersPage> createState() => _WorkersPageState();
}

class _WorkersPageState extends State<WorkersPage> {
  @override
  void initState() {
    super.initState();
    ws.load();
  }

  @override
  Widget build(BuildContext context) {
    final t = todayStr(), m = t.substring(0, 7);
    return Scaffold(
      backgroundColor: const Color(0xFFF6F8FC),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F2A78),
        surfaceTintColor: const Color(0xFF0F2A78),
        elevation: 0,
        leading: IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back_rounded, color: Colors.white)),
        titleSpacing: 0,
        title: const Text('Office Staff', style: TextStyle(fontWeight: FontWeight.w600, color: Colors.white, fontSize: 19)),
        actions: [
          if (cloud.owner)
            IconButton(
                tooltip: 'Face Attendance',
                onPressed: () => faceAttendance(context),
                icon: const Icon(Icons.face_rounded, color: Colors.white, size: 26)),
          const SizedBox(width: 6),
        ],
      ),
      // Adding is on the My Staff page; the button is here only while there is nobody yet.
      floatingActionButton: ListenableBuilder(
        listenable: ws,
        builder: (_, __) => ws.loaded && ws.list.isEmpty ? const _AddStaffBtn() : const SizedBox.shrink(),
      ),
      body: ListenableBuilder(
        listenable: ws,
        builder: (_, __) {
          if (!ws.loaded) return const Center(child: CircularProgressIndicator(color: C.nv));
          if (ws.list.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(30),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.groups_2_outlined, size: 56, color: C.mute),
                  SizedBox(height: 10),
                  Text('No workers yet', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: Color(0xFF111827))),
                  SizedBox(height: 4),
                  Text('Tap "Add staff" to add your shop workers.', style: TextStyle(color: C.mute)),
                ]),
              ),
            );
          }
          var totLeft = 0.0;
          for (final w in ws.list) {
            totLeft += max(0, w.month(m).left);
          }
          final present = ws.list.where((w) => w.att[t] == 'P' || w.att[t] == 'H').length;
          return Column(children: [
            Padding(
             padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
             child: Column(children: [
            Stack(clipBehavior: Clip.none, children: [
              Positioned(
                left: -16,
                right: -16,
                top: 0,
                height: 64,
                child: Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xFF0F2A78), Color(0xFF081A52)],
                    ),
                    borderRadius: BorderRadius.vertical(bottom: Radius.elliptical(1000, 12)),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Container(
                  width: double.infinity,
                  // As high as the white box on the home page: 119 above the line, 53 below it.
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFE),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: const Color(0xFFE6ECF7)),
                    boxShadow: const [
                      BoxShadow(color: Color(0x0D0B2A6B), blurRadius: 4, offset: Offset(0, 2)),
                      BoxShadow(color: Color(0x140B2A6B), blurRadius: 10, offset: Offset(0, 4)),
                    ],
                  ),
                  child: Column(children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 13, 0, 16),
                      child: Row(children: [
                        const _DateBox(),
                        const SizedBox(width: 18),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text.rich(TextSpan(children: [
                              TextSpan(
                                  text: '$present',
                                  style: const TextStyle(color: C.nv, fontSize: 27, height: 1.15, fontWeight: FontWeight.w500)),
                              TextSpan(
                                  text: '  of ${ws.list.length} present',
                                  style: const TextStyle(color: Color(0xFF0F172A), fontSize: 13.5)),
                            ])),
                            const SizedBox(height: 7),
                            // One line however many workers there are, so the box keeps its height.
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Padding(
                                padding: const EdgeInsets.only(right: 14, bottom: 4),
                                child: Row(children: [
                                  for (final w in ws.list)
                                    Padding(padding: const EdgeInsets.only(right: 15), child: _StaffDot(w, w.mark(t))),
                                ]),
                              ),
                            ),
                          ]),
                        ),
                      ]),
                    ),
                    const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 16),
                        child: Divider(height: 1, thickness: 1, color: Color(0xFFDDE5F2))),
                    InkWell(
                      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(24)),
                      onTap: () => _toPaySheet(context, m),
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 52),
                        padding: const EdgeInsets.fromLTRB(16, 6, 12, 6),
                        child: Row(children: [
                          Expanded(
                            child: Text('${monFull[int.parse(m.substring(5)) - 1]} salary to pay',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: Color(0xFF0F172A), fontSize: 13.5)),
                          ),
                          const SizedBox(width: 8),
                          Text(inr0(totLeft),
                              style: const TextStyle(color: C.nv, fontSize: 20, height: 1.2, fontWeight: FontWeight.w800)),
                          const SizedBox(width: 4),
                          const Icon(Icons.chevron_right_rounded, size: 24, color: C.nv),
                        ]),
                      ),
                    ),
                  ]),
                ),
              ),
            ]),
            ListenableBuilder(
              listenable: cloud,
              builder: (_, __) => cloud.waiting.isEmpty
                  ? const SizedBox.shrink()
                  : Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Material(
                        color: const Color(0xFFFFF8E8),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(15), side: const BorderSide(color: Color(0xFFEEDFB8))),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(15),
                          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ApprovalsPage())),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
                            child: Row(children: [
                              const Icon(Icons.how_to_reg_outlined, size: 22, color: Color(0xFF8A6A1F)),
                              const SizedBox(width: 11),
                              Expanded(
                                  child: Text('${cloud.waiting.length} waiting for your OK',
                                      style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: C.ink))),
                              const Icon(Icons.chevron_right_rounded, color: C.nv),
                            ]),
                          ),
                        ),
                      ),
                    ),
            ),
            Row(children: [
              const Expanded(child: SectionLabelW('Staff details')),
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: TextButton.icon(
                  style: TextButton.styleFrom(
                    foregroundColor: C.nv,
                    backgroundColor: const Color(0xFFE8EFFC),
                    padding: const EdgeInsets.symmetric(horizontal: 13),
                    minimumSize: const Size(0, 38),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const MyStaffPage())),
                  icon: const Icon(Icons.groups_2_outlined, size: 20),
                  label: const Text('My Staff', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                ),
              ),
            ]),
             ]),
            ),
            Expanded(
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 100), children: [
                for (final w in ws.list) _WorkerCard(w, key: ValueKey(w.id), today: t, month: m),
              ]),
            ),
          ]);
        },
      ),
    );
  }
}

/// What each worker still gets this month; a tap opens the worker.
void _toPaySheet(BuildContext context, String m) {
  sheet<void>(context, title: '${monFull[int.parse(m.substring(5)) - 1]} salary to pay', children: [
    for (final w in ws.list)
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: WAvatar(w, size: 42),
        title: Text(w.name.isEmpty ? 'No name' : w.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: C.ink)),
        subtitle: Text('Salary ${inr0(w.salary)}', style: const TextStyle(fontSize: 12.5, color: C.mute)),
        trailing: Text(inr0(max(0, w.month(m).left)),
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: C.nv)),
        onTap: () {
          final nav = Navigator.of(context);
          nav.pop();
          nav.push(MaterialPageRoute(builder: (_) => WorkerPage(id: w.id)));
        },
      ),
  ]);
}

/// Today in a white box: raised at the rim, sunk in the middle.
class _DateBox extends StatelessWidget {
  const _DateBox();
  @override
  Widget build(BuildContext context) {
    final d = DateTime.now();
    return SizedBox(
      width: 90,
      height: 90,
      child: CustomPaint(
        painter: const _DateBoxPainter(),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(_wkFull[d.weekday - 1],
              style: const TextStyle(color: Color(0xFF0F172A), fontSize: 10.5, height: 1.25, fontWeight: FontWeight.w500)),
          Text('${d.day}', style: const TextStyle(color: C.nv, fontSize: 34, height: 1.1, fontWeight: FontWeight.w600)),
          Text('${_mShort[d.month - 1]} ${d.year}',
              style: const TextStyle(color: Color(0xFFA67F2C), fontSize: 10.5, height: 1.3, fontWeight: FontWeight.w500)),
        ]),
      ),
    );
  }
}

class _DateBoxPainter extends CustomPainter {
  const _DateBoxPainter();
  @override
  void paint(Canvas c, Size s) {
    final box = Offset.zero & s;
    final outer = RRect.fromRectAndRadius(box, const Radius.circular(20));
    final inner = RRect.fromRectAndRadius(box.deflate(4), const Radius.circular(16));
    Paint soft(Color k, double b) => Paint()
      ..color = k
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, b);
    c.drawRRect(outer.deflate(2).shift(const Offset(2, 3)), soft(const Color(0x240B2A6B), 3.5));
    c.drawRRect(outer.deflate(2).shift(const Offset(-5, -5)), soft(Colors.white, 7));
    c.drawRRect(
        outer,
        Paint()
          ..shader = const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Colors.white, Color(0xFFEBF0FA)]).createShader(box));
    final well = Path()..addRRect(inner);
    c.drawPath(
        well,
        Paint()
          ..shader = const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFFEEF3FB), Colors.white]).createShader(box));
    // the shadow inside the rim falls from the top left
    c.save();
    c.clipPath(well);
    c.drawRRect(
        inner.inflate(4).shift(const Offset(3, 4)),
        soft(const Color(0x260B2A6B), 4)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 8);
    c.restore();
  }

  @override
  bool shouldRepaint(_DateBoxPainter o) => false;
}

/// First letters of a worker's name in a round line: green for present, red for absent, with a tick or a cross.
class _StaffDot extends StatelessWidget {
  final Worker w;
  final String? v;
  const _StaffDot(this.w, this.v);
  @override
  Widget build(BuildContext context) {
    final ring = v == 'P' ? _WorkerCard._deep : attColor(v);
    final sign = switch (v) {
      'P' => Icons.check_circle_rounded,
      'H' => Icons.timelapse_rounded,
      'A' => Icons.cancel_rounded,
      _ => null,
    };
    final l = w.name.trim().isEmpty ? '?' : w.name.trim().characters.first.toUpperCase();
    return SizedBox(
      width: 40,
      height: 40,
      child: Stack(clipBehavior: Clip.none, children: [
        Container(
          width: 40,
          height: 40,
          padding: const EdgeInsets.all(2.5),
          decoration: BoxDecoration(
              color: Colors.white, shape: BoxShape.circle, border: Border.all(color: ring, width: 2)),
          child: Container(
            alignment: Alignment.center,
            decoration: const BoxDecoration(color: Color(0xFFE8EFFC), shape: BoxShape.circle),
            child: Text(l, style: const TextStyle(fontSize: 16, height: 1.1, fontWeight: FontWeight.w600, color: C.ink)),
          ),
        ),
        if (sign != null)
          Positioned(
            right: -4,
            bottom: -3,
            child: Container(
              decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
              child: Icon(sign, size: 16, color: ring),
            ),
          ),
      ]),
    );
  }
}

class _AddStaffBtn extends StatelessWidget {
  const _AddStaffBtn();
  @override
  Widget build(BuildContext context) => FloatingActionButton.extended(
        backgroundColor: C.nv,
        foregroundColor: Colors.white,
        onPressed: () => editWorker(context),
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: const Text('Add staff', style: TextStyle(fontWeight: FontWeight.w600)),
      );
}

/* ---------------- MY STAFF: add, edit, delete ---------------- */

class MyStaffPage extends StatelessWidget {
  const MyStaffPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFFF6F8FC),
        appBar: AppBar(
          backgroundColor: const Color(0xFF0F2A78),
          surfaceTintColor: const Color(0xFF0F2A78),
          elevation: 0,
          leading: IconButton(
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.arrow_back_rounded, color: Colors.white)),
          titleSpacing: 0,
          title: const Text('My Staff', style: TextStyle(fontWeight: FontWeight.w600, color: Colors.white, fontSize: 19)),
          actions: [
            if (cloud.owner)
              PopupMenuButton<int>(
                color: Colors.white,
                iconColor: Colors.white,
                onSelected: (_) => signOutAsk(context),
                itemBuilder: (_) => [
                  PopupMenuItem(
                      enabled: false,
                      child: Text(
                          cloud.saved == null
                              ? 'Not saved on the server yet'
                              : 'Bills saved on the server · ${clock(cloud.saved!.millisecondsSinceEpoch)}',
                          style: const TextStyle(fontSize: 13, color: C.ink))),
                  const PopupMenuItem(value: 0, child: Text('Sign out')),
                ],
              ),
          ],
        ),
        floatingActionButton: const _AddStaffBtn(),
        body: ListenableBuilder(
          listenable: ws,
          builder: (_, __) => ws.list.isEmpty
              ? const Center(child: Text('No staff yet', style: TextStyle(fontSize: 16, color: C.ink)))
              : ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 100), children: [
                  for (final w in ws.list) _StaffRow(w, key: ValueKey(w.id)),
                ]),
        ),
      );
}

Future<void> _newPassword(BuildContext context, Worker w) async {
  final pw = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text('New password for ${w.name}'),
      content: TextField(controller: pw, decoration: const InputDecoration(labelText: '6 letters or more')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Save')),
      ],
    ),
  );
  if (ok != true) return;
  try {
    await cloud.newPassword(w.code, pw.text);
    if (context.mounted) toast(context, 'Saved. Tell ${w.name} the new password.');
  } on CloudErr catch (e) {
    if (context.mounted) toast(context, e.msg);
  }
}

class _StaffRow extends StatelessWidget {
  final Worker w;
  const _StaffRow(this.w, {super.key});

  @override
  Widget build(BuildContext context) {
    final m = todayStr().substring(0, 7);
    // advances, borrows and borrow cuts, newest first
    final tx = w.tx.where((t) => t.kind != 'sal').toList()..sort((a, b) => b.date.compareTo(a.date));
    Widget line(String l, String t) => Padding(
          padding: const EdgeInsets.only(top: 9),
          child: Row(children: [
            Text(l, style: const TextStyle(fontSize: 14, color: C.ink)),
            const SizedBox(width: 12),
            Expanded(
              child: Text(t,
                  textAlign: TextAlign.right,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: C.ink)),
            ),
          ]),
        );
    Widget btn(String t, IconData ic, Color fg, Color bg, VoidCallback f) => Expanded(
          child: SizedBox(
            height: 42,
            child: TextButton.icon(
              style: TextButton.styleFrom(
                  foregroundColor: fg,
                  backgroundColor: bg,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
              onPressed: f,
              icon: Icon(ic, size: 19),
              label: Text(t, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600)),
            ),
          ),
        );
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: cardDeco(18),
      child: Column(children: [
        Row(children: [
          WPhoto(w, width: 52),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(w.name.isEmpty ? 'No name' : w.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: C.ink)),
              const SizedBox(height: 4),
              Text(w.role.isEmpty ? 'Worker' : w.role, style: const TextStyle(fontSize: 14, color: C.ink)),
            ]),
          ),
        ]),
        const SizedBox(height: 5),
        if (w.phone.isEmpty)
          line('Phone', 'Not added')
        else
          InkWell(
            onTap: () => openUrl('tel:${w.phone}'),
            child: Padding(
              padding: const EdgeInsets.only(top: 9),
              child: Row(children: [
                const Expanded(child: Text('Phone', style: TextStyle(fontSize: 14, color: C.ink))),
                const Icon(Icons.call_outlined, size: 19, color: C.nv),
                const SizedBox(width: 7),
                Text(w.phone, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: C.ink)),
              ]),
            ),
          ),
        if (w.code.isNotEmpty)
          InkWell(
            onTap: () => _newPassword(context, w),
            child: line('Staff ID ${w.code}', 'New password'),
          ),
        line('Monthly salary', inr0(w.salary)),
        line('UPI', w.upi.isEmpty ? 'Not added' : w.upi),
        const Padding(padding: EdgeInsets.only(top: 13, bottom: 3), child: Divider(height: 1, color: Color(0xFFE1E7F1))),
        line('Advance · ${monFull[int.parse(m.substring(5)) - 1]}', inr0(w.sum('adv', m))),
        line('Borrow taken', inr0(w.sum('loan'))),
        line('Borrow left', inr0(w.loanLeft)),
        if (tx.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(top: 13),
            padding: const EdgeInsets.fromLTRB(12, 9, 12, 10),
            decoration: BoxDecoration(color: const Color(0xFFF3F6FC), borderRadius: BorderRadius.circular(14)),
            child: Column(children: [
              for (final t in tx.take(3))
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(children: [
                    SizedBox(width: 92, child: Text(nice(t.date), style: const TextStyle(fontSize: 13, color: C.ink))),
                    Expanded(
                      child: Text(
                          switch (t.kind) { 'adv' => 'Advance', 'loan' => 'Borrow', _ => 'Borrow cut' },
                          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500, color: C.ink)),
                    ),
                    Text('${t.kind == 'rep' ? '− ' : ''}${inr0(t.amt)}',
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: C.ink)),
                  ]),
                ),
              if (tx.length > 3)
                InkWell(
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => WorkerPage(id: w.id))),
                  child: Padding(
                    padding: const EdgeInsets.only(top: 6, bottom: 2),
                    child: Text('See all ${tx.length}',
                        style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: C.nv)),
                  ),
                ),
            ]),
          ),
        const SizedBox(height: 14),
        Row(children: [
          btn('Advance', Icons.add_rounded, C.nv, const Color(0xFFE8EFFC), () => _payWorker(context, w, 'adv', m)),
          const SizedBox(width: 10),
          btn('Borrow', Icons.add_rounded, C.nv, const Color(0xFFE8EFFC), () => _payWorker(context, w, 'loan', m)),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          btn('Edit', Icons.edit_outlined, C.nv, const Color(0xFFF1F5FC), () => editWorker(context, w)),
          const SizedBox(width: 10),
          btn('Delete', Icons.delete_outline_rounded, _red, const Color(0xFFFDF0F0), () => removeWorkerAsk(context, w)),
        ]),
      ]),
    );
  }
}

class _WorkerCard extends StatefulWidget {
  final Worker w;
  final String today, month;
  const _WorkerCard(this.w, {super.key, required this.today, required this.month});

  static const _deep = Color(0xFF0E8439); // medium green

  @override
  State<_WorkerCard> createState() => _WorkerCardState();
}

class _WorkerCardState extends State<_WorkerCard> {
  static const _deep = _WorkerCard._deep;
  static const _soft = Color(0xFF0F172A);
  bool open = false;

  @override
  Widget build(BuildContext context) {
    final w = widget.w;
    final today = widget.today;
    final mm = w.month(widget.month);
    final v = w.mark(today);
    Widget part(String k, String l, IconData ic) {
      final on = v == k;
      return Expanded(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () async {
            if (on) {
              w.att.remove(today);
            } else {
              w.att[today] = k;
            }
            await ws.put(w);
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            alignment: Alignment.center,
            decoration: BoxDecoration(color: on ? (k == 'P' ? _deep : attColor(k)) : Colors.transparent, borderRadius: BorderRadius.circular(10)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (on) ...[Icon(ic, size: 16, color: Colors.white), const SizedBox(width: 5)],
              Text(l,
                  style: TextStyle(
                      fontSize: 13, fontWeight: on ? FontWeight.w600 : FontWeight.w500, color: on ? Colors.white : _soft)),
            ]),
          ),
        ),
      );
    }

    Widget time(String l, int? ms) => Expanded(
          child: Column(children: [
            Text(l, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500, color: _soft)),
            const SizedBox(height: 3),
            Text(ms == null ? '– –' : clock(ms), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: C.ink)),
          ]),
        );

    // One line of the dropdown.
    Widget line(String l, String t, {Color c = C.ink, bool big = false}) => Container(
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: const BoxDecoration(border: Border(top: BorderSide(color: Color(0xFFE6EBF4)))),
          child: Row(children: [
            Expanded(
                child: Text(l,
                    style: TextStyle(fontSize: 14.5, fontWeight: big ? FontWeight.w600 : FontWeight.w500, color: _soft))),
            Text(t, style: TextStyle(fontSize: big ? 20 : 15.5, fontWeight: big ? FontWeight.w700 : FontWeight.w600, color: c)),
          ]),
        );

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: cardDeco(18),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          // the box keeps its white colour while it opens
          splashFactory: NoSplash.splashFactory,
          splashColor: Colors.transparent,
          highlightColor: Colors.transparent,
          focusColor: Colors.transparent,
          hoverColor: Colors.transparent,
          onTap: () => setState(() => open = !open),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                WPhoto(w, width: 72),
                const SizedBox(width: 15),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(w.name.isEmpty ? 'No name' : w.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: C.ink)),
                    const SizedBox(height: 2),
                    Text('${w.role.isEmpty ? 'Worker' : w.role}${w.code.isEmpty ? '' : ' · ID ${w.code}'}',
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: _soft)),
                    if (w.phone.isNotEmpty)
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => openUrl('tel:${w.phone}'),
                        child: Padding(
                          padding: const EdgeInsets.only(top: 9),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Row(children: [
                              const Icon(Icons.call_outlined, size: 20, color: C.ink),
                              const SizedBox(width: 8),
                              Text(w.phone,
                                  style: const TextStyle(
                                      fontSize: 20, fontWeight: FontWeight.w600, color: C.ink, letterSpacing: .4)),
                            ]),
                          ),
                        ),
                      ),
                  ]),
                ),
                const SizedBox(width: 6),
                if (v != null)
                  Icon(
                    switch (v) {
                      'P' => Icons.check_circle_rounded,
                      'H' => Icons.timelapse_rounded,
                      _ => Icons.cancel_rounded,
                    },
                    size: 27,
                    color: v == 'P' ? _deep : attColor(v),
                  ),
              ]),
              const SizedBox(height: 16),
              Row(children: [
                  // staff with their own login are marked by it; the others by the owner
                  if (w.code.isNotEmpty) ...[
                    time('Login', w.came(today)),
                    Container(width: 1, height: 32, color: const Color(0xFFD5DEEC)),
                    time('Logout', w.went(today)),
                  ] else Expanded(child: Container(
                    height: 40,
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(color: const Color(0xFFF1F5FC), borderRadius: BorderRadius.circular(13)),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      part('P', 'Present', Icons.check_rounded),
                      part('H', 'Half', Icons.timelapse_rounded),
                      part('A', 'Absent', Icons.close_rounded),
                    ]),
                  )),
                const SizedBox(width: 12),
                AnimatedRotation(
                  turns: open ? .5 : 0,
                  duration: const Duration(milliseconds: 200),
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: const BoxDecoration(color: Color(0xFFF1F5FC), shape: BoxShape.circle),
                    child: const Icon(Icons.keyboard_arrow_down_rounded, size: 25, color: C.nv),
                  ),
                ),
              ]),
              AnimatedSize(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                alignment: Alignment.topCenter,
                child: !open
                    ? const SizedBox(width: double.infinity)
                    : Padding(
                        padding: const EdgeInsets.only(top: 14),
                        child: Column(children: [
                          line('Monthly salary', inr0(w.salary)),
                          line('Days came', '${trimNum(mm.p + mm.h / 2)} days', c: _deep),
                          if (mm.h > 0) line('Half days', '${mm.h}'),
                          line('Absent', '${mm.a} days'),
                          line('Earned this month', inr0(mm.earned)),
                          if (mm.adv > 0) line('Advance taken', '− ${inr0(mm.adv)}'),
                          if (mm.cut > 0) line('Borrow cut', '− ${inr0(mm.cut)}'),
                          if (mm.paid > 0) line('Salary paid', '− ${inr0(mm.paid)}'),
                          if (w.loanLeft > 0) line('Borrow left', inr0(w.loanLeft)),
                          line('To pay', inr0(max(0, mm.left)), c: C.nv, big: true),
                          const SizedBox(height: 4),
                          SizedBox(
                            width: double.infinity,
                            height: 46,
                            child: TextButton(
                              style: TextButton.styleFrom(
                                backgroundColor: const Color(0xFFF1F5FC),
                                foregroundColor: C.nv,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                              ),
                              onPressed: () =>
                                  Navigator.push(context, MaterialPageRoute(builder: (_) => WorkerPage(id: w.id))),
                              child: const Text('Full details', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                            ),
                          ),
                        ]),
                      ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/* ---------------- ADD / EDIT WORKER ---------------- */

Future<void> editWorker(BuildContext context, [Worker? old]) async {
  final w = old == null ? Worker(id: DateTime.now().microsecondsSinceEpoch.toString()) : Worker.fromJson(old.toJson());
  final name = TextEditingController(text: w.name),
      phone = TextEditingController(text: w.phone),
      upi = TextEditingController(text: w.upi),
      role = TextEditingController(text: w.role.isEmpty ? 'Helper' : w.role),
      sal = TextEditingController(text: w.salary > 0 ? trimNum(w.salary) : ''),
      emi = TextEditingController(text: w.emi > 0 ? trimNum(w.emi) : '');
  final isNew = old == null;
  final loan = TextEditingController();
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (c) => StatefulBuilder(
      builder: (c, set) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(c).viewInsets.bottom),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(isNew ? 'Add staff' : 'Edit staff',
                  style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: Color(0xFF111827))),
              const SizedBox(height: 14),
              Center(
                child: GestureDetector(
                  onTap: () async {
                    final p = await pickWorkerPhoto(c);
                    if (p != null) set(() => w.photo = p);
                  },
                  child: Stack(clipBehavior: Clip.none, children: [
                    WAvatar(w, size: 96),
                    Positioned(
                      right: 0,
                      bottom: 2,
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                            color: C.v, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 3)),
                        child: const Icon(Icons.photo_camera_rounded, color: Colors.white, size: 15),
                      ),
                    ),
                  ]),
                ),
              ),
              const SizedBox(height: 6),
              const Center(child: Text('Tap to upload photo', style: TextStyle(fontSize: 12, color: C.mute))),
              const SizedBox(height: 16),
              _tf(name, 'Worker name', cap: TextCapitalization.words),
              const Text('Work', style: TextStyle(fontSize: 13, color: C.mute, fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Row(children: [
                for (final r in workerRoles) ...[
                  Expanded(
                    child: GestureDetector(
                      onTap: () => set(() => role.text = r),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        height: 44,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: role.text == r ? C.nv : Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: role.text == r ? C.nv : const Color(0xFFC9D2DE), width: 1.2),
                        ),
                        child: Text(r,
                            style: TextStyle(
                                fontWeight: FontWeight.w600, color: role.text == r ? Colors.white : C.ink, fontSize: 14)),
                      ),
                    ),
                  ),
                  if (r != workerRoles.last) const SizedBox(width: 8),
                ],
              ]),
              const SizedBox(height: 16),
              _tf(phone, 'Phone number', kb: TextInputType.phone),
              _tf(upi, 'UPI ID (e.g. 98xxxxxx21@ybl)', kb: TextInputType.emailAddress),
              _tf(sal, 'Monthly salary (₹)', kb: TextInputType.number, num: true),
              if (isNew) _tf(loan, 'Borrow already taken from owner (₹) · optional', kb: TextInputType.number, num: true),
              _tf(emi, 'Borrow cut every month (₹) · optional', kb: TextInputType.number, num: true),
              const SizedBox(height: 4),
              PrimaryBtn(isNew ? 'Add staff' : 'Save', onTap: () async {
                if (name.text.trim().isEmpty) {
                  toast(c, 'Enter worker name');
                  return;
                }
                w
                  ..name = name.text.trim()
                  ..role = role.text.trim()
                  ..phone = phone.text.trim()
                  ..upi = upi.text.trim()
                  ..salary = numOf(sal.text)
                  ..emi = numOf(emi.text);
                final l = numOf(loan.text);
                if (isNew && l > 0) w.tx.add(WTx(todayStr(), 'loan', l, 'Borrow taken earlier'));
                await ws.put(w);
                if (c.mounted) Navigator.pop(c);
              }),
            ]),
          ),
        ),
      ),
    ),
  );
}

Widget _tf(TextEditingController c, String l, {TextInputType? kb, bool num = false, TextCapitalization cap = TextCapitalization.none}) =>
    Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextField(
        controller: c,
        keyboardType: kb,
        textCapitalization: cap,
        inputFormatters: num ? [AmountFmt()] : null,
        decoration: InputDecoration(labelText: l),
      ),
    );

/* ---------------- WORKER DETAIL ---------------- */

class WorkerPage extends StatefulWidget {
  final String id;
  const WorkerPage({super.key, required this.id});
  @override
  State<WorkerPage> createState() => _WorkerPageState();
}

class _WorkerPageState extends State<WorkerPage> {
  String m = todayStr().substring(0, 7);

  void _shift(int d) {
    final y = int.parse(m.substring(0, 4)), mo = int.parse(m.substring(5, 7));
    setState(() => m = ymd(DateTime(y, mo + d, 1)).substring(0, 7));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ws,
      builder: (_, __) {
        final w = ws.list.where((x) => x.id == widget.id).firstOrNull;
        if (w == null) return const Scaffold(body: SizedBox());
        final mm = w.month(m);
        final y = int.parse(m.substring(0, 4)), mo = int.parse(m.substring(5, 7));
        final hist = [...w.tx]..sort((a, b) => b.date.compareTo(a.date));
        return Scaffold(
          backgroundColor: const Color(0xFFF6F8FC),
          appBar: AppBar(
            backgroundColor: const Color(0xFF0F2A78),
            surfaceTintColor: const Color(0xFF0F2A78),
            elevation: 0,
            leading:
                IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back_rounded, color: Colors.white)),
            titleSpacing: 0,
            title: Text(w.name, style: const TextStyle(fontWeight: FontWeight.w600, color: Colors.white, fontSize: 19)),
            actions: [
              IconButton(onPressed: () => editWorker(context, w), icon: const Icon(Icons.edit_outlined, color: Colors.white)),
              IconButton(
                  onPressed: () async {
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (c) => AlertDialog(
                        title: Text('Remove ${w.name}?'),
                        content: const Text('All attendance and payment records of this worker will be removed.'),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
                          FilledButton(
                              style: FilledButton.styleFrom(backgroundColor: C.red),
                              onPressed: () => Navigator.pop(c, true),
                              child: const Text('Remove')),
                        ],
                      ),
                    );
                    if (ok == true) {
                      await ws.remove(w);
                      if (context.mounted) Navigator.pop(context);
                    }
                  },
                  icon: const Icon(Icons.delete_outline_rounded, color: Colors.white)),
            ],
          ),
          body: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 30), children: [
            // profile over blue curve
            Stack(clipBehavior: Clip.none, children: [
              Positioned(
                left: -16,
                right: -16,
                top: 0,
                height: 110,
                child: Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xFF0F2A78), Color(0xFF081A52)],
                    ),
                    borderRadius: BorderRadius.vertical(bottom: Radius.elliptical(1000, 12)),
                  ),
                ),
              ),
              Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Container(
              padding: const EdgeInsets.all(12),
              decoration: cardDeco(16),
              child: Column(children: [
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                WPhoto(w, width: 96),
                const SizedBox(width: 14),
                Expanded(
                  child: SizedBox(
                    height: 120,
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          Text(w.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600, color: C.ink)),
                          Text(w.role.isEmpty ? 'Worker' : w.role,
                              style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600, color: C.ink)),
                          Text(w.upi.isEmpty ? 'UPI ID not added' : 'UPI  ${w.upi}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 13.5, color: w.upi.isEmpty ? _red : C.mute)),
                          Text('Salary ${inr0(w.salary)} / month',
                              style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: Color(0xFF0F7A3A))),
                        ]),
                  ),
                ),
                ]),
                if (w.phone.isNotEmpty) ...[
                  const Divider(height: 22, thickness: 1, color: C.line),
                  Row(children: [
                    callBtn(w.phone, size: 32),
                    const SizedBox(width: 12),
                    Text(w.phone,
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: C.ink, letterSpacing: .5)),
                  ]),
                ],
              ]),
            ),
            ),
            ]),
            // loan (shown first)
            if (w.sum('loan') > 0) ...[
              const SecTitle('Borrow from owner'),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: cardDeco(16).copyWith(color: const Color(0xFFFFF7F7)),
                child: Column(children: [
                  _kv('Borrow taken', inr0(w.sum('loan'))),
                  _kv('Repaid so far', inr0(w.sum('rep')), c: _green),
                  _kv('Cut every month', w.emi > 0 ? inr0(w.emi) : 'Not set'),
                  const Divider(height: 18, color: C.line),
                  _kv('Borrow remaining', inr0(w.loanLeft), c: _red, big: true),
                ]),
              ),
            ],
            // month
            const SizedBox(height: 6),
            Row(children: [
              const Expanded(child: SecTitle('Attendance summary')),
              Container(
                decoration: BoxDecoration(
                    color: Colors.white, borderRadius: BorderRadius.circular(99), border: Border.all(color: C.line)),
                child: Row(children: [
                  IconButton(onPressed: () => _shift(-1), icon: const Icon(Icons.chevron_left_rounded, color: C.nv)),
                  Text('${monShort[mo - 1]} $y', style: const TextStyle(fontWeight: FontWeight.w700, color: C.nv)),
                  IconButton(onPressed: () => _shift(1), icon: const Icon(Icons.chevron_right_rounded, color: C.nv)),
                ]),
              ),
            ]),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration: cardDeco(16),
              child: Row(children: [
                _sumBox(Icons.check_circle_rounded, const Color(0xFF16A34A), '${mm.p}', 'Present'),
                _sumBox(Icons.timelapse_rounded, const Color(0xFFD97706), '${mm.h}', 'Half day'),
                _sumBox(Icons.cancel_rounded, const Color(0xFFDC2626), '${mm.a}', 'Absent'),
                _sumBox(Icons.event_available_rounded, C.nv, trimNum(mm.p + mm.h / 2), 'Worked days'),
              ]),
            ),
            const SecTitle('Payment summary'),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: cardDeco(16),
              child: Column(children: [
                _kv('One day salary', inr0(mm.perDay.roundToDouble())),
                _kv('Earned this month', inr0(mm.earned), bold: true),
                _kv('Advance taken', '− ${inr0(mm.adv)}', c: _amber),
                if (mm.cut > 0) _kv('Borrow cut', '− ${inr0(mm.cut)}', c: _red),
                _kv('Salary paid', '− ${inr0(mm.paid)}', c: _green),
                const Divider(height: 18, color: C.line),
                _kv('Remaining to pay', inr0(max(0, mm.left)), c: C.nv, big: true),
              ]),
            ),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                  child: _act(Icons.payments_outlined, 'Pay salary', C.nv, () => _payWorker(context, w, 'sal', m))),
              const SizedBox(width: 10),
              Expanded(child: _act(Icons.bolt_rounded, 'Give advance', _amber, () => _payWorker(context, w, 'adv', m))),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: _act(Icons.account_balance_outlined, 'Give borrow', _red, () => _payWorker(context, w, 'loan', m))),
              const SizedBox(width: 10),
              Expanded(
                  child: _act(Icons.content_cut_rounded, 'Borrow cut', const Color(0xFF0E7490),
                      w.loanLeft > 0 ? () => _cut(context, w) : null)),
            ]),
            const SizedBox(height: 10),
            SizedBox(
              height: 52,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF0F2A78),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                onPressed: () => shareWorkerReport(w, m),
                icon: const Icon(Icons.picture_as_pdf_outlined, size: 20),
                label: const Text('Share report PDF', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
              ),
            ),
            // attendance calendar
            const SecTitle('Attendance'),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: cardDeco(16),
              child: Column(children: [
                Row(children: [
                  for (final d in ['M', 'T', 'W', 'T', 'F', 'S', 'S'])
                    Expanded(
                        child: Center(
                            child: Text(d, style: const TextStyle(fontSize: 12, color: C.mute, fontWeight: FontWeight.w500)))),
                ]),
                const SizedBox(height: 6),
                GridView.count(
                  crossAxisCount: 7,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 6,
                  crossAxisSpacing: 6,
                  children: [
                    for (var i = 1; i < DateTime(y, mo, 1).weekday; i++) const SizedBox(),
                    for (var d = 1; d <= mm.days; d++) _day(w, y, mo, d),
                  ],
                ),
                const SizedBox(height: 10),
                const Text('Tap a day: ✓ Present → ✕ Absent → ½ Half day → clear',
                    style: TextStyle(fontSize: 11.5, color: C.mute)),
              ]),
            ),
            // history
            if (hist.isNotEmpty) ...[
              const SecTitle('Payment history'),
              Container(
                decoration: cardDeco(16),
                clipBehavior: Clip.antiAlias,
                child: Column(children: [
                  for (var i = 0; i < hist.length; i++) ...[
                    if (i > 0) const Divider(height: 1, color: C.line),
                    _histRow(context, w, hist[i]),
                  ]
                ]),
              ),
            ],
          ]),
        );
      },
    );
  }

  Widget _day(Worker w, int y, int mo, int d) {
    final key = ymd(DateTime(y, mo, d));
    final v = w.att[key];
    final isToday = key == todayStr();
    const dg = Color(0xFF0F7A3A);
    final (Color bg, Color bd, Color fg, IconData? ic) = isToday
        ? (dg, const Color(0xFF111111), Colors.white,
            v == 'P' ? Icons.check_rounded : v == 'A' ? Icons.close_rounded : null)
        : switch (v) {
            'P' => (const Color(0xFFF0FBF4), const Color(0xFF86D9A5), C.ink, Icons.check_rounded),
            'A' => (const Color(0xFFFFF5F5), const Color(0xFFF5A3A3), C.ink, Icons.close_rounded),
            'H' => (const Color(0xFFFFF8EC), const Color(0xFFF5C77E), C.ink, null),
            _ => (Colors.white, const Color(0xFFE2E8F0), C.ink, null),
          };
    final mark = isToday
        ? Colors.white
        : v == 'P'
            ? const Color(0xFF16A34A)
            : const Color(0xFFDC2626);
    return GestureDetector(
      onTap: () async {
        const order = [null, 'P', 'A', 'H'];
        final n = order[(order.indexOf(v) + 1) % order.length];
        if (n == null) {
          w.att.remove(key);
        } else {
          w.att[key] = n;
        }
        await ws.put(w);
      },
      child: Container(
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: bd, width: isToday ? 1.2 : 1.1),
        ),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text('$d', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: fg)),
          if (ic != null) Icon(ic, size: 13, color: mark),
          if (v == 'H') Text('½', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: isToday ? Colors.white : const Color(0xFFB45309))),
        ]),
      ),
    );
  }

  Widget _histRow(BuildContext context, Worker w, WTx t) {
    final (l, c, sign) = switch (t.kind) {
      'sal' => ('Salary paid', _green, '−'),
      'adv' => ('Advance', _amber, '−'),
      'loan' => ('Borrow given', _red, '+'),
      _ => ('Borrow cut', const Color(0xFF0E7490), '−'),
    };
    return ListTile(
      dense: true,
      title: Text(l, style: TextStyle(fontWeight: FontWeight.w600, color: c, fontSize: 14)),
      subtitle: Text('${nice(t.date)}${t.note.isNotEmpty ? ' · ${t.note}' : ''}',
          style: const TextStyle(fontSize: 12, color: C.mute)),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        Text('$sign ${inr0(t.amt)}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
        IconButton(
          icon: const Icon(Icons.close_rounded, size: 18, color: C.mute),
          onPressed: () async {
            final ok = await showDialog<bool>(
              context: context,
              builder: (c) => AlertDialog(
                title: const Text('Delete this entry?'),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
                  FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete')),
                ],
              ),
            );
            if (ok == true) {
              w.tx.remove(t);
              await ws.put(w);
            }
          },
        ),
      ]),
    );
  }

  Future<void> _cut(BuildContext context, Worker w) async {
    final amt = TextEditingController(text: trimNum(min(w.emi > 0 ? w.emi : w.loanLeft, w.loanLeft)));
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (c) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(c).viewInsets.bottom),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('Borrow cut · ${w.name}',
                  style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: Color(0xFF111827))),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: const Color(0xFFFFF5F5), borderRadius: BorderRadius.circular(16)),
                child: Row(children: [
                  const Icon(Icons.account_balance_outlined, color: _red, size: 26),
                  const SizedBox(width: 12),
                  const Expanded(
                      child: Text('Borrow remaining', style: TextStyle(fontSize: 15.5, color: Color(0xFF1B2434)))),
                  Text(inr0(w.loanLeft), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: _red)),
                ]),
              ),
              const SizedBox(height: 12),
              const Text('This amount is cut from this month\'s salary.',
                  style: TextStyle(fontSize: 14.5, height: 1.4, color: Color(0xFF1B2434))),
              const SizedBox(height: 18),
              TextField(
                controller: amt,
                keyboardType: TextInputType.number,
                inputFormatters: [AmountFmt()],
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w500),
                decoration: const InputDecoration(labelText: 'Amount to cut (₹)'),
              ),
              const SizedBox(height: 18),
              Row(children: [
                Expanded(
                  child: SizedBox(
                    height: 52,
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                      onPressed: () => Navigator.pop(c, false),
                      child: const Text('Cancel', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600)),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: SizedBox(
                    height: 52,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF0E7490),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                      onPressed: () => Navigator.pop(c, true),
                      child: const Text('Cut from salary', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600)),
                    ),
                  ),
                ),
              ]),
            ]),
          ),
        ),
      ),
    );
    final a = min(numOf(amt.text), w.loanLeft);
    if (ok == true && a > 0) {
      final d = m == todayStr().substring(0, 7) ? todayStr() : '$m-28';
      w.tx.add(WTx(d, 'rep', a, 'Monthly borrow cut'));
      await ws.put(w);
    }
  }

  Widget _sumBox(IconData ic, Color c, String v, String l) => Expanded(
        child: Column(children: [
          Icon(ic, color: c, size: 26),
          const SizedBox(height: 6),
          Text(v, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: c)),
          const SizedBox(height: 2),
          Text(l, style: const TextStyle(fontSize: 12, color: Color(0xFF1B2434))),
        ]),
      );

  Widget _act(IconData ic, String l, Color c, VoidCallback? on) => SizedBox(
        height: 50,
        child: OutlinedButton.icon(
          onPressed: on,
          style: OutlinedButton.styleFrom(
            foregroundColor: c,
            side: BorderSide(color: on == null ? C.line : c.withValues(alpha: .6), width: 1.2),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            backgroundColor: Colors.white,
          ),
          icon: Icon(ic, size: 19),
          label: Text(l, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
        ),
      );
}

/// Pay salary, give an advance or give a borrow; [m] is the month it belongs to.
Future<void> _payWorker(BuildContext context, Worker w, String kind, String m) async {
  final mm = w.month(m);
  final title = switch (kind) { 'sal' => 'Pay salary', 'adv' => 'Give advance', _ => 'Give borrow' };
  final suggest = kind == 'sal' ? max(0.0, mm.left) : 0.0;
  final amt = TextEditingController(text: suggest > 0 ? trimNum(suggest.roundToDouble()) : '');
  final note = TextEditingController(
      text: kind == 'sal' ? '${monFull[int.parse(m.substring(5)) - 1]} salary' : (kind == 'adv' ? 'Advance' : 'Borrow'));
  var useUpi = w.upi.trim().isNotEmpty;
  final go = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (c) => StatefulBuilder(
      builder: (c, set) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(c).viewInsets.bottom),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('$title · ${w.name}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Color(0xFF111827))),
              if (kind == 'sal' && mm.cut == 0 && w.loanLeft > 0 && w.emi > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text('Tip: use "Borrow cut" first to cut ${inr0(min(w.emi, w.loanLeft))} from salary.',
                      style: const TextStyle(fontSize: 12.5, color: _red)),
                ),
              const SizedBox(height: 14),
              _tf(amt, 'Amount (₹)', kb: TextInputType.number, num: true),
              _tf(note, 'Note'),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: useUpi,
                onChanged: w.upi.trim().isEmpty ? null : (v) => set(() => useUpi = v),
                title: const Text('Pay by PhonePe', style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(w.upi.trim().isEmpty ? 'Add UPI ID in Edit staff to pay by UPI' : 'Opens your UPI app · ${w.upi}',
                    style: const TextStyle(fontSize: 12)),
              ),
              const SizedBox(height: 6),
              PrimaryBtn(useUpi ? 'Pay now' : 'Save as cash', onTap: () => Navigator.pop(c, true)),
            ]),
          ),
        ),
      ),
    ),
  );
  final a = numOf(amt.text);
  if (go != true || a <= 0 || !context.mounted) return;
  if (useUpi) {
    await openUpiPay(_upiLink(w, a, note.text));
    if (!context.mounted) return;
    final done = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Payment done?'),
        content: Text('Did ${inr0(a)} go to ${w.name} successfully?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('No')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Yes, paid')),
        ],
      ),
    );
    if (done != true) return;
  }
  final d = m == todayStr().substring(0, 7) ? todayStr() : '$m-28';
  w.tx.add(WTx(d, kind, a, '${note.text}${useUpi ? ' · UPI' : ' · Cash'}'));
  await ws.put(w);
  if (context.mounted) toast(context, 'Saved');
}

Widget _kv(String k, String v, {Color? c, bool big = false, bool bold = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(children: [
        Expanded(child: Text(k, style: TextStyle(fontSize: big ? 14.5 : 13, color: big ? C.ink : const Color(0xFF1B2434), fontWeight: big ? FontWeight.w600 : FontWeight.w400))),
        Text(v,
            style: TextStyle(
                fontSize: big ? 18 : 13.5,
                fontWeight: big || bold ? FontWeight.w700 : FontWeight.w600,
                color: c ?? C.ink)),
      ]),
    );


class SectionLabelW extends StatelessWidget {
  final String t;
  const SectionLabelW(this.t, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(2, 20, 2, 10),
        child: Text(t, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: Color(0xFF111827))),
      );
}


/* ---------------- STAFF REPORT PDF ---------------- */

Future<void> shareWorkerReport(Worker w, String m) async {
  Future<pw.Font> f(String n) async => pw.Font.ttf(await rootBundle.load('assets/fonts/$n.ttf'));
  final r = await f('Inter-Regular'), sb = await f('Inter-SemiBold'), bd = await f('Inter-Bold'), bk = await f('Inter-Black');
  final nv = PdfColor.fromHex('#0B2A6B'), red = PdfColor.fromHex('#D7141A'), g7 = PdfColor.fromHex('#374151');
  final ln = PdfColor.fromHex('#E5E7EB');
  pw.TextStyle t(double s, {pw.Font? fo, PdfColor? c}) => pw.TextStyle(font: fo ?? r, fontSize: s, color: c ?? PdfColors.black);
  final mm = w.month(m);
  final y = int.parse(m.substring(0, 4)), mo = int.parse(m.substring(5, 7));
  final title = '${monFull[mo - 1]} $y';
  pw.Widget row(String k, String v, {PdfColor? c, bool big = false}) => pw.Container(
        padding: const pw.EdgeInsets.symmetric(vertical: 7),
        decoration: pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: ln, width: .8))),
        child: pw.Row(children: [
          pw.Expanded(child: pw.Text(k, style: t(big ? 13 : 11.5, fo: big ? sb : r, c: big ? PdfColors.black : g7))),
          pw.Text(v, style: t(big ? 15 : 12, fo: big ? bd : sb, c: c)),
        ]),
      );
  pw.Widget stat(String v, String l, PdfColor c) => pw.Expanded(
        child: pw.Column(children: [
          pw.Text(v, style: t(20, fo: bd, c: c)),
          pw.SizedBox(height: 2),
          pw.Text(l, style: t(10, c: g7)),
        ]),
      );
  final days = <pw.Widget>[];
  for (var d = 1; d <= mm.days; d++) {
    final v = w.att[ymd(DateTime(y, mo, d))];
    final (txt, col) = switch (v) {
      'P' => ('P', PdfColor.fromHex('#16A34A')),
      'H' => ('½', PdfColor.fromHex('#D97706')),
      'A' => ('A', PdfColor.fromHex('#DC2626')),
      _ => ('–', PdfColor.fromHex('#9CA3AF')),
    };
    days.add(pw.Container(
      width: 62,
      padding: const pw.EdgeInsets.symmetric(vertical: 4),
      margin: const pw.EdgeInsets.all(2),
      decoration: pw.BoxDecoration(border: pw.Border.all(color: ln, width: .8), borderRadius: pw.BorderRadius.circular(4)),
      child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.center, children: [
        pw.Text('$d  ', style: t(9.5, c: g7)),
        pw.Text(txt, style: t(10.5, fo: bd, c: col)),
      ]),
    ));
  }
  final doc = pw.Document(title: '${w.name} report $title', author: 'Maniraj Flex Printing');
  doc.addPage(pw.Page(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.fromLTRB(32, 30, 32, 30),
    build: (_) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
      pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
        pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Text('MANIRAJ', style: t(28, fo: bk, c: red)),
          pw.Text('FLEX PRINTING', style: t(10, fo: bd, c: nv).copyWith(letterSpacing: 3.5)),
        ]),
        pw.Spacer(),
        pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
          pw.Text('STAFF REPORT', style: t(13, fo: bd, c: nv).copyWith(letterSpacing: 2)),
          pw.Text(title, style: t(12, fo: sb)),
        ]),
      ]),
      pw.Divider(color: ln, height: 22),
      pw.Container(
        padding: const pw.EdgeInsets.all(12),
        decoration: pw.BoxDecoration(color: PdfColor.fromHex('#F3F6FB'), borderRadius: pw.BorderRadius.circular(8)),
        child: pw.Column(children: [
          row('Name', w.name),
          row('Work', w.role.isEmpty ? 'Worker' : w.role),
          if (w.phone.isNotEmpty) row('Phone', w.phone),
          row('Salary', '${inr0(w.salary)} per month'),
        ]),
      ),
      pw.SizedBox(height: 16),
      pw.Text('Attendance summary', style: t(13, fo: bd, c: nv)),
      pw.SizedBox(height: 8),
      pw.Container(
        padding: const pw.EdgeInsets.symmetric(vertical: 10),
        decoration: pw.BoxDecoration(border: pw.Border.all(color: ln), borderRadius: pw.BorderRadius.circular(8)),
        child: pw.Row(children: [
          stat('${mm.p}', 'Present', PdfColor.fromHex('#16A34A')),
          stat('${mm.h}', 'Half day', PdfColor.fromHex('#D97706')),
          stat('${mm.a}', 'Absent', PdfColor.fromHex('#DC2626')),
          stat(trimNum(mm.p + mm.h / 2), 'Worked days', nv),
        ]),
      ),
      pw.SizedBox(height: 8),
      pw.Wrap(children: days),
      pw.SizedBox(height: 16),
      pw.Text('Payment summary', style: t(13, fo: bd, c: nv)),
      pw.SizedBox(height: 4),
      row('One day salary', inr0(mm.perDay.roundToDouble())),
      row('Earned this month', inr0(mm.earned)),
      row('Advance taken', '- ${inr0(mm.adv)}', c: PdfColor.fromHex('#B45309')),
      if (mm.cut > 0) row('Borrow cut', '- ${inr0(mm.cut)}', c: PdfColor.fromHex('#DC2626')),
      row('Salary paid', '- ${inr0(mm.paid)}', c: PdfColor.fromHex('#15803D')),
      row('Remaining to pay', inr0(max(0, mm.left)), c: nv, big: true),
      if (w.loanLeft > 0) row('Borrow remaining', inr0(w.loanLeft), c: PdfColor.fromHex('#DC2626')),
      pw.Spacer(),
      pw.Row(children: [
        pw.Text('Maniraj Flex Printing, Kavali', style: t(9, c: g7)),
        pw.Spacer(),
        pw.Text('Generated ${fmtD(todayStr())}', style: t(9, c: g7)),
      ]),
    ]),
  ));
  final bytes = await doc.save();
  final n = 'Maniraj Staff ${w.name} $title'.replaceAll(RegExp(r'[^A-Za-z0-9 ._-]'), '').trim();
  await Share.shareXFiles([XFile.fromData(bytes, name: '$n.pdf', mimeType: 'application/pdf')],
      text: '${w.name} · Staff report · $title');
}

const _wkFull = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
const _mShort = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

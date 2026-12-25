import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:image/image.dart' as img;
import 'package:flutter_litert/flutter_litert.dart';

import 'ui.dart';

/// One camera picture (NV21) read as if the phone had turned it upright.
class CamFrame {
  final Uint8List b;
  final int w, h, rot;
  CamFrame(this.b, this.w, this.h, this.rot);
  int get uw => rot % 180 == 0 ? w : h;
  int get uh => rot % 180 == 0 ? h : w;

  static CamFrame? from(CameraImage c, int rot) {
    final w = c.width, h = c.height, out = Uint8List(w * h * 3 ~/ 2);
    if (c.planes.length == 1) {
      final p = c.planes[0].bytes, s = max(w, c.planes[0].bytesPerRow);
      if (p.length < s * (h * 3 ~/ 2 - 1) + w) {
        if (p.length < out.length) return null;
        out.setRange(0, out.length, p);
        return CamFrame(out, w, h, rot);
      }
      for (var y = 0; y < h * 3 ~/ 2; y++) {
        out.setRange(y * w, y * w + w, p, y * s);
      }
      return CamFrame(out, w, h, rot);
    }
    if (c.planes.length < 3) return null;
    final y = c.planes[0], u = c.planes[1], v = c.planes[2];
    for (var r = 0; r < h; r++) {
      out.setRange(r * w, r * w + w, y.bytes, r * y.bytesPerRow);
    }
    var o = w * h;
    final us = u.bytesPerPixel ?? 1, vs = v.bytesPerPixel ?? 1;
    for (var r = 0; r < h ~/ 2; r++) {
      for (var x = 0; x < w ~/ 2; x++) {
        out[o++] = v.bytes[min(v.bytes.length - 1, r * v.bytesPerRow + x * vs)];
        out[o++] = u.bytes[min(u.bytes.length - 1, r * u.bytesPerRow + x * us)];
      }
    }
    return CamFrame(out, w, h, rot);
  }

  /// Red, green, blue at an upright place, added to [to] (four neighbours mixed for the brightness).
  void add(double ux, double uy, List<double> to) {
    double rx, ry;
    switch (rot) {
      case 90:
        rx = uy;
        ry = h - 1 - ux;
      case 180:
        rx = w - 1 - ux;
        ry = h - 1 - uy;
      case 270:
        rx = w - 1 - uy;
        ry = ux;
      default:
        rx = ux;
        ry = uy;
    }
    rx = rx.clamp(0.0, w - 1.001);
    ry = ry.clamp(0.0, h - 1.001);
    final x = rx.floor(), y = ry.floor(), fx = rx - x, fy = ry - y, i = y * w + x;
    final l = (b[i] * (1 - fx) + b[i + 1] * fx) * (1 - fy) + (b[i + w] * (1 - fx) + b[i + w + 1] * fx) * fy;
    final c = w * h + (y ~/ 2) * w + (x & ~1);
    final cr = b[c] - 128.0, cb = b[c + 1] - 128.0;
    to[0] += (l + 1.402 * cr).clamp(0.0, 255.0);
    to[1] += (l - .344136 * cb - .714136 * cr).clamp(0.0, 255.0);
    to[2] += (l + 1.772 * cb).clamp(0.0, 255.0);
  }

  Uint8List jpg(Rect r, int ow, int oh) {
    final o = img.Image(width: ow, height: oh), t = [0.0, 0.0, 0.0];
    for (var y = 0; y < oh; y++) {
      for (var x = 0; x < ow; x++) {
        t[0] = t[1] = t[2] = 0;
        add(r.left + (x + .5) * r.width / ow, r.top + (y + .5) * r.height / oh, t);
        o.setPixelRgb(x, y, t[0].round(), t[1].round(), t[2].round());
      }
    }
    return Uint8List.fromList(img.encodeJpg(o, quality: 88));
  }
}

/// Turns a face into 128 numbers; the same person gives nearly the same numbers.
class FaceNet {
  static Interpreter? _net;
  static Future<void> load() async =>
      _net ??= await Interpreter.fromAsset('assets/face/face.tflite', options: InterpreterOptions()..threads = 2);

  // where the eyes and the mouth corners go in the 112 x 112 picture
  static const _to = [Offset(38.2946, 51.6963), Offset(73.5318, 51.5014), Offset(41.5493, 92.3655), Offset(70.7299, 92.2041)];

  static List<Offset>? marks(Face f) {
    Offset? at(FaceLandmarkType t) {
      final p = f.landmarks[t]?.position;
      return p == null ? null : Offset(p.x.toDouble(), p.y.toDouble());
    }

    final a = at(FaceLandmarkType.leftEye), b = at(FaceLandmarkType.rightEye);
    final c = at(FaceLandmarkType.leftMouth), d = at(FaceLandmarkType.rightMouth);
    if (a == null || b == null || c == null || d == null) return null;
    return [a.dx < b.dx ? a : b, a.dx < b.dx ? b : a, c.dx < d.dx ? c : d, c.dx < d.dx ? d : c];
  }

  static List<double> of(CamFrame f, List<Offset> p) {
    // the turn, size and shift that bring the picture's place (x, y) to the camera's place
    var mt = Offset.zero, mp = Offset.zero;
    for (var i = 0; i < 4; i++) {
      mt += _to[i] / 4;
      mp += p[i] / 4;
    }
    var v = 0.0, a = 0.0, b = 0.0;
    for (var i = 0; i < 4; i++) {
      final s = _to[i] - mt, d = p[i] - mp;
      v += s.dx * s.dx + s.dy * s.dy;
      a += s.dx * d.dx + s.dy * d.dy;
      b += s.dx * d.dy - s.dy * d.dx;
    }
    a /= v;
    b /= v;
    final px = List.generate(112, (_) => List.generate(112, (_) => [0.0, 0.0, 0.0]));
    for (var y = 0; y < 112; y++) {
      for (var x = 0; x < 112; x++) {
        final t = px[y][x];
        for (final o in const [Offset(-.25, -.25), Offset(.25, -.25), Offset(-.25, .25), Offset(.25, .25)]) {
          final sx = x + o.dx - mt.dx, sy = y + o.dy - mt.dy;
          f.add(a * sx - b * sy + mp.dx, b * sx + a * sy + mp.dy, t);
        }
        for (var k = 0; k < 3; k++) {
          t[k] = (t[k] / 4 - 127.5) / 128;
        }
      }
    }
    final one = _run(px), two = _run([for (final r in px) r.reversed.toList()]);
    return unit([for (var i = 0; i < 128; i++) one[i] + two[i]]);
  }

  static List<double> _run(List<List<List<double>>> px) {
    final out = [List<double>.filled(128, 0)];
    _net!.run([px], out);
    return unit(out[0]);
  }

  static List<double> unit(List<double> v) {
    final n = sqrt(v.fold<double>(0, (s, x) => s + x * x));
    return [for (final x in v) x / (n < 1e-9 ? 1 : n)];
  }

  static double like(List<double> a, List<double> b) {
    var s = 0.0;
    for (var i = 0; i < a.length; i++) {
      s += a[i] * b[i];
    }
    return s;
  }
}

class FaceShots {
  final List<List<double>> emb;
  final List<Uint8List> photos;
  FaceShots(this.emb, this.photos);
}

/// Round face scan. Registering takes the front and both sides; otherwise one clear look and a blink.
class FaceScanPage extends StatefulWidget {
  final bool register;
  final String title, name;
  const FaceScanPage({super.key, required this.register, required this.title, this.name = ''});
  @override
  State<FaceScanPage> createState() => _FaceScanPageState();
}

class _FaceScanPageState extends State<FaceScanPage> with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  late final AnimationController sweep = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500))..repeat();
  bool ok = false; // the scan is complete
  CameraController? cam;
  final det = FaceDetector(
      options: FaceDetectorOptions(
          enableClassification: true, enableLandmarks: true, minFaceSize: .25, performanceMode: FaceDetectorMode.fast));
  bool busy = false, done = false;
  String? problem;
  String say = 'Look here';
  double part = 0; // how much of the ring is green
  int step = 0;
  double side = 0;
  Timer? _late;
  final emb = <List<double>>[];
  final photos = <Uint8List>[];
  List<double>? sum;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _open();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.paused && cam != null && mounted && !done) {
      done = true;
      Navigator.pop(context);
    }
  }

  Future<void> _open() async {
    try {
      final net = FaceNet.load(); // while the camera opens
      final all = await availableCameras();
      final c = all.firstWhere((x) => x.lensDirection == CameraLensDirection.front, orElse: () => all.first);
      final k = CameraController(c, ResolutionPreset.medium, enableAudio: false, imageFormatGroup: ImageFormatGroup.nv21);
      await k.initialize();
      if (!mounted) {
        await k.dispose();
        return;
      }
      setState(() => cam = k);
      await net;
      await k.startImageStream((x) => _see(x, c.sensorOrientation));
    } on CameraException catch (e) {
      if (mounted) {
        setState(() => problem = e.code.toLowerCase().contains('denied')
            ? 'Camera is not allowed. Allow it in the phone settings for this app.'
            : 'Camera did not open. Close other camera apps and try again.');
      }
    } catch (_) {
      if (mounted) setState(() => problem = 'Face scan did not open on this phone.');
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    done = true;
    _late?.cancel();
    sweep.dispose();
    cam?.dispose();
    det.close();
    super.dispose();
  }

  void _tell(String s, double p) {
    if (!mounted || (say == s && part == p)) return;
    if (p > part) HapticFeedback.selectionClick();
    setState(() {
      say = s;
      part = p;
    });
  }

  Future<void> _see(CameraImage c, int rot) async {
    if (busy || done) return;
    busy = true;
    try {
      final f = CamFrame.from(c, rot);
      if (f == null) return;
      final faces = await det.processImage(InputImage.fromBytes(
        bytes: f.b,
        metadata: InputImageMetadata(
          size: Size(f.w.toDouble(), f.h.toDouble()),
          rotation: InputImageRotationValue.fromRawValue(rot) ?? InputImageRotation.rotation0deg,
          format: InputImageFormat.nv21,
          bytesPerRow: f.w,
        ),
      ));
      if (!mounted || done) return;
      final base = widget.register ? step / 3 : 0.0;
      if (faces.isEmpty) return _lost('Look here', base);
      if (faces.length > 1) return _lost('Only one person, please', base);
      final face = faces.first, box = face.boundingBox, mk = FaceNet.marks(face);
      if (box.width < f.uw * .24) return _lost('Come a little closer', base);
      final mid = box.center;
      if ((mid.dx / f.uw - .5).abs() > .28 || (mid.dy / f.uh - .5).abs() > .28) return _lost('Keep your face in the middle', base);
      if (mk == null) return _lost('Show your full face', base);
      if (_dark(f, box)) return _lost('Come to the light', base);
      final yaw = face.headEulerAngleY ?? 0, roll = face.headEulerAngleZ ?? 0;
      if (roll.abs() > 28) return _lost('Keep your head straight', base);
      widget.register ? _registerStep(f, face, mk, yaw) : _checkStep(f, face, mk, yaw);
    } catch (_) {
      // one bad picture; the next one is tried
    } finally {
      busy = false;
    }
  }

  void _lost(String s, double p) {
    if (!widget.register) {
      sum = null;
      openMost = 0;
      openLeast = 1;
      yawMin = 90;
      yawMax = -90;
      _late?.cancel();
      _late = null;
    }
    _tell(s, p);
  }

  static const _reg = ['Look here', 'Turn a little to one side', 'Now the other side'];

  /// One clear picture of each side is enough; it is taken by itself the moment the face is there.
  void _registerStep(CamFrame f, Face face, List<Offset> mk, double yaw) {
    final open = min(face.leftEyeOpenProbability ?? 1, face.rightEyeOpenProbability ?? 1) > .35;
    final fits = switch (step) {
      0 => yaw.abs() < 13 && open,
      1 => yaw.abs() > 10 && yaw.abs() < 45,
      _ => yaw.abs() > 10 && yaw.abs() < 45 && yaw.sign != side,
    };
    if (!fits) return _tell(_reg[step], step / 3);
    final e = FaceNet.of(f, mk);
    if (step > 0 && FaceNet.like(emb[0], e) < .3) return _tell('Not clear. Come to the light', step / 3);
    if (step == 1) side = yaw.sign;
    emb.add(e);
    photos.add(_photo(f, face.boundingBox));
    step++;
    if (step == 3) {
      _finish();
      return;
    }
    _tell(_reg[step], step / 3);
  }

  double openMost = 0, openLeast = 1, yawMin = 90, yawMax = -90;

  /// The face is read at once. Meanwhile any small movement (a blink or the head turning a little) shows it is a person.
  void _checkStep(CamFrame f, Face face, List<Offset> mk, double yaw) {
    final eyes = ((face.leftEyeOpenProbability ?? 1) + (face.rightEyeOpenProbability ?? 1)) / 2;
    openMost = max(openMost, eyes);
    openLeast = min(openLeast, eyes);
    yawMin = min(yawMin, yaw);
    yawMax = max(yawMax, yaw);
    if (sum == null) {
      if (yaw.abs() > 20 || eyes < .4) return _tell('Look here', 0);
      sum = FaceNet.of(f, mk);
      _tell('Blink', .6);
      return;
    }
    if (openMost - openLeast > .4 || yawMax - yawMin > 8) {
      if (eyes < .4 || yaw.abs() > 25) return; // the next open-eyed picture is the second look
      final e = FaceNet.of(f, mk);
      if (FaceNet.like(sum!, e) < .45) return _lost('Look here', 0); // somebody else came in
      emb.add(FaceNet.unit([for (var i = 0; i < 128; i++) sum![i] + e[i]]));
      _finish();
      return;
    }
    _late ??= Timer(const Duration(milliseconds: 2500), () => _tell('Turn your head a little', .75));
  }

  /// Is there enough light on the face?
  static bool _dark(CamFrame f, Rect b) {
    final t = [0.0, 0.0, 0.0];
    for (var i = 0; i < 64; i++) {
      f.add(b.left + b.width * (.25 + (i % 8) / 14), b.top + b.height * (.25 + (i ~/ 8) / 14), t);
    }
    return (t[0] + t[1] + t[2]) / 192 < 38;
  }

  Uint8List _photo(CamFrame f, Rect b) {
    final h = min(f.uh.toDouble(), b.height * 1.75), w = min(f.uw.toDouble(), h * .8);
    final x = (b.center.dx - w / 2).clamp(0.0, f.uw - w), y = (b.center.dy - b.height * .06 - h / 2).clamp(0.0, f.uh - h);
    return f.jpg(Rect.fromLTWH(x, y, w, h), 400, 500);
  }

  Future<void> _finish() async {
    if (done) return;
    done = true;
    _late?.cancel();
    HapticFeedback.mediumImpact();
    sweep.stop();
    setState(() {
      ok = true;
      say = 'Done';
      part = 1;
    });
    try {
      await cam?.stopImageStream();
    } catch (_) {}
    await Future.delayed(const Duration(milliseconds: 550));
    if (mounted) Navigator.pop(context, FaceShots(emb, photos));
  }

  @override
  Widget build(BuildContext context) {
    final k = cam, size = min(MediaQuery.of(context).size.width - 70, 310.0);
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: whiteBar(context, widget.title),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 18, 24, 24),
          child: Column(children: [
            if (widget.name.isNotEmpty) Text(widget.name, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: C.ink)),
            const Spacer(),
            SizedBox(
              width: size,
              height: size,
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: part),
                duration: const Duration(milliseconds: 420),
                curve: Curves.easeOutCubic,
                builder: (_, p, child) => AnimatedBuilder(
                  animation: sweep,
                  builder: (_, __) => CustomPaint(painter: _RingPainter(p, ok || k == null ? null : sweep.value), child: child),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Stack(fit: StackFit.expand, children: [
                  ClipOval(
                    child: ColoredBox(
                      color: const Color(0xFFE8EFFC),
                      child: k == null || !k.value.isInitialized
                          ? Center(
                              child: problem == null
                                  ? const CircularProgressIndicator(color: C.nv)
                                  : const Icon(Icons.no_photography_outlined, size: 52, color: C.nv))
                          : FittedBox(
                              fit: BoxFit.cover,
                              child: SizedBox(
                                width: k.value.previewSize?.height ?? 480,
                                height: k.value.previewSize?.width ?? 640,
                                child: CameraPreview(k),
                              ),
                            ),
                    ),
                  ),
                  if (ok)
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: 1),
                      duration: const Duration(milliseconds: 380),
                      curve: Curves.easeOutBack,
                      builder: (_, v, child) => Opacity(opacity: v.clamp(0.0, 1.0), child: Transform.scale(scale: .7 + .3 * v, child: child)),
                      child: Container(
                        decoration: const BoxDecoration(color: Color(0xE60E8439), shape: BoxShape.circle),
                        child: const Icon(Icons.check_rounded, size: 120, color: Colors.white),
                      ),
                    ),
                  ]),
                ),
              ),
            ),
            const SizedBox(height: 30),
            SizedBox(
              height: 60,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                child: Text(problem ?? say,
                    key: ValueKey(problem ?? say),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: problem == null ? 20 : 16, height: 1.35, fontWeight: FontWeight.w600, color: ok ? kGreen : C.ink)),
              ),
            ),
            const Spacer(flex: 2),
            if (widget.register)
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                for (var i = 0; i < 3; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 9),
                    child: Column(children: [
                      Container(
                        width: 66,
                        height: 66,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: const Color(0xFFF1F5FC),
                          border: Border.all(color: i < photos.length ? kGreen : const Color(0xFFD5DEEC), width: 2),
                          image: i < photos.length ? DecorationImage(image: MemoryImage(photos[i]), fit: BoxFit.cover) : null,
                        ),
                        child: i < photos.length ? null : const Icon(Icons.photo_camera_outlined, size: 23, color: Color(0xFF64748B)),
                      ),
                      const SizedBox(height: 7),
                      Text(const ['Front', 'One side', 'Other side'][i], style: const TextStyle(fontSize: 12.5, color: C.ink)),
                    ]),
                  ),
              ]),
          ]),
        ),
      ),
    );
  }
}

const kGreen = Color(0xFF0E8439);

class _RingPainter extends CustomPainter {
  final double part;
  final double? sweep; // a light that goes round while the face is being looked for
  _RingPainter(this.part, this.sweep);
  @override
  void paint(Canvas c, Size s) {
    final m = s.center(Offset.zero), r = s.width / 2;
    c.drawCircle(m + const Offset(0, 4), r - 3, Paint()
      ..color = const Color(0x1C0B2A6B)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7));
    c.drawCircle(m, r, Paint()..color = const Color(0xFFFBFCFF));
    final box = Rect.fromCircle(center: m, radius: r - 14);
    Paint line(double w) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = w;
    c.drawCircle(m, r - 14, line(6)..color = const Color(0xFFE6ECF6));
    final turn = sweep;
    if (turn != null) {
      // a soft blue tail that goes round and round
      c.save();
      c.translate(m.dx, m.dy);
      c.rotate(turn * 2 * pi);
      final o = Rect.fromCircle(center: Offset.zero, radius: r - 14);
      c.drawArc(o, -2.2, 2.2, false, line(6)
        ..shader = const SweepGradient(
                startAngle: 0, endAngle: 2.2, transform: GradientRotation(-2.2), colors: [Color(0x000B2A6B), Color(0xFF2F63D8)])
            .createShader(o));
      c.drawCircle(Offset(r - 14, 0), 5, Paint()..color = const Color(0xFF2F63D8));
      c.restore();
    }
    if (part > 0) c.drawArc(box, -pi / 2, 2 * pi * part, false, line(6)..color = kGreen);
  }

  @override
  bool shouldRepaint(_RingPainter o) => o.part != part || o.sweep != sweep;
}

/// A white page's top: a round back button and the title in the middle.
PreferredSizeWidget whiteBar(BuildContext context, String t, {bool back = true, List<Widget>? actions}) => AppBar(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      elevation: 0,
      centerTitle: true,
      automaticallyImplyLeading: false,
      leading: back
          ? IconButton(onPressed: () => Navigator.maybePop(context), icon: const Icon(Icons.arrow_back_rounded, color: C.nv))
          : null,
      actions: actions,
      title: Text(t, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: C.ink)),
      systemOverlayStyle: darkIcons,
    );

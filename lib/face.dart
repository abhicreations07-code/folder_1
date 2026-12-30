import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:image/image.dart' as img;

import 'litert_io.dart' if (dart.library.js_interop) 'litert_web.dart';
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
  final Map? found; // whose face it is, when it was asked for
  final Object? err; // why it was not found
  FaceShots(this.emb, this.photos, [this.found, this.err]);

  /// The clearest picture for the result page: only shown, never kept.
  Uint8List? get pic => photos.isEmpty ? null : photos.first;
}

/// Round face scan. Registering is one look from the front; otherwise one clear look and a blink.
class FaceScanPage extends StatefulWidget {
  final bool register;
  final String title, name;
  @visibleForTesting
  final Uint8List? shown; // a page test has no camera: the finished page with this photo
  /// Asks whose face it is while the scan still goes on, so that the name is there at once.
  final Future<Map> Function(List<double>)? find;
  @visibleForTesting
  final bool looking;
  const FaceScanPage({super.key, required this.register, required this.title, this.name = '', this.shown, this.find, this.looking = false});
  @override
  State<FaceScanPage> createState() => _FaceScanPageState();
}

class _FaceScanPageState extends State<FaceScanPage> with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  late final AnimationController sweep = AnimationController(vsync: this, duration: const Duration(milliseconds: 1700))..repeat();
  bool ok = false; // the scan is complete
  CameraController? cam;
  final det = FaceDetector(
      options: FaceDetectorOptions(
          enableClassification: true, enableLandmarks: true, minFaceSize: .25, performanceMode: FaceDetectorMode.fast));
  bool busy = false, done = false;
  String? problem;
  String say = 'Look at the camera';
  double part = 0; // how much of the ring is green
  int step = 0, bad = 0; // [bad]: pictures in a row that could not be read
  final seen = Stopwatch(), none = Stopwatch(); // since a face is there; since there is none
  final held = Stopwatch(); // how long the face was looked at: the light goes round for six seconds, then it is taken
  static const _long = 6000;
  int odd = 0; // pictures in a row that look like somebody else
  int read = 0; // how often the face was read during that time
  bool moved = false;
  Timer? _late;
  final emb = <List<double>>[];
  final photos = <Uint8List>[];
  List<double>? sum;
  Future<(Map?, Object?)>? asked;
  String who = '';

  Future<(Map?, Object?)> _ask(List<double> e) async {
    try {
      final Map m = await widget.find!(e);
      return (m, null);
    } catch (x) {
      return (null, x);
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.shown != null) {
      if (widget.looking) return;
      photos.add(widget.shown!);
      ok = done = true;
      say = 'Done';
      who = widget.find == null ? '' : widget.name;
      part = 1;
      return;
    }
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
    if (kIsWeb) return setState(() => problem = 'The face is scanned on the phone.');
    try {
      final net = FaceNet.load(); // while the camera opens
      final all = await availableCameras();
      final c = all.firstWhere((x) => x.lensDirection == CameraLensDirection.front, orElse: () => all.first);
      final k = CameraController(c, ResolutionPreset.high, enableAudio: false, imageFormatGroup: ImageFormatGroup.nv21);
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
    det.close().catchError((_) {});
    super.dispose();
  }

  void _tell(String s, double p) {
    if (!mounted || (say == s && part == p)) return;
    if (s != say) HapticFeedback.selectionClick();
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
      bad = 0;
      final base = min(.97, held.elapsedMilliseconds / _long);
      if (faces.isEmpty) {
        seen
          ..stop()
          ..reset();
        none.start();
        return _lost(none.elapsedMilliseconds > 5000 ? 'Hold the phone in front of your face' : 'Look at the camera', base);
      }
      none
        ..stop()
        ..reset();
      seen.start();
      if (faces.length > 1) return _lost('Only one person at a time', base);
      final face = faces.first, box = face.boundingBox, mk = FaceNet.marks(face);
      if (box.width < f.uw * .24) return _lost('Come a little closer', base);
      final mid = box.center;
      if ((mid.dx / f.uw - .5).abs() > .28 || (mid.dy / f.uh - .5).abs() > .28) return _lost('Keep your face in the middle', base);
      if (mk == null) return _lost('Show your full face', base);
      if (_dark(f, box)) return _lost('Come to the light', base);
      final yaw = face.headEulerAngleY ?? 0, roll = face.headEulerAngleZ ?? 0;
      if (roll.abs() > 28) return _lost('Keep your head straight', base);
      widget.register ? _registerStep(f, face, mk, yaw) : _checkStep(f, face, mk, yaw);
    } catch (e) {
      // one bad picture; the next one is tried. If none can be read, say so instead of waiting for ever.
      if (++bad == 20 && mounted && !done) {
        final t = '$e'.replaceAll('\n', ' ');
        setState(() => problem = 'Face scan does not work on this phone.\n${t.substring(0, min(90, t.length))}');
      }
    } finally {
      busy = false;
    }
  }

  final gone = Stopwatch();

  // the clearest look of the last seconds: this one is kept, not the one that happens to be there when the time is over
  double _bestScore = -1;
  Uint8List? _bestPhoto;
  List<double>? _bestEmb;

  void _best(CamFrame f, Face face, [List<Offset>? mk]) {
    final v = _sharp(f, face.boundingBox);
    if (v <= _bestScore * 1.04) return;
    _bestScore = v;
    _bestPhoto = _photo(f, face.boundingBox);
    if (mk != null) _bestEmb = FaceNet.of(f, mk);
  }

  void _bestDone() {
    _bestScore = -1;
    _bestPhoto = null;
    _bestEmb = null;
  }

  /// How sharp the eyes, nose and mouth are: a moved or blurred picture has weak edges.
  static double _sharp(CamFrame f, Rect b) {
    const n = 44;
    final g = List.filled(n * n, 0.0), t = [0.0, 0.0, 0.0];
    final x0 = b.left + b.width * .2, y0 = b.top + b.height * .22, dx = b.width * .6 / n, dy = b.height * .62 / n;
    for (var i = 0; i < n * n; i++) {
      t[0] = t[1] = t[2] = 0;
      f.add(x0 + (i % n) * dx, y0 + (i ~/ n) * dy, t);
      g[i] = t[0] * .3 + t[1] * .59 + t[2] * .11;
    }
    var sum = 0.0;
    for (var y = 1; y < n - 1; y++) {
      for (var x = 1; x < n - 1; x++) {
        final i = y * n + x, l = 4 * g[i] - g[i - 1] - g[i + 1] - g[i - n] - g[i + n];
        sum += l * l;
      }
    }
    return sum;
  }

  /// The face went away. For a moment that only pauses the ten seconds; longer, or [other] person, and it begins again.
  void _lost(String s, double p, [bool other = false]) {
    held.stop();
    gone.start();
    if (!widget.register && (other || gone.elapsedMilliseconds > 1500)) {
      held.reset();
      moved = false;
      read = odd = 0;
      asked = null;
      _bestDone();
      sum = null;
      openMost = 0;
      openLeast = 1;
      yawMin = 90;
      yawMax = -90;
      _late?.cancel();
      _late = null;
      turnNow = false;
    }
    _tell(s, p);
  }

  /// One look from the front is enough: three pictures in a moment, taken by themselves.
  /// Spectacles often make the eyes look closed, so closed eyes hold it back only for a second.
  void _registerStep(CamFrame f, Face face, List<Offset> mk, double yaw) {
    final shut = max(face.leftEyeOpenProbability ?? 1, face.rightEyeOpenProbability ?? 1) < .25;
    double p() => min(.97, held.elapsedMilliseconds / _long);
    if (yaw.abs() > 18) {
      held.stop();
      return _tell('Look straight', p());
    }
    held.start();
    gone
      ..stop()
      ..reset();
    // one picture in every round, so that the last ones are calm and clear
    if (!shut) _best(f, face, mk);
    if (held.elapsedMilliseconds < _long * (step + 1) / 3 - 150) return _tell(_guide, p());
    if (_bestPhoto == null && held.elapsedMilliseconds < _long * (step + 1) / 3 + 900) return _tell('Open your eyes', p());
    if (_bestPhoto == null) _best(f, face, mk); // spectacles can make open eyes look closed
    final e = _bestEmb!, photo = _bestPhoto!;
    _score.add(_bestScore);
    _bestDone();
    if (step > 0 && FaceNet.like(emb[0], e) < .6) {
      // the first one was not clear, or somebody else came in: begin again
      emb.clear();
      photos.clear();
      _score.clear();
      step = 0;
      held.reset();
      return _tell('Look at the camera', 0);
    }
    emb.add(e);
    photos.add(photo);
    step++;
    if (step == 3) {
      // the clearest of the three stands first: it is the one that is shown everywhere
      var k = 0;
      for (var i = 1; i < 3; i++) {
        if (_score[i] > _score[k]) k = i;
      }
      photos.insert(0, photos.removeAt(k));
      emb.insert(0, emb.removeAt(k));
      _finish();
      return;
    }
    _tell(_guide, p());
  }

  /// What to do now, in each of the three rounds of a registration.
  String get _guide => const ['Look straight', 'Blink your eyes', 'Hold still'][min(step, 2)];

  final _score = <double>[];
  double openMost = 0, openLeast = 1, yawMin = 90, yawMax = -90;

  /// The face is read at once. Meanwhile any small movement (a blink or the head turning a little) shows it is a person.
  void _checkStep(CamFrame f, Face face, List<Offset> mk, double yaw) {
    final eyes = ((face.leftEyeOpenProbability ?? 1) + (face.rightEyeOpenProbability ?? 1)) / 2;
    openMost = max(openMost, eyes);
    openLeast = min(openLeast, eyes);
    yawMin = min(yawMin, yaw);
    yawMax = max(yawMax, yaw);
    held.start();
    gone
      ..stop()
      ..reset();
    final p = min(.97, held.elapsedMilliseconds / _long);
    if (sum == null) {
      if (yaw.abs() > 20 || (eyes < .4 && seen.elapsedMilliseconds < 1200)) return _tell('Look at the camera', p * .3);
      sum = FaceNet.of(f, mk);
      read = 1;
      return _tell('Blink once', p);
    }
    // Read again every two seconds: many readings together know a person far better than one.
    if (read < 5 && held.elapsedMilliseconds > read * 1100 && yaw.abs() < 16 && !(eyes < .5 && openMost > .55)) {
      final e = FaceNet.of(f, mk);
      if (FaceNet.like(sum!, e) < .5) {
        // one poor picture is only left out; three in a row are another person
        return ++odd > 2 ? _lost('Look at the camera', 0, true) : _tell('Scanning', p);
      }
      odd = 0;
      sum = FaceNet.unit([for (var i = 0; i < 128; i++) sum![i] * read + e[i]]);
      read++;
      if (read == 5 && widget.find != null) asked = _ask(sum!); // the name is there when the ten seconds are over
    }
    // a real blink, or a real turn of the head when it was asked for: a picture held in front of the camera has neither
    if (!moved && (openMost > .6 && openMost - openLeast > .5 || turnNow && yawMax - yawMin > 15)) {
      moved = true;
      _late?.cancel();
    }
    if (moved) {
      if (held.elapsedMilliseconds > _long * .4 && yaw.abs() < 14 && (eyes > .5 || openMost < .55)) _best(f, face);
      // the light finishes its rounds; then a calm picture with open eyes, looking at the camera
      if (held.elapsedMilliseconds < _long) return _tell('Scanning', p);
      if (widget.find != null) asked ??= _ask(sum!);
      if (held.elapsedMilliseconds < _long + 2500 && ((eyes < .5 && openMost > .55) || yaw.abs() > 14)) return _tell('Look at the camera', p);
      if (yaw.abs() > 25) return;
      final e = FaceNet.of(f, mk);
      if (FaceNet.like(sum!, e) < .5) return ++odd > 2 ? _lost('Look at the camera', 0, true) : null;
      emb.add(FaceNet.unit([for (var i = 0; i < 128; i++) sum![i] * read + e[i]]));
      photos.add(_bestPhoto ?? _photo(f, face.boundingBox)); // only shown on this page
      _finish();
      return;
    }
    _late ??= Timer(const Duration(milliseconds: 2200), () => turnNow = true);
    _tell(turnNow ? 'Turn your head a little' : 'Blink once', min(p, .85));
  }

  bool turnNow = false;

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
    return f.jpg(Rect.fromLTWH(x, y, w, h), 480, 600);
  }

  Future<void> _finish() async {
    if (done) return;
    done = true;
    _late?.cancel();
    if (!widget.register && widget.find == null) {
      // whose face it is gets checked after this page: no tick before that
      cam?.stopImageStream().catchError((_) {});
      return Navigator.pop(context, FaceShots(emb, photos));
    }
    try {
      cam?.stopImageStream().catchError((_) {});
    } catch (_) {}
    Map? found;
    if (asked != null) {
      setState(() => say = 'Verifying'); // the photo is shown already, the light goes round until the name is known
      final (m, e) = await asked!;
      if (!mounted) return;
      if (m == null) return Navigator.pop(context, FaceShots(emb, photos, null, e));
      found = m;
      who = '${m['name'] ?? ''}';
    }
    HapticFeedback.mediumImpact();
    sweep.stop();
    setState(() {
      ok = true;
      say = 'Done';
      part = 1;
    });
    await Future.delayed(const Duration(milliseconds: 1600)); // the photo and the tick can be seen
    if (mounted) Navigator.pop(context, FaceShots(emb, photos, found));
  }

  /// Daily attendance: the camera fills the screen, a frame round the face, and who it is on the card below.
  Widget _wide(BuildContext context) {
    final k = cam, q = MediaQuery.of(context), side = min(min(q.size.width - 26, 420.0), max(200.0, q.size.height - q.padding.vertical - 330)), now = DateTime.now();
    final h = now.hour % 12 == 0 ? 12 : now.hour % 12, time = '$h:${now.minute.toString().padLeft(2, '0')} ${now.hour < 12 ? 'AM' : 'PM'}';
    final found = done, name = who.isNotEmpty ? who : widget.name;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: darkIcons,
      child: Scaffold(
        backgroundColor: Colors.white,
        body: Stack(fit: StackFit.expand, children: [
          Column(children: [
            SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(6, 6, 6, 0),
                child: Row(children: [
                  IconButton(onPressed: () => Navigator.maybePop(context), icon: const Icon(Icons.arrow_back_rounded, color: C.nv)),
                  Expanded(
                      child: Text(widget.title,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700, letterSpacing: -.2, color: C.ink))),
                  const SizedBox(width: 48),
                ]),
              ),
            ),
            const Spacer(flex: 3),
            Text(time,
                style: const TextStyle(fontSize: 46, height: 1.15, fontWeight: FontWeight.w700, letterSpacing: -1.4, color: Color(0xFF0F172A))),
            const Spacer(flex: 3),
            SizedBox(
              child: Center(
                child: SizedBox(
                  width: side,
                  height: side,
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(end: part),
                    duration: const Duration(milliseconds: 420),
                    curve: Curves.easeOutCubic,
                    builder: (_, p, child) => AnimatedBuilder(
                      animation: sweep,
                      builder: (_, __) => CustomPaint(painter: _RingPainter(p, ok || k == null ? null : sweep.value, true), child: child),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(29),
                      child: Stack(fit: StackFit.expand, children: [
                        ClipOval(
                          child: ColoredBox(
                            color: const Color(0xFFE8EFFC),
                            child: k == null || !k.value.isInitialized
                                ? Center(
                                    child: problem == null
                                        ? const CircularProgressIndicator(color: C.nv)
                                        : const Icon(Icons.no_photography_outlined, size: 60, color: C.nv))
                                : FittedBox(
                                    fit: BoxFit.cover,
                                    child: SizedBox(
                                        width: k.value.previewSize?.height ?? 720,
                                        height: k.value.previewSize?.width ?? 1280,
                                        child: CameraPreview(k)),
                                  ),
                          ),
                        ),
                        // the photo that was taken stays, with the tick beside it
                        if (widget.shown != null || found && photos.isNotEmpty)
                          ClipOval(
                              child: Transform.flip(
                                  flipX: true, child: Image.memory(widget.shown ?? photos.first, fit: BoxFit.cover, gaplessPlayback: true))),
                        if (ok)
                          Align(
                            alignment: const Alignment(.94, .8),
                            child: TweenAnimationBuilder<double>(
                              tween: Tween(begin: 0, end: 1),
                              duration: const Duration(milliseconds: 420),
                              curve: Curves.easeOutBack,
                              builder: (_, v, child) => Transform.scale(scale: v, child: child),
                              child: Container(
                                width: 78,
                                height: 78,
                                decoration: BoxDecoration(
                                    color: kGreen, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 5)),
                                child: const Icon(Icons.check_rounded, size: 46, color: Colors.white),
                              ),
                            ),
                          ),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
            const Spacer(flex: 3),
            SizedBox(
              height: 112,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 280),
                child: Padding(
                  key: ValueKey('$ok$say$problem'),
                  padding: const EdgeInsets.symmetric(horizontal: 26),
                  child: Column(children: [
                    Text(problem ?? (ok && name.isNotEmpty ? name : say),
                        maxLines: problem == null ? 1 : 4,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontSize: problem != null ? 16 : ok ? 31 : 23,
                            height: 1.3,
                            fontWeight: FontWeight.w700,
                            letterSpacing: problem == null ? -.5 : 0,
                            color: C.ink)),
                    if (problem == null) const SizedBox(height: 8),
                    if (ok)
                      Container(
                        padding: const EdgeInsets.fromLTRB(13, 7, 17, 7),
                        decoration: BoxDecoration(color: const Color(0xFFE7F6EC), borderRadius: BorderRadius.circular(30)),
                        child: const Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(Icons.verified_rounded, size: 21, color: kGreen),
                          SizedBox(width: 7),
                          Text('Face verified', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: kGreen)),
                        ]),
                      )
                  ]),
                ),
              ),
            ),
            const Spacer(flex: 4),
            SizedBox(height: q.padding.bottom),
          ]),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.register) return _wide(context);
    final k = cam, size = min(MediaQuery.of(context).size.width - 48, 350.0);
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: whiteBar(context, widget.title),
      body: SafeArea(
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(24, 18, 24, 24),
          child: Column(children: [
            if ((ok && who.isNotEmpty ? who : widget.name).isNotEmpty)
              Text(ok && who.isNotEmpty ? who : widget.name, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: C.ink)),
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
                  // the photo that was taken, as it was seen in the camera
                  if (done && photos.isNotEmpty)
                    ClipOval(child: Transform.flip(flipX: true, child: Image.memory(photos.first, fit: BoxFit.cover, gaplessPlayback: true))),
                  if (ok)
                    Align(
                      alignment: const Alignment(.94, .78),
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: 1),
                        duration: const Duration(milliseconds: 420),
                        curve: Curves.easeOutBack,
                        builder: (_, v, child) => Transform.scale(scale: v, child: child),
                        child: Container(
                          width: 72,
                          height: 72,
                          decoration: BoxDecoration(
                              color: kGreen,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 5),
                              boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 10, offset: Offset(0, 3))]),
                          child: const Icon(Icons.check_rounded, size: 42, color: Colors.white),
                        ),
                      ),
                    ),
                  ]),
                ),
              ),
            ),
            const SizedBox(height: 30),
            SizedBox(
              height: problem == null ? 60 : 96,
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
          ]),
        ),
      ),
    );
  }
}

const kGreen = Color(0xFF0E8439);

/// Four corners round the face and a light that goes up and down.
class _FramePainter extends CustomPainter {
  final Color c;
  final double? t;
  final double w0;
  _FramePainter(this.c, this.t, [this.w0 = 4]);
  @override
  void paint(Canvas v, Size s) {
    const r = 34.0, l = 30.0;
    final w = s.width, h = s.height;
    final p = Path()
      ..moveTo(0, r + l)..lineTo(0, r)..quadraticBezierTo(0, 0, r, 0)..lineTo(r + l, 0)
      ..moveTo(w - r - l, 0)..lineTo(w - r, 0)..quadraticBezierTo(w, 0, w, r)..lineTo(w, r + l)
      ..moveTo(w, h - r - l)..lineTo(w, h - r)..quadraticBezierTo(w, h, w - r, h)..lineTo(w - r - l, h)
      ..moveTo(r + l, h)..lineTo(r, h)..quadraticBezierTo(0, h, 0, h - r)..lineTo(0, h - r - l);
    v.drawPath(
        p,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = w0
          ..color = c);
    final a = t;
    if (a == null) return;
    final y = 22 + (h - 44) * (.5 - .5 * cos(a * 2 * pi)), down = a < .5;
    final tail = Rect.fromLTWH(14, down ? y - 60 : y, w - 28, 60);
    v.save();
    v.clipRect(Rect.fromLTWH(0, 14, w, h - 28));
    v.drawRect(
        tail,
        Paint()
          ..shader = LinearGradient(
              begin: down ? Alignment.topCenter : Alignment.bottomCenter,
              end: down ? Alignment.bottomCenter : Alignment.topCenter,
              colors: const [Color(0x0060A5FA), Color(0x5960A5FA)]).createShader(tail));
    v.restore();
    v.drawLine(Offset(16, y), Offset(w - 16, y), Paint()
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF93C5FD));
  }

  @override
  bool shouldRepaint(_FramePainter o) => o.c != c || o.t != t;
}

class _RingPainter extends CustomPainter {
  final double part;
  final double? sweep; // a light that goes round while the face is being looked for
  final bool rich; // deeper shadow and a line that shines
  const _RingPainter(this.part, this.sweep, [this.rich = false]);
  @override
  void paint(Canvas c, Size s) {
    final m = s.center(Offset.zero), r = s.width / 2;
    if (rich) {
      c.drawCircle(m + const Offset(0, 16), r - 12, Paint()
        ..color = const Color(0x2E0B2A6B)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 24));
    }
    c.drawCircle(m + const Offset(0, 4), r - 3, Paint()
      ..color = const Color(0x1C0B2A6B)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7));
    c.drawCircle(m, r, Paint()..color = rich ? Colors.white : const Color(0xFFFBFCFF));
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
    if (part <= 0) return;
    if (!rich) {
      c.drawArc(box, -pi / 2, 2 * pi * part, false, line(6)..color = kGreen);
      return;
    }
    c.drawArc(box, -pi / 2, 2 * pi * part, false, line(12)
      ..color = const Color(0x5222C55E)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6));
    c.drawArc(box, -pi / 2, 2 * pi * part, false, line(8)
      ..shader = const SweepGradient(
              colors: [Color(0xFF16A34A), Color(0xFF34D06F), Color(0xFF0E8439), Color(0xFF16A34A)], transform: GradientRotation(-pi / 2))
          .createShader(box));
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

/// The photo just taken, round, with a tick beside it.
class TickPhoto extends StatelessWidget {
  final Uint8List jpg;
  final double size;
  final Color color;
  const TickPhoto(this.jpg, {super.key, this.size = 150, this.color = kGreen});
  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: Stack(fit: StackFit.expand, children: [
          Container(
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white, border: Border.all(color: color, width: 4)),
            child: ClipOval(child: Transform.flip(flipX: true, child: Image.memory(jpg, fit: BoxFit.cover, gaplessPlayback: true))),
          ),
          Align(
            alignment: const Alignment(1, .86),
            child: Container(
              width: size * .32,
              height: size * .32,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 4)),
              child: Icon(Icons.check_rounded, size: size * .2, color: Colors.white),
            ),
          ),
        ]),
      );
}

/// A person inside the scan frame: the sign for face attendance.
class ScanSign extends StatelessWidget {
  final double size;
  const ScanSign({super.key, this.size = 104});
  static const _blue = Color(0xFF2B5CC9);
  @override
  Widget build(BuildContext context) {
    // the same light lines everywhere; a small sign needs them a little stronger to be seen
    final line = size < 60 ? 11.0 : size < 100 ? 6.6 : 5.4;
    return SizedBox(
      width: size,
      height: size,
      child: FittedBox(
        child: SizedBox(width: 220, height: 220, child: CustomPaint(painter: _FramePainter(_blue, null, line), foregroundPainter: _PersonPainter(_blue, line))),
      ),
    );
  }
}

/// A head and shoulders in the same fine line as the frame round them.
class _PersonPainter extends CustomPainter {
  final Color c;
  final double w;
  const _PersonPainter(this.c, this.w);
  @override
  void paint(Canvas v, Size s) {
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = w
      ..color = c;
    v.drawCircle(const Offset(110, 80), 27, p);
    v.drawPath(
        Path()
          ..moveTo(58, 166)
          ..cubicTo(58, 137, 80, 124, 110, 124)
          ..cubicTo(140, 124, 162, 137, 162, 166),
        p);
  }

  @override
  bool shouldRepaint(_PersonPainter o) => o.c != c || o.w != w;
}

/// The big round sign: a white disc with a green line that goes slowly round it, like the scan itself.
class ScanDisc extends StatefulWidget {
  final double size;
  const ScanDisc({super.key, this.size = 204});
  @override
  State<ScanDisc> createState() => _ScanDiscState();
}

class _ScanDiscState extends State<ScanDisc> with SingleTickerProviderStateMixin {
  late final AnimationController a = AnimationController(vsync: this, duration: const Duration(milliseconds: 5200))..repeat();

  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        width: widget.size,
        height: widget.size,
        child: Stack(fit: StackFit.expand, children: [
          const CustomPaint(painter: _RingPainter(0, null, true)),
          RepaintBoundary(child: RotationTransition(turns: a, child: const CustomPaint(painter: _GlowArc()))),
          Center(
            child: Container(
              width: widget.size - 58,
              height: widget.size - 58,
              decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                      begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF7FAFF), Color(0xFFE6EEFC)])),
              child: Center(child: ScanSign(size: widget.size * .42)),
            ),
          ),
        ]),
      );
}

/// The green line itself: it grows out of nothing, to a bright end.
class _GlowArc extends CustomPainter {
  const _GlowArc();
  @override
  void paint(Canvas c, Size s) {
    final m = s.center(Offset.zero), r = s.width / 2 - 14, box = Rect.fromCircle(center: m, radius: r);
    Paint line(double w) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = w;
    const colors = [Color(0x0022C55E), Color(0xFF34D06F), Color(0xFF0E8439)], stops = [0.0, .45, .76];
    c.drawArc(box, .1, 4.6, false, line(13)
      ..shader = const SweepGradient(colors: [Color(0x0022C55E), Color(0x4022C55E), Color(0x4022C55E)], stops: stops).createShader(box)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7));
    c.drawArc(box, .1, 4.6, false, line(8)..shader = const SweepGradient(colors: colors, stops: stops).createShader(box));
    c.drawCircle(m + Offset(cos(4.7), sin(4.7)) * r, 7.5, Paint()..color = Colors.white);
    c.drawCircle(m + Offset(cos(4.7), sin(4.7)) * r, 5, Paint()..color = kGreen);
  }

  @override
  bool shouldRepaint(_GlowArc o) => false;
}

/// A whole white page around the big round: the title on top, the round in the middle, small words at the end.
class FacePage extends StatelessWidget {
  final String title, name, label;
  final bool back, busy, up; // [up]: title and name stand together, close above the round
  final VoidCallback onScan;
  final Widget? note, end;
  final List<Widget> actions;
  const FacePage(
      {super.key,
      this.title = '',
      this.name = '',
      this.label = 'Tap to scan',
      this.back = true,
      this.busy = false,
      this.up = false,
      required this.onScan,
      this.note,
      this.end,
      this.actions = const []});

  @override
  Widget build(BuildContext context) {
    final q = MediaQuery.of(context), size = min(min(q.size.width - 72, 330.0), max(190.0, q.size.height * .4));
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
                  child: Column(children: [
                    SizedBox(
                      height: up ? 48 : 60,
                      child: Row(children: [
                        SizedBox(
                            width: 56,
                            child: back
                                ? IconButton(
                                    onPressed: () => Navigator.maybePop(context),
                                    icon: const Icon(Icons.arrow_back_rounded, color: C.nv))
                                : null),
                        Expanded(
                            child: Text(up ? '' : title,
                                textAlign: TextAlign.center,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: Color(0xFF475569)))),
                        SizedBox(width: 56, child: Row(mainAxisAlignment: MainAxisAlignment.center, children: actions)),
                      ]),
                    ),
                    const Spacer(flex: 3),
                    if (up)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 3),
                        child: Text(title,
                            style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w500, color: Color(0xFF475569))),
                      ),
                    if (name.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(name,
                              style: const TextStyle(fontSize: 31, height: 1.2, fontWeight: FontWeight.w800, letterSpacing: -.8, color: C.ink)),
                        ),
                      ),
                    if (!up) const Spacer(flex: 3),
                    SizedBox(height: up ? 30 : 14),
                    busy
                        ? SizedBox(height: size + 52, child: const Center(child: CircularProgressIndicator(color: C.nv)))
                        : ScanTap(onScan, size: size, label: label),
                    if (note != null) Padding(padding: const EdgeInsets.fromLTRB(28, 14, 28, 0), child: note),
                    const SizedBox(height: 26),
                    if (end != null) end!,
                    const Spacer(flex: 4),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The big round and the words under it: one touch anywhere on it starts the scan.
class ScanTap extends StatelessWidget {
  final VoidCallback onTap;
  final double size;
  final String label;
  const ScanTap(this.onTap, {super.key, this.size = 244, this.label = 'Tap to scan'});
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Column(children: [
            ScanDisc(size: size),
            const SizedBox(height: 18),
            Text(label, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: -.2, color: C.ink)),
            const SizedBox(height: 4),
          ]),
        ),
      );
}

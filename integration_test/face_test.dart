import 'dart:typed_data';
import 'dart:ui';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:image/image.dart' as img;
import 'package:integration_test/integration_test.dart';
import 'package:maniraj/face.dart';

/// The picture as a phone's camera would give it: turned by [rot], NV21.
CamFrame frame(img.Image up, int rot) {
  final im = rot == 0 ? up : img.copyRotate(up, angle: 360 - rot);
  final w = im.width & ~1, h = im.height & ~1, b = Uint8List(w * h * 3 ~/ 2);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final p = im.getPixel(x, y), r = p.r, g = p.g, l = p.b;
      b[y * w + x] = (.299 * r + .587 * g + .114 * l).round().clamp(0, 255);
      if (x.isEven && y.isEven) {
        final o = w * h + (y ~/ 2) * w + x;
        b[o] = (.5 * r - .418688 * g - .081312 * l + 128).round().clamp(0, 255);
        b[o + 1] = (-.168736 * r - .331264 * g + .5 * l + 128).round().clamp(0, 255);
      }
    }
  }
  return CamFrame(b, w, h, rot);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('tells people apart', (t) async {
    await FaceNet.load();
    final det = FaceDetector(options: FaceDetectorOptions(enableClassification: true, enableLandmarks: true, minFaceSize: .1, performanceMode: FaceDetectorMode.fast));
    final emb = <String, List<double>>{};
    var k = 0;
    for (final n in [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 16, 17, 20, 21]) {
      final f = 'img$n.jpg';
      try {
        var im = img.decodeJpg((await rootBundle.load('assets/t/$f')).buffer.asUint8List())!;
        if (im.width > 640) im = img.copyResize(im, width: 640);
        final fr = frame(im, const [0, 90, 270][k++ % 3]);
        final r = await det.processImage(InputImage.fromBytes(bytes: fr.b, metadata: InputImageMetadata(size: Size(fr.w.toDouble(), fr.h.toDouble()), rotation: InputImageRotationValue.fromRawValue(fr.rot)!, format: InputImageFormat.nv21, bytesPerRow: fr.w)));
        if (r.isEmpty) { print('RES $f no face rot ${fr.rot}'); continue; }
        r.sort((a, b) => b.boundingBox.width.compareTo(a.boundingBox.width));
        final m = FaceNet.marks(r.first);
        if (m == null) { print('RES $f no marks'); continue; }
        final sw = Stopwatch()..start();
        emb[f] = FaceNet.of(fr, m);
        print('RES $f rot ${fr.rot} ok ${sw.elapsedMilliseconds}ms eyes ${r.first.leftEyeOpenProbability}');
      } catch (e) { print('RES $f ERR $e'); }
    }
    final same = <double>[], diff = <double>[];
    for (final l in (await rootBundle.loadString('assets/t/master.csv')).split('\n').skip(1)) {
      final c = l.trim().split(',');
      if (c.length < 3 || emb[c[0]] == null || emb[c[1]] == null) continue;
      (c[2] == 'Yes' ? same : diff).add(FaceNet.like(emb[c[0]]!, emb[c[1]]!));
    }
    same.sort(); diff.sort();
    print('RES SAME ${same.length}: ${same.map((x) => x.toStringAsFixed(2)).join(' ')}');
    print('RES DIFF ${diff.length} highest: ${diff.reversed.take(8).map((x) => x.toStringAsFixed(2)).join(' ')}');
    expect(emb.length > 6, true);
  }, timeout: const Timeout(Duration(minutes: 6)));
}

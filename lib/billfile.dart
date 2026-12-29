import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

/// A finished bill (PDF or JPG) that can be handed straight to WhatsApp.
/// The Android side is in ci/files_patch.py.
class BillFile {
  static const _ch = MethodChannel('maniraj/files');
  final Uint8List bytes;
  final String name;
  const BillFile(this.bytes, this.name);

  bool get jpg => name.endsWith('.jpg');
  String get mime => jpg ? 'image/jpeg' : 'application/pdf';

  /// Other apps are given a copy from the app's own cache; no storage permission is needed.
  Future<String> _copy() async {
    final d = Directory('${(await getTemporaryDirectory()).path}/bills');
    await d.create(recursive: true);
    final f = File('${d.path}/$name');
    await f.writeAsBytes(bytes, flush: true);
    return f.path;
  }

  /// The first page as an 8K photo, drawn by the phone itself. Null when the phone cannot: the usual photo is made then.
  static Future<Uint8List?> photo8k(Uint8List pdf) async {
    if (!Platform.isAndroid) return null;
    try {
      final d = Directory('${(await getTemporaryDirectory()).path}/bills');
      await d.create(recursive: true);
      final a = File('${d.path}/_page.pdf'), b = File('${d.path}/_page.jpg');
      await a.writeAsBytes(pdf, flush: true);
      await _ch.invokeMethod('jpg', {'pdf': a.path, 'out': b.path, 'long': 7680});
      return await b.readAsBytes();
    } catch (_) {
      return null;
    }
  }

  /// Installed ones out of WhatsApp and WhatsApp Business.
  static Future<List<String>> whatsApps() async => await _ch.invokeListMethod<String>('whatsapps') ?? const [];

  /// Opens the phone's own install page for a downloaded app.
  static Future<void> install(String path) => _ch.invokeMethod('install', {'path': path});

  Future<bool> sendTo(String app) async =>
      await _ch.invokeMethod<bool>('send', {'path': await _copy(), 'mime': mime, 'app': app}) ?? false;
}

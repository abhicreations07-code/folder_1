import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

/// A finished bill (PDF or JPG) that can be opened or handed straight to WhatsApp.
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

  /// False when the phone has no app for this kind of file.
  Future<bool> open() async => await _ch.invokeMethod<bool>('open', {'path': await _copy(), 'mime': mime}) ?? false;

  /// Installed ones out of WhatsApp and WhatsApp Business.
  static Future<List<String>> whatsApps() async => await _ch.invokeListMethod<String>('whatsapps') ?? const [];

  Future<bool> sendTo(String app, String text) async =>
      await _ch.invokeMethod<bool>('send', {'path': await _copy(), 'mime': mime, 'app': app, 'text': text}) ?? false;
}

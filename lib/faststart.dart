import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

/// Video "index" (moov) ని file ముందుకి జరుపుతుంది — YouTube / Instagram లాగా.
/// అప్పుడు app లో video మొత్తం కోసం ఆగకుండా, మొదటి కొన్ని seconds రాగానే play అవుతుంది.
/// Video, sound, quality ఏమీ మారవు — file లోపలి భాగాల వరుస మాత్రమే మారుతుంది.
/// ఏదైనా సమస్య వస్తే అసలు file path నే తిరిగి ఇస్తుంది (upload ఆగదు).
Future<String> fastStart(String inPath) async {
  try {
    final out = '${inPath}_fast.mp4';
    final done = await Isolate.run(() => _fastStartSync(inPath, out));
    return done ? out : inPath;
  } catch (_) {
    return inPath;
  }
}

class _Atom {
  final String type;
  final int start, size;
  _Atom(this.type, this.start, this.size);
}

bool _fastStartSync(String inPath, String outPath) {
  final src = File(inPath).openSync();
  try {
    final total = src.lengthSync();
    // పై స్థాయి భాగాలు (ftyp, moov, mdat …)
    final atoms = <_Atom>[];
    var pos = 0;
    while (pos + 8 <= total) {
      src.setPositionSync(pos);
      final h = src.readSync(16);
      if (h.length < 8) break;
      final bd = ByteData.sublistView(h);
      var size = bd.getUint32(0);
      final type = String.fromCharCodes(h.sublist(4, 8));
      if (size == 1) {
        if (h.length < 16) return false;
        size = bd.getUint64(8);
      } else if (size == 0) {
        size = total - pos;
      }
      if (size < 8 || pos + size > total) return false;
      atoms.add(_Atom(type, pos, size));
      pos += size;
    }
    final moovI = atoms.indexWhere((a) => a.type == 'moov');
    final mdatI = atoms.indexWhere((a) => a.type == 'mdat');
    if (moovI < 0 || mdatI < 0) return false;
    if (moovI < mdatI) return false; // ఇప్పటికే ముందే ఉంది — మార్చక్కర్లేదు
    final moovA = atoms[moovI];
    if (moovA.size > 64 * 1024 * 1024) return false;
    src.setPositionSync(moovA.start);
    final moov = src.readSync(moovA.size);
    if (moov.length != moovA.size) return false;
    // chunk offsets అన్నీ moov size అంత ముందుకి జరుగుతాయి
    if (!_patch(moov, 8, moov.length, moovA.size)) return false;

    final dst = File(outPath).openSync(mode: FileMode.write);
    try {
      void copy(_Atom a) {
        var left = a.size;
        var at = a.start;
        while (left > 0) {
          final n = left > (1 << 20) ? (1 << 20) : left;
          src.setPositionSync(at);
          final buf = src.readSync(n);
          if (buf.isEmpty) throw const FileSystemException('short read');
          dst.writeFromSync(buf);
          at += buf.length;
          left -= buf.length;
        }
      }

      // ftyp ముందు, తర్వాత moov, తర్వాత మిగతావి (moov లేకుండా)
      final ftypI = atoms.indexWhere((a) => a.type == 'ftyp');
      if (ftypI >= 0) copy(atoms[ftypI]);
      dst.writeFromSync(moov);
      for (var i = 0; i < atoms.length; i++) {
        if (i == moovI || i == ftypI) continue;
        if (ftypI > i) return false; // ftyp ముందు ఏదో ఉంది — అరుదు, వదిలేద్దాం
        copy(atoms[i]);
      }
    } finally {
      dst.closeSync();
    }
    if (File(outPath).lengthSync() != total) return false;
    return true;
  } catch (_) {
    return false;
  } finally {
    src.closeSync();
  }
}

const _containers = {'moov', 'trak', 'mdia', 'minf', 'stbl', 'edts', 'dinf', 'mvex', 'moof', 'traf'};

/// moov లోపల stco / co64 offsets కి shift కలుపుతుంది
bool _patch(Uint8List b, int from, int to, int shift) {
  final bd = ByteData.sublistView(b);
  var p = from;
  while (p + 8 <= to) {
    var size = bd.getUint32(p);
    final type = String.fromCharCodes(b.sublist(p + 4, p + 8));
    var head = 8;
    if (size == 1) {
      if (p + 16 > to) return false;
      size = bd.getUint64(p + 8);
      head = 16;
    } else if (size == 0) {
      size = to - p;
    }
    if (size < head || p + size > to) return false;
    if (type == 'cmov') return false; // compressed moov — మార్చలేం
    if (_containers.contains(type)) {
      if (!_patch(b, p + head, p + size, shift)) return false;
    } else if (type == 'stco') {
      final n = bd.getUint32(p + head + 4);
      if (p + head + 8 + n * 4 > p + size) return false;
      for (var i = 0; i < n; i++) {
        final o = p + head + 8 + i * 4;
        final v = bd.getUint32(o) + shift;
        if (v > 0xFFFFFFFF) return false; // 4GB దాటితే వదిలేద్దాం
        bd.setUint32(o, v);
      }
    } else if (type == 'co64') {
      final n = bd.getUint32(p + head + 4);
      if (p + head + 8 + n * 8 > p + size) return false;
      for (var i = 0; i < n; i++) {
        final o = p + head + 8 + i * 8;
        bd.setUint64(o, bd.getUint64(o) + shift);
      }
    }
    p += size;
  }
  return true;
}

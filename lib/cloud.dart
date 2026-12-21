import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';

import 'cloud_config.dart';
import 'data.dart';
import 'push.dart';

/// Server (Firebase): పాటలు, బొమ్మలు, banners, Listen Together rooms.
/// మొత్తం catalog ఒకే document లో — యాప్ తెరిస్తే 1 read మాత్రమే (bill తక్కువ).
class Cloud {
  static bool ready = false;
  static bool admin = false;
  static final ValueNotifier<int> tick = ValueNotifier(0);
  static StreamSubscription? _cat;

  static FirebaseFirestore get _db => FirebaseFirestore.instance;
  static DocumentReference<Map<String, dynamic>> get _catalog => _db.doc('config/catalog');
  static String? get uid => FirebaseAuth.instance.currentUser?.uid;

  static Future<void> init() async {
    if (kFbApiKey.isEmpty) return; // config లేకపోతే phone లోనే (పాత పద్ధతి)
    try {
      if (Firebase.apps.isEmpty) await Firebase.initializeApp(
        options: const FirebaseOptions(
          apiKey: kFbApiKey,
          appId: kFbAppId,
          messagingSenderId: kFbSender,
          projectId: kFbProject,
          storageBucket: kFbBucket,
        ),
      );
      if (!ready) _db.settings = const Settings(persistenceEnabled: true);
      ready = true;
      if (FirebaseAuth.instance.currentUser == null) {
        try {
          await FirebaseAuth.instance.signInAnonymously();
        } catch (_) {}
      }
      await _cat?.cancel();
      _cat = _catalog.snapshots().listen((d) {
        final m = d.data();
        if (m == null) return;
        Store.I.applyCatalog(Map<String, dynamic>.from((m['songs'] as Map?) ?? {}), Map<String, dynamic>.from((m['banners'] as Map?) ?? {}));
        Store.I.applyLessons(Map<String, dynamic>.from((m['lessons'] as Map?) ?? {}));
        Store.I.applyHub(Map<String, dynamic>.from((m['hub'] as Map?) ?? {}));
        Store.I.applyHidden(Map<String, dynamic>.from((m['hide'] as Map?) ?? {}));
      }, onError: (_) {});
      await checkAdmin();
      Push.init(); // కొత్త పాట notifications
    } catch (_) {
      ready = false;
    }
    tick.value++;
  }

  static Future<void> dispose() async => _cat?.cancel();

  /// పైనుంచి కిందికి లాగితే — server నుంచి కొత్త పాటలు, banners
  static Future<bool> refresh() async {
    if (kFbApiKey.isEmpty) return false;
    if (!ready) {
      await init();
      return ready;
    }
    try {
      final d = await _catalog.get(const GetOptions(source: Source.server));
      final m = d.data();
      if (m != null) {
        Store.I.applyCatalog(Map<String, dynamic>.from((m['songs'] as Map?) ?? {}), Map<String, dynamic>.from((m['banners'] as Map?) ?? {}));
        Store.I.applyLessons(Map<String, dynamic>.from((m['lessons'] as Map?) ?? {}));
      }
      await checkAdmin();
      return true;
    } catch (_) {
      return false;
    }
  }

  // ───────── Admin ─────────
  static Future<void> checkAdmin() async {
    final u = uid;
    if (!ready || u == null) return;
    try {
      // నిజమైన SMS OTP తో వచ్చిన admin number అయితే నేరుగా admin
      if (FirebaseAuth.instance.currentUser?.phoneNumber == kAdminPhoneE164) {
        admin = true;
        try {
          await _db.doc('admins/$u').set({'phone': kAdminPhoneE164, 'at': FieldValue.serverTimestamp()}, SetOptions(merge: true));
        } catch (_) {}
      } else {
        final d = await _db.doc('admins/$u').get();
        admin = d.exists;
      }
    } catch (_) {
      admin = false;
    }
    tick.value++;
  }

  // ───────── Admin SMS OTP (Firebase Phone Auth) ─────────
  static String? _vid;
  static int? _resend;

  /// 8184995371 కి నిజమైన SMS OTP పంపుతుంది
  static Future<void> sendAdminOtp({required void Function() onSent, required void Function(String) onError, required void Function() onDone}) async {
    if (!ready) {
      onError('Server not connected');
      return;
    }
    await FirebaseAuth.instance.verifyPhoneNumber(
      phoneNumber: kAdminPhoneE164,
      forceResendingToken: _resend,
      timeout: const Duration(seconds: 60),
      verificationCompleted: (cred) async {
        // కొన్ని phones లో OTP తనంతట అదే చదువుతుంది
        if (await _useCred(cred)) onDone();
      },
      verificationFailed: (e) => onError(e.message ?? e.code),
      codeSent: (vid, token) {
        _vid = vid;
        _resend = token;
        onSent();
      },
      codeAutoRetrievalTimeout: (vid) => _vid = vid,
    );
  }

  /// టైప్ చేసిన OTP సరైనదైతే admin
  static Future<bool> verifyAdminOtp(String code) async {
    final v = _vid;
    if (v == null) return false;
    return _useCred(PhoneAuthProvider.credential(verificationId: v, smsCode: code.trim()));
  }

  static Future<bool> _useCred(PhoneAuthCredential cred) async {
    final auth = FirebaseAuth.instance;
    try {
      final cur = auth.currentUser;
      if (cur != null && cur.isAnonymous) {
        try {
          await cur.linkWithCredential(cred);
        } on FirebaseAuthException catch (e) {
          if (e.code == 'credential-already-in-use' || e.code == 'provider-already-linked') {
            await auth.signInWithCredential(e.credential as PhoneAuthCredential? ?? cred);
          } else {
            rethrow;
          }
        }
      } else {
        await auth.signInWithCredential(cred);
      }
      await checkAdmin();
      return admin;
    } catch (_) {
      return false;
    }
  }

  /// Admin key సరైనదైతే ఈ phone ని admin గా నమోదు చేస్తుంది
  static Future<bool> claimAdmin(String key) async {
    final u = uid;
    if (!ready || u == null) return false;
    try {
      await _db.doc('admins/$u').set({'key': key.trim(), 'at': FieldValue.serverTimestamp()});
      admin = true;
      tick.value++;
      return true;
    } catch (_) {
      return false;
    }
  }

  // ───────── పాటలు ─────────
  static Future<void> setSong(String id, Map<String, dynamic> data) async {
    if (!ready) return;
    if (!admin) throw Exception('admin'); // server లో save కాకపోతే success చూపకూడదు
    await _catalog.set({
      'songs': {id: data},
      'at': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// తరగతి పాఠం (video / PDF) — server లో
  static Future<void> setLesson(String id, Map<String, dynamic> data) async {
    if (!ready) return;
    if (!admin) throw Exception('admin');
    await _catalog.set({
      'lessons': {id: data},
      'at': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  static Future<void> setOrders(Map<String, double> orders) async {
    if (!ready || !admin || orders.isEmpty) return;
    await _catalog.set({
      'songs': {for (final e in orders.entries) e.key: {'order': e.value}},
    }, SetOptions(merge: true));
  }

  static Future<void> setBanners(Map<String, dynamic> data) async {
    if (!ready || !admin) return;
    await _catalog.set({'banners': data, 'at': FieldValue.serverTimestamp()}, SetOptions(mergeFields: ['banners', 'at']));
  }

  /// మొదటి page box బొమ్మ (i: 0 = Audio, 1–5 = Class) — url null అయితే తీసేయి
  /// Admin: ఏదైనా box / భాగం app లో ఆపడం (hide) లేదా మళ్ళీ చూపించడం
  static Future<void> setHidden(String key, bool hide) async {
    if (!ready) throw Exception('offline');
    if (!admin) throw Exception('admin');
    await _catalog.set({
      'hide': {key: hide ? true : FieldValue.delete()},
      'at': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// Class లోపలి subject box బొమ్మ — key: 'c1|sub|te'
  static Future<void> setBoxImg(String key, String? url) async {
    if (!ready) throw Exception('offline');
    if (!admin) throw Exception('admin');
    await _catalog.set({
      'hub': {key: url ?? FieldValue.delete()},
      'at': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  static Future<void> setHub(int i, String? url) async {
    if (!ready) throw Exception('offline');
    if (!admin) throw Exception('admin');
    await _catalog.set({
      'hub': {'$i': url ?? FieldValue.delete()},
      'at': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// ఫైల్‌ని server కి ఎక్కించి, play / చూపించే link ఇస్తుంది
  static Future<String> upload(String localPath, String folder, {void Function(double)? onProgress}) async {
    final ext = localPath.contains('.') ? localPath.substring(localPath.lastIndexOf('.')).toLowerCase() : '';
    final name = '${DateTime.now().millisecondsSinceEpoch}$ext';
    final ref = FirebaseStorage.instance.ref('$folder/$name');
    final type = switch (ext) {
      '.mp3' => 'audio/mpeg',
      '.m4a' => 'audio/mp4',
      '.aac' => 'audio/aac',
      '.wav' => 'audio/wav',
      '.ogg' => 'audio/ogg',
      '.png' => 'image/png',
      '.webp' => 'image/webp',
      '.mp4' => 'video/mp4',
      '.mov' => 'video/quicktime',
      '.webm' => 'video/webm',
      '.pdf' => 'application/pdf',
      _ => ext == '.jpg' || ext == '.jpeg' ? 'image/jpeg' : null,
    };
    if (kFilesBase.isNotEmpty) {
      return _r2Upload(localPath, '$folder/$name', type ?? 'application/octet-stream', onProgress);
    }
    final task = ref.putFile(File(localPath), SettableMetadata(contentType: type, cacheControl: 'public, max-age=31536000'));
    final sub = task.snapshotEvents.listen((s) {
      if (s.totalBytes > 0) onProgress?.call(s.bytesTransferred / s.totalBytes);
    }, onError: (_) {});
    try {
      await task;
    } on FirebaseException catch (e) {
      // Android లో కొన్నిసార్లు "unknown" మాత్రమే వస్తుంది — నేరుగా server కి పంపి చూస్తాం,
      // అది కూడా కాకపోతే server ఇచ్చిన అసలు కారణం చూపిస్తాం.
      if (e.code != 'unknown') rethrow;
      await sub.cancel();
      return _restUpload(localPath, '$folder/$name', type ?? 'application/octet-stream', onProgress);
    } finally {
      await sub.cancel();
    }
    onProgress?.call(1);
    return ref.getDownloadURL();
  }

  /// Cloudflare R2 (worker ద్వారా). 90 MB లోపు ఒకేసారి, పెద్దవి 50 MB ముక్కలుగా.
  static Future<String> _r2Upload(String localPath, String key, String type, void Function(double)? onProgress) async {
    final token = await FirebaseAuth.instance.currentUser?.getIdToken();
    if (token == null) throw Exception('Admin login అవ్వలేదు — మళ్ళీ OTP తో login అవ్వండి.');
    final file = File(localPath);
    final len = await file.length();
    final path = key.split('/').map(Uri.encodeComponent).join('/');
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 30)
      ..idleTimeout = const Duration(minutes: 2);

    Future<String> send(String method, String url, {Stream<List<int>>? body, int? length, String? jsonBody, void Function(int)? sent}) async {
      Object? last;
      for (var attempt = 0; attempt < 3; attempt++) {
        try {
          final req = await client.openUrl(method, Uri.parse(url));
          req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
          req.headers.set(HttpHeaders.contentTypeHeader, jsonBody != null ? 'application/json' : type);
          if (jsonBody != null) {
            req.write(jsonBody);
          } else if (body != null) {
            req.contentLength = length!;
            var n = 0;
            await req.addStream(body.map((c) {
              n += c.length;
              sent?.call(n);
              return c;
            }));
          } else {
            req.contentLength = 0;
          }
          final res = await req.close();
          final txt = await res.transform(utf8.decoder).join();
          if (res.statusCode == 200) return txt;
          last = Exception('Server ${res.statusCode}: $txt');
          if (res.statusCode < 500) break; // login / admin సమస్య — మళ్ళీ ప్రయత్నించినా అంతే
        } catch (e) {
          last = e;
        }
        if (body != null) break; // stream ఒక్కసారే చదవగలం — పైన ముక్కల loop మళ్ళీ పిలుస్తుంది
        await Future.delayed(Duration(seconds: 2 + attempt * 3));
      }
      throw last ?? Exception('upload failed');
    }

    try {
      const single = 90 * 1024 * 1024, piece = 50 * 1024 * 1024;
      if (len <= single) {
        Object? err;
        for (var attempt = 0; attempt < 3; attempt++) {
          try {
            await send('PUT', '$kFilesBase/u/$path', body: file.openRead(), length: len, sent: (n) {
              if (len > 0) onProgress?.call(n / len * .99);
            });
            err = null;
            break;
          } catch (e) {
            err = e;
            if ('$e'.contains('Server 4')) break;
            await Future.delayed(Duration(seconds: 3 + attempt * 4));
          }
        }
        if (err != null) throw err;
      } else {
        final id = (jsonDecode(await send('POST', '$kFilesBase/m/$path?start')) as Map)['id'];
        final parts = <Map<String, dynamic>>[];
        var done = 0;
        for (var n = 1, off = 0; off < len; n++, off += piece) {
          final end = (off + piece < len) ? off + piece : len;
          Object? err;
          for (var attempt = 0; attempt < 4; attempt++) {
            try {
              final r = jsonDecode(await send('PUT', '$kFilesBase/m/$path?id=${Uri.encodeQueryComponent('$id')}&n=$n',
                  body: file.openRead(off, end), length: end - off, sent: (s) => onProgress?.call((done + s) / len * .99))) as Map;
              parts.add({'n': n, 'etag': r['etag']});
              err = null;
              break;
            } catch (e) {
              err = e;
              if ('$e'.contains('Server 4')) break;
              await Future.delayed(Duration(seconds: 3 + attempt * 4));
            }
          }
          if (err != null) throw err;
          done = end;
        }
        await send('POST', '$kFilesBase/m/$path?id=${Uri.encodeQueryComponent('$id')}&done', jsonBody: jsonEncode(parts));
      }
      onProgress?.call(1);
      return '$kFilesBase/f/$path';
    } finally {
      client.close();
    }
  }

  /// Firebase Storage REST upload (SDK "unknown" ఇచ్చినప్పుడు)
  static Future<String> _restUpload(String localPath, String path, String type, void Function(double)? onProgress) async {
    final user = FirebaseAuth.instance.currentUser;
    final token = await user?.getIdToken(true);
    if (token == null) throw Exception('Admin login అవ్వలేదు (no sign-in) — మళ్ళీ OTP తో login అవ్వండి.');
    final file = File(localPath);
    final len = await file.length();
    final uri = Uri.parse('https://firebasestorage.googleapis.com/v0/b/$kFbBucket/o?uploadType=media&name=${Uri.encodeQueryComponent(path)}');
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 30);
    try {
      final req = await client.postUrl(uri);
      req.headers.set(HttpHeaders.authorizationHeader, 'Firebase $token');
      req.headers.set(HttpHeaders.contentTypeHeader, type);
      req.headers.set('Cache-Control', 'public, max-age=31536000');
      req.contentLength = len;
      var sent = 0;
      await req.addStream(file.openRead().map((c) {
        sent += c.length;
        if (len > 0) onProgress?.call(sent / len * .99);
        return c;
      }));
      final res = await req.close();
      final body = await res.transform(utf8.decoder).join();
      if (res.statusCode != 200) {
        String msg = body;
        try {
          msg = '${(jsonDecode(body) as Map)['error']?['message'] ?? body}';
        } catch (_) {}
        throw Exception('Server ${res.statusCode}: $msg');
      }
      final m = jsonDecode(body) as Map;
      var dl = '${m['downloadTokens'] ?? ''}'.split(',').first;
      if (dl.isEmpty) {
        // token లేకపోతే SDK నుంచి link
        return FirebaseStorage.instance.ref(path).getDownloadURL();
      }
      onProgress?.call(1);
      return 'https://firebasestorage.googleapis.com/v0/b/$kFbBucket/o/${Uri.encodeComponent(path)}?alt=media&token=$dl';
    } finally {
      client.close();
    }
  }

  // ───────── రోజువారీ లెక్కలు (Admin Stats) ─────────
  static String dayKey([DateTime? d]) {
    final t = d ?? DateTime.now();
    return '${t.year}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';
  }

  // ───────── Video views (reels పక్కన చూపిస్తాం) ─────────
  static final Map<String, int> views = {};
  static final ValueNotifier<int> viewsTick = ValueNotifier(0);
  static DateTime? _viewsAt;

  /// అన్ని videos views ఒక్కసారి తెచ్చుకుంటుంది (ప్రతి 5 నిమిషాలకు ఒకసారి మాత్రమే)
  static Future<void> loadViews() async {
    if (!ready) return;
    if (_viewsAt != null && DateTime.now().difference(_viewsAt!) < const Duration(minutes: 5)) return;
    _viewsAt = DateTime.now();
    try {
      final d = await _db.doc('stats/views').get();
      final m = (d.data()?['l'] as Map?) ?? {};
      for (final e in m.entries) {
        if (e.value is num) views['${e.key}'] = (e.value as num).toInt();
      }
      viewsTick.value++;
    } catch (_) {}
  }

  /// ఒక video చూస్తే +1
  static Future<void> addView(String id) async {
    views[id] = (views[id] ?? 0) + 1;
    viewsTick.value++;
    if (!ready) return;
    try {
      await _db.doc('stats/views').set({
        'l': {id: FieldValue.increment(1)}
      }, SetOptions(merge: true));
    } catch (_) {}
  }

  /// పాట మొదలైతే — ఈ రోజు ఎన్నిసార్లు
  static Future<void> logPlay({required String id, required String title, required int cls, required String sec}) async {
    if (!ready) return;
    try {
      await _db.doc('stats/${dayKey()}').set({
        'plays': FieldValue.increment(1),
        'songs': {
          id: {'plays': FieldValue.increment(1), 'title': title, 'cls': cls, 'sec': sec}
        },
        'classes': {
          'c$cls': {'plays': FieldValue.increment(1)}
        },
      }, SetOptions(merge: true));
    } catch (_) {}
  }

  /// ఎంత సేపు విన్నారు (సెకన్లు)
  static Future<void> logTime({required String id, required int cls, required int secs}) async {
    if (!ready || secs < 3) return;
    try {
      await _db.doc('stats/${dayKey()}').set({
        'secs': FieldValue.increment(secs),
        'songs': {
          id: {'secs': FieldValue.increment(secs)}
        },
        'classes': {
          'c$cls': {'secs': FieldValue.increment(secs)}
        },
      }, SetOptions(merge: true));
    } catch (_) {}
  }

  static Future<Map<String, dynamic>?> stats(String day) async {
    if (!ready) return null;
    final d = await _db.doc('stats/$day').get(const GetOptions(source: Source.server));
    return d.data();
  }

  // ───────── Listen Together ─────────
  static DocumentReference<Map<String, dynamic>> room(String code) => _db.doc('rooms/$code');

  static Future<String?> createRoom(String code, String name, bool autoApprove) async {
    final u = uid;
    if (!ready || u == null) return 'Internet / server not ready';
    try {
      await room(code).set({
        'host': u,
        'hostName': name,
        'members': {u: name},
        'pending': {},
        'autoApprove': autoApprove,
        'song': null,
        'playing': false,
        'pos': 0,
        'at': FieldValue.serverTimestamp(),
      });
      return null;
    } catch (e) {
      return 'Could not create room';
    }
  }

  static Future<String?> joinRoom(String code, String name) async {
    final u = uid;
    if (!ready || u == null) return 'Internet / server not ready';
    try {
      final d = await room(code).get();
      if (!d.exists) return 'Room not found. Check the code.';
      final auto = d.data()?['autoApprove'] == true;
      await room(code).update(auto ? {'members.$u': name} : {'pending.$u': name});
      return null;
    } catch (_) {
      return 'Could not join room';
    }
  }

  static Future<void> leaveRoom(String code, {required bool host}) async {
    final u = uid;
    if (!ready || u == null) return;
    try {
      if (host) {
        await room(code).delete();
      } else {
        await room(code).update({'members.$u': FieldValue.delete(), 'pending.$u': FieldValue.delete()});
      }
    } catch (_) {}
  }

  static Future<void> removeMember(String code, String memberUid) async {
    try {
      await room(code).update({'members.$memberUid': FieldValue.delete(), 'pending.$memberUid': FieldValue.delete()});
    } catch (_) {}
  }

  static Future<void> approve(String code, String memberUid, String name) async {
    try {
      await room(code).update({'members.$memberUid': name, 'pending.$memberUid': FieldValue.delete()});
    } catch (_) {}
  }

  static Future<void> setAutoApprove(String code, bool v) async {
    try {
      await room(code).update({'autoApprove': v});
    } catch (_) {}
  }

  /// Host: ఏ పాట, play/pause, ఎక్కడ ఉంది — అందరికీ
  static Future<void> publish(String code, {required String songRef, required bool playing, required int posMs}) async {
    try {
      await room(code).update({'song': songRef, 'playing': playing, 'pos': posMs, 'at': FieldValue.serverTimestamp()});
    } catch (_) {}
  }
}

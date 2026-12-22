import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
  static String? get uid => fbReady ? FirebaseAuth.instance.currentUser?.uid : null;

  static bool fbReady = false; // Firebase (Listen Together rooms, notifications మాత్రమే)

  static Future<void> init() async {
    // పాటలు, banners, admin — R2 నుండి (Firebase అవసరం లేదు)
    ready = true;
    await _cat?.cancel();
    await _loadCatalog(cacheFirst: true);
    _cat = Stream.periodic(const Duration(seconds: 60)).listen((_) => _loadCatalog());
    await checkAdmin();
    tick.value++;
    if (kFbApiKey.isEmpty) return;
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
      if (!fbReady) _db.settings = const Settings(persistenceEnabled: true);
      fbReady = true;
      if (FirebaseAuth.instance.currentUser == null) {
        try {
          await FirebaseAuth.instance.signInAnonymously();
        } catch (_) {}
      }
      Push.init(); // కొత్త పాట notifications
    } catch (_) {
      fbReady = false;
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
    final ok = await _loadCatalog(force: true);
    await checkAdmin();
    return ok;
  }

  // ───────── R2 documents (catalog, views, stats) — Firebase లేకుండా ─────────
  static String? _catTag;
  static String? pin; // admin key (phone లో మాత్రమే)

  static Map<String, String> get _adminH => pin == null ? const {} : {'x-admin-pin': pin!};

  /// admin key ఉంటే అది; లేకపోతే SMS OTP login (Firebase) token
  static Future<Map<String, String>> _authH() async {
    if (pin != null) return _adminH;
    try {
      final t = fbReady ? await FirebaseAuth.instance.currentUser?.getIdToken() : null;
      if (t != null) return {'authorization': 'Bearer $t'};
    } catch (_) {}
    return const {};
  }

  static void _apply(Map m) {
    Store.I.applyCatalog(Map<String, dynamic>.from((m['songs'] as Map?) ?? {}), Map<String, dynamic>.from((m['banners'] as Map?) ?? {}));
    Store.I.applyLessons(Map<String, dynamic>.from((m['lessons'] as Map?) ?? {}));
    Store.I.applyHub(Map<String, dynamic>.from((m['hub'] as Map?) ?? {}));
    Store.I.applyHidden(Map<String, dynamic>.from((m['hide'] as Map?) ?? {}));
  }

  static Future<File> _catFile() async => File('${(await getApplicationSupportDirectory()).path}/catalog_r2.json');

  /// catalog: R2 నుండి (మారితేనే download — ETag)
  static Future<bool> _loadCatalog({bool cacheFirst = false, bool force = false}) async {
    if (cacheFirst) {
      try {
        final f = await _catFile();
        if (await f.exists()) _apply(jsonDecode(await f.readAsString()) as Map);
      } catch (_) {}
    }
    try {
      final r = await _http('GET', '$kFilesBase/d/config/catalog', headers: {if (_catTag != null && !force) 'if-none-match': _catTag!});
      if (r.$1 == 304) return true;
      if (r.$1 != 200) return false;
      final m = jsonDecode(r.$2) as Map;
      _catTag = r.$3;
      if (m.isNotEmpty) {
        _apply(m);
        try {
          await (await _catFile()).writeAsString(r.$2);
        } catch (_) {}
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<(int, String, String?)> _http(String method, String url, {Map<String, String> headers = const {}, Object? body}) async {
    final c = HttpClient()..connectionTimeout = const Duration(seconds: 20);
    try {
      final rq = await c.openUrl(method, Uri.parse(url));
      headers.forEach(rq.headers.set);
      if (body != null) {
        rq.headers.contentType = ContentType.json;
        rq.write(jsonEncode(body));
      }
      final rs = await rq.close().timeout(const Duration(seconds: 40));
      final t = await rs.transform(utf8.decoder).join();
      return (rs.statusCode, t, rs.headers.value('etag'));
    } finally {
      c.close();
    }
  }

  /// document లో మార్పు (merge). విలువలు: _del, _now, inc(n), {'\$set': v}
  static Future<void> _merge(String doc, Map<String, dynamic> patch, {bool admin = true}) async {
    final r = await _http('POST', '$kFilesBase/d/$doc', headers: admin ? await _authH() : const {}, body: patch);
    if (r.$1 != 200) throw Exception('Server ${r.$1}: ${r.$2}');
  }

  static Future<void> _cat2(Map<String, dynamic> patch) async {
    await _merge('config/catalog', {...patch, 'at': _now});
    _catTag = null;
    unawaited(_loadCatalog(force: true));
  }

  static const _del = {'\$del': 1};
  static const _now = {'\$now': 1};
  static Map<String, dynamic> inc(num n) => {'\$inc': n};

  // ───────── Admin ─────────
  static Future<void> checkAdmin() async {
    try {
      final sp = await SharedPreferences.getInstance();
      pin ??= sp.getString('r2_admin_pin');
      if (pin != null) {
        final r = await _http('GET', '$kFilesBase/a/check', headers: _adminH);
        if (r.$1 == 200) {
          admin = true;
        } else if (r.$1 == 403) {
          admin = false;
          pin = null;
          await sp.remove('r2_admin_pin');
        }
        tick.value++;
        return;
      }
    } catch (_) {}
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
    final k = key.trim();
    if (k.isEmpty) return false;
    try {
      final r = await _http('GET', '$kFilesBase/a/check', headers: {'x-admin-pin': k});
      if (r.$1 != 200) return false;
      pin = k;
      (await SharedPreferences.getInstance()).setString('r2_admin_pin', k);
      admin = true;
      ready = true;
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
    await _cat2({'songs': {id: data}});
  }

  /// తరగతి పాఠం (video / PDF) — server లో
  static Future<void> setLesson(String id, Map<String, dynamic> data) async {
    if (!ready) return;
    if (!admin) throw Exception('admin');
    await _cat2({'lessons': {id: data}});
  }

  static Future<void> setOrders(Map<String, double> orders) async {
    if (!ready || !admin || orders.isEmpty) return;
    await _cat2({'songs': {for (final e in orders.entries) e.key: {'order': e.value}}});
  }

  static Future<void> setBanners(Map<String, dynamic> data) async {
    if (!ready || !admin) return;
    await _cat2({'banners': {'\$set': data}});
  }

  /// మొదటి page box బొమ్మ (i: 0 = Audio, 1–5 = Class) — url null అయితే తీసేయి
  /// Admin: ఏదైనా box / భాగం app లో ఆపడం (hide) లేదా మళ్ళీ చూపించడం
  static Future<void> setHidden(String key, bool hide) async {
    if (!ready) throw Exception('offline');
    if (!admin) throw Exception('admin');
    await _cat2({'hide': {key: hide ? true : _del}});
  }

  /// Class లోపలి subject box బొమ్మ — key: 'c1|sub|te'
  static Future<void> setBoxImg(String key, String? url) async {
    if (!ready) throw Exception('offline');
    if (!admin) throw Exception('admin');
    await _cat2({'hub': {key: url ?? _del}});
  }

  static Future<void> setHub(int i, String? url) async {
    if (!ready) throw Exception('offline');
    if (!admin) throw Exception('admin');
    await _cat2({'hub': {'$i': url ?? _del}});
  }

  /// ఫైల్‌ని server కి ఎక్కించి, play / చూపించే link ఇస్తుంది
  static Future<String> upload(String localPath, String folder, {void Function(double)? onProgress}) async {
    final ext = localPath.contains('.') ? localPath.substring(localPath.lastIndexOf('.')).toLowerCase() : '';
    final name = '${DateTime.now().millisecondsSinceEpoch}$ext';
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
    final ref = FirebaseStorage.instance.ref('$folder/$name');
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
    final token = pin != null ? null : (fbReady ? await FirebaseAuth.instance.currentUser?.getIdToken() : null);
    if (token == null && pin == null) throw Exception('Admin login అవ్వలేదు — Admin key తో మళ్ళీ login అవ్వండి.');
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
          if (pin != null) {
            req.headers.set('x-admin-pin', pin!);
          } else {
            req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
          }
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
      final r = await _http('GET', '$kFilesBase/d/stats/views');
      final m = ((jsonDecode(r.$2) as Map)['l'] as Map?) ?? {};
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
      await _merge('stats/views', {
        'l': {id: inc(1)}
      }, admin: false);
    } catch (_) {}
  }

  /// పాట మొదలైతే — ఈ రోజు ఎన్నిసార్లు
  static Future<void> logPlay({required String id, required String title, required int cls, required String sec}) async {
    if (!ready) return;
    try {
      await _merge('stats/${dayKey()}', {
        'plays': inc(1),
        'songs': {
          id: {'plays': inc(1), 'title': title, 'cls': cls, 'sec': sec}
        },
        'classes': {
          'c$cls': {'plays': inc(1)}
        },
      }, admin: false);
    } catch (_) {}
  }

  /// ఎంత సేపు విన్నారు (సెకన్లు)
  static Future<void> logTime({required String id, required int cls, required int secs}) async {
    if (!ready || secs < 3) return;
    try {
      await _merge('stats/${dayKey()}', {
        'secs': inc(secs),
        'songs': {
          id: {'secs': inc(secs)}
        },
        'classes': {
          'c$cls': {'secs': inc(secs)}
        },
      }, admin: false);
    } catch (_) {}
  }

  static Future<Map<String, dynamic>?> stats(String day) async {
    final r = await _http('GET', '$kFilesBase/d/stats/$day', headers: await _authH());
    if (r.$1 != 200) return null;
    return Map<String, dynamic>.from(jsonDecode(r.$2) as Map);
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

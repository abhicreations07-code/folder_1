import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';

import 'cloud.dart';
import 'data.dart';
import 'room_sync.dart';
import 'screens/lists.dart';

/// కొత్త పాట upload చేస్తే అందరి phones కి notification (topic "all").
/// notification నొక్కితే — ఆ పాటే నేరుగా play అవుతుంది.
class Push {
  static bool _done = false;

  static Future<void> init() async {
    if (_done || !Cloud.ready) return;
    _done = true;
    try {
      final fm = FirebaseMessaging.instance;
      await fm.requestPermission(alert: true, badge: true, sound: true);
      await fm.subscribeToTopic('all');
      FirebaseMessaging.onMessageOpenedApp.listen(_open);
      final first = await fm.getInitialMessage();
      if (first != null) Future.delayed(const Duration(milliseconds: 1500), () => _open(first));
      // app తెరిచి ఉన్నప్పుడు వస్తే — పైన చిన్న సందేశం
      FirebaseMessaging.onMessage.listen((m) {
        final ctx = navKey.currentContext;
        final n = m.notification;
        if (ctx == null || n == null) return;
        ScaffoldMessenger.maybeOf(ctx)?.showSnackBar(SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xFF1C2848),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          margin: const EdgeInsets.fromLTRB(14, 0, 14, 90),
          content: Text('${n.title ?? ''}  ${n.body ?? ''}', style: const TextStyle(color: Colors.white)),
          action: m.data['songId'] == null ? null : SnackBarAction(label: 'Play', textColor: const Color(0xFFE9B949), onPressed: () => _open(m)),
        ));
      });
    } catch (_) {}
  }

  static void _open(RemoteMessage m) {
    final id = m.data['songId'];
    final ctx = navKey.currentContext;
    if (id == null || ctx == null) return;
    for (final c in [-2, 1, 2, 3, 4, 5, 0]) {
      for (final s in kSecs) {
        final list = picksOf(c, s.id);
        final i = list.indexWhere((p) => p.song.id == id);
        if (i >= 0) {
          openPlayer(ctx, clsName(c), list, i);
          return;
        }
      }
    }
  }
}

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'cloud.dart';
import 'data.dart';
import 'screens/lists.dart';
import 'screens/player.dart';
import 'ui.dart';

/// యాప్ మొత్తానికి ఒకే navigator — Listen Together లో host పాట మార్చితే player తెరవడానికి
final navKey = GlobalKey<NavigatorState>();

/// Listen Together: room ని గమనిస్తూ, host ప్లే చేసినట్టే ఇక్కడ కూడా
class RoomSync {
  static StreamSubscription? _sub;
  static String? _openedRef;

  static void watch(String code) {
    _sub?.cancel();
    if (!Cloud.ready) return;
    _sub = Cloud.room(code).snapshots().listen((d) => _on(code, d), onError: (_) {});
  }

  static void stop() {
    _sub?.cancel();
    _sub = null;
    _openedRef = null;
  }

  static void _say(String msg) {
    final ctx = navKey.currentContext;
    if (ctx != null) toast(ctx, msg);
  }

  static Map<String, String> _names(Object? m) =>
      m is Map ? {for (final e in m.entries) '${e.key}': '${e.value}'} : <String, String>{};

  static Future<void> _on(String code, DocumentSnapshot<Map<String, dynamic>> d) async {
    final st = Store.I;
    if (st.room != code) return;
    if (!d.exists) {
      if (!st.roomHost) _say('The host ended the room');
      stop();
      st.leaveRoom();
      return;
    }
    final m = d.data()!;
    final members = _names(m['members']);
    final pending = _names(m['pending']);
    final me = Cloud.uid;
    if (!st.roomHost && me != null && !members.containsKey(me) && !pending.containsKey(me)) {
      _say('You were removed from the room');
      stop();
      st.leaveRoom();
      return;
    }
    st.setRoomPeople(members, pending, waiting: me != null && pending.containsKey(me), auto: m['autoApprove'] == true);

    // వినేవాళ్లు: host చెప్పిన పాట, అదే చోటు
    if (st.roomHost || me == null || !members.containsKey(me)) return;
    final ref = m['song'] as String?;
    if (ref == null) return;
    final playing = m['playing'] == true;
    var pos = (m['pos'] as num?)?.toInt() ?? 0;
    final at = (m['at'] as Timestamp?)?.toDate();
    if (playing && at != null) pos += DateTime.now().difference(at).inMilliseconds.clamp(0, 10 * 60 * 1000).toInt();

    if (await PlayerPage.applyRemote(ref, playing, pos)) return;
    if (_openedRef == ref) return;
    final mt = RegExp(r'^c(\d)\|(\w+)#').firstMatch(ref);
    if (mt == null) return;
    final list = picksOf(int.parse(mt.group(1)!), mt.group(2)!);
    final i = list.indexWhere((p) => p.ref == ref);
    final nav = navKey.currentState;
    if (i < 0 || nav == null) return;
    _openedRef = ref;
    nav.push(playerRoute(PlayerPage(title: 'Listen Together', list: list, start: i, startMs: pos, startPlaying: playing)));
  }
}

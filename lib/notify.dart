import 'dart:ui' show Color;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'data.dart';

/// Daily 9 AM phone notification (outside the app) in Telugu: deliveries + promised payments.
class Notify {
  static final _p = FlutterLocalNotificationsPlugin();
  static bool _ok = false;

  static Future<void> init() async {
    try {
      tzdata.initializeTimeZones();
      tz.setLocalLocation(tz.getLocation('Asia/Kolkata'));
      await _p.initialize(const InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher')));
      await _p
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
      _ok = true;
      Store.i.addListener(plan);
      await plan();
    } catch (_) {}
  }

  static List<String> _lines(String d) {
    final bills = Store.i.bills;
    String nm(Bill b) => b.cName.trim().isEmpty ? 'Customer' : b.cName.trim();
    final work = bills.where((b) => b.dDate == d && !b.done).toList();
    final pay = bills.where((b) => b.t.bal > 0 && b.promise == d).toList();
    final l = <String>[];
    if (work.isNotEmpty) {
      l.add('🚚 ఈరోజు ${work.length} డెలివరీలు ఉన్నాయి');
      for (final b in work) {
        l.add('• ${nm(b)} గారికి board ఇవ్వాలి');
      }
    }
    for (final b in pay) {
      l.add('₹ ${nm(b)} గారు ఈరోజు ${inr0(b.t.bal)} ఇస్తామన్నారు');
    }
    return l;
  }

  static Future<void> plan() async {
    if (!_ok) return;
    try {
      await _p.cancelAll();
      final now = tz.TZDateTime.now(tz.local);
      for (var i = 0; i < 10; i++) {
        final day = DateTime(now.year, now.month, now.day + i);
        final lines = _lines(ymd(day));
        if (lines.isEmpty) continue;
        final at = tz.TZDateTime(tz.local, day.year, day.month, day.day, 9);
        if (at.isBefore(now)) continue;
        final body = lines.join('\n');
        await _p.zonedSchedule(
          100 + i,
          'మణిరాజ్ — ఈరోజు పనులు',
          lines.first,
          at,
          NotificationDetails(
            android: AndroidNotificationDetails(
              'today_work',
              'ఈరోజు పనులు',
              channelDescription: 'డెలివరీలు, డబ్బులు ఇస్తామన్నవాళ్ళు',
              importance: Importance.high,
              priority: Priority.high,
              color: const Color(0xFF0B2A6B),
              largeIcon: const DrawableResourceAndroidBitmap('owner_photo'),
              styleInformation: BigTextStyleInformation(body,
                  contentTitle: 'మణిరాజ్ — ఈరోజు పనులు', summaryText: 'Maniraj Flex Printing'),
            ),
          ),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
        );
      }
    } catch (_) {}
  }
}

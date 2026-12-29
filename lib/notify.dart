import 'dart:ui' show Color;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'data.dart';
import 'welcome.dart';
import 'clips.dart';
import 'cloud.dart';
import 'workers.dart';

/// Daily 9 AM phone notification (outside the app) in Telugu: deliveries + promised payments.
class Notify {
  static final _p = FlutterLocalNotificationsPlugin();
  static bool _ok = false;

  static Future<void> init() async {
    if (kIsWeb) return;
    try {
      tzdata.initializeTimeZones();
      tz.setLocalLocation(tz.getLocation('Asia/Kolkata'));
      await _p.initialize(const InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher')),
          onDidReceiveNotificationResponse: (r) => _sayFor(r.payload));
      final launch = await _p.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp == true) {
        Future.delayed(const Duration(seconds: 6), () => _sayFor(launch!.notificationResponse?.payload));
      }
      await _p
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
      _ok = true;
      Store.i.addListener(plan);
      await plan();
    } catch (_) {}
  }

  static String nm(Bill b) => b.cName.trim().isEmpty ? 'Customer' : b.cName.trim();

  static List<P> sayParts(Bill b) => [
        const P('హాయ్ మణిరాజ్.', 'hi', 'Hi Maniraj.'),
        const P('ఇప్పుడు డెలివరీ సమయం అయ్యింది.', 'delivery_now', 'It is delivery time now.'),
        P('${nm(b)} గారికి board ఇవ్వాలి.', null, 'Deliver the board to ${nm(b)}.'),
      ];

  static String sayText(Bill b) => 'హాయ్ మణిరాజ్. ఇప్పుడు ${nm(b)} గారికి board డెలివరీ ఇవ్వాలి.';

  static void _sayFor(String? id) {
    if (id == null || !id.startsWith('bill:')) return;
    final b = Store.i.bills.where((x) => x.id == id.substring(5)).firstOrNull;
    if (b != null) speakParts(sayParts(b));
  }

  static List<String> _lines(String d) {
    final bills = Store.i.bills;
    final work = bills.where((b) => b.dDate == d && !b.done && !b.estimate).toList();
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
      // who has come: every working day at 10:30, on the owner's phone
      if (cloud.owner && ws.list.any((w) => w.code.isNotEmpty)) {
        for (var i = 0; i < 7; i++) {
          final at = tz.TZDateTime(tz.local, now.year, now.month, now.day + i, 10, 30);
          if (at.isBefore(now) || at.weekday == DateTime.sunday) continue;
          await _p.zonedSchedule(
            200 + i,
            'Staff today',
            'Tap to see who has not come yet',
            at,
            const NotificationDetails(
              android: AndroidNotificationDetails('staff_today', 'Staff attendance',
                  channelDescription: 'Who has not come by 10:30',
                  importance: Importance.high,
                  priority: Priority.high,
                  color: Color(0xFF0B2A6B)),
            ),
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
          );
        }
      }
      // delivery-time reminders
      var k = 0;
      for (final b in Store.i.bills) {
        if (b.done || b.estimate || b.dDate.isEmpty || b.dTime.length != 5 || k > 40) continue;
        final dt = parseYmd(b.dDate);
        final at = tz.TZDateTime(tz.local, dt.year, dt.month, dt.day, int.parse(b.dTime.substring(0, 2)),
            int.parse(b.dTime.substring(3, 5)));
        if (at.isBefore(now)) continue;
        final msg = 'ఇప్పుడు ${nm(b)} గారికి board డెలివరీ ఇవ్వాలి';
        await _p.zonedSchedule(
          1000 + k++,
          'హాయ్ మణిరాజ్ ⏰ డెలివరీ సమయం',
          msg,
          at,
          NotificationDetails(
            android: AndroidNotificationDetails(
              'delivery_time',
              'డెలివరీ సమయం',
              channelDescription: 'డెలివరీ సమయానికి గుర్తు',
              importance: Importance.max,
              priority: Priority.max,
              color: const Color(0xFF0B2A6B),
              largeIcon: const DrawableResourceAndroidBitmap('owner_photo'),
              styleInformation: BigTextStyleInformation('$msg\nBill ${b.billNo}${b.cPhone.isNotEmpty ? ' · ${b.cPhone}' : ''}',
                  contentTitle: 'హాయ్ మణిరాజ్ ⏰ డెలివరీ సమయం', summaryText: 'Maniraj Flex Printing'),
            ),
          ),
          payload: 'bill:${b.id}',
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
        );
      }
    } catch (_) {}
  }
}

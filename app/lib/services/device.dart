import 'package:device_calendar/device_calendar.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:geolocator/geolocator.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../logic/day_context.dart';

/// Phone features behind one interface, so screens can be tested without them.
abstract class Device {
  Future<List<CalendarEntry>> eventsOn(DateTime day);
  Future<(double, double)?> location();
  Future<String> timezone();
  Future<void> scheduleMorningReminder(String hhmm);
  Future<void> cancelReminders();
}

class PhoneDevice implements Device {
  final _calendar = DeviceCalendarPlugin();
  final _notifications = FlutterLocalNotificationsPlugin();
  bool _notificationsReady = false;

  @override
  Future<List<CalendarEntry>> eventsOn(DateTime day) async {
    var perm = await _calendar.hasPermissions();
    if (perm.data != true) perm = await _calendar.requestPermissions();
    if (perm.data != true) return const [];
    final cals = await _calendar.retrieveCalendars();
    final start = DateTime(day.year, day.month, day.day);
    final end = start.add(const Duration(days: 1));
    final out = <CalendarEntry>[];
    for (final c in cals.data ?? const <Calendar>[]) {
      if (c.id == null) continue;
      final res = await _calendar.retrieveEvents(c.id, RetrieveEventsParams(startDate: start, endDate: end));
      for (final e in res.data ?? const <Event>[]) {
        if (e.title == null || e.start == null) continue;
        out.add(CalendarEntry(id: e.eventId, title: e.title!, start: e.start!.toLocal()));
      }
    }
    return out;
  }

  @override
  Future<(double, double)?> location() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return null;
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
      if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) return null;
      // City-level accuracy is all the weather needs.
      final p = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(accuracy: LocationAccuracy.low));
      return (p.latitude, p.longitude);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<String> timezone() async => (await FlutterTimezone.getLocalTimezone()).identifier;

  Future<void> _initNotifications() async {
    if (_notificationsReady) return;
    tzdata.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation(await timezone()));
    await _notifications.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(),
      ),
    );
    await _notifications
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
    _notificationsReady = true;
  }

  @override
  Future<void> scheduleMorningReminder(String hhmm) async {
    await _initNotifications();
    final parts = hhmm.split(':').map(int.parse).toList();
    final now = tz.TZDateTime.now(tz.local);
    var at = tz.TZDateTime(tz.local, now.year, now.month, now.day, parts[0], parts[1]);
    if (!at.isAfter(now)) at = at.add(const Duration(days: 1));
    await _notifications.cancel(id: 1);
    await _notifications.zonedSchedule(
      id: 1,
      title: "Today's outfit is ready",
      body: 'Open Dripd to see what to wear.',
      scheduledDate: at,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails('daily_outfit', 'Daily outfit',
            channelDescription: 'A morning reminder with your outfit for the day'),
        iOS: DarwinNotificationDetails(),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  @override
  Future<void> cancelReminders() async {
    await _initNotifications();
    await _notifications.cancelAll();
  }
}

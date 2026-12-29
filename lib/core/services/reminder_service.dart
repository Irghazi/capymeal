import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../../data/models/user_profile.dart';

/// Smart contextual meal & nutrition deficit reminder service.
class ReminderService {
  static final ReminderService instance = ReminderService();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> init() async {
    if (_initialized) return;
    try {
      tz_data.initializeTimeZones();
      const settings = InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(),
      );
      await _plugin.initialize(settings: settings);
      _initialized = true;
    } catch (e) {
      debugPrint('ReminderService.init skipped in headless env: $e');
    }
  }

  Future<void> syncMealReminders(List<ReminderSetting> reminders) async {
    await init();
    if (!_initialized) return;
    try {
      for (var i = 0; i < reminders.length; i++) {
        final item = reminders[i];
        final id = 100 + i;
        if (!item.enabled) {
          await _plugin.cancel(id: id);
          continue;
        }
        final parts = item.timeHm.split(':');
        final hour = int.tryParse(parts.first) ?? 12;
        final minute = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;
        final scheduled = _nextInstanceOfTime(hour, minute);

        await _plugin.zonedSchedule(
          id: id,
          title: 'Waktunya ${_slotTitle(item.mealSlot)}',
          body: 'Yuk cek porsi harianmu di CapyMeal supaya gizimu tetap seimbang.',
          scheduledDate: scheduled,
          notificationDetails: const NotificationDetails(
            android: AndroidNotificationDetails(
              'capymeal_reminders',
              'Pengingat Jadwal Makan',
              channelDescription: 'Pengingat jadwal makan & target gizi harian',
              importance: Importance.defaultImportance,
              priority: Priority.defaultPriority,
            ),
          ),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          matchDateTimeComponents: DateTimeComponents.time,
        );
      }
    } catch (e) {
      debugPrint('ReminderService.syncMealReminders skipped: $e');
    }
  }

  Future<void> sendProteinDeficitNudge({required int missingProteinG}) async {
    if (missingProteinG <= 15) return;
    await init();
    if (!_initialized) return;
    try {
      await _plugin.show(
        id: 201,
        title: 'Pengingat Protein Harian',
        body:
            'Proteinmu masih kurang sekitar ${missingProteinG}g hari ini. Coba tambah telur rebus atau tempe ya!',
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'capymeal_contextual',
            'Pengingat Gizi Kontekstual',
            channelDescription: 'Pengingat lembut jika target protein/kalori kurang',
            importance: Importance.defaultImportance,
          ),
        ),
      );
    } catch (e) {
      debugPrint('ReminderService.sendProteinDeficitNudge skipped: $e');
    }
  }

  tz.TZDateTime _nextInstanceOfTime(int hour, int minute) {
    final now = tz.TZDateTime.now(tz.local);
    var scheduled =
        tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, minute);
    if (scheduled.isBefore(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }
    return scheduled;
  }

  String _slotTitle(String slot) => switch (slot) {
        'breakfast' => 'Sarapan',
        'lunch' => 'Makan Siang',
        'dinner' => 'Makan Malam',
        _ => 'Makan',
      };
}

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../features/products/domain/product.dart';
import '../db/app_database.dart';
import '../strings.dart';

/// Jam pengingat belanja subuh. `null` berarti dimatikan.
typedef ReminderTime = ({int hour, int minute});

/// Pengingat dibuat ulang setiap kali data barang disinkronkan, jadi isinya
/// mengikuti data terakhir di HP. Lihat prd-frontend.md bagian 6.9.
class Reminders {
  Reminders(this._db);

  final AppDatabase _db;
  final _plugin = FlutterLocalNotificationsPlugin();
  Future<void>? _ready;

  static const _key = 'reminder.time';
  static const _id = 1;
  static const ReminderTime defaultTime = (hour: 4, minute: 30);

  Future<void> _init() => _ready ??= _plugin.initialize(
    settings: const InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    ),
  );

  Future<void> askPermission() async {
    await _init();
    await _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.requestNotificationsPermission();
  }

  Future<ReminderTime?> readTime() async {
    final saved = await _db.readValue(_key);
    if (saved == null) return defaultTime;
    final parts = saved.split(':').map(int.tryParse).toList();
    return switch (parts) {
      [final hour?, final minute?] => (hour: hour, minute: minute),
      _ => null,
    };
  }

  Future<void> writeTime(ReminderTime? time) => _db.writeValue(
    _key,
    time == null ? 'off' : '${time.hour}:${time.minute}',
  );

  /// Menjadwalkan yang berikutnya, atau menghapusnya kalau semua stok aman.
  Future<void> schedule(Iterable<Product> products) async {
    final time = await readTime();
    var low = 0;
    var selling = 0;
    for (final product in products) {
      if (product.isArchived) continue;
      if (product.status != StockStatus.ok) low++;
      if (product.needsSelling) selling++;
    }
    await _init();
    if (time == null || low + selling == 0) {
      await _plugin.cancel(id: _id);
      return;
    }
    await _plugin.zonedSchedule(
      id: _id,
      title: S.reminderTitle,
      body: S.reminderBody(low, selling),
      scheduledDate: tz.TZDateTime.from(nextAt(time, DateTime.now()), tz.UTC),
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails('belanja', S.dawnReminder),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    );
  }

  Future<void> cancel() async {
    await _init();
    await _plugin.cancel(id: _id);
  }

  static DateTime nextAt(ReminderTime time, DateTime now) {
    final today = DateTime(
      now.year,
      now.month,
      now.day,
      time.hour,
      time.minute,
    );
    return today.isAfter(now)
        ? today
        : DateTime(now.year, now.month, now.day + 1, time.hour, time.minute);
  }
}

final remindersProvider = Provider<Reminders>(
  (ref) => Reminders(ref.watch(databaseProvider)),
);

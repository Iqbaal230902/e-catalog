import 'dart:convert';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../features/products/domain/product.dart';
import '../db/app_database.dart';
import '../router/routes.dart';
import '../strings.dart';
import 'notice_log.dart';
import 'notices.dart';
import 'opening_hours.dart';

/// Pengaturan notifikasi. Berlaku untuk HP ini saja.
class ReminderSettings {
  const ReminderSettings({
    this.dawn = defaultDawn,
    this.hours = const OpeningHours(),
    this.warnsAttention = true,
    this.sumsUpAtClose = true,
  });

  static const ClockTime defaultDawn = (hour: 4, minute: 30);

  /// Jam pengingat belanja subuh. `null` berarti dimatikan.
  final ClockTime? dawn;
  final OpeningHours hours;
  final bool warnsAttention;
  final bool sumsUpAtClose;

  ReminderSettings copyWith({
    ClockTime? Function()? dawn,
    OpeningHours? hours,
    bool? warnsAttention,
    bool? sumsUpAtClose,
  }) => ReminderSettings(
    dawn: dawn == null ? this.dawn : dawn(),
    hours: hours ?? this.hours,
    warnsAttention: warnsAttention ?? this.warnsAttention,
    sumsUpAtClose: sumsUpAtClose ?? this.sumsUpAtClose,
  );
}

/// Notifikasi dibuat di HP, tanpa server. Dihitung ulang setiap data
/// disinkronkan, jadi isinya mengikuti data terakhir. Lihat prd-frontend.md
/// bagian 6.14.
class Reminders {
  Reminders(this._db) : _log = NoticeLog(_db);

  final AppDatabase _db;
  final NoticeLog _log;
  final _plugin = FlutterLocalNotificationsPlugin();
  Future<void>? _ready;
  Future<void> _last = Future.value();

  static const _dawnKey = '${AppDatabase.phonePrefix}reminder.time';
  static const _oldDawnKey = 'reminder.time';
  static const _hoursKey = '${AppDatabase.phonePrefix}hours';
  static const _attentionKey = '${AppDatabase.phonePrefix}attention';
  static const _closingKey = '${AppDatabase.phonePrefix}closing';
  static const _askedKey = '${AppDatabase.phonePrefix}asked';

  /// Terikat pada barang warung, jadi ikut terhapus saat keluar.
  static const _seenKey = 'attention.seen';

  // Ditambah nomor hari: menjadwalkan besok tidak menghapus notifikasi hari ini
  // yang ditunda sebentar oleh Android.
  static const _attentionId = 2;
  static const _closingId = 10;
  static const _dawnId = 20;

  /// Nomor pengingat subuh di versi lama.
  static const _oldDawnId = 1;

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  Future<void> _init() => _ready ??= _plugin.initialize(
    settings: const InitializationSettings(
      android: AndroidInitializationSettings('ic_notification'),
    ),
  );

  Future<void> askPermission() async {
    await _init();
    await _android?.requestNotificationsPermission();
  }

  /// Android 14 ke atas tidak memberi izin ini sejak awal. Tanpa izin, jadwal
  /// bisa mundur sampai satu jam.
  Future<bool> isOnTime() async {
    await _init();
    return await _android?.canScheduleExactNotifications() ?? false;
  }

  /// Membuka halaman izin alarm di setelan HP.
  Future<void> askOnTime() async {
    await _init();
    await _android?.requestExactAlarmsPermission();
  }

  Future<AndroidScheduleMode> _mode() async => await isOnTime()
      ? AndroidScheduleMode.exactAllowWhileIdle
      : AndroidScheduleMode.inexactAllowWhileIdle;

  /// Sekali saja di tiap HP. Sesudahnya lewat Pengaturan.
  Future<void> askOnce() async {
    if (await _db.readValue(_askedKey) != null) return;
    await _db.writeValue(_askedKey, 'ya');
    await askPermission();
  }

  Future<ReminderSettings> read() async {
    final dawn =
        await _db.readValue(_dawnKey) ?? await _db.readValue(_oldDawnKey);
    return ReminderSettings(
      dawn: dawn == null ? ReminderSettings.defaultDawn : parseClock(dawn),
      hours: OpeningHours.parse(await _db.readValue(_hoursKey)),
      warnsAttention: await _db.readValue(_attentionKey) != 'off',
      sumsUpAtClose: await _db.readValue(_closingKey) != 'off',
    );
  }

  Future<void> write(ReminderSettings settings) async {
    final dawn = settings.dawn;
    await _db.writeValue(_dawnKey, dawn == null ? 'off' : encodeClock(dawn));
    await _db.writeValue(_hoursKey, settings.hours.encode());
    await _db.writeValue(_attentionKey, settings.warnsAttention ? 'on' : 'off');
    await _db.writeValue(_closingKey, settings.sumsUpAtClose ? 'on' : 'off');
    // Jadwal dengan jam lama tidak boleh tersisa.
    await _cancelScheduled();
  }

  /// Memberi tahu barang yang baru perlu perhatian, lalu menjadwalkan
  /// pengingat subuh dan rekap jam tutup berikutnya.
  Future<void> schedule(Iterable<Product> products, {required bool isOwner}) {
    // Bergiliran, supaya satu kejadian tidak diberitahukan dua kali.
    return _last = _last
        .catchError((_) {})
        .then((_) => _schedule(products.toList(), isOwner: isOwner));
  }

  Future<void> _schedule(
    List<Product> products, {
    required bool isOwner,
  }) async {
    final settings = await read();
    final now = DateTime.now();
    await _init();
    await _plugin.cancel(id: _oldDawnId);
    await _scheduleDawn(products, settings.dawn, now);
    if (!isOwner) return;
    if (settings.sumsUpAtClose) await _scheduleClosing(settings.hours, now);
    if (settings.warnsAttention && settings.hours.isOpen(now)) {
      await _warnAttention(products);
    }
  }

  Future<void> _scheduleDawn(
    List<Product> products,
    ClockTime? time,
    DateTime now,
  ) async {
    if (time == null) return;
    final next = nextAt(time, now);
    final levels = attentionOf(products).values;
    final low = levels.where((level) => level.stock > 0).length;
    final selling = levels.where((level) => level.expiry > 0).length;
    if (low + selling == 0) {
      await _log.plan(NoticeKind.belanja, next, null);
      await _plugin.cancel(id: _dawnId + next.weekday);
      return;
    }
    final Notice notice = (
      title: S.reminderTitle,
      body: S.reminderBody(low, selling),
      route: low > 0 ? Routes.restock : Routes.expiring,
    );
    await _log.plan(NoticeKind.belanja, next, notice);
    await _plugin.zonedSchedule(
      id: _dawnId + next.weekday,
      title: notice.title,
      body: notice.body,
      scheduledDate: tz.TZDateTime.from(next, tz.UTC),
      notificationDetails: _details(NoticeKind.belanja, S.dawnReminder),
      androidScheduleMode: await _mode(),
    );
  }

  Future<void> _scheduleClosing(OpeningHours hours, DateTime now) async {
    final next = hours.nextClose(now);
    final saved = await _db.readValue('cache:/dashboard');
    final cache = saved == null
        ? null
        : jsonDecode(saved) as Map<String, dynamic>;
    final notice = closingNotice(
      (cache?['response'] as Map<String, dynamic>?)?['data']
          as Map<String, dynamic>?,
      day: next,
      loadedAt: cache == null
          ? null
          : DateTime.parse(cache['at'] as String).toLocal(),
    );
    await _log.plan(NoticeKind.tutup, next, notice);
    await _plugin.zonedSchedule(
      id: _closingId + next.weekday,
      title: notice.title,
      body: notice.body,
      scheduledDate: tz.TZDateTime.from(next, tz.UTC),
      notificationDetails: _details(
        NoticeKind.tutup,
        S.closingSummary,
        body: notice.body,
      ),
      androidScheduleMode: await _mode(),
    );
  }

  Future<void> _warnAttention(List<Product> products) async {
    final saved = await _db.readValue(_seenKey);
    final Attention seen = {
      if (saved != null)
        for (final MapEntry(:key, :value)
            in (jsonDecode(saved) as Map<String, dynamic>).entries)
          if (value case [final int stock, final int expiry])
            key: (stock: stock, expiry: expiry),
    };
    if (attentionNotice(seen, products) case final notice?) {
      // Tanpa izin notifikasi pun tetap tercatat di daftar.
      await _log.add(NoticeKind.perhatian, DateTime.now(), notice);
      await _plugin.show(
        id: _attentionId,
        title: notice.title,
        body: notice.body,
        notificationDetails: _details(
          NoticeKind.perhatian,
          S.attentionAlert,
          body: notice.body,
        ),
      );
    }
    await _db.writeValue(
      _seenKey,
      jsonEncode({
        for (final MapEntry(:key, :value) in attentionOf(products).entries)
          key: [value.stock, value.expiry],
      }),
    );
  }

  /// `private`: angka uang disembunyikan di layar terkunci sesuai setelan HP.
  NotificationDetails _details(NoticeKind kind, String name, {String? body}) =>
      NotificationDetails(
        android: AndroidNotificationDetails(
          kind.name,
          name,
          visibility: NotificationVisibility.private,
          styleInformation: body == null ? null : BigTextStyleInformation(body),
        ),
      );

  Future<void> _cancelScheduled() async {
    await _log.dropPlanned();
    await _init();
    for (var day = DateTime.monday; day <= DateTime.sunday; day++) {
      await _plugin.cancel(id: _closingId + day);
      await _plugin.cancel(id: _dawnId + day);
    }
  }

  /// Setelah keluar: termasuk yang sudah tampil, karena berisi angka warung.
  Future<void> cancel() async {
    await _init();
    await _plugin.cancelAll();
  }
}

final remindersProvider = Provider<Reminders>(
  (ref) => Reminders(ref.watch(databaseProvider)),
);

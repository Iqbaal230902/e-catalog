import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/data/session.dart';
import '../db/app_database.dart';
import 'notices.dart';

/// Jenis notifikasi. Namanya juga menjadi kanal notifikasi Android.
enum NoticeKind { perhatian, tutup, belanja }

class LoggedNotice {
  const LoggedNotice({
    required this.kind,
    required this.at,
    required this.title,
    required this.body,
    required this.route,
  });

  factory LoggedNotice.fromJson(Map<String, dynamic> json) => LoggedNotice(
    kind: NoticeKind.values.byName(json['kind'] as String),
    at: DateTime.parse(json['at'] as String).toLocal(),
    title: json['title'] as String,
    body: json['body'] as String,
    route: json['route'] as String,
  );

  final NoticeKind kind;
  final DateTime at;
  final String title;
  final String body;

  /// Layar yang dibuka saat diketuk.
  final String route;

  Map<String, dynamic> toJson() => {
    'kind': kind.name,
    'at': at.toUtc().toIso8601String(),
    'title': title,
    'body': body,
    'route': route,
  };
}

/// Notifikasi yang sudah masuk, ditambah yang masih dijadwalkan. Aplikasi tidak
/// diberi tahu saat jadwal tampil, jadi yang waktunya sudah lewat dianggap
/// sudah masuk. Terikat pada akun: terhapus saat keluar.
class NoticeLog {
  NoticeLog(this._db);

  final AppDatabase _db;

  static const _key = 'notices';
  static const _readKey = 'notices.readAt';
  static const _most = 50;

  Future<void> add(NoticeKind kind, DateTime at, Notice notice) => _change(
    (all) => [
      ...all,
      LoggedNotice(
        kind: kind,
        at: at,
        title: notice.title,
        body: notice.body,
        route: notice.route,
      ),
    ],
  );

  /// Mengganti jadwal sejenis yang belum tampil. `null` membatalkannya.
  Future<void> plan(NoticeKind kind, DateTime at, Notice? notice) =>
      _db.transaction(() async {
        final now = DateTime.now();
        await _change(
          (all) => [
            for (final item in all)
              if (item.kind != kind || !item.at.isAfter(now)) item,
          ],
        );
        if (notice != null) await add(kind, at, notice);
      });

  /// Membatalkan semua yang belum tampil.
  Future<void> dropPlanned() {
    final now = DateTime.now();
    return _change(
      (all) => [
        for (final item in all)
          if (!item.at.isAfter(now)) item,
      ],
    );
  }

  /// Yang sudah masuk, terbaru di atas.
  Stream<List<LoggedNotice>> watch() => _db.watchValue(_key).map((saved) {
    final now = DateTime.now();
    return [
      for (final item in _parse(saved))
        if (!item.at.isAfter(now)) item,
    ]..sort((a, b) => b.at.compareTo(a.at));
  });

  Stream<DateTime?> watchReadAt() => _db
      .watchValue(_readKey)
      .map((saved) => saved == null ? null : DateTime.parse(saved).toLocal());

  Future<void> markRead() =>
      _db.writeValue(_readKey, DateTime.now().toUtc().toIso8601String());

  Future<void> _change(
    List<LoggedNotice> Function(List<LoggedNotice> all) change,
  ) => _db.transaction(() async {
    final all = change(_parse(await _db.readValue(_key)))
      ..sort((a, b) => b.at.compareTo(a.at));
    await _db.writeValue(
      _key,
      jsonEncode([for (final item in all.take(_most)) item.toJson()]),
    );
  });

  static List<LoggedNotice> _parse(String? saved) => [
    if (saved != null)
      for (final item
          in (jsonDecode(saved) as List).cast<Map<String, dynamic>>())
        LoggedNotice.fromJson(item),
  ];
}

final noticeLogProvider = Provider<NoticeLog>(
  (ref) => NoticeLog(ref.watch(databaseProvider)),
);

final noticesProvider = StreamProvider<List<LoggedNotice>>((ref) {
  final userId = ref.watch(accountProvider.select((a) => a?.userId));
  if (userId == null) return Stream.value(const []);
  return ref.watch(noticeLogProvider).watch();
});

final _readAtProvider = StreamProvider<DateTime?>((ref) {
  ref.watch(accountProvider.select((a) => a?.userId));
  return ref.watch(noticeLogProvider).watchReadAt();
});

/// Yang belum dilihat di daftar notifikasi.
final unreadNoticesProvider = Provider<int>((ref) {
  final readAt = ref.watch(_readAtProvider);
  if (!readAt.hasValue) return 0;
  return (ref.watch(noticesProvider).value ?? const <LoggedNotice>[])
      .where((item) => readAt.value == null || item.at.isAfter(readAt.value!))
      .length;
});

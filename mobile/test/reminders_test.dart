import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stokwarung/core/format/format.dart';
import 'package:stokwarung/core/db/app_database.dart';
import 'package:stokwarung/core/router/app_router.dart';
import 'package:stokwarung/core/router/routes.dart';
import 'package:stokwarung/core/strings.dart';
import 'package:stokwarung/core/sync/notice_log.dart';
import 'package:stokwarung/core/sync/notices.dart';
import 'package:stokwarung/core/sync/opening_hours.dart';
import 'package:stokwarung/core/sync/reminders.dart';
import 'package:stokwarung/features/auth/data/session.dart';
import 'package:stokwarung/features/products/domain/product.dart';

import 'support/harness.dart';

Product product(String id, {String stock = '10', int? expiresIn}) =>
    Product.fromJson({
      ...productJson(id, id),
      'kind': 'FRESH',
      'stockQty': stock,
      'minStock': '2',
      'nearestExpiry': expiresIn == null
          ? null
          : isoDate(DateUtils.addDaysToDate(DateTime.now(), expiresIn)),
    });

void main() {
  setUpAll(loadAppFont);

  group('jam buka', () {
    // 28 Des 2026 hari Senin.
    const hours = OpeningHours(days: {1, 2, 3, 4, 5, 6});

    test('buka hanya di jam dan hari buka', () {
      expect(hours.isOpen(DateTime(2026, 12, 28, 5, 59)), isFalse);
      expect(hours.isOpen(DateTime(2026, 12, 28, 6)), isTrue);
      expect(hours.isOpen(DateTime(2026, 12, 28, 21)), isFalse);
      expect(hours.isOpen(DateTime(2026, 12, 27, 12)), isFalse);
    });

    test('jam tutup berikutnya melewati hari libur', () {
      expect(
        hours.nextClose(DateTime(2026, 12, 28, 20)),
        DateTime(2026, 12, 28, 21),
      );
      expect(
        hours.nextClose(DateTime(2026, 12, 26, 21)),
        DateTime(2026, 12, 28, 21),
      );
    });

    test('disimpan utuh, dan yang rusak kembali ke nilai awal', () {
      final saved = hours.copyWith(close: (hour: 17, minute: 5)).encode();
      final read = OpeningHours.parse(saved);
      expect(read.close, (hour: 17, minute: 5));
      expect(read.days, hours.days);
      expect(OpeningHours.parse('21:0|6:0|1').close, (hour: 21, minute: 0));
      expect(OpeningHours.parse('rusak').days, hasLength(7));
    });
  });

  group('barang perlu perhatian', () {
    test('hanya yang baru atau memburuk', () {
      final before = [product('Cabai', stock: '1'), product('Tahu')];
      final seen = attentionOf(before);
      expect(attentionNotice(seen, before), isNull);
      expect(
        attentionNotice(seen, [product('Cabai', stock: '0'), before[1]])?.title,
        'Cabai habis',
      );
      // Membaik dari habis ke menipis bukan kabar baru.
      final out = attentionOf([product('Cabai', stock: '0')]);
      expect(attentionNotice(out, [before[0]]), isNull);
    });

    test('tanggal didahulukan, dan daftar panjang diringkas', () {
      expect(
        attentionNotice({}, [
          product('Tahu', stock: '1', expiresIn: -1),
        ])?.title,
        'Tahu lewat tanggal',
      );
      final many = attentionNotice({}, [
        for (var i = 1; i <= 6; i++) product('B$i', stock: '0'),
      ]);
      expect(many?.title, '6 barang perlu perhatian');
      expect(many?.body, endsWith('B4 habis, +2 lainnya'));
      expect(attentionNotice({}, [product('Aman')]), isNull);
    });
  });

  group('rekap tutup', () {
    final day = DateTime(2026, 12, 28, 21);
    final at = DateTime(2026, 12, 28, 20, 45);
    Map<String, dynamic> dashboard({int count = 37, int? profit = 98500}) => {
      'date': '2026-12-28',
      'sales': {'amount': 412000, 'count': count, 'creditAmount': 62000},
      'grossProfit': profit,
    };

    test('berisi penjualan, laba, kasbon, dan jam data', () {
      final notice = closingNotice(dashboard(), day: day, loadedAt: at);
      expect(notice.title, 'Penjualan hari ini Rp412.000');
      expect(
        notice.body,
        '37 transaksi · Laba kotor Rp98.500 · Kasbon baru Rp62.000 · '
        'Data pukul 20.45',
      );
    });

    test('data kemarin tidak dipakai untuk hari ini', () {
      final notice = closingNotice(
        dashboard(),
        day: DateTime(2026, 12, 29, 21),
        loadedAt: at,
      );
      expect(notice.body, S.closingUnknown);
      expect(
        closingNotice(null, day: day, loadedAt: null).body,
        S.closingUnknown,
      );
    });

    test('hari tanpa penjualan', () {
      expect(
        closingNotice(dashboard(count: 0), day: day, loadedAt: at).body,
        startsWith(S.closingEmpty),
      );
    });
  });

  testWidgets('hari buka tersimpan, dan tidak bisa kosong', (tester) async {
    final app = await openApp(
      tester,
      warungServer(),
      session: sessionJson(),
      route: Routes.settings,
    );
    final reminders = app.container.read(remindersProvider) as SilentReminders;
    await tester.scrollUntilVisible(
      find.text('Min'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('Min'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Min'));
    await tester.pumpAndSettle();
    expect(reminders.written?.hours.days, {1, 2, 3, 4, 5, 6});
    for (final day in S.shortDays.take(6)) {
      await tester.ensureVisible(find.text(day));
      await tester.pumpAndSettle();
      await tester.tap(find.text(day));
      await tester.pumpAndSettle();
    }
    expect(reminders.written?.hours.days, {6});
  });

  testWidgets('barang habis terbaca walau layar lain menutupi tab', (
    tester,
  ) async {
    final app = await openApp(tester, warungServer(), session: sessionJson());
    app.container.read(routerProvider).push(Routes.settings);
    await tester.pumpAndSettle();
    final reminders = app.container.read(remindersProvider) as SilentReminders;
    Product cabai() => reminders.latest.firstWhere((p) => p.id == 'p1');
    expect(cabai().status, isNot(StockStatus.out));
    await app.database
        .into(app.database.productRows)
        .insertOnConflictUpdate(
          ProductRowsCompanion.insert(
            id: 'p1',
            payload: jsonEncode(productJson('p1', 'Cabai Rawit', stock: '0')),
          ),
        );
    await tester.pumpAndSettle();
    expect(cabai().status, StockStatus.out);
  });

  group('daftar notifikasi', () {
    const notice = (title: 'Cabai habis', body: '', route: Routes.restock);
    final now = DateTime.now();
    final past = now.subtract(const Duration(minutes: 5));
    final future = now.add(const Duration(hours: 1));

    test('jadwal diganti, yang sudah masuk tetap ada', () async {
      final app = Harness(warungServer());
      addTearDown(app.dispose);
      final log = NoticeLog(app.database);
      Future<List<Object?>> saved() async =>
          jsonDecode((await app.database.readValue('notices'))!) as List;
      await log.add(NoticeKind.tutup, past, notice);
      await log.plan(NoticeKind.tutup, future, notice);
      await log.plan(NoticeKind.tutup, future, notice);
      expect(await log.watch().first, hasLength(1));
      expect(await saved(), hasLength(2));
      await log.dropPlanned();
      expect(await saved(), hasLength(1));
    });

    testWidgets('lonceng menghitung yang baru, lalu kosong setelah dibuka', (
      tester,
    ) async {
      final app = await openApp(tester, warungServer(), session: sessionJson());
      final log = app.container.read(noticeLogProvider);
      await log.add(NoticeKind.perhatian, past, notice);
      await log.plan(NoticeKind.tutup, future, (
        title: 'Belum waktunya',
        body: '',
        route: Routes.reports,
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('1 notifikasi baru'));
      await tester.pumpAndSettle();
      expect(find.text('Cabai habis'), findsOneWidget);
      expect(find.textContaining('Baru · '), findsOneWidget);
      expect(find.text('Belum waktunya'), findsNothing);
      await tester.tap(find.text('Cabai habis'));
      await tester.pumpAndSettle();
      expect(find.text(S.restockTitle), findsWidgets);
      app.container.read(routerProvider).go(Routes.home);
      await tester.pumpAndSettle();
      expect(find.byTooltip(S.notifications), findsOneWidget);
    });
  });

  test('keluar menghapus notifikasi, bukan jam buka', () async {
    final app = Harness(warungServer(), session: sessionJson());
    addTearDown(app.dispose);
    await app.start();
    final reminders = app.container.read(remindersProvider) as SilentReminders;
    await app.database.writeValue('phone.hours', '7:0|17:0|1');
    await app.database.writeValue('attention.seen', '{}');
    await app.container.read(sessionProvider.notifier).logout();
    expect(reminders.cancelled, 1);
    expect((await reminders.read()).hours.close, (hour: 17, minute: 0));
    expect(await app.database.readValue('attention.seen'), isNull);
  });
}

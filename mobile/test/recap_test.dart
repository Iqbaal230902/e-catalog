import 'package:flutter_test/flutter_test.dart';
import 'package:stokwarung/core/router/routes.dart';
import 'package:stokwarung/core/strings.dart';
import 'package:stokwarung/features/reports/data/report_provider.dart';
import 'package:stokwarung/features/reports/domain/recap.dart';

import 'support/harness.dart';

DayTotal day(int date, int sales, int profit) =>
    (date: DateTime(2026, 12, date), sales: sales, profit: profit);

void main() {
  setUpAll(loadAppFont);

  test('rata-rata melewati hari tutup, termasuk hari rugi', () {
    expect(
      averageProfit([day(1, 10000, 3000), day(2, 0, 0), day(3, 5000, -1000)]),
      1000,
    );
    expect(averageProfit([day(1, 0, 0)]), isNull);
  });

  test('hari paling untung perlu pembanding dan laba di atas nol', () {
    expect(bestDay([day(1, 10, 3), day(2, 20, 5)])?.date.day, 2);
    expect(bestDay([day(1, 10, 3), day(2, 0, 0)]), isNull);
    expect(bestDay([day(1, 10, -3), day(2, 10, -1)]), isNull);
  });

  test('laba per Rp10.000 dibulatkan ke Rp100', () {
    expect(profitPerTenThousand(2740000, 670000), 2400);
    expect(profitPerTenThousand(10000, -500), -500);
    expect(profitPerTenThousand(0, 0), isNull);
  });

  test(
    'rincian per hari sampai 14 hari, lalu per minggu dari yang terbaru',
    () {
      List<DayTotal> days(int count) => [
        for (var i = 1; i <= count; i++) day(i, 1000, 100),
      ];
      expect(periodTotals(days(14)), hasLength(14));
      final weeks = periodTotals(days(30));
      expect(weeks, hasLength(5));
      expect((weeks.first.from.day, weeks.first.to.day), (24, 30));
      expect((weeks.last.from.day, weeks.last.to.day), (1, 2));
      expect(weeks.fold(0, (sum, week) => sum + week.profit), 3000);
    },
  );

  test('pembanding sama panjang dan tidak bertumpuk', () {
    final previous = previousRange((
      from: DateTime(2027, 1, 1),
      to: DateTime(2027, 1, 7),
    ));
    expect(previous.from, DateTime(2026, 12, 25));
    expect(previous.to, DateTime(2026, 12, 31));
  });

  testWidgets('pemilik membuka rekap dari Beranda', (tester) async {
    await openApp(
      tester,
      warungServer(),
      session: sessionJson(),
      route: Routes.home,
    );
    await tester.tap(find.text(S.seeRecap));
    await tester.pumpAndSettle();
    expect(find.text('Laba naik Rp120.000'), findsOneWidget);
    expect(find.text('7 hari sebelumnya Rp550.000'), findsOneWidget);
    await tester.tap(find.text(S.reportRanges.first));
    await tester.pumpAndSettle();
    expect(find.text('Laba kemarin Rp550.000'), findsOneWidget);
  });

  testWidgets('penjaga tidak melihat pintu ke rekap laba', (tester) async {
    await openApp(
      tester,
      warungServer(role: 'STAFF'),
      session: sessionJson(role: 'STAFF'),
      route: Routes.home,
    );
    expect(find.text(S.mySalesToday), findsOneWidget);
    expect(find.text(S.seeRecap), findsNothing);
  });
}

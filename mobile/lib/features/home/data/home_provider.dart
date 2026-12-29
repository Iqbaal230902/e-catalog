import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/dummy/dummy_data.dart';
import '../../../core/format/format.dart';
import '../../../core/strings.dart';
import '../../auth/data/session.dart';
import '../../debts/data/customers_provider.dart';
import '../../history/data/records_provider.dart';
import '../../history/domain/record.dart';
import '../../../core/dummy/sample_providers.dart';
import '../../products/domain/product.dart';

class HomeSummary {
  const HomeSummary({
    required this.sales,
    required this.salesCount,
    required this.yesterday,
    required this.cashIn,
    required this.newDebt,
    required this.pending,
    required this.expired,
    required this.expiring,
    required this.outOrLow,
    required this.debtTotal,
    required this.debtors,
    this.grossProfit,
  });

  final int sales;
  final int salesCount;
  final int yesterday;
  final int cashIn;
  final int newDebt;
  final int pending;
  final int expired;
  final int expiring;
  final int outOrLow;
  final int debtTotal;
  final int debtors;

  /// `null` untuk penjaga.
  final int? grossProfit;
}

final warungNameProvider = Provider<String>(
  (ref) => ref.watch(accountProvider)?.warungName ?? S.appName,
);

final homeProvider = Provider<HomeSummary>((ref) {
  final now = DateTime.now();
  final records = ref.watch(recordsProvider).where((r) => !r.isVoided);
  final products = ref.watch(sampleProductsProvider);
  final debts = ref.watch(customersProvider).where((c) => c.balance > 0);

  Iterable<Record> salesOn(int daysAgo) => records.where(
    (r) => r.type == RecordType.sale && daysBetween(r.at, now) == daysAgo,
  );
  int sum(Iterable<int> values) => values.fold(0, (a, b) => a + b);

  final today = salesOn(0);
  final payments = records.where(
    (r) => r.type == RecordType.payment && daysBetween(r.at, now) == 0,
  );
  final selling = products.where((p) => p.needsSelling);
  return HomeSummary(
    sales: sum(today.map((r) => r.amount)),
    salesCount: today.length,
    yesterday: sum(salesOn(1).map((r) => r.amount)),
    cashIn:
        sum(today.map((r) => r.amount - r.debt)) +
        sum(payments.map((r) => r.amount)),
    newDebt: sum(today.map((r) => r.debt)),
    pending: records.where((r) => r.isPending).length,
    expired: selling.where((p) => p.expiresInDays! < 0).length,
    expiring: selling.where((p) => p.expiresInDays! >= 0).length,
    outOrLow: products.where((p) => p.status != StockStatus.ok).length,
    debtTotal: sum(debts.map((c) => c.balance)),
    debtors: debts.length,
    grossProfit: ref.watch(isOwnerProvider) ? dummyGrossProfitToday : null,
  );
});

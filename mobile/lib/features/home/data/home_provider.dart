import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/strings.dart';
import '../../../core/sync/cached_api.dart';
import '../../auth/data/session.dart';

/// `GET /dashboard`. Yang bertanda `null` tidak dikirim ke penjaga.
class HomeSummary {
  const HomeSummary({
    required this.sales,
    required this.salesCount,
    required this.yesterday,
    required this.cashIn,
    required this.newDebt,
    required this.expired,
    required this.expiring,
    required this.outOrLow,
    this.debtTotal,
    this.debtors,
    this.grossProfit,
  });

  factory HomeSummary.fromJson(Json json) {
    final sales = json['sales'] as Json;
    final counts = json['counts'] as Json;
    final debt = json['debt'] as Json?;
    return HomeSummary(
      sales: sales['amount'] as int,
      salesCount: sales['count'] as int,
      yesterday: sales['yesterdayAmount'] as int,
      newDebt: sales['creditAmount'] as int,
      cashIn: json['cashIn'] as int,
      expired: counts['expired'] as int,
      expiring: counts['expiring'] as int,
      outOrLow: (counts['out'] as int) + (counts['low'] as int),
      debtTotal: debt?['total'] as int?,
      debtors: debt?['customerCount'] as int?,
      grossProfit: json['grossProfit'] as int?,
    );
  }

  final int sales;
  final int salesCount;
  final int yesterday;
  final int cashIn;
  final int newDebt;
  final int expired;
  final int expiring;
  final int outOrLow;
  final int? debtTotal;
  final int? debtors;
  final int? grossProfit;

  bool get isCalm =>
      expired + expiring + outOrLow == 0 && (debtTotal ?? 0) == 0;
}

final warungNameProvider = Provider<String>(
  (ref) => ref.watch(accountProvider)?.warungName ?? S.appName,
);

final homeProvider = StreamProvider<Loaded<HomeSummary>>((ref) {
  final userId = ref.watch(accountProvider.select((a) => a?.userId));
  if (userId == null) return const Stream.empty();
  ref.watch(serverVersionProvider);
  return ref
      .watch(cachedApiProvider)
      .watch('/dashboard')
      .map(
        (loaded) => loaded.map(
          (response) => HomeSummary.fromJson(response['data'] as Json),
        ),
      );
});

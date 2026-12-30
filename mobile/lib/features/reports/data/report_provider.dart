import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/format/format.dart';
import '../../../core/network/api_client.dart';
import '../../../core/sync/cached_api.dart';
import '../domain/recap.dart';

typedef ReportRange = ({DateTime from, DateTime to});

/// Rentang sama panjang tepat sebelumnya, untuk pembanding.
ReportRange previousRange(ReportRange range) {
  final days = daysBetween(range.from, range.to) + 1;
  DateTime back(DateTime date) =>
      DateTime(date.year, date.month, date.day - days);
  return (from: back(range.from), to: back(range.to));
}

class Report {
  Report.fromJson(Json json)
    : sales = json['salesAmount'] as int,
      salesCount = json['salesCount'] as int,
      grossProfit = json['grossProfit'] as int,
      cashIn = json['cashIn'] as int,
      newDebt = json['creditSales'] as int,
      adjustment = json['adjustmentCost'] as int,
      writeOff = json['writeOffAmount'] as int,
      net = json['netAfterLoss'] as int,
      waste = [
        for (final item in (json['wasteByReason'] as List).cast<Json>())
          (reason: item['reason'] as String, cost: item['cost'] as int),
      ],
      days = [
        for (final item in (json['daily'] as List).cast<Json>())
          (
            date: DateTime.parse(item['date'] as String),
            sales: item['salesAmount'] as int,
            profit: item['grossProfit'] as int,
          ),
      ];

  final int sales;
  final int salesCount;
  final int grossProfit;
  final int cashIn;
  final int newDebt;
  final int adjustment;
  final int writeOff;
  final int net;
  final List<({String reason, int cost})> waste;
  final List<DayTotal> days;

  bool get isEmpty =>
      salesCount == 0 &&
      waste.isEmpty &&
      cashIn == 0 &&
      adjustment == 0 &&
      writeOff == 0;
}

Json _query(ReportRange range) => {
  'from': isoDate(range.from),
  'to': isoDate(range.to),
};

final reportProvider = FutureProvider.autoDispose.family<Report, ReportRange>((
  ref,
  range,
) async {
  ref.watch(serverVersionProvider);
  final response = await ref
      .watch(apiClientProvider)
      .get('/reports/summary', query: _query(range));
  return Report.fromJson(response['data'] as Json);
});

enum TopSort {
  amount('salesAmount'),
  profit('grossProfit'),
  waste('wasteCost');

  const TopSort(this.field);

  final String field;
}

/// Sepuluh barang teratas dalam satu rentang.
final topProductsProvider = FutureProvider.autoDispose
    .family<List<({String name, int value})>, (ReportRange, TopSort)>((
      ref,
      key,
    ) async {
      ref.watch(serverVersionProvider);
      final (range, sort) = key;
      final response = await ref
          .watch(apiClientProvider)
          .get(
            '/reports/products',
            query: {..._query(range), 'sort': sort.name, 'limit': 10},
          );
      return [
        for (final item in (response['data'] as List).cast<Json>())
          if (item[sort.field] as int case final value when value != 0)
            (name: item['productName'] as String, value: value),
      ];
    });

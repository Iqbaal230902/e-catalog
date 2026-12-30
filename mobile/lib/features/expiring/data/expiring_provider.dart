import 'package:decimal/decimal.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/sync/cached_api.dart';

/// Satu kiriman barang yang tersisa dan segera kedaluwarsa.
class ExpiringBatch {
  const ExpiringBatch({
    required this.productId,
    required this.name,
    required this.qty,
    required this.unit,
    required this.receivedAt,
    required this.daysLeft,
  });

  factory ExpiringBatch.fromJson(Json json) => ExpiringBatch(
    productId: json['productId'] as String,
    name: json['productName'] as String,
    qty: Decimal.parse(json['qtyRemaining'] as String),
    unit: json['baseUnit'] as String,
    receivedAt: DateTime.parse(json['receivedAt'] as String).toLocal(),
    daysLeft: json['daysLeft'] as int,
  );

  final String productId;
  final String name;
  final Decimal qty;
  final String unit;
  final DateTime receivedAt;

  /// Negatif berarti sudah lewat tanggal.
  final int daysLeft;
}

final expiringProvider =
    StreamProvider.autoDispose<Loaded<List<ExpiringBatch>>>((ref) {
      ref.watch(serverVersionProvider);
      return ref
          .watch(cachedApiProvider)
          .watch('/expiring')
          .map(
            (loaded) => loaded.map(
              (response) => [
                for (final item in response['data'] as List)
                  ExpiringBatch.fromJson(item as Json),
              ],
            ),
          );
    });

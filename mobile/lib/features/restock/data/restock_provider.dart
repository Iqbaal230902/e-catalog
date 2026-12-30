import 'dart:convert';

import 'package:decimal/decimal.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/app_database.dart';
import '../../../core/network/api_client.dart';
import '../../../core/sync/cached_api.dart';
import '../../auth/data/session.dart';

enum RestockReason { out, low, soon }

class RestockItem {
  const RestockItem({
    required this.productId,
    required this.name,
    required this.unit,
    required this.stock,
    required this.daily,
    required this.suggested,
    required this.reason,
  });

  factory RestockItem.fromJson(Json json) => RestockItem(
    productId: json['productId'] as String,
    name: json['productName'] as String,
    unit: json['baseUnit'] as String,
    stock: Decimal.parse(json['stockQty'] as String),
    daily: Decimal.parse(json['avgDailySales'] as String),
    suggested: Decimal.parse(json['suggestedQty'] as String),
    reason: RestockReason.values.byName(
      (json['reason'] as String).toLowerCase(),
    ),
  );

  final String productId;
  final String name;
  final String unit;
  final Decimal stock;
  final Decimal daily;
  final Decimal suggested;
  final RestockReason reason;
}

final restockProvider = StreamProvider.autoDispose<Loaded<List<RestockItem>>>((
  ref,
) {
  ref.watch(serverVersionProvider);
  return ref
      .watch(cachedApiProvider)
      .watch('/restock-suggestions')
      .map(
        (loaded) => loaded.map(
          (response) => [
            for (final item in response['data'] as List)
              RestockItem.fromJson(item as Json),
          ],
        ),
      );
});

/// Centang, jumlah, dan tambahan sendiri. Disimpan sampai belanja selesai.
class ShoppingDraft {
  const ShoppingDraft({
    this.unchecked = const {},
    this.qty = const {},
    this.extra = const [],
  });

  final Set<String> unchecked;
  final Map<String, Decimal> qty;

  /// Id barang yang ditambahkan sendiri.
  final List<String> extra;
}

class ShoppingDraftNotifier extends AsyncNotifier<ShoppingDraft> {
  static const _key = 'draft.shopping';

  AppDatabase get _db => ref.read(databaseProvider);

  @override
  Future<ShoppingDraft> build() async {
    ref.watch(accountProvider.select((account) => account?.userId));
    final saved = await _db.readValue(_key);
    if (saved == null) return const ShoppingDraft();
    final json = jsonDecode(saved) as Json;
    return ShoppingDraft(
      unchecked: {...(json['unchecked'] as List).cast<String>()},
      qty: {
        for (final MapEntry(:key, :value) in (json['qty'] as Json).entries)
          key: Decimal.parse(value as String),
      },
      extra: (json['extra'] as List).cast(),
    );
  }

  ShoppingDraft get _draft => state.value ?? const ShoppingDraft();

  Future<void> check(String id, {required bool isOn}) => _save(
    ShoppingDraft(
      unchecked: isOn
          ? _draft.unchecked.difference({id})
          : {..._draft.unchecked, id},
      qty: _draft.qty,
      extra: _draft.extra,
    ),
  );

  Future<void> setQty(String id, Decimal value) => _save(
    ShoppingDraft(
      unchecked: _draft.unchecked,
      qty: {..._draft.qty, id: value},
      extra: _draft.extra,
    ),
  );

  Future<void> add(String id) => _save(
    ShoppingDraft(
      unchecked: _draft.unchecked.difference({id}),
      qty: _draft.qty,
      extra: {..._draft.extra, id}.toList(),
    ),
  );

  Future<void> clear() async {
    state = const AsyncData(ShoppingDraft());
    await _db.removeValue(_key);
  }

  Future<void> _save(ShoppingDraft draft) async {
    state = AsyncData(draft);
    await _db.writeValue(
      _key,
      jsonEncode({
        'unchecked': draft.unchecked.toList(),
        'qty': {
          for (final MapEntry(:key, :value) in draft.qty.entries)
            key: value.toString(),
        },
        'extra': draft.extra,
      }),
    );
  }
}

final shoppingDraftProvider =
    AsyncNotifierProvider<ShoppingDraftNotifier, ShoppingDraft>(
      ShoppingDraftNotifier.new,
    );

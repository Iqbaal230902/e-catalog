import 'package:decimal/decimal.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/sync/cached_api.dart';
import '../../../core/sync/outbox_repository.dart';
import '../../../core/sync/sync_provider.dart';
import '../../auth/data/session.dart';

class OpnameItem {
  const OpnameItem({
    required this.productId,
    required this.name,
    required this.unit,
    required this.system,
    required this.counted,
  });

  factory OpnameItem.fromJson(Json json) => OpnameItem(
    productId: json['productId'] as String,
    name: json['productName'] as String,
    unit: json['baseUnit'] as String,
    system: Decimal.parse(json['systemQty'] as String),
    counted: Decimal.parse(json['countedQty'] as String),
  );

  final String productId;
  final String name;
  final String unit;

  /// Stok tercatat saat barang ini dihitung.
  final Decimal system;
  final Decimal counted;

  Decimal get diff => counted - system;
}

class Opname {
  const Opname({
    required this.id,
    required this.status,
    required this.createdAt,
    required this.diffCount,
    required this.diffValue,
    this.items = const {},
  });

  factory Opname.fromJson(Json json) => Opname(
    id: json['id'] as String,
    status: json['status'] as String,
    createdAt: DateTime.parse(json['createdAt'] as String).toLocal(),
    diffCount: json['diffCount'] as int,
    diffValue: json['diffValue'] as int,
    items: {
      for (final item in (json['items'] as List? ?? const []).cast<Json>())
        item['productId'] as String: OpnameItem.fromJson(item),
    },
  );

  final String id;
  final String status;
  final DateTime createdAt;
  final int diffCount;
  final int diffValue;
  final Map<String, OpnameItem> items;

  bool get isDraft => status == 'DRAFT';

  Opname counting(OpnameItem item) => _with({...items, item.productId: item});

  Opname forgetting(String productId) => _with({...items}..remove(productId));

  Opname _with(Map<String, OpnameItem> items) => Opname(
    id: id,
    status: status,
    createdAt: createdAt,
    diffCount: diffCount,
    diffValue: diffValue,
    items: items,
  );
}

final opnameHistoryProvider = FutureProvider.autoDispose<List<Opname>>((
  ref,
) async {
  ref.watch(serverVersionProvider);
  final response = await ref.watch(apiClientProvider).get('/opnames');
  return [
    for (final item in response['data'] as List) Opname.fromJson(item as Json),
  ];
});

/// Opname yang sedang dihitung. `null` berarti belum dimulai.
class OpnameNotifier extends AsyncNotifier<Opname?> {
  ApiClient get _api => ref.read(apiClientProvider);

  @override
  Future<Opname?> build() async {
    ref.watch(accountProvider.select((account) => account?.userId));
    final history = await ref.watch(opnameHistoryProvider.future);
    final draft = history.where((opname) => opname.isDraft).firstOrNull;
    return draft == null ? null : _load(draft.id);
  }

  Future<Opname> _load(String id) async =>
      Opname.fromJson((await _api.get('/opnames/$id'))['data'] as Json);

  /// Penjualan yang belum terkirim akan terbaca sebagai selisih.
  Future<void> start() async {
    final sync = ref.read(syncProvider.notifier);
    if ((await ref.read(outboxRepositoryProvider).all()).isNotEmpty) {
      await sync.run();
      if ((await ref.read(outboxRepositoryProvider).all()).isNotEmpty) {
        throw const ApiException('OUTBOX_NOT_EMPTY');
      }
    }
    try {
      final response = await _api.post('/opnames', <String, dynamic>{});
      state = AsyncData(Opname.fromJson(response['data'] as Json));
    } on ApiException catch (error) {
      if (error.details['opnameId'] case final String id
          when error.code == 'OPNAME_ACTIVE') {
        state = AsyncData(await _load(id));
      } else {
        rethrow;
      }
    }
  }

  Future<void> count(String productId, Decimal qty, DateTime at) async {
    final opname = state.value!;
    final response = await _api.put('/opnames/${opname.id}/items/$productId', {
      'countedQty': qty.toString(),
      'countedAt': at.toUtc().toIso8601String(),
    });
    state = AsyncData(
      state.value?.counting(OpnameItem.fromJson(response['data'] as Json)),
    );
  }

  Future<void> forget(String productId) async {
    await _api.delete('/opnames/${state.value!.id}/items/$productId');
    state = AsyncData(state.value?.forgetting(productId));
  }

  Future<void> complete() async {
    final response = await _api.post('/opnames/${state.value!.id}/complete');
    await ref
        .read(outboxRepositoryProvider)
        .applyMeta(response['meta'] as Json?);
    _closed();
  }

  Future<void> cancel() async {
    await _api.post('/opnames/${state.value!.id}/cancel');
    _closed();
  }

  void _closed() {
    state = const AsyncData(null);
    ref.read(serverVersionProvider.notifier).bump();
    ref.read(syncProvider.notifier).run().ignore();
  }
}

final opnameProvider =
    AsyncNotifierProvider.autoDispose<OpnameNotifier, Opname?>(
      OpnameNotifier.new,
    );

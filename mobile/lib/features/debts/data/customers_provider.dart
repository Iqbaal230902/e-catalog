import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/sync/cached_api.dart';
import '../../../core/sync/outbox_entry.dart';
import '../../../core/sync/outbox_repository.dart';
import '../../../core/sync/sync_provider.dart';
import '../../auth/data/session.dart';
import '../domain/customer.dart';

final _serverCustomersProvider = StreamProvider<List<Customer>>((ref) {
  ref.watch(accountProvider.select((account) => account?.userId));
  return ref
      .watch(customerStoreProvider)
      .watch()
      .map((items) => items.map(Customer.fromJson).toList());
});

/// Termasuk yang diarsipkan dan yang baru dibuat tanpa sinyal, dengan saldo yang
/// sudah memperhitungkan antrean.
final allCustomersProvider = Provider<List<Customer>>((ref) {
  final customers = {
    for (final customer
        in ref.watch(_serverCustomersProvider).value ?? const <Customer>[])
      customer.id: customer,
  };
  for (final entry in ref.watch(pendingProvider)) {
    if (entry.kind == OutboxKind.customer) {
      customers.putIfAbsent(
        entry.id,
        () => Customer(
          id: entry.id,
          name: entry.body['name'] as String,
          phone: entry.body['phone'] as String?,
          note: entry.body['note'] as String?,
        ),
      );
    } else if (customers[entry.customerId] case final customer?) {
      customers[customer.id] = customer.after(entry.debt, entry.at);
    }
  }
  final keys = {for (final c in customers.values) c.id: c.name.toLowerCase()};
  return customers.values.toList()
    ..sort((a, b) => keys[a.id]!.compareTo(keys[b.id]!));
});

final customersProvider = Provider<List<Customer>>(
  (ref) => [
    for (final customer in ref.watch(allCustomersProvider))
      if (!customer.isArchived) customer,
  ],
);

final customerProvider = Provider.family<Customer?, String>(
  (ref, id) =>
      ref.watch(allCustomersProvider).where((c) => c.id == id).firstOrNull,
);

/// Buku kasbon satu pelanggan, terbaru dulu.
final debtBookProvider = StreamProvider.autoDispose
    .family<Loaded<List<DebtLine>>, String>((ref, id) {
      ref.watch(serverVersionProvider);
      return ref
          .watch(cachedApiProvider)
          .watch('/customers/$id/entries', query: {'limit': 200})
          .map(
            (loaded) => loaded.map(
              (response) => [
                for (final item in response['data'] as List)
                  DebtLine.fromJson(item as Json),
              ],
            ),
          );
    });

/// Perubahan pelanggan yang memerlukan sinyal.
class CustomersRepository {
  CustomersRepository(this._ref);

  final Ref _ref;

  ApiClient get _api => _ref.read(apiClientProvider);

  Future<void> update(String id, Json changes) async {
    final response = await _api.patch('/customers/$id', changes);
    await _ref.read(customerStoreProvider).save(response['data'] as Json);
  }

  /// Utang lama dari buku tulis, atau utang yang dihapus. [ref] dipakai lagi saat
  /// mencoba ulang, supaya tidak tercatat dua kali.
  Future<void> adjust(
    String id, {
    required String clientRef,
    required DateTime at,
    required bool isWriteOff,
    required int amount,
    String? note,
  }) async {
    final response = await _api.post('/customers/$id/adjustments', {
      'clientRef': clientRef,
      'occurredAt': at.toUtc().toIso8601String(),
      'type': isWriteOff ? 'WRITE_OFF' : 'OPENING',
      'amount': amount,
      'note': note,
    });
    await _ref
        .read(outboxRepositoryProvider)
        .applyMeta(response['meta'] as Json?);
    _ref.read(serverVersionProvider.notifier).bump();
  }

  Future<void> create(Json body) async {
    final response = await _api.post('/customers', body);
    await _ref.read(customerStoreProvider).save(response['data'] as Json);
  }
}

final customersRepositoryProvider = Provider<CustomersRepository>(
  CustomersRepository.new,
);

OutboxEntry customerEntry({
  required String name,
  String? phone,
  String? note,
  int? limit,
}) {
  final id = newRef();
  return OutboxEntry(
    id: id,
    kind: OutboxKind.customer,
    path: '/customers',
    at: DateTime.now(),
    customerName: name,
    body: {
      'id': id,
      'name': name,
      'phone': ?phone,
      'note': ?note,
      'debtLimit': ?limit,
    },
  );
}

OutboxEntry paymentEntry(Customer customer, int amount, {DateTime? at}) {
  final id = newRef();
  final time = recordTime(at);
  return OutboxEntry(
    id: id,
    kind: OutboxKind.payment,
    path: '/customers/${customer.id}/payments',
    at: time,
    amount: amount,
    debt: -amount,
    customerId: customer.id,
    customerName: customer.name,
    body: {
      'clientRef': id,
      'occurredAt': time.toUtc().toIso8601String(),
      'amount': amount,
    },
  );
}

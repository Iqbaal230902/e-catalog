import 'dart:async';
import 'dart:convert';

import 'package:decimal/decimal.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/app_database.dart';
import '../../../core/network/api_client.dart';
import '../../../core/sync/outbox_entry.dart';
import '../../auth/data/session.dart';
import '../../debts/domain/customer.dart';
import '../../products/domain/product.dart';

class CartLine {
  CartLine({
    required this.product,
    required this.unit,
    required this.qty,
    this.nominal,
    int? price,
  }) : price = price ?? unit.price;

  final Product product;
  final ProductUnit unit;
  final Decimal qty;

  /// Diisi jika pembeli menyebut Rupiah, misalnya "cabai lima ribu".
  final int? nominal;

  /// Bisa berbeda dari harga daftar, hanya untuk catatan ini.
  final int price;

  int get subtotal =>
      nominal ?? (qty * Decimal.fromInt(price)).round().toBigInt().toInt();

  Decimal get qtyBase => (qty * unit.factor).round(scale: 3);

  CartLine at(int newPrice) => CartLine(
    product: product,
    unit: unit,
    qty: nominal == null ? qty : qtyFromNominal(nominal!, newPrice),
    nominal: nominal,
    price: newPrice,
  );

  /// Bentuk item di `POST /transactions/sales`, sekaligus bentuk draf.
  Json toJson() => {
    'productId': product.id,
    'productUnitId': unit.id,
    'priceMode': nominal == null ? 'QTY' : 'NOMINAL',
    if (nominal == null) 'qty': qty.toString() else 'nominal': nominal,
    'unitPrice': price,
  };

  /// `null` jika barang atau satuannya sudah tidak ada.
  static CartLine? fromJson(Json json, Iterable<Product> products) {
    final product = products
        .where((p) => p.id == json['productId'])
        .firstOrNull;
    final unit = product?.unitById(json['productUnitId'] as String);
    if (product == null || unit == null) return null;
    if (product.isArchived || unit.isArchived) return null;
    final nominal = json['nominal'] as int?;
    final price = json['unitPrice'] as int;
    return CartLine(
      product: product,
      unit: unit,
      qty: nominal == null
          ? Decimal.parse(json['qty'] as String)
          : qtyFromNominal(nominal, price),
      nominal: nominal,
      price: price,
    );
  }
}

/// Keranjang tetap ada walaupun layar Jual atau aplikasi ditutup.
class CartNotifier extends Notifier<List<CartLine>> {
  static const draftKey = 'draft.cart';
  static const maxLines = 100;

  /// Waktu asli saat memperbaiki catatan yang ditolak.
  DateTime? _at;
  bool _isRestored = false;

  AppDatabase get _db => ref.read(databaseProvider);

  @override
  List<CartLine> build() {
    ref.watch(accountProvider.select((account) => account?.userId));
    _at = null;
    _isRestored = false;
    return const [];
  }

  /// Memuat draf setelah daftar barang tersedia.
  Future<void> restore(List<Product> products) async {
    if (_isRestored || products.isEmpty) return;
    _isRestored = true;
    final saved = await _db.readValue(draftKey);
    if (saved == null || !ref.mounted || state.isNotEmpty) return;
    final draft = jsonDecode(saved) as Json;
    final at = draft['at'] as String?;
    _at = at == null ? null : DateTime.parse(at);
    state = _lines(draft['items'] as List, products);
  }

  static List<CartLine> _lines(List<dynamic> items, List<Product> products) => [
    for (final item in items) ?CartLine.fromJson(item as Json, products),
  ];

  /// Membuka lagi penjualan yang ditolak server.
  Future<void> reopen(OutboxEntry entry, List<Product> products) {
    _isRestored = true;
    _at = entry.errorCode == 'OCCURRED_AT_TOO_OLD' ? null : entry.at;
    return _set(_lines(entry.body['items'] as List, products));
  }

  void addOne(Product product, [ProductUnit? unit]) {
    final chosen = unit ?? product.base;
    final index = state.indexWhere(
      (line) =>
          line.product.id == product.id &&
          line.unit.id == chosen.id &&
          line.nominal == null &&
          line.price == chosen.price,
    );
    if (index < 0) {
      add(CartLine(product: product, unit: chosen, qty: Decimal.one));
      return;
    }
    _set([
      ...state.take(index),
      CartLine(
        product: product,
        unit: chosen,
        qty: state[index].qty + Decimal.one,
      ),
      ...state.skip(index + 1),
    ]);
  }

  void add(CartLine line) => _set([...state, line]);

  void removeAt(int index) => _set([...state]..removeAt(index));

  /// Kembali ke harga daftar terbaru setelah server menolak harganya.
  void useListPrices(List<Product> products) => _set([
    for (final line in state)
      switch (products
          .where((p) => p.id == line.product.id)
          .firstOrNull
          ?.unitById(line.unit.id)) {
        final unit? => line.at(unit.price),
        null => line,
      },
  ]);

  Future<void> clear() => _set(const []);

  Future<void> _set(List<CartLine> lines) {
    state = lines;
    if (lines.isEmpty) {
      _at = null;
      return _db.removeValue(draftKey);
    }
    return _db.writeValue(
      draftKey,
      jsonEncode({
        'at': _at?.toUtc().toIso8601String(),
        'items': [for (final line in lines) line.toJson()],
      }),
    );
  }

  OutboxEntry toEntry({Customer? customer, int? paid}) {
    final id = newRef();
    final time = recordTime(_at);
    final total = cartTotal(state);
    final stock = <String, Decimal>{};
    for (final line in state) {
      stock[line.product.id] =
          (stock[line.product.id] ?? Decimal.zero) - line.qtyBase;
    }
    return OutboxEntry(
      id: id,
      kind: OutboxKind.sale,
      path: '/transactions/sales',
      at: time,
      amount: total,
      debt: paid == null ? 0 : total - paid,
      customerId: customer?.id,
      customerName: customer?.name,
      stock: stock,
      items: [
        for (final line in state)
          OutboxItem(
            productId: line.product.id,
            unitId: line.unit.id,
            name: line.product.name,
            unit: line.unit.name,
            qty: line.qty,
            amount: line.subtotal,
          ),
      ],
      body: {
        'clientRef': id,
        'occurredAt': time.toUtc().toIso8601String(),
        'customerId': ?customer?.id,
        'paidAmount': ?paid,
        'items': [for (final line in state) line.toJson()],
      },
    );
  }
}

final cartProvider = NotifierProvider<CartNotifier, List<CartLine>>(
  CartNotifier.new,
);

int cartTotal(List<CartLine> lines) =>
    lines.fold(0, (total, line) => total + line.subtotal);

/// "Cabai lima ribu": qty = nominal ÷ harga, 3 desimal.
Decimal qtyFromNominal(int nominal, int price) => price <= 0
    ? Decimal.zero
    : (Decimal.fromInt(nominal) / Decimal.fromInt(price))
          .toDecimal(scaleOnInfinitePrecision: 6)
          .round(scale: 3);

/// Kebiasaan menjual di HP ini: urutan barang dan cara mengisi jumlah.
class SellHabits {
  const SellHabits({this.counts = const {}, this.byMoney = const {}});

  final Map<String, int> counts;
  final Map<String, bool> byMoney;
}

class SellHabitsNotifier extends Notifier<SellHabits> {
  static const _key = 'sell.habits';

  @override
  SellHabits build() {
    ref.watch(accountProvider.select((account) => account?.userId));
    unawaited(_load());
    return const SellHabits();
  }

  Future<void> _load() async {
    final saved = await ref.read(databaseProvider).readValue(_key);
    if (saved == null || !ref.mounted) return;
    final json = jsonDecode(saved) as Json;
    state = SellHabits(
      counts: (json['counts'] as Json).cast(),
      byMoney: (json['byMoney'] as Json).cast(),
    );
  }

  void sold(Iterable<CartLine> lines) {
    final counts = {...state.counts};
    for (final line in lines) {
      counts.update(line.product.id, (n) => n + 1, ifAbsent: () => 1);
    }
    _save(SellHabits(counts: counts, byMoney: state.byMoney));
  }

  void usedMoney(String productId, bool value) => _save(
    SellHabits(
      counts: state.counts,
      byMoney: {...state.byMoney, productId: value},
    ),
  );

  void _save(SellHabits habits) {
    state = habits;
    unawaited(
      ref
          .read(databaseProvider)
          .writeValue(
            _key,
            jsonEncode({'counts': habits.counts, 'byMoney': habits.byMoney}),
          ),
    );
  }
}

final sellHabitsProvider = NotifierProvider<SellHabitsNotifier, SellHabits>(
  SellHabitsNotifier.new,
);

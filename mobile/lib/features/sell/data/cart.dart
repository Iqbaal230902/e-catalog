import 'package:decimal/decimal.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../products/domain/product.dart';

class CartLine {
  const CartLine({
    required this.product,
    required this.unit,
    required this.qty,
    this.nominal,
  });

  final Product product;
  final ProductUnit unit;
  final Decimal qty;

  /// Diisi jika pembeli menyebut Rupiah, misalnya "cabai lima ribu".
  final int? nominal;

  int get subtotal =>
      nominal ?? (qty * Decimal.fromInt(unit.price)).round().toBigInt().toInt();
}

/// Keranjang tetap ada walaupun layar Jual ditutup.
class CartNotifier extends Notifier<List<CartLine>> {
  @override
  List<CartLine> build() => const [];

  void addOne(Product product) {
    final index = state.indexWhere(
      (line) =>
          line.product.id == product.id &&
          line.unit == product.base &&
          line.nominal == null,
    );
    if (index < 0) {
      add(CartLine(product: product, unit: product.base, qty: Decimal.one));
      return;
    }
    final line = state[index];
    state = [
      ...state.take(index),
      CartLine(product: product, unit: line.unit, qty: line.qty + Decimal.one),
      ...state.skip(index + 1),
    ];
  }

  void add(CartLine line) => state = [...state, line];

  void removeAt(int index) => state = [...state]..removeAt(index);

  void clear() => state = const [];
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

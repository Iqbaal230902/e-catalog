import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Ikon mata: menyembunyikan angka uang saat layar terlihat pembeli.
class MoneyVisibility extends Notifier<bool> {
  @override
  bool build() => true;

  void toggle() => state = !state;
}

final moneyVisibleProvider = NotifierProvider<MoneyVisibility, bool>(
  MoneyVisibility.new,
);

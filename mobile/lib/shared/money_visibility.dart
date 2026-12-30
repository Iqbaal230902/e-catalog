import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/db/app_database.dart';
import '../features/auth/data/session.dart';

/// Ikon mata: menyembunyikan angka uang saat layar terlihat pembeli. Diingat di HP.
class MoneyVisibility extends Notifier<bool> {
  static const _key = 'money.hidden';

  @override
  bool build() {
    ref.watch(accountProvider.select((account) => account?.userId));
    unawaited(_load());
    return true;
  }

  Future<void> _load() async {
    final saved = await ref.read(databaseProvider).readValue(_key);
    if (saved != null && ref.mounted) state = false;
  }

  Future<void> toggle() async {
    state = !state;
    final db = ref.read(databaseProvider);
    await (state ? db.removeValue(_key) : db.writeValue(_key, '1'));
  }
}

final moneyVisibleProvider = NotifierProvider<MoneyVisibility, bool>(
  MoneyVisibility.new,
);

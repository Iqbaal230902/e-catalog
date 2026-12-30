import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../db/app_database.dart';
import '../network/api_client.dart';
import '../network/api_exception.dart';
import 'entity_store.dart';

/// Data dari server, atau versi terakhirnya di HP jika [error] terisi.
class Loaded<T> {
  const Loaded(this.data, this.at, {this.error, this.isRefreshing = false});

  final T data;
  final DateTime at;
  final ApiException? error;
  final bool isRefreshing;

  Loaded<R> map<R>(R Function(T data) convert) =>
      Loaded(convert(data), at, error: error, isRefreshing: isRefreshing);
}

/// Membaca lewat salinan: yang lama tampil dulu, lalu diganti yang baru.
class CachedApi {
  CachedApi(this._db, this._api);

  final AppDatabase _db;
  final ApiClient _api;

  Stream<Loaded<Json>> watch(String path, {Json? query}) async* {
    final key = 'cache:$path';
    final userId = _api.userId;
    final saved = await _db.readValue(key);
    final old = saved == null ? null : jsonDecode(saved) as Json;
    Loaded<Json>? previous({ApiException? error}) => old == null
        ? null
        : Loaded(
            old['response'] as Json,
            DateTime.parse(old['at'] as String).toLocal(),
            error: error,
            isRefreshing: error == null,
          );
    if (previous() case final value?) yield value;
    try {
      final response = await _api.get(path, query: query);
      final now = DateTime.now();
      if (userId != null && userId == _api.userId) {
        await _db.writeValue(
          key,
          jsonEncode({
            'at': now.toUtc().toIso8601String(),
            'response': response,
          }),
        );
      }
      yield Loaded(response, now);
    } on ApiException catch (error) {
      final value = previous(error: error);
      if (value == null) rethrow;
      yield value;
    }
  }
}

final cachedApiProvider = Provider<CachedApi>(
  (ref) => CachedApi(ref.watch(databaseProvider), ref.watch(apiClientProvider)),
);

/// Naik setiap kali ada yang berubah di server, supaya ringkasan dimuat ulang.
class ServerVersion extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state++;
}

final serverVersionProvider = NotifierProvider<ServerVersion, int>(
  ServerVersion.new,
);

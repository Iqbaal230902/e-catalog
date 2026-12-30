import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/app_database.dart';
import '../../../core/format/format.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/sync/cached_api.dart';
import '../../auth/data/session.dart';
import '../domain/record.dart';

class HistoryFilter {
  const HistoryFilter({
    this.type,
    this.hasDebt = false,
    this.from,
    this.to,
    this.byId,
  });

  /// `null` berarti semua jenis.
  final RecordType? type;

  /// Hanya penjualan yang dikasbon.
  final bool hasDebt;
  final DateTime? from;
  final DateTime? to;
  final String? byId;

  bool get isDefault =>
      type == null && !hasDebt && from == null && to == null && byId == null;

  bool get wantsTransactions => type == null || !type!.isDebtRecord;
  bool get wantsDebtRecords => !hasDebt && (type == null || type!.isDebtRecord);
}

class HistoryFilterNotifier extends Notifier<HistoryFilter> {
  @override
  HistoryFilter build() {
    ref.watch(accountProvider.select((account) => account?.userId));
    return const HistoryFilter();
  }

  void showType(RecordType? type, {bool hasDebt = false}) =>
      state = HistoryFilter(
        type: type,
        hasDebt: hasDebt,
        from: state.from,
        to: state.to,
        byId: state.byId,
      );

  void showDates(DateTime? from, DateTime? to) => state = HistoryFilter(
    type: state.type,
    hasDebt: state.hasDebt,
    from: from,
    to: to,
    byId: state.byId,
  );

  void showBy(String? byId) => state = HistoryFilter(
    type: state.type,
    hasDebt: state.hasDebt,
    from: state.from,
    to: state.to,
    byId: byId,
  );
}

final historyFilterProvider =
    NotifierProvider<HistoryFilterNotifier, HistoryFilter>(
      HistoryFilterNotifier.new,
    );

/// Dua daftar dari server yang digabung menurut waktu.
class History {
  const History({
    this.transactions = const [],
    this.debtRecords = const [],
    this.nextTransactions,
    this.nextDebtRecords,
  });

  final List<Json> transactions;
  final List<Json> debtRecords;
  final String? nextTransactions;
  final String? nextDebtRecords;

  bool get hasMore => nextTransactions != null || nextDebtRecords != null;

  /// Batas waktu yang sudah pasti lengkap dari kedua daftar.
  DateTime? get _completeSince {
    final edges = [
      if (nextTransactions != null) _at(transactions.last),
      if (nextDebtRecords != null) _at(debtRecords.last),
    ]..sort();
    return edges.lastOrNull;
  }

  static DateTime _at(Json json) =>
      DateTime.parse(json['occurredAt'] as String).toLocal();

  List<Record> get records {
    final since = _completeSince;
    return [
        for (final json in transactions) Record.fromTransaction(json),
        for (final json in debtRecords) Record.fromDebtRecord(json),
      ].where((r) => since == null || !r.at.isBefore(since)).toList()
      ..sort((a, b) => b.at.compareTo(a.at));
  }

  /// Total sehari hanya benar kalau semua catatannya sudah dimuat.
  bool isDayComplete(DateTime day) {
    final since = _completeSince;
    return since == null || daysBetween(since, day) > 0;
  }
}

class HistoryNotifier extends AsyncNotifier<Loaded<History>> {
  static const _cacheKey = 'cache:history';
  bool _isLoadingMore = false;

  ApiClient get _api => ref.read(apiClientProvider);

  @override
  Future<Loaded<History>> build() async {
    final userId = ref.watch(accountProvider.select((a) => a?.userId));
    ref.watch(serverVersionProvider);
    final filter = ref.watch(historyFilterProvider);
    final db = ref.watch(databaseProvider);
    final saved = filter.isDefault ? await db.readValue(_cacheKey) : null;
    if (saved != null && !state.hasValue) {
      state = AsyncData(_fromCache(saved, isRefreshing: true));
    }
    try {
      final (transactions, debts) = await (
        filter.wantsTransactions
            ? _api.get('/transactions', query: _transactionQuery(filter))
            : Future.value(const <String, dynamic>{}),
        filter.wantsDebtRecords
            ? _api.get('/debt-records', query: _debtQuery(filter))
            : Future.value(const <String, dynamic>{}),
      ).wait;
      if (filter.isDefault && userId != null && userId == _currentUserId) {
        await db.writeValue(
          _cacheKey,
          jsonEncode({
            'at': DateTime.now().toUtc().toIso8601String(),
            'transactions': _items(transactions),
            'debts': _items(debts),
          }),
        );
      }
      return Loaded(
        History(
          transactions: _items(transactions),
          debtRecords: _mine(filter, _items(debts)),
          nextTransactions: _next(transactions),
          nextDebtRecords: _next(debts),
        ),
        DateTime.now(),
      );
    } on ParallelWaitError<Object?, (AsyncError?, AsyncError?)> catch (error) {
      final cause = (error.errors.$1 ?? error.errors.$2)!.error;
      if (cause is! ApiException) rethrow;
      if (saved == null) throw cause;
      return _fromCache(saved, error: cause);
    }
  }

  String? get _currentUserId => ref.read(accountProvider)?.userId;

  Loaded<History> _fromCache(
    String saved, {
    ApiException? error,
    bool isRefreshing = false,
  }) {
    final json = jsonDecode(saved) as Json;
    return Loaded(
      History(
        transactions: (json['transactions'] as List).cast(),
        debtRecords: (json['debts'] as List).cast(),
      ),
      DateTime.parse(json['at'] as String).toLocal(),
      error: error,
      isRefreshing: isRefreshing,
    );
  }

  static List<Json> _items(Json response) =>
      (response['data'] as List? ?? const []).cast();

  static String? _next(Json response) =>
      (response['meta'] as Json?)?['nextCursor'] as String?;

  /// API catatan kasbon tidak menyaring menurut pencatat.
  static List<Json> _mine(HistoryFilter filter, List<Json> items) => [
    for (final item in items)
      if (filter.byId == null ||
          (item['createdBy'] as Json)['id'] == filter.byId)
        item,
  ];

  static Json _dates(HistoryFilter filter) => {
    if (filter.from case final from?) 'from': isoDate(from),
    if (filter.to case final to?) 'to': isoDate(to),
  };

  static Json _transactionQuery(HistoryFilter filter) => {
    ..._dates(filter),
    'type': ?filter.type?.code,
    if (filter.hasDebt) 'hasDebt': 'true',
    'createdById': ?filter.byId,
  };

  static Json _debtQuery(HistoryFilter filter) => {
    ..._dates(filter),
    'type': ?filter.type?.code,
  };

  Future<void> loadMore() async {
    final current = state.value;
    if (current == null || !current.data.hasMore || _isLoadingMore) return;
    _isLoadingMore = true;
    final filter = ref.read(historyFilterProvider);
    final old = current.data;
    try {
      final transactions = old.nextTransactions == null
          ? const <String, dynamic>{}
          : await _api.get(
              '/transactions',
              query: {
                ..._transactionQuery(filter),
                'cursor': old.nextTransactions,
              },
            );
      final debts = old.nextDebtRecords == null
          ? const <String, dynamic>{}
          : await _api.get(
              '/debt-records',
              query: {..._debtQuery(filter), 'cursor': old.nextDebtRecords},
            );
      // Bisa berganti saringan atau disegarkan selama halaman ini dimuat.
      if (!ref.mounted || !identical(state.value, current)) return;
      state = AsyncData(
        Loaded(
          History(
            transactions: [...old.transactions, ..._items(transactions)],
            debtRecords: [...old.debtRecords, ..._mine(filter, _items(debts))],
            nextTransactions: _next(transactions),
            nextDebtRecords: _next(debts),
          ),
          current.at,
        ),
      );
    } finally {
      _isLoadingMore = false;
    }
  }
}

final historyProvider = AsyncNotifierProvider<HistoryNotifier, Loaded<History>>(
  HistoryNotifier.new,
);

final transactionProvider = StreamProvider.autoDispose
    .family<Loaded<Record>, String>((ref, id) {
      ref.watch(serverVersionProvider);
      return ref
          .watch(cachedApiProvider)
          .watch('/transactions/$id')
          .map(
            (loaded) => loaded.map(
              (response) => Record.fromTransaction(response['data'] as Json),
            ),
          );
    });

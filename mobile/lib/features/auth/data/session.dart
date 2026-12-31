import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/app_database.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/network/session_vault.dart';
import '../../../core/sync/reminders.dart';
import '../domain/account.dart';

export '../domain/account.dart';

class SessionState {
  const SessionState({this.account, this.endedBy});

  /// `null` jika belum masuk.
  final Account? account;

  /// Alasan server mengakhiri sesi, untuk dijelaskan di layar masuk.
  final ApiException? endedBy;
}

class SessionNotifier extends Notifier<SessionState> {
  late SessionVault _vault;

  ApiClient get _api => ref.read(apiClientProvider);
  AppDatabase get _database => ref.read(databaseProvider);

  @override
  SessionState build() {
    _vault = ref.watch(sessionVaultProvider);
    // Data lokal tidak dihapus: pengguna yang sama bisa masuk lagi dan melanjutkan.
    _vault.onEnded = (reason) {
      ref.read(remindersProvider).cancel().ignore();
      state = SessionState(endedBy: reason);
    };
    ref.onDispose(() => _vault.onEnded = null);
    final stored = _vault.current;
    return SessionState(
      account: stored == null ? null : Account.fromJson(stored.account),
    );
  }

  Future<void> login({required String phone, required String pin}) =>
      _open('/auth/login', {'phone': phone, 'pin': pin});

  Future<void> register({
    required String warungName,
    required String name,
    required String phone,
    required String pin,
    required String timezone,
  }) => _open('/auth/register', {
    'warungName': warungName,
    'name': name,
    'phone': phone,
    'pin': pin,
    'timezone': timezone,
  });

  Future<void> _open(String path, Json body) async {
    final response = await _api.postPublic(path, body);
    final session = StoredSession.fromJson(response['data'] as Json);
    final account = Account.fromJson(session.account);
    await _database.claimFor(account.userId);
    await _vault.save(session);
    state = SessionState(account: account);
  }

  /// Membaca ulang nama warung, peran, dan izin. Gagal berarti memakai yang tersimpan.
  Future<void> reload() async {
    try {
      await _reloadAccount();
    } on ApiException {
      return;
    }
  }

  Future<void> _reloadAccount() async {
    final response = await _api.get('/me');
    final current = _vault.current;
    if (current == null) return;
    final session = StoredSession(
      accessToken: current.accessToken,
      refreshToken: current.refreshToken,
      account: response['data'] as Json,
    );
    await _vault.save(session);
    state = SessionState(account: Account.fromJson(session.account));
  }

  Future<void> changePin({
    required String currentPin,
    required String newPin,
  }) async {
    await _api.post('/me/pin', {'currentPin': currentPin, 'newPin': newPin});
    final current = _vault.current;
    if (current == null) return;
    final user = {...current.account['user'] as Json, 'mustChangePin': false};
    final session = StoredSession(
      accessToken: current.accessToken,
      refreshToken: current.refreshToken,
      account: {...current.account, 'user': user},
    );
    await _vault.save(session);
    state = SessionState(account: Account.fromJson(session.account));
  }

  /// Keluar juga berhasil tanpa sinyal. Token di server berakhir sendiri.
  Future<void> logout() async {
    final refreshToken = _vault.current?.refreshToken;
    if (refreshToken != null) {
      try {
        await _api
            .post('/auth/logout', {'refreshToken': refreshToken})
            .timeout(const Duration(seconds: 5));
      } on ApiException {
        // Diabaikan, lihat di atas.
      } on TimeoutException {
        // Diabaikan, lihat di atas.
      }
    }
    await _vault.clear();
    await _database.clear();
    ref.read(remindersProvider).cancel().ignore();
    state = const SessionState();
  }
}

final sessionProvider = NotifierProvider<SessionNotifier, SessionState>(
  SessionNotifier.new,
);

final accountProvider = Provider<Account?>(
  (ref) => ref.watch(sessionProvider).account,
);

final isOwnerProvider = Provider<bool>(
  (ref) => ref.watch(accountProvider)?.role == Role.owner,
);

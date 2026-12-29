import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'api_exception.dart';

/// Token dan akun yang sedang masuk. Akun ikut disimpan supaya aplikasi bisa
/// dibuka tanpa sinyal.
class StoredSession {
  const StoredSession({
    required this.accessToken,
    required this.refreshToken,
    required this.account,
  });

  factory StoredSession.fromJson(Map<String, dynamic> json) => StoredSession(
    accessToken: json['accessToken'] as String,
    refreshToken: json['refreshToken'] as String,
    account: {'user': json['user'], 'warung': json['warung']},
  );

  final String accessToken;
  final String refreshToken;

  /// `{ user, warung }` seperti di `GET /me`.
  final Map<String, dynamic> account;

  Map<String, dynamic> toJson() => {
    'accessToken': accessToken,
    'refreshToken': refreshToken,
    ...account,
  };
}

abstract interface class SessionStorage {
  Future<String?> read();
  Future<void> write(String value);
  Future<void> delete();
}

class SecureSessionStorage implements SessionStorage {
  const SecureSessionStorage([this._storage = const FlutterSecureStorage()]);

  static const _key = 'session';
  final FlutterSecureStorage _storage;

  @override
  Future<String?> read() => _storage.read(key: _key);

  @override
  Future<void> write(String value) => _storage.write(key: _key, value: value);

  @override
  Future<void> delete() => _storage.delete(key: _key);
}

/// Pemilik tunggal token. Klien API membaca dan memperbaruinya, sesi mendengarkan akhirnya.
class SessionVault {
  SessionVault(this._storage);

  final SessionStorage _storage;
  StoredSession? _current;

  /// Dipanggil saat server mengakhiri sesi.
  void Function(ApiException reason)? onEnded;

  StoredSession? get current => _current;

  Future<void> load() async {
    try {
      final value = await _storage.read();
      if (value != null) {
        _current = StoredSession.fromJson(
          jsonDecode(value) as Map<String, dynamic>,
        );
      }
    } on Object catch (error) {
      // Kunci Android bisa hilang (misalnya setelah pindah HP). Cukup masuk lagi.
      if (error is! PlatformException &&
          error is! FormatException &&
          error is! TypeError) {
        rethrow;
      }
      await clear();
    }
  }

  Future<void> save(StoredSession session) async {
    _current = session;
    await _storage.write(jsonEncode(session.toJson()));
  }

  Future<void> clear() async {
    _current = null;
    await _storage.delete();
  }

  Future<void> end(ApiException reason) async {
    if (_current == null) return;
    await clear();
    onEnded?.call(reason);
  }
}

/// Diisi di `main` setelah sesi tersimpan dibaca.
final sessionVaultProvider = Provider<SessionVault>(
  (ref) => throw UnimplementedError('sessionVaultProvider belum diisi'),
);

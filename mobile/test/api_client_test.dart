import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:stokwarung/core/config.dart';
import 'package:stokwarung/core/network/api_client.dart';
import 'package:stokwarung/core/network/api_exception.dart';
import 'package:stokwarung/core/network/session_vault.dart';

import 'support/fake_server.dart';
import 'support/harness.dart';

void main() {
  late FakeServer server;
  late MemoryStorage storage;
  late SessionVault vault;
  late ApiClient api;
  ApiException? endedBy;

  setUp(() async {
    server = FakeServer();
    storage = MemoryStorage();
    endedBy = null;
    vault = SessionVault(storage)..onEnded = (reason) => endedBy = reason;
    await vault.save(StoredSession.fromJson(sessionJson()));
    api = ApiClient(vault: vault, dio: server.dio);
    server.on(
      'GET /me',
      (r) => r.token == 'akses-2'
          ? ok(accountJson())
          : failure(401, 'TOKEN_EXPIRED'),
    );
  });

  Matcher throwsCode(String code) =>
      throwsA(isA<ApiException>().having((e) => e.code, 'code', code));

  test('versi aplikasi sama dengan pubspec', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec, contains('version: $appVersion+'));
  });

  test('token kedaluwarsa diperbarui sekali untuk semua request', () async {
    server.onAsync('POST /auth/refresh', (_) async {
      await Future<void>.delayed(const Duration(milliseconds: 10));
      return ok({'accessToken': 'akses-2', 'refreshToken': 'segar-2'});
    });
    await Future.wait([api.get('/me'), api.get('/me'), api.get('/me')]);
    expect(server.to('POST /auth/refresh'), hasLength(1));
    expect(vault.current!.refreshToken, 'segar-2');
    expect(storage.value, contains('segar-2'));
  });

  test('sinyal hilang saat memperbarui token: sesi tetap ada', () async {
    server.onAsync(
      'POST /auth/refresh',
      (_) async => throw const SocketException('putus'),
    );
    await expectLater(api.get('/me'), throwsCode('OFFLINE'));
    expect(vault.current!.refreshToken, 'segar-1');
    expect(endedBy, isNull);
  });

  test('refresh ditolak: sesi berakhir dan token dihapus', () async {
    server.on('POST /auth/refresh', (_) => failure(401, 'SESSION_EXPIRED'));
    await expectLater(api.get('/me'), throwsCode('SESSION_EXPIRED'));
    expect(vault.current, isNull);
    expect(storage.value, isNull);
    expect(endedBy?.code, 'SESSION_EXPIRED');
  });

  test('jawaban bukan dari server kita dianggap tanpa sinyal', () async {
    expect(
      (await api
              .get('/tidak-ada')
              .then<Object>((v) => v, onError: (Object e) => e))
          as ApiException,
      isA<ApiException>().having((e) => e.code, 'code', 'NOT_FOUND'),
    );
  });

  test('sesi tersimpan yang rusak tidak menggagalkan aplikasi', () async {
    storage.value = '{rusak';
    final other = SessionVault(storage);
    await other.load();
    expect(other.current, isNull);
    expect(storage.value, isNull);
  });
}

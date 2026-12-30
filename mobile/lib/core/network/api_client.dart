import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config.dart';
import 'api_exception.dart';
import 'session_vault.dart';

typedef Json = Map<String, dynamic>;

/// Satu-satunya pintu ke API: header, pembaruan token, dan bentuk error.
class ApiClient {
  ApiClient({required this.vault, required this._dio, this.onOutdated});

  final SessionVault vault;
  final Dio _dio;

  /// Server meminta aplikasi diperbarui.
  final void Function()? onOutdated;

  Future<void>? _refreshing;

  static Dio createDio(String baseUrl) => Dio(
    BaseOptions(
      baseUrl: baseUrl,
      connectTimeout: const Duration(seconds: 5),
      sendTimeout: const Duration(seconds: 30),
      receiveTimeout: const Duration(seconds: 15),
      headers: {'X-App-Version': appVersion},
      // Semua status diterjemahkan di sini, bukan oleh dio.
      validateStatus: (_) => true,
    ),
  );

  Future<Json> get(String path, {Map<String, dynamic>? query}) =>
      _authorized('GET', path, query: query);

  Future<Json> post(String path, [Object? body]) =>
      _authorized('POST', path, body: () => body);

  Future<Json> put(String path, Object body) =>
      _authorized('PUT', path, body: () => body);

  Future<Json> patch(String path, Object body) =>
      _authorized('PATCH', path, body: () => body);

  Future<Json> delete(String path) => _authorized('DELETE', path);

  Future<Json> uploadFile(String path, String filePath) => _authorized(
    'PUT',
    path,
    // FormData hanya bisa dikirim sekali, jadi dibuat ulang saat diulang.
    body: () =>
        FormData.fromMap({'file': MultipartFile.fromFileSync(filePath)}),
  );

  /// Tanpa token, untuk masuk dan daftar.
  Future<Json> postPublic(String path, Json body) =>
      _send('POST', path, body: body);

  Future<Json> _authorized(
    String method,
    String path, {
    Object? Function()? body,
    Map<String, dynamic>? query,
  }) async {
    for (var attempt = 0; ; attempt++) {
      final token = vault.current?.accessToken;
      if (token == null) throw const ApiException('SESSION_EXPIRED');
      try {
        return await _send(
          method,
          path,
          body: body?.call(),
          query: query,
          token: token,
        );
      } on ApiException catch (error) {
        if (error.code == 'TOKEN_EXPIRED' && attempt == 0) {
          await _refresh(token);
          continue;
        }
        // Abaikan jawaban untuk token lama kalau sesinya sudah berganti.
        if (error.endsSession && vault.current?.accessToken == token) {
          await vault.end(error);
        }
        rethrow;
      }
    }
  }

  /// Beberapa request bisa kedaluwarsa bersamaan, tetapi token hanya diperbarui sekali.
  Future<void> _refresh(String expiredToken) {
    if (vault.current?.accessToken != expiredToken) return Future.value();
    return _refreshing ??= _requestTokens().whenComplete(
      () => _refreshing = null,
    );
  }

  Future<void> _requestTokens() async {
    final before = vault.current;
    if (before == null) throw const ApiException('SESSION_EXPIRED');
    try {
      final response = await _send(
        'POST',
        '/auth/refresh',
        body: {'refreshToken': before.refreshToken},
      );
      // Pengguna bisa keluar sementara token diperbarui.
      if (vault.current?.refreshToken != before.refreshToken) {
        throw const ApiException('SESSION_EXPIRED');
      }
      final data = response['data'] as Json;
      await vault.save(
        StoredSession(
          accessToken: data['accessToken'] as String,
          refreshToken: data['refreshToken'] as String,
          account: vault.current!.account,
        ),
      );
    } on ApiException catch (error) {
      if (error.endsSession &&
          vault.current?.refreshToken == before.refreshToken) {
        await vault.end(error);
      }
      rethrow;
    }
  }

  Future<Json> _send(
    String method,
    String path, {
    Object? body,
    Map<String, dynamic>? query,
    String? token,
  }) async {
    final Response<dynamic> response;
    try {
      response = await _dio.request<dynamic>(
        path,
        data: body,
        queryParameters: query,
        options: Options(
          method: method,
          headers: {if (token != null) 'Authorization': 'Bearer $token'},
        ),
      );
    } on DioException catch (error) {
      if (error.error is FormatException) {
        throw const ApiException('INTERNAL_ERROR');
      }
      throw switch (error.type) {
        DioExceptionType.connectionTimeout ||
        DioExceptionType.connectionError => ApiException.offline,
        _ => ApiException.noReply,
      };
    } on SocketException {
      throw ApiException.offline;
    }

    final status = response.statusCode ?? 0;
    final data = response.data;
    if (status >= 200 && status < 300) {
      return data is Json ? data : const {};
    }
    final error = _toException(response);
    if (error.code == 'APP_OUTDATED') onOutdated?.call();
    throw error;
  }

  ApiException _toException(Response<dynamic> response) {
    final requestId = response.headers.value('x-request-id');
    final retryAfter = int.tryParse(
      response.headers.value('retry-after') ?? '',
    );
    if (response.data case {
      'error': {'code': final String code, 'details': final Object? details},
    }) {
      final map = details is Json ? details : const <String, dynamic>{};
      return ApiException(
        code,
        details: map,
        requestId: requestId,
        retryAfterSeconds: retryAfter ?? map['retryAfterSeconds'] as int?,
      );
    }
    // Bukan jawaban server kita, misalnya halaman login Wi-Fi atau proxy yang gagal.
    if (requestId == null) return ApiException.noReply;
    return ApiException('INTERNAL_ERROR', requestId: requestId);
  }
}

/// `true` setelah server membalas `APP_OUTDATED`.
class AppOutdated extends Notifier<bool> {
  @override
  bool build() => false;

  void mark() => state = true;
}

final appOutdatedProvider = NotifierProvider<AppOutdated, bool>(
  AppOutdated.new,
);

final apiClientProvider = Provider<ApiClient>(
  (ref) => ApiClient(
    vault: ref.watch(sessionVaultProvider),
    dio: ApiClient.createDio(apiBaseUrl),
    onOutdated: () => ref.read(appOutdatedProvider.notifier).mark(),
  ),
);

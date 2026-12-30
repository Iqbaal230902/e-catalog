import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:stokwarung/core/network/api_client.dart';

typedef Reply = ({int status, Object? body, Map<String, String> headers});

Reply ok(Object? data, {Json? meta, int status = 200}) =>
    (status: status, body: {'data': data, 'meta': ?meta}, headers: const {});

Reply failure(int status, String code, [Json details = const {}]) => (
  status: status,
  body: {
    'error': {'code': code, 'message': code, 'details': details},
  },
  headers: const {},
);

class Request {
  Request(this.method, this.path, this.query, this.token, this.body);

  final String method;
  final String path;
  final Map<String, dynamic> query;
  final String? token;
  final Object? body;

  Json get json => body! as Json;
}

/// Server tiruan di tingkat HTTP, supaya klien API ikut teruji.
class FakeServer implements HttpClientAdapter {
  final Map<String, Future<Reply> Function(Request)> _routes = {};
  final List<Request> requests = [];
  bool isOffline = false;

  /// Kiriman diproses, tetapi jawabannya hilang di jalan.
  bool losesReplies = false;

  /// `on('GET /me', (request) => ok(...))`
  void on(String route, Reply Function(Request) reply) =>
      _routes[route] = (request) async => reply(request);

  void onAsync(String route, Future<Reply> Function(Request) reply) =>
      _routes[route] = reply;

  Iterable<Request> to(String route) =>
      requests.where((r) => '${r.method} ${r.path}' == route);

  Dio get dio =>
      ApiClient.createDio('http://server.tes/api/v1')..httpClientAdapter = this;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (isOffline) {
      throw DioException.connectionError(
        requestOptions: options,
        reason: 'tanpa sinyal',
      );
    }
    final auth = options.headers['Authorization'] as String?;
    final request = Request(
      options.method,
      options.path,
      options.queryParameters,
      auth?.replaceFirst('Bearer ', ''),
      options.data,
    );
    requests.add(request);
    final handler = _routes['${options.method} ${options.path}'];
    final reply = handler == null
        ? failure(404, 'NOT_FOUND')
        : await handler(request);
    if (losesReplies) {
      throw DioException.receiveTimeout(
        timeout: Duration.zero,
        requestOptions: options,
      );
    }
    return ResponseBody.fromString(
      reply.body == null ? '' : jsonEncode(reply.body),
      reply.status,
      headers: {
        'content-type': ['application/json'],
        'x-request-id': ['req-1'],
        for (final MapEntry(:key, :value) in reply.headers.entries)
          key: [value],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

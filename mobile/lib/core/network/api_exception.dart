/// Kegagalan dari server (kode di api-contract.md bagian 10) atau dari jaringan.
class ApiException implements Exception {
  const ApiException(
    this.code, {
    this.details = const {},
    this.requestId,
    this.retryAfterSeconds,
  });

  static const offline = ApiException('OFFLINE');

  final String code;
  final Map<String, dynamic> details;
  final String? requestId;
  final int? retryAfterSeconds;

  /// Server tidak terjangkau. Data lama tetap bisa dipakai.
  bool get isOffline => code == 'OFFLINE' || code == 'SERVICE_UNAVAILABLE';

  /// Sesi tidak bisa dilanjutkan, pengguna harus masuk lagi.
  bool get endsSession =>
      code == 'SESSION_EXPIRED' || code == 'ACCOUNT_INACTIVE';

  /// Pesan per field dari `VALIDATION_ERROR`.
  Map<String, String> get fields => switch (details['fields']) {
    final Map<dynamic, dynamic> fields => {
      for (final MapEntry(:key, :value) in fields.entries) '$key': '$value',
    },
    _ => const {},
  };

  @override
  String toString() => 'ApiException($code, $requestId)';
}

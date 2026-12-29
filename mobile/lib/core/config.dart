import 'package:flutter/foundation.dart';

/// Harus sama dengan `version` di pubspec.yaml (diperiksa tes).
const appVersion = '0.1.0';

const _definedBaseUrl = String.fromEnvironment('API_BASE_URL');

/// `10.0.2.2` adalah komputer host dari emulator. Versi rilis wajib memakai --dart-define.
String get apiBaseUrl {
  if (_definedBaseUrl.isNotEmpty) return _definedBaseUrl;
  if (kDebugMode) return 'http://10.0.2.2:3000/api/v1';
  throw StateError(
    'API_BASE_URL belum diisi. Lihat CLAUDE.md bagian Perintah.',
  );
}

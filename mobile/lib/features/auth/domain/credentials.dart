/// Pemeriksaan yang sama dengan server (prd-backend.md bagian 3), supaya
/// kesalahan ketik terlihat sebelum dikirim.
library;

final _mobileNumber = RegExp(r'^8\d{8,11}$');

/// `0812-3456-7890` → `+6281234567890`, atau `null` jika bukan nomor HP Indonesia.
String? normalizePhone(String input) {
  final compact = input.replaceAll(RegExp(r'[\s-]'), '');
  final local = compact.replaceFirst(RegExp(r'^(\+62|62|0)'), '');
  if (local == compact || !_mobileNumber.hasMatch(local)) return null;
  return '+62$local';
}

bool isPin(String input) => RegExp(r'^\d{6}$').hasMatch(input);

/// Angka sama semua, berurutan naik/turun, atau akhir nomor HP.
bool isWeakPin(String pin, String phone) {
  final digits = [for (final unit in pin.codeUnits) unit - 48];
  bool everyStep(int step) =>
      [for (var i = 1; i < digits.length; i++) (digits[i] - digits[i - 1]) % 10]
          .every((difference) => difference == step);
  return everyStep(0) || everyStep(1) || everyStep(9) || phone.endsWith(pin);
}

/// Zona waktu warung ditebak dari jam HP.
const timezones = {
  'WIB': 'Asia/Jakarta',
  'WITA': 'Asia/Makassar',
  'WIT': 'Asia/Jayapura',
};

String guessTimezone([Duration? offset]) =>
    switch ((offset ?? DateTime.now().timeZoneOffset).inHours) {
      8 => 'WITA',
      9 => 'WIT',
      _ => 'WIB',
    };

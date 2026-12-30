import 'package:decimal/decimal.dart';

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', //
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
];
const _monthsLong = [
  'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni', //
  'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
];
const _days = [
  'Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu', //
];

/// `14000` → `14.000`
String formatNumber(int value) {
  final digits = value.abs().toString();
  final grouped = digits.replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+$)'),
    (_) => '.',
  );
  return value < 0 ? '−$grouped' : grouped;
}

/// `14000` → `Rp14.000`
String formatRupiah(int value) =>
    value < 0 ? '−Rp${formatNumber(-value)}' : 'Rp${formatNumber(value)}';

/// `60000` → `60rb`, untuk kartu sempit di layar Jual.
String formatShort(int value) => value >= 1000 && value % 1000 == 0
    ? '${formatNumber(value ~/ 1000)}rb'
    : formatNumber(value);

/// `3.250` → `3,25`
String formatQty(Decimal value) {
  // Tanda ditulis terpisah: `int.parse('-0')` menghilangkan minus dari -0,4.
  final sign = value < Decimal.zero ? '−' : '';
  final parts = value.abs().toString().split('.');
  final whole = formatNumber(int.parse(parts.first));
  return '$sign${[whole, ...parts.skip(1)].join(',')}';
}

/// Untuk isi awal kolom: tanpa titik ribuan, karena titik dibaca sebagai desimal.
String editableQty(Decimal value) => value.toString().replaceAll('.', ',');

/// Menerima koma dan titik. `null` jika bukan angka.
Decimal? parseQty(String input) =>
    Decimal.tryParse(input.trim().replaceAll(',', '.'));

/// Membuang pemisah ribuan. `null` jika kosong.
int? parseRupiah(String input) =>
    int.tryParse(input.replaceAll(RegExp(r'\D'), ''));

String formatClock(DateTime time) =>
    '${time.hour.toString().padLeft(2, '0')}.${time.minute.toString().padLeft(2, '0')}';

int daysBetween(DateTime from, DateTime to) => DateTime.utc(
  to.year,
  to.month,
  to.day,
).difference(DateTime.utc(from.year, from.month, from.day)).inDays;

/// `Besok`, `Hari ini`, `Kemarin`, atau `24 Des 2026`.
String formatDay(DateTime date) => switch (daysBetween(date, DateTime.now())) {
  -1 => 'Besok',
  0 => 'Hari ini',
  1 => 'Kemarin',
  _ => formatDate(date),
};

/// `24 Des 2026`
String formatDate(DateTime date) =>
    '${date.day} ${_months[date.month - 1]} ${date.year}';

/// `24 Des`
String formatShortDate(DateTime date) =>
    '${date.day} ${_months[date.month - 1]}';

/// `Hari ini 08.15`, `Kemarin 17.02`, atau `24 Des 2026`.
String formatWhen(DateTime time) => daysBetween(time, DateTime.now()) <= 1
    ? '${formatDay(time)} ${formatClock(time)}'
    : formatDay(time);

/// `Senin, 28 Desember`
String formatLongDate(DateTime date) =>
    '${_days[date.weekday - 1]}, ${date.day} ${_monthsLong[date.month - 1]}';

/// `28/12`, untuk sumbu grafik.
String formatAxisDate(DateTime date) => '${date.day}/${date.month}';

/// `2026-12-28`, bentuk tanggal di API.
String isoDate(DateTime date) =>
    '${date.year}-${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

/// Menerima `08…`, `62…`, atau `+62…`, dan mengembalikan `62…` untuk wa.me.
String waNumber(String phone) {
  final digits = phone.replaceAll(RegExp(r'\D'), '');
  return digits.startsWith('0') ? '62${digits.substring(1)}' : digits;
}

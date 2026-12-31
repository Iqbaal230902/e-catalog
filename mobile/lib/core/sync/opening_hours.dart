/// Jam dan menit di HP, misalnya jam tutup.
typedef ClockTime = ({int hour, int minute});

/// Jam buka warung. Jam tutup selalu di hari yang sama dengan jam buka.
class OpeningHours {
  const OpeningHours({
    this.open = (hour: 6, minute: 0),
    this.close = (hour: 21, minute: 0),
    this.days = const {1, 2, 3, 4, 5, 6, 7},
  });

  /// Bentuk `6:0|21:0|1234567`. Yang rusak kembali ke nilai awal.
  factory OpeningHours.parse(String? saved) {
    if (saved?.split('|') case [final open, final close, final days]) {
      final hours = OpeningHours(
        open: parseClock(open) ?? (hour: 6, minute: 0),
        close: parseClock(close) ?? (hour: 21, minute: 0),
        days: {for (final day in days.split('')) ?int.tryParse(day)},
      );
      if (hours.isValid) return hours;
    }
    return const OpeningHours();
  }

  final ClockTime open;
  final ClockTime close;

  /// `DateTime.weekday`: 1 Senin sampai 7 Minggu.
  final Set<int> days;

  bool get isValid => days.isNotEmpty && _minutes(open) < _minutes(close);

  OpeningHours copyWith({ClockTime? open, ClockTime? close, Set<int>? days}) =>
      OpeningHours(
        open: open ?? this.open,
        close: close ?? this.close,
        days: days ?? this.days,
      );

  bool isOpen(DateTime now) {
    final minute = now.hour * 60 + now.minute;
    return days.contains(now.weekday) &&
        minute >= _minutes(open) &&
        minute < _minutes(close);
  }

  /// Waktu tutup berikutnya, melewati hari libur.
  DateTime nextClose(DateTime now) {
    var next = nextAt(close, now);
    while (!days.contains(next.weekday)) {
      next = _at(close, next, 1);
    }
    return next;
  }

  String encode() =>
      '${encodeClock(open)}|${encodeClock(close)}|${days.join()}';

  static int _minutes(ClockTime time) => time.hour * 60 + time.minute;
}

String encodeClock(ClockTime time) => '${time.hour}:${time.minute}';

ClockTime? parseClock(String text) =>
    switch (text.split(':').map(int.tryParse).toList()) {
      [final hour?, final minute?] => (hour: hour, minute: minute),
      _ => null,
    };

DateTime _at(ClockTime time, DateTime day, int plus) =>
    DateTime(day.year, day.month, day.day + plus, time.hour, time.minute);

/// Hari ini jika jamnya belum lewat, selain itu besok.
DateTime nextAt(ClockTime time, DateTime now) {
  final today = _at(time, now, 0);
  return today.isAfter(now) ? today : _at(time, now, 1);
}

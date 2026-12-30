typedef DayTotal = ({DateTime date, int sales, int profit});
typedef PeriodTotal = ({DateTime from, DateTime to, int sales, int profit});

/// Hari yang ada penjualannya. Hari tutup tidak ikut menurunkan rata-rata.
Iterable<DayTotal> _open(List<DayTotal> days) =>
    days.where((day) => day.sales > 0);

/// Rata-rata laba per hari jualan. `null` jika belum ada penjualan.
int? averageProfit(List<DayTotal> days) {
  final open = _open(days);
  if (open.isEmpty) return null;
  return (open.fold(0, (sum, day) => sum + day.profit) / open.length).round();
}

/// Hari dengan laba terbesar. `null` jika hanya satu hari jualan atau tidak ada
/// yang untung, karena tidak ada yang bisa dibandingkan.
DayTotal? bestDay(List<DayTotal> days) {
  final open = _open(days);
  if (open.length < 2) return null;
  final best = open.reduce((a, b) => b.profit > a.profit ? b : a);
  return best.profit > 0 ? best : null;
}

/// Laba dari tiap Rp10.000 penjualan, dibulatkan ke Rp100.
int? profitPerTenThousand(int sales, int profit) =>
    sales <= 0 ? null : (profit * 100 / sales).round() * 100;

/// Dua minggu atau kurang: per hari. Lebih panjang: per 7 hari, dihitung mundur
/// dari tanggal terakhir. Yang terbaru di atas.
List<PeriodTotal> periodTotals(List<DayTotal> days) {
  final size = days.length <= 14 ? 1 : 7;
  return [
    for (var end = days.length; end > 0; end -= size)
      _total(days.sublist(end < size ? 0 : end - size, end)),
  ];
}

PeriodTotal _total(List<DayTotal> days) => (
  from: days.first.date,
  to: days.last.date,
  sales: days.fold(0, (sum, day) => sum + day.sales),
  profit: days.fold(0, (sum, day) => sum + day.profit),
);

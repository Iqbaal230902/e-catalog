import '../../features/products/domain/product.dart';
import '../format/format.dart';
import '../router/routes.dart';
import '../strings.dart';

/// Isi satu notifikasi, dan layar yang menjelaskannya.
typedef Notice = ({String title, String body, String route});

/// Tingkat perhatian tiap barang: stok (1 menipis, 2 habis) dan tanggal
/// (1 segera, 2 lewat). Barang yang aman tidak ada di peta.
typedef Attention = Map<String, ({int stock, int expiry})>;

Attention attentionOf(Iterable<Product> products) => {
  for (final product in products)
    if (!product.isArchived &&
        (product.status != StockStatus.ok || product.needsSelling))
      product.id: (
        stock: switch (product.status) {
          StockStatus.ok => 0,
          StockStatus.low => 1,
          StockStatus.out => 2,
        },
        expiry: !product.needsSelling
            ? 0
            : product.expiresInDays! < 0
            ? 2
            : 1,
      ),
};

/// Hanya barang yang memburuk sejak pemberitahuan terakhir, supaya barang yang
/// sama tidak diberitahukan berulang-ulang. `null` jika tidak ada.
Notice? attentionNotice(Attention seen, Iterable<Product> products) {
  const most = 4;
  final now = attentionOf(products);
  final news = [
    for (final product in products)
      if (now[product.id] case final level?)
        if (_reason(seen[product.id], level) case final reason?)
          (name: product.name, reason: reason),
  ];
  if (news.isEmpty) return null;
  final lines = [for (final item in news) '${item.name} ${item.reason}'];
  final route =
      news.any((item) => item.reason == S.isOut || item.reason == S.isLow)
      ? Routes.restock
      : Routes.expiring;
  if (lines.length == 1) {
    return (title: lines.single, body: S.openToCheck, route: route);
  }
  final rest = lines.length - most;
  return (
    title: S.attentionTitle(lines.length),
    body: [...lines.take(most), if (rest > 0) S.andMore(rest)].join(', '),
    route: route,
  );
}

String? _reason(
  ({int stock, int expiry})? before,
  ({int stock, int expiry}) now,
) {
  if (now.expiry > (before?.expiry ?? 0)) {
    return now.expiry == 2 ? S.isExpired : S.isExpiring;
  }
  if (now.stock > (before?.stock ?? 0)) {
    return now.stock == 2 ? S.isOut : S.isLow;
  }
  return null;
}

/// Rekap untuk notifikasi jam tutup, dari `GET /dashboard` terakhir di HP.
/// Tanpa data hari itu, pemilik diajak membuka aplikasi.
Notice closingNotice(
  Map<String, dynamic>? dashboard, {
  required DateTime day,
  required DateTime? loadedAt,
}) {
  if (dashboard == null ||
      loadedAt == null ||
      dashboard['date'] != isoDate(day)) {
    return (
      title: S.closingTitle,
      body: S.closingUnknown,
      route: Routes.reports,
    );
  }
  final sales = dashboard['sales'] as Map<String, dynamic>;
  final count = sales['count'] as int;
  final asOf = S.asOf(formatClock(loadedAt));
  if (count == 0) {
    return (
      title: S.closingTitle,
      body: '${S.closingEmpty} $asOf',
      route: Routes.reports,
    );
  }
  final credit = sales['creditAmount'] as int;
  return (
    title: S.closingSales(formatRupiah(sales['amount'] as int)),
    body: [
      S.salesCount(count),
      if (dashboard['grossProfit'] case final int profit)
        '${S.grossProfit} ${formatRupiah(profit)}',
      if (credit > 0) '${S.newDebt} ${formatRupiah(credit)}',
      asOf,
    ].join(' · '),
    route: Routes.reports,
  );
}

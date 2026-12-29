import 'package:decimal/decimal.dart';

import '../../../core/strings.dart';

/// Pemeriksaan Form Barang, sama dengan validasi server.
bool isBarcodeOrEmpty(String value) =>
    value.isEmpty || RegExp(r'^[A-Za-z0-9]{4,32}$').hasMatch(value);

Map<String, String> checkProduct({
  required String name,
  required int? price,
  required String barcode,
  String openingQty = '',
  Decimal? parsedQty,
  int? openingCost,
}) => {
  if (name.length < 2) 'name': S.errProductName,
  if (price == null) 'price': S.errPrice,
  if (!isBarcodeOrEmpty(barcode)) 'barcode': S.errBarcode,
  if (openingQty.isNotEmpty && parsedQty == null) 'qty': S.errStock,
  if (parsedQty != null && parsedQty > Decimal.zero && openingCost == null)
    'cost': S.errCost,
};

/// Nama field di server → nama kolom di form.
Map<String, String> mapServerFields(Map<String, String> fields) => {
  for (final MapEntry(:key, :value) in fields.entries)
    switch (key) {
      'baseUnit.sellPrice' || 'sellPrice' => 'price',
      'baseUnit.barcode' => 'barcode',
      'opening.qty' => 'qty',
      'opening.totalCost' => 'cost',
      _ => key,
    }: value,
};

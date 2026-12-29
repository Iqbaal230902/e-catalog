import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stokwarung/core/format/format.dart';
import 'package:stokwarung/features/sell/data/cart.dart';

void main() {
  test('Rupiah', () {
    expect(formatRupiah(0), 'Rp0');
    expect(formatRupiah(500), 'Rp500');
    expect(formatRupiah(14000), 'Rp14.000');
    expect(formatRupiah(1234567), 'Rp1.234.567');
    expect(formatRupiah(-5000), '−Rp5.000');
    expect(parseRupiah('1.234.567'), 1234567);
    expect(formatShort(60000), '60rb');
    expect(formatShort(6500), '6.500');
  });

  test('jumlah', () {
    expect(formatQty(Decimal.parse('3.250')), '3,25');
    expect(formatQty(Decimal.parse('1500')), '1.500');
    expect(formatQty(Decimal.parse('-0.4')), '−0,4');
    expect(parseQty('3,25'), Decimal.parse('3.25'));
    expect(parseQty('3.25'), Decimal.parse('3.25'));
    expect(parseQty('abc'), isNull);
  });

  test('qty dari nominal', () {
    expect(qtyFromNominal(5000, 60000), Decimal.parse('0.083'));
    expect(qtyFromNominal(1, 60000), Decimal.zero);
    expect(qtyFromNominal(5000, 0), Decimal.zero);
  });
}

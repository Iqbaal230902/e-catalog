import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:stokwarung/features/products/domain/common_photos.dart';

void main() {
  for (final (name, photo) in [
    ('Terong', 'terong'),
    ('es', 'es-teh'),
    ('Es Batu', 'es-batu'),
    ('Cabai Rawit', 'cabai-rawit'),
    ('Cabai Merah Keriting', 'cabai-merah'),
    ('BAWANG PUTIH', 'bawang-putih'),
    ('Minyak Goreng 1 L', 'minyak-goreng'),
    ('Mi Instan Goreng', 'mi-instan'),
    ('Keripik Kentang', 'keripik'),
    ('Kopi Susu Sachet', 'kopi'),
    ('Susu Cokelat', 'susu'),
    ('Sabun Cuci Piring', 'sabun-cuci-piring'),
    ('Jeruk Medan', 'jeruk'),
  ]) {
    test('$name memakai foto $photo', () {
      expect(commonPhoto(name), 'assets/products/$photo.webp');
    });
  }

  for (final name in [
    'Gula Merah',
    'Sabun Cuci Baju',
    'Daging Ayam',
    'Minyak Kayu Putih',
    'Kertas Nasi', // "es" hanya cocok sebagai kata utuh
    'Pulsa 10.000',
    '123',
  ]) {
    test('$name tetap memakai huruf', () => expect(commonPhoto(name), isNull));
  }

  test('setiap foto ada filenya dan tercatat sumbernya', () {
    final credits = File('assets/products/CREDITS.txt').readAsStringSync();
    final files = Directory('assets/products')
        .listSync()
        .map((file) => file.uri.pathSegments.last)
        .where((name) => name.endsWith('.webp'))
        .toSet();
    expect(files, {for (final photo in commonPhotoNames) '$photo.webp'});
    for (final file in files) {
      expect(credits, contains('\n$file: '));
    }
  });
}

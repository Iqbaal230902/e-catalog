/// Foto bawaan untuk barang umum, dicocokkan lewat nama barang.
///
/// Yang menang adalah kata yang paling awal muncul, lalu yang paling panjang:
/// "Keripik Kentang" memakai foto keripik, "Bawang Merah" bukan "bawang" saja.
String? commonPhoto(String productName) {
  final words = productName
      .toLowerCase()
      .split(RegExp('[^a-z]+'))
      .where((word) => word.isNotEmpty)
      .toList();
  for (var start = 0; start < words.length; start++) {
    for (var end = words.length; end > start; end--) {
      final name = words.sublist(start, end).join(' ');
      if (_noPhoto.contains(name)) return null;
      final photo = _photoByName[name];
      if (photo != null) return 'assets/products/$photo.webp';
    }
  }
  return null;
}

/// Namanya mirip barang umum tetapi wujudnya lain: lebih baik tanpa foto.
const _noPhoto = {
  'gula merah',
  'gula jawa',
  'gula aren',
  'es krim',
  'telur puyuh',
  'telur asin',
  'ikan asin',
  'ikan teri',
  'pisang goreng',
  'sabun colek',
  'kelapa parut',
  'kacang tanah',
  'mi telur',
  'mie telur',
  'gas korek',
  'soda kue',
  'daging ayam',
  'sabun cuci',
  'aqua galon',
  'air mineral galon',
};

/// Nama file foto dan sebutannya di warung.
const _names = {
  'cabai-rawit': ['cabai rawit', 'cabe rawit', 'rawit'],
  'cabai-merah': ['cabai', 'cabe', 'lombok'],
  'bawang-merah': ['bawang merah', 'brambang'],
  'bawang-putih': ['bawang putih'],
  'bawang-bombay': ['bawang bombay', 'bawang bombai'],
  'daun-bawang': ['daun bawang', 'bawang daun'],
  'tomat': ['tomat'],
  'kangkung': ['kangkung'],
  'bayam': ['bayam'],
  'sawi': ['sawi', 'caisim', 'pakcoy', 'pokcoy'],
  'wortel': ['wortel'],
  'kentang': ['kentang'],
  'terong': ['terong', 'terung'],
  'timun': ['timun', 'mentimun', 'ketimun'],
  'kol': ['kol', 'kubis'],
  'buncis': ['buncis'],
  'jagung': ['jagung'],
  'labu-siam': ['labu siam', 'jipang'],
  'tauge': ['tauge', 'toge', 'taoge', 'kecambah'],
  'kunyit': ['kunyit', 'kunir'],
  'jahe': ['jahe'],
  'jeruk-nipis': ['jeruk nipis', 'jeruk limau'],
  'jeruk': ['jeruk'],
  'pisang': ['pisang'],
  'apel': ['apel'],
  'semangka': ['semangka'],
  'pepaya': ['pepaya'],
  'mangga': ['mangga'],
  'nanas': ['nanas'],
  'kelapa': ['kelapa'],
  'tahu': ['tahu'],
  'tempe': ['tempe'],
  'telur': ['telur', 'telor'],
  'ikan': ['ikan'],
  'udang': ['udang'],
  'daging': ['daging', 'daging sapi'],
  'beras': ['beras'],
  'gula': ['gula'],
  'minyak-goreng': ['minyak goreng', 'minyak sayur'],
  'tepung': ['tepung', 'terigu'],
  'garam': ['garam'],
  'kecap': ['kecap'],
  'saus': ['saus', 'saos', 'sambal'],
  'mi-instan': ['mi', 'mie', 'indomie', 'supermi', 'sarimi'],
  'kopi': ['kopi'],
  'teh': ['teh'],
  'air-mineral': ['air mineral', 'air minum', 'aqua', 'le minerale'],
  'susu': ['susu'],
  'soda': ['cola', 'coca cola', 'pepsi', 'soda'],
  'keripik': ['keripik', 'kripik', 'chiki', 'chitato'],
  'biskuit': ['biskuit', 'biscuit', 'roma kelapa', 'kue kering'],
  'roti': ['roti'],
  'permen': ['permen'],
  'cokelat': ['cokelat', 'coklat'],
  'sabun-cuci-piring': ['sabun cuci piring', 'sunlight', 'mama lemon'],
  'sabun-mandi': ['sabun', 'sabun mandi', 'lifebuoy'],
  'sampo': ['sampo', 'shampo', 'shampoo'],
  'pasta-gigi': ['pasta gigi', 'odol', 'pepsodent'],
  'tisu': ['tisu', 'tissue', 'tissu'],
  'gas': ['gas', 'elpiji', 'lpg'],
  'es-batu': ['es batu', 'es kristal'],
  'es-teh': ['es', 'es teh'],
};

/// Semua foto bawaan, untuk memastikan filenya lengkap.
Iterable<String> get commonPhotoNames => _names.keys;

final Map<String, String> _photoByName = {
  for (final MapEntry(key: photo, value: names) in _names.entries)
    for (final name in names) name: photo,
};

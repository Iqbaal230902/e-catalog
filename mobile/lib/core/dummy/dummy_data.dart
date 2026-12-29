/// Data contoh untuk melihat tampilan. Hapus file ini setelah repository memakai API.
library;

import 'package:decimal/decimal.dart';

import '../../features/debts/domain/customer.dart';
import '../../features/history/domain/record.dart';
import '../../features/products/domain/product.dart';

Decimal _d(String value) => Decimal.parse(value);

DateTime _dayFromNow(int days) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day + days);
}

ProductUnit _unit(String name, String factor, int price, [String? barcode]) =>
    ProductUnit(
      id: name,
      name: name,
      factor: _d(factor),
      price: price,
      barcode: barcode,
    );

Product _fresh(
  String id,
  String name,
  String category,
  List<ProductUnit> units, {
  required String stock,
  required String min,
  required String daily,
  required int cost,
  required int freshDays,
  required int age,
}) => Product(
  id: id,
  name: name,
  isFresh: true,
  categoryId: category,
  units: units,
  stock: _d(stock),
  minStock: _d(min),
  dailySales: _d(daily),
  avgCost: Decimal.fromInt(cost),
  freshDays: freshDays,
  receivedDaysAgo: age,
  nearestExpiry: _dayFromNow(freshDays - age),
);

Product _packaged(
  String id,
  String name,
  String category,
  List<ProductUnit> units, {
  required String stock,
  required String min,
  required String daily,
  required int cost,
  int age = 6,
  int? expires,
}) => Product(
  id: id,
  name: name,
  isFresh: false,
  categoryId: category,
  units: units,
  stock: _d(stock),
  minStock: _d(min),
  dailySales: _d(daily),
  avgCost: Decimal.fromInt(cost),
  receivedDaysAgo: age,
  nearestExpiry: expires == null ? null : _dayFromNow(expires),
);

const dummyCategories = [
  'Sayuran',
  'Buah',
  'Bumbu Dapur',
  'Sembako',
  'Minuman',
  'Makanan Ringan',
  'Mi & Instan',
  'Kebutuhan Rumah',
  'Lainnya',
];

final dummyProducts = [
  _fresh(
    'cabai',
    'Cabai Rawit',
    'Bumbu Dapur',
    [
      _unit('kg', '1', 60000),
      _unit('ons', '0.1', 6500),
      _unit('¼ kg', '0.25', 15500),
    ],
    stock: '3.25',
    min: '1',
    daily: '1.85',
    cost: 45000,
    freshDays: 4,
    age: 2,
  ),
  _fresh(
    'kangkung',
    'Kangkung',
    'Sayuran',
    [_unit('ikat', '1', 3000)],
    stock: '15',
    min: '5',
    daily: '12',
    cost: 2000,
    freshDays: 2,
    age: 1,
  ),
  _packaged(
    'telur',
    'Telur Ayam',
    'Sembako',
    [
      _unit('butir', '1', 2000),
      _unit('kg', '16', 30000),
      _unit('papan', '30', 57000),
    ],
    stock: '84',
    min: '30',
    daily: '90',
    cost: 1700,
    age: 4,
  ),
  _fresh(
    'tomat',
    'Tomat',
    'Sayuran',
    [_unit('kg', '1', 14000)],
    stock: '4',
    min: '2',
    daily: '1.5',
    cost: 9000,
    freshDays: 5,
    age: 1,
  ),
  _fresh(
    'bayam',
    'Bayam',
    'Sayuran',
    [_unit('ikat', '1', 3000)],
    stock: '4',
    min: '5',
    daily: '8',
    cost: 2000,
    freshDays: 2,
    age: 3,
  ),
  _packaged(
    'mi-goreng',
    'Mi Instan Goreng',
    'Mi & Instan',
    [_unit('pcs', '1', 3500, '2000000000053'), _unit('dus', '40', 125000)],
    stock: '80',
    min: '20',
    daily: '14',
    cost: 2875,
    expires: 150,
  ),
  _fresh(
    'sawi',
    'Sawi Hijau',
    'Sayuran',
    [_unit('ikat', '1', 4000)],
    stock: '0',
    min: '5',
    daily: '6',
    cost: 2500,
    freshDays: 3,
    age: 4,
  ),
  _fresh(
    'bawang-merah',
    'Bawang Merah',
    'Bumbu Dapur',
    [_unit('kg', '1', 40000), _unit('ons', '0.1', 4500)],
    stock: '5',
    min: '2',
    daily: '0.9',
    cost: 32000,
    freshDays: 30,
    age: 3,
  ),
  _fresh(
    'pisang',
    'Pisang Ambon',
    'Buah',
    [_unit('sisir', '1', 22000)],
    stock: '6',
    min: '2',
    daily: '1.4',
    cost: 16000,
    freshDays: 5,
    age: 5,
  ),
  _packaged(
    'beras',
    'Beras Medium',
    'Sembako',
    [_unit('kg', '1', 14500), _unit('karung', '25', 350000)],
    stock: '50',
    min: '10',
    daily: '7',
    cost: 13000,
  ),
  _packaged(
    'minyak',
    'Minyak Goreng 1 L',
    'Sembako',
    [_unit('pcs', '1', 20000, '2000000000015')],
    stock: '5',
    min: '6',
    daily: '2.5',
    cost: 18000,
    expires: 300,
  ),
  _packaged(
    'susu',
    'Susu UHT 250 ml',
    'Minuman',
    [_unit('pcs', '1', 7000, '2000000000114')],
    stock: '9',
    min: '6',
    daily: '1.2',
    cost: 5700,
    age: 20,
    expires: 5,
  ),
  _packaged(
    'kopi',
    'Kopi Sachet',
    'Minuman',
    [_unit('pcs', '1', 2000), _unit('renteng', '10', 18000)],
    stock: '0',
    min: '20',
    daily: '9',
    cost: 1550,
  ),
  _packaged(
    'sabun',
    'Sabun Cuci Piring',
    'Kebutuhan Rumah',
    [_unit('pcs', '1', 5500)],
    stock: '16',
    min: '4',
    daily: '0.8',
    cost: 4500,
    age: 8,
  ),
];

final _now = DateTime.now();

DateTime _at(int daysAgo, int hour, int minute) =>
    DateTime(_now.year, _now.month, _now.day - daysAgo, hour, minute);

RecordItem _item(String name, String qty, String unit, int subtotal) =>
    RecordItem(name, _d(qty), unit, subtotal);

/// Terbaru dulu.
final dummyRecords = [
  Record(
    id: 'r1',
    type: RecordType.sale,
    at: _at(0, 8, 42),
    by: 'Dewi',
    amount: 9000,
    items: [_item('Kangkung', '3', 'ikat', 9000)],
    isPending: true,
  ),
  Record(
    id: 'r2',
    type: RecordType.sale,
    at: _at(0, 8, 15),
    by: 'Sri',
    amount: 14000,
    debt: 10000,
    customer: 'Bu Ani',
    items: [
      _item('Cabai Rawit', '0.083', 'kg', 5000),
      _item('Kangkung', '3', 'ikat', 9000),
    ],
  ),
  Record(
    id: 'r3',
    type: RecordType.sale,
    at: _at(0, 7, 50),
    by: 'Sri',
    amount: 389000,
    items: [
      _item('Beras Medium', '25', 'kg', 350000),
      _item('Telur Ayam', '12', 'butir', 24000),
      _item('Bawang Merah', '0.375', 'kg', 15000),
    ],
  ),
  Record(
    id: 'r4',
    type: RecordType.payment,
    at: _at(0, 7, 30),
    by: 'Dewi',
    amount: 75000,
    customer: 'Mbak Rini',
  ),
  Record(
    id: 'r5',
    type: RecordType.purchase,
    at: _at(0, 5, 10),
    by: 'Sri',
    amount: 270000,
    note: 'Pasar Induk',
    items: [
      _item('Cabai Rawit', '5', 'kg', 240000),
      _item('Kangkung', '15', 'ikat', 30000),
    ],
  ),
  Record(
    id: 'r6',
    type: RecordType.waste,
    at: _at(1, 18, 5),
    by: 'Sri',
    amount: 8000,
    note: 'Busuk/layu',
    items: [
      _item('Sawi Hijau', '2', 'ikat', 5000),
      _item('Tomat', '0.333', 'kg', 3000),
    ],
  ),
  Record(
    id: 'r7',
    type: RecordType.sale,
    at: _at(1, 17, 2),
    by: 'Dewi',
    amount: 57000,
    isVoided: true,
    items: [_item('Telur Ayam', '1', 'papan', 57000)],
  ),
  Record(
    id: 'r8',
    type: RecordType.sale,
    at: _at(1, 10, 20),
    by: 'Sri',
    amount: 387500,
    items: [
      _item('Mi Instan Goreng', '2', 'dus', 250000),
      _item('Minyak Goreng 1 L', '5', 'pcs', 100000),
      _item('Susu UHT 250 ml', '3', 'pcs', 21000),
      _item('Sabun Cuci Piring', '3', 'pcs', 16500),
    ],
  ),
];

final dummyCustomers = [
  Customer(
    id: 'joko',
    name: 'Pak Joko',
    phone: '0813-3333-4444',
    limit: 200000,
    balance: 310000,
    debtSince: _at(42, 9, 0),
    lines: [
      DebtLine(
        title: 'Beras, Minyak',
        amount: 110000,
        balanceAfter: 310000,
        at: _at(12, 9, 10),
      ),
      DebtLine(
        title: 'Utang lama',
        amount: 200000,
        balanceAfter: 200000,
        at: _at(42, 9, 0),
      ),
    ],
  ),
  Customer(
    id: 'ani',
    name: 'Bu Ani',
    phone: '0812-1111-2222',
    note: 'Rumah cat hijau',
    limit: 200000,
    balance: 135000,
    debtSince: _at(8, 10, 0),
    lastPaymentAt: _at(4, 16, 0),
    lines: [
      DebtLine(
        title: 'Cabai, Kangkung',
        amount: 10000,
        balanceAfter: 135000,
        at: _at(0, 8, 15),
      ),
      DebtLine(
        title: 'Bayar',
        amount: -50000,
        balanceAfter: 125000,
        at: _at(4, 16, 0),
      ),
      DebtLine(
        title: 'Beras, Telur +2 lainnya',
        amount: 175000,
        balanceAfter: 175000,
        at: _at(8, 10, 0),
      ),
    ],
  ),
  Customer(
    id: 'rini',
    name: 'Mbak Rini',
    note: 'Kos belakang',
    balance: 45000,
    debtSince: _at(2, 19, 0),
    lastPaymentAt: _at(0, 7, 30),
    lines: [
      DebtLine(
        title: 'Bayar',
        amount: -75000,
        balanceAfter: 45000,
        at: _at(0, 7, 30),
      ),
      DebtLine(
        title: 'Mi Instan, Kopi',
        amount: 120000,
        balanceAfter: 120000,
        at: _at(2, 19, 0),
      ),
    ],
  ),
  Customer(
    id: 'tini',
    name: 'Bu Tini',
    note: 'Rumah pojok',
    balance: 0,
    lastPaymentAt: _at(1, 9, 0),
    lines: [
      DebtLine(
        title: 'Bayar',
        amount: -60000,
        balanceAfter: 0,
        at: _at(1, 9, 0),
      ),
      DebtLine(
        title: 'Utang lama',
        amount: 60000,
        balanceAfter: 60000,
        at: _at(15, 9, 0),
      ),
    ],
  ),
  Customer(
    id: 'budi',
    name: 'Pak Budi',
    phone: '0813-5555-6666',
    balance: -5000,
    lastPaymentAt: _at(3, 9, 0),
    lines: [
      DebtLine(
        title: 'Bayar',
        amount: -50000,
        balanceAfter: -5000,
        at: _at(3, 9, 0),
      ),
      DebtLine(
        title: 'Utang lama',
        amount: 45000,
        balanceAfter: 45000,
        at: _at(12, 9, 0),
      ),
    ],
  ),
];

const dummyWarungName = 'Warung Bu Sri';
const dummyGrossProfitToday = 38865;

const dummyStaff = [
  (name: 'Sri', phone: '0812-3456-7890', isOwner: true, isActive: true),
  (name: 'Dewi', phone: '0812-9876-5432', isOwner: false, isActive: true),
  (name: 'Agus', phone: '0813-2222-1111', isOwner: false, isActive: false),
];

const dummySuppliers = [
  (name: 'Pak Hadi Sayur', note: 'Pasar Induk, los 12'),
  (name: 'Grosir Makmur', note: 'Antar tiap Selasa'),
  (name: 'Telur Bu Yanti', note: '0812-7777-8888'),
];

/// Tujuh hari terakhir, terlama dulu.
final dummyReport = (
  days: [
    for (final (i, sales) in [
      352000,
      418000,
      376000,
      455000,
      338000,
      387500,
      412000,
    ].indexed)
      (date: _at(6 - i, 0, 0), sales: sales),
  ],
  sales: 2738500,
  grossProfit: 670000,
  cashIn: 2695000,
  newDebt: 310000,
  waste: const [
    (reason: 'Busuk/layu', cost: 62000),
    (reason: 'Susut timbangan', cost: 15000),
    (reason: 'Dipakai sendiri', cost: 9000),
  ],
  adjustment: 15000,
  writeOff: 20000,
  top: const [
    (name: 'Beras Medium', sales: 725000, profit: 75000, waste: 0),
    (name: 'Telur Ayam', sales: 540000, profit: 81000, waste: 5000),
    (name: 'Cabai Rawit', sales: 486000, profit: 121500, waste: 27000),
    (name: 'Mi Instan Goreng', sales: 343000, profit: 61250, waste: 0),
    (name: 'Kangkung', sales: 252000, profit: 84000, waste: 18000),
  ],
);

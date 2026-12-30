import '../../../core/network/api_client.dart';

class Customer {
  const Customer({
    required this.id,
    required this.name,
    this.balance = 0,
    this.phone,
    this.note,
    this.limit,
    this.debtSince,
    this.lastPaymentAt,
    this.isArchived = false,
  });

  factory Customer.fromJson(Json json) => Customer(
    id: json['id'] as String,
    name: json['name'] as String,
    phone: json['phone'] as String?,
    note: json['note'] as String?,
    limit: json['debtLimit'] as int?,
    balance: json['debtBalance'] as int,
    debtSince: _time(json['debtSince']),
    lastPaymentAt: _time(json['lastPaymentAt']),
    isArchived: json['archived'] as bool,
  );

  static DateTime? _time(Object? value) =>
      value == null ? null : DateTime.parse(value as String).toLocal();

  final String id;
  final String name;
  final String? phone;
  final String? note;
  final int? limit;

  /// Negatif berarti titipan.
  final int balance;
  final DateTime? debtSince;
  final DateTime? lastPaymentAt;
  final bool isArchived;

  bool get overLimit => limit != null && balance > limit!;

  /// Saldo setelah catatan yang belum terkirim.
  Customer after(int change, DateTime at) => Customer(
    id: id,
    name: name,
    phone: phone,
    note: note,
    limit: limit,
    balance: balance + change,
    debtSince: balance + change > 0 ? debtSince ?? at : null,
    lastPaymentAt: change < 0 ? at : lastPaymentAt,
    isArchived: isArchived && change == 0,
  );
}

/// Satu baris di buku kasbon.
class DebtLine {
  const DebtLine({
    required this.kind,
    required this.sourceId,
    required this.isReversal,
    required this.amount,
    required this.balanceAfter,
    required this.at,
    required this.by,
    required this.canVoid,
    this.note,
  });

  factory DebtLine.fromJson(Json json) => DebtLine(
    kind: json['kind'] as String,
    sourceId: json['sourceId'] as String,
    isReversal: json['isReversal'] as bool,
    amount: json['amount'] as int,
    balanceAfter: json['balanceAfter'] as int,
    at: DateTime.parse(json['occurredAt'] as String).toLocal(),
    by: json['createdByName'] as String,
    canVoid: json['canVoid'] as bool,
    note: json['note'] as String?,
  );

  final String kind;
  final String sourceId;
  final bool isReversal;

  /// Positif menambah kasbon, negatif mengurangi.
  final int amount;
  final int balanceAfter;
  final DateTime at;
  final String by;
  final bool canVoid;
  final String? note;
}

final _titles = RegExp(
  r'\b(bu|ibu|pak|bapak|bpk|mbak|mba|mas|bang|kak|mbah)\b',
);

String _plain(String name) => name
    .toLowerCase()
    .replaceAll(_titles, ' ')
    .replaceAll(RegExp(r'[^a-z0-9]+'), '');

/// "Bu Tini" mirip "Ibu Tinni" atau "tini". Untuk bertanya, bukan menggabungkan.
bool isSimilarName(String a, String b) {
  final (x, y) = (_plain(a), _plain(b));
  if (x.length < 3 || y.length < 3) return x.isNotEmpty && x == y;
  return x.contains(y) || y.contains(x) || _isOneEditAway(x, y);
}

bool _isOneEditAway(String a, String b) {
  final (short, long) = a.length <= b.length ? (a, b) : (b, a);
  if (long.length - short.length > 1) return false;
  var i = 0;
  while (i < short.length && short[i] == long[i]) {
    i++;
  }
  return short.substring(short.length == long.length ? _next(i, short) : i) ==
      long.substring(_next(i, long));
}

int _next(int i, String text) => i < text.length ? i + 1 : i;

class DebtLine {
  const DebtLine({
    required this.title,
    required this.amount,
    required this.balanceAfter,
    required this.at,
  });

  final String title;

  /// Positif menambah kasbon, negatif mengurangi.
  final int amount;
  final int balanceAfter;
  final DateTime at;
}

class Customer {
  const Customer({
    required this.id,
    required this.name,
    required this.balance,
    required this.lines,
    this.phone,
    this.note,
    this.limit,
    this.debtSince,
    this.lastPaymentAt,
  });

  final String id;
  final String name;
  final String? phone;
  final String? note;
  final int? limit;

  /// Negatif berarti titipan.
  final int balance;
  final DateTime? debtSince;
  final DateTime? lastPaymentAt;

  /// Terbaru dulu.
  final List<DebtLine> lines;

  bool get overLimit => limit != null && balance > limit!;
}

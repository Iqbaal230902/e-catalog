import '../../../core/network/api_client.dart';

enum Role { owner, staff }

/// Akun yang sedang masuk beserta warungnya, dari `GET /me`.
class Account {
  const Account({
    required this.userId,
    required this.name,
    required this.phone,
    required this.role,
    required this.mustChangePin,
    required this.warungName,
    this.address,
    this.staffCanPurchase = false,
    this.staffCanChangePrice = false,
    this.staffCanGiveCredit = false,
    this.expiryAlertDays = 7,
  });

  factory Account.fromJson(Json json) {
    final user = json['user'] as Json;
    final warung = json['warung'] as Json;
    return Account(
      userId: user['id'] as String,
      name: user['name'] as String,
      phone: user['phone'] as String,
      role: user['role'] == 'OWNER' ? Role.owner : Role.staff,
      mustChangePin: user['mustChangePin'] as bool,
      warungName: warung['name'] as String,
      address: warung['address'] as String?,
      // Sesi yang tersimpan sebelum versi ini belum punya izin-izin ini.
      staffCanPurchase: warung['staffCanPurchase'] as bool? ?? false,
      staffCanChangePrice: warung['staffCanChangePrice'] as bool? ?? false,
      staffCanGiveCredit: warung['staffCanGiveCredit'] as bool? ?? false,
      expiryAlertDays: warung['expiryAlertDays'] as int? ?? 7,
    );
  }

  final String userId;
  final String name;
  final String phone;
  final Role role;
  final bool mustChangePin;
  final String warungName;
  final String? address;
  final bool staffCanPurchase;
  final bool staffCanChangePrice;
  final bool staffCanGiveCredit;

  /// Barang kemasan diperingatkan sekian hari sebelum kedaluwarsa.
  final int expiryAlertDays;

  bool get isOwner => role == Role.owner;
  bool get canPurchase => isOwner || staffCanPurchase;
  bool get canChangePrice => isOwner || staffCanChangePrice;
  bool get canGiveCredit => isOwner || staffCanGiveCredit;
}

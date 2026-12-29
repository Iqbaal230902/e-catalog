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
    );
  }

  final String userId;
  final String name;
  final String phone;
  final Role role;
  final bool mustChangePin;
  final String warungName;
}

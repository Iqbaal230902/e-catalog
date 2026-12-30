import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../auth/data/session.dart';

class StaffMember {
  const StaffMember({
    required this.id,
    required this.name,
    required this.phone,
    required this.isOwner,
    required this.isActive,
  });

  factory StaffMember.fromJson(Json json) => StaffMember(
    id: json['id'] as String,
    name: json['name'] as String,
    phone: json['phone'] as String,
    isOwner: json['role'] == 'OWNER',
    isActive: json['isActive'] as bool,
  );

  final String id;
  final String name;
  final String phone;
  final bool isOwner;
  final bool isActive;
}

final staffProvider = FutureProvider<List<StaffMember>>((ref) async {
  ref.watch(accountProvider.select((account) => account?.userId));
  final response = await ref.watch(apiClientProvider).get('/staff');
  return [
    for (final item in response['data'] as List)
      StaffMember.fromJson(item as Json),
  ];
});

class StaffRepository {
  StaffRepository(this._ref);

  final Ref _ref;

  ApiClient get _api => _ref.read(apiClientProvider);

  Future<void> add({
    required String name,
    required String phone,
    required String pin,
  }) async {
    await _api.post('/staff', {'name': name, 'phone': phone, 'pin': pin});
    _ref.invalidate(staffProvider);
  }

  Future<void> setActive(String id, {required bool isActive}) async {
    await _api.patch('/staff/$id', {'isActive': isActive});
    _ref.invalidate(staffProvider);
  }

  Future<void> resetPin(String id, String pin) =>
      _api.post('/staff/$id/reset-pin', {'pin': pin});
}

final staffRepositoryProvider = Provider<StaffRepository>(StaffRepository.new);

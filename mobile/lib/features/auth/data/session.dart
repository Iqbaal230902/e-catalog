import 'package:flutter_riverpod/flutter_riverpod.dart';

enum Role { owner, staff }

/// Sementara dipilih dari layar Lainnya untuk melihat tampilan tiap peran.
/// F01 menggantinya dengan peran dari server.
class RoleNotifier extends Notifier<Role> {
  @override
  Role build() => Role.owner;

  void toggle() => state = state == Role.owner ? Role.staff : Role.owner;
}

final roleProvider = NotifierProvider<RoleNotifier, Role>(RoleNotifier.new);

final isOwnerProvider = Provider<bool>(
  (ref) => ref.watch(roleProvider) == Role.owner,
);

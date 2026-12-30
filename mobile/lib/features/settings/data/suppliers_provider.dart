import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/sync/cached_api.dart';

class Supplier {
  const Supplier({
    required this.id,
    required this.name,
    required this.isArchived,
    this.phone,
    this.note,
  });

  factory Supplier.fromJson(Json json) => Supplier(
    id: json['id'] as String,
    name: json['name'] as String,
    phone: json['phone'] as String?,
    note: json['note'] as String?,
    isArchived: json['archived'] as bool,
  );

  final String id;
  final String name;
  final String? phone;
  final String? note;
  final bool isArchived;
}

final suppliersProvider = StreamProvider.autoDispose<Loaded<List<Supplier>>>(
  (ref) => ref
      .watch(cachedApiProvider)
      .watch('/suppliers')
      .map(
        (loaded) => loaded.map(
          (response) => [
            for (final item in response['data'] as List)
              Supplier.fromJson(item as Json),
          ],
        ),
      ),
);

/// Menyimpan supplier baru ([id] `null`) atau yang sudah ada.
final saveSupplierProvider =
    Provider<Future<void> Function(String? id, Json changes)>(
      (ref) => (id, changes) async {
        final api = ref.read(apiClientProvider);
        await (id == null
            ? api.post('/suppliers', changes)
            : api.patch('/suppliers/$id', changes));
        ref.invalidate(suppliersProvider);
      },
    );

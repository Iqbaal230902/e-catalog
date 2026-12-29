import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/dummy/dummy_data.dart';
import '../../auth/data/session.dart';
import '../domain/record.dart';

/// Penjaga hanya melihat catatannya sendiri.
final recordsProvider = Provider<List<Record>>(
  (ref) => ref.watch(isOwnerProvider)
      ? dummyRecords
      : dummyRecords.where((r) => r.by == 'Dewi').toList(),
);

final recordProvider = Provider.family<Record?, String>(
  (ref, id) => ref.watch(recordsProvider).where((r) => r.id == id).firstOrNull,
);

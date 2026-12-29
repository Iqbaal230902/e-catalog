import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/dummy/dummy_data.dart';
import '../domain/customer.dart';

final customersProvider = Provider<List<Customer>>((ref) => dummyCustomers);

final customerProvider = Provider.family<Customer?, String>(
  (ref, id) =>
      ref.watch(customersProvider).where((c) => c.id == id).firstOrNull,
);

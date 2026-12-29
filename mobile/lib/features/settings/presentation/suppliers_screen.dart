import '../../../shared/ui.dart';
import '../data/suppliers_provider.dart';

class SuppliersScreen extends ConsumerWidget {
  const SuppliersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AppPage(
      isSample: true,
      title: S.suppliersTitle,
      fab: FloatingActionButton.extended(
        onPressed: () => showSaved(context, S.suppliersTitle),
        icon: const Icon(Icons.add),
        label: const Text(S.suppliersTitle),
      ),
      children: [
        AppCard.rows(
          rows: [
            for (final supplier in ref.watch(suppliersProvider))
              ListTile(
                title: Text(supplier.name),
                subtitle: Muted(supplier.note),
                trailing: const Icon(Icons.edit_outlined),
                onTap: () => showSaved(context, S.edit),
              ),
          ],
        ),
      ],
    );
  }
}

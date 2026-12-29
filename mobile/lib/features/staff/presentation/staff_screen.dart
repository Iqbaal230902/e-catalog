import '../../../shared/ui.dart';
import '../data/staff_provider.dart';

class StaffScreen extends ConsumerWidget {
  const StaffScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AppPage(
      isSample: true,
      title: S.staffTitle,
      fab: FloatingActionButton.extended(
        onPressed: () => showSaved(context, S.addStaff),
        icon: const Icon(Icons.person_add_alt),
        label: const Text(S.addStaff),
      ),
      children: [
        AppCard.rows(
          rows: [
            for (final person in ref.watch(staffProvider))
              ListTile(
                leading: CircleAvatar(
                  backgroundColor: context.colors.primaryContainer,
                  foregroundColor: context.colors.primary,
                  child: Text(person.name[0]),
                ),
                title: Text(person.name, style: context.text.titleMedium),
                subtitle: Muted(
                  [
                    person.isOwner ? S.owner : S.staffMember,
                    person.phone,
                    if (!person.isActive) S.inactive,
                  ].join(' · '),
                ),
                trailing: person.isOwner
                    ? null
                    : PopupMenuButton<void>(
                        itemBuilder: (_) => [
                          PopupMenuItem(
                            onTap: () => showSaved(context, S.resetPin),
                            child: const Text(S.resetPin),
                          ),
                          PopupMenuItem(
                            onTap: () => showSaved(context, S.saved),
                            child: Text(
                              person.isActive ? S.deactivate : S.activate,
                            ),
                          ),
                        ],
                      ),
              ),
          ],
        ),
      ],
    );
  }
}

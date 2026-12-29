import '../../../shared/ui.dart';
import '../../history/data/records_provider.dart';
import '../../history/presentation/record_widgets.dart';

class OutboxScreen extends ConsumerWidget {
  const OutboxScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pending = ref.watch(recordsProvider).where((r) => r.isPending);
    return AppPage(
      isSample: true,
      title: S.outboxTitle,
      children: [
        const Notice(text: S.offlineNote, icon: Icons.cloud_off_outlined),
        const SectionTitle(S.needsCheck),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const ValueRow(
                label: S.sampleFailedTitle,
                value: S.sampleFailedAmount,
                isStrong: true,
              ),
              const StatusLabel(
                icon: Icons.error_outline,
                text: S.sampleFailedReason,
                tone: Tone.danger,
              ),
              const SizedBox(height: AppSpace.md),
              Wrap(
                spacing: AppSpace.sm,
                children: [
                  FilledButton(
                    onPressed: () => context.push(Routes.sell),
                    child: const Text(S.fix),
                  ),
                  OutlinedButton(
                    onPressed: () => showSaved(context, S.deleted),
                    child: const Text(S.delete),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SectionTitle(S.waitingSignal),
        AppCard.rows(
          rows: [for (final record in pending) RecordTile(record: record)],
        ),
      ],
    );
  }
}

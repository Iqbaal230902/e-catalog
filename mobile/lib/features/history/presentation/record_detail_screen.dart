import '../../../shared/ui.dart';
import '../data/records_provider.dart';
import '../domain/record.dart';
import 'record_widgets.dart';

class RecordDetailScreen extends ConsumerWidget {
  const RecordDetailScreen({required this.id, super.key});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final record = ref.watch(recordProvider(id));
    if (record == null) {
      return const AppPage(title: '', children: [EmptyState(S.noRecords)]);
    }
    final paid = record.amount - record.debt;
    return AppPage(
      isSample: true,
      title: record.type.label,
      bottom: record.isVoided
          ? null
          : OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: context.colors.error,
              ),
              onPressed: () => _confirmVoid(context, record, paid),
              child: const Text(S.voidRecord),
            ),
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                formatRupiah(record.amount),
                style: context.text.displaySmall,
              ),
              Muted(S.recordedBy(formatWhen(record.at), record.by)),
              if (record.note != null) Muted(record.note!),
              if (record.isVoided) ...[
                const SizedBox(height: AppSpace.sm),
                const StatusLabel(
                  icon: Icons.block,
                  text: S.voided,
                  tone: Tone.danger,
                ),
              ],
            ],
          ),
        ),
        if (record.items.isNotEmpty) ...[
          const SectionTitle(S.items),
          AppCard(
            child: Column(
              children: [
                for (final item in record.items)
                  ValueRow(
                    label: '${item.name}\n${formatQty(item.qty)} ${item.unit}',
                    value: formatRupiah(item.subtotal),
                  ),
              ],
            ),
          ),
        ],
        if (record.customer != null) ...[
          const SectionTitle(S.debtsTitle),
          AppCard(
            child: Column(
              children: [
                ValueRow(label: S.customer, value: record.customer!),
                ValueRow(label: S.paid, value: formatRupiah(paid)),
                if (record.debt > 0)
                  ValueRow(
                    label: S.owed,
                    value: formatRupiah(record.debt),
                    isStrong: true,
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  void _confirmVoid(BuildContext context, Record record, int paid) {
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (sheet) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpace.screen,
                ),
                child: Text(S.voidWhy, style: context.text.titleLarge),
              ),
              for (final reason in S.voidReasons)
                ListTile(
                  minTileHeight: AppSize.primaryButton,
                  title: Text(reason),
                  onTap: () {
                    Navigator.pop(sheet);
                    showSaved(
                      context,
                      record.type == RecordType.sale && paid > 0
                          ? S.returnMoney(formatRupiah(paid))
                          : S.voided,
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}

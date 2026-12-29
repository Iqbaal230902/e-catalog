import '../../../shared/ui.dart';
import '../domain/record.dart';

extension RecordLabels on RecordType {
  String get label => switch (this) {
    RecordType.sale => S.typeSale,
    RecordType.purchase => S.recordPurchase,
    RecordType.waste => S.recordWaste,
    RecordType.payment => S.recordDebtPayment,
  };

  IconData get icon => switch (this) {
    RecordType.sale => Icons.point_of_sale,
    RecordType.purchase => Icons.move_to_inbox,
    RecordType.waste => Icons.delete_outline,
    RecordType.payment => Icons.payments_outlined,
  };
}

String recordTitle(Record record) {
  if (record.type == RecordType.payment) {
    return '${record.type.label} · ${record.customer}';
  }
  final names = record.items.map((item) => item.name).toList();
  final rest = names.length - 2;
  return names.take(2).join(', ') + (rest > 0 ? S.andOthers(rest) : '');
}

class RecordTile extends StatelessWidget {
  const RecordTile({required this.record, super.key});

  final Record record;

  @override
  Widget build(BuildContext context) {
    final strike = record.isVoided ? TextDecoration.lineThrough : null;
    return InkWell(
      onTap: () => context.push(Routes.record(record.id)),
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.md),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              record.isPending ? Icons.schedule : record.type.icon,
              color: context.colors.primary,
              semanticLabel: record.type.label,
            ),
            const SizedBox(width: AppSpace.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSpace.xs / 2,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          recordTitle(record),
                          style: context.text.titleMedium?.copyWith(
                            decoration: strike,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpace.sm),
                      Text(
                        formatRupiah(record.amount),
                        style: context.text.titleMedium?.copyWith(
                          decoration: strike,
                        ),
                      ),
                    ],
                  ),
                  Muted(
                    '${record.type.label} · ${formatClock(record.at)} · ${record.by}',
                  ),
                  if (record.debt > 0)
                    StatusLabel(
                      icon: Icons.menu_book_outlined,
                      text: S.debtOf(
                        formatRupiah(record.debt),
                        record.customer ?? '',
                      ),
                      tone: Tone.warning,
                    ),
                  if (record.isPending)
                    const StatusLabel(
                      icon: Icons.schedule,
                      text: S.waitingSignal,
                      tone: Tone.warning,
                    ),
                  if (record.isVoided)
                    const StatusLabel(
                      icon: Icons.block,
                      text: S.voided,
                      tone: Tone.danger,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Satu barang di dalam catatan, dipakai riwayat stok di Detail Barang.
class RecordItemRow extends StatelessWidget {
  const RecordItemRow({required this.record, required this.item, super.key});

  final Record record;
  final RecordItem item;

  @override
  Widget build(BuildContext context) {
    final isIn = record.type == RecordType.purchase;
    return Padding(
      padding: const EdgeInsets.all(AppSpace.lg),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(record.type.label, style: context.text.titleMedium),
                Muted('${formatWhen(record.at)} · ${record.by}'),
              ],
            ),
          ),
          Text(
            '${isIn ? '+' : '−'}${formatQty(item.qty)} ${item.unit}',
            style: context.text.titleMedium?.copyWith(
              color: isIn ? context.colors.primary : null,
            ),
          ),
        ],
      ),
    );
  }
}

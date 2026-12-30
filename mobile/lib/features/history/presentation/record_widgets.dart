import '../../../shared/ui.dart';
import '../domain/record.dart';

extension RecordLabels on RecordType {
  String get label => switch (this) {
    RecordType.sale => S.typeSale,
    RecordType.purchase => S.recordPurchase,
    RecordType.waste => S.recordWaste,
    RecordType.opening => S.movementType('OPENING'),
    RecordType.adjustment => S.opnameTitle,
    RecordType.payment => S.recordDebtPayment,
    RecordType.oldDebt => S.oldDebt,
    RecordType.writeOff => S.debtWrittenOff,
  };

  IconData get icon => switch (this) {
    RecordType.sale => Icons.point_of_sale,
    RecordType.purchase => Icons.move_to_inbox,
    RecordType.waste => Icons.delete_outline,
    RecordType.opening => Icons.inventory_2_outlined,
    RecordType.adjustment => Icons.fact_check_outlined,
    RecordType.payment => Icons.payments_outlined,
    RecordType.oldDebt => Icons.menu_book_outlined,
    RecordType.writeOff => Icons.money_off,
  };

  Tone get tone => switch (this) {
    RecordType.sale || RecordType.payment => Tone.good,
    RecordType.purchase || RecordType.opening => Tone.info,
    RecordType.waste || RecordType.writeOff => Tone.danger,
    RecordType.adjustment => Tone.accent,
    RecordType.oldDebt => Tone.warning,
  };

  /// Rusak, stok awal, dan opname tidak punya nilai uang untuk ditampilkan.
  bool get hasAmount => switch (this) {
    RecordType.waste || RecordType.opening || RecordType.adjustment => false,
    _ => true,
  };
}

String recordTitle(Record record) => record.type.isDebtRecord
    ? '${record.type.label} · ${record.customer}'
    : record.title;

class RecordTile extends StatelessWidget {
  const RecordTile({required this.record, this.onTap, super.key});

  final Record record;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final style = context.text.titleMedium?.copyWith(
      decoration: record.isVoided ? TextDecoration.lineThrough : null,
    );
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.md),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ExcludeSemantics(
              child: ToneIcon(
                record.isPending ? Icons.schedule : record.type.icon,
                record.type.tone,
              ),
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
                      Expanded(child: Text(recordTitle(record), style: style)),
                      if (record.type.hasAmount) ...[
                        const SizedBox(width: AppSpace.sm),
                        Text(formatRupiah(record.amount), style: style),
                      ],
                    ],
                  ),
                  Muted(
                    [
                      record.type.label,
                      record.isPending
                          ? formatWhen(record.at)
                          : formatClock(record.at),
                      if (record.by.isNotEmpty) record.by,
                    ].join(' · '),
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

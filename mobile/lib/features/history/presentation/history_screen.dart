import '../../../shared/ui.dart';
import '../data/records_provider.dart';
import '../domain/record.dart';
import 'record_widgets.dart';

class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  String _filter = S.all;

  bool _matches(Record record) =>
      _filter == S.all ||
      record.type.label == _filter ||
      (_filter == S.debtsTitle && record.debt > 0);

  @override
  Widget build(BuildContext context) {
    final groups = <String, List<Record>>{};
    for (final record in ref.watch(recordsProvider).where(_matches)) {
      groups.putIfAbsent(formatDay(record.at), () => []).add(record);
    }
    return AppPage(
      isSample: true,
      title: S.navHistory,
      children: [
        ChoiceChips(
          options: [
            S.all,
            for (final type in RecordType.values) type.label,
            S.debtsTitle,
          ],
          selected: _filter,
          onSelected: (value) => setState(() => _filter = value),
        ),
        if (groups.isEmpty) const EmptyState(S.noRecords),
        for (final MapEntry(key: day, value: records) in groups.entries) ...[
          Padding(
            padding: const EdgeInsets.only(
              top: AppSpace.lg,
              bottom: AppSpace.sm,
            ),
            child: ValueRow(
              label: day,
              isStrong: true,
              value: S.salesOfDay(
                formatRupiah(
                  records
                      .where((r) => r.type == RecordType.sale && !r.isVoided)
                      .fold(0, (sum, r) => sum + r.amount),
                ),
              ),
            ),
          ),
          AppCard.rows(
            rows: [for (final record in records) RecordTile(record: record)],
          ),
        ],
      ],
    );
  }
}

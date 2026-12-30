import '../../../shared/ui.dart';
import '../../auth/data/session.dart';
import '../../staff/data/staff_provider.dart';
import '../data/records_provider.dart';
import '../domain/record.dart';
import 'record_widgets.dart';

class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  static const _types = [
    RecordType.sale,
    RecordType.purchase,
    RecordType.waste,
    RecordType.payment,
  ];

  Future<void> _loadMore(BuildContext context, WidgetRef ref) async {
    try {
      await ref.read(historyProvider.notifier).loadMore();
    } on ApiException catch (error) {
      if (context.mounted) showMessage(context, errorText(error));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(historyProvider);
    final filter = ref.watch(historyFilterProvider);
    final choose = ref.read(historyFilterProvider.notifier);
    final pending = [
      for (final entry in ref.watch(pendingProvider))
        if (entry.kind != OutboxKind.customer) Record.fromEntry(entry),
    ].reversed;
    void refresh() => ref.invalidate(historyProvider);

    return AppPage(
      title: S.navHistory,
      isRefreshing:
          (history.isLoading && history.hasValue) ||
          (history.value?.isRefreshing ?? false),
      onRefresh: () async {
        refresh();
        try {
          await ref.read(historyProvider.future);
        } on ApiException {
          // Sudah ditampilkan di layar.
        }
      },
      actions: [
        if (ref.watch(isOwnerProvider)) const _StaffFilter(),
        IconButton(
          tooltip: S.chooseDates,
          icon: Icon(
            filter.from == null ? Icons.calendar_today_outlined : Icons.event,
          ),
          onPressed: () async {
            final range = await pickDates(context, filter.from, filter.to);
            if (range != null) choose.showDates(range.start, range.end);
          },
        ),
      ],
      children: [
        ChoiceChips(
          options: [S.all, for (final type in _types) type.label, S.debtsTitle],
          selected: filter.hasDebt ? S.debtsTitle : filter.type?.label ?? S.all,
          onSelected: (label) => choose.showType(
            _types.where((type) => type.label == label).firstOrNull,
            hasDebt: label == S.debtsTitle,
          ),
        ),
        if ((filter.from, filter.to) case (final from?, final to?))
          Align(
            alignment: Alignment.centerLeft,
            child: InputChip(
              label: Text(S.dateRange(formatDay(from), formatDay(to))),
              onDeleted: () => choose.showDates(null, null),
            ),
          ),
        if (filter.isDefault && pending.isNotEmpty) ...[
          const SectionTitle(S.waitingSignal),
          AppCard.rows(
            rows: [
              for (final record in pending)
                RecordTile(
                  record: record,
                  onTap: () => context.push(Routes.outbox),
                ),
            ],
          ),
        ],
        const SizedBox(height: AppSpace.sm),
        LoadedView(
          value: history,
          onRetry: refresh,
          builder: (data) =>
              _Days(history: data, onMore: () => _loadMore(context, ref)),
        ),
      ],
    );
  }
}

Future<DateTimeRange?> pickDates(
  BuildContext context,
  DateTime? from,
  DateTime? to,
) {
  final today = DateUtils.dateOnly(DateTime.now());
  return showDateRangePicker(
    context: context,
    firstDate: DateTime(today.year - 3),
    lastDate: today,
    initialDateRange: from == null || to == null
        ? null
        : DateTimeRange(start: from, end: to),
  );
}

class _StaffFilter extends ConsumerWidget {
  const _StaffFilter();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final people = ref.watch(staffProvider).value ?? const [];
    final chosen = ref.watch(historyFilterProvider).byId;
    return PopupMenuButton<String>(
      tooltip: S.chooseStaff,
      icon: Icon(chosen == null ? Icons.person_outline : Icons.person),
      initialValue: chosen ?? '',
      onSelected: (id) => ref
          .read(historyFilterProvider.notifier)
          .showBy(id.isEmpty ? null : id),
      itemBuilder: (_) => [
        const PopupMenuItem(value: '', child: Text(S.all)),
        for (final person in people)
          PopupMenuItem(value: person.id, child: Text(person.name)),
      ],
    );
  }
}

class _Days extends StatelessWidget {
  const _Days({required this.history, required this.onMore});

  final History history;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final days = <String, List<Record>>{};
    for (final record in history.records) {
      days.putIfAbsent(formatDay(record.at), () => []).add(record);
    }
    if (days.isEmpty) return const EmptyState(S.noRecords);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final MapEntry(key: day, value: records) in days.entries) ...[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
            child: ValueRow(
              label: day,
              isStrong: true,
              value: _salesOf(records),
            ),
          ),
          AppCard.rows(
            rows: [
              for (final record in records)
                RecordTile(
                  record: record,
                  onTap: () =>
                      context.push(Routes.record(record.id), extra: record),
                ),
            ],
          ),
        ],
        if (history.hasMore)
          TextButton(onPressed: onMore, child: const Text(S.showMore)),
      ],
    );
  }

  String _salesOf(List<Record> records) {
    final sales = records.where(
      (r) => r.type == RecordType.sale && !r.isVoided,
    );
    if (sales.isEmpty || !history.isDayComplete(records.first.at)) return '';
    return S.salesOfDay(
      formatRupiah(sales.fold(0, (sum, r) => sum + r.amount)),
    );
  }
}

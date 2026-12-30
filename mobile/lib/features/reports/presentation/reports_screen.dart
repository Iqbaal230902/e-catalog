import '../../../shared/ui.dart';
import '../../history/presentation/history_screen.dart';
import '../data/report_provider.dart';
import 'recap_card.dart';
import 'sales_chart.dart';

class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  static const _maxDays = 92;

  int _choice = 1;
  late ReportRange _range = _lastDays(7);
  TopSort _sort = TopSort.amount;
  bool _chartsProfit = true;

  ReportRange _lastDays(int days) {
    final today = DateUtils.dateOnly(DateTime.now());
    return (from: DateUtils.addDaysToDate(today, 1 - days), to: today);
  }

  Future<void> _choose(int choice) async {
    if (choice < 3) {
      setState(() {
        _choice = choice;
        _range = _lastDays(const [1, 7, 30][choice]);
      });
      return;
    }
    final picked = await pickDates(context, _range.from, _range.to);
    if (picked == null || !mounted) return;
    if (daysBetween(picked.start, picked.end) >= _maxDays) {
      showMessage(context, S.rangeTooLong);
      return;
    }
    setState(() {
      _choice = choice;
      _range = (from: picked.start, to: picked.end);
    });
  }

  @override
  Widget build(BuildContext context) {
    final report = ref.watch(reportProvider(_range));
    return AppPage(
      title: S.reportsTitle,
      isRefreshing: report.isLoading && report.hasValue,
      children: [
        ChoiceChips(
          options: S.reportRanges,
          selected: S.reportRanges[_choice],
          onSelected: (value) => _choose(S.reportRanges.indexOf(value)),
        ),
        if (_choice == 3)
          Muted(S.dateRange(formatDate(_range.from), formatDate(_range.to))),
        const SizedBox(height: AppSpace.md),
        AsyncView(
          value: report,
          onRetry: () => ref.invalidate(reportProvider(_range)),
          builder: (data) =>
              data.isEmpty ? const EmptyState(S.noReport) : _content(data),
        ),
      ],
    );
  }

  Widget _content(Report report) {
    final top = ref.watch(topProductsProvider((_range, _sort)));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        HeroCard(
          title: S.revenue,
          amount: report.sales,
          caption: S.salesCount(report.salesCount),
          rows: [
            (S.grossProfit, report.grossProfit),
            (S.cashIn, report.cashIn),
            (S.newDebt, report.newDebt),
          ],
        ),
        if (report.cashIn != report.sales) ...[
          const SizedBox(height: AppSpace.sm),
          const Muted(S.cashDiffers),
        ],
        const SectionTitle(S.profitRecap),
        RecapCard(report: report, range: _range),
        if (report.days.length > 1) ...[
          const SectionTitle(S.chartPerDay),
          ChoiceChips(
            options: S.chartValues,
            selected: S.chartValues[_chartsProfit ? 0 : 1],
            onSelected: (value) =>
                setState(() => _chartsProfit = value == S.chartValues.first),
          ),
          const SizedBox(height: AppSpace.sm),
          AppCard(
            child: SalesChart(days: report.days, showsProfit: _chartsProfit),
          ),
          const SectionTitle(S.profitDetails),
          PeriodList(days: report.days),
        ],
        const SectionTitle(S.losses),
        AppCard(
          child: Column(
            children: [
              for (final w in report.waste)
                ValueRow(
                  label: S.wasteReason(w.reason),
                  value: formatRupiah(w.cost),
                ),
              ValueRow(
                label: S.opnameDifference,
                value: formatRupiah(report.adjustment),
              ),
              ValueRow(
                label: S.debtWrittenOff,
                value: formatRupiah(report.writeOff),
              ),
              const Divider(height: AppSpace.xl),
              ValueRow(
                label: S.profitAfterLoss,
                value: formatRupiah(report.net),
                isStrong: true,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.sm),
        const Muted(S.notDeducted),
        const SectionTitle(S.topProducts),
        ChoiceChips(
          options: S.reportSorts,
          selected: S.reportSorts[_sort.index],
          onSelected: (value) => setState(
            () => _sort = TopSort.values[S.reportSorts.indexOf(value)],
          ),
        ),
        const SizedBox(height: AppSpace.sm),
        AsyncView(
          value: top,
          onRetry: () => ref.invalidate(topProductsProvider((_range, _sort))),
          builder: (items) => items.isEmpty
              ? const EmptyState(S.noTopProducts)
              : AppCard(
                  child: Column(
                    children: [
                      for (final (i, item) in items.indexed)
                        ValueRow(
                          label: '${i + 1}. ${item.name}',
                          value: formatRupiah(item.value),
                        ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}

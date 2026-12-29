import '../../../shared/ui.dart';
import '../data/report_provider.dart';
import 'sales_chart.dart';

class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  String _range = S.reportRanges[1];
  String _sort = S.reportSorts.first;

  @override
  Widget build(BuildContext context) {
    final report = ref.watch(reportProvider);
    final waste = report.waste.fold(0, (sum, w) => sum + w.cost);
    final net =
        report.grossProfit - waste - report.adjustment - report.writeOff;
    int topValue(int sales, int profit, int wasted) =>
        switch (S.reportSorts.indexOf(_sort)) {
          0 => sales,
          1 => profit,
          _ => wasted,
        };
    final top = [
      for (final t in report.top)
        (name: t.name, value: topValue(t.sales, t.profit, t.waste)),
    ]..sort((a, b) => b.value.compareTo(a.value));

    return AppPage(
      isSample: true,
      title: S.reportsTitle,
      children: [
        ChoiceChips(
          options: S.reportRanges,
          selected: _range,
          onSelected: (value) => setState(() => _range = value),
        ),
        const SizedBox(height: AppSpace.md),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Muted(S.revenue),
              FittedBox(
                child: Text(
                  formatRupiah(report.sales),
                  style: context.text.displaySmall,
                ),
              ),
              const SizedBox(height: AppSpace.sm),
              ValueRow(
                label: S.grossProfit,
                value: formatRupiah(report.grossProfit),
                isStrong: true,
              ),
              const Divider(height: AppSpace.xl),
              ValueRow(label: S.cashIn, value: formatRupiah(report.cashIn)),
              ValueRow(label: S.newDebt, value: formatRupiah(report.newDebt)),
              const Muted(S.cashDiffers),
            ],
          ),
        ),
        const SectionTitle(S.salesPerDay),
        AppCard(child: SalesChart(days: report.days)),
        const SectionTitle(S.losses),
        AppCard(
          child: Column(
            children: [
              for (final w in report.waste)
                ValueRow(label: w.reason, value: formatRupiah(w.cost)),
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
                value: formatRupiah(net),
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
          selected: _sort,
          onSelected: (value) => setState(() => _sort = value),
        ),
        const SizedBox(height: AppSpace.sm),
        AppCard(
          child: Column(
            children: [
              for (final (i, t) in top.indexed)
                ValueRow(
                  label: '${i + 1}. ${t.name}',
                  value: formatRupiah(t.value),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

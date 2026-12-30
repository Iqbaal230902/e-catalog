import '../../../shared/ui.dart';
import '../data/report_provider.dart';
import '../domain/recap.dart';

/// Laba dalam kalimat sehari-hari, supaya tidak perlu membaca grafik.
class RecapCard extends ConsumerWidget {
  const RecapCard({required this.report, required this.range, super.key});

  final Report report;
  final ReportRange range;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final days = daysBetween(range.from, range.to) + 1;
    final previous = ref.watch(reportProvider(previousRange(range)));
    final average = averageProfit(report.days);
    final best = bestDay(report.days);
    final share = profitPerTenThousand(report.sales, report.grossProfit);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Tanpa pembanding, sisa rekapnya tetap berguna.
          if (!previous.hasError || previous.hasValue) ...[
            _Comparison(
              profit: report.grossProfit,
              previous: previous.value,
              days: days,
              isToday: days == 1 && daysBetween(range.to, DateTime.now()) == 0,
            ),
            const Divider(height: AppSpace.xl),
          ],
          if (average != null && days > 1)
            ValueRow(label: S.averageProfit, value: formatRupiah(average)),
          if (best != null) ...[
            ValueRow(label: S.bestDay, value: formatRupiah(best.profit)),
            Muted(formatLongDate(best.date)),
          ],
          if (share != null) ...[
            const SizedBox(height: AppSpace.xs),
            Muted(
              share < 0
                  ? S.lossPerTenThousand(formatRupiah(-share))
                  : S.profitPerTenThousand(formatRupiah(share)),
            ),
          ],
        ],
      ),
    );
  }
}

class _Comparison extends StatelessWidget {
  const _Comparison({
    required this.profit,
    required this.previous,
    required this.days,
    required this.isToday,
  });

  final int profit;

  /// `null` selama masih dimuat.
  final Report? previous;
  final int days;

  /// Hari ini belum selesai, jadi belum adil disebut naik atau turun.
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    final before = previous;
    final change = profit - (before?.grossProfit ?? 0);
    final (icon, tone, title, detail) = switch (before) {
      null => (Icons.hourglass_empty, Tone.info, S.comparing, null),
      Report(salesCount: 0) => (
        Icons.info_outline,
        Tone.info,
        S.nothingToCompare(days),
        null,
      ),
      _ when isToday => (
        Icons.today,
        Tone.info,
        S.profitYesterday(formatRupiah(before.grossProfit)),
        S.profitSoFar(formatRupiah(profit)),
      ),
      _ => (
        change < 0
            ? Icons.trending_down
            : change > 0
            ? Icons.trending_up
            : Icons.trending_flat,
        change < 0 ? Tone.warning : Tone.good,
        change == 0
            ? S.profitSame
            : change < 0
            ? S.profitDown(formatRupiah(-change))
            : S.profitUp(formatRupiah(change)),
        S.previousProfit(days, formatRupiah(before.grossProfit)),
      ),
    };
    return Row(
      spacing: AppSpace.md,
      children: [
        ToneIcon(icon, tone),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: context.text.titleMedium),
              if (detail != null) Muted(detail),
            ],
          ),
        ),
      ],
    );
  }
}

/// Laba dan omzet tiap hari atau tiap minggu, yang terbaru di atas.
class PeriodList extends StatelessWidget {
  const PeriodList({required this.days, super.key});

  final List<DayTotal> days;

  @override
  Widget build(BuildContext context) => AppCard(
    child: Column(
      children: [
        for (final (i, period) in periodTotals(days).indexed) ...[
          if (i > 0) const Divider(height: AppSpace.lg),
          _PeriodRow(period),
        ],
      ],
    ),
  );
}

class _PeriodRow extends StatelessWidget {
  const _PeriodRow(this.period);

  final PeriodTotal period;

  @override
  Widget build(BuildContext context) {
    final (:from, :to, :sales, :profit) = period;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ValueRow(
          label: from == to
              ? formatLongDate(from)
              : S.dateRange(formatShortDate(from), formatShortDate(to)),
          value: sales == 0 ? '–' : formatRupiah(profit),
          color: profit < 0 ? context.colors.error : null,
        ),
        Muted(sales == 0 ? S.noSales : S.revenueOf(formatRupiah(sales))),
      ],
    );
  }
}

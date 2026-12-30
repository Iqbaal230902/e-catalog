import 'package:fl_chart/fl_chart.dart';

import '../../../shared/ui.dart';
import '../domain/recap.dart';

/// Grafik batang laba atau omzet per hari. Ketuk batang untuk melihat angkanya.
class SalesChart extends StatelessWidget {
  const SalesChart({required this.days, required this.showsProfit, super.key});

  final List<DayTotal> days;

  /// `false` menampilkan omzet.
  final bool showsProfit;

  int _value(DayTotal day) => showsProfit ? day.profit : day.sales;

  @override
  Widget build(BuildContext context) {
    final style = context.text.bodySmall?.copyWith(
      color: context.colors.onSurfaceVariant,
    );
    // Sekitar empat tanggal di sumbu, berapa pun rentangnya.
    final labelStep = days.length <= 7 ? 2 : (days.length / 4).ceil();
    final barWidth = (160 / days.length).clamp(1.5, 24).toDouble();
    return Semantics(
      label: [
        for (final day in days)
          '${formatLongDate(day.date)}: ${formatRupiah(_value(day))}',
      ].join('. '),
      child: ExcludeSemantics(
        child: SizedBox(
          height: 200,
          // fl_chart masih memakai flutter/material versi lama (lihat CLAUDE.md).
          // ignore: deprecated_member_use
          child: MaterialUiCompatibilityBridge(
            child: BarChart(
              BarChartData(
                borderData: FlBorderData(show: false),
                gridData: const FlGridData(show: false),
                titlesData: FlTitlesData(
                  leftTitles: const AxisTitles(),
                  rightTitles: const AxisTitles(),
                  topTitles: const AxisTitles(),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 32,
                      // Hanya sebagian tanggal, supaya tidak berimpit di 360 dp.
                      getTitlesWidget: (value, _) => Padding(
                        padding: const EdgeInsets.only(top: AppSpace.sm),
                        child: Text(
                          (days.length - 1 - value.toInt()) % labelStep == 0
                              ? formatAxisDate(days[value.toInt()].date)
                              : '',
                          textScaler: TextScaler.noScaling,
                          style: style,
                        ),
                      ),
                    ),
                  ),
                ),
                barTouchData: BarTouchData(
                  touchTooltipData: BarTouchTooltipData(
                    fitInsideHorizontally: true,
                    fitInsideVertically: true,
                    getTooltipColor: (_) => context.colors.onSurface,
                    getTooltipItem: (group, _, _, _) => BarTooltipItem(
                      formatRupiah(_value(days[group.x])),
                      context.text.bodySmall!.copyWith(
                        color: context.colors.surface,
                      ),
                    ),
                  ),
                ),
                barGroups: [
                  for (final (i, day) in days.indexed)
                    BarChartGroupData(
                      x: i,
                      barRods: [
                        BarChartRodData(
                          toY: _value(day).toDouble(),
                          // Hari rugi turun ke bawah garis dan berwarna merah.
                          color: _value(day) < 0
                              ? context.colors.error
                              : context.colors.primary,
                          width: barWidth,
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(AppSpace.xs),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

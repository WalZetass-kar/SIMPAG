import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/date_formatter.dart';
import '../../domain/entities/laporan_summary.dart';

class SalesChart extends StatelessWidget {
  const SalesChart({
    super.key,
    required this.series,
    this.showModalBar = true,
  });

  final List<DailySalesPoint> series;
  final bool showModalBar;

  @override
  Widget build(BuildContext context) {
    if (series.isEmpty) {
      return const SizedBox(
        height: 180,
        child: Center(
          child: Text(
            'Belum ada data penjualan pada periode ini.',
            style: TextStyle(color: AppColors.textMuted),
          ),
        ),
      );
    }

    final displaySeries =
        series.length > 10 ? series.sublist(series.length - 10) : series;

    int maxVal = 100000;
    for (final p in displaySeries) {
      if (p.omzet > maxVal) maxVal = p.omzet;
      if (showModalBar && p.modal > maxVal) maxVal = p.modal;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _legendItem('Omzet Penjualan', AppColors.maroon),
            if (showModalBar) ...[
              const SizedBox(width: 16),
              _legendItem('Modal Persediaan', AppColors.warning),
            ],
          ],
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 210,
          child: BarChart(
            BarChartData(
              maxY: maxVal * 1.18,
              barTouchData: BarTouchData(
                touchTooltipData: BarTouchTooltipData(
                  getTooltipColor: (_) => AppColors.charcoal,
                  getTooltipItem: (group, groupIndex, rod, rodIndex) {
                    final point = displaySeries[group.x.toInt()];
                    final label = rodIndex == 0 ? 'Omzet' : 'Modal';
                    return BarTooltipItem(
                      '${DateFormatter.formatDayMonth(point.date)}\n$label: ${CurrencyFormatter.formatRupiah(rod.toY.round())}',
                      const TextStyle(
                        color: AppColors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    );
                  },
                ),
              ),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                rightTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 52,
                    getTitlesWidget: (val, meta) {
                      if (val == 0) {
                        return const Text('0',
                            style: TextStyle(
                                fontSize: 10, color: AppColors.textSubtle));
                      }
                      final text = val >= 1000000
                          ? '${(val / 1000000).toStringAsFixed(1)}jt'
                          : '${(val / 1000).round()}rb';
                      return Text(
                        text,
                        style: const TextStyle(
                            fontSize: 10, color: AppColors.textSubtle),
                      );
                    },
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    getTitlesWidget: (val, meta) {
                      final idx = val.toInt();
                      if (idx < 0 || idx >= displaySeries.length) {
                        return const SizedBox.shrink();
                      }
                      return Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          DateFormatter.formatDayMonth(displaySeries[idx].date),
                          style: const TextStyle(
                            fontSize: 10,
                            color: AppColors.textMuted,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
              gridData: FlGridData(
                show: true,
                drawVerticalLine: false,
                getDrawingHorizontalLine: (_) => const FlLine(
                  color: AppColors.borderLight,
                  strokeWidth: 1,
                ),
              ),
              borderData: FlBorderData(show: false),
              barGroups: List.generate(displaySeries.length, (i) {
                final item = displaySeries[i];
                return BarChartGroupData(
                  x: i,
                  barsSpace: 4,
                  barRods: [
                    BarChartRodData(
                      toY: item.omzet.toDouble(),
                      color: AppColors.maroon,
                      width: showModalBar ? 10 : 16,
                      borderRadius:
                          const BorderRadius.vertical(top: Radius.circular(4)),
                    ),
                    if (showModalBar)
                      BarChartRodData(
                        toY: item.modal.toDouble(),
                        color: AppColors.warning,
                        width: 10,
                        borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(4)),
                      ),
                  ],
                );
              }),
            ),
          ),
        ),
      ],
    );
  }

  Widget _legendItem(String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            color: AppColors.textMuted,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

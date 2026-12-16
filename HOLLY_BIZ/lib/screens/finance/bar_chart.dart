import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

class EventDailyFinance {
  final DateTime day;
  final double income;
  final double expenses;

  const EventDailyFinance({
    required this.day,
    required this.income,
    required this.expenses,
  });

  double get profit => income - expenses;
}

class EventFinanceBarChart extends StatelessWidget {
  final List<EventDailyFinance> data;
  final String currencySymbol;

  /// Visible height of the chart box on screen.
  final double viewportHeight;

  /// Total height of the chart canvas inside the vertical scroll view.
  /// Increase this if you want taller bars and more vertical scrolling.
  final double chartHeight;

  const EventFinanceBarChart({
    super.key,
    required this.data,
    this.currencySymbol = '\$',
    this.viewportHeight = 500,
    this.chartHeight = 400,
  });

  @override
  Widget build(BuildContext context) {
    if (data.isEmpty) {
      return const Center(child: Text('No event financial data available.'));
    }

    const double barWidth = 10;
    const double barGap = 4;
    const double groupWidth = (barWidth * 3) + (barGap * 2) + 28;

    // Horizontal width scales with the number of days.
    final double chartWidth = max(
      MediaQuery.of(context).size.width - 32,
      data.length * groupWidth + 32,
    );

    double minVal = 0;
    double maxVal = 0;
    for (final item in data) {
      maxVal = [maxVal, item.income, item.expenses, item.profit].reduce(max);
      minVal = [minVal, item.income, item.expenses, item.profit].reduce(min);
    }

    // Extra top padding prevents the top Y-axis label from getting clipped.
    final double rawSpan = (maxVal - minVal).abs();
    final double basePadding = rawSpan == 0 ? 100 : rawSpan * 0.15;
    final double maxY = maxVal <= 0 ? 100 : maxVal + (basePadding * 1.6);
    final double minY = minVal >= 0 ? 0 : minVal - basePadding;
    final double interval = _niceInterval((maxY - minY) / 5);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _LegendRow(),
        const SizedBox(height: 12),
        // Outer box sets how tall the chart looks on the screen.
        SizedBox(
          height: viewportHeight,
          // Vertical scroll so you can scroll up/down to see the top data.
          child: SingleChildScrollView(
            scrollDirection: Axis.vertical,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: SizedBox(
                width: chartWidth,
                // Taller than viewportHeight so vertical scrolling has room to move.
                height: max(chartHeight, viewportHeight),
                child: BarChart(
                  BarChartData(
                    minY: minY,
                    maxY: maxY,
                    groupsSpace: 28,
                    gridData: FlGridData(
                      show: true,
                      drawVerticalLine: false,
                      horizontalInterval: interval,
                      getDrawingHorizontalLine: (value) => FlLine(
                        color: value == 0
                            ? Colors.black54
                            : Colors.grey.withValues(alpha: 0.25),
                        strokeWidth: value == 0 ? 1.4 : 1,
                      ),
                    ),
                    borderData: FlBorderData(
                      show: true,
                      border: Border(
                        left: BorderSide(color: Colors.grey.shade400),
                        bottom: BorderSide(color: Colors.grey.shade400),
                        top: BorderSide.none,
                        right: BorderSide.none,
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
                          reservedSize: 68,
                          interval: interval,
                          getTitlesWidget: (value, meta) {
                            if (value < minY || value > maxY) {
                              return const SizedBox.shrink();
                            }
                            return Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: Text(
                                '$currencySymbol${_formatCompact(value)}',
                                style: const TextStyle(fontSize: 11),
                                textAlign: TextAlign.right,
                              ),
                            );
                          },
                        ),
                      ),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 36,
                          getTitlesWidget: (value, meta) {
                            final int index = value.toInt();
                            if (index < 0 || index >= data.length) {
                              return const SizedBox.shrink();
                            }
                            final d = data[index].day;
                            return Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text(
                                '${d.month}/${d.day}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    barTouchData: BarTouchData(
                      enabled: true,
                      touchTooltipData: BarTouchTooltipData(
                        getTooltipColor: (_) => Colors.blueGrey.shade900,
                        getTooltipItem: (group, groupIndex, rod, rodIndex) {
                          final dayItem = data[group.x];
                          const labels = ['Income', 'Expenses', 'Profit'];
                          final label = labels[rodIndex];
                          final amount = rod.toY;
                          return BarTooltipItem(
                            '${dayItem.day.month}/${dayItem.day.day} • $label\n'
                            '$currencySymbol${amount.toStringAsFixed(2)}',
                            const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          );
                        },
                      ),
                    ),
                    barGroups: List.generate(data.length, (i) {
                      final item = data[i];
                      final profitColor = item.profit >= 0
                          ? Colors.blue
                          : Colors.orange;
                      return BarChartGroupData(
                        x: i,
                        barsSpace: barGap,
                        barRods: [
                          BarChartRodData(
                            toY: item.income,
                            width: barWidth,
                            color: Colors.green,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(4),
                            ),
                          ),
                          BarChartRodData(
                            toY: item.expenses,
                            width: barWidth,
                            color: Colors.redAccent,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(4),
                            ),
                          ),
                          BarChartRodData(
                            toY: item.profit,
                            width: barWidth,
                            color: profitColor,
                            borderRadius: item.profit >= 0
                                ? const BorderRadius.vertical(
                                    top: Radius.circular(4),
                                  )
                                : const BorderRadius.vertical(
                                    bottom: Radius.circular(4),
                                  ),
                          ),
                        ],
                      );
                    }),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  static double _niceInterval(double approx) {
    if (approx <= 0) return 100;
    final magnitude = pow(10, (log(approx) / ln10).floor()).toDouble();
    final normalized = approx / magnitude;
    if (normalized <= 1) return magnitude;
    if (normalized <= 2) return 2 * magnitude;
    if (normalized <= 5) return 5 * magnitude;
    return 10 * magnitude;
  }

  static String _formatCompact(double value) {
    final absVal = value.abs();
    final sign = value < 0 ? '-' : '';
    if (absVal >= 1000000) {
      return '$sign${(absVal / 1000000).toStringAsFixed(1)}M';
    }
    if (absVal >= 1000) {
      return '$sign${(absVal / 1000).toStringAsFixed(1)}k';
    }
    return '$sign${absVal.toStringAsFixed(0)}';
  }
}

class _LegendRow extends StatelessWidget {
  const _LegendRow();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 16),
      child: Wrap(
        spacing: 16,
        runSpacing: 8,
        children: [
          _LegendItem(color: Colors.green, label: 'Income'),
          _LegendItem(color: Colors.redAccent, label: 'Expenses'),
          _LegendItem(color: Colors.blue, label: 'Profit (+)'),
          _LegendItem(color: Colors.orange, label: 'Loss (-)'),
        ],
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendItem({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(fontSize: 12)),
      ],
    );
  }
}

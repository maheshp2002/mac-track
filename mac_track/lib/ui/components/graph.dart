import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:mac_track/models/expense_item.dart';
import 'package:mac_track/ui/theme.dart';

class ChartBucket {
  final String label;
  final double expense;
  final double income;

  const ChartBucket({
    required this.label,
    required this.expense,
    required this.income,
  });
}

class ExpenseGraph extends StatelessWidget {
  final List<ExpenseItem> expenses;
  final int periodIndex; // 0 = Weekly, 1 = Monthly, 2 = Yearly

  const ExpenseGraph({
    super.key,
    required this.expenses,
    required this.periodIndex,
  });

  List<ChartBucket> _buildBuckets() {
    final now = DateTime.now();

    if (periodIndex == 0) {
      // Last 7 days
      final buckets = <ChartBucket>[];
      for (int i = 6; i >= 0; i--) {
        final day = DateTime(now.year, now.month, now.day)
            .subtract(Duration(days: i));
        double exp = 0;
        double inc = 0;
        for (final tx in expenses) {
          if (tx.timestamp.year == day.year &&
              tx.timestamp.month == day.month &&
              tx.timestamp.day == day.day) {
            if (tx.isDeposit) {
              inc += tx.amount;
            } else {
              exp += tx.amount;
            }
          }
        }
        buckets.add(ChartBucket(
          label: DateFormat('E').format(day).substring(0, 2),
          expense: exp,
          income: inc,
        ));
      }
      return buckets;
    }

    if (periodIndex == 1) {
      // Last 6 months
      final buckets = <ChartBucket>[];
      for (int i = 5; i >= 0; i--) {
        final mDate = DateTime(now.year, now.month - i, 1);
        double exp = 0;
        double inc = 0;
        for (final tx in expenses) {
          if (tx.timestamp.year == mDate.year &&
              tx.timestamp.month == mDate.month) {
            if (tx.isDeposit) {
              inc += tx.amount;
            } else {
              exp += tx.amount;
            }
          }
        }
        buckets.add(ChartBucket(
          label: DateFormat('MMM').format(mDate),
          expense: exp,
          income: inc,
        ));
      }
      return buckets;
    }

    // Yearly: last 5 years
    final buckets = <ChartBucket>[];
    for (int i = 4; i >= 0; i--) {
      final year = now.year - i;
      double exp = 0;
      double inc = 0;
      for (final tx in expenses) {
        if (tx.timestamp.year == year) {
          if (tx.isDeposit) {
            inc += tx.amount;
          } else {
            exp += tx.amount;
          }
        }
      }
      buckets.add(ChartBucket(
        label: year.toString(),
        expense: exp,
        income: inc,
      ));
    }
    return buckets;
  }

  String _compactAxis(double value) {
    if (value >= 100000) return '${(value / 100000).toStringAsFixed(1)}L';
    if (value >= 1000) return '${(value / 1000).toStringAsFixed(0)}k';
    return value.toStringAsFixed(0);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final custom = theme.extension<AppThemeExtension>();
    final buckets = _buildBuckets();

    double maxVal = 0;
    for (final b in buckets) {
      maxVal = math.max(maxVal, math.max(b.expense, b.income));
    }
    if (maxVal <= 0) maxVal = 1000;
    final yMax = maxVal * 1.2;

    final expenseSpots = List.generate(
      buckets.length,
      (i) => FlSpot(i.toDouble(), buckets[i].expense),
    );
    final incomeSpots = List.generate(
      buckets.length,
      (i) => FlSpot(i.toDouble(), buckets[i].income),
    );

    return AspectRatio(
      aspectRatio: 1.75,
      child: Padding(
        padding: const EdgeInsets.only(top: 12, right: 8, bottom: 4),
        child: LineChart(
          LineChartData(
            minX: 0,
            maxX: (buckets.length - 1).toDouble(),
            minY: 0,
            maxY: yMax,
            gridData: FlGridData(
              show: true,
              drawVerticalLine: false,
              horizontalInterval: yMax / 4,
              getDrawingHorizontalLine: (_) => FlLine(
                color: custom?.cardBorderColor ?? Colors.grey.withValues(alpha: 0.2),
                strokeWidth: 1,
                dashArray: [4, 4],
              ),
            ),
            borderData: FlBorderData(show: false),
            lineTouchData: LineTouchData(
              touchTooltipData: LineTouchTooltipData(
                getTooltipItems: (touchedSpots) {
                  final fmt = NumberFormat.compactCurrency(
                    locale: 'en_IN',
                    symbol: '₹',
                    decimalDigits: 1,
                  );
                  return touchedSpots.map((spot) {
                    final isExpense = spot.barIndex == 0;
                    return LineTooltipItem(
                      '${isExpense ? 'Out' : 'In'}: ${fmt.format(spot.y)}',
                      TextStyle(
                        color: isExpense ? AppColors.danger : AppColors.primaryGreen,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    );
                  }).toList();
                },
              ),
            ),
            titlesData: FlTitlesData(
              topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  interval: 1,
                  reservedSize: 26,
                  getTitlesWidget: (val, meta) {
                    final idx = val.round();
                    if (idx < 0 || idx >= buckets.length || (val - idx).abs() > 0.05) {
                      return const SizedBox.shrink();
                    }
                    return SideTitleWidget(
                      axisSide: meta.axisSide,
                      child: Text(
                        buckets[idx].label,
                        style: theme.textTheme.bodySmall,
                      ),
                    );
                  },
                ),
              ),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 42,
                  interval: yMax / 4,
                  getTitlesWidget: (val, _) {
                    if (val == 0) return const SizedBox.shrink();
                    return Text(
                      _compactAxis(val),
                      style: theme.textTheme.bodySmall,
                    );
                  },
                ),
              ),
            ),
            lineBarsData: [
              LineChartBarData(
                spots: expenseSpots,
                isCurved: true,
                preventCurveOverShooting: true,
                color: AppColors.danger,
                barWidth: 3,
                isStrokeCapRound: true,
                dotData: const FlDotData(show: true),
                belowBarData: BarAreaData(
                  show: true,
                  color: AppColors.danger.withValues(alpha: 0.08),
                ),
              ),
              LineChartBarData(
                spots: incomeSpots,
                isCurved: true,
                preventCurveOverShooting: true,
                color: AppColors.secondaryGreen,
                barWidth: 3,
                isStrokeCapRound: true,
                dotData: const FlDotData(show: true),
                belowBarData: BarAreaData(
                  show: true,
                  color: AppColors.secondaryGreen.withValues(alpha: 0.08),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

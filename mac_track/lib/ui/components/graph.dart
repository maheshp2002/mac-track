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

class ExpenseGraph extends StatefulWidget {
  final List<ExpenseItem> expenses;
  final int periodIndex; // 0 = Weekly, 1 = Monthly, 2 = Yearly

  const ExpenseGraph({
    super.key,
    required this.expenses,
    required this.periodIndex,
  });

  @override
  State<ExpenseGraph> createState() => _ExpenseGraphState();
}

class _ExpenseGraphState extends State<ExpenseGraph>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _expenseLineAnim;
  late final Animation<double> _incomeLineAnim;

  late List<ChartBucket> _buckets;
  late String _dataSignature;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1650),
    );

    // Line 1 (Outflow) flows smoothly first from start (0) to end
    _expenseLineAnim = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.78, curve: Curves.easeInOutCubic),
    );

    // Line 2 (Inflow) starts staggered and flows with a distinct easeOutQuart curve
    _incomeLineAnim = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.22, 1.0, curve: Curves.easeOutQuart),
    );

    _rebuildBuckets();
    _controller.forward();
  }

  @override
  void didUpdateWidget(covariant ExpenseGraph oldWidget) {
    super.didUpdateWidget(oldWidget);
    final newSig = _computeSignature(widget.expenses, widget.periodIndex);
    if (oldWidget.periodIndex != widget.periodIndex ||
        newSig != _dataSignature) {
      _rebuildBuckets();
      _controller.forward(from: 0.0);
    }
  }

  String _computeSignature(List<ExpenseItem> items, int period) {
    double sum = 0;
    for (final e in items) {
      sum += e.amount;
    }
    return '${period}_${items.length}_${sum.toStringAsFixed(2)}';
  }

  void _rebuildBuckets() {
    _dataSignature = _computeSignature(widget.expenses, widget.periodIndex);
    _buckets = _buildBuckets();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  List<ChartBucket> _buildBuckets() {
    final now = DateTime.now();
    final expenses = widget.expenses;

    if (widget.periodIndex == 0) {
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

    if (widget.periodIndex == 1) {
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

  /// Slices & interpolates a line from start (x=0) to end based on progress [t] (0..1)
  /// so the line flows smoothly across the chart from left to right.
  List<FlSpot> _flowingSpots(List<FlSpot> full, double t) {
    if (full.isEmpty) return [const FlSpot(0, 0)];
    if (t <= 0.001) return [full.first];
    if (t >= 0.999) return full;

    final maxPos = full.length - 1;
    final pos = (t * maxPos).clamp(0.0, maxPos.toDouble());
    final idx = pos.floor();
    final frac = pos - idx;

    final result = full.sublist(0, idx + 1).toList();
    if (idx + 1 < full.length && frac > 0.0001) {
      final yStart = full[idx].y;
      final yEnd = full[idx + 1].y;
      final xStart = full[idx].x;
      final xEnd = full[idx + 1].x;
      result.add(FlSpot(
        xStart + (xEnd - xStart) * frac,
        yStart + (yEnd - yStart) * frac,
      ));
    }
    return result;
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

    double maxVal = 0;
    for (final b in _buckets) {
      maxVal = math.max(maxVal, math.max(b.expense, b.income));
    }
    if (maxVal <= 0) maxVal = 1000;
    final yMax = maxVal * 1.2;

    final fullExpenseSpots = List.generate(
      _buckets.length,
      (i) => FlSpot(i.toDouble(), _buckets[i].expense),
    );
    final fullIncomeSpots = List.generate(
      _buckets.length,
      (i) => FlSpot(i.toDouble(), _buckets[i].income),
    );

    return AspectRatio(
      aspectRatio: 1.75,
      child: Padding(
        padding: const EdgeInsets.only(top: 12, right: 8, bottom: 4),
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final expT = _expenseLineAnim.value;
            final incT = _incomeLineAnim.value;

            final expSpots = _flowingSpots(fullExpenseSpots, expT);
            final incSpots = _flowingSpots(fullIncomeSpots, incT);

            return LineChart(
              duration: Duration.zero,
              LineChartData(
                minX: 0,
                maxX: (_buckets.length - 1).toDouble(),
                minY: 0,
                maxY: yMax,
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  horizontalInterval: yMax / 4,
                  getDrawingHorizontalLine: (_) => FlLine(
                    color: custom?.cardBorderColor ??
                        Colors.grey.withValues(alpha: 0.2),
                    strokeWidth: 1,
                    dashArray: [4, 4],
                  ),
                ),
                borderData: FlBorderData(show: false),
                lineTouchData: LineTouchData(
                  enabled: _controller.isCompleted,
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
                            color: isExpense
                                ? AppColors.danger
                                : AppColors.primaryGreen,
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        );
                      }).toList();
                    },
                  ),
                ),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                  rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      interval: 1,
                      reservedSize: 26,
                      getTitlesWidget: (val, meta) {
                        final idx = val.round();
                        if (idx < 0 ||
                            idx >= _buckets.length ||
                            (val - idx).abs() > 0.05) {
                          return const SizedBox.shrink();
                        }
                        return SideTitleWidget(
                          axisSide: meta.axisSide,
                          child: Text(
                            _buckets[idx].label,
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
                  // Line 1: Outflow (solid line, soft fill, leading dot while flowing)
                  LineChartBarData(
                    spots: expSpots,
                    isCurved: true,
                    preventCurveOverShooting: true,
                    color: AppColors.danger,
                    barWidth: 3.2,
                    isStrokeCapRound: true,
                    dotData: FlDotData(
                      show: true,
                      checkToShowDot: (spot, barData) {
                        if (expT >= 0.999) {
                          return (spot.x - spot.x.round()).abs() < 0.01;
                        }
                        return spot == barData.spots.last;
                      },
                    ),
                    belowBarData: BarAreaData(
                      show: true,
                      gradient: LinearGradient(
                        colors: [
                          AppColors.danger.withValues(alpha: 0.16),
                          AppColors.danger.withValues(alpha: 0.01),
                        ],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                      ),
                    ),
                  ),
                  // Line 2: Inflow (staggered flow, distinct dashed/curved profile)
                  if (incT > 0.005)
                    LineChartBarData(
                      spots: incSpots,
                      isCurved: true,
                      preventCurveOverShooting: true,
                      color: AppColors.secondaryGreen,
                      barWidth: 3.0,
                      dashArray: [8, 4],
                      isStrokeCapRound: true,
                      dotData: FlDotData(
                        show: true,
                        checkToShowDot: (spot, barData) {
                          if (incT >= 0.999) {
                            return (spot.x - spot.x.round()).abs() < 0.01;
                          }
                          return spot == barData.spots.last;
                        },
                      ),
                      belowBarData: BarAreaData(
                        show: true,
                        gradient: LinearGradient(
                          colors: [
                            AppColors.secondaryGreen.withValues(alpha: 0.14),
                            AppColors.secondaryGreen.withValues(alpha: 0.01),
                          ],
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

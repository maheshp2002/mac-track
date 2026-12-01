import 'package:intl/intl.dart';
import 'package:mac_track/config/constants.dart';
import 'package:mac_track/models/expense_item.dart';

class CategoryBreakdownRow {
  final String categoryName;
  final int count;
  final double amount;
  final double percentage;

  const CategoryBreakdownRow({
    required this.categoryName,
    required this.count,
    required this.amount,
    required this.percentage,
  });
}

class MonthlySummaryRow {
  final DateTime monthStart;
  final String label;
  final double inflow;
  final double outflow;
  final int count;

  const MonthlySummaryRow({
    required this.monthStart,
    required this.label,
    required this.inflow,
    required this.outflow,
    required this.count,
  });

  double get net => inflow - outflow;
}

class BankSummaryRow {
  final String bankId;
  final String bankName;
  final double inflow;
  final double outflow;
  final int count;

  const BankSummaryRow({
    required this.bankId,
    required this.bankName,
    required this.inflow,
    required this.outflow,
    required this.count,
  });

  double get net => inflow - outflow;
}

class ReportSummary {
  final double totalInflow;
  final double totalOutflow;
  final double totalWithdrawals;
  final double totalTransfers;
  final double salaryIncome;
  final double netCashflow;
  final double savingsRatePercent;
  final double averageOutflow;
  final int transactionCount;
  final int inflowCount;
  final int outflowCount;
  final List<CategoryBreakdownRow> categoryBreakdown;
  final List<MonthlySummaryRow> monthlyBreakdown;
  final List<BankSummaryRow> bankBreakdown;
  final List<ExpenseItem> topOutflows;

  const ReportSummary({
    required this.totalInflow,
    required this.totalOutflow,
    required this.totalWithdrawals,
    required this.totalTransfers,
    required this.salaryIncome,
    required this.netCashflow,
    required this.savingsRatePercent,
    required this.averageOutflow,
    required this.transactionCount,
    required this.inflowCount,
    required this.outflowCount,
    required this.categoryBreakdown,
    required this.monthlyBreakdown,
    required this.bankBreakdown,
    required this.topOutflows,
  });

  static ReportSummary compute(
    List<ExpenseItem> items, {
    required String Function(String bankId) bankNameResolver,
  }) {
    double inflow = 0;
    double withdrawals = 0;
    double transfers = 0;
    double salary = 0;
    int inflowCount = 0;
    int outflowCount = 0;

    final catTotals = <String, double>{};
    final catCounts = <String, int>{};
    final monthBuckets = <String, _MonthAcc>{};
    final bankBuckets = <String, _BankAcc>{};
    final outflows = <ExpenseItem>[];

    for (final item in items) {
      final bankName = bankNameResolver(item.bankId);
      final bankAcc = bankBuckets.putIfAbsent(
        item.bankId,
        () => _BankAcc(item.bankId, bankName),
      );
      bankAcc.count++;

      final monthKey =
          '${item.timestamp.year}-${item.timestamp.month.toString().padLeft(2, '0')}';
      final monthStart = DateTime(item.timestamp.year, item.timestamp.month, 1);
      final monthAcc = monthBuckets.putIfAbsent(
        monthKey,
        () => _MonthAcc(monthStart, DateFormat('MMM yyyy').format(monthStart)),
      );
      monthAcc.count++;

      if (item.isDeposit) {
        inflow += item.amount;
        inflowCount++;
        if (item.isSalary) salary += item.amount;
        bankAcc.inflow += item.amount;
        monthAcc.inflow += item.amount;
      } else {
        outflowCount++;
        outflows.add(item);
        if (item.transactionType == AppConstants.transactionTypeTransfer) {
          transfers += item.amount;
        } else {
          withdrawals += item.amount;
        }
        bankAcc.outflow += item.amount;
        monthAcc.outflow += item.amount;

        final cat = item.categoryName.isNotEmpty
            ? item.categoryName
            : AppConstants.otherCategory;
        catTotals[cat] = (catTotals[cat] ?? 0) + item.amount;
        catCounts[cat] = (catCounts[cat] ?? 0) + 1;
      }
    }

    final totalOutflow = withdrawals + transfers;
    final netCashflow = inflow - totalOutflow;
    final savingsRate =
        inflow > 0 ? ((inflow - totalOutflow) / inflow) * 100.0 : 0.0;
    final avgOutflow = outflowCount > 0 ? totalOutflow / outflowCount : 0.0;

    final categories = catTotals.entries.map((e) {
      final pct = totalOutflow > 0 ? (e.value / totalOutflow) * 100.0 : 0.0;
      return CategoryBreakdownRow(
        categoryName: e.key,
        count: catCounts[e.key] ?? 0,
        amount: e.value,
        percentage: pct,
      );
    }).toList()
      ..sort((a, b) => b.amount.compareTo(a.amount));

    final months = monthBuckets.values
        .map((m) => MonthlySummaryRow(
              monthStart: m.monthStart,
              label: m.label,
              inflow: m.inflow,
              outflow: m.outflow,
              count: m.count,
            ))
        .toList()
      ..sort((a, b) => a.monthStart.compareTo(b.monthStart));

    final banks = bankBuckets.values
        .map((b) => BankSummaryRow(
              bankId: b.bankId,
              bankName: b.bankName,
              inflow: b.inflow,
              outflow: b.outflow,
              count: b.count,
            ))
        .toList()
      ..sort((a, b) => b.outflow.compareTo(a.outflow));

    outflows.sort((a, b) => b.amount.compareTo(a.amount));

    return ReportSummary(
      totalInflow: inflow,
      totalOutflow: totalOutflow,
      totalWithdrawals: withdrawals,
      totalTransfers: transfers,
      salaryIncome: salary,
      netCashflow: netCashflow,
      savingsRatePercent: savingsRate,
      averageOutflow: avgOutflow,
      transactionCount: items.length,
      inflowCount: inflowCount,
      outflowCount: outflowCount,
      categoryBreakdown: categories,
      monthlyBreakdown: months,
      bankBreakdown: banks,
      topOutflows: outflows.take(5).toList(),
    );
  }
}

class _MonthAcc {
  final DateTime monthStart;
  final String label;
  double inflow = 0;
  double outflow = 0;
  int count = 0;
  _MonthAcc(this.monthStart, this.label);
}

class _BankAcc {
  final String bankId;
  final String bankName;
  double inflow = 0;
  double outflow = 0;
  int count = 0;
  _BankAcc(this.bankId, this.bankName);
}


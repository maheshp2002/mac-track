import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:mac_track/config/constants.dart';
import 'package:mac_track/models/expense_item.dart';
import 'package:mac_track/models/salary_schedule.dart';

class HomeWidgetService {
  static const MethodChannel _channel =
      MethodChannel('com.example.mac_track/home_widgets');

  static bool get _isSupported => !kIsWeb && Platform.isAndroid;

  static Future<void> syncWidgets({
    required List<ExpenseItem> expenses,
    required List<UserBankItem> userBanks,
    required String? selectedBankId,
    required SalarySchedule? activeSalary,
  }) async {
    if (!_isSupported) return;

    try {
      final now = DateTime.now();
      final inr = NumberFormat.currency(
        locale: AppConstants.englishIndiaLocale,
        symbol: AppConstants.rupeesSymbol,
        decimalDigits: 0,
      );

      String bankName = 'MacTrack';
      for (final b in userBanks) {
        if (b.bankId == selectedBankId) {
          bankName = b.name;
          break;
        }
      }

      double selectedDeposits = 0;
      double selectedOutflows = 0;
      double selectedMonthInflow = 0;
      double selectedMonthOutflow = 0;

      double netBalanceAll = 0;
      double allMonthInflow = 0;
      double allMonthOutflow = 0;

      final thisMonthRecent = <ExpenseItem>[];

      for (final tx in expenses) {
        final isThisMonth =
            tx.timestamp.month == now.month && tx.timestamp.year == now.year;

        if (tx.isDeposit) {
          netBalanceAll += tx.amount;
          if (isThisMonth) allMonthInflow += tx.amount;
        } else {
          netBalanceAll -= tx.amount;
          if (isThisMonth) allMonthOutflow += tx.amount;
        }

        final matchesSelected =
            selectedBankId == null || tx.bankId == selectedBankId;
        if (matchesSelected) {
          if (tx.isDeposit) {
            selectedDeposits += tx.amount;
            if (isThisMonth) selectedMonthInflow += tx.amount;
          } else {
            selectedOutflows += tx.amount;
            if (isThisMonth) selectedMonthOutflow += tx.amount;
          }
          if (isThisMonth && thisMonthRecent.length < 4) {
            thisMonthRecent.add(tx);
          }
        }
      }

      final savingsRate = allMonthInflow > 0
          ? ((allMonthInflow - allMonthOutflow) / allMonthInflow) * 100.0
          : 0.0;

      String nextSalaryText = 'No active salary';
      if (activeSalary != null) {
        final next = activeSalary.nextOccurrence(now);
        nextSalaryText =
            'Next Salary: ${DateFormat('dd MMM').format(next)} • ${inr.format(activeSalary.amount)}';
      }

      final recentPayload = thisMonthRecent.map((tx) {
        final sign = tx.isDeposit ? '+' : '-';
        return {
          'title': tx.title,
          'meta':
              '${tx.categoryName} • ${DateFormat('dd MMM').format(tx.timestamp)}',
          'amount': '$sign${inr.format(tx.amount)}',
          'isDeposit': tx.isDeposit,
        };
      }).toList();

      await _channel.invokeMethod('updateWidgets', {
        'bankName': bankName,
        'monthLabel': DateFormat('MMM yyyy').format(now),
        'totalBalance': inr.format(selectedDeposits - selectedOutflows),
        'netBalance': inr.format(netBalanceAll),
        'monthOutflow': inr.format(selectedMonthOutflow),
        'monthInflow': inr.format(selectedMonthInflow),
        'savingsRate': 'Savings: ${savingsRate.toStringAsFixed(0)}%',
        'nextSalary': nextSalaryText,
        'recentTxnsJson': jsonEncode(recentPayload),
      });
    } catch (_) {
      // Ignore in tests or if platform channel is unavailable
    }
  }

  static Future<String?> getInitialWidgetAction() async {
    if (!_isSupported) return null;
    try {
      return await _channel.invokeMethod<String>('getInitialWidgetAction');
    } catch (_) {
      return null;
    }
  }

  static void setActionHandler(void Function(String action) onAction) {
    if (!_isSupported) return;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onWidgetAction') {
        final action = call.arguments?.toString();
        if (action != null && action.isNotEmpty) {
          onAction(action);
        }
      }
    });
  }
}


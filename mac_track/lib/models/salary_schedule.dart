import 'dart:math' as math;

import 'package:mac_track/models/expense_item.dart';

class SalarySchedule {
  final String id;
  final String title;
  final double amount;
  final String bankId;
  final int dayOfMonth; // 1..31
  final int hour; // 0..23
  final int minute; // 0..59
  final bool isActive;
  final String? lastCreditedMonth; // yyyy-MM
  final DateTime createdAt;
  final DateTime updatedAt;

  const SalarySchedule({
    required this.id,
    required this.title,
    required this.amount,
    required this.bankId,
    required this.dayOfMonth,
    required this.hour,
    required this.minute,
    required this.isActive,
    this.lastCreditedMonth,
    required this.createdAt,
    required this.updatedAt,
  });

  static String monthKey(DateTime dt) =>
      '${dt.year}-${dt.month.toString().padLeft(2, '0')}';

  static int daysInMonth(int year, int month) {
    return DateTime(year, month + 1, 0).day;
  }

  /// Clamps dayOfMonth (e.g. 31) to the last valid day of [month] (e.g. Feb 28/29).
  DateTime scheduledDateForMonth(int year, int month) {
    final maxDay = daysInMonth(year, month);
    final clampedDay = math.min(math.max(1, dayOfMonth), maxDay);
    return DateTime(year, month, clampedDay, hour, minute);
  }

  bool isDueAt(DateTime now) {
    if (!isActive || amount <= 0 || bankId.isEmpty) return false;
    final key = monthKey(now);
    if (lastCreditedMonth == key) return false;
    final scheduled = scheduledDateForMonth(now.year, now.month);
    return !now.isBefore(scheduled);
  }

  DateTime nextOccurrence(DateTime now) {
    final key = monthKey(now);
    final thisMonth = scheduledDateForMonth(now.year, now.month);
    if (lastCreditedMonth != key && now.isBefore(thisMonth)) {
      return thisMonth;
    }
    final nextMonthDate = DateTime(now.year, now.month + 1, 1);
    return scheduledDateForMonth(nextMonthDate.year, nextMonthDate.month);
  }

  String autoExpenseDocId(DateTime forMonth) =>
      'salary_auto_${id}_${monthKey(forMonth)}';

  SalarySchedule copyWith({
    String? id,
    String? title,
    double? amount,
    String? bankId,
    int? dayOfMonth,
    int? hour,
    int? minute,
    bool? isActive,
    String? lastCreditedMonth,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return SalarySchedule(
      id: id ?? this.id,
      title: title ?? this.title,
      amount: amount ?? this.amount,
      bankId: bankId ?? this.bankId,
      dayOfMonth: dayOfMonth ?? this.dayOfMonth,
      hour: hour ?? this.hour,
      minute: minute ?? this.minute,
      isActive: isActive ?? this.isActive,
      lastCreditedMonth: lastCreditedMonth ?? this.lastCreditedMonth,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'amount': amount,
      'bankId': bankId,
      'dayOfMonth': dayOfMonth,
      'hour': hour,
      'minute': minute,
      'isActive': isActive,
      'lastCreditedMonth': lastCreditedMonth,
      'createdAt': createdAt,
      'updatedAt': updatedAt,
    };
  }

  factory SalarySchedule.fromMap(String id, Map<String, dynamic> data) {
    final rawAmount = data['amount'];
    final parsedAmount = rawAmount is num
        ? rawAmount.toDouble()
        : double.tryParse(rawAmount?.toString() ?? '0') ?? 0.0;

    return SalarySchedule(
      id: id,
      title: (data['title'] ?? 'Monthly Salary').toString(),
      amount: parsedAmount,
      bankId: (data['bankId'] ?? '').toString(),
      dayOfMonth: (data['dayOfMonth'] as num?)?.toInt().clamp(1, 31) ?? 1,
      hour: (data['hour'] as num?)?.toInt().clamp(0, 23) ?? 9,
      minute: (data['minute'] as num?)?.toInt().clamp(0, 59) ?? 0,
      isActive: data['isActive'] == true,
      lastCreditedMonth: data['lastCreditedMonth']?.toString(),
      createdAt: parseFirestoreDate(data['createdAt']),
      updatedAt: parseFirestoreDate(data['updatedAt']),
    );
  }
}


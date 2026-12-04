import 'dart:math' as math;

import 'package:mac_track/models/expense_item.dart';

class EmiPlan {
  final String id;
  final String title;
  final double totalAmount;
  final double monthlyAmount;
  final int tenureMonths;
  final int paidInstallments;
  final int dayOfMonth; // 1..31
  final DateTime startDate;
  final String categoryId;
  final String categoryName;
  final String bankId;
  final String? creditCardId;
  final String? creditCardName;
  final String? lastPostedMonth; // yyyy-MM
  final bool autoPost;
  final bool isActive;
  final DateTime createdAt;
  final DateTime updatedAt;

  const EmiPlan({
    required this.id,
    required this.title,
    required this.totalAmount,
    required this.monthlyAmount,
    required this.tenureMonths,
    required this.paidInstallments,
    required this.dayOfMonth,
    required this.startDate,
    required this.categoryId,
    required this.categoryName,
    required this.bankId,
    this.creditCardId,
    this.creditCardName,
    this.lastPostedMonth,
    this.autoPost = true,
    this.isActive = true,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get isCreditCardEmi =>
      creditCardId != null && creditCardId!.trim().isNotEmpty;

  bool get isCompleted => paidInstallments >= tenureMonths;

  int get remainingInstallments =>
      math.max(0, tenureMonths - paidInstallments);

  double get remainingAmount =>
      math.max(0.0, monthlyAmount * remainingInstallments);

  static String monthKey(DateTime dt) =>
      '${dt.year}-${dt.month.toString().padLeft(2, '0')}';

  DateTime scheduledDateForMonth(int year, int month) {
    final maxDay = DateTime(year, month + 1, 0).day;
    final clampedDay = math.min(math.max(1, dayOfMonth), maxDay);
    return DateTime(year, month, clampedDay);
  }

  bool isDueAt(DateTime now) {
    if (!isActive || !autoPost || isCompleted || monthlyAmount <= 0) {
      return false;
    }
    final startMonth = DateTime(startDate.year, startDate.month, 1);
    final currentMonth = DateTime(now.year, now.month, 1);
    if (currentMonth.isBefore(startMonth)) return false;

    final key = monthKey(now);
    if (lastPostedMonth == key) return false;

    final scheduled = scheduledDateForMonth(now.year, now.month);
    final today = DateTime(now.year, now.month, now.day);
    return !today.isBefore(scheduled);
  }

  DateTime? nextDueDate(DateTime now) {
    if (!isActive || isCompleted) return null;
    final today = DateTime(now.year, now.month, now.day);
    final thisDue = scheduledDateForMonth(now.year, now.month);
    final thisKey = monthKey(now);
    final startDay = DateTime(startDate.year, startDate.month, startDate.day);

    if (!thisDue.isBefore(today) &&
        !thisDue.isBefore(startDay) &&
        lastPostedMonth != thisKey) {
      return thisDue;
    }
    final nextMonth = DateTime(now.year, now.month + 1, 1);
    final nextDue = scheduledDateForMonth(nextMonth.year, nextMonth.month);
    return nextDue.isBefore(startDay) ? startDay : nextDue;
  }

  String autoExpenseDocId(int installmentNumber) =>
      'emi_${id}_inst_$installmentNumber';

  EmiPlan copyWith({
    String? id,
    String? title,
    double? totalAmount,
    double? monthlyAmount,
    int? tenureMonths,
    int? paidInstallments,
    int? dayOfMonth,
    DateTime? startDate,
    String? categoryId,
    String? categoryName,
    String? bankId,
    String? creditCardId,
    String? creditCardName,
    bool clearCreditCard = false,
    String? lastPostedMonth,
    bool? autoPost,
    bool? isActive,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return EmiPlan(
      id: id ?? this.id,
      title: title ?? this.title,
      totalAmount: totalAmount ?? this.totalAmount,
      monthlyAmount: monthlyAmount ?? this.monthlyAmount,
      tenureMonths: tenureMonths ?? this.tenureMonths,
      paidInstallments: paidInstallments ?? this.paidInstallments,
      dayOfMonth: dayOfMonth ?? this.dayOfMonth,
      startDate: startDate ?? this.startDate,
      categoryId: categoryId ?? this.categoryId,
      categoryName: categoryName ?? this.categoryName,
      bankId: bankId ?? this.bankId,
      creditCardId:
          clearCreditCard ? null : (creditCardId ?? this.creditCardId),
      creditCardName:
          clearCreditCard ? null : (creditCardName ?? this.creditCardName),
      lastPostedMonth: lastPostedMonth ?? this.lastPostedMonth,
      autoPost: autoPost ?? this.autoPost,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'totalAmount': totalAmount,
      'monthlyAmount': monthlyAmount,
      'tenureMonths': tenureMonths,
      'paidInstallments': paidInstallments,
      'dayOfMonth': dayOfMonth,
      'startDate': startDate,
      'categoryId': categoryId,
      'categoryName': categoryName,
      'bankId': bankId,
      'creditCardId': creditCardId,
      'creditCardName': creditCardName,
      'lastPostedMonth': lastPostedMonth,
      'autoPost': autoPost,
      'isActive': isActive,
      'createdAt': createdAt,
      'updatedAt': updatedAt,
    };
  }

  factory EmiPlan.fromMap(String id, Map<String, dynamic> data) {
    final rawTotal = data['totalAmount'];
    final parsedTotal = rawTotal is num
        ? rawTotal.toDouble()
        : double.tryParse(rawTotal?.toString() ?? '0') ?? 0.0;

    final rawMonthly = data['monthlyAmount'];
    final parsedMonthly = rawMonthly is num
        ? rawMonthly.toDouble()
        : double.tryParse(rawMonthly?.toString() ?? '0') ?? 0.0;

    return EmiPlan(
      id: id,
      title: (data['title'] ?? 'EMI Plan').toString(),
      totalAmount: parsedTotal,
      monthlyAmount: parsedMonthly,
      tenureMonths: (data['tenureMonths'] as num?)?.toInt().clamp(1, 360) ?? 6,
      paidInstallments:
          (data['paidInstallments'] as num?)?.toInt().clamp(0, 360) ?? 0,
      dayOfMonth: (data['dayOfMonth'] as num?)?.toInt().clamp(1, 31) ?? 5,
      startDate: parseFirestoreDate(data['startDate']),
      categoryId: (data['categoryId'] ?? 'other').toString(),
      categoryName: (data['categoryName'] ?? 'Other').toString(),
      bankId: (data['bankId'] ?? '').toString(),
      creditCardId: data['creditCardId']?.toString(),
      creditCardName: data['creditCardName']?.toString(),
      lastPostedMonth: data['lastPostedMonth']?.toString(),
      autoPost: data['autoPost'] != false,
      isActive: data['isActive'] != false,
      createdAt: parseFirestoreDate(data['createdAt']),
      updatedAt: parseFirestoreDate(data['updatedAt']),
    );
  }
}


import 'dart:math' as math;

import 'package:mac_track/models/expense_item.dart';

class CreditCardItem {
  static const String payModeFull = 'full';
  static const String payModeMin = 'min';

  final String id;
  final String cardName;
  final String bankId; // Bank ID or AppConstants.otherCategory
  final String issuerName; // Display name e.g. 'HDFC Bank', 'Swiggy', 'Fuel Card'
  final String defaultSettlementBankId;
  final double monthlyLimit; // Informational limit only
  final int billGenDay; // 1..31
  final int dueDay; // 1..31 (last day card takes bill amount)
  final bool autoPayEnabled;
  final String autoPayMode; // 'full' or 'min'
  final double minPayPercent; // e.g. 5.0
  final Map<String, dynamic> settledMonths; // {'yyyy-MM': {'amount': ..., 'early': bool}}
  final DateTime createdAt;
  final DateTime updatedAt;

  const CreditCardItem({
    required this.id,
    required this.cardName,
    required this.bankId,
    required this.issuerName,
    required this.defaultSettlementBankId,
    required this.monthlyLimit,
    required this.billGenDay,
    required this.dueDay,
    required this.autoPayEnabled,
    required this.autoPayMode,
    this.minPayPercent = 5.0,
    this.settledMonths = const {},
    required this.createdAt,
    required this.updatedAt,
  });

  static String monthKey(DateTime dt) =>
      '${dt.year}-${dt.month.toString().padLeft(2, '0')}';

  static int daysInMonth(int year, int month) =>
      DateTime(year, month + 1, 0).day;

  DateTime dueDateForMonth(int year, int month) {
    final maxDay = daysInMonth(year, month);
    final clampedDay = math.min(math.max(1, dueDay), maxDay);
    return DateTime(year, month, clampedDay);
  }

  DateTime billGenDateForMonth(int year, int month) {
    final maxDay = daysInMonth(year, month);
    final clampedDay = math.min(math.max(1, billGenDay), maxDay);
    return DateTime(year, month, clampedDay);
  }

  /// Statement cutoff corresponding to [dueDate].
  /// If billGenDay < dueDay, the statement generates in the same calendar month;
  /// otherwise it generated in the previous month.
  DateTime statementCutoffForDueDate(DateTime dueDate) {
    if (billGenDay < dueDay) {
      final d = billGenDateForMonth(dueDate.year, dueDate.month);
      return DateTime(d.year, d.month, d.day, 23, 59, 59);
    }
    final prevMonth = DateTime(dueDate.year, dueDate.month - 1, 1);
    final d = billGenDateForMonth(prevMonth.year, prevMonth.month);
    return DateTime(d.year, d.month, d.day, 23, 59, 59);
  }

  bool isCycleSettled(String cycleMonthKey) =>
      settledMonths.containsKey(cycleMonthKey);

  bool isCycleEarlyPaid(String cycleMonthKey) {
    final entry = settledMonths[cycleMonthKey];
    return entry is Map && entry['early'] == true;
  }

  DateTime nextDueDate(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    final thisMonthDue = dueDateForMonth(now.year, now.month);
    final thisKey = monthKey(thisMonthDue);
    if (!thisMonthDue.isBefore(today) && !isCycleSettled(thisKey)) {
      return thisMonthDue;
    }
    final nextMonth = DateTime(now.year, now.month + 1, 1);
    return dueDateForMonth(nextMonth.year, nextMonth.month);
  }

  /// True when auto-pay is enabled, [now] has reached or passed this month's due day,
  /// and this month's cycle hasn't already been paid (auto or early).
  bool isAutoPayDueAt(DateTime now) {
    if (!autoPayEnabled) return false;
    final today = DateTime(now.year, now.month, now.day);
    final due = dueDateForMonth(now.year, now.month);
    final key = monthKey(due);
    if (isCycleSettled(key)) return false;
    return !today.isBefore(due);
  }

  double computeMinimumPayAmount(double outstanding) {
    if (outstanding <= 0) return 0.0;
    final pct = (outstanding * (minPayPercent / 100.0)).roundToDouble();
    final minFloor = math.min(outstanding, math.max(100.0, pct));
    return minFloor;
  }

  CreditCardItem copyWith({
    String? id,
    String? cardName,
    String? bankId,
    String? issuerName,
    String? defaultSettlementBankId,
    double? monthlyLimit,
    int? billGenDay,
    int? dueDay,
    bool? autoPayEnabled,
    String? autoPayMode,
    double? minPayPercent,
    Map<String, dynamic>? settledMonths,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return CreditCardItem(
      id: id ?? this.id,
      cardName: cardName ?? this.cardName,
      bankId: bankId ?? this.bankId,
      issuerName: issuerName ?? this.issuerName,
      defaultSettlementBankId:
          defaultSettlementBankId ?? this.defaultSettlementBankId,
      monthlyLimit: monthlyLimit ?? this.monthlyLimit,
      billGenDay: billGenDay ?? this.billGenDay,
      dueDay: dueDay ?? this.dueDay,
      autoPayEnabled: autoPayEnabled ?? this.autoPayEnabled,
      autoPayMode: autoPayMode ?? this.autoPayMode,
      minPayPercent: minPayPercent ?? this.minPayPercent,
      settledMonths: settledMonths ?? this.settledMonths,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'cardName': cardName,
      'bankId': bankId,
      'issuerName': issuerName,
      'defaultSettlementBankId': defaultSettlementBankId,
      'monthlyLimit': monthlyLimit,
      'billGenDay': billGenDay,
      'dueDay': dueDay,
      'autoPayEnabled': autoPayEnabled,
      'autoPayMode': autoPayMode,
      'minPayPercent': minPayPercent,
      'settledMonths': settledMonths,
      'createdAt': createdAt,
      'updatedAt': updatedAt,
    };
  }

  factory CreditCardItem.fromMap(String id, Map<String, dynamic> data) {
    final rawLimit = data['monthlyLimit'];
    final parsedLimit = rawLimit is num
        ? rawLimit.toDouble()
        : double.tryParse(rawLimit?.toString() ?? '0') ?? 0.0;

    final rawMinPct = data['minPayPercent'];
    final parsedMinPct = rawMinPct is num
        ? rawMinPct.toDouble()
        : double.tryParse(rawMinPct?.toString() ?? '5') ?? 5.0;

    final rawSettled = data['settledMonths'];
    final settledMap = rawSettled is Map
        ? rawSettled.map((k, v) => MapEntry(k.toString(), v))
        : <String, dynamic>{};

    return CreditCardItem(
      id: id,
      cardName: (data['cardName'] ?? 'Credit Card').toString(),
      bankId: (data['bankId'] ?? '').toString(),
      issuerName: (data['issuerName'] ?? 'Card Issuer').toString(),
      defaultSettlementBankId:
          (data['defaultSettlementBankId'] ?? '').toString(),
      monthlyLimit: parsedLimit,
      billGenDay: (data['billGenDay'] as num?)?.toInt().clamp(1, 31) ?? 15,
      dueDay: (data['dueDay'] as num?)?.toInt().clamp(1, 31) ?? 5,
      autoPayEnabled: data['autoPayEnabled'] == true,
      autoPayMode: (data['autoPayMode']?.toString() == payModeMin)
          ? payModeMin
          : payModeFull,
      minPayPercent: parsedMinPct.clamp(1.0, 100.0),
      settledMonths: settledMap,
      createdAt: parseFirestoreDate(data['createdAt']),
      updatedAt: parseFirestoreDate(data['updatedAt']),
    );
  }
}


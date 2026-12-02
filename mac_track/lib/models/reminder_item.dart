import 'package:mac_track/config/constants.dart';
import 'package:mac_track/models/expense_item.dart';

class ReminderItem {
  final String id;
  final String title;
  final String? expenseId;
  final String frequency; // Once, Daily, Weekly, Monthly, Yearly, Custom
  final int customIntervalDays; // Used when frequency == Custom
  final int hour;
  final int minute;
  final DateTime startDate;
  final DateTime? expiresAt;
  final bool isActive;
  final DateTime createdAt;
  final DateTime updatedAt;

  const ReminderItem({
    required this.id,
    required this.title,
    this.expenseId,
    required this.frequency,
    this.customIntervalDays = 3,
    required this.hour,
    required this.minute,
    required this.startDate,
    this.expiresAt,
    required this.isActive,
    required this.createdAt,
    required this.updatedAt,
  });

  DateTime get scheduledStartDateTime => DateTime(
        startDate.year,
        startDate.month,
        startDate.day,
        hour,
        minute,
      );

  bool isExpiredAt(DateTime now) {
    if (expiresAt != null) {
      final expEnd = DateTime(
        expiresAt!.year,
        expiresAt!.month,
        expiresAt!.day,
        23,
        59,
        59,
      );
      if (now.isAfter(expEnd)) return true;
    }
    if (frequency == AppConstants.reminderOnce) {
      if (now.isAfter(scheduledStartDateTime.add(const Duration(minutes: 1)))) {
        return true;
      }
    }
    return false;
  }

  DateTime? nextFireTime(DateTime now) {
    if (!isActive || isExpiredAt(now)) return null;

    var candidate = DateTime(
      startDate.year,
      startDate.month,
      startDate.day,
      hour,
      minute,
    );

    if (frequency == AppConstants.reminderOnce) {
      return candidate.isAfter(now) ? candidate : null;
    }

    if (candidate.isAfter(now)) {
      if (expiresAt != null && candidate.isAfter(_expiryEnd(expiresAt!))) {
        return null;
      }
      return candidate;
    }

    switch (frequency) {
      case AppConstants.reminderDaily:
        candidate = DateTime(now.year, now.month, now.day, hour, minute);
        if (!candidate.isAfter(now)) {
          candidate = candidate.add(const Duration(days: 1));
        }
        break;
      case AppConstants.reminderWeekly:
        while (!candidate.isAfter(now)) {
          candidate = candidate.add(const Duration(days: 7));
        }
        break;
      case AppConstants.reminderMonthly:
        int mOffset = 0;
        while (!candidate.isAfter(now) && mOffset < 120) {
          mOffset++;
          final targetMonth = DateTime(startDate.year, startDate.month + mOffset, 1);
          final maxDay = DateTime(targetMonth.year, targetMonth.month + 1, 0).day;
          final day = startDate.day > maxDay ? maxDay : startDate.day;
          candidate = DateTime(targetMonth.year, targetMonth.month, day, hour, minute);
        }
        break;
      case AppConstants.reminderYearly:
        int yOffset = 0;
        while (!candidate.isAfter(now) && yOffset < 50) {
          yOffset++;
          final yr = startDate.year + yOffset;
          final maxDay = DateTime(yr, startDate.month + 1, 0).day;
          final day = startDate.day > maxDay ? maxDay : startDate.day;
          candidate = DateTime(yr, startDate.month, day, hour, minute);
        }
        break;
      case AppConstants.reminderCustom:
        final step = customIntervalDays < 1 ? 1 : customIntervalDays;
        while (!candidate.isAfter(now)) {
          candidate = candidate.add(Duration(days: step));
        }
        break;
    }

    if (expiresAt != null && candidate.isAfter(_expiryEnd(expiresAt!))) {
      return null;
    }
    return candidate;
  }

  static DateTime _expiryEnd(DateTime d) =>
      DateTime(d.year, d.month, d.day, 23, 59, 59);

  ReminderItem copyWith({
    String? id,
    String? title,
    String? expenseId,
    String? frequency,
    int? customIntervalDays,
    int? hour,
    int? minute,
    DateTime? startDate,
    DateTime? expiresAt,
    bool clearExpiry = false,
    bool? isActive,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return ReminderItem(
      id: id ?? this.id,
      title: title ?? this.title,
      expenseId: expenseId ?? this.expenseId,
      frequency: frequency ?? this.frequency,
      customIntervalDays: customIntervalDays ?? this.customIntervalDays,
      hour: hour ?? this.hour,
      minute: minute ?? this.minute,
      startDate: startDate ?? this.startDate,
      expiresAt: clearExpiry ? null : (expiresAt ?? this.expiresAt),
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'expenseId': expenseId,
      'frequency': frequency,
      'customIntervalDays': customIntervalDays,
      'hour': hour,
      'minute': minute,
      'startDate': startDate,
      'expiresAt': expiresAt,
      'isActive': isActive,
      'createdAt': createdAt,
      'updatedAt': updatedAt,
    };
  }

  factory ReminderItem.fromMap(String id, Map<String, dynamic> data) {
    return ReminderItem(
      id: id,
      title: (data['title'] ?? 'Reminder').toString(),
      expenseId: data['expenseId']?.toString(),
      frequency: (data['frequency'] ?? AppConstants.reminderOnce).toString(),
      customIntervalDays:
          (data['customIntervalDays'] as num?)?.toInt().clamp(1, 365) ?? 3,
      hour: (data['hour'] as num?)?.toInt().clamp(0, 23) ?? 9,
      minute: (data['minute'] as num?)?.toInt().clamp(0, 59) ?? 0,
      startDate: parseFirestoreDate(data['startDate']),
      expiresAt: data['expiresAt'] != null
          ? parseFirestoreDate(data['expiresAt'])
          : null,
      isActive: data['isActive'] != false,
      createdAt: parseFirestoreDate(data['createdAt']),
      updatedAt: parseFirestoreDate(data['updatedAt']),
    );
  }
}


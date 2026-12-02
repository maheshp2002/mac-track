import 'package:flutter_test/flutter_test.dart';
import 'package:mac_track/config/constants.dart';
import 'package:mac_track/models/reminder_item.dart';
import 'package:mac_track/models/salary_schedule.dart';

void main() {
  group('SalarySchedule', () {
    test('clamps day 31 to month end (Feb 28/29 and Apr 30)', () {
      final schedule = SalarySchedule(
        id: 'sal_1',
        title: 'Primary Salary',
        amount: 90000,
        bankId: 'hdfc',
        dayOfMonth: 31,
        hour: 9,
        minute: 30,
        isActive: true,
        createdAt: DateTime(2026, 1, 1),
        updatedAt: DateTime(2026, 1, 1),
      );

      expect(
        schedule.scheduledDateForMonth(2026, 2),
        DateTime(2026, 2, 28, 9, 30),
      );
      expect(
        schedule.scheduledDateForMonth(2024, 2),
        DateTime(2024, 2, 29, 9, 30),
      );
      expect(
        schedule.scheduledDateForMonth(2026, 4),
        DateTime(2026, 4, 30, 9, 30),
      );
    });

    test('isDueAt checks active flag, scheduled time, and lastCreditedMonth', () {
      final schedule = SalarySchedule(
        id: 'sal_2',
        title: 'Salary',
        amount: 75000,
        bankId: 'icici',
        dayOfMonth: 5,
        hour: 10,
        minute: 0,
        isActive: true,
        createdAt: DateTime(2026, 1, 1),
        updatedAt: DateTime(2026, 1, 1),
      );

      // Before scheduled time on Dec 5
      expect(schedule.isDueAt(DateTime(2026, 12, 5, 9, 59)), isFalse);
      // Exactly at scheduled time
      expect(schedule.isDueAt(DateTime(2026, 12, 5, 10, 0)), isTrue);
      // Already credited for 2026-12
      final credited = schedule.copyWith(lastCreditedMonth: '2026-12');
      expect(credited.isDueAt(DateTime(2026, 12, 6, 12, 0)), isFalse);
      // Due again in Jan 2027
      expect(credited.isDueAt(DateTime(2027, 1, 5, 10, 0)), isTrue);
      // Inactive never triggers
      expect(
        schedule.copyWith(isActive: false).isDueAt(DateTime(2026, 12, 5, 11, 0)),
        isFalse,
      );
    });
  });

  group('ReminderItem', () {
    test('handles custom interval and auto-expiry correctly', () {
      final start = DateTime(2026, 12, 1, 9, 0);
      final expiry = DateTime(2026, 12, 10);

      final custom = ReminderItem(
        id: 'rem_1',
        title: 'Electricity Bill',
        frequency: AppConstants.reminderCustom,
        customIntervalDays: 3,
        hour: 9,
        minute: 0,
        startDate: start,
        expiresAt: expiry,
        isActive: true,
        createdAt: start,
        updatedAt: start,
      );

      // Next fire after Dec 2 10:00 should be Dec 4 09:00 (start + 3 days)
      expect(
        custom.nextFireTime(DateTime(2026, 12, 2, 10, 0)),
        DateTime(2026, 12, 4, 9, 0),
      );
      expect(custom.isExpiredAt(DateTime(2026, 12, 10, 18, 0)), isFalse);
      // Expired after Dec 10 23:59:59
      expect(custom.isExpiredAt(DateTime(2026, 12, 11, 0, 1)), isTrue);
      expect(custom.nextFireTime(DateTime(2026, 12, 11, 0, 1)), isNull);
    });

    test('Once reminder expires automatically after scheduled time', () {
      final start = DateTime(2026, 12, 5, 14, 30);
      final once = ReminderItem(
        id: 'rem_once',
        title: 'Rent',
        frequency: AppConstants.reminderOnce,
        hour: 14,
        minute: 30,
        startDate: start,
        isActive: true,
        createdAt: start,
        updatedAt: start,
      );

      expect(once.isExpiredAt(DateTime(2026, 12, 5, 14, 0)), isFalse);
      expect(once.nextFireTime(DateTime(2026, 12, 5, 14, 0)), start);
      expect(once.isExpiredAt(DateTime(2026, 12, 5, 14, 35)), isTrue);
      expect(once.nextFireTime(DateTime(2026, 12, 5, 14, 35)), isNull);
    });
  });
}


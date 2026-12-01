import 'package:flutter_test/flutter_test.dart';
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
}


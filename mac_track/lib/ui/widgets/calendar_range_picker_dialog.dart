import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:mac_track/ui/theme.dart';
import 'package:mac_track/ui/widgets/common_dialog.dart';

class CalendarRangePickerDialog extends StatefulWidget {
  final DateTimeRange? initialRange;
  final DateTime? firstDate;
  final DateTime? lastDate;

  const CalendarRangePickerDialog({
    super.key,
    this.initialRange,
    this.firstDate,
    this.lastDate,
  });

  @override
  State<CalendarRangePickerDialog> createState() =>
      _CalendarRangePickerDialogState();
}

class _CalendarRangePickerDialogState extends State<CalendarRangePickerDialog> {
  late DateTime _visibleMonth;
  DateTime? _startDate;
  DateTime? _endDate;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _startDate = widget.initialRange != null
        ? _dateOnly(widget.initialRange!.start)
        : null;
    _endDate = widget.initialRange != null
        ? _dateOnly(widget.initialRange!.end)
        : null;
    final anchor = _startDate ?? now;
    _visibleMonth = DateTime(anchor.year, anchor.month, 1);
  }

  DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  void _onDayTap(DateTime day) {
    final tapped = _dateOnly(day);
    setState(() {
      if (_startDate == null || (_startDate != null && _endDate != null)) {
        _startDate = tapped;
        _endDate = null;
      } else {
        if (tapped.isBefore(_startDate!)) {
          _endDate = _startDate;
          _startDate = tapped;
        } else {
          _endDate = tapped;
        }
      }
    });
  }

  void _applyPreset(DateTime start, DateTime end) {
    setState(() {
      _startDate = _dateOnly(start);
      _endDate = _dateOnly(end);
      _visibleMonth = DateTime(end.year, end.month, 1);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final custom = theme.extension<AppThemeExtension>();
    final now = DateTime.now();

    final daysInMonth =
        DateTime(_visibleMonth.year, _visibleMonth.month + 1, 0).day;
    // Monday = 1 .. Sunday = 7 -> convert to Sunday-first 0..6 offset
    final firstWeekdayOffset =
        DateTime(_visibleMonth.year, _visibleMonth.month, 1).weekday % 7;
    final totalCells = firstWeekdayOffset + daysInMonth;
    final rowCount = (totalCells / 7).ceil();

    final summaryText = _startDate == null
        ? 'Tap a start date, then tap an end date'
        : _endDate == null
            ? 'Start: ${DateFormat('dd MMM yyyy').format(_startDate!)}  •  Tap end date'
            : '${DateFormat('dd MMM yy').format(_startDate!)}  →  ${DateFormat('dd MMM yy').format(_endDate!)}';

    return CommonDialog(
      title: 'Select Date Range',
      cancelText: 'Cancel',
      primaryActionText: 'Apply',
      onPrimaryAction: () {
        if (_startDate == null) {
          Navigator.of(context).pop<DateTimeRange?>(null);
          return;
        }
        final end = _endDate ?? _startDate!;
        Navigator.of(context).pop<DateTimeRange>(
          DateTimeRange(
            start: _startDate!,
            end: DateTime(end.year, end.month, end.day, 23, 59, 59),
          ),
        );
      },
      body: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Quick presets
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _PresetChip(
                    label: 'This Month',
                    onTap: () => _applyPreset(
                      DateTime(now.year, now.month, 1),
                      DateTime(now.year, now.month + 1, 0),
                    ),
                  ),
                  const SizedBox(width: 6),
                  _PresetChip(
                    label: 'Last Month',
                    onTap: () => _applyPreset(
                      DateTime(now.year, now.month - 1, 1),
                      DateTime(now.year, now.month, 0),
                    ),
                  ),
                  const SizedBox(width: 6),
                  _PresetChip(
                    label: 'Last 7 Days',
                    onTap: () => _applyPreset(
                      now.subtract(const Duration(days: 6)),
                      now,
                    ),
                  ),
                  const SizedBox(width: 6),
                  _PresetChip(
                    label: 'Last 30 Days',
                    onTap: () => _applyPreset(
                      now.subtract(const Duration(days: 29)),
                      now,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),

            // Selected range summary banner
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: custom?.chipBackgroundColor,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: custom?.cardBorderColor ?? Colors.grey.shade300,
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      summaryText,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: _startDate != null
                            ? AppColors.secondaryGreen
                            : null,
                      ),
                    ),
                  ),
                  if (_startDate != null)
                    InkWell(
                      onTap: () => setState(() {
                        _startDate = null;
                        _endDate = null;
                      }),
                      child: const Icon(Icons.close_rounded, size: 16),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Month navigation header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  icon: const Icon(Icons.chevron_left_rounded),
                  onPressed: () {
                    setState(() {
                      _visibleMonth = DateTime(
                        _visibleMonth.year,
                        _visibleMonth.month - 1,
                        1,
                      );
                    });
                  },
                ),
                Text(
                  DateFormat('MMMM yyyy').format(_visibleMonth),
                  style: theme.textTheme.titleLarge,
                ),
                IconButton(
                  icon: const Icon(Icons.chevron_right_rounded),
                  onPressed: () {
                    setState(() {
                      _visibleMonth = DateTime(
                        _visibleMonth.year,
                        _visibleMonth.month + 1,
                        1,
                      );
                    });
                  },
                ),
              ],
            ),
            const SizedBox(height: 6),

            // Weekday header
            Row(
              children: const ['S', 'M', 'T', 'W', 'T', 'F', 'S']
                  .map(
                    (d) => Expanded(
                      child: Center(
                        child: Text(
                          d,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Colors.grey,
                          ),
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 6),

            // Calendar grid
            Column(
              children: List.generate(rowCount, (row) {
                return Row(
                  children: List.generate(7, (col) {
                    final cellIndex = row * 7 + col;
                    final dayNumber = cellIndex - firstWeekdayOffset + 1;
                    if (dayNumber < 1 || dayNumber > daysInMonth) {
                      return const Expanded(child: SizedBox(height: 38));
                    }

                    final date = DateTime(
                      _visibleMonth.year,
                      _visibleMonth.month,
                      dayNumber,
                    );
                    final isStart = _startDate != null &&
                        date.isAtSameMomentAs(_startDate!);
                    final isEnd =
                        _endDate != null && date.isAtSameMomentAs(_endDate!);
                    final isInRange = _startDate != null &&
                        _endDate != null &&
                        date.isAfter(_startDate!) &&
                        date.isBefore(_endDate!);
                    final isToday = date.year == now.year &&
                        date.month == now.month &&
                        date.day == now.day;

                    return Expanded(
                      child: GestureDetector(
                        onTap: () => _onDayTap(date),
                        child: Container(
                          height: 38,
                          margin: const EdgeInsets.symmetric(vertical: 2),
                          decoration: BoxDecoration(
                            color: isInRange
                                ? AppColors.secondaryGreen
                                    .withValues(alpha: 0.16)
                                : Colors.transparent,
                            borderRadius: isInRange
                                ? BorderRadius.zero
                                : BorderRadius.circular(19),
                          ),
                          child: Center(
                            child: Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: (isStart || isEnd)
                                    ? AppColors.secondaryGreen
                                    : Colors.transparent,
                                shape: BoxShape.circle,
                                border: isToday && !isStart && !isEnd
                                    ? Border.all(
                                        color: AppColors.secondaryGreen,
                                        width: 1.2,
                                      )
                                    : null,
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                '$dayNumber',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: (isStart || isEnd || isToday)
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: (isStart || isEnd)
                                      ? Colors.white
                                      : theme.textTheme.bodyLarge?.color,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                );
              }),
            ),
          ],
        ),
      ),
    );
  }
}

class _PresetChip extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _PresetChip({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final custom = Theme.of(context).extension<AppThemeExtension>();
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: custom?.chipBackgroundColor,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: custom?.cardBorderColor ?? Colors.grey),
        ),
        child: Text(
          label,
          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}

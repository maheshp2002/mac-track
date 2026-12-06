import 'package:feather_icons/feather_icons.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:mac_track/ui/theme.dart';
import 'package:mac_track/ui/widgets/common_dialog.dart';

DateTime _calendarDateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// Range calendar dialog keeping the plain `< Month Year >` text header.
/// Tapping the Month Year text opens the Month popup (with tappable Year on top).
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
  DateTime? _startDate;
  DateTime? _endDate;
  late DateTime _visibleMonth;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _startDate = widget.initialRange != null
        ? _calendarDateOnly(widget.initialRange!.start)
        : null;
    _endDate = widget.initialRange != null
        ? _calendarDateOnly(widget.initialRange!.end)
        : null;
    final anchor = _startDate ?? now;
    _visibleMonth = DateTime(anchor.year, anchor.month, 1);
  }

  void _onDayTap(DateTime day) {
    final tapped = _calendarDateOnly(day);
    setState(() {
      if (_startDate == null || (_startDate != null && _endDate != null)) {
        _startDate = tapped;
        _endDate = null;
      } else if (tapped.isBefore(_startDate!)) {
        _endDate = _startDate;
        _startDate = tapped;
      } else {
        _endDate = tapped;
      }
    });
  }

  void _applyPreset(DateTime start, DateTime end) {
    final s = _calendarDateOnly(start);
    final e = _calendarDateOnly(end);
    setState(() {
      _startDate = s;
      _endDate = e;
      _visibleMonth = DateTime(e.year, e.month, 1);
    });
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final quarterStartMonth = ((now.month - 1) ~/ 3) * 3 + 1;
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
      body: _CalendarPickerContent(
        visibleMonth: _visibleMonth,
        onVisibleMonthChanged: (m) => setState(() => _visibleMonth = m),
        firstDate: widget.firstDate,
        lastDate: widget.lastDate,
        startDate: _startDate,
        endDate: _endDate,
        onDayTap: _onDayTap,
        summaryText: summaryText,
        onClearSelection: _startDate != null
            ? () => setState(() {
                  _startDate = null;
                  _endDate = null;
                })
            : null,
        presets: [
          _CalendarPreset(
            label: 'This Month',
            onTap: () => _applyPreset(
              DateTime(now.year, now.month, 1),
              DateTime(now.year, now.month + 1, 0),
            ),
          ),
          _CalendarPreset(
            label: 'Last Month',
            onTap: () => _applyPreset(
              DateTime(now.year, now.month - 1, 1),
              DateTime(now.year, now.month, 0),
            ),
          ),
          _CalendarPreset(
            label: 'This Quarter',
            onTap: () => _applyPreset(
              DateTime(now.year, quarterStartMonth, 1),
              DateTime(now.year, quarterStartMonth + 3, 0),
            ),
          ),
          _CalendarPreset(
            label: 'Last 7 Days',
            onTap: () => _applyPreset(
              now.subtract(const Duration(days: 6)),
              now,
            ),
          ),
          _CalendarPreset(
            label: 'Last 30 Days',
            onTap: () => _applyPreset(
              now.subtract(const Duration(days: 29)),
              now,
            ),
          ),
        ],
      ),
    );
  }
}

/// Single-date calendar dialog sharing the exact same clean `< Month Year >`
/// text header and Month -> Year popup navigation.
class CalendarDatePickerDialog extends StatefulWidget {
  final String title;
  final DateTime initialDate;
  final DateTime? firstDate;
  final DateTime? lastDate;

  const CalendarDatePickerDialog({
    super.key,
    this.title = 'Select Date',
    required this.initialDate,
    this.firstDate,
    this.lastDate,
  });

  @override
  State<CalendarDatePickerDialog> createState() =>
      _CalendarDatePickerDialogState();
}

class _CalendarDatePickerDialogState extends State<CalendarDatePickerDialog> {
  late DateTime _selectedDate;
  late DateTime _visibleMonth;

  @override
  void initState() {
    super.initState();
    _selectedDate = _calendarDateOnly(widget.initialDate);
    _visibleMonth = DateTime(_selectedDate.year, _selectedDate.month, 1);
  }

  @override
  Widget build(BuildContext context) {
    final now = _calendarDateOnly(DateTime.now());
    final minDate = widget.firstDate != null
        ? _calendarDateOnly(widget.firstDate!)
        : DateTime(2000, 1, 1);
    final maxDate = widget.lastDate != null
        ? _calendarDateOnly(widget.lastDate!)
        : DateTime(2050, 12, 31);

    final presets = <_CalendarPreset>[];
    if (!now.isBefore(minDate) && !now.isAfter(maxDate)) {
      presets.add(
        _CalendarPreset(
          label: 'Today',
          onTap: () => setState(() {
            _selectedDate = now;
            _visibleMonth = DateTime(now.year, now.month, 1);
          }),
        ),
      );
    }
    final yesterday = now.subtract(const Duration(days: 1));
    if (!yesterday.isBefore(minDate) && !yesterday.isAfter(maxDate)) {
      presets.add(
        _CalendarPreset(
          label: 'Yesterday',
          onTap: () => setState(() {
            _selectedDate = yesterday;
            _visibleMonth = DateTime(yesterday.year, yesterday.month, 1);
          }),
        ),
      );
    }

    return CommonDialog(
      title: widget.title,
      cancelText: 'Cancel',
      primaryActionText: 'OK',
      onPrimaryAction: () => Navigator.of(context).pop<DateTime>(_selectedDate),
      body: _CalendarPickerContent(
        visibleMonth: _visibleMonth,
        onVisibleMonthChanged: (m) => setState(() => _visibleMonth = m),
        firstDate: minDate,
        lastDate: maxDate,
        startDate: _selectedDate,
        endDate: null,
        showTopYearHeader: true,
        selectedSingleDate: _selectedDate,
        onDayTap: (day) => setState(() => _selectedDate = day),
        summaryText: '',
        presets: presets,
      ),
    );
  }
}

class _CalendarPreset {
  final String label;
  final VoidCallback onTap;

  const _CalendarPreset({required this.label, required this.onTap});
}

class _CalendarPickerContent extends StatelessWidget {
  final DateTime visibleMonth;
  final ValueChanged<DateTime> onVisibleMonthChanged;
  final DateTime? firstDate;
  final DateTime? lastDate;
  final DateTime? startDate;
  final DateTime? endDate;
  final ValueChanged<DateTime> onDayTap;
  final String summaryText;
  final VoidCallback? onClearSelection;
  final List<_CalendarPreset> presets;
  final bool showTopYearHeader;
  final DateTime? selectedSingleDate;

  const _CalendarPickerContent({
    required this.visibleMonth,
    required this.onVisibleMonthChanged,
    required this.firstDate,
    required this.lastDate,
    required this.startDate,
    required this.endDate,
    required this.onDayTap,
    required this.summaryText,
    required this.presets,
    this.onClearSelection,
    this.showTopYearHeader = false,
    this.selectedSingleDate,
  });

  DateTime get _minDate =>
      firstDate != null ? _calendarDateOnly(firstDate!) : DateTime(2000, 1, 1);

  DateTime get _maxDate =>
      lastDate != null ? _calendarDateOnly(lastDate!) : DateTime(2050, 12, 31);

  DateTime _clampMonth(DateTime target) {
    final minMonth = DateTime(_minDate.year, _minDate.month, 1);
    final maxMonth = DateTime(_maxDate.year, _maxDate.month, 1);
    if (target.isBefore(minMonth)) return minMonth;
    if (target.isAfter(maxMonth)) return maxMonth;
    return target;
  }

  bool _isMonthEnabled(int year, int month) {
    final monthStart = DateTime(year, month, 1);
    final monthEnd = DateTime(year, month + 1, 0);
    return !monthEnd.isBefore(_minDate) && !monthStart.isAfter(_maxDate);
  }

  /// Opens Month popup with tappable Year on top; tapping Year pushes Year popup,
  /// choosing a Year returns to Month popup with the selected Year, and choosing
  /// a Month returns directly to the calendar.
  Future<void> _openMonthYearFlow(BuildContext context, {bool startWithYear = false}) async {
    final result = await showDialog<DateTime>(
      context: context,
      builder: (_) => _MonthPickerPopup(
        initialYear: visibleMonth.year,
        initialMonth: visibleMonth.month,
        minYear: _minDate.year,
        maxYear: _maxDate.year,
        isMonthEnabled: _isMonthEnabled,
        autoOpenYearPopup: startWithYear,
      ),
    );
    if (result != null) {
      onVisibleMonthChanged(_clampMonth(result));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final custom = theme.extension<AppThemeExtension>();
    final now = DateTime.now();

    final daysInMonth =
        DateTime(visibleMonth.year, visibleMonth.month + 1, 0).day;
    final firstWeekdayOffset =
        DateTime(visibleMonth.year, visibleMonth.month, 1).weekday % 7;
    final totalCells = firstWeekdayOffset + daysInMonth;
    final rowCount = (totalCells / 7).ceil();

    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (showTopYearHeader && selectedSingleDate != null) ...[
            GestureDetector(
              onTap: () => _openMonthYearFlow(context, startWithYear: true),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Text(
                  '${visibleMonth.year}',
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: AppColors.secondaryGreen,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            Text(
              DateFormat('EEE, dd MMM').format(selectedSingleDate!),
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
          ],
          if (presets.isNotEmpty) ...[
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (int i = 0; i < presets.length; i++) ...[
                    if (i > 0) const SizedBox(width: 6),
                    _PresetChip(
                      label: presets[i].label,
                      onTap: presets[i].onTap,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],

          if (summaryText.isNotEmpty) ...[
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
                        color:
                            startDate != null ? AppColors.secondaryGreen : null,
                      ),
                    ),
                  ),
                  if (onClearSelection != null)
                    InkWell(
                      onTap: onClearSelection,
                      child: const Icon(FeatherIcons.x, size: 16),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],

          // Plain text Month & Year navigation header (NO dropdown UI)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                icon: const Icon(FeatherIcons.chevronLeft),
                onPressed: () {
                  onVisibleMonthChanged(
                    _clampMonth(
                      DateTime(visibleMonth.year, visibleMonth.month - 1, 1),
                    ),
                  );
                },
              ),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _openMonthYearFlow(context),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  child: Text(
                    DateFormat('MMMM yyyy').format(visibleMonth),
                    style: theme.textTheme.titleLarge,
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(FeatherIcons.chevronRight),
                onPressed: () {
                  onVisibleMonthChanged(
                    _clampMonth(
                      DateTime(visibleMonth.year, visibleMonth.month + 1, 1),
                    ),
                  );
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

          // Day grid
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
                    visibleMonth.year,
                    visibleMonth.month,
                    dayNumber,
                  );
                  final isEnabled =
                      !date.isBefore(_minDate) && !date.isAfter(_maxDate);
                  final isStart =
                      startDate != null && date.isAtSameMomentAs(startDate!);
                  final isEnd =
                      endDate != null && date.isAtSameMomentAs(endDate!);
                  final isInRange = startDate != null &&
                      endDate != null &&
                      date.isAfter(startDate!) &&
                      date.isBefore(endDate!);
                  final isToday = date.year == now.year &&
                      date.month == now.month &&
                      date.day == now.day;

                  return Expanded(
                    child: GestureDetector(
                      onTap: isEnabled ? () => onDayTap(date) : null,
                      child: Container(
                        height: 38,
                        margin: const EdgeInsets.symmetric(vertical: 2),
                        decoration: BoxDecoration(
                          color: isInRange
                              ? AppColors.secondaryGreen.withValues(alpha: 0.16)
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
                                color: !isEnabled
                                    ? theme.textTheme.bodyLarge?.color
                                        ?.withValues(alpha: 0.28)
                                    : (isStart || isEnd)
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
    );
  }
}

/// Month popup with tappable Year on top. Tapping Year opens [_YearPickerPopup]
/// above it; picking a Year closes [_YearPickerPopup] and updates the Year on
/// top of this Month popup. Selecting any Month closes this popup back to the calendar.
class _MonthPickerPopup extends StatefulWidget {
  final int initialYear;
  final int initialMonth;
  final int minYear;
  final int maxYear;
  final bool Function(int year, int month) isMonthEnabled;
  final bool autoOpenYearPopup;

  const _MonthPickerPopup({
    required this.initialYear,
    required this.initialMonth,
    required this.minYear,
    required this.maxYear,
    required this.isMonthEnabled,
    this.autoOpenYearPopup = false,
  });

  @override
  State<_MonthPickerPopup> createState() => _MonthPickerPopupState();
}

class _MonthPickerPopupState extends State<_MonthPickerPopup> {
  static const _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  late int _year;

  @override
  void initState() {
    super.initState();
    _year = widget.initialYear;
    if (widget.autoOpenYearPopup) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openYearPopup();
      });
    }
  }

  Future<void> _openYearPopup() async {
    final pickedYear = await showDialog<int>(
      context: context,
      builder: (_) => _YearPickerPopup(
        selectedYear: _year,
        minYear: widget.minYear,
        maxYear: widget.maxYear,
      ),
    );
    if (pickedYear != null && mounted) {
      setState(() => _year = pickedYear);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final custom = theme.extension<AppThemeExtension>();

    return CommonDialog(
      title: 'Select Month',
      cancelText: 'Cancel',
      body: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Center(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _openYearPopup,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 12, top: 2),
                child: Text(
                  '$_year',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.displayMedium?.copyWith(
                    color: AppColors.secondaryGreen,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
          for (int r = 0; r < 4; r++) ...[
            if (r > 0) const SizedBox(height: 8),
            Row(
              children: [
                for (int c = 0; c < 3; c++) ...[
                  if (c > 0) const SizedBox(width: 8),
                  Expanded(
                    child: _PopupOptionTile(
                      label: _months[r * 3 + c],
                      selected: _year == widget.initialYear &&
                          (r * 3 + c + 1) == widget.initialMonth,
                      enabled: widget.isMonthEnabled(_year, r * 3 + c + 1),
                      theme: theme,
                      custom: custom,
                      onTap: () => Navigator.of(context).pop<DateTime>(
                        DateTime(_year, r * 3 + c + 1, 1),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _YearPickerPopup extends StatefulWidget {
  final int selectedYear;
  final int minYear;
  final int maxYear;

  const _YearPickerPopup({
    required this.selectedYear,
    required this.minYear,
    required this.maxYear,
  });

  @override
  State<_YearPickerPopup> createState() => _YearPickerPopupState();
}

class _YearPickerPopupState extends State<_YearPickerPopup> {
  late final ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    final total = (widget.maxYear - widget.minYear + 1).clamp(1, 100);
    final selectedIndex =
        (widget.selectedYear - widget.minYear).clamp(0, total - 1);
    final selectedRow = selectedIndex ~/ 3;
    final initialOffset = ((selectedRow - 1).clamp(0, total)) * 48.0;
    _scrollController = ScrollController(initialScrollOffset: initialOffset);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final custom = theme.extension<AppThemeExtension>();
    final years = [
      for (int y = widget.minYear; y <= widget.maxYear; y++) y,
    ];

    return CommonDialog(
      title: 'Select Year',
      cancelText: 'Cancel',
      height: 240,
      body: GridView.builder(
        controller: _scrollController,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          mainAxisExtent: 40,
        ),
        itemCount: years.length,
        itemBuilder: (context, index) {
          final year = years[index];
          return _PopupOptionTile(
            label: '$year',
            selected: year == widget.selectedYear,
            enabled: true,
            theme: theme,
            custom: custom,
            onTap: () => Navigator.of(context).pop<int>(year),
          );
        },
      ),
    );
  }
}

class _PopupOptionTile extends StatelessWidget {
  final String label;
  final bool selected;
  final bool enabled;
  final ThemeData theme;
  final AppThemeExtension? custom;
  final VoidCallback onTap;

  const _PopupOptionTile({
    required this.label,
    required this.selected,
    required this.enabled,
    required this.theme,
    required this.custom,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        height: 40,
        decoration: BoxDecoration(
          color:
              selected ? AppColors.secondaryGreen : custom?.chipBackgroundColor,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected
                ? AppColors.secondaryGreen
                : (custom?.cardBorderColor ?? Colors.grey),
            width: 0.7,
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: !enabled
                ? theme.textTheme.bodyMedium?.color?.withValues(alpha: 0.28)
                : selected
                    ? Colors.white
                    : null,
          ),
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
          border: Border.all(
            color: custom?.cardBorderColor ?? Colors.grey,
            width: 0.7,
          ),
        ),
        child: Text(
          label,
          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}

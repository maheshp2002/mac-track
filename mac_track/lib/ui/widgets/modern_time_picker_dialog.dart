import 'package:flutter/material.dart';
import 'package:mac_track/ui/theme.dart';
import 'package:mac_track/ui/widgets/common_dialog.dart';

/// Sleek app-themed wheel + AM/PM + quick-preset time picker dialog.
class ModernTimePickerDialog extends StatefulWidget {
  final TimeOfDay initialTime;
  final String title;

  const ModernTimePickerDialog({
    super.key,
    required this.initialTime,
    this.title = 'Select Time',
  });

  @override
  State<ModernTimePickerDialog> createState() => _ModernTimePickerDialogState();
}

class _ModernTimePickerDialogState extends State<ModernTimePickerDialog> {
  late int _hour12; // 1..12
  late int _minute; // 0..59
  late bool _isPm;

  late FixedExtentScrollController _hourController;
  late FixedExtentScrollController _minuteController;

  static const _presets = <({String label, int hour24, int minute})>[
    (label: '9:00 AM', hour24: 9, minute: 0),
    (label: '1:00 PM', hour24: 13, minute: 0),
    (label: '6:00 PM', hour24: 18, minute: 0),
    (label: '9:00 PM', hour24: 21, minute: 0),
  ];

  @override
  void initState() {
    super.initState();
    _syncFrom24Hour(widget.initialTime.hour, widget.initialTime.minute);
    _hourController = FixedExtentScrollController(initialItem: _hour12 - 1);
    _minuteController = FixedExtentScrollController(initialItem: _minute);
  }

  void _syncFrom24Hour(int hour24, int minute) {
    _isPm = hour24 >= 12;
    final mod = hour24 % 12;
    _hour12 = mod == 0 ? 12 : mod;
    _minute = minute;
  }

  int get _selectedHour24 {
    if (_isPm) {
      return _hour12 == 12 ? 12 : _hour12 + 12;
    }
    return _hour12 == 12 ? 0 : _hour12;
  }

  @override
  void dispose() {
    _hourController.dispose();
    _minuteController.dispose();
    super.dispose();
  }

  void _applyPreset(int hour24, int minute) {
    setState(() {
      _syncFrom24Hour(hour24, minute);
    });
    _hourController.animateToItem(
      _hour12 - 1,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
    );
    _minuteController.animateToItem(
      _minute,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final custom = theme.extension<AppThemeExtension>();
    final hourStr = _hour12.toString().padLeft(2, '0');
    final minStr = _minute.toString().padLeft(2, '0');

    Widget periodPill(String label, bool pmValue) {
      final selected = _isPm == pmValue;
      return InkWell(
        onTap: () => setState(() => _isPm = pmValue),
        borderRadius: BorderRadius.circular(10),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.secondaryGreen
                : (custom?.cardBackgroundColor ?? Colors.transparent),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected
                  ? AppColors.secondaryGreen
                  : (custom?.cardBorderColor ?? Colors.grey),
              width: 0.8,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: selected ? Colors.white : theme.textTheme.bodyMedium?.color,
            ),
          ),
        ),
      );
    }

    return CommonDialog(
      title: widget.title,
      width: 340,
      cancelText: 'Cancel',
      primaryActionText: 'Apply',
      onPrimaryAction: () => Navigator.of(context).pop(
        TimeOfDay(hour: _selectedHour24, minute: _minute),
      ),
      body: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: custom?.chipBackgroundColor,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: custom?.cardBorderColor ?? Colors.grey,
                width: 0.7,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '$hourStr : $minStr',
                  style: theme.textTheme.displayMedium?.copyWith(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    letterSpacing: 1.0,
                  ),
                ),
                const SizedBox(width: 14),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    periodPill('AM', false),
                    const SizedBox(height: 6),
                    periodPill('PM', true),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 156,
            child: Stack(
              alignment: Alignment.center,
              children: [
                IgnorePointer(
                  child: Container(
                    height: 44,
                    margin: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: AppColors.secondaryGreen.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppColors.secondaryGreen.withValues(alpha: 0.45),
                        width: 0.9,
                      ),
                    ),
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: 82,
                      child: ListWheelScrollView.useDelegate(
                        controller: _hourController,
                        itemExtent: 42,
                        diameterRatio: 1.5,
                        useMagnifier: true,
                        magnification: 1.12,
                        overAndUnderCenterOpacity: 0.4,
                        physics: const FixedExtentScrollPhysics(),
                        onSelectedItemChanged: (idx) {
                          final h = ((idx % 12) + 12) % 12 + 1;
                          if (h != _hour12) setState(() => _hour12 = h);
                        },
                        childDelegate: ListWheelChildLoopingListDelegate(
                          children: List.generate(12, (i) {
                            final h = i + 1;
                            final isSel = h == _hour12;
                            return Center(
                              child: Text(
                                h.toString().padLeft(2, '0'),
                                style: theme.textTheme.titleLarge?.copyWith(
                                  fontWeight:
                                      isSel ? FontWeight.w800 : FontWeight.w500,
                                  color: isSel
                                      ? AppColors.secondaryGreen
                                      : theme.textTheme.bodyMedium?.color,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            );
                          }),
                        ),
                      ),
                    ),
                    Text(
                      ':',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: AppColors.secondaryGreen,
                      ),
                    ),
                    SizedBox(
                      width: 82,
                      child: ListWheelScrollView.useDelegate(
                        controller: _minuteController,
                        itemExtent: 42,
                        diameterRatio: 1.5,
                        useMagnifier: true,
                        magnification: 1.12,
                        overAndUnderCenterOpacity: 0.4,
                        physics: const FixedExtentScrollPhysics(),
                        onSelectedItemChanged: (idx) {
                          final m = ((idx % 60) + 60) % 60;
                          if (m != _minute) setState(() => _minute = m);
                        },
                        childDelegate: ListWheelChildLoopingListDelegate(
                          children: List.generate(60, (m) {
                            final isSel = m == _minute;
                            return Center(
                              child: Text(
                                m.toString().padLeft(2, '0'),
                                style: theme.textTheme.titleLarge?.copyWith(
                                  fontWeight:
                                      isSel ? FontWeight.w800 : FontWeight.w500,
                                  color: isSel
                                      ? AppColors.secondaryGreen
                                      : theme.textTheme.bodyMedium?.color,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            );
                          }),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            alignment: WrapAlignment.center,
            children: _presets.map((p) {
              final active =
                  _selectedHour24 == p.hour24 && _minute == p.minute;
              return ActionChip(
                label: Text(
                  p.label,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: active ? Colors.white : null,
                  ),
                ),
                backgroundColor: active
                    ? AppColors.secondaryGreen
                    : custom?.chipBackgroundColor,
                side: BorderSide(
                  color: active
                      ? AppColors.secondaryGreen
                      : (custom?.cardBorderColor ?? Colors.grey),
                  width: 0.7,
                ),
                padding: const EdgeInsets.symmetric(horizontal: 4),
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                onPressed: () => _applyPreset(p.hour24, p.minute),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}


import 'package:feather_icons/feather_icons.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:mac_track/config/constants.dart';
import 'package:mac_track/models/reminder_item.dart';
import 'package:mac_track/services/app_data_provider.dart';
import 'package:mac_track/ui/components/toast.dart';
import 'package:mac_track/ui/dialogues/reminders_list_dialog.dart';
import 'package:mac_track/ui/theme.dart';
import 'package:mac_track/ui/widgets/app_dropdown_field.dart';
import 'package:mac_track/ui/widgets/calendar_range_picker_dialog.dart';
import 'package:mac_track/ui/widgets/common_dialog.dart';
import 'package:mac_track/ui/widgets/modern_time_picker_dialog.dart';
import 'package:mac_track/utils/reminders.dart';
import 'package:provider/provider.dart';

class SetReminderDialog extends StatefulWidget {
  final String documentId;
  final String reminderName;
  final ReminderItem? existingReminder;

  const SetReminderDialog({
    super.key,
    required this.documentId,
    required this.reminderName,
    this.existingReminder,
  });

  @override
  SetReminderDialogState createState() => SetReminderDialogState();
}

class SetReminderDialogState extends State<SetReminderDialog> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _titleController;
  late TextEditingController _intervalController;
  late TimeOfDay _time;
  late DateTime _startDate;
  DateTime? _expiresAt;
  late String _selectedFrequency;
  bool _hasExpiry = false;
  bool _isSaving = false;
  bool _initialized = false;
  ReminderItem? _resolvedExisting;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;

    final appData = context.read<AppDataProvider>();
    final e = widget.existingReminder ??
        appData.reminderForExpense(widget.documentId);
    _resolvedExisting = e;
    final now = DateTime.now();

    _titleController = TextEditingController(
      text: e?.title ?? widget.reminderName,
    );
    _intervalController = TextEditingController(
      text: (e?.customIntervalDays ?? 3).toString(),
    );
    _selectedFrequency = e?.frequency ?? AppConstants.reminderOnce;
    _time = e != null
        ? TimeOfDay(hour: e.hour, minute: e.minute)
        : TimeOfDay(hour: now.hour, minute: (now.minute + 5) % 60);
    _startDate = e?.startDate ?? now;
    _expiresAt = e?.expiresAt;
    _hasExpiry = e?.expiresAt != null;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _intervalController.dispose();
    super.dispose();
  }

  Future<void> _pickTime() async {
    final picked = await showDialog<TimeOfDay>(
      context: context,
      builder: (_) => ModernTimePickerDialog(initialTime: _time),
    );
    if (picked != null && mounted) {
      setState(() => _time = picked);
    }
  }

  Future<void> _pickStartDate() async {
    final picked = await showDialog<DateTime>(
      context: context,
      builder: (_) => CalendarDatePickerDialog(
        title: 'Start Date',
        initialDate: _startDate,
        firstDate: DateTime(2000, 1, 1),
        lastDate: DateTime(2050, 12, 31),
      ),
    );
    if (picked != null && mounted) {
      setState(() => _startDate = picked);
    }
  }

  Future<void> _pickExpiryDate() async {
    final initial = _expiresAt ?? _startDate.add(const Duration(days: 30));
    final picked = await showDialog<DateTime>(
      context: context,
      builder: (_) => CalendarDatePickerDialog(
        title: 'Expiry Date',
        initialDate: initial.isBefore(_startDate) ? _startDate : initial,
        firstDate: DateTime(2000, 1, 1),
        lastDate: DateTime(2050, 12, 31),
      ),
    );
    if (picked != null && mounted) {
      setState(() {
        _expiresAt = picked;
        _hasExpiry = true;
      });
    }
  }

  Future<void> _saveReminder() async {
    if (_isSaving) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final intervalDays = int.tryParse(_intervalController.text.trim()) ?? 3;
    final now = DateTime.now();
    final e = _resolvedExisting;

    var effectiveStart = DateTime(
      _startDate.year,
      _startDate.month,
      _startDate.day,
      _time.hour,
      _time.minute,
    );

    if (_selectedFrequency == AppConstants.reminderOnce &&
        !effectiveStart.isAfter(now)) {
      effectiveStart = effectiveStart.add(const Duration(days: 1));
    }

    final resolvedExpenseId = e?.expenseId ??
        (widget.documentId.startsWith('rem_') ? null : widget.documentId);

    final reminder = ReminderItem(
      id: e?.id ?? widget.documentId,
      title: _titleController.text.trim(),
      expenseId: resolvedExpenseId,
      frequency: _selectedFrequency,
      customIntervalDays: intervalDays.clamp(1, 365),
      hour: _time.hour,
      minute: _time.minute,
      startDate: effectiveStart,
      expiresAt: _hasExpiry ? (_expiresAt ?? _startDate.add(const Duration(days: 30))) : null,
      isActive: true,
      createdAt: e?.createdAt ?? now,
      updatedAt: now,
    );

    if (reminder.isExpiredAt(now)) {
      showToast('Expiry date has already passed.', isSuccess: false);
      return;
    }

    setState(() => _isSaving = true);
    try {
      await context.read<AppDataProvider>().saveReminder(reminder);
      if (!mounted) return;
      showToast('Reminder scheduled');
      Navigator.pop(context);
    } catch (err) {
      showToast('Failed to schedule reminder', isSuccess: false);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final custom = theme.extension<AppThemeExtension>();
    final appData = context.watch<AppDataProvider>();
    final existing = _resolvedExisting;
    final isCustom = _selectedFrequency == AppConstants.reminderCustom;
    final showExpiryOption = _selectedFrequency != AppConstants.reminderOnce;
    final now = DateTime.now();

    return CommonDialog(
      title: existing != null ? 'Edit Reminder' : 'Set Reminder',
      showCloseButton: true,
      cancelText: 'Cancel',
      primaryActionText: _isSaving ? 'Saving...' : 'Save Reminder',
      onPrimaryAction: _isSaving ? null : _saveReminder,
      body: SingleChildScrollView(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (existing != null) ...[
                Builder(
                  builder: (_) {
                    final nextFire = existing.nextFireTime(now);
                    final expired = existing.isExpiredAt(now);
                    final savedTime = DateFormat('hh:mm a').format(
                      DateTime(2026, 1, 1, existing.hour, existing.minute),
                    );
                    final statusLabel = expired
                        ? 'Expired • $savedTime (${existing.frequency})'
                        : nextFire != null
                            ? '${existing.frequency} • $savedTime • Next ${DateFormat('dd MMM').format(nextFire)}'
                            : '${existing.frequency} • $savedTime • Paused';
                    return Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: (expired
                                ? AppColors.danger
                                : AppColors.secondaryGreen)
                            .withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: (expired
                                  ? AppColors.danger
                                  : AppColors.secondaryGreen)
                              .withValues(alpha: 0.4),
                          width: 0.7,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            expired ? FeatherIcons.bellOff : FeatherIcons.bell,
                            size: 18,
                            color: expired
                                ? AppColors.danger
                                : AppColors.secondaryGreen,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  existing.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  statusLabel,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: expired
                                        ? AppColors.danger
                                        : AppColors.secondaryGreen,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ],
              TextFormField(
                controller: _titleController,
                maxLength: 40,
                decoration: const InputDecoration(
                  labelText: 'Reminder Title',
                  counterText: '',
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Enter a reminder title'
                    : null,
              ),
              const SizedBox(height: 12),
              AppDropdownField<String>(
                label: 'Frequency',
                value: _selectedFrequency,
                items: reminderRepetitions
                    .map((f) => AppDropdownItem<String>(value: f, label: f))
                    .toList(),
                onChanged: (val) => setState(() => _selectedFrequency = val),
              ),
              if (isCustom) ...[
                const SizedBox(height: 12),
                TextFormField(
                  controller: _intervalController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Repeat Every (Days)',
                    hintText: 'e.g. 3',
                    suffixText: 'days',
                  ),
                  validator: (v) {
                    if (!isCustom) return null;
                    final n = int.tryParse((v ?? '').trim());
                    if (n == null || n < 1 || n > 365) {
                      return 'Enter 1 to 365 days';
                    }
                    return null;
                  },
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickStartDate,
                      icon: const Icon(FeatherIcons.calendar, size: 16),
                      label: Text(
                        DateFormat('dd MMM yyyy').format(_startDate),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickTime,
                      icon: const Icon(FeatherIcons.clock, size: 16),
                      label: Text(_time.format(context)),
                    ),
                  ),
                ],
              ),
              if (showExpiryOption) ...[
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  activeThumbColor: AppColors.secondaryGreen,
                  title: Text(
                    'Set Expiry Date',
                    style: theme.textTheme.bodyMedium
                        ?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    _hasExpiry && _expiresAt != null
                        ? 'Turns off automatically after ${DateFormat('dd MMM yyyy').format(_expiresAt!)}'
                        : 'Optional auto turn-off date',
                    style: theme.textTheme.bodySmall,
                  ),
                  value: _hasExpiry,
                  onChanged: (val) {
                    setState(() {
                      _hasExpiry = val;
                      if (val && _expiresAt == null) {
                        _expiresAt = _startDate.add(const Duration(days: 30));
                      }
                    });
                  },
                ),
                if (_hasExpiry)
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _pickExpiryDate,
                      icon: const Icon(FeatherIcons.calendar, size: 16),
                      label: Text(
                        'Expires: ${DateFormat('dd MMM yyyy').format(_expiresAt ?? _startDate.add(const Duration(days: 30)))}',
                      ),
                    ),
                  ),
              ],
              const SizedBox(height: 8),
              if (existing == null)
                TextButton.icon(
                  onPressed: () {
                    Navigator.pop(context);
                    showDialog(
                      context: context,
                      builder: (_) => const RemindersListDialog(),
                    );
                  },
                  icon: const Icon(
                    FeatherIcons.bell,
                    size: 16,
                  ),
                  label: Text(
                    'All Reminders (${appData.activeRemindersCount})',
                  ),
                )
              else
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '1 reminder linked to this item',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: custom?.mutedTextColor,
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () {
                        showDialog(
                          context: context,
                          builder: (ctx) => CommonDialog(
                            title: 'Remove Reminder',
                            isDestructive: true,
                            primaryActionText: 'Remove',
                            cancelText: 'Cancel',
                            body: Text(
                              'Remove reminder "${existing.title}" from this item?',
                              style: theme.textTheme.bodyLarge,
                            ),
                            onPrimaryAction: () async {
                              final dialogNav = Navigator.of(ctx);
                              final outerNav = Navigator.of(context);
                              dialogNav.pop();
                              await appData.deleteReminderItem(existing.id);
                              showToast('Reminder removed');
                              if (mounted) outerNav.pop();
                            },
                          ),
                        );
                      },
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.danger,
                      ),
                      icon: const Icon(FeatherIcons.trash2, size: 16),
                      label: const Text('Remove'),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

import 'dart:io';

import 'package:feather_icons/feather_icons.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:mac_track/config/constants.dart';
import 'package:mac_track/models/reminder_item.dart';
import 'package:mac_track/services/app_data_provider.dart';
import 'package:mac_track/ui/components/set_reminder.dart';
import 'package:mac_track/ui/components/toast.dart';
import 'package:mac_track/ui/theme.dart';
import 'package:mac_track/ui/widgets/common_dialog.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';

class RemindersListDialog extends StatefulWidget {
  const RemindersListDialog({super.key});

  @override
  State<RemindersListDialog> createState() => _RemindersListDialogState();
}

class _RemindersListDialogState extends State<RemindersListDialog> {
  bool _batteryUnrestricted = true;

  @override
  void initState() {
    super.initState();
    _checkBatteryOptimization();
  }

  Future<void> _checkBatteryOptimization() async {
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      final status = await Permission.ignoreBatteryOptimizations.status;
      if (mounted) {
        setState(() => _batteryUnrestricted = status.isGranted);
      }
    } catch (_) {}
  }

  Future<void> _requestUnrestrictedBattery() async {
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      final res = await Permission.ignoreBatteryOptimizations.request();
      if (mounted) {
        setState(() => _batteryUnrestricted = res.isGranted);
      }
      if (res.isGranted) {
        showToast('Background reminders enabled for low-power mode');
      }
    } catch (_) {}
  }

  String _formatSchedule(ReminderItem r) {
    final t = DateFormat('hh:mm a')
        .format(DateTime(2026, 1, 1, r.hour, r.minute));
    if (r.frequency == AppConstants.reminderCustom) {
      return 'Every ${r.customIntervalDays} day${r.customIntervalDays == 1 ? '' : 's'} • $t';
    }
    return '${r.frequency} • $t';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final custom = theme.extension<AppThemeExtension>();
    final appData = context.watch<AppDataProvider>();
    final reminders = appData.reminders;
    final now = DateTime.now();

    return CommonDialog(
      title: 'Reminders',
      cancelText: 'Close',
      primaryActionText: '+ New Reminder',
      onPrimaryAction: () {
        showDialog(
          context: context,
          builder: (_) => SetReminderDialog(
            documentId: 'rem_${DateTime.now().microsecondsSinceEpoch}',
            reminderName: 'Bill Reminder',
          ),
        );
      },
      body: SizedBox(
        width: double.maxFinite,
        height: 360,
        child: Column(
          children: [
            if (!kIsWeb && Platform.isAndroid && !_batteryUnrestricted)
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.amber.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppColors.amber.withValues(alpha: 0.4),
                    width: 0.7,
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(FeatherIcons.batteryCharging,
                        size: 18, color: AppColors.amber),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Allow background run for low-power mode alerts.',
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                    TextButton(
                      onPressed: _requestUnrestrictedBattery,
                      child: const Text('Allow'),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: reminders.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            FeatherIcons.bell,
                            size: 42,
                            color: AppColors.secondaryGreen,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'No reminders configured',
                            style: theme.textTheme.titleLarge,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Swipe left on any transaction or tap + New Reminder.',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    )
                  : ListView.separated(
                      itemCount: reminders.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (context, idx) {
                        final r = reminders[idx];
                        final expired = r.isExpiredAt(now);
                        final nextFire = r.nextFireTime(now);

                        return Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: custom?.chipBackgroundColor,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: (r.isActive && !expired)
                                  ? AppColors.secondaryGreen.withValues(alpha: 0.5)
                                  : (custom?.cardBorderColor ?? Colors.grey),
                              width: 0.7,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          r.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.textTheme.bodyLarge
                                              ?.copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          _formatSchedule(r),
                                          style: theme.textTheme.bodySmall,
                                        ),
                                      ],
                                    ),
                                  ),
                                  Switch(
                                    value: r.isActive && !expired,
                                    activeThumbColor: AppColors.secondaryGreen,
                                    onChanged: expired
                                        ? null
                                        : (val) async {
                                            await appData.toggleReminder(r, val);
                                            showToast(
                                              val
                                                  ? 'Reminder activated'
                                                  : 'Reminder turned off',
                                            );
                                          },
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      expired
                                          ? 'Expired • Turned off'
                                          : nextFire != null
                                              ? 'Next: ${DateFormat('dd MMM, hh:mm a').format(nextFire)}'
                                              : 'Paused',
                                      style: theme.textTheme.bodySmall?.copyWith(
                                        color: expired
                                            ? AppColors.danger
                                            : (r.isActive
                                                ? AppColors.secondaryGreen
                                                : custom?.mutedTextColor),
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  if (r.expiresAt != null && !expired)
                                    Text(
                                      'Exp: ${DateFormat('dd MMM').format(r.expiresAt!)}',
                                      style: theme.textTheme.bodySmall,
                                    ),
                                  IconButton(
                                    icon: const Icon(FeatherIcons.edit2,
                                        size: 18),
                                    visualDensity: VisualDensity.compact,
                                    onPressed: () {
                                      showDialog(
                                        context: context,
                                        builder: (_) => SetReminderDialog(
                                          documentId: r.id,
                                          reminderName: r.title,
                                          existingReminder: r,
                                        ),
                                      );
                                    },
                                  ),
                                  IconButton(
                                    icon: const Icon(
                                      FeatherIcons.trash2,
                                      size: 18,
                                      color: AppColors.danger,
                                    ),
                                    visualDensity: VisualDensity.compact,
                                    onPressed: () {
                                      showDialog(
                                        context: context,
                                        builder: (ctx) => CommonDialog(
                                          title: 'Delete Reminder',
                                          isDestructive: true,
                                          primaryActionText: 'Delete',
                                          cancelText: 'Cancel',
                                          body: Text(
                                            'Delete reminder "${r.title}"?',
                                            style: theme.textTheme.bodyLarge,
                                          ),
                                          onPrimaryAction: () async {
                                            Navigator.of(ctx).pop();
                                            await appData.deleteReminderItem(r.id);
                                            showToast('Reminder deleted');
                                          },
                                        ),
                                      );
                                    },
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}


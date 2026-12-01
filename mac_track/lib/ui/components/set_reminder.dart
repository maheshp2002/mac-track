import 'package:day_night_time_picker/lib/constants.dart';
import 'package:day_night_time_picker/lib/daynight_timepicker.dart';
import 'package:day_night_time_picker/lib/state/time.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:mac_track/ui/components/theme_manager.dart';
import 'package:mac_track/ui/components/toast.dart';
import 'package:mac_track/config/constants.dart';
import 'package:mac_track/services/flutter_local_notification_plugin.dart';
import 'package:mac_track/ui/theme.dart';
import 'package:mac_track/ui/widgets/common_dialog.dart';
import 'package:mac_track/utils/reminders.dart';
import 'package:provider/provider.dart';
import 'package:android_intent_plus/android_intent.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SetReminderDialog extends StatefulWidget {
  final String documentId;
  final String reminderName;
  const SetReminderDialog({
    super.key,
    required this.documentId,
    required this.reminderName,
  });

  @override
  SetReminderDialogState createState() => SetReminderDialogState();
}

class SetReminderDialogState extends State<SetReminderDialog> {
  Time _time = Time(hour: 11, minute: 30, second: 0);
  String _selectedReminderType = AppConstants.reminderOnce;
  final _formKey = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _time = Time(hour: now.hour, minute: now.minute, second: 0);
  }

  void onTimeChanged(Time newTime) {
    setState(() {
      _time = newTime;
    });
  }

  Future<void> _setReminder() async {
    await checkAndRequestExactAlarm();
    try {
      final reminder = await Reminders.setReminder(
        documentId: widget.documentId,
        time: _time,
        type: _selectedReminderType,
        reminderName: widget.reminderName,
      );
      if (!mounted) return;
      if (reminder) {
        showToast('Reminder set successfully', isSuccess: true);
        Navigator.pop(context);
      } else {
        showToast('Failed to set reminder', isSuccess: false);
      }
    } catch (e) {
      showToast('Error: $e', isSuccess: false);
    }
  }

  Future<void> checkAndRequestExactAlarm() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final hasAsked = prefs.getBool('exact_alarm_requested') ?? false;

      final androidInfo = await DeviceInfoPlugin().androidInfo;
      if (androidInfo.version.sdkInt >= 31 && !hasAsked) {
        const intent = AndroidIntent(
          action: 'android.settings.REQUEST_SCHEDULE_EXACT_ALARM',
        );
        await intent.launch();
        await prefs.setBool('exact_alarm_requested', true);
      }
    } catch (_) {
      // Non-Android platforms skip exact alarm intent safely
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeManager = Provider.of<ThemeManager>(context);
    final themeMode = themeManager.themeMode;
    final theme = Theme.of(context);

    return CommonDialog(
      title: 'Manage Reminder',
      showCloseButton: true,
      body: SingleChildScrollView(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                dropdownColor: theme.dialogTheme.backgroundColor,
                icon: Icon(
                  FontAwesomeIcons.repeat,
                  size: 16,
                  color: theme.iconTheme.color,
                ),
                initialValue: _selectedReminderType,
                items: reminderRepetitions.map((String value) {
                  return DropdownMenuItem<String>(
                    value: value,
                    child: Text(value, style: theme.textTheme.bodyLarge),
                  );
                }).toList(),
                onChanged: (selectedName) {
                  if (selectedName == null) return;
                  setState(() => _selectedReminderType = selectedName);
                },
                decoration: InputDecoration(
                  labelText: 'Reminder Frequency',
                  labelStyle: theme.textTheme.labelSmall,
                  border: const OutlineInputBorder(),
                  focusedBorder: const OutlineInputBorder(
                    borderSide: BorderSide(color: AppColors.secondaryGreen),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  side: BorderSide(
                    color: themeMode == ThemeMode.dark
                        ? AppColors.white70
                        : Colors.black38,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: () {
                  Navigator.of(context).push(
                    showPicker(
                      context: context,
                      value: _time,
                      onChange: onTimeChanged,
                      backgroundColor: theme.scaffoldBackgroundColor,
                      showSecondSelector: false,
                      minuteInterval: TimePickerInterval.FIVE,
                    ),
                  );
                },
                icon: const Icon(Icons.access_time_rounded, size: 18),
                label: Text(
                  '${_time.hour.toString().padLeft(2, '0')}:${_time.minute.toString().padLeft(2, '0')}',
                  style: theme.textTheme.bodyLarge,
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _setReminder,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.secondaryGreen,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Save Reminder'),
                ),
              ),
              const SizedBox(height: 6),
              TextButton(
                onPressed: () async {
                  final nav = Navigator.of(context);
                  await Reminders.cancelReminder(widget.documentId);
                  showToast("Reminder cancelled");
                  if (mounted) nav.pop();
                },
                child: const Text(
                  "Cancel Reminder",
                  style: TextStyle(color: AppColors.danger),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

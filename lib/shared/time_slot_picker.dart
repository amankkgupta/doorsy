import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

Future<DateTime?> showTimeSlotPicker(
  BuildContext context, {
  DateTime? selectedTimeSlot,
}) async {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final initialDate =
      selectedTimeSlot == null || selectedTimeSlot.isBefore(today)
      ? today
      : DateTime(
          selectedTimeSlot.year,
          selectedTimeSlot.month,
          selectedTimeSlot.day,
        );

  final pickedDate = await showDatePicker(
    context: context,
    initialDate: initialDate,
    firstDate: today,
    lastDate: today.add(const Duration(days: 365)),
  );

  if (pickedDate == null || !context.mounted) {
    return null;
  }

  var initialTime = selectedTimeSlot ?? now;
  final roundedMinute = (initialTime.minute / 15).round() * 15;
  if (roundedMinute == 60) {
    initialTime = DateTime(
      initialTime.year,
      initialTime.month,
      initialTime.day,
      initialTime.hour + 1,
    );
  } else {
    initialTime = DateTime(
      initialTime.year,
      initialTime.month,
      initialTime.day,
      initialTime.hour,
      roundedMinute,
    );
  }

  var tempTime = TimeOfDay.fromDateTime(initialTime);
  final pickedTime = await showModalBottomSheet<TimeOfDay>(
    context: context,
    builder: (builderContext) {
      return Container(
        height: 300,
        color: Colors.white,
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextButton(
                  child: const Text('Cancel'),
                  onPressed: () => Navigator.of(builderContext).pop(),
                ),
                TextButton(
                  child: const Text('Done'),
                  onPressed: () => Navigator.of(builderContext).pop(tempTime),
                ),
              ],
            ),
            Expanded(
              child: CupertinoDatePicker(
                mode: CupertinoDatePickerMode.time,
                minuteInterval: 15,
                initialDateTime: initialTime,
                onDateTimeChanged: (newDateTime) {
                  tempTime = TimeOfDay.fromDateTime(newDateTime);
                },
              ),
            ),
          ],
        ),
      );
    },
  );

  if (pickedTime == null) {
    return null;
  }

  return DateTime(
    pickedDate.year,
    pickedDate.month,
    pickedDate.day,
    pickedTime.hour,
    pickedTime.minute,
  );
}

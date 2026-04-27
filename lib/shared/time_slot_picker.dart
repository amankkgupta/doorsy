import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:doorsy/shared/time_slot_config.dart';

Future<DateTime?> showTimeSlotPicker(
  BuildContext context, {
  DateTime? selectedTimeSlot,
}) async {
  final configuredRange = await TimeSlotConfig.fetchRange();
  if (!context.mounted) {
    return null;
  }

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

  final availableSlots = _buildAvailableSlots(
    pickedDate: pickedDate,
    now: now,
    configuredRange: configuredRange,
  );
  if (availableSlots.isEmpty) {
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      const SnackBar(
        content: Text(
          'No time slots are available for the selected date. Please pick another date.',
        ),
      ),
    );
    return null;
  }

  final initialIndex = _resolveInitialIndex(
    availableSlots,
    selectedTimeSlot,
    pickedDate,
  );
  var selectedIndex = initialIndex;
  final pickedTimeSlot = await showModalBottomSheet<DateTime>(
    context: context,
    enableDrag: false,
    builder: (builderContext) {
      final materialLocalizations = MaterialLocalizations.of(builderContext);

      return Container(
        height: 340,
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
                  onPressed: () => Navigator.of(
                    builderContext,
                  ).pop(availableSlots[selectedIndex]),
                ),
              ],
            ),
            if (configuredRange.isConfigured &&
                (configuredRange.rawValue?.isNotEmpty ?? false))
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  'Available between ${configuredRange.rawValue}',
                  style: const TextStyle(color: Colors.black54, fontSize: 13),
                  textAlign: TextAlign.center,
                ),
              ),
            Expanded(
              child: CupertinoPicker(
                scrollController: FixedExtentScrollController(
                  initialItem: initialIndex,
                ),
                itemExtent: 44,
                onSelectedItemChanged: (index) {
                  selectedIndex = index;
                },
                children: availableSlots
                    .map((slot) {
                      return Center(
                        child: Text(
                          materialLocalizations.formatTimeOfDay(
                            TimeOfDay.fromDateTime(slot),
                          ),
                        ),
                      );
                    })
                    .toList(growable: false),
              ),
            ),
          ],
        ),
      );
    },
  );

  if (pickedTimeSlot == null) {
    return null;
  }

  return pickedTimeSlot;
}

List<DateTime> _buildAvailableSlots({
  required DateTime pickedDate,
  required DateTime now,
  required TimeSlotRange configuredRange,
}) {
  final startMinutes = configuredRange.startTime == null
      ? 0
      : _toMinutes(configuredRange.startTime!);
  final endMinutes = configuredRange.endTime == null
      ? (23 * 60) + 45
      : _toMinutes(configuredRange.endTime!);

  var effectiveStartMinutes = startMinutes;
  final pickedDay = DateTime(pickedDate.year, pickedDate.month, pickedDate.day);
  final today = DateTime(now.year, now.month, now.day);
  if (pickedDay == today) {
    final nowRounded = _roundUpToQuarter(now);
    effectiveStartMinutes = effectiveStartMinutes > nowRounded
        ? effectiveStartMinutes
        : nowRounded;
  }

  if (effectiveStartMinutes > endMinutes) {
    return const [];
  }

  final slots = <DateTime>[];
  for (var minute = effectiveStartMinutes; minute <= endMinutes; minute += 15) {
    slots.add(
      DateTime(
        pickedDate.year,
        pickedDate.month,
        pickedDate.day,
        minute ~/ 60,
        minute % 60,
      ),
    );
  }
  return slots;
}

int _resolveInitialIndex(
  List<DateTime> availableSlots,
  DateTime? selectedTimeSlot,
  DateTime pickedDate,
) {
  if (selectedTimeSlot == null) {
    return 0;
  }

  final selectedDay = DateTime(
    selectedTimeSlot.year,
    selectedTimeSlot.month,
    selectedTimeSlot.day,
  );
  final pickedDay = DateTime(pickedDate.year, pickedDate.month, pickedDate.day);
  if (selectedDay != pickedDay) {
    return 0;
  }

  final selectedMinutes = _roundToNearestQuarter(
    selectedTimeSlot.hour * 60 + selectedTimeSlot.minute,
  );

  for (var index = 0; index < availableSlots.length; index++) {
    final slotMinutes = _toMinutes(
      TimeOfDay.fromDateTime(availableSlots[index]),
    );
    if (slotMinutes >= selectedMinutes) {
      return index;
    }
  }

  return availableSlots.length - 1;
}

int _toMinutes(TimeOfDay time) => time.hour * 60 + time.minute;

int _roundUpToQuarter(DateTime dateTime) {
  final totalMinutes = dateTime.hour * 60 + dateTime.minute;
  final remainder = totalMinutes % 15;
  if (remainder == 0) {
    return totalMinutes;
  }

  return totalMinutes + (15 - remainder);
}

int _roundToNearestQuarter(int minutes) {
  final remainder = minutes % 15;
  if (remainder < 8) {
    return minutes - remainder;
  }
  return minutes + (15 - remainder);
}

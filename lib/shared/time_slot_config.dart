import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:doorsy/app_logger.dart';

class TimeSlotRange {
  const TimeSlotRange({this.startTime, this.endTime, this.rawValue});

  final TimeOfDay? startTime;
  final TimeOfDay? endTime;
  final String? rawValue;

  bool get isConfigured => startTime != null && endTime != null;
}

class TimeSlotConfig {
  TimeSlotConfig._();

  static const _preferredFlags = {
    'time_slot',
    'time_range',
    'time_slot_range',
    'time_range_slot',
  };

  static Future<TimeSlotRange> fetchRange() async {
    try {
      final response = await Supabase.instance.client
          .from('flags')
          .select('flag, flag_value');

      final rows = List<Map<String, dynamic>>.from(response);
      String? fallbackValue;

      for (final row in rows) {
        final key = (row['flag'] ?? '').toString().trim().toLowerCase();
        final value = row['flag_value']?.toString().trim();
        if (key.isEmpty || value == null || value.isEmpty) {
          continue;
        }

        if (_preferredFlags.contains(key)) {
          return _parseRange(value);
        }

        if (fallbackValue == null &&
            key.contains('time') &&
            key.contains('range')) {
          fallbackValue = value;
        }
      }

      if (fallbackValue != null) {
        return _parseRange(fallbackValue);
      }
    } catch (error) {
      AppLogger.log('Time slot range flag load failed: $error');
    }

    return const TimeSlotRange();
  }

  static TimeSlotRange _parseRange(String rawValue) {
    final parts = rawValue.split('-');
    if (parts.length != 2) {
      AppLogger.log('Invalid time slot range flag: $rawValue');
      return const TimeSlotRange();
    }

    final startTime = _parseSingleTime(parts[0]);
    final endTime = _parseSingleTime(parts[1]);
    if (startTime == null || endTime == null) {
      AppLogger.log('Unable to parse time slot range flag: $rawValue');
      return const TimeSlotRange();
    }

    final startMinutes = _toMinutes(startTime);
    final endMinutes = _toMinutes(endTime);
    if (endMinutes < startMinutes) {
      AppLogger.log('Time slot range ends before it starts: $rawValue');
      return const TimeSlotRange();
    }

    return TimeSlotRange(
      startTime: startTime,
      endTime: endTime,
      rawValue: rawValue,
    );
  }

  static TimeOfDay? _parseSingleTime(String rawValue) {
    final value = rawValue.trim().toLowerCase();
    final match = RegExp(
      r'^(\d{1,2})(?::(\d{2}))?\s*([ap]m)?$',
      caseSensitive: false,
    ).firstMatch(value);
    if (match == null) {
      return null;
    }

    final hourValue = int.tryParse(match.group(1) ?? '');
    final minuteValue = int.tryParse(match.group(2) ?? '0');
    final period = match.group(3)?.toLowerCase();
    if (hourValue == null ||
        minuteValue == null ||
        minuteValue < 0 ||
        minuteValue > 59) {
      return null;
    }

    if (period == null) {
      if (hourValue < 0 || hourValue > 23) {
        return null;
      }
      return TimeOfDay(hour: hourValue, minute: minuteValue);
    }

    if (hourValue < 1 || hourValue > 12) {
      return null;
    }

    var normalizedHour = hourValue % 12;
    if (period == 'pm') {
      normalizedHour += 12;
    }

    return TimeOfDay(hour: normalizedHour, minute: minuteValue);
  }

  static int _toMinutes(TimeOfDay time) => time.hour * 60 + time.minute;
}

import 'package:flutter/material.dart';

/// 'HH:mm' helpers for routine task times (spec §31).
abstract final class DiaryTimeFormat {
  /// TimeOfDay → '19:30'
  static String format(TimeOfDay time) =>
      '${time.hour.toString().padLeft(2, '0')}:'
      '${time.minute.toString().padLeft(2, '0')}';

  /// '19:30' → TimeOfDay (null when invalid).
  static TimeOfDay? parse(String? hhmm) {
    if (hhmm == null) return null;
    final parts = hhmm.split(':');
    if (parts.length != 2) return null;
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null || minute == null) return null;
    if (hour < 0 || hour > 23 || minute < 0 || minute > 59) return null;
    return TimeOfDay(hour: hour, minute: minute);
  }

  /// '19:30' → '7:30 PM' (display).
  static String? display(String? hhmm) {
    final time = parse(hhmm);
    if (time == null) return null;
    final period = time.hour < 12 ? 'AM' : 'PM';
    final hour12 = time.hour % 12 == 0 ? 12 : time.hour % 12;
    return '$hour12:'
        '${time.minute.toString().padLeft(2, '0')} $period';
  }
}

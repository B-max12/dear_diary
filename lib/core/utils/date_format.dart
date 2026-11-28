/// Lightweight English date formatting (no intl dependency).
abstract final class DiaryDateFormat {
  static const List<String> _months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  static const List<String> _monthsShort = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  /// "24 Aug 2026"
  static String shortDate(DateTime date) =>
      '${date.day} ${_monthsShort[date.month - 1]} ${date.year}';

  /// "Aug"
  static String monthOnly(DateTime date) => _monthsShort[date.month - 1];


  /// "24 Aug 2026, 8:05 AM"
  static String friendly(DateTime date) =>
      '${shortDate(date)}, ${time(date)}';


  /// DateTime.weekday: 1 = Monday … 7 = Sunday.
  static const List<String> _weekdays = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  /// "Monday, 24 August 2026"
  static String longDate(DateTime date) =>
      '${_weekdays[date.weekday - 1]}, ${date.day} '
      '${_months[date.month - 1]} ${date.year}';

  /// "8:05 AM"
  static String time(DateTime date) {
    final hour12 = date.hour % 12 == 0 ? 12 : date.hour % 12;
    final period = date.hour < 12 ? 'AM' : 'PM';
    final minute = date.minute.toString().padLeft(2, '0');
    return '$hour12:$minute $period';
  }

  /// "August 2026"
  static String monthYear(DateTime date) =>
      '${_months[date.month - 1]} ${date.year}';

  static String greeting(DateTime now) {
    if (now.hour < 12) return 'Good Morning';
    if (now.hour < 17) return 'Good Afternoon';
    return 'Good Evening';
  }

  /// "Mon, 24 Aug 2026"
  static String entryHeader(DateTime date) =>
      '${_weekdays[date.weekday - 1].substring(0, 3)}, ${date.day} ${_monthsShort[date.month - 1]} ${date.year}';
}

/// Convenience alias.
typedef DateFormatters = DiaryDateFormat;

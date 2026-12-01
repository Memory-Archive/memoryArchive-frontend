/// Small date formatting helpers (English only, no extra package needed).
abstract final class AppDateFormat {
  static const List<String> _weekdays = [
    'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday',
  ];
  static const List<String> _months = [
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December',
  ];

  /// "Sunday, 22 November"
  static String weekdayDayMonth(DateTime date) =>
      '${_weekdays[date.weekday - 1]}, ${date.day} ${_months[date.month - 1]}';

  /// "8 Nov 2026"
  static String shortDate(DateTime date) =>
      '${date.day} ${_months[date.month - 1].substring(0, 3)} ${date.year}';

  /// "Good morning" / "Good afternoon" / "Good evening"
  static String greeting(DateTime now) {
    if (now.hour < 12) return 'Good morning';
    if (now.hour < 18) return 'Good afternoon';
    return 'Good evening';
  }

  /// Whole years between [date] and [now].
  static int yearsAgo(DateTime date, DateTime now) {
    var years = now.year - date.year;
    if (now.month < date.month || (now.month == date.month && now.day < date.day)) years--;
    return years < 0 ? 0 : years;
  }

  static String monthName(int month) => _months[month - 1];

  /// "November 2026"
  static String monthYear(DateTime date) => '${_months[date.month - 1]} ${date.year}';

  /// "8 Nov"
  static String dayMonth(DateTime date) => '${date.day} ${_months[date.month - 1].substring(0, 3)}';

  /// "Wednesday, 15 November 2023"
  static String fullDate(DateTime date) =>
      '${_weekdays[date.weekday - 1]}, ${date.day} ${_months[date.month - 1]} ${date.year}';

  /// "Nov 2023"
  static String shortMonthYear(DateTime date) =>
      '${_months[date.month - 1].substring(0, 3)} ${date.year}';

  /// "09:05"
  static String time(int hour, int minute) =>
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

  /// The backend's date format: "2026-11-08".
  static String apiDate(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
}

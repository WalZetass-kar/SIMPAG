import 'package:intl/intl.dart';

class DateFormatter {
  DateFormatter._();

  static final DateFormat _shortDate = DateFormat('dd/MM/yyyy');
  static final DateFormat _dateTime = DateFormat('dd/MM/yyyy HH:mm');
  static final DateFormat _fullDayDate = DateFormat('EEEE, d MMMM yyyy', 'id_ID');
  static final DateFormat _timeOnly = DateFormat('HH:mm');
  static final DateFormat _dayMonth = DateFormat('dd MMM', 'id_ID');

  static String formatShortDate(DateTime dt) => _shortDate.format(dt);
  static String formatDateTime(DateTime dt) => _dateTime.format(dt);
  static String formatFullDayDate(DateTime dt) => _fullDayDate.format(dt);
  static String formatTimeOnly(DateTime dt) => _timeOnly.format(dt);
  static String formatDayMonth(DateTime dt) => _dayMonth.format(dt);

  static DateTime startOfDay(DateTime dt) => DateTime(dt.year, dt.month, dt.day);
  static DateTime endOfDay(DateTime dt) =>
      DateTime(dt.year, dt.month, dt.day, 23, 59, 59, 999);
}

import 'package:intl/intl.dart';
import '../config/app_config.dart';

/// Converts UTC timestamps (as stored/sent everywhere) into the configured
/// company timezone for display, and formats durations consistently.
class CompanyTime {
  CompanyTime._();

  static DateTime toCompanyLocal(DateTime utc) => utc.toUtc().add(AppConfig.companyUtcOffset);

  static DateTime companyToday() {
    final now = toCompanyLocal(DateTime.now());
    return DateTime(now.year, now.month, now.day);
  }

  static String formatDate(DateTime utc) => DateFormat('dd MMM yyyy').format(toCompanyLocal(utc));

  /// For plain calendar dates (leave start/end) that carry no time-of-day
  /// or timezone meaning — formatted as-is, without the UTC+offset
  /// conversion [formatDate] applies to real timestamps.
  static String formatCalendarDate(DateTime date) => DateFormat('dd MMM yyyy').format(date);

  static String formatTime(DateTime utc) => DateFormat('hh:mm a').format(toCompanyLocal(utc));

  static String formatDuration(Duration duration) {
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    return '${hours}h ${minutes}m';
  }
}

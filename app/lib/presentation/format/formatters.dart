import 'package:intl/intl.dart';

import '../../domain/entities/room_snapshot.dart';
import '../../domain/services/ist.dart';

final _time = DateFormat('HH:mm');
final _timeSeconds = DateFormat('HH:mm:ss');
final _dateTime = DateFormat('d MMM, HH:mm');
final _day = DateFormat('EEE d MMM');
final _dayShort = DateFormat('d MMM');

/// All times in the app are IST, whatever the phone's zone.
String formatIstTime(DateTime t) => _time.format(toIst(t));

String formatIstTimeSeconds(DateTime t) => _timeSeconds.format(toIst(t));

String formatIstDateTime(DateTime t) => _dateTime.format(toIst(t));

/// "Tue 8 Dec".
String formatIstDay(DateTime t) => _day.format(toIst(t));

/// "8 Dec".
String formatIstDayShort(DateTime t) => _dayShort.format(toIst(t));

/// Formats an IST date key such as `2026-12-08` from the daily summary.
String formatDateKey(String key) => _day.format(DateTime.parse(key));

/// "just now", "5s ago", "3 min ago", "2 h ago", "Yesterday", then the date.
String relativeTime(DateTime t, DateTime now) {
  final age = now.difference(t);
  if (age.inSeconds < 3) return 'just now';
  if (age.inSeconds < 60) return '${age.inSeconds}s ago';
  if (age.inMinutes < 60) return '${age.inMinutes} min ago';
  if (age.inHours < 24) return '${age.inHours} h ago';
  final days = toIst(now)
      .difference(DateTime.utc(toIst(t).year, toIst(t).month, toIst(t).day))
      .inDays;
  if (days <= 1) return 'Yesterday, ${formatIstTime(t)}';
  return formatIstDateTime(t);
}

/// "3rd Floor"; 0 is the ground floor and negative numbers are basements.
String floorName(int floor) {
  if (floor == 0) return 'Ground Floor';
  if (floor < 0) return floor == -1 ? 'Basement' : 'Basement ${-floor}';
  final lastTwo = floor % 100;
  final suffix = (lastTwo >= 11 && lastTwo <= 13)
      ? 'th'
      : switch (floor % 10) {
          1 => 'st',
          2 => 'nd',
          3 => 'rd',
          _ => 'th',
        };
  return '$floor$suffix Floor';
}

/// "Block J • 4th Floor".
String roomLocation(RoomSnapshot room) =>
    '${room.hostel} • ${floorName(room.floor)}';

/// "45 s", "12 min", "1 h 05 min", "2 d 3 h".
String formatDuration(Duration d) {
  if (d.inSeconds < 60) return '${d.inSeconds < 0 ? 0 : d.inSeconds} s';
  if (d.inMinutes < 60) return '${d.inMinutes} min';
  if (d.inHours < 24) {
    final minutes = d.inMinutes % 60;
    return minutes == 0
        ? '${d.inHours} h'
        : '${d.inHours} h ${minutes.toString().padLeft(2, '0')} min';
  }
  final hours = d.inHours % 24;
  return hours == 0 ? '${d.inDays} d' : '${d.inDays} d $hours h';
}

/// "3.5 h", "0 h".
String formatHours(double hours) =>
    '${hours.toStringAsFixed(hours == hours.roundToDouble() ? 0 : 1)} h';

String formatCo2(num ppm) => '${ppm.round()} ppm';

String formatTemperature(num celsius) => '${celsius.toStringAsFixed(1)} °C';

String formatHumidity(num percent) => '${percent.round()} %';

String peopleCount(int count) => count == 1 ? '1 person' : '$count people';

/// Date and time labels.
///
/// Every stamp in this app says both the date and the time, because a visit
/// register is read by somebody asking "when exactly". There is no "2 hours
/// ago": a relative label hides whether a time came off the device clock or out
/// of somebody's mouth, and this tool keeps those two apart (trap 4).
///
/// All ASCII, and no locale package: the formats below are fixed, which also
/// means a register reads the same whoever opens it.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

const List<String> _months = <String>[
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

String _two(int n) => n.toString().padLeft(2, '0');

/// `15 Dec 2026`.
String dateLabel(DateTime at) {
  final local = at.toLocal();
  return '${local.day} ${_months[local.month - 1]} ${local.year}';
}

/// `14:35`, 24-hour, so nobody has to work out am or pm at a doorstep.
String timeLabel(DateTime at) {
  final local = at.toLocal();
  return '${_two(local.hour)}:${_two(local.minute)}';
}

/// `15 Dec 2026, 14:35`.
String stampLong(DateTime at) => '${dateLabel(at)}, ${timeLabel(at)}';

/// `15 Dec 2026, 14:35:07` - the register screen shows seconds, because two
/// events a few seconds apart are the difference between a close and a retry.
String stampExact(DateTime at) {
  final local = at.toLocal();
  return '${stampLong(at)}:${_two(local.second)}';
}

/// `2026-12-15`, for a file name. Carries a date and nothing that identifies a
/// person (trap 9).
String fileStamp(DateTime at) {
  final local = at.toLocal();
  return '${local.year}-${_two(local.month)}-${_two(local.day)}';
}

/// Reads `15/12/2026 14:35` or `2026-12-15 14:35` out of a text field.
///
/// Returns null for anything it cannot read whole, including a date with no
/// time: an appointment with no time is not an appointment, and guessing noon
/// would put a wrong time on a customer's card. Day-first is the Indian and
/// Philippine convention, so `03/04/2026` is 3 April.
DateTime? parseStatedTime(String raw) {
  final text = raw.trim();
  if (text.isEmpty) return null;

  final iso = RegExp(
    r'^(\d{4})-(\d{2})-(\d{2})[ T](\d{1,2}):(\d{2})$',
  ).firstMatch(text);
  if (iso != null) {
    return _build(
      year: int.parse(iso.group(1)!),
      month: int.parse(iso.group(2)!),
      day: int.parse(iso.group(3)!),
      hour: int.parse(iso.group(4)!),
      minute: int.parse(iso.group(5)!),
    );
  }

  final dayFirst = RegExp(
    r'^(\d{1,2})[/\-.](\d{1,2})[/\-.](\d{4})[ ,]+(\d{1,2}):(\d{2})$',
  ).firstMatch(text);
  if (dayFirst != null) {
    return _build(
      year: int.parse(dayFirst.group(3)!),
      month: int.parse(dayFirst.group(2)!),
      day: int.parse(dayFirst.group(1)!),
      hour: int.parse(dayFirst.group(4)!),
      minute: int.parse(dayFirst.group(5)!),
    );
  }
  return null;
}

/// Builds the date, or null when the parts do not make a real one.
///
/// `DateTime` happily rolls 31 February over into March, which would put a
/// visit on a day nobody typed, so the result is checked back against its parts.
DateTime? _build({
  required int year,
  required int month,
  required int day,
  required int hour,
  required int minute,
}) {
  if (month < 1 || month > 12) return null;
  if (day < 1 || day > 31) return null;
  if (hour > 23 || minute > 59) return null;
  final built = DateTime(year, month, day, hour, minute);
  if (built.year != year || built.month != month || built.day != day) {
    return null;
  }
  return built;
}

/// What a text field tells the user to type.
const String kStatedTimeHint = 'e.g. 15/12/2026 14:30';

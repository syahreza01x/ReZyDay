import '../models/agenda_models.dart';

const List<String> _monthsFull = [
  'Januari',
  'Februari',
  'Maret',
  'April',
  'Mei',
  'Juni',
  'Juli',
  'Agustus',
  'September',
  'Oktober',
  'November',
  'Desember',
];

const List<String> _monthsShort = [
  'JAN',
  'FEB',
  'MAR',
  'APR',
  'MEI',
  'JUN',
  'JUL',
  'AGU',
  'SEP',
  'OKT',
  'NOV',
  'DES',
];

const List<String> _weekdaysShort = [
  'SEN',
  'SEL',
  'RAB',
  'KAM',
  'JUM',
  'SAB',
  'MIN',
];

const List<String> _weekdaysInitial = [
  'S',
  'S',
  'R',
  'K',
  'J',
  'S',
  'M',
];

const List<String> _weekdaysTitle = [
  'Senin',
  'Selasa',
  'Rabu',
  'Kamis',
  'Jumat',
  'Sabtu',
  'Minggu',
];

class PersonaCalendarInfo {
  const PersonaCalendarInfo({
    required this.dayNumber,
    required this.monthShort,
    required this.weekdayShort,
    required this.weekdayFull,
    required this.phaseLabel,
  });

  final String dayNumber;
  final String monthShort;
  final String weekdayShort;
  final String weekdayFull;
  final String phaseLabel;
}

PersonaCalendarInfo personaCalendarFrom(DateTime dateTime) {
  final hour = dateTime.hour;
  final String phase;
  if (hour >= 5 && hour < 11) {
    phase = 'Pagi';
  } else if (hour >= 11 && hour < 15) {
    phase = 'Siang';
  } else if (hour >= 15 && hour < 19) {
    phase = 'Sore';
  } else {
    phase = 'Malam';
  }

  return PersonaCalendarInfo(
    dayNumber: dateTime.day.toString().padLeft(2, '0'),
    monthShort: _monthsShort[dateTime.month - 1],
    weekdayShort: _weekdaysShort[dateTime.weekday - 1],
    weekdayFull: _weekdaysTitle[dateTime.weekday - 1],
    phaseLabel: phase,
  );
}

String weekdayShortOf(DateTime date) => _weekdaysShort[date.weekday - 1];
String weekdayTitleOf(DateTime date) => _weekdaysTitle[date.weekday - 1];
String weekdayInitialIndex(int weekdayIndex0To6) =>
    _weekdaysInitial[weekdayIndex0To6 % 7];
String weekdayShortIndex(int weekdayIndex0To6) =>
    _weekdaysShort[weekdayIndex0To6 % 7];
String monthShortOf(DateTime date) => _monthsShort[date.month - 1];

String dateKeyFrom(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

DateTime parseDateKey(String key) {
  final parts = key.split('-');
  if (parts.length != 3) return DateTime.now();
  final y = int.tryParse(parts[0]) ?? DateTime.now().year;
  final m = int.tryParse(parts[1]) ?? 1;
  final d = int.tryParse(parts[2]) ?? 1;
  return DateTime(y, m, d);
}

DateTime dateOnly(DateTime date) => DateTime(date.year, date.month, date.day);

bool isSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

String formatMonthYear(DateTime date) =>
    '${_monthsFull[date.month - 1]} ${date.year}';

String formatTimeHm(DateTime date) =>
    '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';

String formatMinutesHm(int totalMinutes) {
  final clamped = totalMinutes.clamp(0, 23 * 60 + 59);
  final h = (clamped ~/ 60).toString().padLeft(2, '0');
  final m = (clamped % 60).toString().padLeft(2, '0');
  return '$h:$m';
}

String formatEventTimeRange(AgendaEvent event) {
  if (event.isAllDay) return 'Seharian';
  return '${formatTimeHm(event.startAt)} – ${formatTimeHm(event.endAt)}';
}

String formatDaySectionHeader(DateTime date, {DateTime? now}) {
  final ref = dateOnly(now ?? DateTime.now());
  final target = dateOnly(date);
  final diffDays = target.difference(ref).inDays;

  if (diffDays == 0) {
    return 'Hari Ini · ${date.day} ${_monthsShort[date.month - 1]}';
  }
  if (diffDays == 1) {
    return 'Besok · ${date.day} ${_monthsShort[date.month - 1]}';
  }
  if (diffDays == -1) {
    return 'Kemarin · ${date.day} ${_monthsShort[date.month - 1]}';
  }
  return '${_weekdaysTitle[date.weekday - 1]}, ${date.day} ${_monthsFull[date.month - 1]}';
}

String formatDayFull(DateTime date) =>
    '${_weekdaysTitle[date.weekday - 1]}, ${date.day} ${_monthsFull[date.month - 1]} ${date.year}';

String formatShortDate(DateTime date) =>
    '${date.day} ${_monthsShort[date.month - 1]} ${date.year}';

String formatShortDayMonth(DateTime date) =>
    '${date.day} ${_monthsShort[date.month - 1]}';

String formatReminderLabel(int? minutes) {
  if (minutes == null) return 'Tanpa pengingat';
  for (final opt in kReminderOptions) {
    if (opt.minutes == minutes) return opt.label;
  }
  if (minutes >= 60 && minutes % 60 == 0) {
    return '${minutes ~/ 60} jam sebelum';
  }
  return '$minutes menit sebelum';
}

String formatSyncTimestamp(DateTime? time) {
  if (time == null) return 'Belum pernah sync';
  final now = DateTime.now();
  if (isSameDay(time, now)) {
    return 'Sync ${formatTimeHm(time)}';
  }
  return 'Sync ${formatShortDayMonth(time)} ${formatTimeHm(time)}';
}

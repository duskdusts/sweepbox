String _pad(int value) => value.toString().padLeft(2, '0');

const List<String> _enMonths = <String>[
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

const List<String> _enMonthsLong = <String>[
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

String formatShortDate(DateTime date, {required bool zh}) {
  if (zh) return '${date.year}年${date.month}月${date.day}日';
  return '${_enMonths[date.month - 1]} ${date.day}, ${date.year}';
}

String formatMonthYear(DateTime date, {required bool zh, bool long = true}) {
  if (zh) return '${date.year}年${date.month}月';
  final months = long ? _enMonthsLong : _enMonths;
  return '${months[date.month - 1]} ${date.year}';
}

String formatMonthDay(DateTime date, {required bool zh}) {
  if (zh) return '${date.month}月${date.day}日';
  return '${_enMonths[date.month - 1]} ${date.day}';
}

String formatFileSize(int? bytes) {
  if (bytes == null || bytes <= 0) return '';
  const units = <String>['B', 'KB', 'MB', 'GB', 'TB'];
  var value = bytes.toDouble();
  var unit = 0;
  while (value >= 1024 && unit < units.length - 1) {
    value /= 1024;
    unit++;
  }
  if (unit == 0) return '${value.round()} ${units[unit]}';
  final decimals = value >= 100 ? 0 : 1;
  return '${value.toStringAsFixed(decimals)} ${units[unit]}';
}

String formatStorageSize(int bytes) {
  if (bytes <= 0) return '0 GB';
  const units = <String>['B', 'KB', 'MB', 'GB', 'TB'];
  var value = bytes.toDouble();
  var unit = 0;
  while (value >= 1024 && unit < units.length - 1) {
    value /= 1024;
    unit++;
  }
  if (unit >= 3) return '${value.toStringAsFixed(1)} ${units[unit]}';
  return '${value.toStringAsFixed(0)} ${units[unit]}';
}

String formatClock(DateTime date) => '${_pad(date.hour)}:${_pad(date.minute)}';

String formatDuration(Duration duration) {
  final total = duration.inSeconds;
  final hours = total ~/ 3600;
  final minutes = (total % 3600) ~/ 60;
  final seconds = total % 60;
  if (hours > 0) {
    return '$hours:${_pad(minutes)}:${_pad(seconds)}';
  }
  return '$minutes:${_pad(seconds)}';
}

String formatDimensions(int width, int height) {
  if (width <= 0 || height <= 0) return '';
  return '$width × $height';
}

String formatCount(int value) {
  final raw = value.toString();
  final buffer = StringBuffer();
  for (var i = 0; i < raw.length; i++) {
    final remaining = raw.length - i;
    buffer.write(raw[i]);
    if (remaining > 1 && remaining % 3 == 1) buffer.write(',');
  }
  return buffer.toString();
}

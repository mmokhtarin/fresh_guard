// Requirements: FR-09 | UI-04 time labels (12-hour clock, as in the Hi-Fi design)
const List<String> _months = [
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

/// `06:05 AM` or `06:17 PM`; `--` when [time] is null.
String formatClock(DateTime? time) {
  if (time == null) return '--';
  final hour12 = time.hour % 12 == 0 ? 12 : time.hour % 12;
  final suffix = time.hour < 12 ? 'AM' : 'PM';
  final hh = hour12.toString().padLeft(2, '0');
  final mm = time.minute.toString().padLeft(2, '0');
  return '$hh:$mm $suffix';
}

/// `Today, 06:05 AM`, `Yesterday, 06:15 PM` or `22 Oct, 06:10 AM`.
String formatIncidentTime(DateTime? time, {DateTime? now}) {
  if (time == null) return '--';
  final reference = now ?? DateTime.now();
  final today = DateTime(reference.year, reference.month, reference.day);
  final day = DateTime(time.year, time.month, time.day);
  final difference = today.difference(day).inDays;
  final clock = formatClock(time);
  if (difference == 0) return 'Today, $clock';
  if (difference == 1) return 'Yesterday, $clock';
  return '${time.day} ${_months[time.month - 1]}, $clock';
}

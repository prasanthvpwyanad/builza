const _months = ['JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN', 'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC'];
const _alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

/// A short project id such as 12DEC-K7: the day and month, plus two letters.
String newProjectId({
  DateTime? now,
  Iterable<String> taken = const [],
}) {
  final date = now ?? DateTime.now();
  final stamp = _dayMonth(date);
  final used = <String>{
    for (final id in taken) ...[id, displayProjectId(id)],
  };
  var n = date.millisecondsSinceEpoch;
  while (true) {
    final id = '$stamp-${_pair(n)}';
    if (!used.contains(id)) return id;
    n++;
  }
}

/// Short label for an older id that stored the project name and a long number.
String displayProjectId(String id) {
  final match = RegExp(r'-(\d{13})$').firstMatch(id);
  if (match == null) return id;
  final ms = int.parse(match.group(1)!);
  final date = DateTime.fromMillisecondsSinceEpoch(ms);
  return '${_dayMonth(date)}-${_pair(ms)}';
}

String _dayMonth(DateTime date) {
  final day = date.day.toString().padLeft(2, '0');
  return '$day${_months[date.month - 1]}';
}

String _pair(int value) {
  final n = value.abs();
  final first = _alphabet[n % _alphabet.length];
  final second = _alphabet[(n ~/ _alphabet.length) % _alphabet.length];
  return '$first$second';
}

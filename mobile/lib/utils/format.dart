/// Nombre à la française : « 9,5 ».
String fr(double value, [int digits = 1]) =>
    value.toStringAsFixed(digits).replaceAll('.', ',');

/// « 14 h », sans coupure possible entre les deux.
String hourText(int hour) => '$hour\u00a0h';

String lowerFirst(String text) => text[0].toLowerCase() + text.substring(1);

String capitalize(String text) =>
    text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);

const List<String> _weekdays = [
  'lundi',
  'mardi',
  'mercredi',
  'jeudi',
  'vendredi',
  'samedi',
  'dimanche',
];

/// « mardi ».
String weekday(DateTime date) => _weekdays[date.weekday - 1];

/// « mar. ».
String shortWeekday(DateTime date) => '${weekday(date).substring(0, 3)}.';

/// « mar. 21 ».
String shortDate(DateTime date) => '${shortWeekday(date)} ${date.day}';

bool isSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// Texte en minuscules et sans accents, pour chercher.
String foldAccents(String text) {
  const from = 'àâäçéèêëîïôöùûüÿ’';
  const to = "aaaceeeeiioouuuy'";
  final buffer = StringBuffer();
  for (final char in text.toLowerCase().split('')) {
    final i = from.indexOf(char);
    buffer.write(i < 0 ? char : to[i]);
  }
  return buffer.toString();
}

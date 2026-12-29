/// L'heure des sites : toujours celle de Paris, comme la météo demandée à
/// Open-Meteo, quel que soit le fuseau réglé sur le téléphone.
///
/// Ces dates sont des [DateTime] ordinaires dont seuls les champs (année, mois,
/// heure…) comptent. Leur `timeZoneOffset` est celui du téléphone : ne pas s'en
/// servir, passer par [siteUtcOffset].
library;

/// L'heure qu'il est aux sites.
DateTime siteNow() => siteTimeAt(DateTime.now());

/// L'heure des sites à l'instant [instant].
DateTime siteTimeAt(DateTime instant) {
  final utc = instant.toUtc();
  final summer =
      !utc.isBefore(_changeover(utc.year, DateTime.march)) &&
      utc.isBefore(_changeover(utc.year, DateTime.october));
  final wall = utc.add(Duration(hours: summer ? 2 : 1));
  return DateTime(
    wall.year,
    wall.month,
    wall.day,
    wall.hour,
    wall.minute,
    wall.second,
    wall.millisecond,
  );
}

/// Avance de l'heure des sites [date] sur l'heure universelle.
Duration siteUtcOffset(DateTime date) {
  final wall = DateTime.utc(
    date.year,
    date.month,
    date.day,
    date.hour,
    date.minute,
    date.second,
  );
  // à 2 h, il est 3 h ; à 3 h, il est 2 h : l'heure doublée compte en été
  final start = _changeover(date.year, DateTime.march).add(_oneHour);
  final end = _changeover(date.year, DateTime.october).add(_oneHour * 2);
  return !wall.isBefore(start) && wall.isBefore(end) ? _oneHour * 2 : _oneHour;
}

const Duration _oneHour = Duration(hours: 1);

/// Changement d'heure européen : le dernier dimanche du mois, à 1 h UTC.
/// Mars et octobre ont 31 jours.
DateTime _changeover(int year, int month) {
  final last = DateTime.utc(year, month, 31, 1);
  return DateTime.utc(year, month, 31 - last.weekday % 7, 1);
}

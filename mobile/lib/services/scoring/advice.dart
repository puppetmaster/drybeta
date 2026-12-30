import 'package:meteogrimpe_app/models/climber_profile.dart';
import 'package:meteogrimpe_app/services/scoring/fi_calculator.dart';
import 'package:meteogrimpe_app/services/scoring/hydric_memory.dart';

const Map<String, String> criterionLabels = <String, String>{
  'RDI': 'sécheresse',
  'FI': 'adhérence',
  'CI': 'confort',
  'SI': 'stabilité',
};

/// « 16 h », ou « mer. 9, 11 h » si ce n'est pas le même jour que [from].
String hourLabel(DateTime time, DateTime from) {
  if (time.year == from.year &&
      time.month == from.month &&
      time.day == from.day) {
    return '${time.hour} h';
  }
  const days = ['lun.', 'mar.', 'mer.', 'jeu.', 'ven.', 'sam.', 'dim.'];
  return '${days[time.weekday - 1]} ${time.day}, ${time.hour} h';
}

/// Conseil court : le danger d'abord, puis ce qui limite la note.
String adviceFor({
  required ClimberProfile profile,
  required DateTime date,
  required DryingState drying,
  required DateTime? stormAt,
  required bool thunderstormAlert,
  required bool isAfterStorm,
  required bool isRaining,
  required bool hasCondensation,
  required String limitingFactor,
  required double rockTemperature,
  required double temperature,
  required String rockType,
}) {
  if (thunderstormAlert) return 'Orage proche : reste au sol.';
  if (stormAt != null) {
    final hour = hourLabel(stormAt, date);
    return profile == ClimberProfile.multipitch
        ? 'Orage possible vers $hour : pas de grande voie sans retraite rapide.'
        : 'Orage possible vers $hour : sois redescendu bien avant.';
  }
  if (isAfterStorm) {
    return 'Un orage a pu passer : attends un ciel dégagé et un rocher sec.';
  }
  if (drying.isFrozen) {
    return 'Rocher gelé : glace possible, et des pierres tombent au dégel.';
  }
  if (isRaining || drying.isWet) {
    if (rockType == 'sandstone') {
      return 'Le grès casse quand il est mouillé : laisse-le sécher.';
    }
    return drying.isSeeping
        ? 'Surface sèche, mais des suintements sont probables.'
        : 'Attends que le rocher sèche.';
  }
  if (drying.snowMm >= HydricMemory.snowToTellMm) {
    return 'Neige en haut de paroi : elle peut goutter ou tomber.';
  }
  if (hasCondensation) {
    return 'Prises humides : attends que le rocher se réchauffe.';
  }
  return switch (limitingFactor) {
    'FI' when rockTemperature > warmRock + 8 =>
      'Rocher chaud : cherche l’ombre, tôt le matin ou le soir.',
    'FI' when rockTemperature < coldRock =>
      'Rocher froid : vise les heures de soleil.',
    'FI' => 'Air humide : l’adhérence sera moyenne.',
    'CI' when temperature > 24 =>
      'Il fera chaud : prévois de l’eau et de l’ombre.',
    'CI' when temperature < 10 => 'Prévois une doudoune pour l’assurage.',
    'CI' => 'Vent ou soleil gênants : choisis un secteur abrité.',
    'SI' => 'Le temps peut tourner : garde une marge pour redescendre.',
    'RDI' => 'Le rocher finit de sécher.',
    _ => 'Bonnes conditions, profite !',
  };
}

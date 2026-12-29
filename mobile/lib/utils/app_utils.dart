// Hiérarchie : dangerous > wet > poor > fair > good > excellent
String getRatingText(String rating) {
  switch (rating) {
    case 'excellent':
      return 'Excellent';
    case 'good':
      return 'Bon';
    case 'fair':
      return 'Acceptable';
    case 'poor':
      return 'Médiocre';
    case 'dangerous':
      return 'Dangereux';
    case 'wet':
      return 'Mouillé';
    default:
      return 'Inconnu';
  }
}

// Détermine le rating à partir du score numérique CCS [0–10]
String ratingFromScore(double score) {
  if (score >= 8.0) return 'excellent';
  if (score >= 6.0) return 'good';
  if (score >= 4.0) return 'fair';
  if (score >= 2.0) return 'poor';
  return 'dangerous';
}

// Libellé du type de roche pour l'affichage
String rockTypeLabel(String rockType) {
  const labels = {
    'limestone': 'calcaire',
    'granite': 'granit',
    'sandstone': 'grès',
    'gneiss': 'gneiss',
    'basalt': 'basalte',
  };
  return labels[rockType] ?? rockType;
}

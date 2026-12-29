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

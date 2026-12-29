# Documentation - Gestion de la pluie dans le score CCS

## Résumé des modifications

Cette mise à jour corrige la prise en compte de la pluie dans le calcul du score de grimpe (CCS). Auparavant, les précipitations actuelles n'étaient pas correctement détectées et pénalisées.

## Changements techniques

### 1. Ajout de `currentPrecipitation` dans `WeatherData`

**Fichier** : `lib/services/weather.dart`

- Nouveau champ `currentPrecipitation` pour stocker les précipitations à l'heure actuelle
- Méthode `_getCurrentPrecipitation()` pour extraire la valeur depuis les données horaires de l'API
- Mise à jour du constructeur `WeatherData.empty()` avec valeur par défaut à 0

### 2. Détection et pénalisation de la pluie dans le scoring

**Fichier** : `lib/services/scoring.dart`

#### Rock Dryness Index (RDI)
```dart
if (w.currentPrecipitation > 0.1) {
  score = 0.0; // Rocher complètement mouillé
}
```

#### Friction Index (FI)
```dart
if (w.currentPrecipitation > 0.1) {
  score = 0.5; // Friction catastrophique sous la pluie
}
```

#### Score global CCS
```dart
if (weather.currentPrecipitation > 0.1) {
  ccs -= 4.0; // Malus de 4 points
}
```

#### Rating spécial "wet"
```dart
if (weather.currentPrecipitation > 0.1) {
  rating = 'wet'; // 🌧️ Rocher mouillé (factuel, pas dramatique)
}
```

#### Message d'alerte prioritaire
```dart
if (w.currentPrecipitation > 0.1) {
  return '🌧️ IL PLEUT ACTUELLEMENT : grimpe fortement déconseillée...';
}
```

### 3. Nouveau rating "wet" (Mouillé)

**Fichier** : `lib/utils/app_utils.dart`

Ajout du cas `wet` dans toutes les fonctions de mapping :
- `getRatingColor()` : `Colors.blue.shade600` (bleu factuel)
- `getRatingLabel()` : `'🌧️ Mouillé'`
- `getRatingText()` : `'Mouillé'`

### 4. Prévisions horaires

**Fichier** : `lib/services/scoring.dart` (méthode `computeHourly`)

Même logique appliquée pour chaque heure prévue :
- Score sécheresse = 0 si précipitations > 0.1mm
- Score friction = 0.5 si précipitations > 0.1mm
- Malus de 4 points sur le CCS

### 5. Interface utilisateur

**Fichiers modifiés** :
- `lib/screens/site_detail.dart` : Ajout de la couleur bleue pour le rating "wet"
- `lib/widgets/site_detail/about_score.dart` : Documentation du nouveau rating
- `lib/services/scoring.dart` : Ajout du cas 'wet' dans les maps `emojis` et `baseMsgs`

## Comportement attendu

### Avant la correction
- Pluie actuelle ignorée dans le calcul
- Score potentiellement élevé malgré des conditions humides
- Pas de distinction entre "humide" et "mouillé"

### Après la correction
- Détection immédiate des précipitations > 0.1mm
- Score CCS chute drastiquement (malus de 4 points)
- Rating spécifique "🌧️ Mouillé" affiché (au lieu de "Danger")
- Message explicite : "IL PLEUT ACTUELLEMENT"
- Prévisions horaires montrent l'évolution

## Seuils utilisés

- **Pluie active** : `currentPrecipitation > 0.1mm`
- **Rocher mouillé** : Score sécheresse = 0
- **Friction compromise** : Score friction = 0.5
- **Malus CCS** : -4 points

## Hiérarchie des ratings

1. **Orage** (`thunderstormAlert`) → "Danger" (rouge foncé)
2. **Pluie active** (`currentPrecipitation > 0.1`) → "Mouillé" (bleu)
3. **Score calculé** → Selon valeur CCS (excellent/good/fair/poor)

## Tests recommandés

- [ ] Site avec `currentPrecipitation = 0` → Score normal
- [ ] Site avec `currentPrecipitation = 0.5` → Rating "wet", score bas
- [ ] Site avec `currentPrecipitation = 5.0` → Rating "wet", score très bas
- [ ] Prévisions horaires avec pluie prévue → Graphique montre la chute
- [ ] Message d'alerte s'affiche correctement

## Notes

- Le seuil de 0.1mm est intentionnellement bas pour détecter même la bruine
- Le rating "wet" est factuel et non anxiogène (bleu vs rouge)
- L'orage conserve le rating "Danger" qui est approprié pour un risque réel
- La gestion de la pluie est cohérente entre calcul temps réel et prévisions

---

**Date** : 11 mars 2026
**Auteur** : Claude Assistant
**Version** : 1.0

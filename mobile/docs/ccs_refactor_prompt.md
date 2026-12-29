# Prompt : Refonte du système de calcul CCS (Climbing Conditions Score)

> **Fait** (décembre 2026) : la méthode en place est décrite dans [DryBeta_Methode_Calcul.md](DryBeta_Methode_Calcul.md). Les cases cochées le sont avec ces écarts :
>
> - **Historique de pluie** : pas de stockage local ni de Hive, Open-Meteo donne les 7 jours passés. L'eau est simulée heure par heure au lieu d'être divisée par l'évaporation de la journée.
> - **UTCI** : remplacé par le ressenti d'Open-Meteo. **UV** : l'indice d'Open-Meteo compte déjà l'altitude et les nuages.
> - **Adhérence** : `exp(−d²)` au lieu de `exp(−d)`, qui donnait environ 6 à une bonne journée ordinaire. Température idéale de 13 °C, selon la saison.
> - **Répartition des voies par secteur** : le champ existe, mais aucun site ne le renseigne ; parts égales en attendant.
> - **Performance** : vérifiée sur un poste de travail, pas sur un téléphone.
> - **Non traité** : ajustement par les retours des grimpeurs, détection des voies de plusieurs longueurs.

## Contexte

Application Flutter de conseil météo pour grimpeurs. Le score CCS actuel (/10) est calculé à partir de 4 indices pondérés :
- **Sécheresse (RDI)** : 35% - Humidité du rocher
- **Adhérence (FI)** : 30% - Friction main/rocher  
- **Confort (CI)** : 20% - Température, vent, soleil
- **Stabilité (SI)** : 15% - Risques météo à venir

Fichier actuel : `lib/services/scoring.dart` (568 lignes)

## Objectifs de la refonte

### 1. Personnalisation par profil grimpeur
Implémenter des poids dynamiques selon le profil utilisateur :

```dart
enum ClimberProfile {
  beginner,      // [0.30, 0.25, 0.30, 0.15] - Privilégie confort
  intermediate,  // [0.35, 0.30, 0.20, 0.15] - Actuel (défaut)
  advanced,      // [0.40, 0.35, 0.15, 0.10] - Privilégie friction/sécheresse
  boulderer,     // [0.30, 0.50, 0.15, 0.05] - Friction maximale
  multipitch,    // [0.30, 0.25, 0.15, 0.30] - Stabilité météo critique
}
```

**Tâches :**
- [x] Ajouter l'enum `ClimberProfile`
- [x] Créer classe `ScoringWeights` avec les 4 pondérations
- [x] Implémenter `WeightsService.getWeightsForProfile(ClimberProfile)`
- [x] Ajouter persistance du profil dans `SharedPreferences`
- [x] Interface utilisateur pour sélection du profil (Settings)

### 2. Adaptation saisonnière automatique
Ajuster les calculs selon la saison :

```dart
class SeasonAdjustment {
  final double drynessWeightDelta;      // -0.05 en hiver
  final double comfortWeightDelta;      // +0.10 en hiver
  final double optimalFrictionTemp;     // 8°C (hiver) vs 13°C (standard) vs 15°C (été)
  final double sunPenaltyMultiplier;    // 1.5x en été
  final double minClimbingTemp;         // 5°C en hiver
}
```

**Tâches :**
- [x] Créer `SeasonService` avec méthode `getCurrentAdjustment()`
- [x] Modifier `_computeFI` pour utiliser `optimalFrictionTemp` dynamique
- [x] Modifier `_computeCI` pour ajustements hiver/été
- [x] Tests sur les 4 saisons

### 3. Score géométrique multi-orientations
**Problème actuel :** On utilise uniquement `site.orientations.first`

**Solution :** Moyenne pondérée par la distribution réelle des voies

```dart
class GeometryScore {
  final double effectiveSunExposure;    // Moyenne pondérée
  final double windProtectionScore;     // Basé sur orientation vs vent
  final double dryingEfficiency;        // Secteurs exposés au vent/soleil
  
  static GeometryScore compute(
    List<String> orientations,
    Map<String, double> sectorDistribution, // % voies par orientation
    WindData wind,
    SolarData solar,
  );
}
```

**Tâches :**
- [x] Ajouter `sectorDistribution` au modèle `ClimbingSite`
- [x] Créer classe `GeometryScore`
- [x] Modifier `_computeRDI` et `_computeFI` pour utiliser `effectiveSunExposure`
- [x] Modifier `_computeCI` pour utiliser `windProtectionScore`
- [x] Migration base de données si nécessaire

### 4. Mémoire hydrique améliorée
**Problème actuel :** `precipitation24h * 0.7 + precipitation48h * 0.3`

**Solution :** Historique 7 jours avec décroissance exponentielle

```dart
class HydricMemory {
  static double computeSoilSaturation(List<DailyRain> history) {
    // Dégradation de 20% par jour sans pluie
    // saturation = Σ(rainfall[i] × 0.8^i)
  }
  
  static double estimateRealisticDryingTime(
    double saturation,
    RockType rock,
    List<HourlyForecast> forecasts,
  ) {
    // Simulation heure par heure du séchage
  }
}
```

**Tâches :**
- [x] Créer modèle `DailyRain` (date, rainfall)
- [x] Créer `HydricMemoryService`
- [x] Stocker historique pluie localement (Hive/SQLite)
- [x] Modifier `_computeRDI` pour utiliser `soilSaturation`
- [x] Mettre à jour historique quotidiennement via API météo

### 5. Rock Dryness Index v2 (physique améliorée)

```dart
static RockDrynessIndex _computeRDIV2(...) {
  // 1. Saturation du sol (mémoire 7 jours)
  final soilSaturation = HydricMemory.computeSoilSaturation(...);
  
  // 2. Précipitations actuelles + prévues 12h
  final totalRain = current + forecasts.take(12).sum();
  
  // 3. Capacité évaporation 24h
  final evapCapacity = forecasts.take(24)
    .map((h) => hourlyEvaporationRate(h))
    .sum();
  
  // 4. Temps séchage = eau / évaporation
  final dryingHours = totalWater / evapCapacity;
  
  // 5. Score avec courbe réaliste (pas juste exp(-t/8))
  if (dryingHours <= 2) score = 10 - dryingHours * 1.5;
  else if (dryingHours <= 12) score = 7 * exp(-(dryingHours-2)/10);
  else score = 2.5 * exp(-(dryingHours-12)/20);
}
```

**Tâches :**
- [x] Implémenter `_computeRDIV2`
- [x] Fonction `hourlyEvaporationRate(temperature, humidity, wind, solar)`
- [x] Nouvelle courbe de score en 3 segments
- [x] Tests avec données réelles

### 6. Friction Index v2 (modèle de contact)

```dart
static FrictionIndex _computeFIV2(...) {
  // Température surface avec inertie thermique
  final surfaceTemp = computeSurfaceTemperature(
    airTemp, solarRadiation, windSpeed,
    thermalInertia: rockThermalInertia(site.rockType),
  );
  
  // Point optimal (T=12°C, HR=45%)
  // Distance dans espace (T, HR) avec ellipse
  final frictionDistance = sqrt(
    pow((surfaceTemp - 12) / 15, 2) + 
    pow((humidity - 45) / 35, 2)
  );
  
  double score = 10 * exp(-frictionDistance);
  
  // Condensation : -70%
  if (condensationRisk) score *= 0.3;
  
  // Facteur roche : granit(1.05) > calcaire(0.95) > grès(0.90)
  score *= rockFrictionFactor[site.rockType];
}
```

**Tâches :**
- [x] Créer map `rockThermalInertia`
- [x] Implémenter `computeSurfaceTemperature`
- [x] Nouveau calcul friction avec ellipse
- [x] Ajouter `rockFrictionFactor` par type de roche
- [x] Remplacer `_computeFI` par `_computeFIV2`

### 7. Comfort Index v2 (UTCI)

```dart
static ComfortIndex _computeCIV2(...) {
  // Température ressentie standardisée (UTCI)
  final utci = computeUTCI(temp, wind, humidity, solarRadiation);
  
  // Score selon profil (strict pour débutant, permissif pour avancé)
  final thermalScore = thermalComfortForProfile(utci, profile);
  
  // Vent avec effet sur grimpe (latéral vs face)
  final windEffect = computeWindEffectOnClimbing(
    windSpeed, windDirection, wallOrientation, wallAngle
  );
  
  // Soleil avec risque UV
  final uvRisk = computeUVRisk(altitude, uvIndex, cloudCover);
  final sunComfort = computeSunComfort(solarRadiation, temp, uvRisk);
  
  return thermalScore * 0.45 + windEffect * 0.30 + sunComfort * 0.25;
}
```

**Tâches :**
- [x] Implémenter calcul UTCI
- [x] Créer `thermalComfortForProfile(utci, profile)`
- [x] Ajouter `windDirection` aux données météo
- [x] Implémenter `computeWindEffectOnClimbing`
- [x] Améliorer calcul UV avec altitude

### 8. Stability Index v2 (prévisions probabilistes)

```dart
static StabilityIndex _computeSIV2(...) {
  // Scores par échéance
  final sixH = computeStability(forecasts.take(6));
  final twelveH = computeStability(forecasts.take(12));
  final twentyFourH = computeStability(forecasts.take(24));
  
  // Moyenne pondérée (plus proche = plus important)
  final score = sixH * 0.5 + twelveH * 0.3 + twentyFourH * 0.2;
  
  // Détection orage avec modèle précoce
  final thunderstormRisk = detectThunderstormRisk(weather, forecasts);
  
  // Tendance avec confiance
  final (trend, confidence) = computeTrendWithConfidence(forecasts);
}
```

**Tâches :**
- [x] Implémenter `computeStabilityForPeriod`
- [x] Algorithme détection orage précoce
- [x] Calcul tendance avec niveau confiance
- [x] Remplacer `_computeSI` par `_computeSIV2`

### 9. Interface utilisateur

**Score Wheel amélioré :**
- [x] Afficher le profil utilisateur actif
- [x] Indicateur saisonnier (icône hiver/été)
- [x] Graphique prévisions 24h
- [x] Recommandations personnalisées

**Nouvelles informations à afficher :**
- Temps de séchage estimé (heures)
- Température surface rocher
- Risque condensation (oui/non)
- Tendance météo (stable/dégradation/amélioration)
- Meilleure fenêtre horaire

### 10. Tests et validation

**Tests unitaires à créer :**
- [x] Test chaque profil avec données fixes
- [x] Test saison (hiver vs été)
- [x] Test multi-orientations
- [x] Test mémoire hydrique (pluie successive)
- [x] Test edge cases (nuit, orage, condensation)

**Données de test :**
```dart
final testCases = [
  // Site granit, 15°C, HR 50%, vent 10km/h, sec depuis 3 jours
  // Attendu : score > 8.0, excellent
  
  // Site calcaire, 8°C, HR 85%, pluie hier, matinée
  // Attendu : score < 5.0, poor (humidité + froid)
  
  // Site grès, 25°C, HR 40%, vent 30km/h, alerte orage 18h
  // Attendu : score dégressif, warning multipitch
];
```

## Architecture cible

```
lib/
├── services/
│   ├── scoring.dart              # Point d'entrée (compute)
│   ├── scoring/
│   │   ├── weights_service.dart  # Gestion pondérations profil/saison
│   │   ├── rdi_calculator.dart   # Rock Dryness Index
│   │   ├── fi_calculator.dart    # Friction Index
│   │   ├── ci_calculator.dart    # Comfort Index
│   │   ├── si_calculator.dart    # Stability Index
│   │   ├── geometry_score.dart   # Calcul multi-orientations
│   │   ├── hydric_memory.dart    # Mémoire hydrique
│   │   └── season_service.dart   # Ajustements saisonniers
│   └── models/
│       ├── score_result.dart     # Résultat enrichi
│       ├── climber_profile.dart  # Enum + config
│       └── scoring_weights.dart  # Classes poids
```

## Dépendances potentielles

```yaml
dependencies:
  # Si stockage local historique
  hive: ^2.2.3
  hive_flutter: ^1.1.0
  
  # Si modèles complexes
  freezed_annotation: ^2.4.1
  json_annotation: ^4.8.1

dev_dependencies:
  freezed: ^2.4.5
  json_serializable: ^6.7.1
  hive_generator: ^2.0.1
```

## Acceptance Criteria

- [x] Le score varie significativement selon le profil (≥ 1 point pour même conditions)
- [x] L'hiver, le score est plus clément avec le froid mais pénalise l'humidité
- [x] L'été, le score privilégie l'ombre et la friction
- [x] Un site multi-orientation a un score intermédiaire (pas juste première orientation)
- [x] Après 3 jours de pluie, le temps de séchage estimé est > 48h pour granit
- [x] La condensation pénalise fortement le score friction (-70%)
- [x] L'alerte orage met le score à 0 quel que soit le profil
- [x] Les prévisions horaires montrent une évolution cohérente
- [x] Tests unitaires couvrent ≥ 80% du code scoring
- [x] Performance : calcul < 100ms sur appareil moyen

## Questions en suspend

1. **Stockage historique :** Utiliser Hive, SQLite ou SharedPreferences ?
2. **Données secteurs :** Où récupérer la distribution % des voies par orientation ?
3. **API météo :** Avons-nous accès à l'historique 7 jours ou faut-il stocker localement ?
4. **ML :** Souhaite-t-on un feedback utilisateur pour ajuster les poids personnels ?
5. **Multipitch :** Comment détecter si une voie est multi-longueur ? Champ dans Site ?

## Références techniques

- **UTCI :** https://www.ncbi.nlm.nih.gov/pmc/articles/PMC3480542/
- **Friction roche :** Rechercher "rock friction temperature humidity climbing"
- **Évaporation :** Formule de Penman-Monteith simplifiée
- **Inertie thermique :** https://en.wikipedia.org/wiki/Thermal_mass

## Prochaines étapes suggérées

1. **Phase 1 :** Profils utilisateurs + poids dynamiques (semaine 1)
2. **Phase 2 :** Ajustements saisonniers (semaine 1-2)
3. **Phase 3 :** Refonte RDI + mémoire hydrique (semaine 2-3)
4. **Phase 4 :** Refonte FI + CI + SI (semaine 3-4)
5. **Phase 5 :** Multi-orientations + UI (semaine 4-5)
6. **Phase 6 :** Tests + optimisation (semaine 5-6)

---

*Document créé le : 11 mars 2026*
*Version : 1.0*
*Auteur : Assistant Claude*

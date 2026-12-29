# DryBeta — Documentation de la méthode de calcul

> Climbing Condition Score — Algorithme v1.1

---

## Table des matières

1. [Architecture générale du CCS](#1-architecture-générale-du-ccs)
2. [RDI — Rock Dryness Index](#2-rdi--rock-dryness-index-poids-35)
   - 2.1 [Modèle de séchage](#21-modèle-de-séchage)
   - 2.2 [Facteur roche K_rock](#22-facteur-roche-k_rock)
   - 2.3 [Facteur inclinaison K_inclination](#23-facteur-inclinaison-k_inclination)
   - 2.4 [Facteur orientation K_orientation](#24-facteur-orientation-k_orientation)
   - 2.5 [Taux d'évaporation E_evaporation](#25-taux-dévaporation-e_evaporation)
3. [FI — Friction Index](#3-fi--friction-index-poids-30)
   - 3.1 [Score température f_T](#31-score-température-f_t)
   - 3.2 [Score humidité f_HR](#32-score-humidité-f_hr)
   - 3.3 [Règle condensation](#33-règle-condensation)
4. [CI — Comfort Index](#4-ci--comfort-index-poids-20)
   - 4.1 [Température ressentie — Wind Chill NOAA](#41-température-ressentie--wind-chill-noaa-2001)
   - 4.2 [Score vent](#42-score-vent)
   - 4.3 [Ensoleillement de la paroi](#43-ensoleillement-de-la-paroi)
5. [SI — Stability Index](#5-si--stability-index-poids-15)
6. [Calculs d'astronomie solaire](#6-calculs-dastronomie-solaire)
7. [Données météo — Open-Meteo](#7-données-météo--open-meteo)
8. [Référence des paramètres d'entrée](#8-référence-des-paramètres-dentrée)
9. [Interprétation et cas limites](#9-interprétation-et-cas-limites)

---

## 1. Architecture générale du CCS

Le **Climbing Condition Score (CCS)** est un indicateur composite sur 10 points qui synthétise les conditions météorologiques d'une journée d'escalade en un score unique et interprétable. Il combine quatre indicateurs indépendants, chacun capturant une dimension différente des conditions.

```
CCS = RDI × 0.35  +  FI × 0.30  +  CI × 0.20  +  SI × 0.15

puis, dans cet ordre :
  CCS = min( CCS , pire indicateur + 2 )
  s'il pleut (> 0,1 mm)              :  CCS = max( 0 , CCS − 4 ), et 2 au plus
  rocher mouillé (sec dans > 1 h)    :  4 au plus ; 2 au plus si séchage > 4 h
  heure creuse (6 h, 21 h : × 0,5 ; nuit : × 0)
```

Le plafond évite qu'une moyenne rattrape un critère rédhibitoire : sans lui, un rocher trempé pouvait garder 6,5. Un rocher mouillé reçoit le rating `wet`, avec l'heure de séchage estimée. Ces seuils sont un premier réglage, à confronter à ce qu'on constate en falaise.

> Tous les indicateurs sont normalisés sur [0, 10]

| Indicateur | Poids | Nom complet | Condition mesurée |
|---|---|---|---|
| **RDI** | 35% | Rock Dryness Index | État de séchage du rocher après pluie |
| **FI** | 30% | Friction Index | Qualité de la friction (T°, humidité, condensation) |
| **CI** | 20% | Comfort Index | Confort du grimpeur (ressenti, vent, soleil) |
| **SI** | 15% | Stability Index | Stabilité météo de la journée (risque pluie, orage) |

> ⚠️ **RÈGLE ABSOLUE** — Orage prévu (`weather_code` ≥ 95) dans les 6 h : **CCS = 0** quels que soient les autres scores. Un orage en paroi représente un danger vital.

### Interprétation du score

| Score | Rating | Signification | Action recommandée |
|---|---|---|---|
| 8 – 10 | 🟢 excellent | Conditions parfaites | Journée idéale, allez-y ! |
| 6 – 8 | 🟡 good | Bonnes conditions | Conditions favorables, quelques réserves mineures |
| 4 – 6 | 🟠 fair | Acceptable, vigilance | Vérifier le facteur limitant avant de partir |
| 2 – 4 | 🔴 poor | Conditions dégradées | Déconseillé sauf site très adapté |
| 0 – 2 | ⛔ dangerous | Conditions dangereuses | Ne pas grimper |

---

## 2. RDI — Rock Dryness Index (poids 35%)

Le RDI est l'indicateur le plus critique du CCS. Un rocher mouillé rend la grimpe quasi impossible (adhérence nulle, prises glissantes) et peut endommager certaines roches fragiles comme le grès. Le RDI modélise le temps de séchage d'une paroi après la pluie en fonction de ses caractéristiques physiques.

### 2.1 Modèle de séchage

L'eau restée sur le rocher est suivie **heure par heure**, sur les 7 jours passés et toute la prévision. La pluie s'ajoute, l'évaporation retire :

```
eau(h) = max( 0 , min( 20 , eau(h−1) + pluie(h) ) − séchage(h) )     [mm]

séchage(h) = E_evaporation × K_soleil × K_orientation × K_inclination / K_rock

K_soleil = 0.4 + 0.6 × min( 1 , rayonnement_direct / 200 )
```

- **20 mm** : au-delà, l'eau ruisselle.
- **K_soleil** : la nuit ou par temps couvert, le séchage tombe à 40 % ; il est entier à partir de 200 W/m² de rayonnement direct.
- Le rocher est **sec** quand il reste 0,1 mm ou moins. La première heure où c'est le cas donne l'**heure de séchage estimée** ; une pluie prévue d'ici là la repousse.

```
RDI = 10 × exp( −heures_avant_sec / τ )     avec τ = 8h
RDI = 0   s'il pleut, ou si le rocher ne sèche pas avant la fin des prévisions
```

Le moment de la pluie compte donc : sur du calcaire vertical exposé à l'est, par 14 °C, 8 mm tombés il y a 1 h demandent encore environ 2 h de séchage ; tombés il y a 23 h, ils ont disparu. La version 1.0 additionnait la pluie de 24 h et 48 h et donnait la même note dans les deux cas.

### 2.2 Facteur roche K_rock

Ce facteur traduit la capacité de la roche à absorber et retenir l'eau. Plus K_rock est élevé, plus la roche retient l'eau et plus le séchage est lent.

| Roche | K_rock | Comportement | Sites typiques |
|---|---|---|---|
| Granit | 0.7 | Dense, l'eau ruisselle en surface. Sèche très rapidement. | Chamonix, Ailefroide |
| Basalte | 0.8 | Dense. Attention : devient très glissant mouillé. | Eifel, Islande |
| Gneiss | 1.0 | Référence neutre. Comportement intermédiaire. | Freyr, Ailefroide |
| Calcaire | 1.3 | Poreux, nombreuses micro-fissures. Séchage lent (24–48h). | Verdon, Kalymnos |
| **Grès** | **1.5** | **Très poreux ET fragile mouillé. Ne jamais grimper sur grès humide !** | Fontainebleau, Saxe |

### 2.3 Facteur inclinaison K_inclination

L'inclinaison détermine la façon dont l'eau s'écoule sur la paroi. Un déversant est naturellement protégé de la pluie et l'eau en tombe immédiatement par gravité. Une dalle retient l'eau en surface comme un plateau incliné.

```
K_inclination = 0.5 + 1.5 × sigmoid( (angle − 90°) / 30° )
```

| Angle | Type | K_inclination |
|---|---|---|
| 0° – 60° | Dalle | ~0.50 – 0.75 |
| 90° | Vertical | ~1.15 |
| 120° | Déversant modéré | ~1.75 |
| 130°+ | Déversant prononcé | ~1.90 |

### 2.4 Facteur orientation K_orientation

L'orientation détermine la quantité d'ensoleillement direct reçu par la paroi, principal moteur de l'évaporation. Une paroi sud est exposée au soleil toute la journée, une paroi nord peut rester dans l'ombre en permanence en hiver.

```
K_orientation = 1.15 + 0.65 × cos( azimuth − 180° )
```

| Orientation | Azimut | K_orientation | Temps de séchage relatif |
|---|---|---|---|
| Nord | 0° | **0.50** | 3.6× plus lent que Sud |
| Nord-Est / Nord-Ouest | 45° / 315° | 0.81 | 2.2× plus lent que Sud |
| Est / Ouest | 90° / 270° | 1.15 | Référence |
| Sud-Est / Sud-Ouest | 135° / 225° | 1.61 | 1.4× plus rapide que Est |
| Sud | 180° | **1.80** | 3.6× plus rapide que Nord |

### 2.5 Taux d'évaporation E_evaporation

Le taux d'évaporation quantifie la vitesse à laquelle l'humidité quitte la surface du rocher. Il est basé sur une simplification de la formule de Penman, utilisant le **déficit de saturation** (différence entre température de l'air et point de rosée) comme indicateur de la capacité de l'air à absorber de la vapeur d'eau.

```
E_evaporation = 0.15 × (T_air − T_rosée) × (1 + V_vent / 10)   [mm/h]
```

- `T_air − T_rosée` = déficit de saturation [°C] — moteur thermodynamique de l'évaporation
- `V_vent` en km/h — la convection forcée multiplie le taux d'évaporation
- Valeur minimale garantie de **0.05 mm/h** pour éviter une division par zéro en cas d'air saturé (brouillard dense)

---

## 3. FI — Friction Index (poids 30%)

La friction sur le rocher est déterminée par les propriétés mécaniques du caoutchouc des chaussons d'escalade en contact avec la roche. Deux facteurs physiques dominent : la **température** (qui modifie l'élasticité du caoutchouc) et l'**humidité** (qui crée un film d'eau réducteur d'adhérence).

```
FI = √( f_T × f_HR )     [moyenne géométrique]
```

La moyenne géométrique pénalise fortement si l'un des facteurs est très bas — par exemple f_T=2 et f_HR=10 donne FI=4.5 et non 6.

### 3.1 Score température f_T

Le caoutchouc des chaussons a une zone de fonctionnement optimale autour de **13°C**. En dessous, il se rigidifie et les doigts s'engourdissent. Au-dessus, il ramollit excessivement. La gaussienne asymétrique modélise une tolérance plus grande au froid qu'à la chaleur.

```
f_T = 10 × exp( −(T_rocher − 13)² / (2σ²) )

σ = 12°C  si T_rocher < 13°C   (tolérance au froid plus grande)
σ = 8°C   si T_rocher > 13°C   (dégradation plus rapide à la chaleur)
```

La température de surface du rocher suit l'air avec retard, chauffe au soleil et se refroidit à l'ombre :

```
T_rocher = T_air_lissée + min( 10 , R_paroi × 0.010 ) − refroidissement

R_paroi = rayonnement direct × cos(écart d'azimut soleil-paroi) × sin(hauteur du soleil), lissé
refroidissement = min( 3 , (0.6 + (100 − HR)/100 + 0.8 × min(1, V/25) + 0.3 × pluie) × (1 − min(1, R_paroi/250)) )
```

Le lissage est une moyenne sur l'heure en cours et les 4 précédentes, avec une demi-vie de 2 h : c'est l'inertie thermique du rocher.

### 3.2 Score humidité f_HR

L'humidité relative de l'air indique la quantité de vapeur d'eau en suspension. Au-delà d'un certain seuil, un film microscopique d'eau se dépose sur les prises et les semelles, réduisant drastiquement la friction.

```
f_HR = max( 0 ,  (90 − HR%) / 40 ) × 10
```

| HR (%) | f_HR | Ressenti |
|---|---|---|
| < 40% | 10 | Air très sec, friction maximale |
| 50% | 10 | Conditions idéales |
| 60% | 7.5 | Légère dégradation, encore bon |
| 75% | 3.75 | Friction sensiblement réduite |
| 85% | 1.25 | Prises "qui suintent", très mauvais |
| ≥ 90% | **0** | Rocher potentiellement mouillé |

### 3.3 Règle condensation

La condensation se produit quand la surface du rocher est plus froide que le point de rosée de l'air ambiant : typiquement, un redoux humide sur un rocher resté froid. Un air humide seul ne suffit pas (il est déjà pénalisé par f_HR).

```
Si  T_rocher ≤ T_rosée  :   f_T = min(f_T, 2)   ET   f_HR = min(f_HR, 2)
```

Le point de rosée est calculé par la **formule de Magnus-Tetens** :

```
γ = ln(HR/100) + 17.625 × T / (243.04 + T)
DewPoint = 243.04 × γ / (17.625 − γ)
```

---

## 4. CI — Comfort Index (poids 20%)

Le Comfort Index évalue les conditions de pratique du point de vue humain, indépendamment de l'état du rocher. Un grimpeur inconfortable (froid, vent, surchauffe) performe moins bien et prend davantage de risques.

```
CI = thermique × 0.40  +  vent × 0.35  +  soleil × 0.25
```

### 4.1 Température ressentie — Wind Chill NOAA (2001)

La formule wind chill de la NOAA tient compte de l'effet refroidissant du vent sur la peau exposée. Elle est valide pour T < 10°C et V > 4.8 km/h.

```
T_ressentie = 13.12 + 0.6215×T − 11.37×V^0.16 + 0.3965×T×V^0.16
```

Exemples de températures ressenties :

| T_air | Vent 0 km/h | Vent 20 km/h | Vent 40 km/h | Vent 60 km/h |
|---|---|---|---|---|
| 10°C | 10°C | 6°C | 3°C | 1°C |
| 0°C | 0°C | −7°C | −12°C | −15°C |
| −10°C | −10°C | −20°C | −26°C | −30°C |

Le score thermique résultant utilise une interpolation linéaire par paliers :

| T_ressentie | Score thermique |
|---|---|
| < −10°C | 0 |
| −10°C à 0°C | 1 – 5 |
| 0°C à 10°C | 5 – 9 |
| 10°C à 22°C | **10** (optimal) |
| 22°C à 30°C | 6 – 10 |
| 30°C à 38°C | 2 – 6 |
| > 38°C | 1 |

### 4.2 Score vent

Le vent affecte le confort, la sécurité et la technique en paroi. Au-delà de 60 km/h, il devient dangereux. Le score est modulé par l'**exposition intrinsèque du site**.

| Vent effectif (km/h) | Score vent | Impact |
|---|---|---|
| 0 – 10 | 10 | Calme, idéal |
| 10 – 25 | 8 – 10 | Légère brise, agréable en été |
| 25 – 40 | 5 – 8 | Brise fraîche, perturbant |
| 40 – 60 | 2 – 5 | Vent fort, inconfortable |
| > 60 | **0 – 2** | Dangereux en paroi |

**Facteur d'exposition du site :**

| Exposition | Facteur multiplicateur | Exemples |
|---|---|---|
| sheltered (abrité) | × 0.4 | Fond de gorge, forêt, falaise encaissée |
| moderate (standard) | × 1.0 | Falaise classique, mi-versant |
| exposed (exposé) | × 1.5 | Arête, sommet, paroi haute montagne |

### 4.3 Ensoleillement de la paroi

L'ensoleillement a un effet ambivalent : bénéfique en hiver (chauffe le rocher et le grimpeur) et pénalisant en été (surchauffe). Le seuil est modulé par la température de l'air. Les heures de soleil direct sur la paroi sont calculées par le module astronomique (section 6).

```
Si T < 15°C  :  sun_score = min(10,  sun_hours / 6 × 10)     [plus de soleil = mieux]
Si T > 25°C  :  sun_score = max(0,  10 − sun_hours × 1.5)    [moins de soleil = mieux]
```

Interpolation linéaire entre 15°C et 25°C.

---

## 5. SI — Stability Index (poids 15%)

Le Stability Index évalue le risque de dégradation météo sur la journée. En montagne, une belle matinée peut être suivie d'orages l'après-midi si l'instabilité convective est forte.

```
SI = rain_score × 0.60  +  thermal_amplitude_score × 0.40
```

| Sous-indicateur | Poids | Formule |
|---|---|---|
| rain_score | 60% | `max(0, 10 − P_probability% / 10)` |
| thermal_amplitude_score | 40% | 10 si Δ<8°C, décroissance vers 0 à Δ>15°C |

**Score d'amplitude thermique :**

| Amplitude (T_max − T_min) | Score | Signification météo |
|---|---|---|
| < 8°C | 10 | Masse d'air stable, temps établi |
| 8 – 12°C | 5 – 10 | Quelques cumulus possibles l'après-midi |
| 12 – 15°C | 3 – 5 | Instabilité notable, risque orageux |
| > 15°C | 0 – 3 | Fort risque convectif, orages probables en montagne |

> ⚠️ **Règle orage** : si `weather_code` vaut **95 ou plus** (orage, code WMO) dans l'heure ou les 6 h qui suivent, `thunderstormAlert = true` et **CCS est forcé à 0**. Dans la prévision du jour, un orage entre 7 h et 20 h met la journée entière à 0, même si le reste est beau (aujourd'hui, un orage déjà passé ne compte plus). Cette règle est non négociable.
>
> `thunderstorm_probability` n'est pas utilisée : Open-Meteo la renvoie toujours vide en France.

---

## 6. Calculs d'astronomie solaire

Le module solaire calcule les heures d'ensoleillement direct sur la paroi sans dépendance externe — toute la physique est implémentée from scratch.

### 6.1 Déclinaison solaire — Spencer (1971)

La déclinaison δ est l'angle entre le plan de l'équateur et la direction Terre-Soleil. Elle varie de −23.5° (solstice d'hiver) à +23.5° (solstice d'été). Précision : ±0.01°.

```
γ = 2π × (JourDeLAnnée − 1) / 365

δ = 0.396372 − 22.913·cos(γ) + 4.025·sin(γ)
          − 0.387·cos(2γ) + 0.052·sin(2γ)
          − 0.155·cos(3γ) + 0.085·sin(3γ)
```

### 6.2 Lever / Coucher de soleil — NOAA

L'angle horaire H₀ au lever/coucher vérifie l'équation suivante, où −0.8333° correspond au centre du disque solaire à l'horizon (0° géométrique + correction de réfraction atmosphérique standard) :

```
cos(H₀) = ( sin(−0.8333°) − sin(φ)·sin(δ) ) / ( cos(φ)·cos(δ) )

Lever   = Midi_solaire − H₀ × 4 min/degré
Coucher = Midi_solaire + H₀ × 4 min/degré
```

### 6.3 Équation du temps

Correction de l'écart entre temps solaire moyen et temps solaire vrai (amplitude max ±16 min) :

```
b = 2π × (JourDeLAnnée − 81) / 364
EquationDuTemps = 9.87·sin(2b) − 7.53·cos(b) − 1.5·sin(b)   [minutes]
```

### 6.4 Ensoleillement de la paroi

La paroi reçoit du soleil direct quand l'azimut solaire est dans son demi-cercle. Un balayage toutes les **15 minutes** de lever à coucher permet de calculer la fenêtre exacte.

```
Condition d'ensoleillement : |α_soleil − α_paroi|  <  90°  (modulo 360°)
```

La position du soleil à chaque instant est calculée par trigonométrie sphérique :

```
sin(élévation) = sin(φ)·sin(δ) + cos(φ)·cos(δ)·cos(H)
cos(azimut)    = ( sin(δ) − sin(φ)·sin(élévation) ) / ( cos(φ)·cos(élévation) )
```

---

## 7. Données météo — Open-Meteo

L'API **Open-Meteo** (https://open-meteo.com) fournit les données météorologiques. Elle est gratuite, sans clé API, avec une résolution spatiale de ~1 km basée sur les modèles ERA5 + ICON/GFS.

| Variable | Résolution | Utilisation dans DryBeta |
|---|---|---|
| `temperature_2m` | Horaire | Score friction f_T, comfort thermique, évaporation |
| `relative_humidity_2m` | Horaire | Score friction f_HR, calcul point de rosée |
| `precipitation` | Horaire (7 jours passés) | Suivi de l'eau restante pour le RDI |
| `precipitation_probability` | Horaire | rain_score du SI |
| `weather_code` | Horaire | Déclencheur de l'alerte orage (≥ 95) |
| `wind_speed_10m` | Horaire | Score vent CI, taux d'évaporation RDI |
| `direct_radiation` | Horaire | T_rocher pour FI, K_soleil pour le séchage |
| `temperature_2m_max/min` | Quotidienne | Amplitude thermique pour SI |

---

## 8. Référence des paramètres d'entrée

| Paramètre | Type | Plage | Description |
|---|---|---|---|
| `latitude` | float64 | [−90, 90] | Latitude GPS du pied de la paroi |
| `longitude` | float64 | [−180, 180] | Longitude GPS |
| `altitude` | float64 | [0, 8850] | Altitude en mètres (optionnel) |
| `wall_azimuth` | float64 | [0, 360] | Orientation de la paroi en degrés (0=Nord, 90=Est, 180=Sud, 270=Ouest) |
| `wall_angle` | float64 | [0, 150] | Inclinaison : 0=dalle horizontale, 90=vertical, >90=déversant |
| `rock_type` | enum | 5 valeurs | `limestone` \| `granite` \| `sandstone` \| `gneiss` \| `basalt` |
| `wind_exposure` | enum | 3 valeurs | `sheltered` \| `moderate` \| `exposed` |
| `target_time` | ISO 8601 | optionnel | Date/heure cible (UTC). Défaut : maintenant. |

### Exemple de requête

```bash
curl -X POST http://localhost:8080/api/v1/score \
  -H "Content-Type: application/json" \
  -d '{
    "latitude":      45.9237,
    "longitude":     6.8694,
    "altitude":      1200,
    "wall_azimuth":  180,
    "wall_angle":    90,
    "rock_type":     "limestone",
    "wind_exposure": "moderate"
  }'
```

---

## 9. Interprétation et cas limites

### Facteur limitant

Lorsque le CCS est inférieur à 8, DryBeta identifie automatiquement le facteur limitant principal (l'indicateur avec le score le plus bas) et le mentionne dans le champ `summary` de la réponse. Cela permet au grimpeur de comprendre immédiatement ce qui pénalise les conditions.

### Cas limites notables

| Situation | Comportement |
|---|---|
| Orage prévu dans les 6 h (`weather_code` ≥ 95) | CCS = 0 forcé, rating = `dangerous`, alerte dans summary |
| Grès mouillé récemment | RDI ≈ 0–1. Le grès est aussi mécaniquement fragile mouillé (hold breakage) |
| Paroi déversante après forte pluie | K_inclination élevé → RDI meilleur qu'une dalle, grimpe quasi normale possible |
| Condensation (T_rocher ≤ T_rosée) | FI plafonné à ~2. Le rocher peut être sec en profondeur mais les prises condensent |
| Hiver en paroi nord, haute altitude | CI bas (froid+vent), RDI potentiellement bon si pas de pluie récente |
| Canicule, paroi sud l'été | FI dégradé (rocher >35°C), CI pénalisé, RDI excellent → grimper tôt le matin |

### Calibration et évolutions futures

Les constantes τ = 8h (décroissance RDI), σ = 12°C/8°C (gaussienne FI) et les facteurs K_rock ont été établis par calibration empirique. Les seuils de la version 1.1 (20 mm, 40 % sans soleil, pire indicateur + 2, plafonds 4 et 2) sont un premier réglage, pas encore vérifié sur le terrain. Un système de feedback permettrait d'affiner ces paramètres site par site : l'utilisateur note les conditions réelles observées, le modèle s'ajuste en minimisant l'écart entre CCS prédit et conditions observées.

---

*DryBeta — Méthode de calcul v1.1 · Données météo : Open-Meteo (CC BY 4.0) · Modèles solaires : Spencer (1971), NOAA*

# DryBeta — Documentation de la méthode de calcul

> Climbing Condition Score — Algorithme v2.0

Code : `lib/services/scoring.dart` (point d'entrée) et `lib/services/scoring/` (un fichier par partie).

Les constantes de cette version sont un **premier réglage**, à confronter à ce qu'on constate en falaise.

---

## 1. La note (CCS)

Quatre indicateurs, chacun entre 0 et 10, puis des plafonds :

```
CCS = RDI × p_sécheresse + FI × p_adhérence + CI × p_confort + SI × p_stabilité

puis, dans cet ordre :
  plafond par indicateur             :  CCS ≤ indicateur + 2 × poids_de_référence / poids_du_profil
  s'il pleut (> 0,1 mm)              :  CCS − 4, et 2 au plus
  rocher mouillé (sec dans > 1 h)    :  4 au plus ; 2 au plus si séchage > 4 h
  orage dans les 6 h                 :  CCS = 0
  heure creuse (6 h, 21 h : × 0,5 ; nuit : × 0)
```

Le plafond évite qu'une moyenne rattrape un critère rédhibitoire. Pour le profil Intermédiaire, il vaut « indicateur + 2 » ; plus un critère compte pour un profil, plus il plafonne la note.

> ⚠️ **RÈGLE ABSOLUE** — Orage prévu (`weather_code` ≥ 95) dans l'heure ou les 6 h qui suivent : **CCS = 0**, quels que soient le profil et les autres critères.

| Score | Rating | Signification |
|---|---|---|
| 8 – 10 | `excellent` | Conditions parfaites |
| 6 – 8 | `good` | Bonnes conditions |
| 4 – 6 | `fair` | Acceptable, vigilance |
| 2 – 4 | `poor` | Conditions dégradées |
| 0 – 2 | `dangerous` | Ne pas grimper (toujours ce rating en cas d'orage) |
| — | `wet` | Rocher mouillé, avec l'heure de séchage estimée |

### 1.1 Poids par profil

| Profil | Sécheresse | Adhérence | Confort | Stabilité | Tolérance au froid et au chaud |
|---|---|---|---|---|---|
| Débutant | 30 % | 25 % | 30 % | 15 % | −2 °C |
| **Intermédiaire** (défaut, référence) | 35 % | 30 % | 20 % | 15 % | 0 |
| Confirmé | 40 % | 35 % | 15 % | 10 % | +3 °C |
| Bloc | 30 % | 50 % | 15 % | 5 % | +3 °C |
| Grande voie | 30 % | 25 % | 15 % | 30 % | 0 |

### 1.2 Ajustement par saison

| | Hiver (déc.–fév.) | Printemps, automne | Été (juin–août) |
|---|---|---|---|
| Poids de la sécheresse | −5 points | — | — |
| Poids du confort | +10 points | — | — |
| Poids de l'adhérence | — | — | +5 points |
| Température idéale du rocher | 8 °C | 13 °C | 15 °C |
| Écart d'humidité toléré (FI) | 30 | 35 | 35 |
| Début de la gêne due au froid | 5 °C ressentis | 10 °C | 10 °C |
| Pénalité du soleil par temps chaud | × 1 | × 1 | × 1,5 |

Les poids sont ensuite ramenés à un total de 100 %.

### 1.3 Plusieurs orientations

Séchage, soleil et vent sont calculés pour chaque orientation du site, puis moyennés selon la part des voies : champ facultatif `sector_distribution` du site, par exemple `{"sud": 70, "ouest": 30}`. Sans lui, parts égales. Aucun site ne l'a encore.

---

## 2. RDI — Sécheresse

### 2.1 L'eau, heure par heure

Deux réserves sont suivies sur les 7 jours passés et toute la prévision :

```
surface(h) = min( 20 , reste(h−1) + pluie(h) )                                [mm]
reste(h)   = max( 0 , surface(h) − séchage(h) )                               [mm]
massif(h)  = massif(h−1) × 0,8^(1/24) + min( 5 , pluie(h) )                   [mm]

séchage(h) = E × K_soleil × K_orientation × K_inclination / K_rock
E          = max( 0,05 , 0,15 × (T_air − T_rosée) × (1 + vent/10) )           [mm/h]
K_soleil   = 0,4 + 0,6 × min( 1 , rayonnement_direct / 200 )
```

- L'heure h va de h à h + 1. La pluie qui y tombe la mouille tout entière ; son séchage ne compte que pour l'heure suivante.
- **Surface** : au-delà de 20 mm, l'eau ruisselle. Elle sèche en heures.
- **Massif** : il perd 20 % par jour ; au-delà de 5 mm/h, l'eau n'y entre pas. Au-dessus de **20 mm**, il suinte : le rocher compte comme mouillé même si sa surface est sèche.
- Le rocher est **sec** quand la surface garde 0,1 mm au plus et que le massif ne suinte pas. La première heure où c'est le cas donne l'heure de séchage ; une pluie prévue d'ici là la repousse.

### 2.2 La note

```
RDI = 10 − 1,5 h                    si h ≤ 2       (h : heures avant un rocher sec)
RDI = 7 × exp( −(h − 2) / 10 )      si h ≤ 12
RDI = 2,5 × exp( −(h − 12) / 20 )   au-delà
RDI = 0   s'il pleut, ou si le rocher ne sèche pas avant la fin des prévisions
```

### 2.3 Roche : K_rock

| Roche | K_rock | Comportement | Sites typiques |
|---|---|---|---|
| Granit | 0.7 | Dense, l'eau ruisselle en surface. Sèche très rapidement. | Chamonix, Ailefroide |
| Basalte | 0.8 | Dense. Attention : devient très glissant mouillé. | Eifel, Islande |
| Gneiss | 1.0 | Référence neutre. Comportement intermédiaire. | Freyr, Ailefroide |
| Calcaire | 1.3 | Poreux, nombreuses micro-fissures. Séchage lent (24–48h). | Verdon, Kalymnos |
| **Grès** | **1.5** | **Très poreux ET fragile mouillé. Ne jamais grimper sur grès humide !** | Fontainebleau, Saxe |

### 2.4 Inclinaison : K_inclination

```
K_inclination = 0.5 + 1.5 × sigmoid( (angle − 90°) / 30° )
```

| Angle | Type | K_inclination |
|---|---|---|
| 0° – 60° | Dalle | ~0.50 – 0.75 |
| 90° | Vertical | ~1.15 |
| 120° | Déversant modéré | ~1.75 |
| 130°+ | Déversant prononcé | ~1.90 |

### 2.5 Orientation : K_orientation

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

---

## 3. FI — Adhérence

Distance au point idéal, en température du rocher et en humidité :

```
FI = 10 × exp( −( ((T_rocher − T_idéale) / 15)² + ((HR − 45) / écart_humidité)² ) ) × facteur_roche

condensation (T_rocher ≤ T_rosée)   :  × 0,3
pluie                               :  FI = 0,5
```

| Roche | Facteur d'adhérence | Demi-vie de la chaleur |
|---|---|---|
| Granit | 1,05 | 2,5 h |
| Gneiss | 1,00 | 2,2 h |
| Basalte | 0,95 | 2,5 h |
| Calcaire | 0,95 | 2,0 h |
| Grès | 0,90 | 1,5 h |

### 3.1 Température du rocher

```
T_rocher = T_air_lissée + min( 10 , R_paroi × 0,010 ) − refroidissement

R_paroi = rayonnement direct × cos(écart d'azimut soleil-paroi) × sin(hauteur du soleil), lissé
refroidissement = min( 3 , (0,6 + (100 − HR)/100 + 0,8 × min(1, vent/25) + 0,3 × pluie) × (1 − min(1, R_paroi/250)) )
```

Le lissage couvre l'heure en cours et les 4 précédentes, selon la demi-vie de la roche.

### 3.2 Point de rosée (Magnus-Tetens)

```
γ = ln(HR/100) + 17.625 × T / (243.04 + T)
DewPoint = 243.04 × γ / (17.625 − γ)
```

---

## 4. CI — Confort

```
CI = thermique × 0,45 + vent × 0,30 + soleil × 0,25
```

- **Thermique** : part du ressenti d'Open-Meteo (`apparent_temperature`, qui compte vent, humidité et soleil). Note entière du début de la gêne due au froid (tableau 1.2) jusqu'à 22 °C, puis 6 à 30 °C et 2 à 38 °C . À 10 °C sous le seuil de froid, elle vaut 5 ; à 20 °C sous, 1. La tolérance du profil décale les deux bords. Si le ressenti manque, formule NOAA 2001 (T < 10 °C, vent > 4,8 km/h) :

```
T_ressentie = 13.12 + 0.6215×T − 11.37×V^0.16 + 0.3965×T×V^0.16
```

- **Vent** : vitesse × exposition du site × effet de face (1 si le vent frappe la paroi, 0,5 si elle est à l'abri). 10 jusqu'à 10 km/h, 8 à 25, 5 à 40, 2 à 60, 0 à 80.

| Exposition | Facteur multiplicateur | Exemples |
|---|---|---|
| sheltered (abrité) | × 0.4 | Fond de gorge, forêt, falaise encaissée |
| moderate (standard) | × 1.0 | Falaise classique, mi-versant |
| exposed (exposé) | × 1.5 | Arête, sommet, paroi haute montagne |

- **Soleil** : heures de soleil sur la paroi, réduites par les nuages. Bienvenu sous 15 °C (`heures / 6 × 10`), gênant au-dessus de 25 °C (`10 − heures × 1,5`), mélange des deux entre. Au-delà de 5, chaque point d'indice UV retire un point aux voies au soleil.

---

## 5. SI — Stabilité

```
SI = note(6 h) × 0,5 + note(12 h) × 0,3 + note(24 h) × 0,2

note(période) = 10 − probabilité de pluie maximale / 10
                2 au plus si un orage y est prévu ou pressenti
```

- **Orage pressenti** : air très instable (`cape` ≥ 800 J/kg) et probabilité de pluie ≥ 40 %. Il baisse la note et déclenche un avertissement, plus ferme pour le profil Grande voie, mais ne met pas la note à 0.
- **Tendance** : probabilité moyenne de pluie des 6 h qui viennent contre les 6 suivantes. 15 points d'écart ou plus : dégradation ou amélioration, « probable » à partir de 30 points, « possible » en dessous.
- Dans la prévision du jour, un orage prévu entre 7 h et 20 h met la journée entière à 0 (un orage déjà passé ne compte plus).
- `thunderstorm_probability` n'est pas utilisée : Open-Meteo la renvoie toujours vide en France.

### Meilleur créneau

Jour par jour, du lever au coucher du soleil, arrondis à l'heure, entre 7 h et 21 h (aujourd'hui, les heures passées ne comptent plus) : les heures qui entourent la meilleure note, à une demi-note près. Aucun créneau si la meilleure note est sous 4, ou si un orage est prévu ce jour-là. La note du jour est celle de sa meilleure heure (`lib/services/site_forecast.dart`).

---

## 6. Calculs d'astronomie solaire

Le module solaire calcule les heures d'ensoleillement direct sur la paroi sans dépendance externe — toute la physique est implémentée from scratch. Heures et dates sont celles de Paris, comme la météo reçue, quel que soit le fuseau du téléphone (`lib/utils/site_time.dart`).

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

L'API [Open-Meteo](https://open-meteo.com) est gratuite et sans clé. L'application demande 7 jours passés et 16 à venir : pas besoin de garder l'historique de pluie sur le téléphone.

Open-Meteo date la pluie, son risque et le rayonnement par l'heure **qui se termine** : la valeur de 15 h couvre 14 h à 15 h. `lib/services/weather.dart` les avance d'une heure, pour que « 14 h » décrive partout ce qui se passe de 14 h à 15 h.

| Variable horaire | Utilisation |
|---|---|
| `temperature_2m`, `relative_humidity_2m` | Séchage, température du rocher, condensation, adhérence |
| `precipitation` | Eau à la surface et dans le massif |
| `apparent_temperature` | Confort thermique |
| `wind_speed_10m`, `wind_direction_10m` | Séchage, confort |
| `direct_radiation` | Séchage, température du rocher |
| `cloud_cover`, `uv_index` | Soleil sur la paroi |
| `precipitation_probability`, `weather_code`, `cape` | Stabilité, orage |

---

## 8. Ce que change la version 2

Calcaire vertical exposé à l'est, ciel sans nuage, toutes heures identiques :

| Journée | v1.1 | Débutant | Interm. | Confirmé | Bloc | Grande voie |
|---|---|---|---|---|---|---|
| Printemps, sec, 13 °C | 9,8 | 9,6 | 9,5 | 9,5 | 9,3 | 9,5 |
| Avril, 5 °C, 45 %, vent 40 km/h | 8,1 | 7,1 | 8,1 | 8,2 | 7,7 | 8,4 |
| Janvier, 5 °C, 70 % | 8,1 | 6,8 | 6,4 | 6,1 | 5,6 | 6,8 |
| Juillet, 28 °C, plein soleil | 5,3 | 6,0 | 5,6 | 5,3 | 4,8 | 6,0 |
| 8 °C, 85 %, pluie la veille | 5,4 | 4,7 | 4,3 | 4,0 | 3,5 | 4,7 |
| 8 mm tombés il y a 2 h | 4,0 | 4,0 | 4,0 | 4,0 | 4,0 | 4,0 |
| Averses probables (60 %) | 8,4 | 6,0 | 6,0 | 7,0 | 9,1 | 5,0 |

### Écarts avec la demande de refonte

Voir l'en-tête de [ccs_refactor_prompt.md](ccs_refactor_prompt.md).

---

*Données météo : Open-Meteo (CC BY 4.0) · Modèles solaires : Spencer (1971), NOAA*

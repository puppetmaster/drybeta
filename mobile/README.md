# DryBeta

Conditions de grimpe des falaises de Bourgogne-Franche-Comté : une note sur 10 par site, à partir de la météo d'Open-Meteo.

- Méthode de calcul : [docs/DryBeta_Methode_Calcul.md](docs/DryBeta_Methode_Calcul.md)
- Publier une version : [../docs/PUBLICATION.md](../docs/PUBLICATION.md)

Flutter 3.41.6, avec fvm :

```bash
fvm flutter test
```

```bash
fvm flutter run
```

« Ma position » n'existe que sur Android : [Locator.kt](android/app/src/main/kotlin/com/cadoles/drybeta/meteogrimpe_app/Locator.kt) lit la localisation du système, sans les services Google.

## Licence

DryBeta est un logiciel libre, distribué sous licence GNU GPL version 3 ou, à votre choix, toute version ultérieure (`GPL-3.0-or-later`), sans aucune garantie : texte complet dans [LICENSE](../LICENSE). Les bibliothèques utilisées gardent leur propre licence.

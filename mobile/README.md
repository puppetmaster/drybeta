# DryBeta

La météo là où tu es, et les conditions de grimpe des falaises de Bourgogne-Franche-Comté : une note sur 10 par site, à partir de la météo d'Open-Meteo.

- Méthode de calcul : [docs/DryBeta_Methode_Calcul.md](docs/DryBeta_Methode_Calcul.md)
- Publier une version : [../docs/PUBLICATION.md](../docs/PUBLICATION.md)

Flutter 3.41.6, avec fvm :

```bash
fvm flutter test
```

```bash
fvm flutter run
```

« Autour de moi » et la météo là où tu es n'existent que sur Android : [Locator.kt](android/app/src/main/kotlin/io/github/puppetmaster/drybeta/Locator.kt) lit la localisation du système, sans les services Google.

## Licence

DryBeta est un logiciel libre, distribué sous licence GNU GPL version 3 ou, à votre choix, toute version ultérieure (`GPL-3.0-or-later`), sans aucune garantie : texte complet dans [LICENSE](../LICENSE). Les bibliothèques utilisées gardent leur propre licence, comme la police Archivo ([SIL OFL 1.1](assets/fonts/Archivo-OFL.txt)).

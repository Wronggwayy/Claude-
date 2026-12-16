# Neon Fidelity — Cyberpunk 2077

Mod graphique **« vanilla+ »** : il pousse la qualité de rendu au-delà du
préréglage *Ultra / Psycho* du jeu **sans changer la direction artistique**.

| Ce que le mod fait | Ce que le mod ne fait **pas** |
|---|---|
| Ombres nettes plus loin, plus de petits objets qui projettent une ombre | Pas de ReShade, pas de filtre ni de LUT de couleur |
| Ombres réelles pour la végétation lointaine | Pas de remplacement de textures |
| Étalonnage plus précis (moins de banding sur les néons et le ciel) | Pas de retouche de l'éclairage des personnages |
| Moins de pop-in (module optionnel) | Pas de changement de météo ni de gameplay |
| PNJ et voitures visibles plus loin dans les reflets RT (module optionnel) | Aucune dépendance (ni CET, ni REDmod) |

Le mod n'est fait que de fichiers `.ini` lus par le moteur au lancement.
Chaque ligne indique la valeur vanilla entre parenthèses, donc tout est
lisible et réversible.

## Contenu

```
NeonFidelity/
├── engine/config/platform/pc/
│   └── neon_fidelity.ini            ← module de base (tout le monde)
└── optional/
    ├── pop-in/…/neon_fidelity_popin.ini   ← moins de pop-in (SSD + bon CPU)
    └── raytracing/…/neon_fidelity_rt.ini  ← uniquement si RT / PT activé
```

## Installation

1. Ouvrez le dossier du jeu (Steam : clic droit → *Gérer* → *Parcourir les
   fichiers locaux* ; GOG : *Gérer l'installation* → *Afficher le dossier*).
2. Copiez le dossier `engine` de `NeonFidelity` à la racine du jeu
   (là où se trouvent déjà `bin`, `archive` et `engine`). Acceptez la fusion.
3. *(Optionnel)* Faites de même avec le dossier `engine` de
   `optional/pop-in` et/ou `optional/raytracing`.
4. Lancez le jeu et appliquez les réglages ci-dessous.

Résultat attendu :

```
Cyberpunk 2077/engine/config/platform/pc/neon_fidelity.ini
Cyberpunk 2077/engine/config/platform/pc/neon_fidelity_popin.ini   (optionnel)
Cyberpunk 2077/engine/config/platform/pc/neon_fidelity_rt.ini      (optionnel)
```

**Désinstallation :** supprimez ces fichiers `neon_fidelity*.ini`. Aucun
fichier du jeu n'est modifié ; vos sauvegardes ne sont pas concernées.

> Avec Vortex ou Mod Organizer 2, installez le zip produit par
> `package.sh` comme un mod normal.

## Réglages en jeu recommandés

Le mod complète les options du menu, il ne les remplace pas. Pour un rendu
maximal fidèle au vanilla :

| Option | Valeur |
|---|---|
| Préréglage | Ultra (rasterisation), RT Ultra, ou RT Overdrive (PT) |
| Résolution des textures | Haute |
| Qualité des niveaux de détail (LOD) | Haute |
| Ombres en cascade (portée / résolution) | Haute / Haute |
| Résolution des ombres lointaines | Haute |
| Brouillard volumétrique / nuages | Ultra / Ultra |
| Réflexions en espace écran | Psycho (sans RT) |
| Qualité des miroirs | Haute |
| Diffusion souterraine, occlusion ambiante | Haute |
| Précision des couleurs | Haute |
| Filtrage anisotrope | 16 |
| Ombres de contact, mise à jour des tangentes faciales | Activées |
| Mise à l'échelle | DLSS Qualité / DLAA, FSR 3 / XeSS Qualité, ou natif |
| Ray Reconstruction (NVIDIA, RT/PT) | Activée |
| Grain, aberration chromatique, flou de mouvement, profondeur de champ | Au goût — ce sont des choix artistiques du jeu, le mod n'y touche pas |

### Quel module pour quelle config ?

| Votre machine | Modules |
|---|---|
| GPU milieu de gamme, sans RT | base |
| GPU haut de gamme, sans RT, SSD | base + pop-in |
| RT Ultra / Psycho | base + pop-in + raytracing |
| Path tracing (RTX 4080 / 5070 Ti ou mieux) | base + pop-in + raytracing |

## Coût en performances (ordre de grandeur)

- **Base :** quelques % d'images par seconde en ville, davantage dans les
  Badlands à cause des ombres de végétation. Pour gagner du temps de
  calcul, mettez `DistantShadowsForceFoliageGeometry = false`.
- **Pop-in :** surtout du CPU et du disque ; à-coups possibles sur un CPU
  4–6 cœurs ou un disque dur mécanique.
- **Raytracing :** dépend de la densité de la scène (foule, trafic).

Ces chiffres sont indicatifs : mesurez sur votre machine (voir ci-dessous).

## Tester proprement

1. Faites une sauvegarde à un endroit chargé (ex. Kabuki ou Japantown la
   nuit, sous la pluie) et une autre dans les Badlands en journée.
2. Lancez le benchmark intégré ou restez immobile 30 s, **sans** le mod,
   et notez les FPS et faites une capture d'écran.
3. Installez le mod, rechargez la même sauvegarde, refaites la mesure.
4. Comparez les ombres au loin, les câbles et rambardes, les dégradés de
   néons, les reflets dans les flaques.

Si une ligne pose problème, mettez un `;` devant pour la désactiver :
la valeur vanilla s'applique alors.

## Compatibilité

- Conçu pour la **version 2.x** du jeu (Phantom
  Liberty incluse). Les noms de variables peuvent changer avec un patch :
  une variable inconnue est simplement ignorée par le moteur.
- **Incompatible** avec les mods qui règlent les mêmes variables (Ultra+,
  autres packs d'`.ini` d'ombres ou de streaming) : n'en gardez qu'un.
  Si vous en avez deux, c'est le fichier chargé en dernier qui l'emporte.
- Compatible avec les mods de textures, de végétation, de météo et de
  gameplay.

## Construire le zip

```bash
./package.sh
```

Produit `dist/NeonFidelity-<version>.zip` contenant le module de base à la
racine et les modules optionnels dans `optional/`.

## Crédits

Les noms des variables moteur et leurs valeurs vanilla ont été vérifiés
dans les fichiers de configuration publiés par
[Cyberpunk Ultra Plus](https://github.com/sammilucia/cyberpunk-ultra-plus)
(licence MIT). Le choix des valeurs et la philosophie vanilla+ sont propres
à Neon Fidelity.

# Profil : RTX 4070 Ti SUPER + Acer ED270R (1080p 165 Hz)

Réglages établis à partir de l'analyse `tools/ecran.ps1` :

- Écran de jeu : Acer ED270R, 1920×1080, 165 Hz, pas de HDR.
- Écran secondaire : HYTE Y70 Touch (boîtier), 2560×682, 74 Hz.
- CPU : 12 cœurs.

## 1. Windows (à faire une fois)

1. **Écran principal :** l'écran du boîtier était l'écran principal, donc
   Cyberpunk s'ouvrait dessus. Dans *Paramètres > Système > Écran*, cliquez
   sur l'Acer (bouton « Identifier » en cas de doute), puis cochez
   **« Faire de cet écran l'écran principal »**. Si la case est cochée et
   grisée, c'est que l'écran sélectionné est déjà l'écran principal.
2. **Fréquence :** cliquez sur l'écran 2, *Affichage avancé* → vérifiez
   **165 Hz**.

## 2. Écran et pilote NVIDIA (à faire une fois)

1. Dans le menu de l'écran Acer (boutons sous l'écran) : activez
   **FreeSync**.
2. *Panneau de configuration NVIDIA* → **Configurer G-SYNC** :
   - cochez « Activer G-SYNC, G-SYNC Compatible » ;
   - choisissez « Activer pour les modes fenêtré et plein écran » ;
   - sélectionnez l'ED270R et cochez « Activer les paramètres pour le
     modèle d'écran sélectionné ».
3. *Gérer les paramètres 3D* → **Synchronisation verticale : Activé**.

Avec Reflex dans le jeu, les FPS seront alors limités à environ 157,
juste sous les 165 Hz : pas de déchirement d'image, latence minimale.

## 3. Modules Neon Fidelity à installer

**base + raytracing + pop-in**. Avec 12 cœurs, le module pop-in est adapté.

## 4. Réglages dans le jeu

À 1080p, la 4070 Ti SUPER a de la marge : on peut tout mettre au maximum,
path tracing compris.

| Option | Valeur |
|---|---|
| Mode d'affichage | Plein écran ou Fenêtré sans bordure (sur l'ED270R, écran principal) |
| Résolution | 1920×1080 |
| Préréglage | **RT Overdrive** (path tracing) |
| Mise à l'échelle | **DLAA** (DLSS à la résolution native : l'image la plus nette en 1080p) |
| Ray Reconstruction | Activée |
| Frame Generation (DLSS FG) | Activée |
| NVIDIA Reflex | Activé (+ Boost si vous le souhaitez) |
| V-Sync en jeu | Désactivée (gérée par le pilote) |
| Limite de FPS en jeu | Désactivée (Reflex s'en charge) |
| HDR | Désactivé (écran SDR) |
| Textures | Hautes |
| Netteté (si l'option est proposée) | Basse : une netteté forte accentue l'aliasing en 1080p |

Le reste des options graphiques reste au maximum (voir le tableau du
README). Grain, aberration chromatique, flou de mouvement et profondeur de
champ sont des choix artistiques du jeu : réglez-les selon vos goûts.

## 5. Option « encore plus net » : DLDSR

Sur un 27" en 1080p, les pixels sont assez gros : c'est l'anticrénelage
qui limite le plus la finesse de l'image. Avec la marge de la
4070 Ti SUPER, la technique la plus efficace consiste à calculer l'image
en plus haute définition puis à la réduire :

1. *Panneau NVIDIA > Gérer les paramètres 3D* → **Facteurs DSR** : cochez
   **2,25x DL** (2880×1620). Lissage DSR : 30 à 50 %.
2. Dans le jeu : mode **Plein écran**, résolution **2880×1620**.
3. Mise à l'échelle : **DLSS Qualité** à la place de DLAA. Le rendu
   interne est alors en 1080p, puis l'image est reconstruite en 1620p et
   réduite à l'écran.

Résultat : une image nettement plus fine, sur les néons, les câbles et la
végétation, pour un coût de 10 à 20 % de FPS (ordre de grandeur) par
rapport à DLAA. Avec la Frame Generation, vous devriez rester bien
au-dessus de 100 FPS affichés. Si les menus ou l'écran du boîtier se
comportent mal, revenez au réglage DLAA de la section 4.

## Vérifier

Placez-vous dans une rue animée de Japantown la nuit et regardez le
compteur de FPS (*Steam > Paramètres > En jeu > Compteur de FPS*). Si vous
êtes souvent sous 90 FPS affichés, retirez d'abord le module pop-in, puis
mettez `DistantShadowsForceFoliageGeometry = false` dans
`neon_fidelity.ini`.

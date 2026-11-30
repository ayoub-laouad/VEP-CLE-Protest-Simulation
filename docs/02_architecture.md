# 02 — Architecture logicielle

## 1. Principes de découpage

Le modèle de référence `VEP_2025` est réparti sur 13 fichiers avec des dépendances circulaires nombreuses (`items → police_officer → rioter → items`) ; la version PFE précédente tenait au contraire en un seul fichier de 2 919 lignes. Ce projet vise l'équilibre :

- **un module par responsabilité**, six au total ;
- **une seule dépendance circulaire assumée** (`VEP_foule ↔ VEP_police`), inévitable puisque manifestants et policiers se perçoivent mutuellement — c'est la même que `rioter ↔ police_officer` dans le modèle de référence, et GAMA la résout par fusion des modèles ;
- **aucune espèce dans le fichier de paramètres**, qui reste lisible seul ;
- **les expériences hors du modèle**, pour qu'une campagne serveur ne charge aucune interface graphique.

## 2. Graphe d'import

```
                 VEP_parametres.gaml
                 (params, prédicats, émotions, compteurs — aucune espèce)
                          │
                          ▼
                 VEP_environnement.gaml
                 (mur, objet_destructible)
                          │
              ┌───────────┴───────────┐
              ▼                       ▼
      VEP_foule.gaml   ◄──────►   VEP_police.gaml
      (manifestant)               (policier, equipe, unite_arrestation)
              │                       │
              └───────────┬───────────┘
                          ▼
        VEP_scenarios.gaml      VEP_metriques.gaml
        (géométries, ordonnanceur)   (indicateurs, CSV)
                          │
                          ▼
                 simulations/VEP_modele.gaml
                          │
        ┌─────────────────┼─────────────────┬──────────────────┐
        ▼                 ▼                 ▼                  ▼
   EXP_gui.gaml   EXP_batch_figure3   EXP_batch_sensibilite  EXP_batch_theta
```

GAML fusionne les blocs `global` de tous les fichiers importés en **un seul** `global` par simulation. C'est pourquoi les paramètres déclarés dans `VEP_parametres.gaml` sont visibles partout, et pourquoi les réflexes globaux de `VEP_metriques.gaml` s'exécutent bien qu'ils soient déclarés dans un autre fichier.

## 3. Espèces

| Espèce | Fichier | Ordonnancement | Rôle |
|---|---|---|---|
| `mur` | environnement | `schedules: []` | obstacle statique, aucun comportement |
| `objet_destructible` | environnement | par défaut | mobilier urbain, réapparition après 5 min |
| `manifestant` | foule | par l'ordonnanceur | agent BDI/BEN, Algorithme 1 |
| `policier` | police | par l'ordonnanceur | agent BDI/BEN, σ γ α θₚ |
| `equipe` | police | par l'ordonnanceur | couche tactique, dispatch |
| `unite_arrestation` | police | par l'ordonnanceur | agent éphémère, une interpellation |
| `ordonnanceur` | scenarios | par le monde | fixe l'ordre d'activation |

### L'ordonnanceur

```gaml
species ordonnanceur schedules: shuffle(manifestant + policier) + equipe + unite_arrestation;
```

Les quatre espèces de simulation sont déclarées `schedules: []`, donc jamais activées par le monde. L'espèce `ordonnanceur` fixe l'ordre : manifestants et policiers mélangés à chaque cycle, puis les équipes, puis les unités. C'est l'idiome employé par le modèle de référence (où le `schedules: []` était hérité de l'espèce racine `obstacle`).

> **Si rien ne bouge au cycle 1** : commenter les quatre `schedules: []` et la ligne `species ordonnanceur`. Le modèle repasse alors à l'ordonnancement GAMA par défaut (ordre de déclaration des espèces) — au prix du biais que l'ordonnanceur corrige. Voir `docs/05_guide_serveur.md`, section « Première compilation ».

### Suppression de la dépendance circulaire du mobilier

Dans le modèle de référence, `breakable_item.receive_injuries` prévient directement les policiers et les manifestants alentour — d'où l'import circulaire `items → police_officer`. Ici, l'objet ne connaît personne : c'est **l'agresseur** qui appelle `recevoir_coup` puis `diffuser_signalement`. La sémantique est identique (le signalement porte toujours sur le voisinage de la **cible frappée**), la dépendance disparaît.

## 4. Flux d'exécution d'un cycle

```
1. ordonnanceur → manifestants et policiers, ordre mélangé
   ├── manifestant
   │   1. décroissance des émotions        (−0,25 / cycle)
   │   2. perception des événements        (Tableau 1 → croyances)
   │   3. déclenchement des émotions       (événement × état → intensité)
   │   4. contagion émotionnelle           (relais depuis les voisins)
   │   5. mise à jour de L_p               (équation de Rosenberger)
   │   6. Algorithme 1                     (transitions d'état)
   │   7. plan BDI                         (marcher | attaquer | fuir)
   │
   └── policier
       1. perception                       (violents signalés, collègues en difficulté)
       2. dynamique émotionnelle           (σ, γ, α)
       3. posture d'apaisement              (extension, si activée)
       4. plan BDI                         (tenir | protéger | revenir | replier)

2. équipes
   ├── agrégation des signalements des membres
   ├── évaluation des conditions A / B / C et de la tension
   ├── dispatch éventuel d'unités d'arrestation
   └── purge de la mémoire tactique         (article : forget_violent_offenders)

3. unités d'arrestation
   ├── mise à jour du cône de perception
   ├── accumulation des contributions       (+1 par policier à < 0,5 m)
   └── arrestation (15 contributions) ou dissolution (perte de vue > 7 m)

4. objets destructibles → réapparition
5. global → indicateurs, journal, sauvegarde finale
```

## 5. Pilotage des campagnes

Le moteur batch de GAMA explore de façon fiable les **entiers** (via `min/max/step` ou `among:`), mais se comporte mal avec les chaînes et les booléens. Toutes les valeurs métier en sont donc dérivées par des expressions ternaires évaluées à la création de la simulation, donc **après** l'injection des paramètres :

```gaml
int    id_scenario <- 0;
string scenario    <- (id_scenario = 0) ? "nasse" : "defile";

int   id_beta        <- 2;
float CONTAGION_BETA <- (id_beta = 0) ? 0.0 : ((id_beta = 1) ? 0.5 : 1.0);
```

Ajouter un facteur à une campagne consiste donc à ajouter **une ligne `parameter`** dans le fichier `EXP_batch_*.gaml` concerné — jamais à toucher au modèle. Le fichier de résultats enregistre la valeur de tous ces facteurs, ce qui rend chaque ligne auto-descriptive.

## 6. Sorties

| Sortie | Quand | Où |
|---|---|---|
| une ligne de 35 champs | dernier cycle | `resultats/<campagne>_<scenario>.csv` |
| journal de 34 colonnes | toutes les 10 s si `LOG_DETAILLE` | `resultats/journal_<campagne>_<scenario>_<mode>.csv` |

GAMA écrit en mode **append** (`rewrite: false`) : deux campagnes lancées sans nettoyage s'ajoutent dans le même fichier. `scripts/lancer_campagne.sh` archive systématiquement les CSV existants avant de démarrer.

Le modèle de référence écrivait trois CSV **par cycle et par espèce** (des dizaines de gigaoctets pour une campagne). Ici on n'écrit que ce dont l'analyse a besoin : une campagne complète tient dans quelques centaines de kilooctets.

## 7. Correspondance avec le modèle de référence

| Concept | `VEP_2025` | ce projet |
|---|---|---|
| manifestant | `rioter` (982 l.) | `manifestant` |
| policier | `police_officer` (276 l.) | `policier` |
| équipe | `team` (353 l.) | `equipe` |
| unité d'arrestation | `arrest_team` (141 l.) | `unite_arrestation` |
| mobilier | `breakable_item` (54 l.) | `objet_destructible` |
| murs, façades | `wall`, `building` (207 l.) | `mur` |
| déplacement | `boid` (169 l.) + `basic_pedestrian` | plans `marcher_paisiblement`, `goto` |
| géométrie torique | espèce `computer` (664 l.) | rebouclage manuel en X (défilé) |
| ancres de flocage | `anchor` et dérivées (79 l.) | marche directionnelle avec zigzag |
| ordonnancement | `scheduler` | `ordonnanceur` |
| indicateurs | `metrics_handler` + `data_recorder` (456 l.) | `VEP_metriques.gaml` |
| construction du monde | `world_builder` + 3 concrets | `construire_nasse` / `construire_defile` |
| Social Force Model | `pedestrian` (352 l.) | **absent — jamais instancié dans le modèle de référence non plus** |
| configuration « place » | `square_world_builder` | absent (inutilisé dans l'article) |

Deux espèces du modèle de référence sont volontairement écartées : `pedestrian` (le Social Force Model complet de Moussaïd, défini mais **jamais instancié** dans les simulations de l'article) et `square_world_builder` (scénario non utilisé). Les conserver aurait ajouté 434 lignes de code mort.

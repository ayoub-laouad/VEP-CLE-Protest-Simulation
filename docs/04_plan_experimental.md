# 04 — Plan expérimental

Trois campagnes, dans cet ordre. Chacune répond à une question distincte et alimente une section du mémoire.

| # | Campagne | Question | Simulations | Section du mémoire |
|---|---|---|---|---|
| 1 | `Sensibilite` | Les résultats publiés sont-ils robustes aux choix d'implémentation ? | 288 + 96 | Résultats §1 — reproductibilité |
| 2 | `Figure3_*` | Le modèle corrigé reproduit-il la Figure 3 ? | 168 (ou 576) | Résultats §2 — validation |
| 3 | `Balayage_theta` | La police est-elle une source de violence ? La désescalade répare-t-elle ? | 240 | Résultats §3 — contribution |

**Lancer la campagne 1 en premier** : elle détermine les réglages du modèle corrigé utilisés dans les campagnes 2 et 3.

---

## Campagne 1 — sensibilité aux mécanismes d'implémentation

`simulations/EXP_batch_sensibilite.gaml`

### Plan

| Facteur | Modalités | Signification |
|---|---|---|
| `id_beta` | 0 / 1 / 2 → β = 0,0 / 0,5 / 1,0 | relais de contagion atténué ↔ sans perte |
| `id_kL` | 0 / 1 → 8,5·10⁻⁴ / 1,7·10⁻³ | texte ↔ code de l'article |
| `id_detection` | 0 / 1 | détection sur l'état ↔ sur l'acte |
| `id_perimetre` | 0 / 1 | cible seule ↔ cône 90° / 7 m |
| `id_scenario` | 0 / 1 | nasse ↔ défilé |

Fixé : mode police **base** (on valide la reproduction du modèle de référence, sans la contribution), contagion et mobilier actifs, 20 policiers (ratio 0,10), 14 400 cycles, `repeat: 6`.

**3 × 2 × 2 × 2 × 2 = 48 configurations × 6 = 288 simulations.**

Une seconde expérience, `Sensibilite_contagion_OFF` (2 × 2 × 2 × 2 = 16 configurations × 6 = 96 simulations), fournit le témoin « sans contagion » que l'article annonce comme produisant une violence quasi nulle et aucune arrestation.

### Hypothèses

- **S1** — `β` est le facteur dominant sur `ratio_max_violents`. Attendu : à `β = 0`, ratio ≈ 0,01 ; à `β = 1`, ratio ≈ 0,05 – 0,15.
- **S2** — `id_detection` est le facteur dominant sur `nb_arrestations` et sur le contraste nasse / défilé. Attendu : détection par l'acte ⇒ moins d'arrestations en nasse, davantage de violents simultanés.
- **S3** — l'interaction `β × id_detection` est significative : la détection par l'acte n'a d'effet que si la violence existe, donc que si la contagion propage.
- **S4** — sans contagion, la violence et les arrestations s'effondrent quel que soit `β`. C'est le contrôle qui valide la lecture de l'article.

### Analyse

```bash
python3 scripts/fusionner_resultats.py sensibilite
python3 scripts/figures_sensibilite.py
```

Produit `sensibilite_grille.png` (boîtes à moustaches par facteur), `sensibilite_beta.png` (effet détaillé de β) et `sensibilite_tableau.csv` (moyennes par cellule). Une analyse de variance à quatre facteurs sur `ratio_max_violents` complète utilement le propos.

---

## Campagne 2 — réplication de la Figure 3

`simulations/EXP_batch_figure3.gaml`

### Plan de l'article, reconstitué

La convention de nommage `simulation_kettling_<c><o><r>` du dépôt de référence (`c` = contagion désactivée, `o` = objets désactivés, `r` = index de ratio) donne le plan exact :

| Fichiers | contagion | objets | policiers | ratio | panneaux |
|---|---|---|---|---|---|
| `_0` … `_5` | ✔ | ✔ | 10/20/30/40/48/56 | 0,05 → 0,28 | (e)(f) |
| `_010`, `_013` | ✔ | ✗ | 10, 40 | 0,05 / 0,20 | (c)(d) |
| `_100`, `_103` | ✗ | ✔ | 10, 40 | 0,05 / 0,20 | (a)(b) |

Tous : `repeat: 6`, `until: cycle*step > 4*3600`, `k_liking = 0.0017`.

Sur les panneaux (a) à (d), les trois abscisses apparentes (0,05 / 0,06 / 0,20) ne sont que **deux niveaux réels** plus un décalage horizontal appliqué par le script de tracé pour séparer les séries.

### Expériences fournies

| Expérience | Configurations | Simulations | Usage |
|---|---|---|---|
| `Figure3_a_b` | 16 | 96 | effet de la contagion |
| `Figure3_c_d` | 16 | 96 | effet du mobilier urbain |
| `Figure3_e_f` | 24 | 144 | effet du scénario et du ratio |
| `Figure3_complet` | 96 | 576 | produit cartésien complet (analyse de variance propre) |

Chacune croise le mode police (base / BEN), ce qui double les configurations par rapport à l'article et permet de comparer directement la contribution au modèle de référence.

### Critères de validation (attendus de l'article, §4.2)

1. sans contagion émotionnelle, la violence disparaît presque et les arrestations avec ;
2. la violence est plus intense en nasse qu'en défilé, à tout ratio ;
3. le ratio policiers-manifestants **fait décroître** le ratio maximum de violents ;
4. les arrestations restent élevées en défilé mais décroissent en nasse (effet dissuasif) ;
5. les objets **augmentent** la violence en défilé et la **diminuent** en nasse ;
6. ordre de grandeur : ratio maximum de violents entre 0,04 et 0,18.

Un tableau « attendu / obtenu » sur ces six critères constitue la section de validation du mémoire. Les critères non satisfaits sont aussi informatifs que les autres — à condition d'être expliqués.

### Analyse

```bash
python3 scripts/fusionner_resultats.py figure3
python3 scripts/figures_figure3.py                # produit figure3_base.png et figure3_BEN.png
```

---

## Campagne 3 — contribution PFE

`simulations/EXP_batch_theta.gaml`

### Plan

| Facteur | Modalités |
|---|---|
| `id_theta` | 0 → 4 : θ̄ = 0,35 / 0,45 / 0,50 / 0,55 / 0,65 |
| `id_desescalade` | 0 / 1 |
| `id_scenario` | nasse / défilé |
| `nb_policiers` | 10 (ratio 0,05) / 40 (ratio 0,20) |

Fixé : mode police **BEN**, contagion et mobilier actifs, réglages du modèle corrigé (β = 1, détection par l'acte, cône actif, `k_L = 1,7·10⁻³`).

**5 × 2 × 2 × 2 = 40 configurations × 6 = 240 simulations.**

### Hypothèses

- **H1 — la police est une source de violence.** Les arrestations indues et le pic de policiers agressifs **décroissent** quand θ̄ augmente. C'est le résultat direct, quasi mécanique, qui valide la chaîne σ → α → θₚ → dérapage.

- **H2 — la relation θ̄ / violence des manifestants est NON MONOTONE.** À θ̄ bas, les arrestations indues nourrissent la colère des témoins, qui érode `L_p` et abaisse le seuil de passage à la violence : c'est l'**escalade**. À θ̄ haut, plus aucun violent n'est interpellé : c'est la **perte de contrôle**. Un optimum existe entre les deux. C'est le résultat qui fait la valeur scientifique du travail, parce qu'il n'est pas déductible des équations et qu'il rejoint les trois conditions suffisantes de Nassauer déjà citées par l'article.

- **H3 — la désescalade déplace l'optimum.** En alimentant `EmP`, la posture d'apaisement rend `L_p` réversible. Attendu : à θ̄ donné, moins de violence et un `L_moyen` moins dégradé ; et un optimum déplacé vers des seuils plus bas (une police qui sait se désengager peut se permettre d'être plus réactive).

### Analyse

```bash
python3 scripts/fusionner_resultats.py theta
python3 scripts/figures_theta.py
```

Produit `theta_contribution.png` (quatre panneaux : arrestations indues, policiers agressifs, violence, appréciation `L_p`) et `theta_tableau.csv`.

Pour H2, tester explicitement la non-monotonie : régression quadratique de `ratio_max_violents` sur θ̄, ou comparaison des moyennes aux trois niveaux extrêmes et au niveau médian. Ne pas se contenter de l'inspection visuelle.

---

## Coût et ordonnancement des campagnes

Une simulation = 14 400 cycles × 200 manifestants. Sur le serveur GREYC (144 cœurs, `parallel: 8` par expérience GAMA), compter environ **3 à 6 minutes par simulation**, soit :

| Campagne | Simulations | Durée estimée |
|---|---|---|
| `Sensibilite` + témoin | 384 | ≈ 8 – 16 h |
| `Figure3_a_b` + `_c_d` + `_e_f` | 336 | ≈ 7 – 14 h |
| `Balayage_theta` | 240 | ≈ 5 – 10 h |

Estimations à recalibrer après la première expérience réelle : lancer `Demo_rapide` puis une seule configuration en headless et chronométrer.

**Ordre recommandé** : `Sensibilite` (elle fixe les réglages) → `Figure3_*` → `Balayage_theta`. Chaque campagne dans son propre `screen`, avec archivage automatique des CSV (assuré par `lancer_campagne.sh`).

---
## Pièges à ne pas réintroduire

1. **Réglage circulaire des seuils tactiques.** `SEUIL_HAUT` avait été abaissé de 0,20 à 0,05 en v19 *parce que* la violence plafonnait à 4 %. Une fois le moteur émotionnel réparé, la violence remonte à 10-18 % et ce seuil déclenchera en permanence. **Recalibrer `SEUIL_HAUT`, `SEUIL_BAS`, `RHO_SEUIL` et `N_SEUIL_OBJETS` après la campagne 1, jamais avant.**

2. **Écriture en mode append.** GAMA utilise `rewrite: false` : une nouvelle campagne s'ajoute aux anciennes lignes. Toujours passer par `lancer_campagne.sh`, qui archive.

3. **Journal détaillé en batch.** `LOG_DETAILLE` est `false` par défaut. L'activer en batch ferait écrire des centaines de simulations dans le même fichier.

4. **Interprétation du ratio.** `ratio_max_violents` est un **pic simultané**, pas un cumul. Toujours le commenter avec `nb_violents_cumul`.

5. **Perte de la dernière vague.** GAMA écrit par vagues de `parallel:` et peut perdre les écritures de la dernière vague à la fermeture. Vérifier le compte de lignes avec `scripts/suivi.sh` et relancer les configurations manquantes si besoin.

---
## Indicateur de contrôle avant toute campagne

### La règle la plus importante : ne rien juger avant 3 600 cycles

L'appréciation `L_p` suit `|L(t)| = 1 − e^{−a t}` avec `a = k_L · E[1−N] · EmN`. En régime sain
(`EmN ≈ 0,25`, `k_L = 8,5·10⁻⁴`), `a ≈ 1,06·10⁻⁴` et la trajectoire est :

| cycle | `|L|` | `f(L)` | agents éligibles à la violence |
|---|---|---|---|
| 1 000 | 0,10 | 0,95 | ≈ 5 % |
| 3 600 (1 h) | 0,32 | 0,84 | ≈ 16 % |
| 7 200 (2 h) | 0,53 | 0,73 | ≈ 27 % |
| **14 400 (4 h)** | **0,78** | **0,61** | **≈ 39 %** |

Avec `k_L = 1,7·10⁻³` (valeur du code de l'article), `|L(14400)| = 0,95` et `f = 0,52`, soit ≈ 48 %.

**Conséquence pratique : une observation à 1 000 cycles ne dit rien.** À ce stade `f(L)` vaut encore
0,95 et presque personne ne peut basculer — c'est vrai du modèle de référence comme du nôtre. Toute
comparaison à la Figure 3 doit se faire à 14 400 cycles. Une session graphique de 20 minutes couvre
environ 1 300 cycles, soit **9 % de la simulation**.

### Points de contrôle en interface

Lancer `GUI_base` en nasse, 20 policiers, réglages par défaut, et laisser tourner **3 600 cycles**.

| Grandeur | Attendu | Si ce n'est pas le cas |
|---|---|---|
| `peur_moy` | 0,35 – 0,40 dès le cycle 30, sur toute la foule | la contagion ne propage pas — vérifier `id_beta` et l'ordre des réflexes |
| `EmN_moy` | 0,18 – 0,30, **stable** | s'il saute à 0,55 et n'en redescend pas, la tristesse sature : baisser `id_beta_tristesse` |
| `retraite` | pics transitoires, **< 15 %** en régime | idem |
| `L_moy` | ≈ −0,32 à 3 600 cycles | vérifier `k_L` et `EmN` |
| `f(L)_moy` | ≈ 0,84 à 3 600 cycles | idem |
| répartition de la foule | occupe **tout** le couloir, aux deux cordons | agglutination — vérifier `id_boids = 1` |
| violents | visibles **au contact** de leur cible | vérifier `DIST_APPROCHE` |
| `sigma_moy` (mode BEN) | 0,3 – 0,7 | la foule ne presse pas les cordons — vérifier les marges de répulsion |
| `alpha_max` (mode BEN) | doit **dépasser** `theta_moy` par moments | sinon le dérapage ne se déclenche jamais : relever `K_PRESSION` |
| policiers agressifs à `θ̄ = 0,35` | 15 – 35 % au pic | c'est la cible de calibration de la contribution PFE |
| policiers agressifs à `θ̄ = 0,65` | < 5 % | si davantage, les gains σ / γ sont trop élevés |

**Ne pas lancer une campagne de 300 simulations si ces valeurs ne sont pas atteintes.** C'est
exactement l'erreur qui a coûté trois campagnes à la version précédente.


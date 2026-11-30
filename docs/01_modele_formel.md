# 01 — Modèle formel

Ce document est la spécification mathématique du modèle, indépendante de son implémentation. Il est destiné à être repris tel quel dans la section « modèle » du mémoire.

Notations : `A_M` ensemble des agents manifestants, `A_P` ensemble des policiers, `t` le cycle courant (1 cycle = 1 seconde), `h = 1 s` le pas de temps.

---

## 1. Agent manifestant

### 1.1 Attributs

| Symbole | Nom | Loi | Source |
|---|---|---|---|
| `G(a)` | ressentiment envers le gouvernement | `U(0,1)` | Epstein 2002 |
| `R(a)` | aversion au risque | `U(0,1)` | Epstein 2002 |
| `N(a)` | neuroticisme | `U(0,1)` | OCEAN |
| `E(a)` | énergie | 300 (5 min) | article §4.1 |
| `χ(a)` | charisme | `= extraversion ~ U(0,1)` | Barsade 2002 |
| `ρ(a)` | réceptivité | `= 1 − N(a)` | Barsade 2002 |
| `L_p(a)` | appréciation de la police | init 0, ∈ [−1,1] | article §3.2 |

Constantes globales : `T_v = 1,0` (seuil d'inhibition de la violence), `T_r = 0,7` (résistance à fuir), `k_ε = 2,3`, distance de vision `d_vue = 7 m`.

### 1.2 États et transitions (Algorithme 1)

Trois états mutuellement exclusifs : **pacifique**, **violent**, **retraite**.

Probabilité d'arrestation perçue (Epstein) :

```
P^t(a) = 1 − exp( −k_ε · C^t(a) / A^t(a) )
```

où `C^t(a)` = policiers visibles à moins de 7 m, `A^t(a) = 1 +` manifestants violents visibles.

Modulation par l'appréciation sociale :

```
f(x) = 1 − 0,5 · |x| · 1_{x<0}          f : R → [0,5 ; 1]
```

Transitions, évaluées à chaque activation de l'agent :

```
état = pacifique :
    si G(a) − R(a)·P^t(a) > T_v · f(L_p(a))  et  E(a) > 0     → violent
    sinon si EmN^t(a) > T_r  et  ¬B_retraiteTentée(a)          → retraite

état = violent :
    si EmN^t(a) > T_r  et  ¬B_retraiteTentée(a)                → retraite
    sinon si B_arrestationProche(a)
            et G(a) − R(a)·P^t(a) < 0,5 · T_v · f(L_p(a))      → pacifique

état = retraite :
    si G(a) − R(a)·P^t(a)·δ_encerclé(a) > T_v · f(L_p(a))
       et E(a) > 0                                             → violent
    sinon si EmN^t(a) ≤ T_r                                    → pacifique
```

`δ_encerclé` vaut 1 si l'agent se croit encerclé, 0 sinon. `B_retraiteTentée` est une croyance de durée de vie 5 minutes, posée à l'entrée en retraite : un agent ne peut donc fuir qu'une fois par tranche de 5 minutes.

**Propriété structurante.** Comme `G ≤ 1` et `R·P ≥ 0`, la condition `G − R·P > T_v · f(L_p)` est **inatteignable tant que `L_p = 0`** (car alors `f = 1`). La violence n'émerge donc *que* par la dégradation de l'appréciation `L_p`, elle-même alimentée par les émotions négatives. C'est le cœur du modèle : sans moteur émotionnel actif, la violence est mathématiquement impossible.

### 1.3 Émotions

Quatre intensités dans [0,1] : `I_peur`, `I_tristesse`, `I_colère`, `I_soulagement`. Chacune décroît de 0,25 par cycle — une émotion vit donc environ 4 secondes après son événement déclencheur (article §3.2).

**Détresse psychologique** (moyenne des émotions négatives) :

```
EmN^t(a) = ( I_peur(a) + I_tristesse(a) ) / 2
```

**Bien-être** (moyenne des émotions positives, nul dans le modèle de référence) :

```
EmP^t(a) = I_soulagement(a)
```

La colère et la peur confirmée ne figurent pas explicitement dans `EmN` : conformément à l'article, « la colère résulte du reproche et de la tristesse, et la peur confirmée de la peur et de la tristesse », elles sont donc **implicitement comptées** en alimentant `I_tristesse`.

### 1.4 Tableau 1 — événements et émotions

L'émotion déclenchée dépend de l'événement **et** de l'état courant (théorie de l'évaluation cognitive) :

| Événement | pacifique | violent | retraite |
|---|---|---|---|
| Incursion spatiale (policier < 1,2 m) | peur | peur | peur |
| Infériorité numérique (`C/A > 3`) | peur | peur | peur |
| Encerclement (3 secteurs sur 4 occupés à 7 m) | peur | peur | peur |
| Se sentir arrêté (dans le cône d'une unité) | peur confirmée + colère | peur | peur confirmée + colère |
| Être arrêté (cible d'une unité) | peur confirmée + colère | peur confirmée | peur confirmée + colère |
| **Arrestation injuste observée** *(extension)* | colère | colère | colère |

Intensités : peur = 0,5 (l'article génère une *incertitude* de force 0,5 sur le désir « être en sécurité »), tristesse = 1,0, colère = 1,0.

Un agent qui se sent arrêté atteint donc `EmN = (0,5 + 1,0)/2 = 0,75 > T_r = 0,7` : il fuit. Un agent simplement effrayé atteint `EmN = 0,25` : il ne fuit pas. C'est exactement la calibration annoncée par l'article pour `T_r`.

### 1.5 Contagion émotionnelle

La contagion est le **seul canal de communication entre manifestants**. Pour chaque voisin `b` à moins de 7 m :

```
si  χ(b) · ρ(a) > 0,25   alors   I_x(a) ← min(1, max( I_x(a), I_x(b) · g ))
avec   g = β + (1 − β) · χ(b) · ρ(a)
```

Le facteur `χ·ρ` est un **filtre de réception** (« est-ce que je capte cet agent ? »). Le paramètre `β ∈ [0,1]` décide s'il est **aussi** un coefficient d'atténuation du relais :

- `β = 1` — relais sans perte. C'est la lecture littérale du texte de l'article : « une émotion ressentie par un agent peut venir de plusieurs sources et se voit affecter une intensité égale à l'intensité maximale venant de ces sources ». La peur traverse la foule à 7 m/cycle.
- `β = 0` — relais atténué. Comme `E[χ·ρ | χ·ρ > 0,25] ≈ 0,45` et que la décroissance vaut 0,25 par cycle, une peur de 0,5 arrive à 0,225 chez le voisin puis tombe à 0 : **la contagion ne franchit pas un seul saut**.

La contagion s'applique **après** la décroissance des émotions dans l'ordre d'exécution : sinon toute émotion reçue serait amputée de 0,25 dans le cycle même de sa réception.

### 1.6 Appréciation sociale de la police

```
L_p(a, t+h) − L_p(a, t) = k_L · (1 − N(a)) · ( EmP^t(a) − EmN^t(a) ) · (1 − |L_p(a,t)|) · h
```

`k_L = 8,5·10⁻⁴` selon le texte de l'article (calibré pour que `L → −1` en 1 h 30 sous deux émotions négatives d'intensité maximale : `EmN = 1`, `1 − e^{−8,5·10⁻⁴ × 5400} = 0,99`). Le **code** de l'article utilise `1,7·10⁻³` dans ses dix fichiers d'expérience — c'est cette valeur qui a produit la Figure 3. Les deux sont disponibles (`id_kL`).

Le terme `EmP` est identiquement nul dans le modèle de référence. Il devient non nul avec l'extension « désescalade » (§3.3), ce qui rend `L_p` **réversible**.

### 1.7 Choix de la victime

Un agent violent choisit sa cible `v*` dans l'union des objets destructibles et des policiers visibles, en maximisant :

```
U(v, t) = log₂( 2 + card{ a ∈ A_M : cible(a) = v } ) / d(v, a)²
```

Le logarithme sature l'effet de meute : au-delà d'un certain nombre d'attaquants, un agent supplémentaire n'apporte plus grand-chose. **Objets et policiers concourent avec la même fonction d'utilité** — un policier n'est pas un dernier recours.

Portée de frappe : 5 m (valeur codée en dur dans le modèle de référence). Un agent violent sans énergie **reste violent** mais n'attaque plus.

### 1.8 Déplacement

Trois règles de boids (Reynolds 1987) : séparation (portée 0,5 m, poids 3,0), cohésion (1,5 m, poids 0,05), imitation (3,5 m, poids 1,2 — moyenne **circulaire** des caps). S'y ajoutent une répulsion des façades (poids 4,0) et, en défilé, une marche directionnelle avec zigzag individuel (poids 2,0). Vitesses : 0,7 m/s en marche, 1,3 m/s en charge, 1,7 m/s en fuite.

---

## 2. Force de l'ordre — socle commun aux deux modes

- **Équipe** : perception partagée entre ses membres, décision de dépêcher une unité d'arrestation, formation en cordon.
- **Unité d'arrestation** : agent éphémère, trois policiers, cible unique. Chaque policier à moins de 0,5 m de la cible apporte une contribution de 1 par cycle ; l'arrestation aboutit à 15 contributions (5 s × 3 hommes). La cible disparaît alors de la simulation.
- **Garde-fous** (valeurs de l'article, décisives) : un policier abandonne s'il s'éloigne de plus de **20 m** de sa position de formation ; l'unité se dissout dès que son membre le plus proche perd la cible de vue (> **7 m**).
- **Détection de la violence** : par l'**acte**. Chaque coup porté signale l'agresseur à tous les policiers et manifestants situés à moins de 7 m de la cible frappée ; la mémoire tactique de l'équipe est purgée à chaque cycle. Un manifestant dont l'intention est violente mais qui n'a encore rien frappé est **invisible** pour la police.

---

## 3. Force de l'ordre — dynamique BEN (contribution)

### 3.1 État émotionnel

```
σ(t+1) = clip[0,1]( σ(t) + K_σ·V(t) + K_P·P(t) − R_σ·σ(t) )
γ(t+1) = clip[0,1]( γ(t) + K_γ·A(t)            − R_γ·γ(t) )
α(t)   = w_σ·σ(t) + w_γ·γ(t) + w_c·(1 − conscienciosité)
```

| Terme | Signification | Valeur |
|---|---|---|
| `V(t)` | manifestants violents perçus | — |
| `P(t)` | manifestants au contact du cordon (< 2 m), plafonné à 10 | — |
| `A(t)` | collègues en difficulté (en intervention, cible non atteinte) | — |
| `K_σ` | gain de stress par violent | 0,01 |
| `K_P` | gain de stress par pression de foule (Feld 1970) | 8·10⁻⁴ |
| `K_γ` | gain de colère par collègue en difficulté | 2·10⁻³ |
| `R_σ`, `R_γ` | décroissances | 0,015 |
| `w_σ`, `w_γ`, `w_c` | poids du *General Aggression Model* (Anderson 2002) | 0,4 / 0,4 / 0,2 |

Le terme `K_P·P` est indispensable : en nasse, une foule **calme** peut presser physiquement le cordon pendant des heures. Sans lui, `σ` reste nul et aucun policier n'atteint jamais son seuil.

Après une intervention, `σ` et `γ` sont divisés par 2 : la tension se libère dans l'action.

### 3.2 Seuil individuel et dérapage

Chaque policier tire `θ_p ~ N(θ̄, 0,15)`, tronquée à [0,1]. `θ̄` est l'axe expérimental de la contribution.

Deux conséquences quand `α ≥ θ_p` :

1. **Déclenchement hors cadre** — le policier peut provoquer une interpellation sans ordre de son équipe, limité à un dérapage par équipe toutes les 5 minutes (Nassauer 2019 : le dérapage est un événement exceptionnel, pas une routine).
2. **Report de cible** — le leader de l'unité (celui d'agressivité maximale) ne vise plus le violent désigné mais le manifestant le plus proche de lui, violent ou non. Si celui-ci est pacifique, l'arrestation est comptée comme **indue**.

### 3.3 Extension : désescalade et émotions positives

L'article note : « Aucun événement ne déclenche d'émotion positive, ce qui pourrait faire l'objet d'une étude ultérieure. » Deux événements alimentent ici `EmP` :

1. **Posture d'apaisement** — un policier non engagé dont `α < 0,5·θ_p` procure `I_soulagement = 0,5` aux manifestants à moins de 7 m.
2. **Désengagement** — une unité qui se dissout **sans arrestation** avec un leader peu agité produit le même effet autour d'elle.

Le terme `EmP − EmN` de l'équation de `L_p` devient alors signé : l'appréciation peut **remonter**. Cela ouvre une question qu'aucun modèle de simulation de la littérature ne traite : la désescalade répare-t-elle la relation foule-police assez vite pour contenir la violence ?

### 3.4 Déclenchement d'une intervention

**Mode base** (Rosenberger) : dispatch strictement réactif — un violent signalé suffit.

**Mode BEN** : hystérésis à deux seuils sur la tension (proportion de violents parmi les manifestants vus), plus trois conditions adossées à la littérature :

| Condition | Définition | Source |
|---|---|---|
| A — vandalisation | ≥ 2 objets détruits vus par l'équipe | Nassauer 2019, ch. 5 |
| B — atteinte à un policier | un violent à moins de 0,5 m d'un membre | Della Porta & Reiter 1998 |
| C — masse critique | tension ≥ 0,05 | Della Porta 2013 |

Les conditions A et C doivent être soutenues 30 cycles (délai hiérarchique) ; B déclenche immédiatement. Sortie d'intervention quand la tension retombe sous 0,02. Délai réfractaire de 50 cycles entre deux ordres.

---

## 4. Environnement

Repère commun : `X` = axe long de la rue (50 m), `Y` = largeur. Chaussée de 20 m entre deux bandes de façades de 8 m — monde de 50 × 36 m.

**Nasse** — boîte fermée : façades haut et bas, murs de fermeture aux deux extrémités. Deux cordons de police se tiennent 1 m devant ces murs, donc au contact du bord de la foule : l'incursion à 1,2 m est atteignable dès l'initialisation. Cinq pièces de mobilier au **milieu** du couloir, loin des cordons.

**Défilé** — chaussée ouverte et torique en X. Les bandes de façades sont découpées par trois routes latérales de 10 m dont l'embouchure est tenue par une équipe (moitié en haut, moitié en bas). Trois pièces de mobilier face aux embouchures, deux entre elles.

Ce placement du mobilier n'est pas cosmétique : en nasse, la vandalisation se produit **hors de vue** des cordons, ce qui laisse les comportements violents s'accumuler ; en défilé, elle se produit **sous les yeux** de la police, qui réagit. C'est ce contraste qui produit le résultat de la Figure 3 (c)(d) de l'article.

---

## 5. Ordonnancement

À chaque cycle : manifestants et policiers activés dans un ordre **aléatoirement mélangé**, puis les équipes, puis les unités d'arrestation. L'article insiste sur ce point (§4.1) : « l'exécution est réalisée de manière asynchrone et l'ordre d'exécution des agents est mélangé à chaque étape ». Sans cela, les équipes décideraient avant que les manifestants n'aient joué leur cycle, ce qui introduit un biais systématique.

Ordre des réflexes du manifestant :

1. décroissance des émotions
2. perception des événements (Tableau 1)
3. déclenchement des émotions
4. contagion émotionnelle
5. mise à jour de `L_p`
6. Algorithme 1

---

## 6. Indicateurs

| Indicateur | Définition |
|---|---|
| `ratio_max_violents` | max sur la simulation de (violents / manifestants **vivants**) — indicateur de la Figure 3 |
| `nb_arrestations` | total, indicateur de la Figure 3 |
| `nb_arrestations_indues` | arrestations dont la cible était pacifique au moment de l'ordre |
| `max_policiers_agressifs` | pic de policiers avec `α ≥ θ_p` |
| `nb_violents_cumul` | nombre d'agents devenus violents **au moins une fois** (mesure de flux) |
| `cycles_violence_cumul` | intégrale du nombre de violents sur le temps |
| `L_moyen`, `L_min`, `EmN_moyen` | état final du moteur émotionnel — **indicateurs de contrôle** |

Le ratio est un **pic simultané** ; `nb_violents_cumul` et `cycles_violence_cumul` distinguent une violence rare et durable d'une violence fréquente et vite réprimée. Cette distinction manquait au modèle de référence.

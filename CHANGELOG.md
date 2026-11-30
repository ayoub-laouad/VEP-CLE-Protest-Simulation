# Journal des versions

Modélisation et simulation multi-agents de l'émergence de la violence dans les
manifestations — projet de fin d'études d'**Ayoub Laouad** (Master SISI, INSEA
Rabat), stage du **10 mars au 28 août 2026** au GREYC (Université de Caen
Normandie) et au LITIS (INSA Rouen Normandie), sous l'encadrement de **Grégory
Bonnet** et **Julien Saunier**.

Le format des versions suit [Keep a Changelog](https://keepachangelog.com/fr/1.1.0/).

**Ce dépôt commence à la version 1.0.0, le 1er août 2026, mais le travail
commence le 10 mars.** Les quatre mois et demi qui précèdent ont produit onze
étapes de conception, conservées dans `archives/`, et sans lesquelles ce modèle
n'existerait pas. Ils sont documentés en fin de fichier, à la section
[« Avant ce dépôt »](#avant-ce-dépôt--du-10-mars-au-29-juillet-2026). Les dates
qui y figurent ne sont pas reconstituées de mémoire : ce sont les dates de
modification des fichiers, telles qu'archivées depuis l'espace de travail GAMA.

Deux repères pour lire ce qui suit :

- **le modèle de référence** est celui de Rosenberger, Sabouret & Saunier
  (JFSMA 2025), dont le code est public ;
- **la v19** est la dernière version monofichier du PFE, du 21 juillet 2026,
  dont les résultats s'écartaient de ceux publiés. C'est elle qui a déclenché
  la refonte.

---

## [1.5.0] — 2026-08-12

Le stage entre en phase de rédaction. Les simulations sont terminées, les
résultats analysés, le dépôt est prêt à être publié sur le GitLab du
laboratoire.

### Ajouté

- **`docs/08_resultats.md`** — analyse complète des **600 simulations**
  exploitables : tableaux par cellule, écarts relatifs, tailles d'effet
  (d de Cohen), tests de Mann-Whitney et corrélations de Spearman, avec
  interprétation et section « limites à déclarer ».
- **`figures/`** — six figures en PNG **et en PDF**, moyennes avec intervalle
  de confiance à 95 %, au format d'un article scientifique.
- **`archives/`** — les 56 fichiers GAML de l'espace de travail GAMA (avril à
  juillet 2026) et `VEP_final_v19.gaml`, avec un index daté. Rend l'audit
  code-à-code vérifiable et la chronologie ci-dessous traçable.
- **`scripts/vep_donnees.py`** — module unique de lecture des CSV bruts, point
  d'entrée commun de l'analyse et des figures.
- **`scripts/analyser.py`** — analyse statistique complète en une commande.
- **`scripts/figures_memoire.py`** — les six figures du mémoire.

### Modifié

- **Deux familles de figures, clairement séparées.** Les scripts existants
  (`figures_figure3.py`, `figures_sensibilite.py`, `figures_theta.py`) montrent
  chaque simulation, dans la présentation de l'article ; ils servent à
  l'exploration. `figures_memoire.py` montre des moyennes avec intervalle de
  confiance ; il sert à la publication. Les deux sont conservés et documentés.
- **`.gitignore` inversé sur les résultats.** Les CSV de campagne et les figures
  du mémoire sont désormais **versionnés** : ce sont les résultats du travail,
  ils doivent survivre à la fin du stage et rester vérifiables. Seuls les
  tableaux dérivés, régénérables par les scripts, restent exclus.
- **Intégration continue** : un job rejoue l'analyse publiée sur les données
  réelles du dépôt, garantissant que les chiffres de `docs/08_resultats.md`
  restent reproductibles à partir du dépôt seul. Le job sur données
  synthétiques est conservé — il casse si `VEP_metriques.gaml` change de
  colonnes.

### Résultats obtenus

| | Simulations | Verdict |
|---|---:|---|
| Sensibilité (avec contagion) | 288 | plan complet, 24 cellules × 12 |
| Témoin (sans contagion) | 48 | plan complet |
| Figure 3 (axe du ratio) | 144 | plan complet, 6 ratios × 12 |
| Balayage θ̄ (contribution) | 120 | plan complet, 5 θ̄ × 2 × 6 |

1. **L'affirmation centrale de l'article est reproduite.** Sans contagion
   émotionnelle, en nasse : 5,4 arrestations contre 46,5 (d = 12,2) et 17,4
   manifestants devenus violents contre 66,0 (d = 10,2). La v19 ne produisait
   pas cet écart.
2. **Le contraste nasse / défilé est reproduit** sur les cinq observables, et à
   tous les ratios policiers-manifestants.
3. **Le nombre d'agents qui basculent est identique dans les deux scénarios**
   (54,3 contre 53,5 ; d = 0,08). Le confinement ne radicalise pas davantage,
   il synchronise — d'où un facteur 23 sur les cycles de violence cumulés.
4. **Flux et stock répondent à des facteurs orthogonaux.** β et k_L gouvernent
   le flux (+26 % et +32 %) sans toucher au pic ; la sémantique de détection
   fait l'inverse (pic +24 %, flux −1 %). Le seul `ratio_max_violents` de la
   Figure 3 masque la moitié du phénomène.
5. **La police émotionnelle produit une courbe de violence en U**, minimale à
   θ̄ ≈ 0,50 : en deçà elle fabrique la violence qu'elle devrait contenir
   (jusqu'à 40,8 arrestations indues), au-delà elle cesse de la contenir.
6. **La désescalade rend `L_p` réversible** (d = 5,87) et réduit la violence de
   10 à 16 %, sur le flux comme sur le stock.

---

## [1.4.3] — 2026-08-12

### Corrigé

- **`equipe.dispatcher` : une exception Java avortait la simulation.** Trois
  défauts cumulés dans la même action.

  1. `N_MIN_UNITE first_of (dispos sort_by (...))` — un opérateur à lambda
     imbriqué dans un autre opérateur. GAMA évalue les arguments avant de
     dispatcher : le corps du lambda est réduit à un `Double`, que l'opérateur
     reçoit là où il attend une `IExpression`.
     `ClassCastException: Double cannot be cast to IExpression`.
  2. `(unite_arrestation where (...)) collect each.cible` — même motif, `where`
     imbriqué dans `collect`. Présent depuis la version 1.0.0.
  3. `agent_a distance_to agent_b` sur un agent dont la géométrie n'est pas
     reconstruite → `NullPointerException` que GAML ne permet pas
     d'intercepter. Les gardes `!= nil` et `not dead()` ne protègent pas :
     elles testent l'agent, pas sa géométrie.

  **Règle retenue** : un opérateur à lambda (`where`, `collect`, `sort_by`,
  `with_min_of`, `with_max_of`) est toujours **seul en tête d'affectation**,
  jamais enveloppé dans un ternaire ni dans un autre opérateur ; et toutes les
  distances de l'action passent par des `point` capturés dans des variables
  locales — `point distance_to point` ne touche aucune géométrie d'agent.

  **Portée.** Une exception Java avorte la simulation **sans écrire sa ligne de
  résultat**. Le défaut se déclenchait sur la cellule la plus violente du plan
  (défilé × β = 1,0 × k_L = 1,7·10⁻³), celle qui crée le plus d'unités
  d'arrestation. C'est l'explication des 21 lignes manquantes du 6 août,
  longtemps imputées à tort à la perte de la dernière vague de GAMA. Elles ont
  été rejouées après correction (`rattrapage_defile.csv`).

  Les espèces n'ayant pas de `shape` explicite, `agent distance_to agent` et
  `location distance_to location` sont numériquement identiques : les campagnes
  antérieures restent comparables.

### Ajouté

- `simulations/EXP_rattrapage.gaml` — expérience de reprise ciblée, écrivant
  dans un fichier séparé (`id_campagne = 4` → `resultats/rattrapage_*.csv`)
  pour éviter tout entrelacement avec une campagne concurrente.

---

## [1.4.1] — 2026-08-11

### Ajouté

- **Simulations sentinelles.** GAMA lance par paquets de `parallel:` et ferme
  la machine virtuelle avant que le dernier paquet n'ait écrit ses lignes.
  Parade : une dimension `id_sentinelle` déclarée **en premier** dans chaque
  expérience batch. GAMA fait varier le premier paramètre le plus lentement,
  donc les simulations sentinelles s'exécutent **en dernier** ; elles durent
  10 cycles et n'écrivent rien. Ce sont elles qui se font couper.

  **Efficacité mesurée** : les trois campagnes lancées après cette version ont
  rendu exactement le nombre de lignes attendu — 144 et 120, aucune perte.

- `Balayage_theta_court` — même balayage de θ̄ à un seul ratio
  policiers-manifestants, 120 simulations au lieu de 240.

---

## [1.4.0] — 2026-08-09

Campagne de sensibilité terminée : 267 simulations exploitables sur 288.

### Ajouté

- `scripts/verifier_plan.py` — contrôle de complétude d'une campagne batch.
  Compare l'écrit au plan factoriel théorique, déduit seul le nombre de lignes
  attendu par cellule (les facteurs non enregistrés dans le CSV, comme
  `id_perimetre`, multiplient silencieusement le compte), liste les cellules
  incomplètes et affiche les bornes `parameter` du rattrapage.
- Expérience `Sensibilite_rattrapage` — les deux cellules perdues par la
  campagne du 6 août (défilé x beta = 1,0 x k_L = 1,7e-3), 24 simulations.
- `docs/07_lancement_serveur.md` §6 bis — la procédure de contrôle et de
  rattrapage, à dérouler après chaque campagne.

### Note sur la perte de la dernière vague

GAMA lance par paquets de `parallel:` et peut fermer la machine virtuelle avant
que le dernier paquet n'ait écrit ses lignes. Mesuré : **21 simulations perdues
sur 288, soit 7 %**, toutes concentrées sur les deux dernières cellules du plan.
22 cellules sur 24 sont complètes, et le sous-échantillon équilibré de 240
simulations suffit à toutes les analyses. Le rattrapage ciblé coûte une
demi-heure là où relancer la campagne en coûterait plusieurs.

## [1.3.2] — 2026-08-04

### Ajouté

- `docs/07_lancement_serveur.md` — lancement des campagnes sur le serveur GREYC,
  commande par commande, avec un test à blanc obligatoire (le projet n'a jamais
  tourné en headless), l'estimation de durée et la table de dépannage.
- `parallel:` porté de 8 à **24** dans les sept expériences batch.

### Corrigé

- **Fuite d'effectif policier.** `pret_a_intervenir` n'était remis à vrai que
  dans le plan `revenir_a_position`. Si ce plan n'allait pas jusqu'au bout — en
  défilé, un policier ayant franchi la couture torique poursuivait sa position
  d'origine par le chemin direct et pouvait boucler indéfiniment — le policier
  restait indisponible **à vie**. Mesuré : `nb_pol_dispo` tombait de 20 à 7,8 en
  moyenne (minimum 3), et le rythme d'arrestation s'effondrait au fil du run
  (18,9 puis 4,4 pour mille cycles). Cette décroissance ressemblait à une
  régulation ; ce n'était qu'une panne. Un réflexe de garde-fou rétablit la
  disponibilité dès le retour à moins de 2 m de la ligne, ou au bout de
  `DELAI_REPRISE = 200` cycles.

### Écart assumé

- **Le mode base produit 2 à 3 fois plus d'arrestations que le modèle de
  référence** (130 à 170 projetées contre 19 à 47). L'égalisation des vitesses
  (1.3.1) n'a rien changé : 124 → 132 en nasse, 160 → 172 en défilé. Les
  arrestations ne viennent donc pas de poursuites gagnées, mais du nombre de
  violents signalés.
  Cet écart ne remet en cause **aucun mécanisme** : la contagion, l'érosion de
  `L`, la vandalisation, le dérapage, la désescalade et les quatre leviers de
  sensibilité sont tous validés. Il est cantonné au dispatch purement réactif du
  mode base : le mode BEN, doté d'une couche tactique (hystérésis, délai
  hiérarchique, délai réfractaire), retrouve la fourchette de l'article avec
  **40 arrestations projetées**.
  Hypothèse à discuter dans le mémoire : l'absence d'exclusion physique entre
  agents et de modèle de forces sociales — deux briques du modèle de référence
  que nous n'avons pas reprises — rend nos manifestants plus faciles à atteindre.
  La campagne de sensibilité tranchera : si `id_detection` domine cet indicateur
  (+42 % mesuré en nasse), c'est bien le régime de détection qui le gouverne.

## [1.3.1] — 2026-08-04

Dernier écart quantitatif : le volume d'arrestations en mode base.

### Confirmé par le re-test

- **La désescalade est redevenue un levier** (test 12) : 13 violents au pic, 21
  objets détruits, 11 233 coups, `L` toujours négatif (−0,347), soulagement
  plafonné à 0,132. Et le résultat est remarquable — les violents **croissent**
  au fil du run (6,5 → 10,8 par quart) pendant que les arrestations
  **décroissent** (5,6 → 1,1 pour mille cycles), pour **40 arrestations
  projetées, dans la fourchette de l'article**. La police qui se désengage
  réprime moins sans éteindre la violence : c'est exactement H3.
- **Le levier `id_detection` répond enfin**, une fois testé en nasse : 176
  arrestations projetées sur l'état contre 124 sur l'acte, soit +42 %.
- Les correctifs 1.3.0 ont réduit les arrestations de 26 % en nasse (168 → 124)
  et de 23 % en défilé (207 → 160), et le rythme **décroît** au fil du run.

### Corrigé

- **Les policiers couraient plus vite que les manifestants en fuite** (2,0 contre
  1,7). Le modèle de référence n'a qu'**une seule vitesse désirée pour tous les
  agents**, `P_v0_mean = 1,3 m/s` (Moussaïd et al.) — aussi bien pour
  `rioter.speed` que pour `basic_pedestrian.v0`. Cette égalité est un mécanisme
  à part entière : en terrain libre, une cible qui fuit ne peut **pas** être
  rattrapée, et l'unité se dissout dès qu'elle la perd à 7 m. Seuls les agents
  qui restent sur place — ceux qui frappent — ou qui sont acculés contre un mur
  sont effectivement interpellés. C'est ce qui explique les 19 à 47 arrestations
  de l'article contre nos 124 à 176. `VITESSE_CHARGE_P` et `VITESSE_FUITE_M`
  reviennent toutes deux à **1,3**.
- `PORTEE_ENGAGEMENT` ramenée de 70 à **25 m** : au-delà, l'unité serait de toute
  façon dissoute par la laisse de 20 m. Autant ne pas la créer.

## [1.3.0] — 2026-08-04

Correctifs issus du protocole de validation complet (15 tests, deux scénarios,
deux modes de police).

### Validé par les tests

- **Le témoin sans contagion est concluant** (tests 7 et 8), et c'est le résultat
  central de l'article : `peur_moy` passe de 0,38 à 0,04, les arrestations
  projetées de 168 à 8 en nasse et de 207 à 28 en défilé, les coups portés de
  5 133 à 1 810 et de 5 042 à 211. Sans contagion, la violence s'effondre.
- **H1 est vérifiée** : entre `θ̄ = 0,35` et `θ̄ = 0,65`, les arrestations indues
  passent de 3 à 0 et la proportion de relevés comptant au moins un policier
  agressif de 99 % à 9 %.
- **Les objets augmentent la violence en défilé** (pic de violents 0,068 avec
  contre 0,041 sans), conformément à l'article.
- **La nasse détruit deux fois plus de mobilier que le défilé** (104 contre 51
  pièces projetées) : le mécanisme de vandalisation hors de vue fonctionne.
- L'équation de `L_p` reste ajustée à moins de 10 % sur les quinze journaux, et
  le `k_L` déduit est bien celui du code de l'article.

### Corrigé

- **Trop d'arrestations : 150 à 210 par simulation contre 0 à 45 dans l'article**,
  au point que l'effectif projeté à 14 400 cycles tombait à zéro. Trois causes,
  toutes corrigées vers la valeur du modèle de référence :
  - *L'agresseur se collait à sa cible.* Le correctif 1.1.0 arrêtait l'approche à
    1 m, y compris face à un policier : le violent se plaçait au contact du
    cordon et l'unité d'arrestation le cueillait en cinq secondes. L'approche est
    désormais différenciée — 1 m contre un objet (on veut le voir au contact),
    **5 m contre un policier** (on ne se jette pas dans les bras du cordon, on
    frappe à distance).
  - *L'équipe dépêchait plusieurs unités par cycle.* Le modèle de référence
    (`team.consider_dispatching_arrest_team`) n'en dépêche **qu'une**. Corrigé.
  - *En défilé, le mobilier faisait face aux embouchures*, donc à portée
    immédiate des policiers : les violents attaquaient la police plutôt que le
    mobilier. Les cinq pièces sont replacées dans les intervalles libres entre
    les routes latérales, comme dans `path.gaml`.
- **La désescalade agissait comme un interrupteur.** Avec
  `INTENSITE_SOULAGEMENT = 0,5`, le soulagement dépassait la détresse moyenne
  (`EmN ≈ 0,25`) : le terme `EmP − EmN` devenait positif en permanence,
  l'appréciation remontait à +0,38 et la violence tombait à zéro (test 12 :
  0 violent, 0 coup). L'hypothèse H3 en devenait triviale. Ramené à **0,15**, le
  mécanisme ralentit l'érosion de `L_p` d'environ 60 % sans jamais l'inverser.

### Ajouté

- Le journal détaillé porte désormais son **scénario** et son **mode** en
  colonnes : un fichier reste identifiable même après avoir été renommé.
- Deux critères dans `verifier_journal.py` : *arrestations projetées à 14 400
  cycles* (≤ 60) et *effectif restant projeté* (≥ 120). Ce sont eux qui ont
  révélé la sur-arrestation, qu'aucun indicateur instantané ne montrait.

### Point ouvert

- **Le levier `id_detection` ne répond pas en défilé** (test 14 : 203
  arrestations projetées contre 207 pour la référence). En cause, le placement du
  mobilier face aux embouchures, qui rendait tout casseur immédiatement visible
  quel que soit le régime de détection. À re-tester après le correctif, et de
  préférence **en nasse**, où les objets sont au milieu du couloir : c'est là que
  les deux régimes doivent diverger.

## [1.2.0] — 2026-08-03

Recalibrage de la dynamique émotionnelle policière, après validation du modèle
de foule sur quatre exécutions (770 à 4 100 cycles), et outillage de validation.

### Ajouté

- `docs/06_protocole_validation.md` — les 15 tests à passer avant campagne, sous
  forme d'un tableau « réglage par réglage » : tous se lancent depuis la même
  expérience `VEP_complet`, seuls les paramètres listés changent.
- Paramètre **`id_test`** : le numéro du test est repris dans le nom du journal
  (`journal_T07_defile_base.csv`), ce qui évite que deux essais du même scénario
  s'écrasent mutuellement.
- Paramètre **`PAUSE_FIN`** : en interface, la simulation se met en pause d'elle-
  même à `DUREE_SIMU` cycles. Plus besoin de surveiller le compteur.
- `scripts/verifier_journal.py` — verdict automatique OK / ALERTE / ÉCHEC sur un
  journal de session graphique. Déduit du journal le `k_L` réellement employé et
  projette `L_p` à 14 400 cycles.

### Modifié — calibration

- **`id_kL` passe à 1 (1,7·10⁻³) par défaut.** C'est la valeur des dix fichiers
  d'expérience du dépôt de référence, donc celle qui a produit la Figure 3. Le
  8,5·10⁻⁴ du texte divisait par deux la vitesse d'érosion : `f(L)` valait 0,58
  au lieu de 0,51 à 14 400 cycles, soit 40 % d'agents éligibles au lieu de 50 %.
  Comprimer ainsi la plage dynamique écrase mécaniquement **tous** les contrastes
  de l'expérience — avec / sans contagion, avec / sans objets, nasse / défilé —
  puisqu'aucune condition ne produit alors assez de violence pour se distinguer.
  8,5·10⁻⁴ reste disponible comme facteur de sensibilité.

### Validé — le modèle de foule est conforme

| Contrôle | Cible | Mesuré |
|---|---|---|
| `peur_moy` sur toute la foule | 0,35 – 0,40 | 0,38 – 0,45 |
| `EmN_moy` stable | 0,18 – 0,30 | 0,19 – 0,24 |
| `nb_EmN > T_r` | ≈ 0 | **0** |
| agents en retraite | < 15 % | **0 %** |
| loi `|L(t)| = 1 − e^{−a t}` | — | écart de **3 %** sur le run le plus long |

Extrapolation à 14 400 cycles : `f(L) = 0,57 – 0,60` (`k_L` du texte) ou
`0,50 – 0,51` (`k_L` du code), soit 40 à 50 % d'agents éligibles à la violence.
C'est le régime de la Figure 3. Le pic de violents atteint déjà 0,051 à 28 % de
la durée de simulation, pour une fourchette publiée de 0,04 à 0,18.

Le contraste entre scénarios apparaît : 131 – 137 objets détruits par simulation
en nasse contre 21 – 32 en défilé — la vandalisation passe inaperçue derrière la
nasse, exactement le mécanisme décrit par l'article.

### Corrigé

- **La dynamique émotionnelle policière était sous-alimentée.** Mesuré sur
  4 100 cycles : `sigma` plafonnait à 0,22 en défilé et 0,09 en nasse, donc
  `alpha` à 0,17 contre un seuil moyen `theta_p` de 0,40 — le dérapage ne se
  déclenchait presque jamais (1 arrestation indue en 4 100 cycles, et un seul
  relevé sur 117 avec un policier agressif en nasse). Deux causes :
  - `V` (violents perçus) était lu sur `violents_signales`, liste purgée à
    chaque cycle par l'équipe : elle était quasiment toujours vide au moment où
    le policier jouait. `V` est désormais lu sur la **perception** du
    comportement violent. Le dispatch, lui, reste fondé sur l'acte signalé :
    perception émotionnelle et décision tactique sont ainsi découplées.
  - Une foule correctement répartie ne presse que faiblement le cordon
    (2 à 3 manifestants à moins de 2 m). `K_PRESSION` passe de 8·10⁻⁴ à
    2,5·10⁻³ et `K_GAMMA` de 2·10⁻³ à 5·10⁻³.

  Cible de calibration : à `θ̄ = 0,35`, 15 à 35 % de policiers agressifs au pic ;
  à `θ̄ = 0,65`, moins de 5 %. À vérifier en interface avant la campagne 3.

## [1.1.0] — 2026-08-02

Correctifs issus de la première exécution réelle du modèle (quatre journaux
détaillés, 510 à 1 340 cycles, et deux enregistrements vidéo).

### Ce que l'exécution a confirmé

- La contagion propage : `peur_moy ≈ 0,36` sur les 200 agents dès le cycle 30.
- L'équation d'appréciation est exacte : théorie `|L| = 1 − e^{−8,08·10⁻⁵ × 568}`
  = 0,0449, mesure 0,049.
- L'émergence est graduelle (0 violent pendant 150 à 600 cycles, puis 1, 3, 4,
  6…) et `nb_eligibles_violence` croît de 0 à 22.
- La détection par l'acte, les unités d'arrestation et le dérapage policier
  fonctionnent : 5 arrestations indues sur 9 en mode BEN, 0 en mode base.

### Corrigé

- **Plan d'attaque — l'agresseur restait figé à 5 m de sa cible.** La portée de
  frappe était testée *avant* le déplacement : un manifestant violent
  s'immobilisait à `DIST_HIT` et l'objet se détruisait sans agresseur visible à
  côté. Le modèle de référence (`rioter.attack_victim_target`) avance vers la
  victime à *chaque* cycle puis teste la portée. Corrigé, avec une distance
  d'approche de 1 m pour éviter l'oscillation au contact.
- **Contagion de la tristesse — état absorbant et fuite de masse permanente.**
  Avec `β = 1` et l'opérateur `max`, un agent décroît de 1,0 à 0,75 puis relit un
  voisin encore à 1,0 (activation mélangée) et remonte : la décroissance ne gagne
  jamais. Observé : `EmN` passe de 0,19 à 0,55 en moins de 70 cycles après la
  première arrestation, et 110 à 137 agents sur 200 restent en fuite
  définitivement. `id_beta_tristesse` passe à 1 (β = 0,5) : le voisin d'une cible
  reçoit 0,75, donc `EmN = 0,625 < T_r` — seul l'agent réellement visé fuit.
- **Agglutination de la foule.** Les trois règles de boids appliquées à tous les
  voisins produisaient une dérive collective : les 200 manifestants formaient un
  bloc unique dans le quart du couloir, le second cordon ne voyant plus personne.
  Implémentation de la règle du modèle de référence
  (`base_pedestrian.influence_boid`) : voisin **le plus proche uniquement**,
  inertie de cap, répulsion forte sous 0,5 m, imitation et attraction à 0,05.
  L'ancien régime reste disponible via `id_boids = 0`.
- **Marges de répulsion des façades trop larges.** Elles recouvraient la ligne de
  police et recréaient le « sanctuaire » hors de portée d'incursion qui avait tué
  le scénario du défilé dans la version précédente. Ramenées à 1,2 m (axe Y) et
  2,6 m (axe X en nasse), avec la justification en commentaire.
- **Délai hiérarchique trop strict.** `dur_A`, `dur_B` et `dur_C` étaient remis à
  zéro dès qu'une condition retombait un seul cycle ; en nasse la tension fluctue
  trop pour tenir 30 cycles consécutifs et la police n'intervenait jamais
  (0 arrestation en 510 cycles). Les compteurs sont désormais décrémentés de 2.
- **Répartition des policiers.** `nb_policiers div nb_equipes` perdait jusqu'à
  deux hommes (18 au lieu de 20 en défilé). Le reste de la division est distribué
  sur les premières équipes.
- **En-tête du journal détaillé** collé à la première ligne de données : il est
  désormais écrit comme une ligne CSV et non en `format: "text"`.

### Documentation

- `docs/04_plan_experimental.md` : trajectoire théorique de `L_p` et tableau de
  points de contrôle à 3 600 cycles. **Une observation à 1 000 cycles ne dit
  rien** — `f(L)` y vaut encore 0,95 et presque personne ne peut basculer, ce qui
  vaut pour le modèle de référence comme pour celui-ci.

## [1.0.0] — 2026-08-01

Première version du modèle refondu. Réimplémentation complète et modulaire du
modèle VEP de Rosenberger, Sabouret & Saunier (JFSMA 2025), avec des forces de
l'ordre dotées d'une architecture BEN.

### Ajouté

- **Architecture modulaire** : six modules GAML (paramètres, environnement,
  foule, police, scénarios, métriques) au lieu d'un fichier unique de
  2 919 lignes, et quatre fichiers d'expériences séparés du modèle.
- **Police émotionnelle (contribution PFE)** : stress σ, colère γ, agressivité α
  (General Aggression Model), seuil individuel de dérapage θₚ, interpellations
  hors cadre hiérarchique, comptage des arrestations indues.
- **Boucle de rétroaction police → foule** : l'événement `arrestation injuste`
  du code de référence, désactivé dans celui-ci, est réactivé et engendre de la
  colère chez les témoins.
- **Extension « désescalade »** : posture d'apaisement et désengagement
  alimentent le terme `EmP` de l'équation d'appréciation, jusque-là
  identiquement nul. `L_p` devient réversible.
- **Ordonnancement asynchrone mélangé** (espèce `ordonnanceur`), conforme à la
  section 4.1 de l'article.
- **Indicateurs de flux** : `nb_violents_cumul` et `cycles_violence_cumul`, qui
  distinguent une violence rare et durable d'une violence fréquente et vite
  réprimée.
- **Scripts serveur** : `lancer_campagne.sh` (avec archivage automatique des
  CSV), `suivi.sh`.
- **Chaîne d'analyse Python** : fusion typée, reproduction de la Figure 3,
  figures de sensibilité et de balayage θ̄.
- **Vérification statique** `tools/verif_projet.py` et jeu de données
  synthétique `tools/donnees_synthetiques.py`.
- **Documentation** : modèle formel, architecture, écarts et correctifs, plan
  expérimental, guide serveur.

### Corrigé — par rapport à la version PFE v19

Chaque correctif est paramétrable, afin de pouvoir reproduire l'article, la
version v19 et la version corrigée dans une même campagne. Voir
`docs/03_ecarts_et_correctifs.md`.

- **Contagion émotionnelle** (`id_beta`) : le relais était atténué par
  `charisme × réceptivité` puis amputé de la décroissance dans le cycle même de
  sa réception — la peur mourait avant le premier voisin. Le réflexe est déplacé
  après la décroissance et l'atténuation devient un facteur d'expérience.
- **Détection de la violence** (`id_detection`) : détection par l'ACTE
  (diffusion à 7 m autour de la cible frappée, mémoire purgée chaque cycle),
  conformément à `breakable_item.receive_injuries` du modèle de référence, au
  lieu d'une détection sur l'état interne de l'agent.
- **Périmètre d'une arrestation** (`id_perimetre`) : tout manifestant dans le
  cône 90° / 7 m de l'unité se croit visé, au lieu de la seule cible.
- **Garde-fous de poursuite** : abandon à 20 m de la position de formation,
  dissolution de l'unité à 7 m de perte de vue, portée de frappe à 5 m, saisie
  physique désactivée — les quatre valeurs du modèle de référence.
- **Encerclement** : rayon 7 m, policiers seuls, secteurs à orientation
  aléatoire (au lieu de 2,5 m et 4 directions cardinales incluant les murs).
- **Infériorité numérique** : seuil de ratio 3 (Nassauer) au lieu de 2.
- **Choix de la victime** : objets et policiers concourent avec la même
  fonction d'utilité, au lieu d'une priorité absolue aux objets.
- **Énergie** : la fuite est gratuite (le paramètre correspondant est déclaré
  mais jamais appliqué dans le modèle de référence) ; un agent violent sans
  énergie reste violent.
- **Dénominateur du ratio de violents** : effectif vivant au lieu de l'effectif
  initial (sous-estimation de 8 à 25 %).
- **Verrou anti-oscillation** : désactivé par défaut (absent de l'article).
- **Placement du mobilier urbain** : cinq positions fixes, au milieu du couloir
  en nasse — ce qui restaure le contraste nasse / défilé de la Figure 3.

### Écarté volontairement

- L'espèce `pedestrian` (Social Force Model complet de Moussaïd) : définie mais
  jamais instanciée dans les simulations du modèle de référence.
- Le scénario « place » (`square_world_builder`) : non utilisé dans l'article.
- L'espèce `computer` (géométrie torique générique, 664 lignes) : remplacée par
  un rebouclage manuel en X pour le seul scénario qui en a besoin.

---

# Avant ce dépôt — du 10 mars au 29 juillet 2026

Cette section est en ordre **chronologique direct**, contrairement aux versions
ci-dessus. Elle documente les quatre mois et demi de travail qui précèdent la
création du dépôt.

Les fichiers cités sont dans `archives/gama_workspace/` ; les dates sont leurs
dates de modification réelles. Le préfixe `Sn` est celui de l'espace de travail
de l'auteur et correspond approximativement aux séances de travail et aux
réunions d'encadrement.

## Semaines 1 à 4 — 10 mars au 8 avril

Cadrage et état de l'art. Lecture du modèle d'Epstein (2002) sur la violence
civile, de l'architecture BEN (Bourgais, Taillandier & Vercouter, 2020), de la
théorie OCC des émotions et de la littérature de sciences humaines sur le
maintien de l'ordre — Nassauer (2019) sur les conditions suffisantes de la
violence en manifestation, l'ESIM de Reicher et Stott sur la police
facilitatrice. Prise en main de la plateforme GAMA.

Quatre rapports d'activité hebdomadaires (18 mars, 1er avril ×2, 8 avril).

## S1 — 9 au 27 avril : le modèle d'Epstein

Réimplémentation depuis zéro du modèle de violence civile d'Epstein (2002), pour
s'approprier à la fois le formalisme et GAML.

- `S1-Test Model1.gaml` (9 avril, 2 ko) — premier modèle GAML de l'auteur :
  200 agents, 20 policiers, `L = 0,5`, `k = 2,3`, `T = 0,1`, vision 5.
- `S1-Epstein Model1.gaml` et `S1-Finale_Epstein.gaml` (27 avril) — version
  aboutie : légitimité, aversion au risque, peine de prison `J_max`, zone de
  détention séparée de la zone urbaine.

L'équation `P = 1 − exp(−2,3·C/A)` et la constante `k = 2,3` traversent tout le
projet à partir d'ici.

## S2 — 28 avril au 4 mai : BDI puis BEN

Appropriation de l'architecture cognitive, sur les tutoriels GAMA plutôt que
directement sur le modèle final.

- `S2-BDI_Test.gaml`, `S2-BDI_Tutorial.gaml` — bases de croyances, désirs,
  intentions ; `new_predicate`, `add_desire`, plans.
- `S2-BEN_Test.gaml` (29 avril, 8 ko) — évacuation d'un incendie avec émotions :
  `new_emotion("peur")`, perception de la fumée, partage d'information, fuite.

C'est le socle technique de tout le modèle : `control: simple_bdi`, prédicats,
émotions OCC, personnalité OCEAN.

## S3 — 27 avril au 3 juin : premier squelette VEP

Six itérations, de 2 ko à 50 ko.

- `S3-VEP_model.gaml` (29 avril, 2 ko) — squelette : espèce `Mur`, vision 7,
  `k = 2,3`, émotion `peur`.
- `S3-Test1` à `S3-Test6` — montée en charge progressive : manifestants,
  policiers, murs, premiers scénarios.

## S4 — 18 mai au 3 juin : la géométrie de l'article

Suite à la deuxième réunion d'encadrement, la géométrie est reprise pour
respecter la Figure 2 de l'article, comme l'indique l'en-tête de
`S4-Test1_VEP_Model.gaml` :

> *« La géométrie respecte enfin la Figure 2 du papier : NASSE — couloir étroit,
> murs uniquement sur les côtés, les deux extrémités ne sont PAS murées, c'est
> la police qui les ferme. DÉFILÉ — couloir long avec trois alcôves au nord et
> trois au sud, les routes latérales du papier. »*

Le modèle passe de 54 à 86 ko en cinq itérations.

**En parallèle, la théorie de la police est écrite** : `rapport_policier_v1.pdf`
(18 mai), `ALGORITHME_POLICIER_THEORIQUE_V2.md` (20 mai),
`Support_Reunion_Encadrants.pdf` (20 mai),
`ALGORITHME_POLICIER_THEORIQUE_V1.md` et `rapport_policier_v2.pdf` (26 et
27 mai), `THEORIE_COMPLETE.md` (3 juin), `DECLENCHEMENT_ORDRE.pdf` (4 juin).
C'est là que naissent le stress σ, la colère γ, l'agressivité α du *General
Aggression Model* et les trois conditions de déclenchement A / B / C.

Premiers résultats visuels comparés : `resultat_nasse.png` et
`resultat_defile.png` (26 mai).

## S5 et S6 — 4 au 11 juin : consolidation

Le modèle passe de 79 à 105 ko. Intégration des conditions de déclenchement des
ordres et du délai hiérarchique. `THEORIE_SCENARIOS_INTERVENTION.md` (12 juin).

## S7 — 10 au 16 juin : seuils hétérogènes

Quatre itérations, jusqu'à 120 ko. Changement conceptuel important, annoncé dans
l'en-tête de `S7-Test4_VEP_Model.gaml` :

> *« Seuils HÉTÉROGÈNES par agent, tirés dans [0,1] : `attack_threshold`
> (manifestant) et `theta_p` (policier) ne sont plus des constantes. »*

Sans cette hétérogénéité, le balayage de θ̄ de la campagne 3 n'aurait aucun sens :
tous les policiers déraperaient au même instant.

## S8 — 16 au 18 juin : la séparation en jumeaux

**Décision d'architecture la plus structurante du stage.** Le modèle est scindé
en deux fichiers aux manifestants rigoureusement identiques, dont seul le module
policier diffère :

- `S8-Test1_VEP_SansP.gaml` — police **réactive**, celle de l'article : ni
  émotions, ni agressivité, ni cible passive, ni conditions A/B/C ; l'équipe
  dépêche une unité dès qu'elle perçoit un violent.
- `S8-Test1_VEP_AvecP.gaml` — police **émotionnelle**, la contribution du PFE.
- `S8-Resultats_Combiner.gaml` — les deux dans un même fichier, pour comparer.

Ce principe — *un seul modèle de foule, deux modes de police* — est celui que
le dépôt actuel implémente sous la forme du commutateur `mode_police`.

## S9 — 19 juin au 6 juillet : VEP_Complete et le serveur

Réunification des deux jumeaux, puis premières campagnes sur le serveur de
calcul du GREYC. Quatre variantes `P1` à `P4` explorées le 23 juin,
`VEP_Complete.gaml` figé le 6 juillet (128 ko).

Les commandes serveur consignées dans `notes de stage.txt` datent de cette
période : `screen`, `gama-headless.sh -batch Batch_complet`,
`resultats_20260702.csv`.

Premier audit de fidélité au texte de l'article :
`AUDIT_fidelite_article_vs_code.md` (6 juillet). Début de la rédaction :
`01Problematique.tex` à `04OutilsModele.tex` (1er juillet).

## S10 — 14 au 21 juillet : VEP_minimal

Six versions, tentative de simplification du modèle devenu difficile à
maintenir (134 à 138 ko). Analyse du code source publié de l'article :
`ANALYSE_code_article.md` (13 juillet).

## S11 — 18 au 23 juillet : v1 à v9, puis v12 à v19

Neuf itérations dans l'espace GAMA (`S11-VEP_model-v1` à `v9`, 149 à 158 ko),
reprises dans le dossier de travail sous les noms `VEP_final_v12` à
`VEP_final_v19`. La **v19** (21 juillet, 160 ko, 2 919 lignes) est déclarée
version finale du PFE.

Dernier rapport d'activité : Semaine 17/19, 23 juillet.

## 28 et 29 juillet : le constat

Les résultats de la v19 s'écartent nettement de ceux publiés. Sur les sept
observables de la Figure 3, **aucun n'est reproduit, et certains sont inversés**.
Trois documents d'analyse sont produits :

- `DOCUMENTATION_CODE_VEP.md` (28 juillet) — état des lieux du code v19 ;
- `ANALYSE_ecart_article_vs_v19.md` (29 juillet) — comparaison au **texte** de
  l'article : la v19 est conforme sur 12 points sur 13, mais le relais de
  contagion est mort ;
- `ANALYSE_COMPLETE_VEP2025_vs_v19.md` (29 juillet) — comparaison au **code**
  publié, et non au texte. Quatre causes racines identifiées, huit défauts
  relevés dans le code de référence lui-même, et reconstitution du plan
  expérimental réel de l'article depuis ses dix fichiers
  `simulation_kettling_*.gaml`.

**Ces quatre causes racines deviennent les quatre facteurs d'expérience du
dépôt** (`id_beta`, `id_detection`, `id_perimetre`, `id_kL`) : plutôt que de
choisir une interprétation, le modèle refondu les rend paramétrables et mesure
leur effet. Un problème de reproductibilité devient un résultat — c'est la
section 3 de `docs/08_resultats.md`.

Le 1er août, la reconstruction modulaire commence : c'est la version 1.0.0.

# 06 — Protocole de validation : les 15 tests, mode d'emploi

---

## Comment ça marche

**Toujours la même expérience : `VEP_complet`** (fichier `simulations/EXP_gui.gaml`).
Pour chaque test, on ouvre l'expérience, on règle les paramètres du tableau, on lance, **la simulation se met en pause toute seule** au nombre de cycles demandé.

Trois choses à savoir :

1. Le paramètre **`NUMERO DU TEST`** sert à nommer le journal. Test 7 en défilé base → `resultats/journal_T07_defile_base.csv`. Sans lui, deux tests du même scénario s'écraseraient.
2. Le paramètre **`Duree du test (cycles)`** vaut 3 600 partout sauf pour les tests 1 et 2. La pause est automatique.
3. **Tous les paramètres non cités dans une ligne du tableau gardent leur valeur par défaut.** On ne change que ce qui est écrit.

Après chaque test :

```bash
python3 scripts/verifier_journal.py resultats/journal_T07_defile_base.csv
```

Et à la fin, tout d'un coup :

```bash
python3 scripts/verifier_journal.py resultats/journal_T*.csv
```

---

## Le tableau des 15 tests

Colonnes = les paramètres à régler dans l'interface. `—` signifie « laisser la valeur par défaut ».

| N° | Cycles | Scénario | Mode police | Contagion | Objets | θ moyen | Autre paramètre à changer | Journal produit |
|---|---|---|---|---|---|---|---|---|
| **1** | 600 | 0 nasse | 0 base | — | — | — | Nb manifestants **60**, Nb policiers **8** | `journal_T01_nasse_base.csv` |
| **2** | 600 | 1 défilé | 0 base | — | — | — | Nb manifestants **60**, Nb policiers **8** | `journal_T02_defile_base.csv` |
| **3** | 3600 | 0 nasse | 0 base | — | — | — | — | `journal_T03_nasse_base.csv` |
| **4** | 3600 | 1 défilé | 0 base | — | — | — | — | `journal_T04_defile_base.csv` |
| **5** | 3600 | 0 nasse | 0 base | — | **0** | — | — | `journal_T05_nasse_base.csv` |
| **6** | 3600 | 1 défilé | 0 base | — | **0** | — | — | `journal_T06_defile_base.csv` |
| **7** | 3600 | 0 nasse | 0 base | **0** | — | — | — | `journal_T07_nasse_base.csv` |
| **8** | 3600 | 1 défilé | 0 base | **0** | — | — | — | `journal_T08_defile_base.csv` |
| **9** | 3600 | 1 défilé | **1 BEN** | — | — | **0** | — | `journal_T09_defile_BEN.csv` |
| **10** | 3600 | 0 nasse | **1 BEN** | — | — | **0** | — | `journal_T10_nasse_BEN.csv` |
| **11** | 3600 | 1 défilé | **1 BEN** | — | — | **4** | — | `journal_T11_defile_BEN.csv` |
| **12** | 3600 | 1 défilé | **1 BEN** | — | — | **0** | Désescalade policière = **1** | `journal_T12_defile_BEN.csv` |
| **13** | 3600 | 1 défilé | 0 base | — | — | — | beta contagion peur = **0** | `journal_T13_defile_base.csv` |
| **14** | 3600 | 1 défilé | 0 base | — | — | — | Détection par l'acte = **0** | `journal_T14_defile_base.csv` |
| **15** | 3600 | 1 défilé | 0 base | — | — | — | Boids = **0** | `journal_T15_defile_base.csv` |

Valeurs par défaut, pour mémoire : 200 manifestants, 20 policiers, contagion 1, objets 1, β peur 2, β tristesse 1, boids 1, k_L 1, détection 1, périmètre 1, θ moyen 2, désescalade 0, journal détaillé activé.

**Durée totale : environ 2 h 30.**

---

## Ce que chaque groupe doit montrer

### Tests 1–2 — le modèle tourne (10 min)

À regarder à l'œil, dans la fenêtre « Manifestation » :

- les agents bougent dès le premier cycle ;
- la foule occupe **tout** le couloir, et les **deux** cordons ont du monde devant eux ;
- en défilé, la foule avance et ressort de l'autre côté ;
- les 5 objets jaunes sont visibles ;
- un manifestant violent (rouge) est **collé** à sa cible quand il frappe.

Si les agents ne bougent pas : `docs/05_guide_serveur.md` §1.4.

### Tests 3–6 — le moteur de foule (1 h)

C'est le socle. Le mode BEN se greffe dessus : tant que ces quatre-là ne passent pas, rien d'autre n'a de sens.

Le script doit donner **OK partout**. En particulier :

| Grandeur | Cible |
|---|---|
| `peur_moy` | 0,35 – 0,40 |
| `EmN_moy` | 0,18 – 0,30 et **stable** |
| agents en retraite (90ᵉ centile) | < 15 % |
| `k_L` déduit du journal | **code (1,7e-3)** |
| `f(L)` projeté à 14 400 cycles | ≤ 0,55 |
| violents | croissants, pic ≥ 2 |
| objets détruits | ≥ 1 |

**Et surtout, le contraste entre le test 3 (nasse) et le test 4 (défilé)** :

| Projeté à 14 400 cycles | nasse | défilé |
|---|---|---|
| objets détruits | **beaucoup plus** | moins |
| arrestations | moins | **plus** |
| pic de violents | **plus élevé** | moins |

En nasse le mobilier est au milieu du couloir, loin des cordons : on casse sans être vu. En défilé il fait face aux embouchures tenues par la police. Si les deux scénarios donnent la même chose, la détection par l'acte ne joue pas.

### Tests 7–8 — les témoins sans contagion (40 min)

**Le test le plus important du protocole.** L'article dit que sans contagion, la violence disparaît presque et les arrestations avec. Vérification :

```bash
python3 scripts/verifier_journal.py --temoin resultats/journal_T07_nasse_base.csv resultats/journal_T08_defile_base.csv
```

| Grandeur | Cible (témoin) |
|---|---|
| `peur_moy` | **< 0,15** |
| `EmN_moy` | **< 0,10** |
| `L_moy` à 3 600 cycles | > −0,05 |
| violents | **0 ou 1** |
| arrestations | **0** |

Si les tests 7–8 ressemblent aux tests 3–4, la contagion ne sert à rien dans le modèle — c'était le défaut de la version v19.

### Tests 9–12 — la contribution PFE (40 min)

| Grandeur | Tests 9 et 10 (θ̄ = 0,35) | Test 11 (θ̄ = 0,65) |
|---|---|---|
| `sigma_moy` | 0,3 – 0,7 | 0,3 – 0,7 |
| `alpha_max` vs `theta_moy` | **α franchit θ** régulièrement | α reste sous θ |
| policiers agressifs au pic | **15 – 35 %** de l'effectif | **< 5 %** |
| arrestations indues | **> 0** | ≈ 0 |

C'est la cible de calibration de votre contribution. Si à θ̄ = 0,35 aucun policier ne devient agressif, relever `K_PRESSION` dans `VEP_parametres.gaml` ; si à θ̄ = 0,65 plus de 5 % le deviennent, l'abaisser. **Le balayage de la campagne 3 n'a de sens que si ces deux bornes se comportent différemment.**

Test 12 à comparer directement au test 9 : `soulagement_moy` doit être non nul, et `L_moy` en fin de run **moins négatif** qu'au test 9. C'est la démonstration que le terme `EmP` fonctionne — l'appréciation devient réversible, ce qu'aucun modèle de la littérature ne fait.

### Tests 13–15 — les leviers répondent (30 min)

Chacun doit donner un résultat **franchement différent** du test 4 (même scénario, réglages par défaut) :

| Test | Attendu |
|---|---|
| **13** β peur = 0 | `peur_moy` s'effondre sous 0,15, `L_moy` reste > −0,08 — c'est le comportement de la v19 |
| **14** détection sur l'état | nettement **plus** d'arrestations, **moins** de violents simultanés |
| **15** boids 3 règles | la foule s'agglutine visuellement en un bloc, un cordon se retrouve désert |

Sinon le facteur correspondant est inerte, et on le découvrirait après 288 simulations.

---

## Feuille de relevé

| Test | peur | EmN | retraite % | L à 3 600 | f(L) projeté | violents pic | objets | arrest. | indues | verdict |
|---|---|---|---|---|---|---|---|---|---|---|
| 1 | | | | | | | | | | |
| 2 | | | | | | | | | | |
| 3 | | | | | | | | | | |
| 4 | | | | | | | | | | |
| 5 | | | | | | | | | | |
| 6 | | | | | | | | | | |
| 7 | | | | | | | | | | |
| 8 | | | | | | | | | | |
| 9 | | | | | | | | | | |
| 10 | | | | | | | | | | |
| 11 | | | | | | | | | | |
| 12 | | | | | | | | | | |
| 13 | | | | | | | | | | |
| 14 | | | | | | | | | | |
| 15 | | | | | | | | | | |

---

## Re-test après la version 1.3.0

Les correctifs de la 1.3.0 touchent le rythme d'arrestation, la désescalade et le
placement du mobilier en défilé. Cinq tests suffisent à les valider :

| Test à refaire | Ce qui doit changer |
|---|---|
| **3** (nasse) et **4** (défilé) | arrestations projetées ≤ 60, effectif restant ≥ 120 |
| **12** (désescalade) | la violence ne doit **plus** tomber à zéro ; `L_moy` négatif mais moins qu'au test 9 |
| **14** (détection sur l'état), **à refaire en NASSE** | doit maintenant diverger nettement du test 3 |

Les tests 7 et 8 (témoins sans contagion) et 9 à 11 (balayage θ̄) sont déjà
concluants et n'ont pas besoin d'être refaits.

---

## Feu vert pour la campagne

1. tests **3 à 6** : OK sur tous les critères bloquants, **y compris les
   arrestations projetées (≤ 60) et l'effectif restant (≥ 120)** ;
2. tests **7 et 8** : violence et arrestations quasi nulles, contraste net avec 3 et 4 ;
3. tests **3 et 4** : nettement différents l'un de l'autre ;
4. tests **9 et 11** : comportements différents sur les policiers agressifs et les arrestations indues ;
5. `k_L` déduit des journaux = **code (1,7·10⁻³)**.

Puis, dans l'ordre : `Sensibilite` → `Figure3_*` → `Balayage_theta` (`docs/04_plan_experimental.md`).

---

## Deux mises en garde

**Une seule graine par test.** Traitez tout écart de moins de 50 % comme non concluant. Ce qu'on valide ici, ce sont des ordres de grandeur et des présences/absences de mécanisme — pas des effets fins. Ceux-ci demandent les 6 réplications de la campagne.

**3 600 cycles = 25 % de la campagne.** À ce stade `f(L)` vaut encore 0,80 et seuls 10 à 20 % des agents peuvent basculer. Les valeurs finales ne se lisent qu'à 14 400 cycles, en batch. On valide des mécanismes, pas des résultats.

---

## Annexe — pourquoi ne pas affaiblir les paramètres

Un paramètre trop conservateur ne casse rien de visible : il **écrase silencieusement tous les contrastes**. Si aucune condition ne produit assez de violence, alors avec ou sans contagion, avec ou sans objets, nasse ou défilé — tout se ressemble, et la campagne ne mesure rien.

C'est exactement ce que faisait `k_L = 8,5·10⁻⁴` : à 14 400 cycles `f(L)` valait 0,58 au lieu de 0,51, soit 40 % d'agents éligibles au lieu de 50 %. La différence paraît mince ; elle divise par deux la marge dans laquelle les conditions peuvent se distinguer. **`id_kL` vaut donc 1 par défaut depuis la version 1.2.0.**

### Audit complet face à l'article

| Paramètre | Article | Ce modèle | |
|---|---|---|---|
| `T_v` seuil d'inhibition | 1,0 | 1,0 | ✔ |
| `T_r` résistance à fuir | 0,7 | 0,7 | ✔ |
| `k_ε` (Epstein) | 2,3 | 2,3 | ✔ |
| `k_L` | 8,5e-4 (texte) / **1,7e-3 (code)** | **1,7e-3** | ✔ code |
| `f(L) = 1 − 0,5·|L|` | 0,5 | 0,5 | ✔ |
| distance de vision | 7 m | 7 m | ✔ |
| incursion spatiale | 1,2 m | 1,2 m | ✔ |
| ratio d'infériorité | 3 | 3 | ✔ |
| rayon d'encerclement | 7 m, policiers seuls | 7 m, policiers seuls | ✔ |
| décroissance des émotions | 0,25 / cycle | 0,25 / cycle | ✔ |
| intensité peur / tristesse | 0,5 / 1,0 | 0,5 / 1,0 | ✔ |
| seuil de contagion | 0,25 | 0,25 | ✔ |
| énergie initiale | 300 | 300 | ✔ |
| coût énergétique de la fuite | déclaré, **jamais appliqué** | 0 | ✔ |
| portée de frappe | 5 m | 5 m | ✔ |
| résistance d'un objet | 180 | 180 | ✔ |
| réapparition d'un objet | 300 cy | 300 cy | ✔ |
| nombre d'objets | 5, positions fixes | 5, positions fixes | ✔ |
| résistance à l'arrestation | 15 | 15 | ✔ |
| distance d'arrestation | 0,5 m | 0,5 m | ✔ |
| taille d'une unité | 3 | 3 | ✔ |
| abandon de poursuite | 20 m | 20 m | ✔ |
| perte de vue de la cible | 7 m | 7 m | ✔ |
| séparation des boids | 0,5 m | 0,5 m | ✔ |
| manifestants | 200 | 200 | ✔ |
| policiers | 10 → 56 | 10 → 56 | ✔ |
| durée | 14 400 cy (code) | 14 400 cy | ✔ |
| réplications | 6 | 6 | ✔ |

**Un seul écart assumé : `β_tristesse = 0,5`.** La contagion de la **peur** reste non atténuée (`β = 1`, lecture littérale du texte) — c'est elle qui porte le contraste « avec / sans contagion », puisque c'est elle qui érode `L_p` dans toute la foule. Seule la tristesse est amortie, parce qu'à `β = 1` l'opérateur `max` en fait un état absorbant : mesuré, 130 agents sur 200 restaient en fuite définitivement. L'amortissement ne touche donc pas le mécanisme qui produit les contrastes, seulement celui qui les détruisait.

**À ne jamais affaiblir** : `k_L`, `β_peur`, l'intensité de la peur, la portée de frappe, le nombre d'objets, les marges de répulsion des façades. Chacun, baissé, éteint un contraste.

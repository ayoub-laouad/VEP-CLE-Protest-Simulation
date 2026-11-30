# 08 — Résultats des campagnes

**600 simulations analysées** sur 611 exécutées, plan complet, aucune cellule incomplète.
Les 11 lignes non retenues sont les réplications surnuméraires de la cellule
rejouée après correction du défaut 1.4.3 : le plan est ramené à 12 réplications
par cellule pour rester équilibré.
Toutes les moyennes sont sur 12 réplications (campagnes 1 et 2) ou 6 (campagne 3).
`d` est le d de Cohen, `p` le test de Mann-Whitney bilatéral.

| Campagne | Simulations | Fichiers |
|---|---|---|
| Sensibilité (avec contagion) | 288 | `sensibilite_*.csv` + `rattrapage_defile.csv` |
| Témoin (sans contagion) | 48 | `sensibilite_*.csv` |
| Figure 3 (axe du ratio) | 144 | `figure3_*.csv` |
| Balayage θ̄ (contribution) | 120 | `theta_*.csv` |

Reproduction : `python3 scripts/analyser.py` puis `python3 scripts/figures_memoire.py`.
La sortie brute des tests est archivée dans `08_resultats_sortie_brute.txt`.

---

## 1. L'affirmation centrale de l'article est reproduite

> *« Sans contagion émotionnelle, la violence disparaît presque et les arrestations avec. »*
> (Rosenberger, Sabouret & Saunier, 2025, §4.2)

Comparaison du témoin `contagion = false` au réglage de référence
(β = 1,0 ; k_L = 1,7·10⁻³), 24 simulations par condition et par scénario.

### Nasse

| Indicateur | sans contagion | avec | Δ | d | p |
|---|---:|---:|---:|---:|---:|
| violents cumulés | 17,4 | 66,0 | **+279 %** | 10,17 | < 10⁻⁴ |
| arrestations | 5,4 | 46,5 | **+759 %** | 12,19 | < 10⁻⁴ |
| objets détruits | 22,9 | 60,6 | +165 % | 5,91 | < 10⁻⁴ |
| coups portés | 4 290 | 11 250 | +162 % | 5,91 | < 10⁻⁴ |
| émotions négatives `EmN` | 0,026 | 0,172 | +554 % | 28,52 | < 10⁻⁴ |
| appréciation `L` | −0,210 | −0,664 | −216 % | −10,17 | < 10⁻⁴ |

### Défilé

| Indicateur | sans contagion | avec | Δ | d | p |
|---|---:|---:|---:|---:|---:|
| violents cumulés | 33,4 | 68,2 | **+104 %** | 6,36 | < 10⁻⁴ |
| arrestations | 30,1 | 65,3 | **+117 %** | 6,66 | < 10⁻⁴ |
| cycles de violence | 1 315 | 2 873 | +119 % | 3,73 | < 10⁻⁴ |
| objets détruits | 4,1 | 8,9 | +117 % | 2,85 | < 10⁻⁴ |
| émotions négatives `EmN` | 0,075 | 0,190 | +154 % | 7,33 | < 10⁻⁴ |

**Une exception, et elle est instructive.** Le `ratio_max_violents` — l'indicateur
même de la Figure 3 de l'article — ne bouge pas en défilé : 0,036 contre 0,039,
soit +9 % avec p = 0,17. Le mécanisme dont l'article fait la clé de l'émergence
laisse son propre indicateur indifférent. C'est le point de départ de la
section 3.

*Figure : `figures/fig2_contagion_temoin.png`*

---

## 2. Le contraste entre scénarios est reproduit

288 simulations, plan de sensibilité complet, les deux scénarios équilibrés.

| Indicateur | Défilé | Nasse | Δ | d | p |
|---|---:|---:|---:|---:|---:|
| ratio max de violents | 0,034 | **0,053** | +54 % | 1,52 | < 10⁻⁴ |
| cycles de violence cumulés | 2 578 | **60 412** | +2 243 % | 3,19 | < 10⁻⁴ |
| objets détruits | 7,8 | **55,6** | +610 % | 8,90 | < 10⁻⁴ |
| coups portés | 1 986 | **10 283** | +418 % | 8,29 | < 10⁻⁴ |
| arrestations | **50,8** | 32,0 | −37 % | −2,00 | < 10⁻⁴ |
| violents cumulés | 54,3 | 53,5 | −1 % | −0,08 | 0,96 |

Conforme à l'article : la violence est plus intense en nasse, les arrestations
plus nombreuses en défilé.

**Le résultat le plus intéressant est la dernière ligne.** Le nombre de
manifestants qui basculent dans la violence est *rigoureusement le même* dans les
deux scénarios (54,3 contre 53,5, d = 0,08). Ce qui change n'est pas combien de
gens deviennent violents, mais **combien le sont en même temps, et combien de
temps** — d'où un facteur 23 sur les cycles de violence cumulés. La nasse ne
radicalise pas davantage : elle empêche la dispersion, donc la simultanéité, donc
la vandalisation. En défilé, le mobilier fait face aux embouchures tenues par la
police, il est cassé sous les yeux des cordons, l'arrestation suit ; en nasse il
est au milieu du couloir, hors de portée de détection.

*Figure : `figures/fig6_scenarios.png`*

---

## 3. Flux et stock : les deux visages de l'émergence

C'est la contribution méthodologique de ce travail, et elle sort des données
sans avoir été cherchée.

L'article résume l'émergence par un seul nombre : le **ratio maximum de
manifestants violents**, un *stock* — combien d'agents sont violents au pic. Nos
données montrent que ce stock est régulé par la police et qu'il est un mauvais
témoin du phénomène. Le *flux* — combien d'agents ont basculé au total, et
pendant combien de cycles — raconte une tout autre histoire.

| Facteur | Effet sur le **flux** (violents cumulés) | Effet sur le **stock** (ratio max) |
|---|---|---|
| relais de contagion β : 0,0 → 1,0 | **+26 %**, d = 1,62, p < 10⁻⁴ | +1 %, d = 0,04, p = 0,11 |
| érosion k_L : texte → code | **+32 %**, d = 2,60, p < 10⁻⁴ | +13 %, d = 0,34, p < 10⁻³ |
| détection : état → acte | −1 %, d = −0,06, p = 0,58 | **+24 %**, d = 0,64, p < 10⁻⁴ |

Les deux paramètres émotionnels gouvernent le flux et laissent le stock presque
intact. Le mécanisme de détection fait exactement l'inverse : il ne change pas
d'un iota le nombre de gens qui basculent, mais il double la durée pendant
laquelle ils restent violents (`cycles_violence_cumul` +93 %, d = 0,61) et fait
monter le pic de 24 %. **Les facteurs sont orthogonaux** : la contagion fabrique
des violents, la détection décide combien de temps ils le restent.

Conséquence pratique : le `ratio_max_violents` seul ne permet pas de conclure
qu'un mécanisme émotionnel est actif ou inerte. Un modèle sans contagion
fonctionnelle — comme la version v19 de ce PFE — peut afficher un ratio maximum
correct tout en n'ayant aucune dynamique d'émergence. **Il faut publier le flux
à côté du stock.**

*Figure : `figures/fig3_mecanismes.png`*

---

## 4. Effet du ratio policiers-manifestants

144 simulations, 6 ratios de 0,05 à 0,28, mobilier urbain présent.

| Ratio | Policiers | Nasse — ratio max | Nasse — arrest. | Défilé — ratio max | Défilé — arrest. |
|---:|---:|---:|---:|---:|---:|
| 0,05 | 10 | 0,067 | 42,7 | 0,047 | 47,0 |
| 0,10 | 20 | 0,065 | 47,8 | 0,054 | 51,5 |
| 0,15 | 30 | 0,069 | 50,8 | 0,050 | 65,2 |
| 0,20 | 40 | 0,070 | 47,9 | 0,045 | 59,1 |
| 0,24 | 48 | 0,067 | 48,7 | 0,045 | 55,6 |
| 0,28 | 56 | 0,070 | 50,2 | 0,042 | 59,0 |

**Ce que nous reproduisons.** La nasse reste plus violente que le défilé à tous
les ratios sans exception. Les arrestations restent élevées en défilé (47 à 65)
sur toute la plage. La destruction de mobilier s'effondre en défilé quand la
police se densifie (40,5 objets à ratio 0,05 contre 12,8 à 0,28) alors qu'elle
reste stable en nasse (66,8 contre 60,5) — le mobilier y est hors de vue.

**Ce que nous ne reproduisons pas.** L'article annonce que le ratio *fait
décroître* le ratio maximum de violents. Sur le stock, la décroissance est faible
et non significative en défilé (ρ = −0,199, p = 0,093) et absente en nasse
(ρ = +0,122, p = 0,31). **Sur le flux, en revanche, elle est nette et
significative dans les deux scénarios** : ρ = −0,394 (p < 10⁻³) en nasse et
ρ = −0,421 (p < 10⁻³) en défilé, avec les coups portés qui suivent (ρ = −0,32 et
−0,29). Plus il y a de policiers, moins de manifestants basculent — mais le pic
instantané, lui, ne bouge pas.

C'est exactement la lecture de la section 3, et cela renforce l'idée que
l'indicateur de la Figure 3 sature. Nous suggérons que l'effet du ratio annoncé
dans l'article est réel mais qu'il porte sur le flux, et que l'indicateur choisi
pour l'illustrer n'était pas le plus sensible.

*Figure : `figures/fig1_ratio_policiers.png`*

---

## 5. Contribution : le seuil de dérapage policier

120 simulations, police BEN active, 20 policiers, θ̄ ∈ {0,35 ; 0,45 ; 0,50 ;
0,55 ; 0,65}, θₚ ~ N(θ̄ ; 0,15).

### H1 — le seuil gouverne le dérapage

| θ̄ | Nasse — policiers en dérapage (/20) | Nasse — arrest. indues | Défilé — dérapage | Défilé — indues |
|---:|---:|---:|---:|---:|
| 0,35 | **15,0** (75 %) | 33,5 | **18,5** (93 %) | 40,8 |
| 0,45 | 10,7 | 22,3 | 12,5 | 24,5 |
| 0,50 | 7,0 | 13,2 | 9,0 | 16,2 |
| 0,55 | 5,2 | 8,2 | 5,3 | 7,8 |
| 0,65 | **2,0** (10 %) | 1,0 | **1,8** (9 %) | 2,3 |

Corrélations de Spearman : ρ(θ̄, policiers en dérapage) = **−0,969** en nasse et
**−0,984** en défilé ; ρ(θ̄, arrestations indues) = **−0,943** et **−0,955**
(tous p < 10⁻¹⁰). La relation est monotone et quasi déterministe sur toute la
plage : le seuil individuel calibré selon le *General Aggression Model* pilote
effectivement le comportement hors cadre hiérarchique.

À θ̄ = 0,35, **40,8 arrestations indues en défilé** — c'est-à-dire davantage
d'interpellations de manifestants pacifiques que d'interpellations légitimes. La
police cesse d'être un régulateur.

### H2 — la violence est minimale à θ̄ ≈ 0,50

| θ̄ | 0,35 | 0,45 | 0,50 | 0,55 | 0,65 |
|---|---:|---:|---:|---:|---:|
| Nasse — ratio max de violents | 0,073 | 0,068 | **0,059** | 0,063 | 0,096 |
| Défilé — ratio max de violents | 0,076 | 0,073 | **0,063** | 0,067 | 0,107 |

**La courbe est en U dans les deux scénarios**, avec un minimum net à θ̄ = 0,50 et
une remontée de +62 % (nasse) et +70 % (défilé) à θ̄ = 0,65. Les deux branches ont
des causes opposées :

- **à gauche** (θ̄ = 0,35), la police dérape, les arrestations indues nourrissent
  la colère des témoins, `L` s'érode plus vite, le seuil de passage à la violence
  baisse — la boucle de rétroaction `arrestation injuste → colère → violence` est
  fermée et s'auto-entretient ;
- **à droite** (θ̄ = 0,65), la police ne réagit plus assez : `σ` moyen monte à
  0,71 (nasse) et 0,79 (défilé) contre 0,15 et 0,47 à θ̄ = 0,35, les policiers
  saturent de stress sans intervenir, les violents ne sont plus retirés de la
  foule et le pic monte.

Ce résultat n'est pas dans l'article, qui ne modélise pas d'état interne
policier. Il donne une lecture quantitative de l'observation de Nassauer (2019)
sur le *dérapage* policier comme condition suffisante de la violence, et il
suggère qu'il existe une **réactivité policière optimale** : ni trop basse
— dérapage —, ni trop haute — abdication.

*Figure : `figures/fig4_theta_derapage.png`*

### H3 — la désescalade répare l'appréciation

Extension proposée : un policier peu agité, non engagé et au contact de la foule
adopte une posture d'apaisement ; une unité qui se dissout sans arrestation
produit le même effet. Le terme `EmP` de l'équation d'appréciation est alors
alimenté, ce qui rend `L` réversible.

| Indicateur | Nasse OFF | Nasse ON | Δ | d | p | Défilé OFF | Défilé ON | Δ | d | p |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| appréciation `L` | −0,690 | **−0,590** | +14 % | 5,87 | < 10⁻⁴ | −0,754 | **−0,657** | +13 % | 4,67 | < 10⁻⁴ |
| ratio max de violents | 0,072 | 0,060 | −16 % | −0,47 | < 10⁻³ | 0,077 | 0,065 | −16 % | −0,51 | < 10⁻³ |
| violents cumulés | 70,0 | 59,4 | −15 % | −3,61 | < 10⁻⁴ | 67,3 | 60,8 | −10 % | −2,27 | < 10⁻⁴ |
| coups portés | 18 219 | 16 228 | −11 % | −2,67 | < 10⁻⁴ | 17 683 | 16 353 | −8 % | −1,16 | < 10⁻⁴ |
| arrestations | 48,0 | 36,4 | −24 % | −0,78 | 0,004 | 38,0 | 35,0 | −8 % | −0,20 | 0,55 |
| désengagements | 0 | 24,0 | — | 2,47 | < 10⁻⁴ | 0 | 95,4 | — | 3,08 | < 10⁻⁴ |

La désescalade agit **sur le flux et sur le stock à la fois**, ce qu'aucun autre
facteur du modèle ne fait. L'effet le plus fort porte sur `L` lui-même
(d = 5,87), ce qui était le mécanisme visé : sans `EmP`, `L` est une variable
monotone décroissante, une fois la confiance perdue elle ne revient jamais. C'est
la limite que l'article signale explicitement et laisse ouverte.

La réduction de la violence est modérée (−10 à −16 %) mais systématique, dans les
deux scénarios et à tous les θ̄. La désescalade ne supprime pas l'émergence : elle
la ralentit. C'est cohérent avec la littérature ESIM (Reicher & Stott), qui
présente la facilitation policière comme un facteur de modération et non comme
une garantie.

*Figure : `figures/fig5_desescalade.png`*

---

## 6. Ce que le rapport peut affirmer

1. **Le modèle reproduit le résultat central de l'article** : sans contagion
   émotionnelle, la violence et les arrestations s'effondrent (jusqu'à −88 %
   d'arrestations en nasse, d > 10). La version v19 du PFE ne le faisait pas.
2. **Le contraste nasse / défilé est reproduit** sur les cinq observables, et
   à tous les ratios policiers-manifestants.
3. **Le nombre d'agents qui basculent est identique dans les deux scénarios.**
   Le confinement ne radicalise pas davantage, il synchronise. C'est un résultat
   nouveau, invisible avec le seul indicateur de la Figure 3.
4. **Flux et stock répondent à des facteurs orthogonaux.** Les paramètres
   émotionnels gouvernent le flux, la sémantique de détection gouverne le stock.
   Publier le seul ratio maximum masque la moitié du phénomène.
5. **La police émotionnelle produit une courbe de violence en U.** Il existe un
   seuil de dérapage optimal (θ̄ ≈ 0,50) ; en deçà la police fabrique la violence
   qu'elle est censée contenir, au-delà elle cesse de la contenir.
6. **La désescalade rend `L` réversible et réduit la violence de 10 à 16 %**,
   sur le flux comme sur le stock. C'est une réponse quantitative à une question
   que l'article laisse explicitement ouverte.

---

## 7. Limites à déclarer

- **Une seule graine par réplication**, 6 à 12 réplications par cellule. Les
  effets rapportés ont tous d > 0,4 et p < 0,01 ; les effets plus fins ne sont
  pas détectables avec ce plan.
- **Le mode BEN n'a été balayé qu'à un seul ratio** (20 policiers pour 200
  manifestants). L'interaction θ̄ × ratio n'est pas explorée.
- **Le facteur « mobilier urbain » n'a pas été croisé** avec le ratio dans la
  campagne 2 : toutes les simulations de la Figure 3 ont le mobilier activé.
  L'affirmation 5 de l'article (les objets augmentent la violence en défilé et la
  diminuent en nasse) n'est donc pas testée directement ici.
- **Quatre mécanismes d'implémentation du modèle de référence ne sont pas
  documentés dans l'article** (relais de contagion, sémantique de détection,
  périmètre émotionnel de l'arrestation, valeur de k_L). Nous les avons rendus
  paramétrables plutôt que d'en choisir un ; les résultats de la section 3
  montrent que ce choix n'est pas neutre — k_L seul déplace le flux de 32 %.
- **Un défaut d'implémentation a été trouvé tardivement** : un opérateur à lambda
  imbriqué dans un ternaire GAML provoquait une exception Java qui interrompait
  la simulation sans écrire sa ligne. Il touchait exclusivement la cellule la plus
  violente du plan (défilé, β = 1,0, k_L = 1,7·10⁻³), c'est-à-dire celle qui crée
  le plus d'unités d'arrestation. Les 21 lignes concernées ont été rejouées après
  correction et sont incluses ici. Voir `CHANGELOG.md`, version 1.4.3.

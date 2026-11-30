# 03 — Écarts au modèle de référence et correctifs

Ce document consigne l'audit code-à-code entre le dépôt `VEP_2025` (Rosenberger, Sabouret & Saunier, JFSMA 2025) et la version PFE précédente (`VEP_final_v19.gaml`), et justifie chaque choix du présent modèle. Il est la matière première de la section « discussion » du mémoire.

---

## 0. Le problème de départ

La version v19 reproduisait fidèlement les équations de l'article mais **manquait ou inversait sept observables sur sept** :

| Observable | Article (Figure 3) | v19 (229 simulations) | |
|---|---|---|---|
| ratio maximum de manifestants violents | 0,04 – 0,18 | 0,005 – 0,04 | ✗ ×5 à ×10 trop bas |
| nombre d'arrestations | 0 – 45 | 15 – 57 | ✗ jamais nul |
| effet de la contagion | décisif | marginal | ✗ absent |
| nasse vs défilé (violence) | nasse > défilé | défilé > nasse | ✗ inversé |
| effet du ratio sur la violence | décroissant | croissant | ✗ inversé |
| effet du ratio sur les arrestations en nasse | décroissant | croissant | ✗ inversé |
| effet du mobilier urbain | contradictoire selon le scénario | quasi nul | ✗ absent |

L'écart n'était pas de calibration. Quatre mécanismes en rendent compte, tous **présents dans le code de référence mais absents ou neutralisés en v19**. Chacun est désormais un facteur d'expérience, ce qui transforme un problème de reproductibilité en résultat publiable.

---

## 1. Sémantique de la contagion émotionnelle (`id_beta`)

### Le constat

Le **texte** de l'article (§3.2) écrit :

> « Une émotion `Em_x` ressentie par un agent peut venir de plusieurs sources et se voit affecter une intensité **égale à l'intensité maximale venant de ces sources**. »

Le **code** de l'article (`rioter.gaml`, `process_emotional_contagion`) fait tout autre chose :

```gaml
result_intensity <- already_possessed_emotion.intensity
                  + single_collected_emotion.intensity * emotion_contagion_factor;
```

Une **accumulation additive** sur environ 25 voisins dans les 7 m, soit un gain de l'ordre de 3,0 par cycle contre une décroissance de 0,25 : la peur sature toute la foule. Et — point capital — l'émotion est copiée **avec son agent cause** (le policier). Or `update_police_liking` ne compte que les émotions dont la cause est un policier : c'est donc la contagion qui fait chuter `L_p` chez les agents qui n'ont jamais vu un policier de près.

La v19 avait lu « max » dans le texte mais conservé la multiplication de la version « somme » :

```gaml
int_peur <- min(1.0, max(int_peur, v.int_peur * facteur));   // facteur ≈ 0,45
```

### La démonstration

Le réflexe s'exécutait **avant** la décroissance de 0,25. Pour une peur de source à 0,50 :

| saut | intensité reçue | après décroissance |
|---|---|---|
| source (au cordon) | 0,50 | 0,25, ré-alimentée chaque cycle |
| voisin 1 | 0,50 × 0,45 = **0,225** | **0,00** |

**La peur mourait avant le premier voisin.** La tristesse (1,0) atteignait deux sauts puis s'éteignait. Le résultat « contagion ON/OFF : effet marginal » n'était donc pas un résultat, mais un mécanisme éteint.

### Le correctif

`β ∈ {0 ; 0,5 ; 1}` décide si le filtre `χ·ρ` est **aussi** un coefficient d'atténuation, et le réflexe est déplacé **après** la décroissance :

```gaml
float g <- CONTAGION_BETA + (1.0 - CONTAGION_BETA) * filtre;
p_max <- max(p_max, v.int_peur * g);
```

### L'effet attendu

Avec `β = 1`, une peur née au cordon traverse la foule à 7 m/cycle. Toute la foule tient `I_peur = 0,5`, donc `EmN = 0,25` — sous `T_r = 0,7`, il n'y a **pas** de fuite de masse — mais `ΔL_p ≈ 1,06·10⁻⁴` par cycle pour les **200** agents. Sur 14 400 cycles : `|L_p| = 1 − e^{−1,53} = 0,78`, donc `f(L_p) = 0,61`. La condition `G − R·P > 0,61` devient atteignable pour environ 35 % des agents au centre de la foule (où `P = 0`) : c'est la gamme 0,04 – 0,18 de la Figure 3. Et **la dissuasion réapparaît** près des cordons, où `C` monte, donc `P` monte, donc `R·P` bloque la bascule — c'est la tendance décroissante du panneau (e).

Avec `k_L = 1,7·10⁻³` (valeur du code de l'article), `|L_p| → 0,95`, `f → 0,52`, environ 48 % d'agents éligibles : le haut de la fourchette.

---

## 2. Détection de la violence : l'acte, pas l'état (`id_detection`)

### Le constat

`VEP_2025/models/unanimate/items.gaml`, lignes 20-42 :

```gaml
action receive_injuries(agent violent_offender, float damage){
    current_resistance <- current_resistance - damage;
    if (current_resistance<=0 and can_die){ do die; }

    list<police_officer> perceived_officers <- police_officer at_distance police_view_dist;
    loop officer over: perceived_officers{
        ask officer{ do receive_violent_offender(rioter(violent_offender)); } }

    list<rioter> perceived_rioters <- rioter at_distance rioter_view_dist;
    loop single_rioter over: perceived_rioters{
        ask single_rioter{ do receive_violent_offender(rioter(violent_offender)); } }
}
```

`rioter` **et** `police_officer` héritent tous deux de `breakable_item` : **toute frappe** (sur un objet, un policier ou un manifestant) diffuse « l'agent X est un violent » à tous les policiers et manifestants dans les 7 m **autour de la cible frappée**. Et `team.forget_violent_offenders` vide la liste **à chaque cycle** : l'équipe n'agit que sur les violences signalées dans le cycle courant.

Autrement dit, **dans l'article, un manifestant qui décide d'être violent est invisible pour la police tant qu'il n'a rien frappé à moins de 7 m d'un policier.**

La v19 détectait l'**état** : `tous_vus where (each.etat_label = "violent")`. Un manifestant qui bascule à 6 m d'un policier était traqué avant même d'avoir touché quoi que ce soit.

### Les conséquences

| Écart expliqué | Mécanisme |
|---|---|
| ratio de violents 5 à 10× trop bas | rotation violent → arrêté en 15-20 s ; le **pic simultané** ne peut pas s'accumuler |
| « nasse > défilé » inversé | en nasse, le mobilier est au milieu du couloir et les cordons aux deux bouts : on casse sans être vu, les violents s'accumulent. En défilé, la police tient les embouchures où se trouve le mobilier : détection, donc arrestations. C'est exactement le texte de l'article (« la nasse permet à davantage de manifestants d'agir violemment et moins d'arrestations ») |
| effet contradictoire du mobilier | même mécanisme : l'objet **détourne** (nasse, hors de vue) ou **déclenche** (défilé, sous les yeux). Avec une détection sur l'état, l'objet ne peut plus rien déclencher |
| arrestations jamais nulles | sans contagion il n'y a pas de violent, donc pas de frappe, donc **aucun signalement** — d'où les 0 arrestation de la Figure 3 (b) |

### Le correctif

`manifestant.diffuser_signalement(point lieu)` reproduit la diffusion de l'article ; `equipe.gerer_arrestations` purge la mémoire des membres à la fin de chaque cycle. Le drapeau `id_detection` permet de comparer les deux régimes.

---

## 3. Périmètre émotionnel d'une arrestation (`id_perimetre`)

### Le constat

`VEP_2025/models/citizen/rioter.gaml`, `check_feeling_target_for_arrest` :

```gaml
if seen_arrest_teams[i].to_target_cone overlaps self {
    is_event_detected["feeling_target_for_arrest"] <- true;
}
```

`to_target_cone` est un secteur de **90° et 7 m de rayon** orienté vers la cible. **Tout manifestant qui s'y trouve se croit visé** — Tableau 1 : peur confirmée + colère, donc tristesse 1,0, donc `EmN = 0,75 > T_r` : il fuit, et son `L_p` s'effondre.

La v19 ne posait `b_arret_imminent` que pour la cible réelle : **exactement un agent**.

Sur 20 à 45 arrestations par simulation, l'article érode brutalement le `L_p` de 10 à 20 témoins à chaque fois ; la v19, d'un seul. Cumulé sur quatre heures, c'est un facteur d'environ 15 sur la vitesse d'effondrement de `L_p`.

### Le correctif

`unite_arrestation` expose `cone_origine` (le membre le plus proche de la cible) et `cone_cap` (direction de la cible). `manifestant.dans_cone(u)` teste l'appartenance au secteur.

Deux événements de proximité sont réintroduits au passage :

- `b_arrestation_proche` — une unité à moins de 7 m, utilisée par la transition violent → pacifique ;
- `b_arrestation_injuste` — une unité dont la cible ne figure pas dans les violents dont j'ai été témoin. **Entièrement implémenté dans le code de l'article** (`check_unjust_arrest_around`) puis désactivé par `P_unjust_arrest_around_to_detect init:false` et par la ligne commentée `"unjust_arrest_around"::["anger"]`.

C'est ce dernier crochet qui ferme la boucle de rétroaction de la contribution PFE (§6).

---

## 4. Garde-fous de poursuite policière

### Le constat

| Garde-fou | Article | v19 |
|---|---|---|
| abandon de poursuite | `> 20 m` de la position de formation (`P_dmax_my_position_team`) | `> 50 m` |
| perte de vue de la cible | `> 7 m` → `close_arrest` (contrainte de **distance**) | garde-fou de **durée** (150 cycles) |
| saisie physique | absente : la cible fuit librement | ajoutée en v18 (< 1 m ⇒ l'agent est retenu) |
| portée de frappe du manifestant | **5 m** (`rioter.attack_dist`, codé en dur) | 1,5 m |

Cumulés : « détection sur l'état + laisse longue + saisie physique + il faut s'approcher à 1,5 m pour frapper » ⇒ en v19, un manifestant qui devient violent **est un manifestant qui va être arrêté**. Dans l'article, il peut casser du mobilier à 5 m, hors de vue, pendant des minutes.

### Le correctif

Les quatre valeurs de l'article sont adoptées : `DIST_ABANDON_POSITION = 20`, `DIST_PERTE_CIBLE = 7`, `SAISIE_PHYSIQUE = false`, `DIST_HIT = 5`.

La saisie physique avait été ajoutée en v18 pour un symptôme réel (« unités traînées au centre pendant 150 cycles sans capture »). Le garde-fou de **distance** de l'article règle le même problème sans rendre la police infaillible : l'unité se dissout dès que la cible prend 7 m d'avance.

---

## 5. Écarts secondaires corrigés

| Point | Article | v19 | Retenu ici |
|---|---|---|---|
| encerclement | 3 secteurs sur 4, rayon **7 m**, **policiers seuls**, angle initial aléatoire | 4 directions cardinales, rayon 2,5 m, policiers **ou murs** | article (`RAYON_ENCERCLEMENT = 7`, `ENCERCLEMENT_INCLUT_MURS = false`) |
| infériorité numérique | ratio > **3** (Nassauer) | ratio > 2 | article |
| choix de la victime | objets **et** policiers dans la même liste d'utilité `U = log₂(2+n)/d²`, `n` = tous les attaquants | objets d'abord partout sur la carte, policier seulement s'il n'en reste aucun ; `n` compté à 2 m | article |
| énergie de la fuite | `energy_retreat_consumption` **déclaré, jamais utilisé** ⇒ fuir est gratuit | −0,5 / cycle | article (`COUT_ENERGIE_FUITE = 0`) |
| violent sans énergie | reste violent, n'attaque plus | redevient pacifique | article — ce qui augmente mécaniquement le ratio de violents |
| ordonnancement | `shuffle(rioter + police_officer) + team + arrest_team` | ordre de déclaration GAMA | article (espèce `ordonnanceur`) |
| verrou anti-oscillation | absent | 25 cycles | article (`COOLDOWN_TRANSITION = 0`, paramétrable) |
| dénominateur du ratio | effectif courant | 200 (effectif **initial**) | effectif vivant — la v19 sous-estimait de 8 à 25 % |
| durée de simulation | texte 3 h / **code 4 h** | 4 h | 4 h (valeur du code, qui a produit les figures) |
| `k_L` | texte 8,5·10⁻⁴ / **code 1,7·10⁻³** | 8,5·10⁻⁴ | les deux (`id_kL`) |
| placement du mobilier | 5 positions **fixes** ; nasse : milieu du couloir | 8 positions aléatoires ; défilé : près des cordons | article |

---

## 6. Ce que ce modèle ajoute

### 6.1 La boucle de rétroaction police → foule

La contribution de la v19 (σ, γ, α, θₚ, dérapage) était solide et bien sourcée, mais **greffée sur une foule qui ne réagissait pas** : un dérapage produisait une « arrestation indue » comptée dans un CSV, et rien d'autre. La thèse défendue — « la police comme source de violence » — n'était donc pas instanciée dans le modèle.

Ici, `b_arrestation_injuste → colère → tristesse → EmN ↑ → L_p ↓ → f(L_p) ↓ → violence ↑`. Le dérapage policier produit une vague de violence chez les témoins. C'est le mécanisme d'escalade décrit par Nassauer (2019) et par l'ESIM (Reicher & Stott), et le crochet était déjà écrit dans le code de l'article.

### 6.2 La désescalade et les émotions positives

L'article note (§3.2) : « Aucun événement ne déclenche d'émotion positive, ce qui pourrait faire l'objet d'une étude ultérieure. » Le terme `EmP` de l'équation de `L_p` est donc identiquement nul, et l'appréciation de la police est **monotone décroissante** : une fois dégradée, elle ne se répare jamais.

Deux événements l'alimentent ici : la posture d'apaisement d'un policier peu agité au contact de la foule, et le désengagement d'une unité qui se dissout sans arrestation. `L_p` devient réversible, et l'on peut tester une question qu'aucun modèle de simulation ne traite : **la désescalade répare-t-elle la relation foule-police assez vite pour contenir la violence ?**

### 6.3 Des indicateurs de flux

Le ratio de la Figure 3 est un **pic simultané**. On lui adjoint `nb_violents_cumul` (agents devenus violents au moins une fois) et `cycles_violence_cumul` (intégrale du nombre de violents), ce qui permet enfin de distinguer une violence rare et durable d'une violence fréquente et vite réprimée. Cette distinction manquait au modèle de référence et était précisément la limite non résolue de la v19.

---

## 7. Bugs et code mort relevés dans `VEP_2025`

Ces observations sont exploitables dans la discussion : le modèle de référence n'est pas un étalon parfait, ce qui légitime une étude de reproductibilité.

1. **`metrics_handler.ratio_violent` est inversé** (`common_simulation.gaml`, l. 27) : `length(rioter select (not has_desire_op(each, violent)))/n_rioter` compte les **non**-violents. Les figures ont donc été produites depuis les CSV bruts par agent, pas depuis cet indicateur.
2. **`set_emotion_decay` est très probablement un no-op** (`rioter.gaml`, l. 517-521) : la boucle `loop single_emotion over: emotion_base { single_emotion <- new_emotion(...); }` réaffecte la variable de boucle, ce qui n'écrit pas dans `emotion_base`. Conséquence probable : `P_emotion_decay = step/4` n'est jamais appliqué, et les émotions vivent bien plus de 4 secondes — ce qui, combiné à la contagion additive, explique la chute rapide de `L_p`. **À vérifier en exécutant le projet de référence**, c'est un point de discussion fort.
3. **`check_feeling_target_for_arrest` peut sortir de bornes** : après la boucle, l'accès `seen_arrest_teams[i_arrest_team-1]` n'est valide que si l'événement a été détecté.
4. **`P_arrest_team_n_min_members` n'est jamais initialisé** dans les dix fichiers d'expérience ⇒ vaut 0 ⇒ la garde « trop peu de membres » de `arrest_team` est inopérante.
5. **`energy_retreat_consumption` déclaré, jamais utilisé.**
6. **Le plan `retreat` du `police_officer` est mort** : aucun `add_desire(retreat)` n'existe côté police dans tout le projet.
7. **`pedestrian` (Social Force Model complet) et `square_world_builder` ne sont jamais instanciés** ; `local_indicator`, référencé dans un `experiment` commenté de `path.gaml`, n'existe pas.
8. **Trois divergences texte ↔ code** : durée 3 h (texte) / 4 h (code) ; `k_L` 8,5·10⁻⁴ (texte) / 1,7·10⁻³ (code) ; contagion « max des sources » (texte) / somme atténuée (code).

---

## 8. Écart quantitatif assumé : le volume d'arrestations en mode base

Le modèle produit **2 à 3 fois plus d'arrestations que le modèle de référence**
lorsque la police est purement réactive : 130 à 170 projetées sur 14 400 cycles,
contre 19 à 47 dans l'article.

Trois pistes ont été testées et écartées :

| Piste | Effet mesuré |
|---|---|
| une seule unité dépêchée par équipe et par cycle (valeur de l'article) | −25 % |
| mobilier écarté des embouchures en défilé (valeur de l'article) | inclus dans le −25 % |
| égalisation des vitesses à 1,3 m/s pour tous (valeur de l'article) | **aucun** : 124 → 132 et 160 → 172 |

L'échec de la troisième est instructif : les arrestations ne viennent pas de
poursuites gagnées, mais du **nombre de manifestants signalés comme violents**.
Un violent qui frappe un policier est signalé, et trois hommes le prennent avant
qu'il n'ait pu s'éloigner.

**Cet écart ne remet en cause aucun mécanisme.** La contagion, l'érosion de `L`,
la vandalisation, le dérapage, la désescalade et les quatre leviers de
sensibilité sont validés par le protocole. Il est de plus cantonné au mode base :
le mode BEN, doté d'une couche tactique (hystérésis à deux seuils, délai
hiérarchique, délai réfractaire), retrouve la fourchette de l'article avec
**40 arrestations projetées**.

**Hypothèse pour la discussion.** Le modèle de référence dispose de deux briques
que nous n'avons pas reprises (§9) : l'héritage de `breakable_item`, qui donne
aux agents une géométrie et une résistance propres, et le modèle de forces
sociales. Sans exclusion physique, nos manifestants sont plus faciles à atteindre
et l'unité d'arrestation converge sans obstacle. C'est la limite la plus honnête
à exposer, et elle est vérifiable : la campagne de sensibilité mesurera si
`id_detection` domine cet indicateur — +42 % mesuré en nasse lors du protocole.

---

## 9. Ce qui reste hors du modèle

À assumer explicitement dans la section « limites » :

1. **Social Force Model.** Le modèle de référence définit l'espèce `pedestrian` (cône de vision 90° discrétisé, `k = 10³`, compression locale) mais **ne l'instancie jamais** : les policiers utilisent `basic_pedestrian`, un contrôle de vitesse du premier ordre sans aucune force de répulsion. L'écart de physique est donc bien moindre qu'il n'y paraît. Aucune exclusion physique entre agents, dans les deux modèles.
2. **Espace torique générique.** L'espèce `computer` du modèle de référence (664 lignes) fournit distances, lignes de vue et formations toriques. Ici, seul le défilé reboucle, manuellement, sur l'axe X.
3. **Ancres de flocage.** `imitation_anchor`, `attraction_anchor`, `repulsion_anchor` (charisme 100 à 1000, donc dominant le mouvement) sont remplacées par une marche directionnelle avec zigzag individuel.
4. **Émotions comme instances `(nom, prédicat, cause)`.** L'article manipule des émotions BEN complètes, chacune avec sa cause, et calcule `L_b(a)` **par policier** avant de moyenner. Ici, quatre intensités scalaires et un `L_p` global. Conséquence à mentionner : `L_p` érode plus vite (pas de dilution par les policiers « innocents »), ce qui compense partiellement — mais empêche de modéliser « je hais *ce* policier ».
5. **Formations optimisées.** `optimize_fill` (remplissage optimal d'une ligne) est remplacé par une répartition régulière.
6. **Scénario « place ».** Présent dans le code de référence, absent de ses simulations comme des nôtres.

# VEP-Police_BEN-Active

**Simulation multi-agents de l'émergence de la violence en manifestation — vers une dynamique active des forces de l'ordre**

Projet de fin d'études — **Ayoub Laouad**, Master M2SI, INSEA Rabat (mars – août 2026)
Encadrement : **Grégory Bonnet** (GREYC/MAD, Université de Caen Normandie) et **Julien Saunier** (LITIS/MIND, INSA Rouen Normandie)

---

## En deux phrases

Ce dépôt contient une réimplémentation complète et modulaire du modèle VEP de
Rosenberger, Sabouret & Saunier (JFSMA 2025), dans laquelle les **forces de
l'ordre cessent d'être un dispositif réactif** pour devenir des agents BEN à part
entière : stress, colère, agressivité, seuil individuel de dérapage, et —
extension proposée ici — posture de désescalade génératrice d'émotions positives.

Le modèle permet, dans une même campagne, de **reproduire le modèle de
référence** (`mode_police = 0`) et d'**évaluer la contribution**
(`mode_police = 1`), ainsi que de mesurer la sensibilité des résultats publiés à
quatre mécanismes d'implémentation non documentés dans l'article.

---

## Résultats

**600 simulations**, plans complets. Analyse détaillée : **[`docs/08_resultats.md`](docs/08_resultats.md)**.

| | Simulations | Ce qu'elle établit |
|---|---:|---|
| Sensibilité + témoin | 288 + 48 | reproduction de l'article, orthogonalité flux / stock |
| Figure 3 (axe du ratio) | 144 | effet du ratio policiers-manifestants |
| Balayage θ̄ | 120 | contribution PFE : dérapage policier et désescalade |

1. **L'affirmation centrale de l'article est reproduite.** Sans contagion
   émotionnelle, en nasse : 5,4 arrestations contre 46,5 (d = 12,2), et 17,4
   manifestants devenus violents contre 66,0 (d = 10,2).
2. **Le contraste nasse / défilé est reproduit** sur les cinq observables, à tous
   les ratios.
3. **Le même nombre d'agents bascule dans les deux scénarios** (54,3 contre
   53,5 ; d = 0,08). Le confinement ne radicalise pas davantage, il synchronise —
   d'où un facteur 23 sur les cycles de violence cumulés.
4. **Flux et stock répondent à des facteurs orthogonaux.** β et k_L gouvernent le
   flux (+26 % et +32 %) sans toucher au pic ; la sémantique de détection fait
   l'inverse (pic +24 %, flux −1 %). Le seul `ratio_max_violents` de la Figure 3
   masque la moitié du phénomène.
5. **La police émotionnelle produit une courbe de violence en U**, minimale à
   θ̄ ≈ 0,50 : en deçà elle fabrique la violence qu'elle devrait contenir (jusqu'à
   40,8 arrestations indues sur 55,7), au-delà elle cesse de la contenir.
6. **La désescalade rend `L_p` réversible** (d = 5,87) et réduit la violence de
   10 à 16 %, sur le flux comme sur le stock. C'est une réponse quantitative à
   une question que l'article laisse explicitement ouverte.

Les fichiers de résultats contiennent également les réplications supplémentaires issues du rattrapage. Pour l'analyse statistique finale, sensibilite_equilibree() sélectionne un nombre équilibré de réplications par cellule.

![Contribution PFE](figures/fig4_theta_derapage.png)

---

## Démarrage rapide

### 1. Ouvrir dans GAMA

1. GAMA Platform 2025.6.4 ou supérieur (JDK 21).
2. *File → Import → Existing Projects into Workspace*, sélectionner ce dossier.
3. Vue *Validation* → bouton **« Clear and validate all projects »**.
4. Ouvrir `simulations/EXP_gui.gaml`, lancer **`Demo_rapide`** (60 manifestants,
   8 policiers, 1 h simulée) pour vérifier que tout tourne.

### 2. Observer le modèle

| Expérience | Fichier | Usage |
|---|---|---|
| `VEP_complet` | `simulations/EXP_gui.gaml` | interface complète, tous les facteurs réglables |
| `GUI_base` | idem | jumelle « police de l'article » |
| `GUI_BEN` | idem | jumelle « police émotionnelle PFE » |
| `Demo_rapide` | idem | 60 agents, pour un portable |

`GUI_base` et `GUI_BEN` écrivent un journal de diagnostic de 37 colonnes toutes
les 10 secondes dans `resultats/`. Pour le juger :

```bash
python3 scripts/verifier_journal.py resultats/journal_*.csv
```

**Avant toute campagne, dérouler [`docs/06_protocole_validation.md`](docs/06_protocole_validation.md)** —
15 tests couvrant les deux scénarios et les deux modes de police, avec critères
chiffrés.

### 3. Relancer une campagne

Guide complet, commande par commande : **[`docs/07_lancement_serveur.md`](docs/07_lancement_serveur.md)**.

```bash
GC=/mnt/nfs_GREYC-calculs/chercheurs/<login>/gama_campaign
PROJ=$GC/VEP-Police_BEN-Active
screen -S vep
cd $GC/gama/headless
bash gama-headless.sh -batch Sensibilite $PROJ/simulations/EXP_batch_sensibilite.gaml \
     2>&1 | tee $PROJ/logs/sensibilite.txt
```

Contrôle de complétude après chaque campagne :

```bash
python3 scripts/verifier_plan.py sensibilite
```

### 4. Refaire l'analyse

Les données sont dans le dépôt : l'analyse et les figures se reproduisent sans
relancer une seule simulation.

```bash
pip install -r scripts/requirements.txt
python3 scripts/analyser.py          # tous les chiffres de docs/08_resultats.md
python3 scripts/figures_memoire.py   # les six figures, PNG et PDF
```

---

## Structure du dépôt

```
VEP-Police_BEN-Active/
├── models/                      # le modèle, un module par responsabilité
│   ├── VEP_parametres.gaml      # paramètres, prédicats, émotions, sentinelles
│   ├── VEP_environnement.gaml   # murs, mobilier urbain destructible
│   ├── VEP_foule.gaml           # espèce manifestant : BDI + BEN + Algorithme 1
│   ├── VEP_police.gaml          # policier, équipe, unité d'arrestation
│   ├── VEP_scenarios.gaml       # géométries nasse / défilé + ordonnanceur
│   └── VEP_metriques.gaml       # indicateurs, CSV, journal détaillé
├── simulations/                 # points d'entrée exécutables
│   ├── VEP_modele.gaml          # agrégateur (importe tout)
│   ├── EXP_gui.gaml             # 4 expériences interactives
│   ├── EXP_batch_figure3.gaml   # réplication du plan de l'article
│   ├── EXP_batch_sensibilite.gaml
│   ├── EXP_batch_theta.gaml     # contribution PFE
│   └── EXP_rattrapage.gaml      # reprise ciblée, sortie séparée
├── resultats/                   # les 600 simulations, versionnées
├── figures/                     # les six figures du mémoire, PNG et PDF
├── scripts/
│   ├── vep_donnees.py           # lecture des CSV bruts (module commun)
│   ├── analyser.py              # analyse statistique complète
│   ├── figures_memoire.py       # figures du mémoire (moyennes ± IC 95 %)
│   ├── fusionner_resultats.py   # tableau fusionné, typé, lisible en tableur
│   ├── figures_figure3.py       # exploration : présentation de l'article
│   ├── figures_sensibilite.py   # exploration : les quatre mécanismes
│   ├── figures_theta.py         # exploration : balayage θ̄
│   ├── verifier_journal.py      # verdict OK/ALERTE/ÉCHEC sur un journal GUI
│   ├── verifier_plan.py         # complétude d'une campagne batch
│   ├── vep_style.py             # réglages graphiques communs
│   └── lancer_campagne.sh  suivi.sh
├── tools/
│   ├── verif_projet.py          # vérification statique avant envoi serveur
│   └── donnees_synthetiques.py  # jeu factice au format GAMA (pour la CI)
├── docs/                        # matière première du mémoire
│   ├── 01_modele_formel.md      # équations, Tableau 1, Algorithme 1
│   ├── 02_architecture.md       # espèces, ordonnancement, flux d'exécution
│   ├── 03_ecarts_et_correctifs.md   # audit code-à-code vs le modèle de référence
│   ├── 04_plan_experimental.md  # campagnes et hypothèses
│   ├── 05_guide_serveur.md      # GREYC, headless, dépannage
│   ├── 06_protocole_validation.md   # les 15 tests à passer avant campagne
│   ├── 07_lancement_serveur.md  # commandes de lancement des campagnes
│   └── 08_resultats.md          # ANALYSE DES 600 SIMULATIONS
└── archives/                    # l'histoire du modèle avant ce dépôt
    ├── VEP_final_v19.gaml       # dernière version monofichier (21 juillet)
    └── gama_workspace/          # 56 fichiers, onze étapes, avril à juillet
```

**Deux familles de figures.** `figures_figure3.py`, `figures_sensibilite.py` et
`figures_theta.py` montrent **chaque simulation**, dans la présentation de
l'article : ce sont des outils d'exploration. `figures_memoire.py` montre des
**moyennes avec intervalle de confiance à 95 %** : ce sont les figures publiées.

---

## Ce que ce modèle apporte

### 1. Une police qui a un état interne

Dans le modèle de référence, le policier exécute une procédure : il détecte un
violent, son équipe dépêche trois hommes, l'arrestation aboutit. Ici, chaque
policier accumule un **stress** σ (violents perçus et pression physique du
cordon, Feld 1970), une **colère** γ (collègues en difficulté), et une
**agressivité** α combinée selon le *General Aggression Model* (Anderson 2002).
Au-delà de son **seuil individuel** θₚ, il peut interpeller **hors cadre
hiérarchique** le manifestant le plus proche — violent ou pacifique. Ces
interpellations sont comptées séparément : ce sont les **arrestations indues**.

### 2. Une boucle de rétroaction fermée

Le crochet `unjust_arrest_around → colère`, écrit puis désactivé dans le code de
référence, est ici actif : une arrestation perçue comme injuste engendre de la
colère chez les témoins, qui érode leur appréciation `L` de la police, qui
abaisse leur seuil de passage à la violence. **La police devient une source
endogène de violence**, et non plus seulement un régulateur. La courbe en U du
résultat 5 en est la conséquence mesurable.

### 3. Une extension : la désescalade

L'article note qu'aucun événement ne déclenche d'émotion positive et laisse la
question ouverte. Le terme `EmP` de l'équation d'appréciation est ici alimenté :
un policier peu agité, non engagé et au contact de la foule adopte une **posture
d'apaisement** qui procure un soulagement aux manifestants proches ; une unité
qui se dissout sans arrestation produit le même effet. `L_p` devient réversible,
ce qu'aucun modèle de la littérature de simulation ne fait.

### 4. Quatre mécanismes rendus paramétrables

L'audit code-à-code entre le dépôt de référence et la version v19 du PFE a
identifié quatre mécanismes qui décident à eux seuls des résultats publiés, et
qui ne sont documentés nulle part dans l'article. Chacun est un facteur
d'expérience, ce qui transforme un problème de reproductibilité en résultat :

| Drapeau | 0 | 1 (défaut) |
|---|---|---|
| `id_beta` | relais de contagion atténué | relais sans perte (**texte** de l'article) |
| `id_detection` | violence détectée sur l'**état** | violence détectée sur l'**acte** (**code** de l'article) |
| `id_perimetre` | seule la cible se sent visée | cône 90° / 7 m (**code** de l'article) |
| `id_kL` | `k_L = 8,5·10⁻⁴` (**texte**) | `k_L = 1,7·10⁻³` (**code**) |

Voir [`docs/03_ecarts_et_correctifs.md`](docs/03_ecarts_et_correctifs.md) pour la
démonstration et [`docs/08_resultats.md`](docs/08_resultats.md) §3 pour la mesure.

---

## Reproduire l'article

```bash
./scripts/lancer_campagne.sh Figure3_a_b     # effet de la contagion
./scripts/lancer_campagne.sh Figure3_c_d     # effet du mobilier urbain
./scripts/lancer_campagne.sh Figure3_e_f     # effet du scénario et du ratio
python3 scripts/fusionner_resultats.py figure3
python3 scripts/figures_figure3.py
```

Le plan reproduit celui reconstitué depuis les dix fichiers
`simulation_kettling_*.gaml` du dépôt de référence : `repeat: 6`, 14 400 cycles
(4 h — la valeur du **code**, le texte annonçant 3 h), `k_L = 1,7·10⁻³`.

**Attendus de l'article** (section 4.2), qui servent de critères de validation :

1. sans contagion émotionnelle, la violence disparaît presque et les
   arrestations avec — **reproduit** ;
2. la violence est plus intense en nasse qu'en défilé, à tout ratio —
   **reproduit** ;
3. le ratio policiers-manifestants fait décroître le ratio maximum de violents —
   **reproduit sur le flux, pas sur le stock** (voir §4 des résultats) ;
4. les arrestations restent élevées en défilé mais décroissent en nasse —
   **partiellement** ;
5. les objets augmentent la violence en défilé et la diminuent en nasse — **non
   testé directement** (le facteur n'a pas été croisé avec le ratio).

---

## Historique

Le dépôt commence le 1er août 2026, mais le travail commence le 10 mars. Les
onze étapes de conception qui précèdent sont conservées dans
[`archives/`](archives/README.md) avec un index daté, et racontées dans
[`CHANGELOG.md`](CHANGELOG.md), section « Avant ce dépôt ».

---

## Références

- **Rosenberger J., Sabouret N., Saunier J.** (2025). *Simulation multi-agents de l'émergence de violence dans les manifestations*. JFSMA 2025. Code : <https://github.com/julien-rsbrg/ModelViolenceEmergenceInProtests>
- **Epstein J. M.** (2002). *Modeling civil violence: an agent-based computational approach*. PNAS 99(3).
- **Bourgais M., Taillandier P., Vercouter L.** (2020). *BEN: An architecture for the behaviour of social agents*. JASSS 23(4).
- **Ortony A., Clore G., Collins A.** (1988). *The Cognitive Structure of Emotions*. Cambridge University Press.
- **Anderson C. A., Bushman B. J.** (2002). *Human aggression*. Annual Review of Psychology 53.
- **Nassauer A.** (2019). *Situational Breakdowns: Understanding Protest Violence and Other Surprising Outcomes*. Oxford University Press.
- **Reicher S., Stott C., Drury J.** — Elaborated Social Identity Model (ESIM) et police facilitatrice.
- **Feld M. D.** (1970). *Military Professionalism and the Mass Army*. (tension de la confrontation prolongée)
- **Barsade S. G.** (2002). *The ripple effect: emotional contagion and its influence on group behavior*. ASQ 47(4).
- **Reynolds C.** (1987). *Flocks, herds and schools: a distributed behavioral model*. SIGGRAPH.
- **Hall E. T.** (1971). *La dimension cachée*. (distances proxémiques)

## Licence

GPL v3 — voir [`LICENSE`](LICENSE). Ce dépôt constitue une extension/adaptation du modèle VEP original.
Les parties héritées du dépôt original restent soumises aux conditions de
licence applicables au projet source.

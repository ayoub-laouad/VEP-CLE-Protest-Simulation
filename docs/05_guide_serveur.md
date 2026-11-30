# 05 — Guide d'exécution : première compilation, serveur GREYC, dépannage

---

## 1. Première compilation — la checklist à faire une fois

Le projet n'a jamais été compilé par GAMA. Avant toute campagne, dérouler cette liste dans l'ordre. Compter une heure.

### 1.1 Vérification statique (sur votre machine, sans GAMA)

```bash
python3 tools/verif_projet.py
```

Contrôle l'équilibre des accolades et parenthèses, les chaînes non fermées, la résolution des `import`, les espèces affichées mais non déclarées, et la correspondance entre les colonnes écrites par `VEP_metriques.gaml` et celles attendues par `fusionner_resultats.py`. **Ce script ne remplace pas GAMA** : il attrape les fautes de frappe, pas les erreurs de typage GAML.

### 1.2 Import dans GAMA

1. GAMA 2025.6.4 ou supérieur, JDK 21.
2. *File → Import → Existing Projects into Workspace* → ce dossier.
3. Vue *Validation* → **« Clear and validate all projects »**.
4. Retirer du workspace GAMA les anciens projets (`VEP_2025`, `PFE Project`, fichiers `S1..S11`, `VEP_final_v*.gaml`) : ils génèrent du bruit dans la vue *Problems* et ralentissent la validation.

Des avertissements `supersedes` sont normaux (redéfinition d'attributs hérités). Seules les erreurs (marqueurs rouges) bloquent.

### 1.3 Test de vie — `Demo_rapide`

Lancer `simulations/EXP_gui.gaml` → expérience **`Demo_rapide`** (60 manifestants, 8 policiers, 3 600 cycles).

| Contrôle | Attendu | Si ce n'est pas le cas |
|---|---|---|
| les agents **bougent** dès le cycle 1 | oui | ⚠️ **voir §1.4 — ordonnanceur** |
| les manifestants restent dans la chaussée | oui | vérifier `y_route_min` / `y_route_max` et `confiner` |
| les policiers tiennent leur ligne | oui | vérifier `position_assignee` |
| en nasse, la foule touche les deux cordons | oui | vérifier le placement dans `construire_nasse` |
| en défilé, la foule défile et reboucle en X | oui | vérifier le rebouclage manuel dans `confiner` |
| le mobilier apparaît (5 pièces) | oui | vérifier `avec_objets` et `positions_objets` |

### 1.4 Si rien ne bouge : l'ordonnanceur

Le modèle utilise l'idiome d'ordonnancement du projet de référence :

```gaml
species manifestant       schedules: [] ...
species policier          schedules: [] ...
species equipe            schedules: [] ...
species unite_arrestation schedules: [] ...

species ordonnanceur schedules: shuffle(manifestant + policier) + equipe + unite_arrestation;
```

Si les agents restent immobiles, c'est que cette espèce ne prend pas la main dans votre version de GAMA. **Correctif en deux minutes** : retirer les quatre `schedules: []` (dans `VEP_foule.gaml` et `VEP_police.gaml`) et commenter la dernière ligne de `VEP_scenarios.gaml`. Le modèle repasse alors à l'ordonnancement par défaut de GAMA (ordre de déclaration des espèces), au prix du biais que l'ordonnanceur corrige — à signaler dans le mémoire.

### 1.5 Test des expériences batch en local

Avant d'envoyer quoi que ce soit sur le serveur, lancer **une** expérience batch depuis l'interface, avec `DUREE_SIMU` abaissé à 600 cycles et `repeat: 1`. Objectif : vérifier qu'une ligne apparaît bien dans `resultats/figure3_nasse.csv` et qu'elle comporte 35 champs.

```bash
python3 -c "print(len(open('resultats/figure3_nasse.csv').readline().split(',')))"
# doit afficher 35
```

### 1.6 Test de la chaîne d'analyse

```bash
pip install -r scripts/requirements.txt
python3 scripts/fusionner_resultats.py figure3
python3 scripts/figures_figure3.py
```

---

## 2. Serveur GREYC

### 2.1 Connexion et installation

```bash
ssh <login>@<serveur_GREYC>      # par exemple N315L-G17C01 ou N315L-G20C01 que j'ai utilisé
export GC=/mnt/nfs_GREYC-calculs/chercheurs/<login>
export PROJ=$GC/VEP-Police_BEN-Active
```

Le projet et GAMA headless doivent être sur le NFS :

```
$GC/
├── gama/headless/gama-headless.sh
└── VEP-Police_BEN-Active/
```

Transfert depuis votre machine :

```bash
rsync -av --exclude 'resultats/*.csv' --exclude 'figures' \
      VEP-Police_BEN-Active/ \
      <login>@N315L-G17C01.ressource.unicaen.fr:$GC/VEP-Police_BEN-Active/
```

### 2.2 Lancer une campagne

```bash
cd $GC/VEP-Police_BEN-Active
export GAMA_HEADLESS=$GC/gama/headless/gama-headless.sh
./scripts/lancer_campagne.sh Sensibilite
```

Le script archive les CSV existants, ouvre un `screen` détaché et affiche les commandes de suivi.

Manuellement :

```bash
screen -S vep_sensibilite
$GAMA_HEADLESS -batch Sensibilite simulations/EXP_batch_sensibilite.gaml 2>&1 | tee resultats/console.log
# Ctrl+A puis D pour détacher
```

### 2.3 Suivre

```bash
./scripts/suivi.sh          # screens actifs, lignes produites, charge machine
screen -ls                  # sessions
screen -r vep_sensibilite   # rattacher
tail -f resultats/console_*.log
```

### 2.4 Récupérer et analyser

```bash
rsync -av <login>@N315L-G17C01.ressource.unicaen.fr:$GC/VEP-Police_BEN-Active/resultats/ resultats/
python3 scripts/fusionner_resultats.py sensibilite
python3 scripts/figures_sensibilite.py
```

### 2.5 Réglage du parallélisme

`parallel: 8` dans les expériences batch. Sur une machine à 144 cœurs, on peut monter à 32 ou 40 — mais **plus `parallel:` est grand, plus la perte de la dernière vague est coûteuse** (GAMA écrit par vagues et peut perdre les écritures finales à la fermeture). Un compromis raisonnable est `parallel: 16` avec plusieurs campagnes dans des `screen` séparés.

Pour modifier : éditer la ligne `parallel: 8` du fichier `EXP_batch_*.gaml` concerné.

---

## 3. Dépannage

| Symptôme | Cause probable | Correctif |
|---|---|---|
| Les agents ne bougent pas | l'ordonnanceur ne prend pas la main | §1.4 |
| `resultats/*.csv` vide en fin de campagne | chemin relatif : GAMA résout `../resultats/` depuis `simulations/` | vérifier que le dossier `resultats/` existe à la racine du projet |
| Le CSV mélange deux campagnes | `rewrite: false` (mode append) | archiver avant de relancer — c'est ce que fait `lancer_campagne.sh` |
| Nombre de lignes < nombre attendu | perte de la dernière vague | relancer les configurations manquantes (elles sont identifiables par les colonnes de facteurs) |
| `EmN moyen` reste à 0 | la foule ne touche pas les cordons | vérifier en interface le placement des policiers ; `DIST_INTRUSION = 1,2 m` doit être atteignable |
| `L moyen` reste ≈ 0 | contagion éteinte | `id_beta` doit valoir 2 ; vérifier que `contagion_emotionnelle` s'exécute **après** `decroissance_emotions` |
| 0 arrestation partout | aucun signalement | `id_detection = 1` exige qu'un manifestant **frappe** ; s'il n'y a pas de violent, il n'y a pas d'arrestation — c'est le comportement attendu de l'article |
| Toute la foule fuit en permanence, `EmN` bloqué à 0,55 | état absorbant de la tristesse (`β_t = 1` + opérateur `max`) | `id_beta_tristesse = 1` (valeur par défaut depuis la 1.1.0) |
| La foule forme un bloc unique et laisse un cordon désert | dérive collective des trois règles de boids | `id_boids = 1` (règle du modèle de référence, défaut depuis la 1.1.0) |
| Un violent reste immobile, l'objet se détruit sans agresseur à côté | la portée de frappe était testée avant le déplacement | corrigé en 1.1.0 (`DIST_APPROCHE`) |
| `EmN` reste à 0,25 et ne bouge jamais malgré les arrestations | marges de répulsion trop larges : la foule ne frôle plus les cordons | `MARGE_MUR_Y`, `MARGE_MUR_X_NASSE` |
| Résultats « très loin de l'article » après 20 min d'interface | 20 min ≈ 1 300 cycles = 9 % de la simulation ; `f(L)` y vaut encore 0,95 | juger à 3 600 cycles minimum, comparer à la Figure 3 à 14 400 |
| Trop de policiers agressifs (> 50 %) | `K_PRESSION` ou `K_GAMMA` trop élevés | ils ont été calibrés à 8·10⁻⁴ et 2·10⁻³ précisément pour éviter cette saturation |
| L'intervention est permanente | `SEUIL_HAUT` calibré sur une violence trop faible | recalibrer après la campagne 1 (cf. `04_plan_experimental.md`, piège n° 1) |
| `java.lang.OutOfMemoryError` | `parallel:` trop élevé | baisser à 8, ou augmenter `-Xmx` dans `gama-headless.sh` |
| Caractères accentués illisibles dans les CSV | locale du serveur | les fichiers GAML sont volontairement en ASCII ; `export LANG=fr_FR.UTF-8` avant de lancer |

---

## 4. Publier sur le GitLab du laboratoire

```bash
cd VEP-Police_BEN-Active
git init
git add .
git commit -m "Modèle VEP avec forces de l'ordre actives (architecture BEN) — version initiale"
git remote add origin <url-gitlab-du-laboratoire>
git push -u origin main
```

`.gitignore` exclut déjà les CSV de résultats, les figures générées, les caches Python et les fichiers Eclipse. Le dossier `resultats/` reste versionné (via `.gitkeep`) car les chemins relatifs du modèle en dépendent.

Avant le premier push :

1. `python3 tools/verif_projet.py` doit passer ;
2. relire `README.md` (nom du dépôt, URL du GitLab) ;
3. vérifier que `LICENSE` mentionne bien la filiation avec le dépôt de Rosenberger et al. ;
4. mettre à jour `CHANGELOG.md`.

Un `.gitlab-ci.yml` minimal est fourni : il exécute `tools/verif_projet.py` et vérifie que les scripts Python sont importables à chaque push. Il ne lance aucune simulation (GAMA n'est pas disponible dans les runners standards).

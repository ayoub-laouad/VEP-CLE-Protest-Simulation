# 07 — Lancement des campagnes sur le serveur GREYC

Guide pas à pas, adapté à vos habitudes de commandes. **Ce qui change par rapport à vos anciennes campagnes** : le modèle n'est plus un fichier `.gaml` unique mais un **projet avec des imports**. Il faut donc transférer le dossier entier, et pointer GAMA sur le fichier d'expérience à l'intérieur.

---

## 0. Ce qui change concrètement

| | Ancien (`VEP_model.gaml`) | Nouveau |
|---|---|---|
| ce qu'on transfère | un fichier | **le dossier `VEP-Police_BEN-Active/`** |
| ce qu'on passe à GAMA | `$GC/VEP_model.gaml` | `$GC/VEP-Police_BEN-Active/simulations/EXP_batch_XXX.gaml` |
| nom de l'expérience | `Batch_complet` | `Sensibilite`, `Figure3_a_b`, `Balayage_theta`… |
| sortie | `$GC/resultats_complet.csv` | `$GC/VEP-Police_BEN-Active/resultats/<campagne>_<scenario>.csv` |

Le dossier `resultats/` **doit exister** avant de lancer : GAMA n'y écrit que si le chemin est déjà là.

---

## 1. Les campagnes disponibles

| Expérience | Fichier | Simulations | Statut |
|---|---|---:|---|
| `Sensibilite` | `EXP_batch_sensibilite.gaml` | **288** | jouée le 6 août |
| `Sensibilite_contagion_OFF` | idem | **48** | jouée le 11 août |
| `Sensibilite_rattrapage` | idem | 24 | remplacée par `Rattrapage` |
| `Figure3_e_f` | `EXP_batch_figure3.gaml` | **144** | jouée le 11 août |
| `Figure3_a_b` | idem | 96 | non jouée (couverte par le témoin) |
| `Figure3_c_d` | idem | 96 | non jouée (facteur objets non croisé) |
| `Figure3_complet` | idem | 576 | remplace les trois précédentes |
| `Balayage_theta_court` | `EXP_batch_theta.gaml` | **120** | jouée le 11 août |
| `Balayage_theta` | idem | 240 | version longue, deux ratios |
| `Rattrapage` | `EXP_rattrapage.gaml` | 32 | jouée le 12 août, sortie séparée |

**Les cinq campagnes en gras composent les 600 simulations analysées dans
`docs/08_resultats.md`.** Elles sont dans `resultats/` : l'analyse se reproduit
sans relancer une seule simulation.

**Pour tout rejouer de zéro** : `Sensibilite` → `Sensibilite_contagion_OFF` →
`Figure3_e_f` → `Balayage_theta_court`. Les trois dernières peuvent tourner en
parallèle dans des `screen` distincts ; comptez une nuit sur le serveur GREYC.

Toutes les expériences sont réglées sur `repeat: 6` (8 pour `Rattrapage`) et
`parallel: 24`.

### Les simulations sentinelles

Chaque expérience batch déclare **en premier** un paramètre `vague`
(`id_sentinelle`, 0 ou 1). GAMA fait varier le premier paramètre le plus
lentement : les simulations `id_sentinelle = 1` s'exécutent donc **en dernier**,
durent 10 cycles et n'écrivent rien. Elles absorbent la dernière vague, celle
que GAMA perd en fermant la machine virtuelle.

Avant les sentinelles : 21 lignes perdues sur 288. Après : les trois campagnes
du 11 août ont rendu exactement 144 et 120 lignes, aucune perte.

---

## 2. Transfert depuis votre PC

Depuis le dossier qui contient `VEP-Police_BEN-Active` :

```bat
scp -r VEP-Police_BEN-Active <login>@<serveur_GREYC>.unicaen.fr:/mnt/nfs_GREYC-calculs/chercheurs/<login>/gama_campaign/
```

Si vous avez `rsync` (Git Bash, WSL), c'est mieux pour les mises à jour suivantes :

```bash
rsync -av --delete --exclude 'resultats/*.csv' --exclude 'figures' \
      VEP-Police_BEN-Active/ \
      <login>@<serveur_GREYC>.unicaen.fr:/mnt/nfs_GREYC-calculs/chercheurs/<login>/gama_campaign/VEP-Police_BEN-Active/
```

---

## 3. Préparation sur le serveur

```bash
ssh <login>@<serveur_GREYC>

GC=/mnt/nfs_GREYC-calculs/chercheurs/<login>/gama_campaign
PROJ=$GC/VEP-Police_BEN-Active

# le dossier de sortie doit exister
mkdir -p $PROJ/resultats $PROJ/logs

# vérification statique (attrape les fautes de frappe, pas les erreurs GAML)
cd $PROJ && python3 tools/verif_projet.py

# archiver d'éventuels anciens résultats — GAMA écrit en mode APPEND
mkdir -p $PROJ/resultats/archives
mv $PROJ/resultats/*.csv $PROJ/resultats/archives/ 2>/dev/null
```

---

## 4. Test à blanc — 10 minutes, à ne pas sauter

Le projet n'a **jamais** tourné en headless. Avant de lancer 288 simulations, on en lance une poignée pour vérifier trois choses : que GAMA compile le projet, que le CSV atterrit au bon endroit, et **combien de temps prend une simulation**.

```bash
cd $PROJ
cp simulations/EXP_batch_sensibilite.gaml /tmp/EXP_test.gaml

# une seule configuration, 1 réplication, 1 440 cycles au lieu de 14 400
sed -i 's/repeat: 6/repeat: 1/'                       /tmp/EXP_test.gaml
sed -i 's/parallel: 24/parallel: 2/'                  /tmp/EXP_test.gaml
sed -i 's/var: id_beta      min: 0 max: 2/var: id_beta      min: 2 max: 2/'      /tmp/EXP_test.gaml
sed -i 's/var: id_kL        min: 0 max: 1/var: id_kL        min: 1 max: 1/'      /tmp/EXP_test.gaml
sed -i 's/var: id_detection min: 0 max: 1/var: id_detection min: 1 max: 1/'      /tmp/EXP_test.gaml
sed -i 's/var: id_perimetre min: 0 max: 1/var: id_perimetre min: 1 max: 1/'      /tmp/EXP_test.gaml
cp /tmp/EXP_test.gaml simulations/EXP_test.gaml

cd $GC/gama/headless
time bash gama-headless.sh -batch Sensibilite $PROJ/simulations/EXP_test.gaml 2>&1 | tee $PROJ/logs/test.txt
```

Puis :

```bash
ls -l $PROJ/resultats/
head -1 $PROJ/resultats/sensibilite_nasse.csv | awk -F, '{print NF" champs"}'   # doit afficher 35 champs
wc -l $PROJ/resultats/sensibilite_*.csv                                        # doit afficher 2 lignes au total
```

| Contrôle | Attendu | Sinon |
|---|---|---|
| GAMA compile sans erreur | pas de `ERROR` dans `logs/test.txt` | corriger avant tout |
| les CSV existent dans `$PROJ/resultats/` | oui | voir §7, ligne « CSV introuvable » |
| 35 champs par ligne | oui | désaccord GAML ↔ Python |
| **temps de la commande `time`** | notez-le | sert à estimer la campagne (§6) |

Nettoyage :

```bash
rm $PROJ/simulations/EXP_test.gaml
mv $PROJ/resultats/*.csv $PROJ/resultats/archives/
```

---

## 5. Lancer les campagnes

Une campagne par `screen`, exactement dans votre style habituel.

### Campagne 1 — sensibilité (288 + 48 simulations)

```bash
GC=/mnt/nfs_GREYC-calculs/chercheurs/<login>/gama_campaign
PROJ=$GC/VEP-Police_BEN-Active

screen -S vep_sens -X quit 2>/dev/null
screen -S vep_sens
cd $GC/gama/headless
bash gama-headless.sh -batch Sensibilite $PROJ/simulations/EXP_batch_sensibilite.gaml 2>&1 | tee $PROJ/logs/sensibilite.txt
# Ctrl+A puis D pour détacher
```

Le témoin sans contagion, dans un autre `screen` (il peut tourner en parallèle) :

```bash
screen -S vep_temoin
cd $GC/gama/headless
bash gama-headless.sh -batch Sensibilite_contagion_OFF $PROJ/simulations/EXP_batch_sensibilite.gaml 2>&1 | tee $PROJ/logs/temoin.txt
```

### Campagne 2 — Figure 3 (96 + 96 + 144 simulations)

À lancer **une fois la campagne 1 terminée et analysée** : elle en confirme les réglages.

```bash
screen -S vep_f3ab
cd $GC/gama/headless
bash gama-headless.sh -batch Figure3_a_b $PROJ/simulations/EXP_batch_figure3.gaml 2>&1 | tee $PROJ/logs/f3_ab.txt
```

Puis de même avec `Figure3_c_d` et `Figure3_e_f`. Les trois écrivent dans les **mêmes** fichiers `figure3_nasse.csv` et `figure3_defile.csv` — c'est voulu, elles se complètent.

### Campagne 3 — contribution PFE (240 simulations)

```bash
screen -S vep_theta
cd $GC/gama/headless
bash gama-headless.sh -batch Balayage_theta $PROJ/simulations/EXP_batch_theta.gaml 2>&1 | tee $PROJ/logs/theta.txt
```

---

## 6. Suivre

```bash
screen -ls                              # sessions actives
screen -r vep_sens                      # rattacher (Ctrl+A puis D pour ressortir)

wc -l $PROJ/resultats/*.csv             # une ligne = une simulation terminée
tail -f $PROJ/logs/sensibilite.txt
ps aux | grep -i java | grep -v grep    # processus GAMA
uptime                                  # charge machine
```

Ou bien, tout d'un coup :

```bash
bash $PROJ/scripts/suivi.sh
```

**Estimation de durée.** Multipliez le temps mesuré au §4 par le nombre de simulations, divisé par 24 (le parallélisme). Exemple : 3 minutes par simulation × 288 ÷ 24 ≈ **36 minutes** pour la campagne 1. Si le test à blanc a pris nettement plus, réduisez le nombre de campagnes lancées simultanément.

**Nombre de lignes attendu** : 288 pour `Sensibilite` (réparties entre `sensibilite_nasse.csv` et `sensibilite_defile.csv`), 48 pour le témoin, 96 / 96 / 144 pour la Figure 3, 240 pour θ̄.

Si le compte est court de quelques lignes à la fin, c'est la **perte de la dernière vague** : GAMA écrit par paquets de `parallel:` et peut perdre les écritures finales à la fermeture. Les lignes manquantes sont identifiables par leurs colonnes de facteurs, et il suffit de relancer les configurations concernées.

---

## 6 bis. Contrôler la complétude — et rattraper la dernière vague

**GAMA perd régulièrement la dernière vague de simulations.** Il lance par paquets de `parallel:` et ferme la machine virtuelle avant que le dernier paquet n'ait écrit ses lignes. La perte est faible en proportion — 21 simulations sur 288 lors de la campagne du 6 août, soit 7 % — mais elle se **concentre sur les dernières cellules du plan**, qui se retrouvent donc systématiquement sous-représentées.

Le réflexe à prendre après chaque campagne :

```bash
python3 scripts/verifier_plan.py sensibilite
```

Le script compare ce qui a été écrit au plan factoriel théorique, déduit tout seul le nombre de lignes attendu par cellule (certains facteurs, comme `id_perimetre`, ne sont pas enregistrés dans le CSV et multiplient silencieusement le compte), liste les cellules incomplètes et **affiche les bornes `parameter` à recopier** dans une expérience de rattrapage.

Exemple de sortie réelle :

```
  267 simulations lues  ->  21 manquantes (7 %)
  2 cellule(s) incomplète(s) :
     scenario=defile, contagion_beta=1, k_liking=0.0017, detection_par_acte=0  -> 2/12
     scenario=defile, contagion_beta=1, k_liking=0.0017, detection_par_acte=1  -> 1/12

  --- Bornes à recopier dans l'expérience de rattrapage ---
    parameter "scenario"  var: id_scenario  min: 1 max: 1 step: 1;
    parameter "beta"      var: id_beta      min: 2 max: 2 step: 1;
    parameter "kL"        var: id_kL        min: 1 max: 1 step: 1;
    parameter "detection" var: id_detection min: 0 max: 1 step: 1;
```

Une expérience `Sensibilite_rattrapage` déjà réglée sur ces deux cellules est fournie dans `EXP_batch_sensibilite.gaml` (24 simulations, une demi-heure) :

```bash
screen -S vep_rattrap
cd $GC/gama/headless
bash gama-headless.sh -batch Sensibilite_rattrapage $PROJ/simulations/EXP_batch_sensibilite.gaml \
     2>&1 | tee $PROJ/logs/rattrapage.txt
```

Les lignes s'ajoutent simplement aux fichiers existants — c'est le mode append, et il joue pour nous ici. On relance ensuite `verifier_plan.py` pour confirmer.

> **Ne pas relancer la campagne entière** pour 7 % de lignes manquantes : le rattrapage ciblé coûte quelques dizaines de minutes au lieu de plusieurs heures.

---

## 7. Récupérer et analyser

Sur le serveur, on archive et on horodate :

```bash
cd $PROJ/resultats
D=$(date +%Y%m%d)
for f in *.csv; do cp "$f" "archives/${f%.csv}_$D.csv"; done
```

Sur votre PC :

```bat
scp <login>@<serveur_GREYC>.unicaen.fr:/mnt/nfs_GREYC-calculs/chercheurs/<login>/gama_campaign/VEP-Police_BEN-Active/resultats/*.csv resultats\
```

Puis :

```bash
python3 scripts/fusionner_resultats.py sensibilite
python3 scripts/figures_sensibilite.py

python3 scripts/fusionner_resultats.py figure3
python3 scripts/figures_figure3.py

python3 scripts/fusionner_resultats.py theta
python3 scripts/figures_theta.py
```

---

## 8. Dépannage

| Symptôme | Cause | Correctif |
|---|---|---|
| `ERROR: model not found` / erreurs d'import | dossier transféré partiellement | re-transférer **tout** le dossier ; vérifier que `models/` contient 6 fichiers |
| `Experiment XXX not found` | nom d'expérience mal orthographié | respecter la casse : `Sensibilite`, `Figure3_a_b`, `Balayage_theta` |
| CSV introuvable après le test à blanc | le dossier `resultats/` n'existait pas, ou GAMA résout les chemins autrement | `mkdir -p $PROJ/resultats` puis relancer. Si le fichier apparaît ailleurs : `find $GC -name 'sensibilite_*.csv' -newermt '-10 minutes'` |
| Les CSV mélangent deux campagnes | `rewrite: false` (mode append, voulu) | archiver **avant** chaque lancement |
| `java.lang.OutOfMemoryError` | `parallel:` trop élevé | `sed -i 's/parallel: 24/parallel: 12/' $PROJ/simulations/EXP_batch_*.gaml` |
| La machine sature | trop de campagnes en parallèle | une seule à la fois, ou baisser `parallel:` |
| Une simulation ne finit jamais | `until: (cycle >= DUREE_SIMU)` avec `DUREE_SIMU = 14400` | vérifier que `DUREE_SIMU` n'a pas été modifié dans `VEP_parametres.gaml` |
| Le compte de lignes stagne | GAMA écrit par vagues | normal : les lignes apparaissent par paquets de 24 |

---

## 9. Aide-mémoire — la séquence complète

```bash
# --- PC ---
scp -r VEP-Police_BEN-Active <login>@<serveur_GREYC>.unicaen.fr:/mnt/nfs_GREYC-calculs/chercheurs/<login>/gama_campaign/

# --- serveur ---
ssh <login>@<serveur_GREYC>.unicaen.fr
GC=/mnt/nfs_GREYC-calculs/chercheurs/<login>/gama_campaign
PROJ=$GC/VEP-Police_BEN-Active
mkdir -p $PROJ/resultats $PROJ/logs $PROJ/resultats/archives
mv $PROJ/resultats/*.csv $PROJ/resultats/archives/ 2>/dev/null

screen -S vep_sens -X quit 2>/dev/null
screen -S vep_sens
cd $GC/gama/headless
bash gama-headless.sh -batch Sensibilite $PROJ/simulations/EXP_batch_sensibilite.gaml 2>&1 | tee $PROJ/logs/sensibilite.txt
# Ctrl+A puis D

wc -l $PROJ/resultats/*.csv     # 288 lignes attendues au total

# --- PC ---
scp <login>@<serveur_GREYC>.unicaen.fr:$PROJ/resultats/*.csv resultats\
python3 scripts/fusionner_resultats.py sensibilite
python3 scripts/figures_sensibilite.py
```

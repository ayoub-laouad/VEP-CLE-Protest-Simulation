/**
* Name:        EXP_rattrapage
* Projet:      VEP-Police_BEN-Active
* Description: Reprise des cellules perdues par la campagne de sensibilite du
*              6 aout, dans un fichier de sortie SEPARE.
*
* POURQUOI UN FICHIER A PART
*   Les campagnes `Sensibilite_contagion_OFF`, `Figure3_e_f` et
*   `Balayage_theta_court` tournent peut-etre en meme temps. Deux processus
*   GAMA qui ecrivent simultanement dans le meme CSV peuvent entrelacer leurs
*   lignes. Ce rattrapage utilise donc `id_campagne = 4`, ce qui l'envoie dans
*   `resultats/rattrapage_defile.csv` -- aucun conflit possible.
*   Les lignes ont exactement le meme format (35 champs) : il suffira de
*   concatener les deux fichiers a l'analyse.
*
* CE QUI EST REJOUE
*   Les deux cellules du plan qui n'ont pas ete ecrites le 6 aout :
*     defile x beta = 1,0 x k_L = 1,7e-3 x detection {acte, etat}
*   soit 4 configurations (detection x perimetre). Il manque 21 lignes sur 288.
*
*   `repeat: 8` et non 6 : c'est une MARGE. Le plan n'a besoin que de 6
*   replications par cellule ; les deux supplementaires absorbent une
*   eventuelle simulation perdue sans obliger a relancer. A l'analyse on
*   retient les 6 premieres de chaque cellule pour rester equilibre avec le
*   reste du plan. 4 x 8 = 32 simulations reelles, environ 25 minutes.
*
* PREREQUIS
*   Le premier lancement (10 aout) a echoue sur deux erreurs Java dans
*   `equipe.dispatcher` : `distance_to` applique a un operande nil, et
*   `N_MIN_UNITE first_of (...)` mal resolu par GAMA. Une exception Java
*   AVORTE la simulation sans ecrire sa ligne -- d'ou zero resultat.
*   Les deux sont corrigees dans models/VEP_police.gaml (version 1.4.1) :
*   il FAUT renvoyer ce fichier avant de relancer.
*
* LES SENTINELLES
*   `id_sentinelle` est declare EN PREMIER, donc GAMA le fait varier le plus
*   lentement, donc les 24 simulations `id_sentinelle = 1` s'executent EN
*   DERNIER. Elles durent 10 cycles et n'ecrivent RIEN (cf. la garde
*   `not SENTINELLE` dans VEP_metriques.gaml). Ce sont elles qui se font
*   couper quand GAMA ferme la machine virtuelle -- les vraies simulations
*   sont deja ecrites et a l'abri.
*
* LANCEMENT
* GC et PROJ doivent être définis dans l'environnement d'exécution.
* Exemple :
*   export GC=/mnt/nfs_GREYC-calculs/chercheurs/<login>/gama_campaign
*   export PROJ=$GC/VEP-Police_BEN-Active
*   screen -S vep_rattrap
*   cd $GC/gama/headless
*   bash gama-headless.sh -batch Rattrapage $PROJ/simulations/EXP_rattrapage.gaml \
*        2>&1 | tee $PROJ/logs/rattrapage.txt
*
* CONTROLE
*   wc -l $PROJ/resultats/rattrapage_defile.csv     # 32 lignes attendues
*   grep -c "Java error" $PROJ/logs/rattrapage.txt  # doit afficher 0
*/

model EXP_rattrapage

import "VEP_modele.gaml"


experiment Rattrapage type: batch repeat: 8 keep_seed: false
                      parallel: 16 until: (cycle >= DUREE_SIMU) {

    //  ---- SENTINELLES : en PREMIER, donc executees en DERNIER ----------
    parameter "vague"       var: id_sentinelle min: 0 max: 1 step: 1;

    //  ---- Sortie separee : resultats/rattrapage_defile.csv -------------
    parameter "campagne"    var: id_campagne   min: 4 max: 4 step: 1;

    //  ---- Reglages figes, identiques a la campagne de sensibilite ------
    parameter "mode"        var: mode_police   min: 0 max: 0 step: 1;   // police de l'article
    parameter "scenario"    var: id_scenario   min: 1 max: 1 step: 1;   // defile
    parameter "contagion"   var: id_contagion  min: 1 max: 1 step: 1;
    parameter "objets"      var: id_objets     min: 1 max: 1 step: 1;
    parameter "policiers"   var: nb_policiers  min: 20 max: 20 step: 1;
    parameter "beta"        var: id_beta       min: 2 max: 2 step: 1;   // 1,0
    parameter "kL"          var: id_kL         min: 1 max: 1 step: 1;   // 1,7e-3

    //  ---- Les deux seuls facteurs encore explores ----------------------
    parameter "detection"   var: id_detection  min: 0 max: 1 step: 1;
    parameter "perimetre"   var: id_perimetre  min: 0 max: 1 step: 1;
}

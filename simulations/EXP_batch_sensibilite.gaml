/**
* Name:        EXP_batch_sensibilite
* Projet:      VEP-Police_BEN-Active
* Description: Analyse de sensibilite aux quatre mecanismes identifies comme
*              decisifs par l'audit code-a-code VEP_2025 <-> v19.
*
* C'est la campagne la plus importante du memoire : elle demontre
* QUANTITATIVEMENT que la Figure 3 de l'article depend entierement de
* choix d'implementation qui ne sont pas documentes dans le texte.
*
* Facteurs
*   beta      (3) : semantique de la contagion  0,0 (v19) | 0,5 | 1,0 (texte)
*   k_L       (2) : 8,5e-4 (texte de l'article) | 1,7e-3 (code de l'article)
*   detection (2) : par l'ETAT (v19) | par l'ACTE (article)
*   perimetre (2) : cible seule (v19) | cone 90 deg / 7 m (article)
*   scenario  (2) : nasse | defile
*
*   3 x 2 x 2 x 2 x 2 = 48 configurations x 6 replications = 288 simulations
*
* Reglages fixes : mode police = BASE (on valide la reproduction du modele
* de reference, sans la contribution PFE), contagion et objets actives,
* 20 policiers (ratio 0,10).
*
* Une seconde experience (Sensibilite_contagion_OFF) fournit le temoin
* "sans contagion" annonce par l'article comme produisant une violence
* quasi nulle et une absence d'arrestations.
*
* Sortie : resultats/sensibilite_nasse.csv, resultats/sensibilite_defile.csv
*/

model EXP_batch_sensibilite

import "VEP_modele.gaml"


experiment Sensibilite type: batch repeat: 6 keep_seed: false
                       parallel: 24 until: (cycle >= DUREE_SIMU) {
    //  SENTINELLES : declaree en PREMIER, donc variant le plus lentement,
    //  donc executee en DERNIER. Ces simulations durent 10 cycles et
    //  n'ecrivent rien : elles absorbent la vague perdue a la fermeture.
    parameter "vague"      var: id_sentinelle min: 0 max: 1 step: 1;
    parameter "campagne"   var: id_campagne  min: 2 max: 2 step: 1;
    parameter "mode"       var: mode_police  min: 0 max: 0 step: 1;   // police de l'article
    parameter "scenario"   var: id_scenario  min: 0 max: 1 step: 1;
    parameter "contagion"  var: id_contagion min: 1 max: 1 step: 1;
    parameter "objets"     var: id_objets    min: 1 max: 1 step: 1;
    parameter "policiers"  var: nb_policiers min: 20 max: 20 step: 1;

    parameter "beta"       var: id_beta      min: 0 max: 2 step: 1;
    parameter "kL"         var: id_kL        min: 0 max: 1 step: 1;
    parameter "detection"  var: id_detection min: 0 max: 1 step: 1;
    parameter "perimetre"  var: id_perimetre min: 0 max: 1 step: 1;
}


//  Temoin sans contagion : l'article annonce une violence quasi nulle et
//  aucune arrestation. On le verifie pour chaque semantique de contagion.
experiment Sensibilite_contagion_OFF type: batch repeat: 6 keep_seed: false
                                     parallel: 24 until: (cycle >= DUREE_SIMU) {
    //  SENTINELLES : declaree en PREMIER, donc variant le plus lentement,
    //  donc executee en DERNIER. Ces simulations durent 10 cycles et
    //  n'ecrivent rien : elles absorbent la vague perdue a la fermeture.
    parameter "vague"      var: id_sentinelle min: 0 max: 1 step: 1;
    parameter "campagne"   var: id_campagne  min: 2 max: 2 step: 1;
    parameter "mode"       var: mode_police  min: 0 max: 0 step: 1;
    parameter "scenario"   var: id_scenario  min: 0 max: 1 step: 1;
    parameter "contagion"  var: id_contagion min: 0 max: 0 step: 1;
    parameter "objets"     var: id_objets    min: 1 max: 1 step: 1;
    parameter "policiers"  var: nb_policiers min: 20 max: 20 step: 1;
    parameter "beta"       var: id_beta      min: 2 max: 2 step: 1;
    parameter "kL"         var: id_kL        min: 0 max: 1 step: 1;
    parameter "detection"  var: id_detection min: 0 max: 1 step: 1;
    parameter "perimetre"  var: id_perimetre min: 1 max: 1 step: 1;
}


// =====================================================================
//  RATTRAPAGE -- reprise des cellules perdues en fin de campagne
// =====================================================================
//  GAMA lance les simulations par vagues de `parallel:` et peut fermer la
//  machine virtuelle avant que la DERNIERE vague n'ait ecrit ses lignes.
//  Sur la campagne du 6 aout, 21 simulations sur 288 ont ete perdues (7 %),
//  toutes concentrees sur les deux dernieres cellules du plan :
//  defile x beta = 1,0 x k_L = 1,7e-3.
//
//  Plutot que de relancer les 288, on rejoue uniquement ces cellules.
//  `scripts/verifier_plan.py` identifie automatiquement les cellules
//  incompletes et rappelle les bornes a mettre ici.
//
//  4 configurations x 6 replications = 24 simulations.
experiment Sensibilite_rattrapage type: batch repeat: 6 keep_seed: false
                                  parallel: 12 until: (cycle >= DUREE_SIMU) {
    //  SENTINELLES : declaree en PREMIER, donc variant le plus lentement,
    //  donc executee en DERNIER. Ces simulations durent 10 cycles et
    //  n'ecrivent rien : elles absorbent la vague perdue a la fermeture.
    parameter "vague"      var: id_sentinelle min: 0 max: 1 step: 1;
    parameter "campagne"   var: id_campagne  min: 2 max: 2 step: 1;
    parameter "mode"       var: mode_police  min: 0 max: 0 step: 1;
    parameter "scenario"   var: id_scenario  min: 1 max: 1 step: 1;   // defile
    parameter "contagion"  var: id_contagion min: 1 max: 1 step: 1;
    parameter "objets"     var: id_objets    min: 1 max: 1 step: 1;
    parameter "policiers"  var: nb_policiers min: 20 max: 20 step: 1;

    parameter "beta"       var: id_beta      min: 2 max: 2 step: 1;   // 1,0
    parameter "kL"         var: id_kL        min: 1 max: 1 step: 1;   // 1,7e-3
    parameter "detection"  var: id_detection min: 0 max: 1 step: 1;
    parameter "perimetre"  var: id_perimetre min: 0 max: 1 step: 1;
}

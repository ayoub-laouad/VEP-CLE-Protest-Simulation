/**
* Name:        EXP_batch_figure3
* Projet:      VEP-Police_BEN-Active
* Description: Replication du plan d'experience de la Figure 3 de
*              Rosenberger, Sabouret & Saunier (JFSMA 2025).
*
* PLAN REEL DE L'ARTICLE, reconstitue depuis les dix fichiers
* simulations_kettling/simulation_kettling_*.gaml du depot de reference
* (la convention de nommage _<c><o><r> encode : c = contagion desactivee,
*  o = objets desactives, r = index de ratio) :
*
*   Fig. 3 (a)(b) -- effet de la contagion : contagion ON/OFF, objets ON,
*                    ratio dans {0,05 ; 0,20}
*   Fig. 3 (c)(d) -- effet des objets      : objets ON/OFF, contagion ON,
*                    ratio dans {0,05 ; 0,20}
*   Fig. 3 (e)(f) -- effet du scenario     : contagion ON, objets ON,
*                    ratio dans {0,05 ; 0,10 ; 0,15 ; 0,20 ; 0,24 ; 0,28}
*
*   repeat: 6 ; until: cycle*step > 4*3600 ; k_liking = 0,0017
*
* On explore ici le produit cartesien complet
*   mode(2) x scenario(2) x contagion(2) x objets(2) x policiers(6)
* soit 96 configurations x 6 replications = 576 simulations. Le sur-plan
* par rapport a l'article (qui ne croisait pas tous les facteurs) coute peu
* et permet une analyse de variance propre.
*
* Pour ne lancer QUE le plan de l'article, utiliser les trois experiences
* Figure3_a_b, Figure3_c_d et Figure3_e_f definies plus bas (168 simulations).
*
* Sortie : resultats/figure3_nasse.csv et resultats/figure3_defile.csv
*/

model EXP_batch_figure3

import "VEP_modele.gaml"


// ---------------------------------------------------------------------
//  Plan factoriel complet (576 simulations)
// ---------------------------------------------------------------------
experiment Figure3_complet type: batch repeat: 6 keep_seed: false
                           parallel: 24 until: (cycle >= DUREE_SIMU) {
    //  SENTINELLES : declaree en PREMIER, donc variant le plus lentement,
    //  donc executee en DERNIER. Ces simulations durent 10 cycles et
    //  n'ecrivent rien : elles absorbent la vague perdue a la fermeture.
    parameter "vague"      var: id_sentinelle min: 0 max: 1 step: 1;
    parameter "campagne"   var: id_campagne  min: 1 max: 1 step: 1;
    parameter "mode"       var: mode_police  min: 0 max: 1 step: 1;
    parameter "scenario"   var: id_scenario  min: 0 max: 1 step: 1;
    parameter "contagion"  var: id_contagion min: 0 max: 1 step: 1;
    parameter "objets"     var: id_objets    min: 0 max: 1 step: 1;
    parameter "policiers"  var: nb_policiers among: [10, 20, 30, 40, 48, 56];
    //  Reglages du modele corrige (voir docs/03_ecarts_et_correctifs.md)
    parameter "beta"       var: id_beta      min: 2 max: 2 step: 1;   // 1,0 = texte de l'article
    parameter "detection"  var: id_detection min: 1 max: 1 step: 1;   // par l'acte
    parameter "perimetre"  var: id_perimetre min: 1 max: 1 step: 1;   // cone actif
    parameter "kL"         var: id_kL        min: 1 max: 1 step: 1;   // 1,7e-3 = code de l'article
}


// ---------------------------------------------------------------------
//  Plan exact de l'article -- panneaux (a) et (b) : effet de la contagion
//  contagion ON/OFF, objets ON, ratio 0,05 et 0,20     -> 16 configs
// ---------------------------------------------------------------------
experiment Figure3_a_b type: batch repeat: 6 keep_seed: false
                       parallel: 24 until: (cycle >= DUREE_SIMU) {
    //  SENTINELLES : declaree en PREMIER, donc variant le plus lentement,
    //  donc executee en DERNIER. Ces simulations durent 10 cycles et
    //  n'ecrivent rien : elles absorbent la vague perdue a la fermeture.
    parameter "vague"      var: id_sentinelle min: 0 max: 1 step: 1;
    parameter "campagne"   var: id_campagne  min: 1 max: 1 step: 1;
    parameter "mode"       var: mode_police  min: 0 max: 1 step: 1;
    parameter "scenario"   var: id_scenario  min: 0 max: 1 step: 1;
    parameter "contagion"  var: id_contagion min: 0 max: 1 step: 1;
    parameter "objets"     var: id_objets    min: 1 max: 1 step: 1;
    parameter "policiers"  var: nb_policiers among: [10, 40];
    parameter "beta"       var: id_beta      min: 2 max: 2 step: 1;
    parameter "detection"  var: id_detection min: 1 max: 1 step: 1;
    parameter "perimetre"  var: id_perimetre min: 1 max: 1 step: 1;
    parameter "kL"         var: id_kL        min: 1 max: 1 step: 1;
}


// ---------------------------------------------------------------------
//  Panneaux (c) et (d) : effet du mobilier urbain      -> 16 configs
// ---------------------------------------------------------------------
experiment Figure3_c_d type: batch repeat: 6 keep_seed: false
                       parallel: 24 until: (cycle >= DUREE_SIMU) {
    //  SENTINELLES : declaree en PREMIER, donc variant le plus lentement,
    //  donc executee en DERNIER. Ces simulations durent 10 cycles et
    //  n'ecrivent rien : elles absorbent la vague perdue a la fermeture.
    parameter "vague"      var: id_sentinelle min: 0 max: 1 step: 1;
    parameter "campagne"   var: id_campagne  min: 1 max: 1 step: 1;
    parameter "mode"       var: mode_police  min: 0 max: 1 step: 1;
    parameter "scenario"   var: id_scenario  min: 0 max: 1 step: 1;
    parameter "contagion"  var: id_contagion min: 1 max: 1 step: 1;
    parameter "objets"     var: id_objets    min: 0 max: 1 step: 1;
    parameter "policiers"  var: nb_policiers among: [10, 40];
    parameter "beta"       var: id_beta      min: 2 max: 2 step: 1;
    parameter "detection"  var: id_detection min: 1 max: 1 step: 1;
    parameter "perimetre"  var: id_perimetre min: 1 max: 1 step: 1;
    parameter "kL"         var: id_kL        min: 1 max: 1 step: 1;
}


// ---------------------------------------------------------------------
//  Panneaux (e) et (f) : effet du scenario et du ratio -> 24 configs
// ---------------------------------------------------------------------
experiment Figure3_e_f type: batch repeat: 6 keep_seed: false
                       parallel: 24 until: (cycle >= DUREE_SIMU) {
    //  SENTINELLES : declaree en PREMIER, donc variant le plus lentement,
    //  donc executee en DERNIER. Ces simulations durent 10 cycles et
    //  n'ecrivent rien : elles absorbent la vague perdue a la fermeture.
    parameter "vague"      var: id_sentinelle min: 0 max: 1 step: 1;
    parameter "campagne"   var: id_campagne  min: 1 max: 1 step: 1;
    parameter "mode"       var: mode_police  min: 0 max: 1 step: 1;
    parameter "scenario"   var: id_scenario  min: 0 max: 1 step: 1;
    parameter "contagion"  var: id_contagion min: 1 max: 1 step: 1;
    parameter "objets"     var: id_objets    min: 1 max: 1 step: 1;
    parameter "policiers"  var: nb_policiers among: [10, 20, 30, 40, 48, 56];
    parameter "beta"       var: id_beta      min: 2 max: 2 step: 1;
    parameter "detection"  var: id_detection min: 1 max: 1 step: 1;
    parameter "perimetre"  var: id_perimetre min: 1 max: 1 step: 1;
    parameter "kL"         var: id_kL        min: 1 max: 1 step: 1;
}

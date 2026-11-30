/**
* Name:        EXP_batch_theta
* Projet:      VEP-Police_BEN-Active
* Description: Campagne dediee a la CONTRIBUTION PFE -- la police comme
*              source de violence, et la desescalade comme mecanisme de
*              reparation.
*
* Facteurs
*   theta     (5) : seuil moyen de derapage 0,35 | 0,45 | 0,50 | 0,55 | 0,65
*   desescalade(2): posture d'apaisement desactivee | activee
*   scenario  (2) : nasse | defile
*   policiers (2) : 10 (ratio 0,05) | 40 (ratio 0,20)
*
*   5 x 2 x 2 x 2 = 40 configurations x 6 replications = 240 simulations
*
* HYPOTHESE TESTEE (H1) : les arrestations indues et le nombre de policiers
*   agressifs decroissent quand theta augmente -- la police est bien une
*   source de violence, pilotee par son seuil de derapage.
*
* HYPOTHESE TESTEE (H2) : la relation entre theta et la violence des
*   MANIFESTANTS est NON MONOTONE. Un theta bas produit de l'escalade (les
*   arrestations indues nourrissent la colere, qui erode l'appreciation L) ;
*   un theta haut produit une perte de controle (les violents ne sont plus
*   interpelles). L'optimum se situe entre les deux.
*
* HYPOTHESE TESTEE (H3) : la desescalade (emotions positives, EmP > 0)
*   deplace cet optimum vers des seuils plus bas et reduit la violence a
*   theta donne. C'est l'extension proposee par ce PFE a la question laissee
*   ouverte par l'article ("aucun evenement ne declenche d'emotion positive,
*   ce qui pourrait faire l'objet d'une etude ulterieure").
*
* Sortie : resultats/theta_nasse.csv, resultats/theta_defile.csv
*/

model EXP_batch_theta

import "VEP_modele.gaml"


experiment Balayage_theta type: batch repeat: 6 keep_seed: false
                          parallel: 24 until: (cycle >= DUREE_SIMU) {
    //  SENTINELLES : declaree en PREMIER, donc variant le plus lentement,
    //  donc executee en DERNIER. Ces simulations durent 10 cycles et
    //  n'ecrivent rien : elles absorbent la vague perdue a la fermeture.
    parameter "vague"      var: id_sentinelle min: 0 max: 1 step: 1;
    parameter "campagne"    var: id_campagne     min: 3 max: 3 step: 1;
    parameter "mode"        var: mode_police     min: 1 max: 1 step: 1;   // police BEN
    parameter "scenario"    var: id_scenario     min: 0 max: 1 step: 1;
    parameter "contagion"   var: id_contagion    min: 1 max: 1 step: 1;
    parameter "objets"      var: id_objets       min: 1 max: 1 step: 1;
    parameter "policiers"   var: nb_policiers    among: [10, 40];

    parameter "theta"       var: id_theta        min: 0 max: 4 step: 1;
    parameter "desescalade" var: id_desescalade  min: 0 max: 1 step: 1;

    //  Modele corrige
    parameter "beta"        var: id_beta         min: 2 max: 2 step: 1;
    parameter "detection"   var: id_detection    min: 1 max: 1 step: 1;
    parameter "perimetre"   var: id_perimetre    min: 1 max: 1 step: 1;
    parameter "kL"          var: id_kL           min: 1 max: 1 step: 1;
}


// =====================================================================
//  VERSION COURTE -- si le temps manque
// =====================================================================
//  Meme balayage de theta, mais a un seul ratio policiers-manifestants
//  (20 policiers, ratio 0,10, celui de la campagne de sensibilite).
//  20 configurations x 6 replications = 120 simulations, soit la moitie.
//  On perd la comparaison entre ratios ; on garde H1, H2 et H3, qui sont
//  les trois hypotheses du memoire.
experiment Balayage_theta_court type: batch repeat: 6 keep_seed: false
                                parallel: 24 until: (cycle >= DUREE_SIMU) {
    parameter "vague"       var: id_sentinelle    min: 0 max: 1 step: 1;
    parameter "campagne"    var: id_campagne      min: 3 max: 3 step: 1;
    parameter "mode"        var: mode_police      min: 1 max: 1 step: 1;
    parameter "scenario"    var: id_scenario      min: 0 max: 1 step: 1;
    parameter "contagion"   var: id_contagion     min: 1 max: 1 step: 1;
    parameter "objets"      var: id_objets        min: 1 max: 1 step: 1;
    parameter "policiers"   var: nb_policiers     min: 20 max: 20 step: 1;

    parameter "theta"       var: id_theta         min: 0 max: 4 step: 1;
    parameter "desescalade" var: id_desescalade   min: 0 max: 1 step: 1;

    parameter "beta"        var: id_beta          min: 2 max: 2 step: 1;
    parameter "detection"   var: id_detection     min: 1 max: 1 step: 1;
    parameter "perimetre"   var: id_perimetre     min: 1 max: 1 step: 1;
    parameter "kL"          var: id_kL            min: 1 max: 1 step: 1;
}

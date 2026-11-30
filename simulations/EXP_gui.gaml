/**
* Name:        EXP_gui
* Projet:      VEP-Police_BEN-Active
* Description: Experiences interactives.
*   - VEP_complet  : interface complete, tous les facteurs reglables.
*   - GUI_base     : jumelle "police de l'article"      (mode_police = 0)
*   - GUI_BEN      : jumelle "police emotionnelle PFE"  (mode_police = 1)
*   - Demo_rapide  : 40 manifestants, pour observer le modele sur un portable.
*
* GUI_base et GUI_BEN ecrivent un journal detaille de 34 colonnes toutes
* les 10 secondes : c'est l'instrument de diagnostic du modele.
*/

model EXP_gui

import "VEP_modele.gaml"


// =====================================================================
//  1. INTERFACE COMPLETE
// =====================================================================
experiment VEP_complet type: gui {

    //  --- Protocole de validation : docs/06_protocole_validation.md ---
    parameter "NUMERO DU TEST (1 a 15)"             var: id_test      init: 1 min: 0 max: 99 step: 1;
    parameter "Duree du test (cycles)"              var: DUREE_SIMU   init: 3600 min: 300 max: 20000;
    parameter "Pause automatique a la fin"          var: PAUSE_FIN    init: true;

    parameter "Scenario (0 nasse / 1 defile)"        var: id_scenario  min: 0 max: 1 step: 1;
    parameter "Mode police (0 base / 1 BEN)"         var: mode_police  min: 0 max: 1 step: 1;
    parameter "Nb manifestants"                      var: nb_manifestants min: 20 max: 400;
    parameter "Nb policiers"                         var: nb_policiers    min: 4  max: 60;
    parameter "Contagion emotionnelle (0/1)"         var: id_contagion min: 0 max: 1 step: 1;
    parameter "Mobilier destructible (0/1)"          var: id_objets    min: 0 max: 1 step: 1;

    parameter "beta contagion peur (0 v19 / 1 mixte / 2 article)"  var: id_beta            min: 0 max: 2 step: 1;
    parameter "beta contagion tristesse (0/1/2)"                   var: id_beta_tristesse  min: 0 max: 2 step: 1;
    parameter "Boids (1 = regle de l'article / 0 = trois regles)"   var: id_boids           min: 0 max: 1 step: 1;
    parameter "Detection par l'acte (0/1)"           var: id_detection min: 0 max: 1 step: 1;
    parameter "Perimetre cone d'arrestation (0/1)"   var: id_perimetre min: 0 max: 1 step: 1;
    parameter "k_L (0 texte 8.5e-4 / 1 code 1.7e-3)" var: id_kL        min: 0 max: 1 step: 1;
    parameter "theta moyen (0..4)"                   var: id_theta     min: 0 max: 4 step: 1;
    parameter "Desescalade policiere (0/1)"          var: id_desescalade min: 0 max: 1 step: 1;
    parameter "Journal detaille"                     var: LOG_DETAILLE init: true;

    output {
        display "Manifestation" type: 2d antialias: false {
            graphics "chaussee" {
                draw zone_route color: rgb(232, 232, 236) border: rgb(190, 190, 195);
            }
            species mur                aspect: base;
            species objet_destructible aspect: base;
            species manifestant        aspect: base;
            species policier           aspect: base;
            species unite_arrestation  aspect: base;
            species equipe             aspect: base transparency: 0.6;
        }

        display "Carte emotionnelle" type: 2d antialias: false {
            graphics "chaussee" { draw zone_route color: rgb(245, 245, 248); }
            species mur         aspect: base;
            species manifestant aspect: emotions;
            species policier    aspect: agressivite;
        }

        display "Etats de la foule" type: 2d {
            chart "Manifestants par etat" type: series background: #white {
                data "Pacifiques"    value: manifestant count (each.etat_label = "pacifique") color: rgb(60, 60, 70);
                data "Violents"      value: nb_violents            color: #red;
                data "En retraite"   value: nb_retraite            color: rgb(40, 170, 70);
                data "Arrestations"  value: nb_arrestations        color: rgb(240, 140, 30);
                data "dont indues"   value: nb_arrestations_indues color: rgb(180, 0, 140);
            }
        }

        display "Moteur emotionnel" type: 2d {
            chart "Appreciation L et detresse EmN" type: series background: #white {
                data "L moyen"   value: empty(manifestant) ? 0.0 : mean(manifestant collect each.Lt_police) color: #blue;
                data "L min"     value: empty(manifestant) ? 0.0 : min(manifestant collect each.Lt_police)  color: #red;
                data "EmN moyen" value: empty(manifestant) ? 0.0 : mean(manifestant collect ((each.int_peur + each.int_tristesse) / 2.0)) color: rgb(230, 120, 0);
                data "Seuil Tr"  value: Tr color: rgb(150, 150, 150);
                data "f(L) moyen" value: empty(manifestant) ? 0.0 : mean(manifestant collect ((each.Lt_police < 0.0) ? (1.0 - MAX_INFLUENCE_L * abs(each.Lt_police)) : 1.0)) color: #green;
            }
        }

        display "Emotions policieres" type: 2d {
            chart "sigma / gamma / alpha vs theta" type: series background: #white {
                data "sigma moyen" value: empty(policier) ? 0.0 : mean(policier collect each.sigma) color: rgb(230, 120, 0);
                data "gamma moyen" value: empty(policier) ? 0.0 : mean(policier collect each.gamma) color: #red;
                data "alpha moyen" value: empty(policier) ? 0.0 : mean(policier collect each.alpha_courant) color: rgb(180, 0, 140);
                data "alpha max"   value: empty(policier) ? 0.0 : max(policier collect each.alpha_courant) color: #black;
                data "theta moyen" value: empty(policier) ? 0.0 : mean(policier collect each.theta_p) color: #blue;
            }
        }

        monitor "Cycle"                      value: cycle;
        monitor "Manifestants restants"      value: length(manifestant);
        monitor "Violents (instantane)"      value: nb_violents;
        monitor "Ratio max de violents"      value: ratio_max_violents;
        monitor "Violence cumulee (agents)"  value: nb_violents_cumul;
        monitor "En retraite"                value: nb_retraite;
        monitor "Arrestations"               value: nb_arrestations;
        monitor "   dont indues"             value: nb_arrestations_indues;
        monitor "Objets detruits"            value: nb_objets_detruits;
        monitor "Coups portes"               value: nb_coups_portes;
        monitor "Policiers agressifs"        value: policier count (each.alpha_courant >= each.theta_p);
        monitor "Desengagements"             value: nb_desengagements;
        monitor "L moyen"                    value: empty(manifestant) ? 0.0 : mean(manifestant collect each.Lt_police);
    }
}


// =====================================================================
//  2. JUMELLE "POLICE DE L'ARTICLE"
// =====================================================================
experiment GUI_base type: gui {
    parameter "NUMERO DU TEST (1 a 15)" var: id_test    init: 1 min: 0 max: 99 step: 1;
    parameter "Duree du test (cycles)"  var: DUREE_SIMU init: 3600 min: 300 max: 20000;
    parameter "Pause automatique"       var: PAUSE_FIN  init: true;
    parameter "Contagion (0/1)"         var: id_contagion min: 0 max: 1 step: 1;
    parameter "Objets (0/1)"            var: id_objets    min: 0 max: 1 step: 1;
    parameter "Detection par l'acte (0/1)" var: id_detection min: 0 max: 1 step: 1;
    parameter "Mode police"      var: mode_police  init: 0 min: 0 max: 1 step: 1;
    parameter "Scenario"         var: id_scenario  min: 0 max: 1 step: 1;
    parameter "Nb policiers"     var: nb_policiers init: 20 min: 4 max: 60;
    parameter "beta contagion peur"      var: id_beta           min: 0 max: 2 step: 1;
    parameter "beta contagion tristesse" var: id_beta_tristesse min: 0 max: 2 step: 1;
    parameter "Boids (1 = article)"      var: id_boids          min: 0 max: 1 step: 1;
    parameter "k_L (0 texte / 1 code)"   var: id_kL             min: 0 max: 1 step: 1;
    parameter "Journal detaille" var: LOG_DETAILLE init: true;

    output {
        display "Manifestation" type: 2d antialias: false {
            graphics "chaussee" { draw zone_route color: rgb(232, 232, 236); }
            species mur aspect: base;  species objet_destructible aspect: base;
            species manifestant aspect: base; species policier aspect: base;
            species unite_arrestation aspect: base;
        }
        display "Diagnostic" type: 2d {
            chart "EmN, L et violence" type: series background: #white {
                data "EmN moyen" value: empty(manifestant) ? 0.0 : mean(manifestant collect ((each.int_peur + each.int_tristesse) / 2.0)) color: rgb(230, 120, 0);
                data "L moyen"   value: empty(manifestant) ? 0.0 : mean(manifestant collect each.Lt_police) color: #blue;
                data "Violents / 10" value: float(nb_violents) / 10.0 color: #red;
            }
        }
        //  --- Points de controle (cf. docs/04_plan_experimental.md) ---
        monitor "Cycle"                    value: cycle;
        monitor "peur moy (cible 0,35-0,40)"  value: empty(manifestant) ? 0.0 : mean(manifestant collect each.int_peur);
        monitor "EmN moy (cible 0,18-0,30)"   value: empty(manifestant) ? 0.0 : mean(manifestant collect ((each.int_peur + each.int_tristesse) / 2.0));
        monitor "En retraite (cible < 15 %)"  value: nb_retraite;
        monitor "L moyen (-0,32 a 3600 cy)"   value: empty(manifestant) ? 0.0 : mean(manifestant collect each.Lt_police);
        monitor "f(L) moyen (0,84 a 3600 cy)" value: empty(manifestant) ? 0.0 : mean(manifestant collect ((each.Lt_police < 0.0) ? (1.0 - MAX_INFLUENCE_L * abs(each.Lt_police)) : 1.0));
        monitor "Eligibles a la violence"     value: manifestant count (each.grievance > (Tv * ((each.Lt_police < 0.0) ? (1.0 - MAX_INFLUENCE_L * abs(each.Lt_police)) : 1.0)));
        monitor "Violents"                 value: nb_violents;
        monitor "Ratio max violents"       value: ratio_max_violents;
        monitor "Arrestations"             value: nb_arrestations;
        monitor "Objets detruits"          value: nb_objets_detruits;
    }
}


// =====================================================================
//  3. JUMELLE "POLICE EMOTIONNELLE (CONTRIBUTION PFE)"
// =====================================================================
experiment GUI_BEN type: gui {
    parameter "NUMERO DU TEST (1 a 15)" var: id_test    init: 1 min: 0 max: 99 step: 1;
    parameter "Duree du test (cycles)"  var: DUREE_SIMU init: 3600 min: 300 max: 20000;
    parameter "Pause automatique"       var: PAUSE_FIN  init: true;
    parameter "Contagion (0/1)"         var: id_contagion min: 0 max: 1 step: 1;
    parameter "Objets (0/1)"            var: id_objets    min: 0 max: 1 step: 1;
    parameter "Detection par l'acte (0/1)" var: id_detection min: 0 max: 1 step: 1;
    parameter "Mode police"      var: mode_police  init: 1 min: 0 max: 1 step: 1;
    parameter "Scenario"         var: id_scenario  min: 0 max: 1 step: 1;
    parameter "Nb policiers"     var: nb_policiers init: 20 min: 4 max: 60;
    parameter "theta moyen"      var: id_theta     init: 0 min: 0 max: 4 step: 1;
    parameter "Desescalade"      var: id_desescalade min: 0 max: 1 step: 1;
    parameter "Journal detaille" var: LOG_DETAILLE init: true;

    output {
        display "Manifestation" type: 2d antialias: false {
            graphics "chaussee" { draw zone_route color: rgb(232, 232, 236); }
            species mur aspect: base;  species objet_destructible aspect: base;
            species manifestant aspect: base; species policier aspect: base;
            species unite_arrestation aspect: base;
        }
        display "Agressivite policiere" type: 2d {
            chart "alpha vs theta" type: series background: #white {
                data "alpha moyen" value: empty(policier) ? 0.0 : mean(policier collect each.alpha_courant) color: rgb(180, 0, 140);
                data "alpha max"   value: empty(policier) ? 0.0 : max(policier collect each.alpha_courant) color: #black;
                data "theta moyen" value: empty(policier) ? 0.0 : mean(policier collect each.theta_p) color: #blue;
                data "Agressifs"   value: float(policier count (each.alpha_courant >= each.theta_p)) color: #red;
            }
        }
        monitor "Ratio max violents"  value: ratio_max_violents;
        monitor "Arrestations"        value: nb_arrestations;
        monitor "   dont indues"      value: nb_arrestations_indues;
        monitor "Desengagements"      value: nb_desengagements;
    }
}


// =====================================================================
//  4. DEMONSTRATION RAPIDE
// =====================================================================
experiment Demo_rapide type: gui {
    parameter "Scenario"        var: id_scenario     min: 0 max: 1 step: 1;
    parameter "Mode police"     var: mode_police     init: 1 min: 0 max: 1 step: 1;
    parameter "Nb manifestants" var: nb_manifestants init: 60 min: 10 max: 200;
    parameter "Nb policiers"    var: nb_policiers    init: 8  min: 2  max: 40;
    parameter "Duree (cycles)"  var: DUREE_SIMU      init: 3600 min: 300 max: 14400;

    output {
        display "Manifestation" type: 2d antialias: false {
            graphics "chaussee" { draw zone_route color: rgb(232, 232, 236); }
            species mur aspect: base;  species objet_destructible aspect: base;
            species manifestant aspect: base; species policier aspect: base;
            species unite_arrestation aspect: base;
        }
        monitor "Violents"     value: nb_violents;
        monitor "Arrestations" value: nb_arrestations;
    }
}

/**
* Name:        VEP_metriques
* Projet:      VEP-Police_BEN-Active
* Description: Indicateurs de sortie et journalisation.
*
* Deux niveaux de sortie :
*   1. UNE LIGNE PAR SIMULATION dans resultats/<campagne>_<scenario>.csv,
*      ecrite au dernier cycle. C'est le format consomme par les scripts
*      d'analyse. Contrairement au modele de reference (qui ecrivait trois
*      CSV par cycle et par espece, soit des dizaines de Go), on n'ecrit
*      que ce dont l'analyse a besoin.
*   2. UN JOURNAL DETAILLE toutes les 10 secondes (LOG_DETAILLE), reserve
*      aux experiences GUI : 34 colonnes de diagnostic interne.
*
* Indicateur central (Figure 3 de l'article) :
*   ratio_max_violents = max sur la simulation de (violents / manifestants
*   VIVANTS). Le denominateur suit l'effectif reel : les agents arretes
*   sortent du modele.
*
* Le ratio est un PIC SIMULTANE. On lui adjoint deux mesures de flux
* (nb_violents_cumul, cycles_violence_cumul) pour distinguer une violence
* rare et durable d'une violence frequente et vite reprimee.
*/

model VEP_metriques

import "VEP_foule.gaml"
import "VEP_police.gaml"


global {

    string fichier_resultats {
        return "../resultats/" + nom_campagne + "_" + scenario + ".csv";
    }

    //  journal_T07_defile_base.csv : le numero de test evite que deux essais
    //  du meme scenario et du meme mode s'ecrasent mutuellement.
    string fichier_journal {
        return "../resultats/journal_T" + ((id_test < 10) ? "0" : "") + id_test
               + "_" + scenario + "_" + (MODE_BEN ? "BEN" : "base") + ".csv";
    }

    // =================================================================
    //  Suivi continu
    // =================================================================
    reflex suivre_indicateurs {
        int vivants <- length(manifestant);
        nb_violents <- manifestant count (each.etat_label = "violent");
        nb_retraite <- manifestant count (each.etat_label = "retraite");
        cycles_violence_cumul <- cycles_violence_cumul + nb_violents;

        if vivants > 0 {
            float rv <- float(nb_violents) / float(vivants);
            if rv > ratio_max_violents { ratio_max_violents <- rv; }
            float rr <- float(nb_retraite) / float(vivants);
            if rr > ratio_max_retraite { ratio_max_retraite <- rr; }
        }

        int agressifs <- policier count (each.alpha_courant >= each.theta_p);
        if agressifs > max_policiers_agressifs { max_policiers_agressifs <- agressifs; }

        list<equipe> eqs <- equipe where (each != nil and not dead(each));
        if not empty(eqs where (each.cond_A)) { cycles_condition_A <- cycles_condition_A + 1; }
        if not empty(eqs where (each.cond_B)) { cycles_condition_B <- cycles_condition_B + 1; }
        if not empty(eqs where (each.cond_C)) { cycles_condition_C <- cycles_condition_C + 1; }
    }

    // =================================================================
    //  Ligne de resultat en fin de simulation
    // =================================================================
    //  Une SENTINELLE n'ecrit rien : elle n'est la que pour occuper la
    //  derniere vague de GAMA, celle qui se fait couper a la fermeture.
    reflex sauvegarder_resultats when: (cycle >= DUREE_SIMU
                                        and not resultats_sauves
                                        and not SENTINELLE) {
        resultats_sauves <- true;
        list<manifestant> M <- list<manifestant>(manifestant);
        list<policier>    P <- list<policier>(policier);

        save [
            nom_campagne,                                            // campagne
            point_exp,                                               // point du plan
            (MODE_BEN ? "BEN" : "base"),                             // mode police
            scenario,                                                // nasse | defile
            avec_contagion_emotionnelle,                             // contagion
            avec_objets,                                             // objets
            nb_policiers,                                            // policiers
            length(M),                                               // manifestants restants
            nb_manifestants,                                         // manifestants initiaux
            (float(nb_policiers) / float(nb_manifestants)),          // ratio policiers-manifestants
            ratio_max_violents,                                      // INDICATEUR FIG.3 (gauche)
            nb_arrestations,                                         // INDICATEUR FIG.3 (droite)
            nb_arrestations_indues,                                  // contribution PFE
            max_policiers_agressifs,                                 // contribution PFE
            nb_violents_cumul,                                       // violence cumulee (flux)
            cycles_violence_cumul,                                   // integrale de la violence
            ratio_max_retraite,                                      // pic de fuite
            nb_objets_detruits,                                      // vandalisation
            nb_coups_portes,                                         // actes de violence
            nb_desengagements,                                       // desescalades (extension)
            (empty(M) ? 0.0 : mean(M collect each.Lt_police)),       // L moyen final
            (empty(M) ? 0.0 : min(M collect each.Lt_police)),        // L min final
            (empty(M) ? 0.0 : mean(M collect ((each.int_peur + each.int_tristesse) / 2.0))),
            (empty(P) ? 0.0 : mean(P collect each.sigma)),
            (empty(P) ? 0.0 : mean(P collect each.gamma)),
            (empty(P) ? 0.0 : mean(P collect each.alpha_courant)),
            THETA_MEAN,                                              // facteur PFE
            CONTAGION_BETA,                                          // facteur sensibilite
            K_LIKING,                                                // facteur sensibilite
            DETECTION_PAR_ACTE,                                      // facteur sensibilite
            AVEC_DESESCALADE,                                        // facteur extension
            cycles_condition_A, cycles_condition_B, cycles_condition_C,
            seed                                                     // graine
        ] to: fichier_resultats() format: "csv" rewrite: false header: false;
    }

    // =================================================================
    //  Arret automatique en interface
    // =================================================================
    //  Evite d'avoir a surveiller le compteur de cycles pendant un test :
    //  la simulation se met en pause exactement a DUREE_SIMU.
    reflex arret_interface when: PAUSE_FIN and cycle >= DUREE_SIMU {
        write "[VEP] duree atteinte (" + DUREE_SIMU + " cycles) -- pause. "
            + "Journal ecrit dans " + fichier_journal();
        do pause;
    }

    // =================================================================
    //  Journal detaille (experiences GUI)
    // =================================================================
    reflex journal when: LOG_DETAILLE and (cycle mod 10 = 0) {
        if cycle = 0 {
            //  L'en-tete est ecrit comme une LIGNE CSV et non en `format: "text"` :
            //  ce dernier n'ajoute pas de saut de ligne et collait l'en-tete a la
            //  premiere ligne de donnees (`...,cond_C0,200,0,...`).
            save [
                "cycle", "scenario", "mode", "pacifiques", "violents", "retraite", "arrestations",
                "indues", "objets_detruits", "coups",
                "EmN_moy", "EmN_max", "nb_EmN_sup_Tr", "peur_moy", "tristesse_moy",
                "colere_moy", "soulagement_moy",
                "L_moy", "L_min", "fL_moy", "risque_moy", "nb_eligibles_violence",
                "energie_moy",
                "sigma_moy", "sigma_max", "gamma_moy", "gamma_max",
                "alpha_moy", "alpha_max", "theta_moy",
                "nb_pol_agressifs", "nb_equipes_intervention", "nb_unites",
                "nb_pol_dispo", "cond_A", "cond_B", "cond_C"
            ] to: fichier_journal() format: "csv" rewrite: true header: false;
        }
        list<manifestant> M <- list<manifestant>(manifestant);
        list<policier>    P <- list<policier>(policier);
        save [
            cycle,
            scenario,
            (MODE_BEN ? "BEN" : "base"),
            (M count (each.etat_label = "pacifique")),
            nb_violents, nb_retraite, nb_arrestations, nb_arrestations_indues,
            nb_objets_detruits, nb_coups_portes,
            (empty(M) ? 0.0 : mean(M collect ((each.int_peur + each.int_tristesse) / 2.0))),
            (empty(M) ? 0.0 : max(M collect ((each.int_peur + each.int_tristesse) / 2.0))),
            (M count (((each.int_peur + each.int_tristesse) / 2.0) > Tr)),
            (empty(M) ? 0.0 : mean(M collect each.int_peur)),
            (empty(M) ? 0.0 : mean(M collect each.int_tristesse)),
            (empty(M) ? 0.0 : mean(M collect each.int_colere)),
            (empty(M) ? 0.0 : mean(M collect each.int_soulagement)),
            (empty(M) ? 0.0 : mean(M collect each.Lt_police)),
            (empty(M) ? 0.0 : min(M collect each.Lt_police)),
            (empty(M) ? 0.0 : mean(M collect ((each.Lt_police < 0.0)
                                ? (1.0 - MAX_INFLUENCE_L * abs(each.Lt_police)) : 1.0))),
            (empty(M) ? 0.0 : mean(M collect (each.grievance - each.risk_aversion))),
            (M count (each.grievance > (Tv * ((each.Lt_police < 0.0)
                        ? (1.0 - MAX_INFLUENCE_L * abs(each.Lt_police)) : 1.0)))),
            (empty(M) ? 0.0 : mean(M collect each.energie)),
            (empty(P) ? 0.0 : mean(P collect each.sigma)),
            (empty(P) ? 0.0 : max(P collect each.sigma)),
            (empty(P) ? 0.0 : mean(P collect each.gamma)),
            (empty(P) ? 0.0 : max(P collect each.gamma)),
            (empty(P) ? 0.0 : mean(P collect each.alpha_courant)),
            (empty(P) ? 0.0 : max(P collect each.alpha_courant)),
            (empty(P) ? 0.0 : mean(P collect each.theta_p)),
            (P count (each.alpha_courant >= each.theta_p)),
            (equipe count (each.en_intervention)),
            length(unite_arrestation),
            (P count (each.unite_courante = nil and each.pret_a_intervenir)),
            cycles_condition_A, cycles_condition_B, cycles_condition_C
        ] to: fichier_journal() format: "csv" rewrite: false header: false;
    }
}

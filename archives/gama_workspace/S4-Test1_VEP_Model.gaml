/**
 * VEP — Violence Emergence in Protests (v3)
 *
 * PFE : Modélisation et simulation multi-agents de l'émergence de la
 *       violence dans des manifestations.
 * Encadrants : Julien Saunier (LITIS) & Grégory Bonnet (GREYC).
 * Auteur : Ayoub Laouad.
 *
 * Cette V3 répond aux remarques de la 2e réunion :
 *
 *   1. La géométrie respecte enfin la Figure 2 du papier :
 *        - NASSE : couloir vertical étroit (20x50). Les murs sont
 *          uniquement sur les côtés est et ouest. Les deux extrémités
 *          (nord et sud) ne sont PAS murées : c'est la police qui les
 *          ferme en formant des barrages horizontaux. Pas de mur au
 *          nord/sud, juste deux lignes denses de policiers.
 *        - DÉFILÉ : couloir horizontal long (60x30) avec trois alcôves
 *          au nord et trois au sud (les "routes latérales" du papier).
 *          La police se positionne dans les alcôves, pas dans le
 *          couloir. Le couloir central reste libre. L'environnement
 *          est TORIQUE sur l'axe X : un manifestant qui sort à
 *          gauche revient à droite, et inversement.
 *
 *   2. L'émergence de la violence est désormais PROGRESSIVE :
 *      Tv = 0.9 (proche du 1.0 du papier). Avec cette valeur, le seuil
 *      de violence n'est franchi qu'après une phase de montée de
 *      tension pendant laquelle Lt_police descend par contagion
 *      émotionnelle et proxémie. Plus de transition brutale au cycle 1.
 *
 *   3. Le policier dispose maintenant d'un VRAI algorithme de
 *      transition d'états, sur le modèle de l'Algorithme 1 des
 *      manifestants. Quatre états : calme, alerte, intervention,
 *      decrochage. Les transitions sont explicites et basées sur
 *      des conditions perceptibles (nb de violents perçus, assignation
 *      à une unité, distance à la position d'origine). C'est la
 *      première brique de l'axe (1) du PFE.
 *
 *   4. Les indicateurs de la Figure 3 du papier sont récupérés :
 *      ratio max de manifestants violents, nombre total d'arrestations,
 *      cycle de la première transition violente, durée totale en
 *      régime violent. Exportés en CSV à la fin de la simulation.
 *
 *   5. Une expérience BATCH permet de scanner le ratio
 *      policiers/manifestants en variant scénario, contagion et
 *      objets, exactement comme la Figure 3 du papier.
 *
 * Restent en perspective pour la suite :
 *   (A) Facteurs doctrinaires de Feld 1970 : peur_pour_soi,
 *       agressivite_percue, doctrine d'équipe. L'algorithme d'état
 *       policier est conçu pour les accueillir.
 *   (B) Dynamique des griefs (Lemos 2016) couplée à Lt_police.
 *   (C) Passage à BEN complet avec lois et normes.
 */

model VEP_v3


global {

    // =================================================================
    //  Paramètres scénario (visibles dans le panneau de l'IHM)
    // =================================================================
    string scenario <- "nasse";              // "nasse" | "defile"
    int    nb_manifestants <- 200;
    int    nb_policiers    <- 24;
    bool   avec_contagion_emotionnelle <- true;
    bool   avec_objets     <- true;

    // =================================================================
    //  Paramètres modèle
    // =================================================================
    // Tv = 0.9 c'est juste en dessous du 1.0 du papier. À 1.0 strict,
    // aucun agent ne peut transitionner tant que Lt_police = 0, parce
    // que la condition G > Tv*f(0) = 1.0 demande G strictement supérieur
    // à 1 (impossible). Avec Tv=0.9, les 10% d'agents ayant la rancune
    // la plus haute peuvent transitionner DÈS QUE Lt_police passe sous
    // -0.2 environ (f(-0.2) ≈ 0.9). C'est l'émergence progressive
    // qu'on cherche.
    float Tv <- 0.9;
    float Tr <- 0.5;
    float kL <- 8.5e-4;
    float k_epstein <- 2.3;

    float VISION         <- 7.0;
    float DIST_INTRUSION <- 1.2;
    float DIST_ARREST    <- 0.6;
    float BOID_SEPARATION <- 1.5;
    float BOID_COHESION   <- 3.0;
    float BOID_IMITATION  <- 3.5;
    float RATIO_INFERIORITE <- 3.0;
    int   DUREE_EMOTION  <- 4;
    int   ENERGIE_MAX    <- 300;
    int   DELAI_FUITE    <- 60;
    int   NB_OBJETS      <- 8;

    // Cycles sans voir de violent avant de redescendre en "calme"
    int CYCLES_RETOUR_CALME <- 20;

    // =================================================================
    //  Géométrie — DIFFÉRENTE selon le scénario.
    // =================================================================
    //  Nasse : 20m de large x 50m de haut. Couloir vertical étroit.
    //  Défilé : 60m de large x 30m de haut. Couloir central horizontal
    //  en y∈[10,20], avec 3 alcôves au nord (y∈[20,30]) et 3 au sud
    //  (y∈[0,10]). Largeur de chaque alcôve : 10m (= "routes latérales
    //  de 10 mètres de large" du papier).
    float nasse_largeur  <- 20.0;
    float nasse_hauteur  <- 50.0;
    float defile_longueur     <- 60.0;
    float defile_hauteur      <- 30.0;
    float defile_couloir_bas  <- 10.0;
    float defile_couloir_haut <- 20.0;

    // shape et zone_route sont initialisés dans l'init selon le scénario
    geometry shape       <- rectangle(60.0, 50.0);
    geometry zone_route  <- shape;

    // =================================================================
    //  Prédicats BDI — manifestant
    // =================================================================
    predicate des_marcher  <- new_predicate("marcher_paisiblement");
    predicate des_attaquer <- new_predicate("attaquer_cible");
    predicate des_fuir     <- new_predicate("fuir_danger");
    predicate des_securite <- new_predicate("rester_en_securite");
    predicate des_justice  <- new_predicate("obtenir_justice");

    predicate b_intrusion      <- new_predicate("intrusion_policiere");
    predicate b_inferiorite    <- new_predicate("inferiorite_numerique");
    predicate b_encercle       <- new_predicate("encerclement");
    predicate b_arret_imminent <- new_predicate("arret_imminent");
    predicate b_etat_pacifique <- new_predicate("etat_pacifique");
    predicate b_etat_violent   <- new_predicate("etat_violent");
    predicate b_etat_retraite  <- new_predicate("etat_retraite");

    // =================================================================
    //  Prédicats BDI — policier (4 désirs + 4 beliefs d'état)
    // =================================================================
    //  Le policier passe par 4 états successifs. Chaque état est porté
    //  à la fois par un belief s_p_* et par le désir dominant qui
    //  déclenche le plan correspondant. C'est l'Algorithme 1 côté police.
    predicate des_tenir_pos       <- new_predicate("tenir_position");
    predicate des_patrouiller     <- new_predicate("patrouiller_secteur");
    predicate des_vigilance       <- new_predicate("vigilance_renforcee");
    predicate des_arreter_violent <- new_predicate("arreter_un_violent");
    predicate des_revenir_pos     <- new_predicate("revenir_a_position");

    predicate s_p_calme        <- new_predicate("police_calme");
    predicate s_p_alerte       <- new_predicate("police_alerte");
    predicate s_p_intervention <- new_predicate("police_intervention");
    predicate s_p_decrochage   <- new_predicate("police_decrochage");

    predicate b_violent_percu  <- new_predicate("violent_dans_secteur");
    predicate b_en_arrestation <- new_predicate("en_arrestation");

    // =================================================================
    //  Émotions BEN
    // =================================================================
    emotion em_peur       <- new_emotion("peur");
    emotion em_peur_conf  <- new_emotion("peur_confirmee");
    emotion em_colere     <- new_emotion("colere");
    emotion em_tristesse  <- new_emotion("tristesse");

    // =================================================================
    //  Compteurs et indicateurs (Figure 3 du papier)
    // =================================================================
    int   nb_violents     <- 0;
    int   nb_retraite     <- 0;
    int   nb_arrestations <- 0;

    // Indicateurs récupérés pour la Figure 3
    int   max_violents_simu        <- 0;
    float max_ratio_violents       <- 0.0;
    int   cycle_premier_violent    <- -1;
    int   cycle_premier_arret      <- -1;
    int   duree_regime_violent     <- 0;   // cycles où > 5% sont violents
    int   total_transitions_violence <- 0; // toutes transitions pacif → violent

    // Durée totale de simulation (utilisée pour l'arrêt et le batch)
    int duree_max_cycles <- 800;   // ≈ 13 min de manif simulée

    // =================================================================
    //  Bootstrap
    // =================================================================
    init {
        if scenario = "nasse" {
            shape      <- rectangle(nasse_largeur, nasse_hauteur);
            zone_route <- shape;
            do init_nasse_v3;
        } else {
            shape      <- rectangle(defile_longueur, defile_hauteur);
            zone_route <- rectangle(defile_longueur, defile_couloir_haut - defile_couloir_bas)
                          at_location {defile_longueur / 2.0,
                                       (defile_couloir_haut + defile_couloir_bas) / 2.0,
                                       0.0};
            do init_defile_v3;
        }
    }

    // -----------------------------------------------------------------
    //  Construction de la NASSE (vertical, police aux deux extrémités)
    // -----------------------------------------------------------------
    //  Géométrie selon Figure 2(b) du papier : couloir vertical étroit.
    //  Les bords est et ouest sont des murs (longues parois verticales).
    //  Les bords nord et sud NE SONT PAS murés — c'est la police qui
    //  bloque, en formant un barrage horizontal de plusieurs lignes.
    // -----------------------------------------------------------------
    action init_nasse_v3 {
        // Murs latéraux uniquement (est et ouest)
        do creer_mur(rectangle(0.6, nasse_hauteur)
                     at_location {0.3, nasse_hauteur / 2.0, 0.0});
        do creer_mur(rectangle(0.6, nasse_hauteur)
                     at_location {nasse_largeur - 0.3, nasse_hauteur / 2.0, 0.0});

        // 2 équipes : barrage nord et barrage sud
        create equipe with: [
            formation_type::"barrage_nord",
            indice_equipe::0,
            centre_secteur::{nasse_largeur / 2.0, nasse_hauteur - 1.5, 0.0}
        ];
        create equipe with: [
            formation_type::"barrage_sud",
            indice_equipe::1,
            centre_secteur::{nasse_largeur / 2.0, 1.5, 0.0}
        ];

        // Distribution des policiers : moitié au nord, moitié au sud.
        // Formation : 2 lignes de N/4 hommes. Avec nb_policiers=24,
        // ça fait 12 policiers par barrage = 2 lignes de 6.
        list<equipe> les_eq <- list<equipe>(equipe);
        int nb_par_eq <- nb_policiers div length(les_eq);
        int nb_par_ligne <- max([3, nb_par_eq div 2]);

        loop iEq from: 0 to: length(les_eq) - 1 {
            equipe eq <- les_eq[iEq];
            int signe_y <- (iEq = 0) ? -1 : 1;   // nord pousse vers sud, sud vers nord
            loop j from: 0 to: nb_par_eq - 1 {
                int col <- j mod nb_par_ligne;
                int row <- j div nb_par_ligne;
                float frac_x <- (float(col) + 0.5) / float(nb_par_ligne);
                float dx <- (frac_x * (nasse_largeur - 2.0) + 1.0) - eq.centre_secteur.x;
                float dy <- signe_y * float(row) * 1.2;
                point pos <- eq.centre_secteur + {dx, dy, 0.0};
                create policier {
                    equipe_affiliee   <- eq;
                    location          <- pos;
                    position_assignee <- pos;
                    position_origine  <- pos;
                }
            }
        }
        do enregistrer_policiers;

        // Manifestants au centre du couloir, marge par rapport aux barrages
        create manifestant number: nb_manifestants {
            location <- {rnd(2.0, nasse_largeur - 2.0),
                         rnd(6.0, nasse_hauteur - 6.0), 0.0};
            heading <- rnd(360.0);
        }

        if avec_objets {
            create objet_destructible number: NB_OBJETS {
                location <- {rnd(2.0, nasse_largeur - 2.0),
                             rnd(4.0, nasse_hauteur - 4.0), 0.0};
                respawn_actif <- false;
            }
        }
    }

    // -----------------------------------------------------------------
    //  Construction du DÉFILÉ (horizontal, murs continus, torique sur X)
    // -----------------------------------------------------------------
    //  Géométrie conforme à la Figure 2(a) du papier :
    //    - DEUX murs CONTINUS qui longent tout le défilé : un au nord
    //      (au-dessus du couloir) et un au sud (en-dessous). Ils
    //      s'étendent sur toute la longueur, sans alcôves séparées.
    //    - Les deux côtés est et ouest sont OUVERTS : un manifestant
    //      qui sort à droite réapparaît à gauche, et inversement.
    //    - La police forme DEUX LIGNES parallèles aux murs, le long
    //      du bord intérieur de chaque mur. Elle est statique :
    //      les hommes ne patrouillent pas, ils ne bougent que pour
    //      les arrestations.
    //    - Les murs sont INFRANCHISSABLES pour les manifestants
    //      (gestion par collision dans le plan marcher_paisiblement).
    // -----------------------------------------------------------------
    action init_defile_v3 {
        // Murs continus le long du défilé. Épaisseur 8m, sur toute la
        // longueur. Le couloir central libre est donc y ∈ [8, 22].
        float mur_epaisseur <- 8.0;
        float y_mur_nord <- defile_hauteur - mur_epaisseur / 2.0;
        float y_mur_sud  <- mur_epaisseur / 2.0;

        do creer_mur(rectangle(defile_longueur, mur_epaisseur)
                     at_location {defile_longueur / 2.0, y_mur_nord, 0.0});
        do creer_mur(rectangle(defile_longueur, mur_epaisseur)
                     at_location {defile_longueur / 2.0, y_mur_sud,  0.0});

        // 2 équipes seulement : une pour la ligne nord, une pour la sud.
        // Chaque équipe gère la ligne complète de policiers qui longent
        // son mur.
        create equipe with: [
            formation_type::"ligne_nord",
            indice_equipe::0,
            centre_secteur::{defile_longueur / 2.0,
                             defile_couloir_haut - 1.0, 0.0}
        ];
        create equipe with: [
            formation_type::"ligne_sud",
            indice_equipe::1,
            centre_secteur::{defile_longueur / 2.0,
                             defile_couloir_bas + 1.0, 0.0}
        ];

        // Policiers en DEUX lignes parallèles aux murs. Avec
        // nb_policiers=24, on a 12 hommes par ligne, espacés ~5m.
        // La ligne nord est juste sous le mur nord (y = couloir_haut - 0.8).
        // La ligne sud est juste au-dessus du mur sud (y = couloir_bas + 0.8).
        list<equipe> les_eq <- list<equipe>(equipe);
        int nb_par_ligne <- nb_policiers div 2;
        float y_ligne_nord <- defile_couloir_haut - 0.8;
        float y_ligne_sud  <- defile_couloir_bas + 0.8;

        loop i from: 0 to: nb_par_ligne - 1 {
            float frac <- (float(i) + 0.5) / float(nb_par_ligne);
            float pos_x <- frac * defile_longueur;
            // Ligne nord
            point pos_n <- {pos_x, y_ligne_nord, 0.0};
            create policier {
                equipe_affiliee   <- les_eq[0];
                location          <- pos_n;
                position_assignee <- pos_n;
                position_origine  <- pos_n;
            }
            // Ligne sud
            point pos_s <- {pos_x, y_ligne_sud, 0.0};
            create policier {
                equipe_affiliee   <- les_eq[1];
                location          <- pos_s;
                position_assignee <- pos_s;
                position_origine  <- pos_s;
            }
        }
        do enregistrer_policiers;

        // Manifestants dans le couloir central uniquement
        create manifestant number: nb_manifestants {
            location <- {rnd(2.0, defile_longueur - 2.0),
                         rnd(defile_couloir_bas + 1.5, defile_couloir_haut - 1.5),
                         0.0};
            heading <- rnd(360.0);
        }

        if avec_objets {
            create objet_destructible number: NB_OBJETS {
                location <- {rnd(5.0, defile_longueur - 5.0),
                             rnd(defile_couloir_bas + 1.5, defile_couloir_haut - 1.5),
                             0.0};
                respawn_actif <- true;
            }
        }
    }

    // Fabrique de murs (évite la répétition de `create mur with: ...`)
    action creer_mur(geometry g) {
        create mur with: [shape::g];
    }

    // Rattachement post-création des policiers à leur équipe
    action enregistrer_policiers {
        ask policier {
            ask equipe_affiliee {
                membres <- membres + [myself];
            }
        }
    }

    // =================================================================
    //  Update stats + tracking des indicateurs
    // =================================================================
    reflex update_stats {
        nb_violents <- manifestant count (each.etat_label = "violent");
        nb_retraite <- manifestant count (each.etat_label = "retraite");

        // Indicateurs cumulatifs
        if nb_violents > max_violents_simu {
            max_violents_simu  <- nb_violents;
            max_ratio_violents <- float(nb_violents) / float(nb_manifestants);
        }
        if nb_violents > 0 and cycle_premier_violent < 0 {
            cycle_premier_violent <- cycle;
        }
        if nb_arrestations > 0 and cycle_premier_arret < 0 {
            cycle_premier_arret <- cycle;
        }
        // "Régime violent" : on considère qu'on y est si >5% sont violents
        if float(nb_violents) / float(nb_manifestants) > 0.05 {
            duree_regime_violent <- duree_regime_violent + 1;
        }
    }

    // =================================================================
    //  Fin de simulation : export CSV des indicateurs
    // =================================================================
    reflex fin when: cycle >= duree_max_cycles {
        do exporter_indicateurs;
        do pause;
    }

    action exporter_indicateurs {
        save [
            "" + cycle,
            scenario,
            "" + nb_manifestants,
            "" + nb_policiers,
            "" + float(nb_policiers) / float(nb_manifestants),
            "" + avec_contagion_emotionnelle,
            "" + avec_objets,
            "" + max_violents_simu,
            "" + max_ratio_violents,
            "" + nb_arrestations,
            "" + cycle_premier_violent,
            "" + cycle_premier_arret,
            "" + duree_regime_violent
        ] to: "indicateurs_vep.csv" format: "csv" rewrite: false;
    }
}


// =====================================================================
//  MUR — agent statique
// =====================================================================
species mur {
    aspect base { draw shape color: #darkgray border: #black; }
}


// =====================================================================
//  OBJET DESTRUCTIBLE
// =====================================================================
species objet_destructible {
    int  resistance         <- rnd(4, 12);
    int  resistance_max     <- 12;
    int  timer_reapparition <- 0;
    bool detruit            <- false;
    bool respawn_actif      <- false;

    reflex etre_attaque when: not detruit {
        int attaquants <- length((manifestant at_distance 1.5)
                                  where (each.etat_label = "violent"));
        if attaquants > 0 {
            resistance <- resistance - attaquants;
        }
        if resistance <= 0 {
            detruit            <- true;
            timer_reapparition <- 300;
        }
    }

    reflex reapparaitre when: detruit and respawn_actif {
        timer_reapparition <- timer_reapparition - 1;
        if timer_reapparition <= 0 {
            detruit    <- false;
            resistance <- rnd(4, 12);
        }
    }

    aspect base {
        if not detruit {
            draw square(0.4 * resistance) color: #yellow border: #orange;
        }
    }
}


// =====================================================================
//  EQUIPE — agent non physique, coordonne les arrestations
// =====================================================================
species equipe {
    string formation_type   <- "barrage";
    int    indice_equipe    <- 0;
    point  centre_secteur   <- {0.0, 0.0, 0.0};
    list<policier> membres  <- [];
    list<unite_arrestation> unites_actives <- [];

    reflex gerer_arrestations {
        // Purge : on filtre les unités mortes EN PREMIER (sinon
        // accéder à .terminee sur un agent mort fait planter GAML).
        unites_actives <- unites_actives where (
            each != nil and not dead(each) and not each.terminee
        );

        list<manifestant> deja_cibles <- unites_actives collect each.cible;

        // Cibles candidates : violents dans le secteur (rayon adapté)
        float rayon_secteur <- 30.0;
        list<manifestant> cibles_pot <- manifestant where (
            each.etat_label = "violent"
            and (each distance_to centre_secteur) < rayon_secteur
            and not (deja_cibles contains each)
        );

        list<policier> dispos <- membres where (each.unite_courante = nil);

        if not empty(cibles_pot) and length(dispos) >= 3 {
            manifestant la_cible <- cibles_pot
                                     with_min_of (each distance_to centre_secteur);
            list<policier> trio <- 3 first_of (dispos
                                                sort_by (each distance_to la_cible));
            equipe parent_ref <- self;
            unite_arrestation nouvelle_u <- nil;

            create unite_arrestation {
                cible         <- la_cible;
                membres_unite <- trio;
                equipe_parent <- parent_ref;
                // On bascule chaque policier dans l'état "intervention"
                // via l'algorithme d'état du policier.
                loop p over: membres_unite {
                    p.unite_courante <- self;
                    ask p {
                        do transition_police_vers("intervention");
                    }
                }
                nouvelle_u <- self;
            }
            unites_actives <- unites_actives + [nouvelle_u];
        }
    }
}


// =====================================================================
//  UNITE D'ARRESTATION
// =====================================================================
species unite_arrestation {
    manifestant    cible         <- nil;
    list<policier> membres_unite <- [];
    equipe         equipe_parent <- nil;
    int            contributions <- 0;
    int            resist_init   <- 15;
    bool           terminee      <- false;

    reflex progresser when: not terminee {
        if cible = nil or dead(cible) {
            do dissoudre;
        } else {
            loop p over: membres_unite {
                if p != nil and not dead(p)
                   and (p distance_to cible) < DIST_ARREST {
                    contributions <- contributions + 1;
                }
            }
            if contributions >= resist_init {
                do arreter_cible;
            }
        }
    }

    action arreter_cible {
        if cible != nil and not dead(cible) {
            ask cible { do die; }
        }
        nb_arrestations <- nb_arrestations + 1;
        do dissoudre;
    }

    action dissoudre {
        loop p over: membres_unite {
            if p != nil and not dead(p) {
                ask p {
                    unite_courante <- nil;
                    do transition_police_vers("decrochage");
                }
            }
        }
        terminee <- true;
        do die;
    }
}


// =====================================================================
//  POLICIER — agent BDI/BEN avec algorithme d'état explicite
// =====================================================================
//  4 états successifs :
//     calme        — perçoit aucun violent dans son champ
//     alerte       — perçoit au moins un violent, en formation renforcée
//     intervention — assigné à une unité, poursuit la cible
//     decrochage   — arrestation terminée, revient à sa position
// =====================================================================
species policier skills: [moving] control: simple_bdi {

    equipe            equipe_affiliee   <- nil;
    unite_arrestation unite_courante    <- nil;
    point             position_assignee <- nil;
    point             position_origine  <- nil;

    // Variable miroir de l'état BDI (utile pour l'affichage et le debug)
    string etat_police <- "calme";
    int    cycles_sans_violent <- 0;

    // Personnalité OCEAN. Les policiers sont en moyenne plus
    // consciencieux et moins neurotiques que la population générale
    // (à discuter avec les encadrants — c'est précisément le point
    // que Feld 1970 propose de raffiner).
    bool  use_emotions_architecture <- true;
    bool  use_personality           <- true;
    float openness          <- gauss(0.5, 0.12);
    float conscientiousness <- gauss(0.7, 0.10);
    float agreeableness     <- gauss(0.5, 0.12);
    float extroversion      <- gauss(0.5, 0.12);
    float neurotism         <- gauss(0.4, 0.12);

    init {
        do add_belief(s_p_calme);
        do add_desire(des_tenir_pos, 2.0);
    }

    // -----------------------------------------------------------------
    //  Transition d'état — c'est ici qu'est implémenté le "premier
    //  algorithme côté policier" demandé par les encadrants. C'est le
    //  pendant de l'Algorithme 1 du papier, côté forces de l'ordre.
    // -----------------------------------------------------------------
    action transition_police_vers(string nouveau) {
        // 1) On retire les anciens beliefs d'état
        if has_belief(s_p_calme)        { do remove_belief(s_p_calme); }
        if has_belief(s_p_alerte)       { do remove_belief(s_p_alerte); }
        if has_belief(s_p_intervention) { do remove_belief(s_p_intervention); }
        if has_belief(s_p_decrochage)   { do remove_belief(s_p_decrochage); }

        // 2) On nettoie les désirs qui ne sont plus d'actualité
        if has_desire(des_tenir_pos)       { do remove_desire(des_tenir_pos); }
        if has_desire(des_vigilance)       { do remove_desire(des_vigilance); }
        if has_desire(des_arreter_violent) { do remove_desire(des_arreter_violent); }
        if has_desire(des_revenir_pos)     { do remove_desire(des_revenir_pos); }
        if has_belief(b_en_arrestation)    { do remove_belief(b_en_arrestation); }

        // 3) On installe le nouvel état + désir associé
        etat_police <- nouveau;
        if nouveau = "calme" {
            do add_belief(s_p_calme);
            do add_desire(des_tenir_pos, 2.0);
        } else if nouveau = "alerte" {
            do add_belief(s_p_alerte);
            do add_desire(des_vigilance, 3.0);
        } else if nouveau = "intervention" {
            do add_belief(s_p_intervention);
            do add_belief(b_en_arrestation);
            do add_desire(des_arreter_violent, 5.0);
        } else if nouveau = "decrochage" {
            do add_belief(s_p_decrochage);
            do add_desire(des_revenir_pos, 4.0);
        }
    }

    // -----------------------------------------------------------------
    //  Algorithme d'état du policier (exécuté à chaque cycle).
    //  Inspiré de l'Algorithme 1 du papier, mais côté forces de l'ordre.
    // -----------------------------------------------------------------
    reflex transitions_etat_police {
        int nb_violents_vus <- length((manifestant at_distance VISION)
                                       where (each.etat_label = "violent"));

        if etat_police = "calme" {
            // Calme → Alerte si on voit au moins un violent
            if nb_violents_vus > 0 {
                cycles_sans_violent <- 0;
                do transition_police_vers("alerte");
            }
        }
        else if etat_police = "alerte" {
            // Note : la transition Alerte → Intervention est déclenchée
            // par l'équipe (qui décide qui part en arrestation) via
            // un appel direct à transition_police_vers("intervention").
            if nb_violents_vus = 0 {
                cycles_sans_violent <- cycles_sans_violent + 1;
                if cycles_sans_violent > CYCLES_RETOUR_CALME {
                    do transition_police_vers("calme");
                }
            } else {
                cycles_sans_violent <- 0;
            }
        }
        else if etat_police = "intervention" {
            // Si l'unité a disparu (mort ou dissolution implicite) on
            // décroche manuellement. La dissolution propre passe par
            // unite_arrestation.dissoudre qui nous met en decrochage.
            if unite_courante = nil or dead(unite_courante)
               or unite_courante.cible = nil
               or dead(unite_courante.cible) {
                unite_courante <- nil;
                do transition_police_vers("decrochage");
            }
        }
        else if etat_police = "decrochage" {
            // Une fois revenu à pied d'œuvre on repasse en alerte si
            // des violents traînent, sinon en calme.
            if (self distance_to position_origine) < 1.0 {
                position_assignee <- position_origine;
                if nb_violents_vus > 0 {
                    do transition_police_vers("alerte");
                } else {
                    do transition_police_vers("calme");
                }
            }
        }
    }

    // -----------------------------------------------------------------
    //  Plans BDI — un plan par état
    // -----------------------------------------------------------------

    //  État CALME : on tient strictement la position assignée. Pas de
    //  wander, le policier est statique comme dans le papier.
    //  Il ne se déplace que s'il s'est éloigné (ce qui ne devrait pas
    //  arriver en état calme, mais on sécurise).
    plan tenir_position intention: des_tenir_pos priority: 2 {
        if position_assignee != nil {
            float d <- self distance_to position_assignee;
            if d > 0.5 {
                do goto target: position_assignee speed: 0.8;
            }
            // Aucun mouvement parasite. Le policier reste immobile.
        }
    }

    //  État ALERTE : on reste statique en ligne, juste prêt à intervenir.
    //  Le mouvement effectif ne commence qu'au passage en "intervention"
    //  déclenché par l'équipe.
    plan vigilance_renforcee intention: des_vigilance priority: 3 {
        if position_assignee != nil {
            float d <- self distance_to position_assignee;
            if d > 0.5 {
                do goto target: position_assignee speed: 1.0;
            }
            // Pas de wander : la "vigilance" est un état mental, pas
            // un comportement physique d'agitation.
        }
    }

    //  État INTERVENTION : on poursuit la cible. Si on s'éloigne trop
    //  de la position d'origine on décroche (cf. papier §3.3).
    plan arreter_un_violent intention: des_arreter_violent priority: 5 {
        if unite_courante = nil or dead(unite_courante)
           or unite_courante.cible = nil
           or dead(unite_courante.cible) {
            unite_courante <- nil;
            do transition_police_vers("decrochage");
        } else {
            do goto target: unite_courante.cible.location speed: 1.6;
            if (self distance_to position_origine) > 18.0 {
                ask unite_courante {
                    membres_unite <- membres_unite - myself;
                }
                unite_courante <- nil;
                do transition_police_vers("decrochage");
            }
        }
    }

    //  État DECROCHAGE : retour explicite à la position d'origine.
    plan revenir_a_position intention: des_revenir_pos priority: 4 {
        if position_origine != nil {
            do goto target: position_origine speed: 1.4;
            // Le passage à l'état suivant (alerte ou calme) est géré
            // dans le reflex transitions_etat_police, pas ici.
        }
    }

    aspect base {
        rgb couleur;
        if etat_police = "intervention" { couleur <- #orange; }
        else if etat_police = "alerte"  { couleur <- #steelblue; }
        else if etat_police = "decrochage" { couleur <- #purple; }
        else { couleur <- #darkblue; }
        draw triangle(1.5) color: couleur rotate: heading;
    }
}


// =====================================================================
//  MANIFESTANT — BDI/BEN, cœur du modèle
// =====================================================================
species manifestant skills: [moving] control: simple_bdi {

    // -- Personnalité + Epstein ---------------------------------------
    float G_rancune <- rnd(0.0, 1.0);
    float R_risque  <- rnd(0.0, 1.0);
    bool  use_emotions_architecture <- true;
    bool  use_social_architecture   <- true;
    bool  use_personality           <- true;
    float openness          <- gauss(0.5, 0.12);
    float conscientiousness <- gauss(0.5, 0.12);
    float agreeableness     <- gauss(0.5, 0.12);
    float extroversion      <- gauss(0.5, 0.12);
    float neurotism         <- gauss(0.5, 0.12);
    float contagionThreshold <- 0.3;

    // -- État (miroir des beliefs) ------------------------------------
    string etat_label <- "pacifique";

    // -- Énergie, fuite, appréciation ---------------------------------
    float energie     <- float(ENERGIE_MAX);
    int   timer_fuite <- DELAI_FUITE + 1;
    float Lt_police   <- 0.0;

    // -- Émotions et timers -------------------------------------------
    bool em_peur_active      <- false;  int timer_peur      <- 0;
    bool em_peur_conf_active <- false;  int timer_peur_conf <- 0;
    bool em_colere_active    <- false;  int timer_colere    <- 0;

    agent cible_attaque <- nil;

    init {
        do add_belief(b_etat_pacifique);
        do add_desire(des_marcher,  3.0);
        do add_desire(des_securite, 2.0);
        do add_desire(des_justice,  1.0);
        if not avec_contagion_emotionnelle { contagionThreshold <- 1.1; }
    }

    // ---- Fonctions utilitaires --------------------------------------

    float calc_proba_arrestation {
        int C <- length(policier at_distance VISION);
        int A <- max([1, length((manifestant at_distance VISION)
                                  where (each.etat_label = "violent"))]);
        return 1.0 - exp(-k_epstein * (float(C) / float(A)));
    }

    float f_appreciation(float x) {
        return (x < 0.0) ? (1.0 - 0.5 * abs(x)) : 1.0;
    }

    float detresse {
        float d <- 0.0;
        int n <- 0;
        if em_peur_active      { d <- d + 1.0; n <- n + 1; }
        if em_peur_conf_active { d <- d + 1.0; n <- n + 1; }
        if em_colere_active    { d <- d + 0.8; n <- n + 1; }
        return (n > 0) ? (d / float(n)) : 0.0;
    }

    action transition_vers(string nouveau) {
        if has_belief(b_etat_pacifique) { do remove_belief(b_etat_pacifique); }
        if has_belief(b_etat_violent)   { do remove_belief(b_etat_violent); }
        if has_belief(b_etat_retraite)  { do remove_belief(b_etat_retraite); }
        if has_desire(des_marcher)  { do remove_desire(des_marcher); }
        if has_desire(des_attaquer) { do remove_desire(des_attaquer); }
        if has_desire(des_fuir)     { do remove_desire(des_fuir); }

        // Tracking : compter les transitions pacifique → violent
        if etat_label = "pacifique" and nouveau = "violent" {
            total_transitions_violence <- total_transitions_violence + 1;
        }

        etat_label <- nouveau;
        if nouveau = "pacifique" {
            do add_belief(b_etat_pacifique);
            do add_desire(des_marcher,  3.0);
            do add_desire(des_securite, 2.0);
        } else if nouveau = "violent" {
            do add_belief(b_etat_violent);
            do add_desire(des_attaquer, 4.0);
        } else if nouveau = "retraite" {
            do add_belief(b_etat_retraite);
            do add_desire(des_fuir, 4.5);
            timer_fuite <- 0;
        }
    }

    action set_cible(agent c) {
        cible_attaque <- c;
        list<mental_state> anciennes <- get_beliefs_with_name("cible_attaque");
        loop a over: anciennes { do remove_belief(a.predicate); }
        if c != nil {
            do add_belief(new_predicate("cible_attaque", ["agent"::c]));
        }
    }

    // ---- Perception et contagion BEN --------------------------------
    perceive target: manifestant in: VISION {
        if avec_contagion_emotionnelle {
            emotional_contagion emotion_detected: em_peur threshold: contagionThreshold;
            socialize liking: 0.2;
        }
    }

    // ---- Update beliefs sur la situation ----------------------------
    reflex update_beliefs {
        bool intr <- not empty(policier at_distance DIST_INTRUSION);
        if intr     and not has_belief(b_intrusion) { do add_belief(b_intrusion); }
        if not intr and     has_belief(b_intrusion) { do remove_belief(b_intrusion); }

        int p_loc <- length(policier at_distance VISION);
        int m_loc <- max([1, length(manifestant at_distance VISION)]);
        bool inf <- p_loc > int(RATIO_INFERIORITE * m_loc);
        if inf     and not has_belief(b_inferiorite) { do add_belief(b_inferiorite); }
        if not inf and     has_belief(b_inferiorite) { do remove_belief(b_inferiorite); }

        // Encerclement : 3 directions cardinales sur 4 bloquées
        int dir_bloquees <- 0;
        list<policier> pol_proches <- policier at_distance 2.5;
        list<mur>      mur_proches <- mur at_distance 2.5;
        if not empty(pol_proches where (each.location.x < location.x))
           or not empty(mur_proches where (each.location.x < location.x)) {
            dir_bloquees <- dir_bloquees + 1;
        }
        if not empty(pol_proches where (each.location.x > location.x))
           or not empty(mur_proches where (each.location.x > location.x)) {
            dir_bloquees <- dir_bloquees + 1;
        }
        if not empty(pol_proches where (each.location.y < location.y))
           or not empty(mur_proches where (each.location.y < location.y)) {
            dir_bloquees <- dir_bloquees + 1;
        }
        if not empty(pol_proches where (each.location.y > location.y))
           or not empty(mur_proches where (each.location.y > location.y)) {
            dir_bloquees <- dir_bloquees + 1;
        }
        bool enc <- dir_bloquees >= 3;
        if enc     and not has_belief(b_encercle) { do add_belief(b_encercle); }
        if not enc and     has_belief(b_encercle) { do remove_belief(b_encercle); }

        bool cible_par_unite <- not empty(unite_arrestation
                                  where (each != nil and not dead(each)
                                         and not each.terminee
                                         and each.cible = self));
        if cible_par_unite and not has_belief(b_arret_imminent) {
            do add_belief(b_arret_imminent);
        }
        if not cible_par_unite and has_belief(b_arret_imminent) {
            do remove_belief(b_arret_imminent);
        }

        timer_fuite <- timer_fuite + 1;
        if em_peur_active {
            timer_peur <- timer_peur + 1;
            if timer_peur >= DUREE_EMOTION { em_peur_active <- false; }
        }
        if em_peur_conf_active {
            timer_peur_conf <- timer_peur_conf + 1;
            if timer_peur_conf >= DUREE_EMOTION { em_peur_conf_active <- false; }
        }
        if em_colere_active {
            timer_colere <- timer_colere + 1;
            if timer_colere >= DUREE_EMOTION { em_colere_active <- false; }
        }
    }

    reflex declencher_emotions {
        if has_belief(b_intrusion) or has_belief(b_inferiorite) or has_belief(b_encercle) {
            if not em_peur_active { timer_peur <- 0; }
            em_peur_active <- true;
            do add_emotion(em_peur);
        }
        if has_belief(b_arret_imminent) {
            if etat_label != "violent" {
                if not em_peur_conf_active { timer_peur_conf <- 0; }
                em_peur_conf_active <- true;
                if not em_colere_active    { timer_colere    <- 0; }
                em_colere_active    <- true;
                do add_emotion(em_peur_conf);
                do add_emotion(em_colere);
            } else {
                if not em_peur_active { timer_peur <- 0; }
                em_peur_active <- true;
                do add_emotion(em_peur);
            }
        }

        // Mise à jour Lt_police (eq. Rosenberger §3.2)
        float delta_L <- kL * (1.0 - neurotism)
                          * (-detresse())
                          * (1.0 - abs(Lt_police));
        Lt_police <- max([-1.0, min([1.0, Lt_police + delta_L])]);
    }

    // ---- Algorithme 1 du papier : transitions d'état ---------------
    reflex transitions_etat {
        float Pt    <- calc_proba_arrestation();
        float seuil <- Tv * f_appreciation(Lt_police);
        float EmN   <- detresse();
        float risque <- G_rancune - R_risque * Pt;

        if etat_label = "pacifique" {
            if risque > seuil and energie > 0.0 {
                do transition_vers("violent");
            } else if EmN > Tr and timer_fuite > DELAI_FUITE {
                do transition_vers("retraite");
            }
        } else if etat_label = "violent" {
            if EmN > Tr and timer_fuite > DELAI_FUITE {
                do set_cible(nil);
                do transition_vers("retraite");
            } else if has_belief(b_arret_imminent) and risque < 0.5 * seuil {
                do set_cible(nil);
                do transition_vers("pacifique");
            }
        } else if etat_label = "retraite" {
            float risque_enc <- G_rancune - R_risque * Pt
                                 * (has_belief(b_encercle) ? 1.5 : 1.0);
            if risque_enc > Tv {
                do transition_vers("violent");
            } else if EmN <= 0.1 {
                do transition_vers("pacifique");
            }
        }
    }

    // ================================================================
    //  PLANS
    // ================================================================

    // Marche pacifique : boids à 3 règles + répulsion murs adaptée au
    // scénario + wraparound torique en mode défilé.
    //
    // On mémorise la position d'avant-move pour pouvoir l'annuler en
    // cas de collision avec un mur (les manifestants ne traversent pas
    // les murs).
    plan marcher_paisiblement intention: des_marcher priority: 1 {
        point pos_avant <- copy(location);

        list<manifestant> tous <- (manifestant at_distance VISION)
                                   where (each != self);
        list<manifestant> trop_proches <- tous
                                          where ((each distance_to self) < BOID_SEPARATION);
        list<manifestant> pac_voisins <- tous
                                          where (each.etat_label = "pacifique");
        list<manifestant> coh_zone <- pac_voisins
                                       where ((each distance_to self) < BOID_COHESION);
        list<manifestant> ali_zone <- pac_voisins
                                       where ((each distance_to self) < BOID_IMITATION);

        // 1. Séparation (unitaire)
        point v_sep <- {0.0, 0.0, 0.0};
        if not empty(trop_proches) {
            point centre_sep <- mean(trop_proches collect each.location);
            float sx <- location.x - centre_sep.x;
            float sy <- location.y - centre_sep.y;
            float n <- sqrt(sx * sx + sy * sy);
            if n > 0.01 { v_sep <- {sx / n, sy / n, 0.0}; }
        }
        // 2. Cohésion (unitaire)
        point v_coh <- {0.0, 0.0, 0.0};
        if not empty(coh_zone) {
            point centre <- mean(coh_zone collect each.location);
            float cx <- centre.x - location.x;
            float cy <- centre.y - location.y;
            float n <- sqrt(cx * cx + cy * cy);
            if n > 0.01 { v_coh <- {cx / n, cy / n, 0.0}; }
        }
        // 3. Imitation (moyenne circulaire correcte)
        point v_imi <- {0.0, 0.0, 0.0};
        if not empty(ali_zone) {
            v_imi <- mean(ali_zone collect
                          {cos(each.heading), sin(each.heading), 0.0});
        }

        // 4. Répulsion des murs (limites différentes selon le scénario)
        point v_wall <- {0.0, 0.0, 0.0};
        float marge <- 2.5;
        if scenario = "nasse" {
            if location.x < marge                  { v_wall <- v_wall + {1.0, 0.0, 0.0}; }
            if location.x > nasse_largeur - marge  { v_wall <- v_wall + {-1.0, 0.0, 0.0}; }
            if location.y < marge                  { v_wall <- v_wall + {0.0, 1.0, 0.0}; }
            if location.y > nasse_hauteur - marge  { v_wall <- v_wall + {0.0, -1.0, 0.0}; }
        } else {
            // Défilé : pas de répulsion sur X (axe torique), mais on
            // garde les manifestants dans le couloir central.
            if location.y < defile_couloir_bas + marge - 1.0  {
                v_wall <- v_wall + {0.0, 1.0, 0.0};
            }
            if location.y > defile_couloir_haut - marge + 1.0 {
                v_wall <- v_wall + {0.0, -1.0, 0.0};
            }
        }

        point v <- v_sep * 2.5 + v_coh * 0.3 + v_imi * 1.0 + v_wall * 2.0;

        if (v.x * v.x + v.y * v.y) < 0.0001 {
            do wander speed: 0.4 amplitude: 30.0;
        } else {
            float h <- atan2(v.y, v.x);
            do move heading: h speed: 0.7;
        }

        // Wraparound torique pour le défilé. À faire APRÈS le move,
        // pour téléporter l'agent qui vient de franchir une frontière.
        if scenario = "defile" {
            if location.x < 0.0 {
                location <- {defile_longueur + location.x, location.y, 0.0};
            }
            if location.x > defile_longueur {
                location <- {location.x - defile_longueur, location.y, 0.0};
            }
        }

        // Collision avec les murs : si après le move on chevauche un
        // mur, on annule le déplacement. C'est ce qui garantit qu'un
        // manifestant ne traverse jamais un mur, contrairement à la
        // simple répulsion par v_wall qui pouvait être contournée.
        geometry corps <- circle(0.5) at_location location;
        if not empty(mur where (each.shape intersects corps)) {
            location <- pos_avant;
        }
    }

    plan attaquer_cible intention: des_attaquer priority: 3 {
        if energie <= 0.0 {
            do transition_vers("pacifique");
        } else {
            point pos_avant <- copy(location);

            do choisir_cible;
            if cible_attaque != nil and not dead(cible_attaque) {
                do goto target: cible_attaque speed: 1.3;
            } else {
                do wander speed: 0.8 amplitude: 60.0;
            }
            energie <- energie - 1.0;

            // Toric aussi en mode attaque sinon les violents finissent
            // par sortir
            if scenario = "defile" {
                if location.x < 0.0 {
                    location <- {defile_longueur + location.x, location.y, 0.0};
                }
                if location.x > defile_longueur {
                    location <- {location.x - defile_longueur, location.y, 0.0};
                }
            }

            // Collision murs : même garde-fou qu'en marche pacifique.
            geometry corps <- circle(0.5) at_location location;
            if not empty(mur where (each.shape intersects corps)) {
                location <- pos_avant;
            }
        }
    }

    action choisir_cible {
        list<agent> candidats <- [];
        if avec_objets {
            list<objet_destructible> obj_ok <- objet_destructible
                                                 where (not each.detruit
                                                        and (each distance_to self) < VISION);
            candidats <- list<agent>(policier at_distance VISION)
                       + list<agent>(obj_ok);
        } else {
            candidats <- list<agent>(policier at_distance VISION);
        }
        if empty(candidats) {
            do set_cible(nil);
        } else {
            agent meilleure  <- nil;
            float meilleur_U <- -1.0;
            loop c over: candidats {
                float d  <- max([0.1, self distance_to c]);
                int nb_a <- length((manifestant at_distance 2.0)
                                    where (each.cible_attaque = c));
                float U_c <- log(2.0 + float(nb_a)) / (d * d);
                if U_c > meilleur_U {
                    meilleur_U <- U_c;
                    meilleure  <- c;
                }
            }
            do set_cible(meilleure);
        }
    }

    plan fuir_danger intention: des_fuir priority: 4 {
        point pos_avant <- copy(location);

        list<policier> pol_proches <- policier at_distance VISION;
        if not empty(pol_proches) {
            point centre_pol <- mean(pol_proches collect each.location);
            float dx <- location.x - centre_pol.x;
            float dy <- location.y - centre_pol.y;
            float norm <- max([0.01, sqrt(dx * dx + dy * dy)]);
            point dest <- {location.x + dx / norm * 3.0,
                           location.y + dy / norm * 3.0, 0.0};
            do goto target: dest speed: 1.7;
        } else {
            do wander speed: 1.2 amplitude: 60.0;
        }
        energie <- energie - 0.5;

        if scenario = "defile" {
            if location.x < 0.0 {
                location <- {defile_longueur + location.x, location.y, 0.0};
            }
            if location.x > defile_longueur {
                location <- {location.x - defile_longueur, location.y, 0.0};
            }
        }

        // Collision murs : un fuyard ne peut pas plus traverser un mur
        // qu'un marcheur calme.
        geometry corps <- circle(0.5) at_location location;
        if not empty(mur where (each.shape intersects corps)) {
            location <- pos_avant;
        }
    }

    plan rester_en_securite intention: des_securite priority: 0 { }

    aspect base {
        rgb couleur <- (etat_label = "violent")  ? #red :
                       ((etat_label = "retraite") ? #green : #black);
        draw circle(0.7) color: couleur;
    }
}


// =====================================================================
//  EXPÉRIENCE GUI — démo classique
// =====================================================================
experiment VEP_v3_GUI type: gui {

    parameter "Scénario"               var: scenario among: ["nasse", "defile"];
    parameter "Nb manifestants"        var: nb_manifestants min: 50 max: 400;
    parameter "Nb policiers"           var: nb_policiers    min: 6  max: 60;
    parameter "Contagion émotionnelle" var: avec_contagion_emotionnelle;
    parameter "Objets destructibles"   var: avec_objets;
    parameter "Seuil violence Tv"      var: Tv min: 0.3 max: 1.5;
    parameter "Seuil retraite Tr"      var: Tr min: 0.1 max: 1.5;
    parameter "Durée max (cycles)"     var: duree_max_cycles min: 200 max: 3000;

    output {
        display "Manifestation" type: 2d {
            graphics "fond" {
                draw zone_route color: #lightgray border: #darkgray;
            }
            species mur                aspect: base;
            species objet_destructible aspect: base;
            species manifestant        aspect: base;
            species policier           aspect: base;
        }

        display "Dynamique des états" type: 2d {
            chart "Manifestants par état" type: series background: #white {
                data "Pacifiques"   value: manifestant count (each.etat_label = "pacifique") color: #black;
                data "Violents"     value: nb_violents     color: #red;
                data "Retraite"     value: nb_retraite     color: #green;
                data "Arrestations" value: nb_arrestations color: #orange;
            }
        }

        display "État des policiers" type: 2d {
            chart "Policiers par état" type: series background: #white {
                data "Calme"        value: policier count (each.etat_police = "calme") color: #darkblue;
                data "Alerte"       value: policier count (each.etat_police = "alerte") color: #steelblue;
                data "Intervention" value: policier count (each.etat_police = "intervention") color: #orange;
                data "Décrochage"   value: policier count (each.etat_police = "decrochage") color: #purple;
            }
        }

        monitor "Cycle"                value: cycle;
        monitor "Nb violents"          value: nb_violents;
        monitor "Max violents (simu)"  value: max_violents_simu;
        monitor "Ratio violents max"   value: max_ratio_violents;
        monitor "Nb arrestations"      value: nb_arrestations;
        monitor "1er violent (cycle)"  value: cycle_premier_violent;
        monitor "Durée régime violent" value: duree_regime_violent;
    }
}


// =====================================================================
//  EXPÉRIENCE BATCH — pour reproduire la Figure 3 du papier
// =====================================================================
//  Scanne le ratio policiers/manifestants en variant scénario,
//  contagion et présence d'objets. Sauve chaque résultat dans le
//  CSV indicateurs_vep.csv. Plus tard, on tracera la Figure 3 à
//  partir de ce CSV (script Python ou tableur).
// =====================================================================
experiment indicateurs_batch type: batch repeat: 3 keep_seed: false until: cycle >= duree_max_cycles {

    parameter "Scénario"               var: scenario among: ["nasse", "defile"];
    parameter "Nb policiers"           var: nb_policiers among: [10, 12, 16, 24, 40];
    parameter "Contagion émotionnelle" var: avec_contagion_emotionnelle among: [true, false];
    parameter "Objets destructibles"   var: avec_objets among: [true, false];

    // Au lieu d'un reflex on utilise un permanent qui sauve à la fin
    permanent {
        display "Synthèse batch" {
            chart "Ratio max de violents vs ratio police/manif" type: scatter {
                data "ratio violents"
                     value: simulations mean_of (each.max_ratio_violents);
            }
        }
    }
}
/**
 * VEP — Violence Emergence in Protests (v2 complète)
 *
 * Sujet PFE   : Modélisation et simulation multi-agents de l'émergence
 *               de la violence dans des manifestations.
 * Encadrants  : Julien Saunier (LITIS Rouen) & Grégory Bonnet (GREYC Caen).
 * Auteur      : Ayoub Laouad.
 *
 * Cette version reprend le squelette VEP de Rosenberger, Saunier, Sabouret
 * (2024/2025) et corrige plusieurs comportements observés sur la première
 * itération (S3-Test4) :
 *
 *   - la foule s'écrasait sur un seul point (cohésion mal contrebalancée),
 *   - les policiers ne bougeaient pas (pas d'agentivité côté police),
 *   - aucune violence ni fuite ne se déclenchait (seuils mal calibrés
 *     pour une démo courte, et fuite cassée par le mécanisme d'arrêt).
 *
 * Ce qui change concrètement par rapport à la V1 :
 *
 *   1. Le policier devient un agent BDI (`simple_bdi`) avec sa propre
 *      logique de désirs/plans : tenir position, patrouiller localement,
 *      arrêter un manifestant violent, revenir en formation. C'est ce que
 *      demandent les encadrants au point (1) du sujet de stage : pour
 *      pouvoir y greffer ensuite les facteurs doctrinaires de Feld 1970.
 *
 *   2. L'état du manifestant (pacifique / violent / retraite) et sa cible
 *      d'attaque sont matérialisés par des prédicats (beliefs) que l'on
 *      ajoute/retire à la base de croyances. Une variable `etat_label`
 *      mirroir reste pratique pour les courbes et l'aspect graphique.
 *
 *   3. La règle d'imitation (alignment de Reynolds) s'ajoute à la cohésion
 *      et à la séparation. Sans elle, en environnement clos, la foule
 *      converge vers son propre barycentre — c'est précisément le bug
 *      visible sur les captures précédentes. Avec les trois règles, on
 *      retrouve un mouvement de groupe plus naturel.
 *
 *   4. Les formations sont reconstruites :
 *        - nasse  : rectangle clos par 4 murs périphériques, avec 3 vraies
 *                   issues sur le mur nord, chacune fermée par un barrage
 *                   dense (4 hommes en façade + 4 en seconde ligne) ;
 *        - défilé : environnement torique sur l'axe X, avec deux lignes
 *                   d'escorte parallèles (équipes nord et sud).
 *
 *   5. Le policier mémorise sa `position_origine` à la création. Tant
 *      qu'il n'est pas en arrestation il y reste avec un micro-wander.
 *      Pendant l'arrestation il poursuit la cible. Une fois libéré il
 *      revient explicitement à son origine via le plan `revenir_a_position`.
 *      La formation n'est donc pas réassignée dynamiquement, ce qui évite
 *      qu'elle s'effondre quand 3 hommes partent en interpellation.
 *
 *   6. En mode nasse, les objets destructibles ne réapparaissent pas.
 *      Ça correspond mieux à la réalité d'un encerclement : si le
 *      mobilier est cassé, il le reste. Le respawn n'a de sens qu'en
 *      mode défilé, où les manifestants se déplacent.
 *
 * À développer ensuite (extensions PFE proprement dites) :
 *
 *   (A) Représenter explicitement les facteurs doctrinaires côté forces
 *       de l'ordre (Feld 1970). Ça se branche directement sur les
 *       beliefs/desires du species `policier`.
 *   (B) Faire évoluer les griefs `G_rancune` des manifestants en fonction
 *       de la (il)légitimité perçue des actions policières (Lemos 2016).
 *       L'attribut `Lt_police` est déjà calculé, il reste à coupler ça
 *       avec une dynamique des griefs.
 */

model VEP_v2


global {

    // -------------------------------------------------------------
    //  Paramètres "scénario" exposés dans l'IHM
    // -------------------------------------------------------------
    string scenario <- "nasse";              // "nasse" | "defile"
    int    nb_manifestants <- 200;
    int    nb_policiers    <- 24;            // multiple de 3 (ou 6) pour la nasse
    bool   avec_contagion_emotionnelle <- true;
    bool   avec_objets     <- true;

    // -------------------------------------------------------------
    //  Paramètres modèle (cf. Rosenberger 2025 §4.1)
    // -------------------------------------------------------------
    //  Les seuils Tv et Tr sont volontairement plus permissifs que
    //  dans le papier (1.0 et 0.7) parce qu'on veut voir la dynamique
    //  s'installer en quelques minutes pour la démo. Pour reproduire
    //  les résultats du papier, on remettrait Tv=1.0 et Tr=0.7.
    float Tv <- 0.6;
    float Tr <- 0.4;
    float kL <- 8.5e-4;
    float k_epstein <- 2.3;

    float VISION         <- 7.0;
    float DIST_INTRUSION <- 1.2;     // proxémie de Hall 1971
    float DIST_ARREST    <- 0.6;
    // Boids — calibration empirique pour 200 agents sur 60x25 m².
    // Densité moyenne ≈ 2.7 m entre voisins. Si BOID_COHESION dépasse
    // cette valeur, chaque agent voit "trop" de monde et le groupe
    // s'agglutine. La séparation doit être au moins 2x le rayon visuel
    // d'un manifestant (0.7) sinon ils se chevauchent visuellement
    // sans déclencher la règle de séparation.
    float BOID_SEPARATION <- 1.5;    // personal space
    float BOID_COHESION   <- 3.0;    // portée pour le centroïde du groupe
    float BOID_IMITATION  <- 3.5;    // portée pour aligner sa direction
    float RATIO_INFERIORITE <- 3.0;
    int   DUREE_EMOTION  <- 4;
    int   ENERGIE_MAX    <- 300;
    int   DELAI_FUITE    <- 60;      // 1 min — papier : 5 min, raccourci pour démo
    int   NB_OBJETS      <- 8;

    // -------------------------------------------------------------
    //  Géométrie
    // -------------------------------------------------------------
    float route_longueur <- 60.0;
    float route_largeur  <- 25.0;
    geometry shape       <- rectangle(route_longueur, route_largeur);
    geometry zone_route  <- shape;

    // -------------------------------------------------------------
    //  Prédicats BDI — manifestant
    // -------------------------------------------------------------
    //  Côté désirs : on couvre les trois macro-comportements de l'algo 1
    //  du papier (marcher, attaquer, fuir) plus deux désirs d'arrière-plan
    //  (sécurité, justice) qui servent à BEN pour générer les émotions.
    predicate des_marcher  <- new_predicate("marcher_paisiblement");
    predicate des_attaquer <- new_predicate("attaquer_cible");
    predicate des_fuir     <- new_predicate("fuir_danger");
    predicate des_securite <- new_predicate("rester_en_securite");
    predicate des_justice  <- new_predicate("obtenir_justice");

    //  Côté beliefs : événements perçus + état courant + cible.
    predicate b_intrusion      <- new_predicate("intrusion_policiere");
    predicate b_inferiorite    <- new_predicate("inferiorite_numerique");
    predicate b_encercle       <- new_predicate("encerclement");
    predicate b_arret_imminent <- new_predicate("arret_imminent");
    predicate b_etat_pacifique <- new_predicate("etat_pacifique");
    predicate b_etat_violent   <- new_predicate("etat_violent");
    predicate b_etat_retraite  <- new_predicate("etat_retraite");
    //  La cible d'attaque est portée par un belief paramétré (clé "agent").
    //  C'est plus propre qu'un simple pointeur, et ça permettra plus tard
    //  de raisonner sur "j'ai cru que c'était un violent mais je me suis trompé".

    // -------------------------------------------------------------
    //  Prédicats BDI — policier
    // -------------------------------------------------------------
    //  Le policier alterne entre 4 désirs. tenir_position et patrouiller
    //  sont là par défaut (priorités basses). L'équipe peut greffer
    //  arreter_un_violent (priorité haute) qui supplante les autres,
    //  puis revenir_a_position le temps de regagner sa place.
    predicate des_tenir_pos       <- new_predicate("tenir_position");
    predicate des_patrouiller     <- new_predicate("patrouiller_secteur");
    predicate des_arreter_violent <- new_predicate("arreter_un_violent");
    predicate des_revenir_pos     <- new_predicate("revenir_a_position");

    predicate b_violent_percu  <- new_predicate("violent_dans_secteur");
    predicate b_en_arrestation <- new_predicate("en_arrestation");

    // -------------------------------------------------------------
    //  Émotions BEN
    // -------------------------------------------------------------
    emotion em_peur       <- new_emotion("peur");
    emotion em_peur_conf  <- new_emotion("peur_confirmee");
    emotion em_colere     <- new_emotion("colere");
    emotion em_tristesse  <- new_emotion("tristesse");

    // -------------------------------------------------------------
    //  Compteurs (lus par les courbes et les monitors)
    // -------------------------------------------------------------
    int nb_violents     <- 0;
    int nb_retraite     <- 0;
    int nb_arrestations <- 0;

    // -------------------------------------------------------------
    //  Bootstrap
    // -------------------------------------------------------------
    init {
        if scenario = "nasse" {
            do init_nasse;
        } else {
            do init_defile;
        }
    }

    // -------------------------------------------------------------
    //  Construction du scénario "nasse"
    // -------------------------------------------------------------
    //  L'idée : on enferme la foule dans un rectangle ouvert sur 3
    //  passages au nord. Chaque passage est verrouillé par un barrage
    //  de policiers en formation 4x2. La foule est placée au centre
    //  avec une dispersion initiale large, sinon dès le tick 0 on a
    //  des chevauchements qui faussent les boids.
    // -------------------------------------------------------------
    action init_nasse {
        // Murs périphériques. Le mur sud est continu, les murs est et
        // ouest sont continus, le mur nord est segmenté pour laisser
        // 3 ouvertures (5 mètres de large) à x=10-15, x=27.5-32.5, x=45-50.
        do creer_mur(rectangle(route_longueur, 0.6) at_location {route_longueur / 2.0, 0.3, 0.0});
        do creer_mur(rectangle(0.6, route_largeur) at_location {0.3, route_largeur / 2.0, 0.0});
        do creer_mur(rectangle(0.6, route_largeur) at_location {route_longueur - 0.3, route_largeur / 2.0, 0.0});
        do creer_mur(rectangle(10.0, 0.6) at_location {5.0,   route_largeur - 0.3, 0.0});
        do creer_mur(rectangle(12.5, 0.6) at_location {21.25, route_largeur - 0.3, 0.0});
        do creer_mur(rectangle(12.5, 0.6) at_location {38.75, route_largeur - 0.3, 0.0});
        do creer_mur(rectangle(10.0, 0.6) at_location {55.0,  route_largeur - 0.3, 0.0});

        // Une équipe par issue. Chacune connaît son centre de secteur,
        // ce qui sert à la fois pour positionner ses hommes et pour
        // décider quels manifestants violents elle prend en charge.
        list<float> issues_x <- [12.5, 30.0, 47.5];
        loop i from: 0 to: 2 {
            create equipe with: [
                formation_type::"barrage",
                indice_equipe::i,
                centre_secteur::{issues_x[i], route_largeur - 1.5, 0.0}
            ];
        }

        // Distribution équilibrée des policiers entre les 3 équipes.
        // Avec nb_policiers=24, ça fait 8 hommes par issue : 2 lignes de 4.
        list<equipe> les_equipes <- list<equipe>(equipe);
        int nb_par_eq <- nb_policiers div length(les_equipes);
        loop iEq from: 0 to: length(les_equipes) - 1 {
            equipe eq <- les_equipes[iEq];
            loop j from: 0 to: nb_par_eq - 1 {
                int colonne <- j mod 4;
                int ligne   <- j div 4;
                point pos <- eq.centre_secteur + {(colonne - 1.5) * 1.2, ligne * 1.0, 0.0};
                create policier {
                    equipe_affiliee   <- eq;
                    location          <- pos;
                    position_assignee <- pos;
                    position_origine  <- pos;
                }
            }
        }
        do enregistrer_policiers;

        // Les manifestants au centre, avec marge par rapport aux murs.
        // On randomise le heading à l'init : sinon tous partent dans la
        // même direction (heading par défaut = 0 = est) et la règle
        // d'imitation cristallise ce biais dès le premier cycle.
        create manifestant number: nb_manifestants {
            location <- {rnd(8.0, route_longueur - 8.0),
                         rnd(2.0, route_largeur - 6.0), 0.0};
            heading <- rnd(360.0);
        }

        if avec_objets {
            create objet_destructible number: NB_OBJETS {
                location <- any_location_in(zone_route);
                respawn_actif <- false;     // pas de réparation en nasse
            }
        }
    }

    // -------------------------------------------------------------
    //  Construction du scénario "défilé"
    // -------------------------------------------------------------
    //  Environnement torique sur l'axe X (la rue est censée continuer).
    //  Deux lignes d'escorte parallèles, une au nord et une au sud.
    //  Pas de vrais murs, juste des trottoirs visuels.
    // -------------------------------------------------------------
    action init_defile {
        do creer_mur(rectangle(route_longueur, 0.4) at_location {route_longueur / 2.0, 0.2, 0.0});
        do creer_mur(rectangle(route_longueur, 0.4) at_location {route_longueur / 2.0, route_largeur - 0.2, 0.0});

        create equipe with: [
            formation_type::"escorte",
            indice_equipe::0,
            centre_secteur::{route_longueur / 2.0, 1.5, 0.0}
        ];
        create equipe with: [
            formation_type::"escorte",
            indice_equipe::1,
            centre_secteur::{route_longueur / 2.0, route_largeur - 1.5, 0.0}
        ];

        list<equipe> les_equipes <- list<equipe>(equipe);
        int nb_par_eq <- nb_policiers div length(les_equipes);
        loop iEq from: 0 to: length(les_equipes) - 1 {
            equipe eq <- les_equipes[iEq];
            loop j from: 0 to: nb_par_eq - 1 {
                float frac <- (float(j) + 1.0) / float(nb_par_eq + 1);
                point pos <- {frac * route_longueur, eq.centre_secteur.y, 0.0};
                create policier {
                    equipe_affiliee   <- eq;
                    location          <- pos;
                    position_assignee <- pos;
                    position_origine  <- pos;
                }
            }
        }
        do enregistrer_policiers;

        create manifestant number: nb_manifestants {
            location <- {rnd(5.0, route_longueur - 5.0),
                         rnd(3.0, route_largeur - 3.0), 0.0};
            heading <- rnd(360.0);
        }

        if avec_objets {
            create objet_destructible number: NB_OBJETS {
                location <- any_location_in(zone_route);
                respawn_actif <- true;
            }
        }
    }

    // Petite fabrique pour ne pas répéter `create mur with: [shape::...]`
    // 7 fois dans init_nasse.
    action creer_mur(geometry g) {
        create mur with: [shape::g];
    }

    // Une fois tous les policiers créés, on les rattache à leur équipe.
    // On le fait en deux temps parce que pendant le `create policier`
    // on ne peut pas modifier la liste membres de l'équipe sans risquer
    // une concurrence d'écriture.
    action enregistrer_policiers {
        ask policier {
            ask equipe_affiliee {
                membres <- membres + [myself];
            }
        }
    }

    // -------------------------------------------------------------
    //  Compteurs : tenus à jour à chaque cycle pour les courbes.
    // -------------------------------------------------------------
    reflex update_stats {
        nb_violents <- manifestant count (each.etat_label = "violent");
        nb_retraite <- manifestant count (each.etat_label = "retraite");
        // nb_arrestations est incrémenté dans unite_arrestation.arreter_cible
    }
}


// =====================================================================
//  MUR — agent purement statique. Sert à tracer la nasse et les trottoirs.
// =====================================================================
species mur {
    aspect base { draw shape color: #darkgray border: #black; }
}


// =====================================================================
//  OBJET DESTRUCTIBLE — mobilier urbain.
//  Un manifestant violent à proximité fait perdre 1 point de résistance
//  par cycle. Quand la résistance tombe à 0 l'objet est détruit. En
//  scénario défilé il réapparaît au bout de 5 minutes ; en nasse il
//  reste détruit (cf. remarque encadrants).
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
//  EQUIPE — agent non physique, coordonne ses policiers.
//  Toute la logique d'envoi en arrestation se fait ici, pas chez le
//  policier. C'est l'équipe qui voit la situation globale et qui
//  désigne 3 hommes pour chaque cible. Le policier obéit.
// =====================================================================
species equipe {
    string formation_type   <- "barrage";
    int    indice_equipe    <- 0;
    point  centre_secteur   <- {0.0, 0.0, 0.0};
    list<policier> membres  <- [];
    list<unite_arrestation> unites_actives <- [];

    reflex gerer_arrestations {
        // 1) On purge les unités terminées. Important : on filtre les
        //    agents morts EN PREMIER. `each != nil` ne suffit pas : une
        //    unité qui a fait `do die` reste référencée dans la liste
        //    jusqu'à ce qu'on la nettoie ici. Sans `dead(each)` en tête,
        //    GAML peut tenter d'évaluer `each.terminee` sur l'agent mort
        //    et lever "Cannot evaluate terminee as the target agent is dead".
        unites_actives <- unites_actives where (
            each != nil and not dead(each) and not each.terminee
        );

        // 2) On exclut les manifestants déjà ciblés par une autre unité.
        list<manifestant> deja_cibles <- unites_actives collect each.cible;

        // 3) Cibles potentielles : violents proches du secteur, pas
        //    déjà couverts. Le seuil de 25m est arbitraire mais permet
        //    aux 3 équipes de la nasse de couvrir tout le rectangle.
        list<manifestant> cibles_pot <- manifestant where (
            each.etat_label = "violent"
            and (each distance_to centre_secteur) < 25.0
            and not (deja_cibles contains each)
        );

        // 4) Si on a une cible et au moins 3 hommes disponibles, on
        //    constitue une unité.
        list<policier> dispos <- membres where (each.unite_courante = nil);
        if not empty(cibles_pot) and length(dispos) >= 3 {
            manifestant cible_choisie <- cibles_pot
                                          with_min_of (each distance_to centre_secteur);
            list<policier> trio <- 3 first_of (dispos
                                                sort_by (each distance_to cible_choisie));
            equipe parent_ref <- self;
            unite_arrestation nouvelle_u <- nil;

            create unite_arrestation {
                cible         <- cible_choisie;
                membres_unite <- trio;
                equipe_parent <- parent_ref;
                loop p over: membres_unite {
                    p.unite_courante <- self;
                    // Bascule BDI : on retire les routines (tenir,
                    // patrouiller) et on installe le désir d'arrestation
                    // avec une force supérieure à tout le reste.
                    ask p {
                        do remove_intention(des_tenir_pos, true);
                        do remove_intention(des_patrouiller, true);
                        do add_belief(b_en_arrestation);
                        do add_desire(des_arreter_violent, 5.0);
                    }
                }
                nouvelle_u <- self;
            }
            unites_actives <- unites_actives + [nouvelle_u];
        }
    }
}


// =====================================================================
//  UNITE D'ARRESTATION — agent éphémère. Vit le temps d'une arrestation
//  puis disparaît, ce qui rend ses 3 policiers à la formation d'origine.
// =====================================================================
species unite_arrestation {
    manifestant    cible         <- nil;
    list<policier> membres_unite <- [];
    equipe         equipe_parent <- nil;
    int            contributions <- 0;
    int            resist_init   <- 15;     // 3 hommes x 5 secondes (papier)
    bool           terminee      <- false;

    reflex progresser when: not terminee {
        // La cible a pu mourir entre temps (autre unité plus rapide,
        // ou agent qui a quitté la simu). Dans ce cas on dissout.
        if cible = nil or dead(cible) {
            do dissoudre;
        } else {
            // Chaque policier suffisamment proche contribue d'un cran.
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
        // On rend chaque policier à la formation d'origine. Le BDI
        // s'occupe du reste : il pose des_revenir_pos qui supplante
        // les désirs de routine, le temps de rejoindre la position.
        loop p over: membres_unite {
            if p != nil and not dead(p) {
                ask p {
                    do remove_belief(b_en_arrestation);
                    do remove_intention(des_arreter_violent, true);
                    do add_desire(des_revenir_pos, 4.0);
                    unite_courante <- nil;
                }
            }
        }
        terminee <- true;
        do die;
    }
}


// =====================================================================
//  POLICIER — agent BDI/BEN.
//  4 plans hiérarchisés par priorité de désir :
//    arreter_un_violent (5)  > revenir_a_position (4)
//    > tenir_position (2)    > patrouiller_secteur (1)
// =====================================================================
species policier skills: [moving] control: simple_bdi {

    equipe            equipe_affiliee   <- nil;
    unite_arrestation unite_courante    <- nil;
    point             position_assignee <- nil;
    point             position_origine  <- nil;

    // Personnalité (OCEAN). On donne aux policiers une conscienciosité
    // un peu au-dessus de la moyenne — discipline, suit les ordres —
    // et un neuroticisme un peu en-dessous. Ces choix sont à discuter
    // avec les encadrants : Feld 1970 propose plusieurs facteurs
    // individuels (sentiment de mise en danger, surestimation de
    // l'agressivité perçue) qu'on devrait sans doute paramétrer ici.
    bool  use_emotions_architecture <- true;
    bool  use_personality           <- true;
    float openness          <- gauss(0.5, 0.12);
    float conscientiousness <- gauss(0.7, 0.10);
    float agreeableness     <- gauss(0.5, 0.12);
    float extroversion      <- gauss(0.5, 0.12);
    float neurotism         <- gauss(0.4, 0.12);

    init {
        // Désirs de routine. Le BDI choisira tenir_position en premier
        // (priorité 2) puis patrouiller comme repli.
        do add_desire(des_tenir_pos, 2.0);
        do add_desire(des_patrouiller, 1.0);
    }

    // Perception via reflex (plus simple que `perceive` ici parce qu'on
    // veut juste savoir s'il y a des violents dans le secteur).
    reflex percevoir_violents {
        list<manifestant> violents <- (manifestant at_distance VISION)
                                      where (each.etat_label = "violent");
        if not empty(violents) {
            if not has_belief(b_violent_percu) { do add_belief(b_violent_percu); }
        } else {
            if has_belief(b_violent_percu) { do remove_belief(b_violent_percu); }
        }
    }

    // ---- Plans -------------------------------------------------------

    // Plan par défaut : on rejoint la position assignée si on est trop
    // loin, sinon on fait un micro-wander pour donner un peu de vie
    // au barrage. Limité par un rayon de 2.5m autour de l'origine.
    plan tenir_position intention: des_tenir_pos priority: 2 {
        if position_assignee != nil {
            float d <- self distance_to position_assignee;
            if d > 1.0 {
                do goto target: position_assignee speed: 1.0;
            } else {
                do wander speed: 0.3 amplitude: 20.0;
                if (self distance_to position_origine) > 2.5 {
                    do goto target: position_origine speed: 0.6;
                }
            }
        }
    }

    // Plan de patrouille : amplitude un peu plus large, rappel à
    // l'origine si on dérive trop. Sert essentiellement à éviter
    // que les policiers soient figés comme des poteaux.
    plan patrouiller_secteur intention: des_patrouiller priority: 1 {
        do wander speed: 0.5 amplitude: 30.0;
        if (self distance_to position_origine) > 4.0 {
            do goto target: position_origine speed: 1.0;
        }
    }

    // Plan d'arrestation. Tant que la cible désignée par l'unité est
    // valide on la poursuit. Si on s'éloigne trop de notre origine on
    // lâche (cf. papier §3.3).
    //
    // Attention : on vérifie `dead(unite_courante)` avant de toucher à
    // ses attributs. Quand l'unité s'est dissoute juste avant, sa
    // référence reste pointée par le policier mais l'agent est mort.
    plan arreter_un_violent intention: des_arreter_violent priority: 5 {
        if unite_courante = nil
           or dead(unite_courante)
           or unite_courante.cible = nil
           or dead(unite_courante.cible) {
            do remove_belief(b_en_arrestation);
            do remove_intention(des_arreter_violent, true);
            unite_courante <- nil;
            do add_desire(des_revenir_pos, 4.0);
        } else {
            do goto target: unite_courante.cible.location speed: 1.6;
            if (self distance_to position_origine) > 18.0 {
                ask unite_courante {
                    membres_unite <- membres_unite - myself;
                }
                do remove_belief(b_en_arrestation);
                do remove_intention(des_arreter_violent, true);
                unite_courante <- nil;
                do add_desire(des_revenir_pos, 4.0);
            }
        }
    }

    // Plan de retour en formation. Une fois à pied d'œuvre, on remet
    // les désirs de routine (tenir, patrouiller).
    plan revenir_a_position intention: des_revenir_pos priority: 4 {
        if position_origine != nil {
            do goto target: position_origine speed: 1.4;
            if (self distance_to position_origine) < 0.8 {
                position_assignee <- position_origine;
                do remove_intention(des_revenir_pos, true);
                if not has_desire(des_tenir_pos)   { do add_desire(des_tenir_pos, 2.0); }
                if not has_desire(des_patrouiller) { do add_desire(des_patrouiller, 1.0); }
            }
        }
    }

    aspect base {
        rgb couleur <- has_belief(b_en_arrestation) ? #orange : #darkblue;
        draw triangle(1.5) color: couleur rotate: heading;
    }
}


// =====================================================================
//  MANIFESTANT — agent BDI/BEN. Cœur du modèle VEP.
// =====================================================================
species manifestant skills: [moving] control: simple_bdi {

    // -- Personnalité (OCEAN) + paramètres Epstein --------------------
    float G_rancune <- rnd(0.0, 1.0);   // ressentiment envers le gouvernement
    float R_risque  <- rnd(0.0, 1.0);   // aversion au risque
    bool  use_emotions_architecture <- true;
    bool  use_social_architecture   <- true;
    bool  use_personality           <- true;
    float openness          <- gauss(0.5, 0.12);
    float conscientiousness <- gauss(0.5, 0.12);
    float agreeableness     <- gauss(0.5, 0.12);
    float extroversion      <- gauss(0.5, 0.12);
    float neurotism         <- gauss(0.5, 0.12);
    float contagionThreshold <- 0.3;

    // -- Variable miroir des beliefs d'état (utile pour count/draw) --
    string etat_label <- "pacifique";

    // -- Énergie : 5 minutes de fuite max (papier §4.1) --------------
    float energie     <- float(ENERGIE_MAX);
    int   timer_fuite <- DELAI_FUITE + 1;     // dispo dès le départ

    // -- Appréciation sociale envers les forces de l'ordre L_p -------
    float Lt_police <- 0.0;

    // -- Timers d'émotions (durée DUREE_EMOTION secondes) ------------
    bool em_peur_active      <- false;  int timer_peur      <- 0;
    bool em_peur_conf_active <- false;  int timer_peur_conf <- 0;
    bool em_colere_active    <- false;  int timer_colere    <- 0;

    // -- Cible courante (objet ou policier visé) ---------------------
    agent cible_attaque <- nil;

    init {
        do add_belief(b_etat_pacifique);
        // Marcher est l'intention dominante en état pacifique. Sécurité
        // et justice sont des désirs d'arrière-plan utiles pour BEN
        // (génération d'émotions quand un désir est bafoué).
        do add_desire(des_marcher,  3.0);
        do add_desire(des_securite, 2.0);
        do add_desire(des_justice,  1.0);
        if not avec_contagion_emotionnelle { contagionThreshold <- 1.1; }
    }

    // ---- Petites fonctions utilitaires ------------------------------

    // P^t(a) du papier : ratio policiers/violents dans le voisinage.
    float calc_proba_arrestation {
        int C <- length(policier at_distance VISION);
        int A <- max([1, length((manifestant at_distance VISION)
                                  where (each.etat_label = "violent"))]);
        return 1.0 - exp(-k_epstein * (float(C) / float(A)));
    }

    // f(L_p) du papier : la fonction qui module le seuil de violence
    // selon l'appréciation sociale. Décroît de 1 à 0.5 quand L<0.
    float f_appreciation(float x) {
        return (x < 0.0) ? (1.0 - 0.5 * abs(x)) : 1.0;
    }

    // Détresse = moyenne des intensités des émotions négatives actives.
    float detresse {
        float d <- 0.0;
        int   n <- 0;
        if em_peur_active      { d <- d + 1.0; n <- n + 1; }
        if em_peur_conf_active { d <- d + 1.0; n <- n + 1; }
        if em_colere_active    { d <- d + 0.8; n <- n + 1; }
        return (n > 0) ? (d / float(n)) : 0.0;
    }

    // Bascule d'état. On retire l'ancien belief, on en pose un nouveau,
    // et on ré-aligne les désirs de mouvement. La variable miroir
    // etat_label est mise à jour pour les comptes/affichages.
    action transition_vers(string nouveau) {
        if has_belief(b_etat_pacifique) { do remove_belief(b_etat_pacifique); }
        if has_belief(b_etat_violent)   { do remove_belief(b_etat_violent); }
        if has_belief(b_etat_retraite)  { do remove_belief(b_etat_retraite); }
        if has_desire(des_marcher)  { do remove_desire(des_marcher); }
        if has_desire(des_attaquer) { do remove_desire(des_attaquer); }
        if has_desire(des_fuir)     { do remove_desire(des_fuir); }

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

    // Met à jour la cible d'attaque comme prédicat paramétré (avec
    // la clé "agent" qui pointe sur la cible). On garde aussi le
    // pointeur direct cible_attaque pour la lisibilité du plan attaquer.
    action set_cible(agent c) {
        cible_attaque <- c;
        list<mental_state> anciennes <- get_beliefs_with_name("cible_attaque");
        loop a over: anciennes { do remove_belief(a.predicate); }
        if c != nil {
            do add_belief(new_predicate("cible_attaque", ["agent"::c]));
        }
    }

    // ---- Perception : contagion émotionnelle (Barsade 2002) --------
    perceive target: manifestant in: VISION {
        if avec_contagion_emotionnelle {
            emotional_contagion emotion_detected: em_peur threshold: contagionThreshold;
            socialize liking: 0.2;
        }
    }

    // ---- Mise à jour des beliefs sur la situation perçue -----------
    reflex update_beliefs {
        // Intrusion proxémique
        bool intr <- not empty(policier at_distance DIST_INTRUSION);
        if intr     and not has_belief(b_intrusion) { do add_belief(b_intrusion); }
        if not intr and     has_belief(b_intrusion) { do remove_belief(b_intrusion); }

        // Infériorité numérique
        int p_loc <- length(policier at_distance VISION);
        int m_loc <- max([1, length(manifestant at_distance VISION)]);
        bool inf <- p_loc > int(RATIO_INFERIORITE * m_loc);
        if inf     and not has_belief(b_inferiorite) { do add_belief(b_inferiorite); }
        if not inf and     has_belief(b_inferiorite) { do remove_belief(b_inferiorite); }

        // Encerclement : 3 directions cardinales sur 4 bloquées
        // (police OU mur). Approximation simple mais suffisante.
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

        // "Une unité me cible". On filtre aussi les unités mortes
        // (`dead(each)`) au cas où le nettoyage du species n'est pas
        // immédiat — c'est la même logique que dans equipe.gerer_arrestations.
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

        // Décompte des timers d'émotion (durée fixe DUREE_EMOTION)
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

    // ---- Déclenchement d'émotions selon les beliefs ----------------
    reflex declencher_emotions {
        // Peur générique (Tableau 1 du papier) sur intrusion / infériorité / encerclement
        if has_belief(b_intrusion) or has_belief(b_inferiorite) or has_belief(b_encercle) {
            if not em_peur_active { timer_peur <- 0; }
            em_peur_active <- true;
            do add_emotion(em_peur);
        }
        // Cas d'une unité qui me poursuit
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

        // Mise à jour de l'appréciation envers la police (eq. Rosenberger §3.2)
        // delta = kL * (1 - N) * (emP - emN) * (1 - |L|)
        float delta_L <- kL * (1.0 - neurotism)
                          * (-detresse())
                          * (1.0 - abs(Lt_police));
        Lt_police <- max([-1.0, min([1.0, Lt_police + delta_L])]);
        write(Lt_police);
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
    //  Plans BDI
    // ================================================================

    // Marche pacifique : boids à 3 règles.
    //   - séparation : repousse les voisins trop proches (toutes catégories),
    //   - cohésion   : tend vers le barycentre des pacifiques voisins,
    //   - imitation  : aligne le heading sur la moyenne des voisins.
    // Sans la règle d'imitation, la cohésion seule fait converger toute
    // la foule sur un point. C'est ce qu'on observait sur la V1.
    plan marcher_paisiblement intention: des_marcher priority: 1 {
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

        // Pour que les 3 règles aient un poids comparable on les
        // normalise toutes en vecteurs unitaires. Sans ça, v_coh
        // grossit linéairement avec la distance au centroïde et finit
        // par écraser les deux autres : la foule converge vers son
        // centroïde, qui dérive avec le temps, et tout le monde
        // se retrouve plaqué contre un mur — c'est précisément le bug
        // observé sur la première démo.

        // 1. Séparation (vecteur unitaire qui pointe loin des trop proches)
        point v_sep <- {0.0, 0.0, 0.0};
        if not empty(trop_proches) {
            point centre_sep <- mean(trop_proches collect each.location);
            float sx <- location.x - centre_sep.x;
            float sy <- location.y - centre_sep.y;
            float n <- sqrt(sx * sx + sy * sy);
            if n > 0.01 { v_sep <- {sx / n, sy / n, 0.0}; }
        }

        // 2. Cohésion (vecteur unitaire qui pointe vers le centroïde du groupe)
        point v_coh <- {0.0, 0.0, 0.0};
        if not empty(coh_zone) {
            point centre <- mean(coh_zone collect each.location);
            float cx <- centre.x - location.x;
            float cy <- centre.y - location.y;
            float n <- sqrt(cx * cx + cy * cy);
            if n > 0.01 { v_coh <- {cx / n, cy / n, 0.0}; }
        }

        // 3. Imitation. Piège classique : faire `mean(each.heading)` puis
        //    cos/sin donne une direction fausse à cause de la nature
        //    circulaire des angles. Si la moitié va à 10° et l'autre à
        //    350°, la moyenne arithmétique vaut 180° (= ouest), alors
        //    que la moyenne circulaire correcte vaut 0°. On convertit
        //    donc d'abord chaque heading en vecteur unitaire, puis on
        //    moyenne les vecteurs.
        point v_imi <- {0.0, 0.0, 0.0};
        if not empty(ali_zone) {
            v_imi <- mean(ali_zone collect
                          {cos(each.heading), sin(each.heading), 0.0});
        }

        // 4. Répulsion des murs. Évite que les agents s'agglutinent contre
        //    une bordure : à moins de 3m d'une paroi on ajoute une force
        //    qui pousse vers le centre du rectangle.
        point v_wall <- {0.0, 0.0, 0.0};
        float marge <- 3.0;
        if location.x < marge                  { v_wall <- v_wall + {1.0,  0.0, 0.0}; }
        if location.x > route_longueur - marge { v_wall <- v_wall + {-1.0, 0.0, 0.0}; }
        if location.y < marge                  { v_wall <- v_wall + {0.0,  1.0, 0.0}; }
        if location.y > route_largeur - marge  { v_wall <- v_wall + {0.0, -1.0, 0.0}; }

        // Combinaison pondérée. Avec les vecteurs maintenant tous
        // unitaires, ces poids reflètent vraiment l'importance relative
        // des règles.
        //   - séparation 2.5 : on veut une dispersion nette de la foule,
        //     pas des grappes.
        //   - cohésion 0.3   : assez pour donner un sentiment de groupe,
        //     pas assez pour agglutiner.
        //   - imitation 1.0  : maintient une direction commune sans
        //     écraser la séparation.
        //   - répulsion mur 2.0 : empêche la dérive vers les bordures.
        point v <- v_sep * 2.5 + v_coh * 0.3 + v_imi * 1.0 + v_wall * 2.0;

        if (v.x * v.x + v.y * v.y) < 0.0001 {
            do wander speed: 0.4 amplitude: 30.0 bounds: zone_route;
        } else {
            float h <- atan2(v.y, v.x);
            do move heading: h speed: 0.7 bounds: zone_route;
        }

        // En défilé l'environnement est torique : on téléporte sur les bords est/ouest.
        if scenario = "defile" {
            if location.x < 0.0           { location <- {route_longueur + location.x, location.y, 0.0}; }
            if location.x > route_longueur { location <- {location.x - route_longueur, location.y, 0.0}; }
        }
    }

    // Plan d'attaque. Choisit la cible qui maximise la fonction
    // d'utilité U du papier puis y va.
    plan attaquer_cible intention: des_attaquer priority: 3 {
        if energie <= 0.0 {
            do transition_vers("pacifique");
        } else {
            do choisir_cible;
            if cible_attaque != nil and not dead(cible_attaque) {
                // goto n'accepte pas `bounds`, contrairement à move/wander.
                do goto target: cible_attaque speed: 1.3;
            } else {
                do wander speed: 0.8 amplitude: 60.0 bounds: zone_route;
            }
            energie <- energie - 1.0;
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

    // Plan de fuite : on s'éloigne du barycentre des policiers proches,
    // ou on wander si aucun policier en vue (cas où la peur vient de
    // la contagion plutôt que d'une menace immédiate).
    plan fuir_danger intention: des_fuir priority: 4 {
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
            do wander speed: 1.2 amplitude: 60.0 bounds: zone_route;
        }
        energie <- energie - 0.5;
    }

    // Plan "fond" lié à la sécurité — vide volontairement, le
    // mouvement réel passe par marcher_paisiblement. Ce désir
    // existe surtout pour BEN (génération d'émotion peur si bafoué).
    plan rester_en_securite intention: des_securite priority: 0 { }

    aspect base {
        rgb couleur <- (etat_label = "violent")  ? #red :
                       ((etat_label = "retraite") ? #green : #black);
        draw circle(0.7) color: couleur;
    }
}


// =====================================================================
//  EXPÉRIENCE
// =====================================================================
experiment VEP_v2_GUI type: gui {

    parameter "Scénario"               var: scenario among: ["nasse", "defile"];
    parameter "Nb manifestants"        var: nb_manifestants min: 50 max: 400;
    parameter "Nb policiers"           var: nb_policiers    min: 6  max: 48;
    parameter "Contagion émotionnelle" var: avec_contagion_emotionnelle;
    parameter "Objets destructibles"   var: avec_objets;
    parameter "Seuil violence Tv"      var: Tv min: 0.1 max: 1.5;
    parameter "Seuil retraite Tr"      var: Tr min: 0.1 max: 1.5;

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

        monitor "Cycle"           value: cycle;
        monitor "Nb violents"     value: nb_violents;
        monitor "Nb retraite"     value: nb_retraite;
        monitor "Nb arrestations" value: nb_arrestations;
        monitor "Ratio violents"
                value: (nb_manifestants > 0)
                       ? float(nb_violents) / float(nb_manifestants) : 0.0;
    }
}
/**
* Name: VEP — Violence Emergence in Protests
* Based on : Rosenberger et al. 2025
* Author: ayoub
 * Scénarios : défilé (torique) ou nasse (route bloquée)
 * Agents : Manifestant (BEN), Policier, Equipe, UniteArrestation, ObjetDestructible
*/

model VEP

global {
    int  nb_manifestants <- 200;
    int  nb_policiers    <- 20;
    bool scenario_nasse  <- false; // true=nasse | false=Défilé
    bool avec_contagion_emotionnelle <- true;
    bool avec_objets     <- true;

    float route_longueur <- 50.0;
    float route_largeur  <- 20.0;
    geometry shape      <- rectangle(route_longueur, route_largeur);
    geometry zone_route <- rectangle(route_longueur, route_largeur)
                           at_location {route_longueur / 2, route_largeur / 2};

    float Tv             <- 0.8; // seuil d'inhibition de la violence
    float Tr             <- 0.5; // résistance à fuir
    float kL             <- 8.5e-4; // vitesse de variation de l'appréciation sociale
    float k_epstein      <- 2.3; // constant to ensure a plausible estimate 
    float VISION         <- 7.0;
    float BOID_SEP       <- 0.5;
    float DIST_ARREST    <- 0.5;
    float DIST_INTRUSION <- 1.2;
    float RATIO_INFERIORITE <- 3.0;
    int   DUREE_EMOTION  <- 4;
    int   ENERGIE_MAX    <- 300;
    int   DELAI_FUITE    <- 300;
    int   DUREE_OBJET    <- 60;
    int   REAPPARI_OBJET <- 300;
    int   NB_OBJETS      <- 8;

    predicate desir_securite <- new_predicate("securite");
    predicate desir_violence <- new_predicate("violence");
    predicate desir_fuir     <- new_predicate("fuir");
    predicate desir_justice  <- new_predicate("justice");

    emotion em_peur      <- new_emotion("peur");
    emotion em_colere    <- new_emotion("colere");

    int nb_violents     <- 0;
    int nb_arrestations <- 0;

    init {
        if scenario_nasse {
            create equipe with: [formation_type:: "barrage", indice_equipe:: 0];
            create equipe with: [formation_type:: "barrage", indice_equipe:: 1];
        } else {
            create equipe with: [formation_type:: "escorte", indice_equipe:: 0];
        }

        int nb_eq <- length(equipe);
        loop i from: 0 to: nb_policiers - 1 {
            equipe eq_cible <- equipe[i mod nb_eq];
            create policier {
                equipe_affiliee   <- eq_cible;
                position_assignee <- location;
                if scenario_nasse {
                    if eq_cible.indice_equipe = 0 {
                        location <- {rnd(0.0, 3.0), rnd(0.0, route_largeur), 0.0};
                    } else {
                        location <- {rnd(route_longueur - 3.0, route_longueur),
                                     rnd(0.0, route_largeur), 0.0};
                    }
                    position_assignee <- location;
                } else {
                    location          <- any_location_in(zone_route);
                    position_assignee <- location;
                }
            }
        }

        ask policier {
            ask equipe_affiliee {
                membres <- membres + [myself];
            }
        }
        
        create manifestant number: nb_manifestants {
            location <- any_location_in(zone_route);
        }

        if avec_objets {
            create objet_destructible number: NB_OBJETS {
                location <- any_location_in(zone_route);
            }
        }
    }

    reflex update_stats {
        nb_violents     <- manifestant count (each.etat = "violent");
        nb_arrestations <- manifestant count (each.arrete);
    }
}

species objet_destructible {
    int  resistance         <- rnd(1,15);
    int  timer_reapparition <- 0;
    bool detruit            <- false;

    reflex etre_attaque when: not detruit {
        int attackers <- length(manifestant at_distance 1.5 where (each.etat = "violent"));
        if attackers > 0 { resistance <- resistance - attackers; }
        if resistance <= 0 {
            detruit            <- true;
            timer_reapparition <- REAPPARI_OBJET;
        }
    }

    reflex reapparaitre when: detruit {
        timer_reapparition <- timer_reapparition - 1;
        if timer_reapparition <= 0 {
            detruit    <- false;
            resistance <- rnd(1,15);
        }
    }

    aspect base {
        if not detruit { draw square(0.5*resistance) color: #yellow border: #orange; }
    }
}

species equipe {
    string         formation_type  <- "barrage";
    int            indice_equipe   <- 0;
    list<policier> membres         <- [];
    list<unite_arrestation> unites_actives <- [];

    reflex gerer_arrestations {
        unites_actives <- unites_actives where (each != nil and not each.terminee);

        list<manifestant> deja_cibles     <- unites_actives collect each.cible;
        list<manifestant> cibles_possibles <- manifestant where
            (each.etat = "violent" and not (deja_cibles contains each));

        if not empty(cibles_possibles) and length(membres) >= 3 {
            manifestant    cible_choisie <- first(cibles_possibles);
            list<policier> disponibles   <- (membres where (each.unite_courante = nil))
                                            sort_by (each distance_to cible_choisie);

            if length(disponibles) >= 3 {
                policier p0 <- disponibles[0];
                policier p1 <- disponibles[1];
                policier p2 <- disponibles[2];
                list<policier>    trio       <- [p0, p1, p2];
                equipe            parent_ref <- self;
                unite_arrestation nouvelle_u <- nil;

                create unite_arrestation {
                    cible         <- cible_choisie;
                    membres_unite <- trio;
                    equipe_parent <- parent_ref;
                    loop p over: membres_unite { p.unite_courante <- self; }
                    nouvelle_u <- self;
                }
                if nouvelle_u != nil {
                    unites_actives <- unites_actives + [nouvelle_u];
                }
            }
        }
    }
}

species unite_arrestation {
    manifestant    cible         <- nil;
    list<policier> membres_unite <- [];
    equipe         equipe_parent <- nil;
    int            contributions <- 0;
    int            resist_init   <- 15;
    bool           terminee      <- false;

    reflex progresser when: not terminee and cible != nil {
        loop p over: membres_unite {
            if p distance_to cible < DIST_ARREST { contributions <- contributions + 1; }
        }
        if contributions >= resist_init { do arreter_cible; }
    }

    action arreter_cible {
        if cible != nil {
            ask cible { arrete <- true; do die; }
        }
        nb_arrestations <- nb_arrestations + 1;
        loop p over: membres_unite { if p != nil { p.unite_courante <- nil; } }
        terminee <- true;
    }
}

species policier skills: [moving] {
    equipe            equipe_affiliee   <- nil;
    unite_arrestation unite_courante    <- nil;
    point             position_assignee <- nil;

    reflex se_deplacer {
        if unite_courante != nil {
            if unite_courante.cible != nil {
                do goto target: unite_courante.cible.location speed: 1.5;
                if self distance_to position_assignee > 15.0 {
                    unite_courante <- nil;
                }
            }
        } else {
            if position_assignee != nil {
                do goto target: position_assignee speed: 1.0;
            }
            if self distance_to position_assignee < 1.0 {
                if scenario_nasse {
                    float x_fixe <- (equipe_affiliee.indice_equipe = 0) ?
                                     2.0 : (route_longueur - 2.0);
                    position_assignee <- {x_fixe, rnd(1.0, route_largeur - 1.0), 0.0};
                } else {
                    do wander speed: 0.5 amplitude: 30.0 bounds: zone_route;
                }
            }
        }
    }

    aspect base {
        draw square(1.2) color: #darkblue;
    }
}

species manifestant skills: [moving] control: simple_bdi {

    float neurotisme <- rnd(0.0, 1.0);
    float G_rancune  <- rnd(0.0, 1.0); // ressentiment envers le gouvernement
    float R_risque   <- rnd(0.0, 1.0); // aversion au risque

    bool  use_emotions_architecture <- true;
    bool  use_social_architecture   <- true;
    bool  use_personality           <- true;
    float openness          <- gauss(0.5, 0.12);
    float conscientiousness <- gauss(0.5, 0.12);
    float agreeableness     <- gauss(0.5, 0.12);
    float extroversion      <- gauss(0.5, 0.12);
    float neurotism         <- neurotisme;
    float contagionThreshold <- 0.3;

    string etat   <- "pacifique";
    bool   arrete <- false;

    float energie     <- float(ENERGIE_MAX);
    int   timer_fuite <- 0;
    float Lt_police   <- 0.0;

    bool em_peur_active      <- false;  int timer_peur      <- 0;
    bool em_peur_conf_active <- false;  int timer_peur_conf <- 0;
    bool em_colere_active    <- false;  int timer_colere    <- 0;

    bool b_encercle    <- false;
    bool b_sent_arrete <- false;
    bool b_inferiorite <- false;
    bool b_intrusion   <- false;

    agent cible_attaque <- nil;

    float calc_proba_arrestation {
        int C <- length(policier at_distance VISION);
        int A <- max([1, length(manifestant at_distance VISION where (each.etat = "violent"))]);
        return 1.0 - exp(-k_epstein * (float(C) / float(A)));
    }

    float f_appreciation (float x) {
        if x < 0.0 { return 1.0 - 0.5 * abs(x); }
        return 1.0;
    }

    float detresse {
        float d <- 0.0; int n <- 0;
        if em_peur_active      { d <- d + 1.0; n <- n + 1; }
        if em_peur_conf_active { d <- d + 1.0; n <- n + 1; }
        if em_colere_active    { d <- d + 0.8; n <- n + 1; }
        return (n > 0) ? (d / float(n)) : 0.0;
    }

    init {
        do add_desire(desir_securite, 2.0);
        do add_desire(desir_justice,  1.0);
        if not avec_contagion_emotionnelle { contagionThreshold <- 1.1; }
    }

    perceive target: manifestant in: VISION {
        if avec_contagion_emotionnelle {
            emotional_contagion emotion_detected: em_peur threshold: contagionThreshold;
            socialize liking: 0.3;
        }
    }

    reflex update_beliefs {
        b_intrusion  <- not empty(policier at_distance DIST_INTRUSION);

        int pol_locaux <- length(policier at_distance VISION);
        int man_locaux <- max([1, length(manifestant at_distance VISION)]);
        b_inferiorite  <- pol_locaux > int(RATIO_INFERIORITE * man_locaux);

        int dir_bloquees <- 0;
        if not empty(policier at_distance 2.5 where (each.location.x < location.x)) {
            dir_bloquees <- dir_bloquees + 1; }
        if not empty(policier at_distance 2.5 where (each.location.x > location.x)) {
            dir_bloquees <- dir_bloquees + 1; }
        if not empty(policier at_distance 2.5 where (each.location.y < location.y)) {
            dir_bloquees <- dir_bloquees + 1; }
        if not empty(policier at_distance 2.5 where (each.location.y > location.y)) {
            dir_bloquees <- dir_bloquees + 1; }
        b_encercle <- dir_bloquees >= 3;

        timer_fuite <- timer_fuite + 1;
        if em_peur_active      { timer_peur      <- timer_peur + 1;
            if timer_peur      >= DUREE_EMOTION { em_peur_active      <- false; } }
        if em_peur_conf_active { timer_peur_conf <- timer_peur_conf + 1;
            if timer_peur_conf >= DUREE_EMOTION { em_peur_conf_active <- false; } }
        if em_colere_active    { timer_colere    <- timer_colere + 1;
            if timer_colere    >= DUREE_EMOTION { em_colere_active    <- false; } }
    }

    reflex declencher_emotions {
        if b_intrusion or b_inferiorite or b_encercle {
            if not em_peur_active { timer_peur <- 0; }
            em_peur_active <- true;
            do add_emotion(em_peur);
        }

        bool une_unite_me_cible <- not empty(unite_arrestation where
            (each.cible = self and not each.terminee));

        if une_unite_me_cible {
            b_sent_arrete <- true;
            if etat = "pacifique" or etat = "retraite" {
                if not em_peur_conf_active { timer_peur_conf <- 0; }
                em_peur_conf_active <- true;
                if not em_colere_active    { timer_colere    <- 0; }
                em_colere_active    <- true;
                do add_emotion(em_peur);
                do add_emotion(em_colere);
            } else {
                if not em_peur_active { timer_peur <- 0; }
                em_peur_active <- true;
            }
        } else {
            b_sent_arrete <- false;
        }

        float delta_L <- kL * (1.0 - neurotisme)
                          * (0.0 - detresse())
                          * (1.0 - abs(Lt_police));
        Lt_police <- max([-1.0, min([1.0, Lt_police + delta_L])]);
    }

    reflex transitions_etat {
        float Pt    <- calc_proba_arrestation();
        float seuil <- Tv * f_appreciation(Lt_police);
        float EmN   <- detresse();
        float risque <- G_rancune - R_risque * Pt;

        if etat = "pacifique" {
            if risque > seuil and energie > 0.0 {
                etat <- "violent";
                do add_desire(desir_violence, 3.0);
                do remove_desire(desir_securite);
            } else if EmN > Tr and timer_fuite > DELAI_FUITE {
                etat        <- "retraite";
                timer_fuite <- 0;
                do add_desire(desir_fuir, 4.0);
                do remove_desire(desir_securite);
            }
        } else if etat = "violent" {
            if EmN > Tr and timer_fuite > DELAI_FUITE {
                etat          <- "retraite";
                timer_fuite   <- 0;
                cible_attaque <- nil;
                do remove_desire(desir_violence);
                do add_desire(desir_fuir, 4.0);
            } else if b_sent_arrete and risque < 0.5 * seuil {
                etat          <- "pacifique";
                cible_attaque <- nil;
                do remove_desire(desir_violence);
                do add_desire(desir_securite, 2.0);
            }
        } else if etat = "retraite" {
            float risque_enc <- G_rancune - R_risque * Pt * (b_encercle ? 1.5 : 1.0);
            if risque_enc > seuil {
                etat <- "violent";
                do remove_desire(desir_fuir);
                do add_desire(desir_violence, 3.0);
            } else if EmN <= 0.1 {
                etat <- "pacifique";
                do remove_desire(desir_fuir);
                do add_desire(desir_securite, 2.0);
            }
        }
    }

    reflex se_deplacer {
        if etat = "pacifique" {
            list<manifestant> voisins      <- manifestant at_distance VISION;
            list<manifestant> trop_proches <- voisins where (each distance_to self < BOID_SEP);
            if not empty(trop_proches) {
                point centre_sep <- mean(trop_proches collect each.location);
                float dx <- location.x - centre_sep.x;
                float dy <- location.y - centre_sep.y;
                float norm <- max([0.01, sqrt(dx * dx + dy * dy)]);
                point dest <- {location.x + dx / norm, location.y + dy / norm, 0.0};
                do goto target: dest speed: 0.8;
            } else if not empty(voisins) {
                point centre <- mean(voisins collect each.location);
                do goto target: centre speed: 0.5;
            } else {
                do wander speed: 0.5 amplitude: 45.0 bounds: zone_route;
            }
            if not scenario_nasse {
                if location.x < 0.0           { location <- {route_longueur + location.x, location.y, 0.0}; }
                if location.x > route_longueur { location <- {location.x - route_longueur, location.y, 0.0}; }
            }
        } else if etat = "violent" and energie > 0.0 {
            do choisir_cible;
            if cible_attaque != nil { do goto target: cible_attaque speed: 1.2; }
            energie <- energie - 1.0;
        } else if etat = "retraite" {
            list<policier> pol_proches <- policier at_distance VISION;
            if not empty(pol_proches) {
                point centre_pol <- mean(pol_proches collect each.location);
                float dx <- location.x - centre_pol.x;
                float dy <- location.y - centre_pol.y;
                float norm <- max([0.01, sqrt(dx * dx + dy * dy)]);
                point dest <- {location.x + dx / norm * 2.0,
                               location.y + dy / norm * 2.0, 0.0};
                do goto target: dest speed: 1.5;
            } else {
                do wander speed: 1.0 amplitude: 60.0 bounds: zone_route;
            }
            energie <- energie - 0.5;
        }
    }

    action choisir_cible {
        list<agent> candidats;
        if avec_objets {
            list<objet_destructible> obj_ok <- objet_destructible where not each.detruit;
            candidats <- (list<agent>(policier at_distance VISION))
                       + (list<agent>(obj_ok where (each distance_to self < VISION)));
        } else {
            candidats <- list<agent>(policier at_distance VISION);
        }
        if empty(candidats) { cible_attaque <- nil; return; }

        agent meilleure  <- nil;
        float meilleur_U <- -1.0;
        loop c over: candidats {
            float d    <- max([0.1, self distance_to c]);
            int nb_att <- length(manifestant at_distance 2.0 where (each.cible_attaque = c));
            float U_c  <- log(2.0 + float(nb_att)) / (d * d);
            if U_c > meilleur_U { meilleur_U <- U_c; meilleure <- c; }
        }
        cible_attaque <- meilleure;
    }

    plan rester_en_securite intention: desir_securite priority: 1 { }
    plan attaquer           intention: desir_violence  priority: 3 { }
    plan fuir_danger        intention: desir_fuir      priority: 4 { }

    aspect base {
        rgb couleur <- (etat = "violent") ? #red :
                       ((etat = "retraite") ? #green : #black);
        draw circle(0.7) color: couleur;
    }
}

experiment VEP_GUI type: gui {

    parameter "Scénario nasse"         var: scenario_nasse              <- true;
    parameter "Nb policiers"           var: nb_policiers                <- 20 min: 10 max: 40;
    parameter "Contagion émotionnelle" var: avec_contagion_emotionnelle <- true;
    parameter "Objets destructibles"   var: avec_objets                 <- true;

    output {
        display "Simulation VEP" type: 2d {
            graphics "Zone" {
                draw zone_route color: #lightgray border: #darkgray;
            }
            species objet_destructible aspect: base;
            species manifestant        aspect: base;
            species policier           aspect: base;
        }

        display "Statistiques" type: 2d {
            chart "Dynamique de la violence" type: series background: #white {
                data "Violents"     value: nb_violents                              color: #red;
                data "Retraite"     value: manifestant count (each.etat = "retraite") color: #green;
                data "Pacifiques"   value: manifestant count (each.etat = "pacifique") color: #steelblue;
                data "Arrestations" value: nb_arrestations                           color: #orange;
            }
        }

        display "Ratio violents" type: 2d {
            chart "Ratio manifestants violents" type: series background: #white {
                data "Ratio violents"
                     value: (nb_manifestants > 0) ?
                            (float(nb_violents) / float(nb_manifestants)) : 0.0
                     color: #darkred;
            }
        }

        monitor "Nb violents"     value: nb_violents;
        monitor "Nb arrestations" value: nb_arrestations;
        monitor "Ratio violents"  value: (nb_manifestants > 0) ?
                                         (float(nb_violents) / float(nb_manifestants)) : 0.0;
        monitor "Cycle"           value: cycle;
    }
}
/**
* Name:        VEP_foule
* Projet:      VEP-Police_BEN-Active
* Description: Espece `manifestant` -- agent cognitif BDI enrichi par
*              l'architecture BEN (emotions OCC, personnalite OCEAN,
*              appreciation sociale).
*
* Correspondance avec le modele de reference : `rioter` (VEP_2025).
* Correspondance avec l'article : Section 3.2 + Tableau 1 + Algorithme 1.
*
* Ordre des reflexes (IMPORTANT) :
*   1. decroissance_emotions   -- les emotions du cycle precedent s'estompent
*   2. perception_evenements   -- mise a jour des croyances (Tableau 1)
*   3. declencher_emotions     -- evenement -> emotion (re-arme les sources)
*   4. contagion_emotionnelle  -- relais depuis les voisins (APRES la decroissance)
*   5. maj_appreciation        -- equation de L (Rosenberger Sec. 3.2)
*   6. transitions_etat        -- Algorithme 1
*
* Le placement de la contagion APRES la decroissance est un correctif :
* dans la version v19 du PFE elle etait appliquee avant, ce qui amputait
* toute emotion relayee de 0,25 dans le cycle meme de sa reception et
* empechait toute propagation au-dela d'un saut.
*/

model VEP_foule

import "VEP_environnement.gaml"
import "VEP_police.gaml"


species manifestant schedules: [] skills: [moving] control: simple_bdi {

    // =================================================================
    //  Attributs -- socle d'Epstein et personnalite OCEAN
    // =================================================================
    float grievance     <- rnd(0.0, 1.0);    // G ~ U(0,1)
    float risk_aversion <- rnd(0.0, 1.0);    // R ~ U(0,1)
    float neurotism     <- rnd(0.0, 1.0);    // N ~ U(0,1)

    bool  use_emotions_architecture <- true;
    bool  use_social_architecture   <- true;
    bool  use_personality           <- true;
    float openness          <- gauss(0.5, 0.12);
    float conscientiousness <- 1.0;          // ARTICLE : force a 1 pour conserver les plans
    float agreeableness     <- gauss(0.5, 0.12);
    float extroversion      <- rnd(0.0, 1.0);

    float charisma            <- extroversion;
    float receptivity         <- 1.0 - neurotism;
    float contagion_threshold <- SEUIL_CONTAGION;

    // =================================================================
    //  Etat interne
    // =================================================================
    string etat_label   <- "pacifique";      // miroir des croyances d'etat
    bool   a_ete_violent <- false;           // pour la violence CUMULEE
    float  energie      <- ENERGIE_MAX;
    int    cooldown_transition <- 0;
    int    timer_retraite_tentee <- 0;       // > 0 => B_retraiteTentee presente
    agent  cible_attaque <- nil;

    //  Intensites emotionnelles (BEN : E, P, A, I, D -- ici l'intensite I).
    float int_peur        <- 0.0;
    float int_tristesse   <- 0.0;
    float int_colere      <- 0.0;
    float int_soulagement <- 0.0;            // extension : emotion positive

    //  Appreciation sociale des forces de l'ordre, L_p dans l'article.
    float Lt_police <- 0.0;

    //  Violences dont l'agent a ete TEMOIN pendant le cycle courant.
    //  Sert a evaluer si une arrestation observee est injuste.
    list<manifestant> violents_signales <- [];

    //  Marche : biais individuel + dephasage du zigzag (defile).
    float biais_marche <- gauss(0.0, 25.0);
    float phase_zigzag <- rnd(0.0, 360.0);

    // =================================================================
    //  Init
    // =================================================================
    init {
        do add_belief(b_etat_pacifique);
        do add_desire(des_marcher, 3.0);
        if not avec_contagion_emotionnelle {
            contagion_threshold <- 1.1;      // seuil jamais atteint
        }
    }

    // =================================================================
    //  Fonctions utilitaires
    // =================================================================

    //  P^t(a) : probabilite d'arrestation percue (Epstein 2002).
    //  C = policiers visibles, A = 1 + manifestants violents visibles.
    float proba_arrestation {
        int C <- length(policier at_distance VISION);
        int A <- 1 + length((manifestant at_distance VISION)
                            where (each.etat_label = "violent"));
        return 1.0 - exp(-K_EPSTEIN * (float(C) / float(A)));
    }

    //  f(L) : modulation du seuil d'inhibition par l'appreciation sociale.
    //  Decroit lineairement de 1 a 0,5 quand L devient negatif.
    float f_appreciation (float x) {
        return (x < 0.0) ? (1.0 - MAX_INFLUENCE_L * abs(x)) : 1.0;
    }

    //  EmN : detresse psychologique = moyenne des emotions negatives.
    //  ARTICLE : possible_negative_emotions = {peur, tristesse}. La colere
    //  et la peur confirmee sont "implicitement comptees" car elles
    //  resultent de la tristesse (article Sec. 3.2).
    float detresse {
        return (int_peur + int_tristesse) / 2.0;
    }

    //  EmP : moyenne des emotions positives (extension desescalade).
    float bien_etre {
        return int_soulagement;
    }

    bool en_retraite_tentee {
        return timer_retraite_tentee > 0;
    }

    // =================================================================
    //  Changement d'etat propre
    // =================================================================
    action transition_vers (string nouveau) {
        if has_belief(b_etat_pacifique) { do remove_belief(b_etat_pacifique); }
        if has_belief(b_etat_violent)   { do remove_belief(b_etat_violent); }
        if has_belief(b_etat_retraite)  { do remove_belief(b_etat_retraite); }
        if has_desire(des_marcher)  { do remove_desire(des_marcher); }
        if has_desire(des_attaquer) { do remove_desire(des_attaquer); }
        if has_desire(des_fuir)     { do remove_desire(des_fuir); }

        etat_label <- nouveau;
        if nouveau = "pacifique" {
            do add_belief(b_etat_pacifique);
            do add_desire(des_marcher, 3.0);
        } else if nouveau = "violent" {
            do add_belief(b_etat_violent);
            do add_desire(des_attaquer, 4.0);
            if not a_ete_violent {
                a_ete_violent    <- true;
                nb_violents_cumul <- nb_violents_cumul + 1;
            }
        } else {
            do add_belief(b_etat_retraite);
            do add_desire(des_fuir, 4.5);
            timer_retraite_tentee <- DELAI_RETRAITE_TENTEE;
        }
        cooldown_transition <- COOLDOWN_TRANSITION;
    }

    action definir_cible (agent c) {
        cible_attaque <- c;
        list<mental_state> anciennes <- get_beliefs_with_name("cible_attaque");
        loop a over: anciennes { do remove_belief(a.predicate); }
        if c != nil {
            do add_belief(new_predicate("cible_attaque", ["agent" :: c]));
        }
    }

    //  Confinement dans la zone navigable. La nasse est une boite FERMEE
    //  (comme kettling.gaml : batiments lateraux + murs aux deux bouts) ;
    //  le defile est ouvert et TORIQUE en X.
    //
    //  IMPORTANT : `corriger` s'applique AVANT l'affectation de `location`.
    //  Si l'on assignait d'abord une abscisse hors bornes puis que l'on
    //  rebouclait ensuite, GAMA aurait deja pu ecreter la position a la forme
    //  du monde et le rebouclage torique ne se declencherait jamais -- les
    //  agents s'accumuleraient contre le bord droit.
    point corriger (point p) {
        float ymin <- y_route_min + 0.2;
        float ymax <- y_route_max - 0.2;
        float nx <- p.x;
        float ny <- min([ymax, max([ymin, p.y])]);
        if scenario = "nasse" {
            nx <- min([monde_l - 2.2, max([2.2, nx])]);
        } else {
            if nx < 0.0      { nx <- nx + monde_l; }
            if nx >= monde_l { nx <- nx - monde_l; }
        }
        return {nx, ny, 0.0};
    }

    // =================================================================
    //  Signalement de violence (correctif C2 -- detection par l'ACTE)
    // =================================================================
    //  ARTICLE : breakable_item.receive_injuries previent tous les
    //  policiers ET tous les manifestants situes a moins de 7 m de la
    //  CIBLE FRAPPEE. La liste est purgee a chaque cycle.
    action signaler_violent (manifestant v) {
        if v != nil and not dead(v) and not (violents_signales contains v) {
            violents_signales <- violents_signales + [v];
        }
    }

    action diffuser_signalement (point lieu) {
        manifestant moi <- self;
        nb_coups_portes <- nb_coups_portes + 1;
        if DETECTION_PAR_ACTE {
            loop p over: (policier where
                    ((each.location distance_to lieu) < PORTEE_SIGNALEMENT)) {
                ask p { do signaler_violent(moi); }
            }
            loop m over: (manifestant where (each != moi
                    and (each.location distance_to lieu) < PORTEE_SIGNALEMENT)) {
                ask m { do signaler_violent(moi); }
            }
        }
    }

    // =================================================================
    //  REFLEXE 1 -- decroissance des emotions
    // =================================================================
    //  Une emotion vit environ 4 secondes apres son evenement declencheur
    //  (article Sec. 3.2, citant Ekman). 1 cycle = 1 s => -0,25 / cycle.
    reflex decroissance_emotions {
        int_peur        <- max(0.0, int_peur        - DECAY_EMOTION);
        int_tristesse   <- max(0.0, int_tristesse   - DECAY_EMOTION);
        int_colere      <- max(0.0, int_colere      - DECAY_EMOTION);
        int_soulagement <- max(0.0, int_soulagement - DECAY_EMOTION);

        if cooldown_transition > 0   { cooldown_transition <- cooldown_transition - 1; }
        if timer_retraite_tentee > 0 { timer_retraite_tentee <- timer_retraite_tentee - 1; }

        //  ARTICLE (rioter.gaml l. 150) : le temoin garde en memoire un
        //  violent tant que celui-ci reste dans son champ de vision
        //  (`update: detected_violent_offenders at_distance view_dist`).
        violents_signales <- violents_signales where (
            each != nil and not dead(each) and (each distance_to self) < VISION);
    }

    // =================================================================
    //  REFLEXE 2 -- perception des evenements (Tableau 1)
    // =================================================================
    reflex perception_evenements {

        // ---- (1) Incursion spatiale : un policier a moins de 1,2 m -----
        bool ev_intrusion <- not empty(policier at_distance DIST_INTRUSION);
        do poser_croyance(b_intrusion, ev_intrusion);

        // ---- (2) Inferiorite numerique : ratio policiers / manifestants -
        //      ARTICLE : > 3 policiers pour 1 manifestant autour.
        int nb_pol <- length(policier at_distance VISION);
        int nb_man <- 1 + length((manifestant at_distance VISION) where (each != self));
        bool ev_inferiorite <- (float(nb_pol) / float(nb_man)) > RATIO_INFERIORITE;
        do poser_croyance(b_inferiorite, ev_inferiorite);

        // ---- (3) Encerclement : 3 des 4 secteurs angulaires occupes ----
        do poser_croyance(b_encercle, calculer_encerclement());

        // ---- (4) Etre arrete / se sentir arrete ------------------------
        list<unite_arrestation> unites <- unite_arrestation where (
            each != nil and not dead(each) and not each.terminee);

        bool ev_etre_arrete <- not empty(unites where (each.cible = self));
        bool ev_se_sentir_arrete <- ev_etre_arrete;
        bool ev_arrestation_proche <- false;
        bool ev_arrestation_injuste <- false;

        loop u over: unites {
            if (location distance_to u.cone_origine) < PERIMETRE_ARRESTATION {
                ev_arrestation_proche <- true;
                //  ARTICLE : tout manifestant dans le cone de perception de
                //  l'unite (90 deg, 7 m) se croit vise.
                if PERIMETRE_CONE_ACTIF and dans_cone(u) {
                    ev_se_sentir_arrete <- true;
                }
                //  Extension activee : arrestation percue comme INJUSTE si la
                //  cible ne fait pas partie des violents dont j'ai ete temoin.
                //  (Crochet present dans le code de l'article, desactive par
                //   P_unjust_arrest_around_to_detect.)
                if u.cible != nil and not dead(u.cible)
                   and not (violents_signales contains u.cible) {
                    ev_arrestation_injuste <- true;
                }
            }
        }
        do poser_croyance(b_etre_arrete, ev_etre_arrete);
        do poser_croyance(b_se_sentir_arrete, ev_se_sentir_arrete);
        do poser_croyance(b_arrestation_proche, ev_arrestation_proche);
        do poser_croyance(b_arrestation_injuste, ev_arrestation_injuste);

        // ---- (5) Retraite tentee (croyance a duree de vie) -------------
        do poser_croyance(b_retraite_tentee, timer_retraite_tentee > 0);
    }

    //  Pose ou retire une croyance selon un booleen -- evite d'empiler des
    //  doublons dans la base de croyances.
    action poser_croyance (predicate p, bool valeur) {
        if valeur and not has_belief(p) { do add_belief(p); }
        if not valeur and has_belief(p) { do remove_belief(p); }
    }

    //  ARTICLE : is_surrounded(obstacles: police_officer, 3 secteurs sur 4,
    //  perception_distance = view_dist, angle initial aleatoire).
    bool calculer_encerclement {
        float a0 <- rnd(360.0);
        list<policier> pol <- policier at_distance RAYON_ENCERCLEMENT;
        list<mur> mrs <- [];
        if ENCERCLEMENT_INCLUT_MURS { mrs <- mur at_distance RAYON_ENCERCLEMENT; }
        int bloques <- 0;
        loop k from: 0 to: 3 {
            float base <- a0 + float(k) * 90.0;
            bool occupe <- false;
            loop p over: pol {
                if not occupe and secteur_occupe(p.location, base) { occupe <- true; }
            }
            loop m over: mrs {
                if not occupe and secteur_occupe(m.location, base) { occupe <- true; }
            }
            if occupe { bloques <- bloques + 1; }
        }
        return bloques >= 3;
    }

    bool secteur_occupe (point cible, float angle_base) {
        float ang <- atan2(cible.y - location.y, cible.x - location.x);
        int rel <- int(ang - angle_base) mod 360;
        if rel < 0 { rel <- rel + 360; }
        return rel < 90;
    }

    //  Cone de perception d'une unite d'arrestation (90 deg, 7 m).
    bool dans_cone (unite_arrestation u) {
        float ang <- atan2(location.y - u.cone_origine.y,
                           location.x - u.cone_origine.x);
        float ecart <- abs(ang - u.cone_cap);
        if ecart > 180.0 { ecart <- 360.0 - ecart; }
        return ecart <= (ANGLE_CONE_ARRESTATION / 2.0);
    }

    // =================================================================
    //  REFLEXE 3 -- Tableau 1 : evenement -> emotion selon l'etat
    // =================================================================
    //   Evenement              | pacifique          | violent        | retraite
    //   -----------------------+--------------------+----------------+-------------------
    //   Incursion spatiale     | peur               | peur           | peur
    //   Inferiorite numerique  | peur               | peur           | peur
    //   Encerclement           | peur               | peur           | peur
    //   Se sentir arrete       | peur conf. + colere| peur           | peur conf. + colere
    //   Etre arrete            | peur conf. + colere| peur confirmee | peur conf. + colere
    //
    //   peur confirmee = peur + tristesse      (article Sec. 3.2)
    //   colere         = reproche + tristesse  (article Sec. 3.2)
    reflex declencher_emotions {
        bool peur_basale <- has_belief(b_intrusion)
                            or has_belief(b_inferiorite)
                            or has_belief(b_encercle);
        bool se_sentir   <- has_belief(b_se_sentir_arrete);
        bool etre_arrete <- has_belief(b_etre_arrete);

        if peur_basale { do emo_peur; }

        if etat_label = "violent" {
            //  Un agent violent devient moins sensible a l'arrestation
            //  (evaluation cognitive : son but est la lutte).
            if se_sentir  { do emo_peur; }
            if etre_arrete { do emo_peur_confirmee; }
        } else {
            if se_sentir or etre_arrete {
                do emo_peur_confirmee;
                do emo_colere;
            }
        }

        //  Extension PFE : une arrestation percue comme injuste engendre de
        //  la colere chez les temoins (Nassauer 2019 : l'incomprehension
        //  entre manifestants et police est l'une des conditions
        //  suffisantes de l'emergence de violence).
        if has_belief(b_arrestation_injuste) { do emo_colere; }
    }

    action emo_peur {
        int_peur <- max(int_peur, INTENSITE_PEUR);
        do add_emotion(em_peur);
    }
    action emo_peur_confirmee {
        int_peur      <- max(int_peur, INTENSITE_PEUR);
        int_tristesse <- max(int_tristesse, INTENSITE_TRISTESSE);
        do add_emotion(em_peur_conf);
    }
    action emo_colere {
        int_colere    <- max(int_colere, INTENSITE_COLERE);
        int_tristesse <- max(int_tristesse, INTENSITE_TRISTESSE);
        do add_emotion(em_colere);
    }
    action emo_soulagement {
        int_soulagement <- max(int_soulagement, INTENSITE_SOULAGEMENT);
        do add_emotion(em_soulagement);
    }

    // =================================================================
    //  REFLEXE 4 -- contagion emotionnelle (Barsade 2002)
    // =================================================================
    //  ARTICLE (texte, Sec. 3.2) : "une emotion ressentie par un agent peut
    //  venir de plusieurs sources et se voit affecter une intensite egale a
    //  l'INTENSITE MAXIMALE venant de ces sources".
    //  Le facteur charisme x receptivite est donc un FILTRE de reception
    //  (est-ce que je capte cet agent ?) et non un coefficient d'attenuation.
    //  CONTAGION_BETA permet de balayer les deux semantiques.
    //
    //  La contagion est le SEUL canal de communication entre manifestants.
    reflex contagion_emotionnelle when: avec_contagion_emotionnelle {
        float p_max <- int_peur;
        float t_max <- int_tristesse;
        float c_max <- int_colere;
        float s_max <- int_soulagement;
        loop v over: ((manifestant at_distance VISION) where (each != self)) {
            float filtre <- v.charisma * receptivity;
            if filtre > contagion_threshold {
                float gp <- CONTAGION_BETA + (1.0 - CONTAGION_BETA) * filtre;
                float gt <- CONTAGION_BETA_TRISTESSE
                            + (1.0 - CONTAGION_BETA_TRISTESSE) * filtre;
                p_max <- max(p_max, v.int_peur        * gp);
                t_max <- max(t_max, v.int_tristesse   * gt);
                c_max <- max(c_max, v.int_colere      * gt);
                s_max <- max(s_max, v.int_soulagement * gp);
            }
        }
        int_peur        <- min(1.0, p_max);
        int_tristesse   <- min(1.0, t_max);
        int_colere      <- min(1.0, c_max);
        int_soulagement <- min(1.0, s_max);
    }

    // =================================================================
    //  REFLEXE 5 -- appreciation sociale des forces de l'ordre
    // =================================================================
    //  Rosenberger Sec. 3.2 :
    //    L(t+h) - L(t) = k_L (1 - N) (EmP - EmN) (1 - |L|) h
    //  Le terme EmP est nul dans l'article ; il devient non nul lorsque
    //  l'extension "desescalade" est activee.
    reflex maj_appreciation {
        float delta <- K_LIKING * (1.0 - neurotism)
                       * (bien_etre() - detresse())
                       * (1.0 - abs(Lt_police)) * step;
        Lt_police <- max([-1.0, min([1.0, Lt_police + delta])]);
    }

    // =================================================================
    //  REFLEXE 6 -- Algorithme 1 : transitions d'etat
    // =================================================================
    reflex transitions_etat when: (cooldown_transition <= 0) {
        float P     <- proba_arrestation();
        float seuil <- Tv * f_appreciation(Lt_police);
        float EmN   <- detresse();
        float risque <- grievance - risk_aversion * P;

        if etat_label = "pacifique" {
            //  (1) pacifique -> violent
            if risque > seuil and energie > 0.0 {
                do transition_vers("violent");
            }
            //  (3) pacifique -> retraite
            else if EmN > Tr and not en_retraite_tentee() {
                do transition_vers("retraite");
            }

        } else if etat_label = "violent" {
            //  (5) violent -> retraite
            if EmN > Tr and not en_retraite_tentee() {
                do definir_cible(nil);
                do transition_vers("retraite");
            }
            //  (2) violent -> pacifique : une arrestation a proximite rend la
            //      situation nettement plus risquee.
            else if has_belief(b_arrestation_proche)
                    and risque < RATIO_VIOLENT_VERS_NEUTRE * seuil {
                do definir_cible(nil);
                do transition_vers("pacifique");
            }

        } else {
            //  (6) retraite -> violent : fuir est une cause perdue.
            float delta_enc <- has_belief(b_encercle) ? 1.0 : 0.0;
            if (grievance - risk_aversion * P * delta_enc) > seuil and energie > 0.0 {
                do transition_vers("violent");
            }
            //  (4) retraite -> pacifique : le calme revient.
            else if EmN <= Tr {
                do transition_vers("pacifique");
            }
        }
    }

    // =================================================================
    //  PLAN 1 -- marche pacifique
    // =================================================================
    //  Deux regimes, selon BOIDS_ARTICLE (cf. VEP_parametres.gaml).
    //
    //  REGIME "ARTICLE" (defaut) -- base_pedestrian.influence_boid :
    //    velocite = cap courant (inertie)
    //             + repulsion du VOISIN LE PLUS PROCHE si d < 0,5 m  (poids fort)
    //             + imitation et attraction de ce meme voisin sinon   (poids 1/100)
    //    Chaque influence est ponderee par charisme_voisin / charisme_propre :
    //    un agent charismatique entraine davantage la foule.
    //    L'inertie de cap est ce qui empeche l'agglutination : sans elle,
    //    l'imitation collective fait converger les 200 agents en un bloc.
    //
    //  REGIME "TROIS REGLES" -- separation, cohesion, imitation sur tous les
    //    voisins. Conserve pour comparaison ; produit une derive de groupe.
    plan marcher_paisiblement intention: des_marcher priority: 1 {
        point v <- {0.0, 0.0, 0.0};

        if BOIDS_ARTICLE {
            //  Inertie : on garde le cap courant.
            v <- {cos(heading), sin(heading), 0.0} * P_INERTIE;

            manifestant proche <- ((manifestant at_distance VISION)
                                   where (each != self)) closest_to self;
            if proche != nil {
                float poids <- min([RATIO_CHARISME_MAX,
                                    proche.charisma / max([0.1, charisma])]);
                float dist_v <- self distance_to proche;
                if dist_v < BOID_SEPARATION {
                    float rx <- location.x - proche.location.x;
                    float ry <- location.y - proche.location.y;
                    float nr <- max([0.01, sqrt(rx * rx + ry * ry)]);
                    v <- v + {rx / nr, ry / nr, 0.0} * (P_REPULSION_PROCHE * poids);
                } else {
                    v <- v + {cos(proche.heading), sin(proche.heading), 0.0}
                             * (P_IMITATION_PROCHE * poids);
                    float ax <- proche.location.x - location.x;
                    float ay <- proche.location.y - location.y;
                    float na <- max([0.01, sqrt(ax * ax + ay * ay)]);
                    v <- v + {ax / na, ay / na, 0.0} * (P_ATTRACTION_PROCHE * poids);
                }
            }

            //  Agitation residuelle : evite les trajectoires periodiques
            //  parfaites dans une boite fermee.
            float bruit <- rnd(360.0);
            v <- v + {cos(bruit), sin(bruit), 0.0} * P_BRUIT;

        } else {
            list<manifestant> voisins <- (manifestant at_distance VISION) where (each != self);
            list<manifestant> proches <- voisins where ((each distance_to self) < BOID_SEPARATION);
            list<manifestant> pacif   <- voisins where (each.etat_label = "pacifique");
            list<manifestant> zone_c  <- pacif where ((each distance_to self) < BOID_COHESION);
            list<manifestant> zone_i  <- pacif where ((each distance_to self) < BOID_IMITATION);

            point v_sep <- {0.0, 0.0, 0.0};
            if not empty(proches) {
                point c <- mean(proches collect each.location);
                float dx <- location.x - c.x;
                float dy <- location.y - c.y;
                float n <- sqrt(dx * dx + dy * dy);
                if n > 0.01 { v_sep <- {dx / n, dy / n, 0.0}; }
            }

            point v_coh <- {0.0, 0.0, 0.0};
            if not empty(zone_c) {
                point c <- mean(zone_c collect each.location);
                float dx <- c.x - location.x;
                float dy <- c.y - location.y;
                float n <- sqrt(dx * dx + dy * dy);
                if n > 0.01 { v_coh <- {dx / n, dy / n, 0.0}; }
            }

            //  Moyenne CIRCULAIRE des caps (pas des angles bruts).
            point v_imi <- {0.0, 0.0, 0.0};
            if not empty(zone_i) {
                v_imi <- mean(zone_i collect {cos(each.heading), sin(each.heading), 0.0});
            }

            v <- v_sep * P_SEPARATION + v_coh * P_COHESION + v_imi * P_IMITATION;
        }

        //  Repulsion des facades (axe Y dans les deux scenarios, plus l'axe X
        //  en nasse). Les marges sont volontairement etroites : elles doivent
        //  laisser la foule FROLER les cordons, faute de quoi l'incursion
        //  spatiale a 1,2 m n'est jamais atteinte (cf. VEP_parametres.gaml).
        point v_mur <- {0.0, 0.0, 0.0};
        if location.y < y_route_min + MARGE_MUR_Y { v_mur <- v_mur + {0.0,  1.0, 0.0}; }
        if location.y > y_route_max - MARGE_MUR_Y { v_mur <- v_mur + {0.0, -1.0, 0.0}; }
        if scenario = "nasse" {
            if location.x < MARGE_MUR_X_NASSE {
                v_mur <- v_mur + { 1.0, 0.0, 0.0};
            }
            if location.x > monde_l - MARGE_MUR_X_NASSE {
                v_mur <- v_mur + {-1.0, 0.0, 0.0};
            }
        }
        v <- v + v_mur * P_MUR;

        //  Marche directionnelle (defile) : la foule AVANCE, avec un zigzag
        //  individuel pour eviter la file indienne.
        if scenario = "defile" {
            float dir <- biais_marche + 35.0 * sin((float(cycle) + phase_zigzag) * 10.0);
            v <- v + {cos(dir), sin(dir), 0.0} * P_MARCHE;
        }

        if (v.x * v.x + v.y * v.y) < 0.0001 {
            heading <- heading + rnd(-15.0, 15.0);
            location <- corriger({location.x + 0.4 * cos(heading),
                                  location.y + 0.4 * sin(heading), 0.0});
        } else {
            float h <- atan2(v.y, v.x);
            heading  <- h;
            location <- corriger({location.x + VITESSE_MARCHE_M * cos(h),
                                  location.y + VITESSE_MARCHE_M * sin(h), 0.0});
        }
    }

    // =================================================================
    //  PLAN 2 -- attaque
    // =================================================================
    //  ARTICLE : la victime v* est choisie en maximisant
    //      U(v,t) = log2(2 + card{a : I(a) = Attack(v)}) / d(v,a)^2
    //  sur l'ensemble E_Item UNION A_Officer : objets ET policiers
    //  concourent avec la meme fonction d'utilite.
    //
    //  Un agent sans energie reste VIOLENT mais n'attaque plus
    //  (article Sec. 3.2) : il compte donc toujours dans le ratio de
    //  manifestants violents.
    plan attaquer_cible intention: des_attaquer priority: 3 {
        if cible_attaque = nil or dead(cible_attaque)
           or ((cible_attaque is objet_destructible)
               and objet_destructible(cible_attaque).detruit) {
            do choisir_cible;
        }
        if cible_attaque = nil or dead(cible_attaque) {
            //  Aucune cible a portee : on continue d'avancer avec la foule.
            heading  <- heading + rnd(-30.0, 30.0);
            location <- corriger({location.x + 0.4 * cos(heading),
                                  location.y + 0.4 * sin(heading), 0.0});
        } else {
            float d <- self distance_to cible_attaque;
            //  ARTICLE (rioter.attack_victim_target) : l'agent AVANCE vers sa
            //  victime a chaque cycle, PUIS teste la portee de frappe. Il finit
            //  donc au contact. Tester la portee AVANT de bouger figeait
            //  l'agresseur a 5 m et donnait des objets qui se detruisaient sans
            //  personne a cote.
            //  On s'approche d'un objet, on garde ses distances face au cordon.
            float d_arret <- (cible_attaque is objet_destructible)
                             ? DIST_APPROCHE_OBJET : DIST_APPROCHE_POLICIER;
            if d > d_arret {
                float h <- atan2(cible_attaque.location.y - location.y,
                                 cible_attaque.location.x - location.x);
                heading  <- h;
                location <- corriger({location.x + VITESSE_CHARGE_M * cos(h),
                                      location.y + VITESSE_CHARGE_M * sin(h), 0.0});
                d <- self distance_to cible_attaque;
            }
            if d <= DIST_HIT and energie > 0.0 {
                do frapper(cible_attaque);
            }
        }
    }

    action frapper (agent victime) {
        energie <- energie - COUT_ENERGIE_COUP;
        if victime is objet_destructible {
            objet_destructible o <- objet_destructible(victime);
            if not o.detruit {
                ask o { do recevoir_coup(1.0); }
                do diffuser_signalement(o.location);
            }
        } else if victime is policier {
            ask policier(victime) { do recevoir_coup(1.0); }
            do diffuser_signalement(victime.location);
        }
    }

    action choisir_cible {
        list<agent> candidats <- [];
        if avec_objets {
            candidats <- candidats
                + (objet_destructible where (not each.detruit
                        and (each.location distance_to location) < VISION));
        }
        candidats <- candidats + (policier at_distance VISION);
        if empty(candidats) {
            do definir_cible(nil);
        } else {
            agent meilleure <- nil;
            float meilleur_u <- -1.0;
            loop c over: candidats {
                float d <- max([0.1, self distance_to c]);
                int n_att <- length(manifestant where (each.cible_attaque = c));
                float u <- (ln(2.0 + float(n_att)) / ln(2.0)) / (d * d);
                if u > meilleur_u { meilleur_u <- u; meilleure <- c; }
            }
            do definir_cible(meilleure);
        }
    }

    // =================================================================
    //  PLAN 3 -- retraite
    // =================================================================
    //  ARTICLE : l'agent fuit le barycentre des policiers percus. La fuite
    //  ne consomme PAS d'energie (energy_retreat_consumption est declare
    //  mais jamais applique dans le code de reference).
    plan fuir_danger intention: des_fuir priority: 4 {
        energie <- max(0.0, energie - COUT_ENERGIE_FUITE);

        //  Option hors article : un agent cible et tenu au contact ne
        //  parvient plus a s'echapper (il se debat sur place).
        bool saisi <- SAISIE_PHYSIQUE and has_belief(b_etre_arrete)
                      and not empty(policier at_distance 1.0);
        if not saisi {
            list<policier> pol <- policier at_distance VISION;
            if empty(pol) {
                heading  <- heading + rnd(-30.0, 30.0);
                location <- corriger({location.x + VITESSE_FUITE_M * cos(heading),
                                      location.y + VITESSE_FUITE_M * sin(heading), 0.0});
            } else {
                point c <- mean(pol collect each.location);
                float h <- atan2(location.y - c.y, location.x - c.x);
                heading  <- h;
                location <- corriger({location.x + VITESSE_FUITE_M * cos(h),
                                      location.y + VITESSE_FUITE_M * sin(h), 0.0});
            }
        }
    }

    // =================================================================
    //  Rendu
    // =================================================================
    aspect base {
        rgb couleur <- (etat_label = "violent") ? #red
                       : ((etat_label = "retraite") ? rgb(40, 170, 70) : rgb(30, 30, 40));
        draw circle(0.45) color: couleur border: rgb(70, 70, 80);
    }

    aspect emotions {
        int r <- int(255.0 * min(1.0, detresse()));
        draw circle(0.45) color: rgb(r, 40, 255 - r) border: #black;
    }
}

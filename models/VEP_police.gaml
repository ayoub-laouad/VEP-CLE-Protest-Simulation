/**
* Name:        VEP_police
* Projet:      VEP-Police_BEN-Active
* Description: Forces de l'ordre. Trois especes :
*                - policier          : agent BDI/BEN individuel
*                - equipe            : couche tactique (formation, dispatch)
*                - unite_arrestation : agent ephemere, une interpellation
*
* Correspondance modele de reference : police_officer / team / arrest_team.
*
* CONTRIBUTION PFE : en mode BEN (mode_police = 1), le policier possede une
* dynamique emotionnelle propre -- stress (sigma), colere (gamma),
* agressivite (alpha) et seuil individuel de derapage (theta_p) -- absente
* du modele de reference, ou la police est un dispositif purement reactif.
* En mode BASE (mode_police = 0), sigma = gamma = alpha = 0 et le dispatch
* redevient strictement reactif : on reproduit alors Rosenberger 2025.
*/

model VEP_police

import "VEP_environnement.gaml"
import "VEP_foule.gaml"


// =====================================================================
//  POLICIER
// =====================================================================
species policier schedules: [] skills: [moving] control: simple_bdi {

    // ---- Affiliation et position -------------------------------------
    equipe            equipe_affiliee   <- nil;
    unite_arrestation unite_courante    <- nil;
    point             position_assignee <- nil;
    point             position_origine  <- nil;
    bool              pret_a_intervenir <- true;
    string            etat_label_p      <- "attente";

    // ---- Personnalite OCEAN ------------------------------------------
    bool  use_emotions_architecture <- true;
    bool  use_personality           <- true;
    float openness          <- gauss(0.50, 0.10);
    float conscientiousness <- min(1.0, max(0.0, gauss(0.70, 0.10)));
    float agreeableness     <- gauss(0.50, 0.10);
    float extroversion      <- gauss(0.50, 0.10);
    float neurotism         <- gauss(0.35, 0.10);

    // ---- Dynamique emotionnelle (contribution PFE) --------------------
    float sigma         <- 0.0;   // stress          (Feld 1970)
    float gamma         <- 0.0;   // colere          (empathie collegiale)
    float alpha         <- 0.0;   // agressivite figee au moment de l'ordre
    float alpha_courant <- 0.0;   // agressivite recalculee chaque cycle
    float theta_p       <- min(1.0, max(0.0, gauss(THETA_MEAN, THETA_ECART)));

    // ---- Etat physique ------------------------------------------------
    float resistance <- 1000.0;   // ARTICLE : les policiers ne meurent jamais
    int   nb_coups_recus <- 0;

    // ---- Cible et signalements ---------------------------------------
    manifestant cible_effective    <- nil;
    bool        ordre_etait_passif <- false;
    list<manifestant> violents_signales <- [];

    // =================================================================
    //  Init
    // =================================================================
    init {
        do add_desire(des_tenir_pos, 1.0);
        do add_belief(b_etat_attente);
    }

    // =================================================================
    //  Reception de messages
    // =================================================================
    action signaler_violent (manifestant v) {
        if v != nil and not dead(v) and not (violents_signales contains v) {
            violents_signales <- violents_signales + [v];
        }
    }

    action recevoir_coup (float degats) {
        resistance     <- resistance - degats;
        nb_coups_recus <- nb_coups_recus + 1;
        if not has_belief(b_blesse) { do add_belief(b_blesse); }
    }

    float calculer_alpha {
        return W_SIGMA * sigma + W_GAMMA * gamma + W_C * (1.0 - conscientiousness);
    }

    //  Appele par l'equipe lors du dispatch.
    action recevoir_ordre (manifestant cible, bool cible_passive) {
        alpha              <- calculer_alpha();
        cible_effective    <- cible;
        ordre_etait_passif <- cible_passive;
        if has_belief(b_etat_attente)          { do remove_belief(b_etat_attente); }
        if not has_belief(b_etat_intervention) { do add_belief(b_etat_intervention); }
        etat_label_p <- "intervention";
    }

    //  Appele quand l'unite se dissout.
    action retour_attente {
        cible_effective    <- nil;
        ordre_etait_passif <- false;
        alpha              <- 0.0;
        //  Feld 1970 : la tension accumulee se libere dans l'action.
        sigma <- sigma * FACTEUR_DECHARGE;
        gamma <- gamma * FACTEUR_DECHARGE;
        if has_belief(b_etat_intervention) { do remove_belief(b_etat_intervention); }
        if not has_belief(b_etat_attente)  { do add_belief(b_etat_attente); }
        etat_label_p <- "attente";
    }

    action confiner {
        float ymin <- y_route_min - 1.5;
        float ymax <- y_route_max + 1.5;
        float nx <- location.x;
        float ny <- min([ymax, max([ymin, location.y])]);
        if scenario = "nasse" {
            nx <- min([monde_l - 2.2, max([2.2, nx])]);
        } else {
            if nx < 0.0      { nx <- nx + monde_l; }
            if nx >= monde_l { nx <- nx - monde_l; }
        }
        location <- {nx, ny, 0.0};
    }

    // =================================================================
    //  REFLEXE 1 -- perception
    // =================================================================
    reflex percevoir {
        violents_signales <- violents_signales where (each != nil and not dead(each));

        list<manifestant> vus <- [];
        if DETECTION_PAR_ACTE {
            vus <- violents_signales;
        } else {
            vus <- (manifestant at_distance VISION) where (each.etat_label = "violent");
        }
        do poser_croyance_p(b_violent_percu, not empty(vus));

        list<policier> en_difficulte <- (policier at_distance VISION) where (
            each != self and each.etat_label_p = "intervention"
            and each.cible_effective != nil and not dead(each.cible_effective)
            and (each distance_to each.cible_effective) > DIST_ARREST);
        do poser_croyance_p(b_collegue_difficulte, not empty(en_difficulte));
    }

    action poser_croyance_p (predicate p, bool valeur) {
        if valeur and not has_belief(p) { do add_belief(p); }
        if not valeur and has_belief(p) { do remove_belief(p); }
    }

    // =================================================================
    //  REFLEXE 2 -- dynamique emotionnelle (CONTRIBUTION PFE)
    // =================================================================
    //   sigma(t+1) = clip( sigma + K_SIGMA * V + K_PRESSION * P - R_SIGMA * sigma )
    //   gamma(t+1) = clip( gamma + K_GAMMA * A               - R_GAMMA * gamma )
    //   alpha      = W_SIGMA * sigma + W_GAMMA * gamma + W_C * (1 - conscienciosite)
    //
    //   V : manifestants violents percus       (menace directe)
    //   P : manifestants au contact du cordon  (Feld 1970, tension de la
    //       confrontation prolongee -- indispensable en nasse ou la foule
    //       peut rester calme tout en pressant physiquement la ligne)
    //   A : collegues en difficulte            (empathie / colere collegiale)
    reflex dynamique_emotionnelle {
        if not MODE_BEN {
            //  MODE BASE : la police de l'article n'a pas d'etat emotionnel.
            sigma <- 0.0;
            gamma <- 0.0;
            alpha_courant <- 0.0;
        } else {
            //  V est lu sur la PERCEPTION du comportement violent, et non sur
            //  la liste des signalements. Deux raisons :
            //   - psychologique : le stress nait de ce que l'agent VOIT, pas
            //     d'un rapport formel ;
            //   - technique : `violents_signales` est purgee par l'equipe a
            //     chaque cycle (fidelite a team.forget_violent_offenders), donc
            //     quasiment toujours vide au moment ou le policier joue.
            //  Le DISPATCH, lui, reste fonde sur l'acte signale : perception
            //  emotionnelle et decision tactique sont ainsi decouplees.
            int V <- length((manifestant at_distance VISION)
                            where (each.etat_label = "violent"));
            int A <- length((policier at_distance VISION) where (
                        each != self and each.etat_label_p = "intervention"
                        and each.cible_effective != nil and not dead(each.cible_effective)
                        and (each distance_to each.cible_effective) > DIST_ARREST));
            int P <- min(10, length(manifestant at_distance DIST_PRESSION));

            sigma <- max([0.0, min([1.0, sigma + K_SIGMA * float(V)
                                    + K_PRESSION * float(P) - R_SIGMA * sigma])]);
            gamma <- max([0.0, min([1.0, gamma + K_GAMMA * float(A)
                                    - R_GAMMA * gamma])]);
            alpha_courant <- calculer_alpha();

            if sigma >= SEUIL_EMOTION_BEN_POL { do add_emotion(em_stress_pol); }
            if gamma >= SEUIL_EMOTION_BEN_POL { do add_emotion(em_colere_pol); }
        }
    }

    // =================================================================
    //  REFLEXE 3 -- reprise de disponibilite (garde-fou)
    // =================================================================
    //  `pret_a_intervenir` n'etait remis a vrai que dans le plan
    //  `revenir_a_position`. Si ce plan ne s'executait pas jusqu'au bout -- en
    //  defile, un policier qui avait franchi la couture torique poursuivait sa
    //  position d'origine par le chemin direct et pouvait boucler
    //  indefiniment -- le policier restait indisponible A VIE.
    //  Mesure : `nb_pol_dispo` tombait de 20 a 7,8 en moyenne (minimum 3), donc
    //  la moitie de l'effectif etait inerte, et le rythme d'arrestation
    //  s'effondrait au fil du run (18,9 puis 4,4 pour mille cycles) -- une
    //  regulation apparente qui n'etait qu'une fuite d'effectif.
    //
    //  Deux voies de retour a la disponibilite :
    //    - etre revenu a moins de 2 m de sa position d'origine ;
    //    - ou n'avoir ete rattache a aucune unite depuis DELAI_REPRISE cycles.
    int cycles_hors_unite <- 0;

    reflex reprise_disponibilite when: (unite_courante = nil) {
        if pret_a_intervenir {
            cycles_hors_unite <- 0;
        } else {
            cycles_hors_unite <- cycles_hors_unite + 1;
            bool revenu <- (position_origine != nil)
                           and ((self distance_to position_origine) < 2.0);
            if revenu or cycles_hors_unite > DELAI_REPRISE {
                pret_a_intervenir <- true;
                cycles_hors_unite <- 0;
                if position_origine != nil { position_assignee <- position_origine; }
                if not has_desire(des_tenir_pos) { do add_desire(des_tenir_pos, 1.0); }
            }
        }
    }

    // =================================================================
    //  REFLEXE 4 -- posture d'apaisement (EXTENSION PFE)
    // =================================================================
    //  L'article note qu'aucun evenement ne declenche d'emotion positive et
    //  laisse la question ouverte. On modelise ici la desescalade : un
    //  policier peu agite, non engage dans une interpellation et au contact
    //  de la foule adopte une posture d'apaisement qui procure un
    //  SOULAGEMENT aux manifestants proches (EmP > 0 dans l'equation de L).
    //  Reference : Reicher & Stott (ESIM) -- la police facilitatrice
    //  desamorce l'identite conflictuelle de la foule.
    reflex posture_apaisement when: AVEC_DESESCALADE and MODE_BEN {
        bool apaisant <- (unite_courante = nil)
                         and (alpha_courant < SEUIL_ALPHA_DESESCALADE * theta_p);
        if apaisant {
            loop m over: (manifestant at_distance PORTEE_DESESCALADE) {
                ask m { do emo_soulagement; }
            }
        }
    }

    // =================================================================
    //  PLANS
    // =================================================================
    plan tenir_formation intention: des_tenir_pos priority: 1 {
        if position_assignee != nil {
            float d <- self distance_to position_assignee;
            if d > 0.4 {
                do goto target: position_assignee speed: VITESSE_MARCHE_P;
            } else {
                do wander speed: 0.12 amplitude: 5.0;
                if position_origine != nil
                   and (self distance_to position_origine) > 1.0 {
                    do goto target: position_origine speed: 0.8;
                }
            }
            do confiner;
        }
    }

    //  ARTICLE : le policier abandonne l'interpellation s'il s'eloigne de
    //  plus de P_dmax_my_position_team (20 m) de sa position de formation.
    //  C'est ce garde-fou qui limite le nombre d'arrestations et permet aux
    //  comportements violents de s'accumuler.
    plan proteger_secteur intention: des_proteger priority: 5 {
        bool invalide <- (unite_courante = nil or dead(unite_courante)
                          or unite_courante.cible = nil
                          or dead(unite_courante.cible));
        if invalide {
            do abandonner_intervention;
        } else {
            do goto target: unite_courante.cible.location speed: VITESSE_CHARGE_P;
            do confiner;
            if position_origine != nil
               and (self distance_to position_origine) > DIST_ABANDON_POSITION {
                ask unite_courante { do retirer_membre(myself); }
                do abandonner_intervention;
            }
        }
    }

    action abandonner_intervention {
        if has_belief(b_en_arrestation) { do remove_belief(b_en_arrestation); }
        do remove_intention(des_proteger, true);
        unite_courante <- nil;
        do add_desire(des_revenir_pos, 3.0);
        do retour_attente;
    }

    plan revenir_a_position intention: des_revenir_pos priority: 3 {
        if position_origine != nil {
            do goto target: position_origine speed: 1.3;
            do confiner;
            if (self distance_to position_origine) < 0.6 {
                position_assignee <- position_origine;
                do remove_intention(des_revenir_pos, true);
                if not has_desire(des_tenir_pos) { do add_desire(des_tenir_pos, 1.0); }
                pret_a_intervenir <- true;
            }
        }
    }

    //  Repli : prevu pour l'extension "facteurs doctrinaires" (Feld 1970).
    plan se_replier intention: des_se_replier priority: 4 {
        if equipe_affiliee != nil {
            do goto target: equipe_affiliee.centre_secteur speed: 0.8;
            do confiner;
            if (self distance_to equipe_affiliee.centre_secteur) < 3.0 {
                do remove_intention(des_se_replier, true);
                do add_desire(des_revenir_pos, 3.0);
            }
        }
    }

    // =================================================================
    //  Rendu
    // =================================================================
    aspect base {
        rgb couleur <- has_belief(b_en_arrestation) ? rgb(240, 140, 30)
                       : (MODE_BEN and alpha_courant >= theta_p ? rgb(180, 0, 140)
                          : rgb(30, 60, 160));
        draw triangle(1.6) color: couleur border: #black rotate: heading - 90;
    }

    aspect agressivite {
        int r <- int(255.0 * min(1.0, alpha_courant));
        draw triangle(1.6) color: rgb(r, 60, 200 - int(0.7 * float(r)))
             border: #black rotate: heading - 90;
    }
}


// =====================================================================
//  UNITE D'ARRESTATION -- agent ephemere
// =====================================================================
species unite_arrestation schedules: [] {
    manifestant    cible               <- nil;
    bool           cible_etait_passive <- false;
    list<policier> membres_unite       <- [];
    equipe         equipe_parent       <- nil;
    int            contributions       <- 0;
    int            cycle_creation      <- 0;
    bool           terminee            <- false;
    float          alpha_leader        <- 0.0;

    //  Cone de perception de l'unite (article : arrest_team.to_target_cone).
    //  Origine = membre le plus proche de la cible ; cap = direction de la cible.
    point cone_origine <- {0.0, 0.0, 0.0};
    float cone_cap     <- 0.0;

    bool engagee { return (cycle - cycle_creation) >= int(DELAI_ENGAGEMENT); }

    action retirer_membre (policier p) {
        membres_unite <- membres_unite - p;
    }

    reflex maj_cone when: not terminee {
        list<policier> actifs <- membres_unite where (
            each != nil and not dead(each) and each.unite_courante = self);
        if cible != nil and not dead(cible) and not empty(actifs) {
            policier p0 <- actifs with_min_of (each distance_to cible);
            cone_origine <- p0.location;
            cone_cap     <- atan2(cible.location.y - p0.location.y,
                                  cible.location.x - p0.location.x);
        }
    }

    reflex progresser when: not terminee {
        list<policier> actifs <- membres_unite where (
            each != nil and not dead(each) and each.unite_courante = self);

        if cible = nil or dead(cible) {
            do dissoudre(false);
        } else if empty(actifs) {
            do dissoudre(false);
        } else if (cycle - cycle_creation) > DUREE_MAX_UNITE {
            do dissoudre(false);
        } else {
            //  ARTICLE : l'unite se dissout des que le membre le plus proche
            //  perd la cible de vue (> 7 m). C'est ce garde-fou -- et non un
            //  delai -- qui empeche les poursuites interminables.
            policier plus_proche <- actifs with_min_of (each distance_to cible);
            float dmin <- plus_proche distance_to cible;
            if dmin > DIST_PERTE_CIBLE {
                do dissoudre(false);
            } else if engagee() {
                loop p over: actifs {
                    if (p distance_to cible) < DIST_ARREST {
                        contributions <- contributions + 1;
                    }
                }
                if contributions >= RESIST_ARRESTATION { do terminer_arrestation; }
            }
        }
    }

    action terminer_arrestation {
        if cible != nil and not dead(cible) { ask cible { do die; } }
        nb_arrestations <- nb_arrestations + 1;
        if cible_etait_passive {
            nb_arrestations_indues <- nb_arrestations_indues + 1;
        }
        do dissoudre(true);
    }

    //  arrestation_effectuee = false et leader peu agressif => desengagement
    //  volontaire : les temoins percoivent une desescalade.
    action dissoudre (bool arrestation_effectuee) {
        if AVEC_DESESCALADE and MODE_BEN and not arrestation_effectuee
           and alpha_leader < SEUIL_ALPHA_DESESCALADE {
            nb_desengagements <- nb_desengagements + 1;
            loop m over: (manifestant where (
                    (each.location distance_to cone_origine) < PORTEE_DESESCALADE)) {
                ask m { do emo_soulagement; }
            }
        }
        loop p over: membres_unite {
            if p != nil and not dead(p) {
                ask p {
                    if has_belief(b_en_arrestation) { do remove_belief(b_en_arrestation); }
                    if has_desire(des_proteger)     { do remove_desire(des_proteger); }
                    do remove_intention(des_proteger, true);
                    do add_desire(des_revenir_pos, 4.0);
                    unite_courante <- nil;
                    do retour_attente;
                }
            }
        }
        terminee <- true;
        do die;
    }

    aspect base {
        if cible != nil and not dead(cible) {
            draw circle(1.2) at: cible.location color: rgb(0, 0, 0, 0)
                 border: rgb(160, 20, 20);
        }
    }
}


// =====================================================================
//  EQUIPE -- couche tactique
// =====================================================================
species equipe schedules: [] {
    string formation_type <- "cordon";
    int    indice_equipe  <- 0;
    point  centre_secteur <- {0.0, 0.0, 0.0};
    list<policier>          membres        <- [];
    list<unite_arrestation> unites_actives <- [];

    //  Conditions de declenchement (mode BEN uniquement)
    bool cond_A <- false;   // vandalisation observee      (Nassauer 2019, ch. 5)
    bool cond_B <- false;   // atteinte a un policier      (Della Porta & Reiter 1998)
    bool cond_C <- false;   // masse critique de violents  (Della Porta 2013)
    int  dur_A <- 0;
    int  dur_B <- 0;
    int  dur_C <- 0;
    bool en_intervention   <- false;
    int  cooldown_ordre    <- 0;
    int  cooldown_derapage <- 0;

    // -----------------------------------------------------------------
    //  Perception partagee de l'equipe
    // -----------------------------------------------------------------
    list<policier> membres_actifs {
        return membres where (each != nil and not dead(each));
    }

    //  Violents connus de l'equipe. Selon DETECTION_PAR_ACTE :
    //   - true  : union des signalements recus par les membres (article),
    //   - false : manifestants dans l'etat violent vus par un membre (v19).
    list<manifestant> violents_detectes {
        list<policier> actifs <- membres_actifs();
        list<manifestant> res <- [];
        if DETECTION_PAR_ACTE {
            loop p over: actifs {
                loop v over: p.violents_signales {
                    if not dead(v) and not (res contains v) { res <- res + v; }
                }
            }
        } else {
            loop m over: (manifestant where (each.etat_label = "violent")) {
                bool vu <- false;
                loop p over: actifs {
                    if not vu and (m distance_to p) < VISION { vu <- true; }
                }
                if vu { res <- res + m; }
            }
        }
        return res;
    }

    list<manifestant> manifestants_vus {
        list<policier> actifs <- membres_actifs();
        list<manifestant> res <- [];
        loop m over: manifestant {
            bool vu <- false;
            loop p over: actifs {
                if not vu and (m distance_to p) < VISION { vu <- true; }
            }
            if vu { res <- res + m; }
        }
        return res;
    }

    list<objet_destructible> objets_detruits_vus {
        list<policier> actifs <- membres_actifs();
        list<objet_destructible> res <- [];
        loop o over: (objet_destructible where (each.detruit)) {
            bool vu <- false;
            loop p over: actifs {
                if not vu and (o.location distance_to p.location) < VISION { vu <- true; }
            }
            if vu { res <- res + o; }
        }
        return res;
    }

    // -----------------------------------------------------------------
    //  Reflexe principal : evaluation puis dispatch
    // -----------------------------------------------------------------
    reflex gerer_arrestations {
        unites_actives <- unites_actives where (
            each != nil and not dead(each) and not each.terminee);

        list<manifestant> violents <- violents_detectes();
        list<manifestant> vus      <- manifestants_vus();
        float tension <- empty(vus) ? 0.0
                         : (float(length(violents)) / float(length(vus)));

        //  --- Conditions A / B / C ---
        cond_A <- length(objets_detruits_vus()) >= N_SEUIL_OBJETS;
        cond_B <- false;
        //  1.4.2 : distances point a point ici aussi (cf. dispatcher).
        loop v over: violents {
            if not cond_B and v != nil and not dead(v) and v.location != nil {
                point p_v <- v.location;
                loop p over: membres_actifs() {
                    if not cond_B and p != nil and not dead(p) and p.location != nil
                       and (p.location distance_to p_v) < D_CONTACT { cond_B <- true; }
                }
            }
        }
        cond_C <- tension >= RHO_SEUIL;
        //  Les compteurs de duree sont DECREMENTES et non remis a zero : une
        //  condition qui retombe un cycle isole ne doit pas annuler tout le
        //  delai hierarchique deja ecoule. Sans cela, en nasse, la tension
        //  fluctue trop pour tenir 30 cycles consecutifs et la police
        //  n'intervient jamais (observe : 0 arrestation en 510 cycles).
        dur_A <- cond_A ? dur_A + 1 : max([0, dur_A - 2]);
        dur_B <- cond_B ? dur_B + 1 : max([0, dur_B - 2]);
        dur_C <- cond_C ? dur_C + 1 : max([0, dur_C - 2]);

        int dec <- (tension < SEUIL_BAS) ? 4 : 1;
        if cooldown_ordre > 0    { cooldown_ordre <- max([0, cooldown_ordre - dec]); }
        if cooldown_derapage > 0 { cooldown_derapage <- cooldown_derapage - 1; }

        bool declenche <- false;

        if not MODE_BEN {
            //  ---- MODE BASE : dispatch strictement reactif (article) ----
            declenche <- not empty(violents);
        } else {
            //  ---- MODE BEN : hysteresis + delai hierarchique ------------
            if not en_intervention {
                if (tension > SEUIL_HAUT and dur_C >= DELAI_HIERARCHIQUE)
                   or (cond_A and dur_A >= DELAI_HIERARCHIQUE)
                   or cond_B {
                    en_intervention <- true;
                }
            } else if tension < SEUIL_BAS {
                en_intervention <- false;
                loop u over: (unites_actives where (each != nil and not dead(each))) {
                    ask u { do dissoudre(false); }
                }
                unites_actives <- [];
            }
            declenche <- en_intervention and cooldown_ordre <= 0;

            //  Derapage hors cadre hierarchique (Nassauer 2019 ; ESIM).
            //  Un policier dont l'agressivite depasse SON seuil individuel
            //  peut declencher une interpellation sans ordre.
            if not declenche and cooldown_ordre <= 0 and cooldown_derapage <= 0 {
                bool agressif <- not empty(membres_actifs() where (
                    each.unite_courante = nil and each.pret_a_intervenir
                    and each.alpha_courant >= each.theta_p));
                if agressif {
                    declenche <- true;
                    cooldown_derapage <- COOLDOWN_DERAPAGE;
                }
            }
            if declenche { cooldown_ordre <- COOLDOWN_ORDRE; }
        }

        if declenche { do dispatcher(violents); }

        //  ARTICLE (team.forget_violent_offenders) : la memoire tactique est
        //  purgee a chaque cycle. Seules les violences signalees DANS le
        //  cycle courant declenchent une reaction.
        if DETECTION_PAR_ACTE {
            loop p over: membres_actifs() { ask p { violents_signales <- []; } }
        }
    }

    // -----------------------------------------------------------------
    //  Dispatch d'une ou plusieurs unites d'arrestation
    // -----------------------------------------------------------------
    action dispatcher (list<manifestant> violents) {
        //  ==============================================================
        //  CORRECTIF 1.4.2 -- toutes les distances passent par des POINTS
        //  ==============================================================
        //  Symptome : `java.lang.NullPointerException ... euclidianDistanceTo
        //  ... "<parameter2>" is null`, systematique sur la cellule
        //  defile x beta = 1,0 x k_L = 1,7e-3, qui est la plus violente du
        //  plan. Une exception Java AVORTE la simulation sans ecrire sa
        //  ligne : ce sont les 21 lignes "perdues" du 6 aout.
        //
        //  Cause : `agent_a distance_to agent_b` passe par la GEOMETRIE des
        //  deux agents. Dans un cycle ou beaucoup d'unites se creent et se
        //  dissolvent, un agent peut se retrouver avec une geometrie non
        //  encore (re)construite, et GAMA leve une NPE Java que le langage
        //  ne permet pas d'intercepter. Les gardes `!= nil` et `not dead()`
        //  ne protegent pas : elles testent l'agent, pas sa geometrie.
        //
        //  Parade : on ne compare plus jamais deux agents. On capture leur
        //  `location` -- un `point`, donnee pure -- dans une variable
        //  locale, on verifie qu'elle n'est pas nulle, et on compare des
        //  points entre eux. `point distance_to point` ne touche aucune
        //  geometrie d'agent et ne peut donc pas lever cette exception.
        //  ==============================================================

        //  Deux appels a lambda SEPARES : un `where` imbrique dans un
        //  `collect` tombe sous la meme regle que le ternaire (cf. 1.4.3).
        list<unite_arrestation> u_vives <- unite_arrestation where (
                each != nil and not dead(each) and each.cible != nil
                and not dead(each.cible));
        list<manifestant> deja <- u_vives collect each.cible;

        point c_sect <- centre_secteur;
        if c_sect = nil { c_sect <- location; }

        bool continuer <- true;
        loop while: continuer {
            //  Policiers disponibles ET localisables.
            list<policier> dispos <- membres_actifs() where (
                each != nil and not dead(each) and each.location != nil
                and each.unite_courante = nil and each.pret_a_intervenir);

            //  Violents a portee du secteur -- distance point a point.
            list<manifestant> candidats <- violents where (
                each != nil and not dead(each) and each.location != nil
                and (each.location distance_to c_sect) < PORTEE_ENGAGEMENT
                and not (deja contains each));

            //  Policier en derapage : peut agir sans cible violente designee.
            policier agressif <- nil;
            if MODE_BEN and length(dispos) >= N_MIN_UNITE {
                list<policier> agr <- dispos where (each.alpha_courant >= each.theta_p);
                if not empty(agr) { agressif <- agr with_max_of (each.alpha_courant); }
            }

            if length(dispos) < N_MIN_UNITE or (empty(candidats) and agressif = nil) {
                continuer <- false;
            } else {
                manifestant designee <- nil;

                if not empty(candidats) {
                    designee <- candidats with_min_of (each.location distance_to c_sect);
                } else if agressif != nil and agressif.location != nil {
                    //  Interpellation de derapage : AU CONTACT (< 3 m).
                    //  Pas de poursuite au milieu de la foule.
                    point p_agr <- agressif.location;
                    list<manifestant> proches <- manifestant where (
                        each != nil and not dead(each) and each.location != nil
                        and (each.location distance_to p_agr) < 3.0
                        and not (deja contains each));
                    if not empty(proches) {
                        designee <- proches with_min_of (each.location distance_to p_agr);
                    }
                }

                //  ----------------------------------------------------------
                //  REGLE 1.4.3 : JAMAIS d'operateur a lambda (`with_min_of`,
                //  `with_max_of`, `sort_by`, `where`, `first_of`) a l'interieur
                //  d'un ternaire `? :` ni d'un autre operateur.
                //  GAMA evalue les arguments AVANT de choisir la branche : le
                //  corps du lambda (`each.alpha_courant`) est alors reduit a un
                //  Double, que l'operateur recoit la ou il attend une
                //  expression -> `ClassCastException: Double cannot be cast to
                //  IExpression`, qui avorte la simulation.
                //  Chaque appel a lambda est donc SEUL, en tete d'affectation,
                //  et toute conditionnelle passe par un `if` explicite.
                //  ----------------------------------------------------------
                point p_cible <- nil;
                if designee != nil { p_cible <- designee.location; }

                if designee = nil or p_cible = nil {
                    continuer <- false;
                } else {
                    list<policier> tries <- dispos sort_by (each.location distance_to p_cible);
                    list<policier> trio  <- [];
                    if length(tries) >= N_MIN_UNITE {
                        loop i from: 0 to: N_MIN_UNITE - 1 { trio <- trio + tries[i]; }
                    }

                    if empty(trio) {
                        continuer <- false;
                    } else {
                        //  `trio` est non vide (garde ci-dessus) : l'appel a
                        //  `with_max_of` est seul, sans ternaire autour.
                        policier leader <- trio with_max_of (each.alpha_courant);
                        float    a_lead <- 0.0;
                        point    p_lead <- nil;
                        if leader != nil {
                            a_lead <- leader.alpha_courant;
                            p_lead <- leader.location;
                        }

                        manifestant cible_finale <- designee;
                        bool passive <- false;

                        //  DERAPAGE : au-dela de son seuil, le policier ne vise
                        //  plus la cible designee mais le manifestant le plus
                        //  proche de lui, violent ou non. Si celui-ci est
                        //  pacifique, l'arrestation est comptee comme INDUE.
                        if MODE_BEN and leader != nil and p_lead != nil
                           and a_lead >= leader.theta_p {
                            list<manifestant> autour <- manifestant where (
                                each != nil and not dead(each) and each.location != nil
                                and (each.location distance_to p_lead) < VISION
                                and not (deja contains each));
                            if not empty(autour) {
                                cible_finale <- autour with_min_of (each.location distance_to p_lead);
                                passive <- (cible_finale.etat_label != "violent");
                            }
                        }

                        equipe            moi   <- self;
                        manifestant       cf    <- cible_finale;
                        bool              pf    <- passive;
                        float             al    <- a_lead;
                        point             p_cf  <- nil;
                        if cf != nil { p_cf <- cf.location; }
                        unite_arrestation nouvelle <- nil;

                        if cf != nil and not dead(cf) and p_cf != nil {
                            create unite_arrestation {
                                cible               <- cf;
                                cible_etait_passive <- pf;
                                membres_unite       <- trio;
                                equipe_parent       <- moi;
                                cycle_creation      <- cycle;
                                alpha_leader        <- al;
                                cone_origine        <- p_cf;
                                loop p over: membres_unite {
                                    p.unite_courante    <- self;
                                    p.pret_a_intervenir <- false;
                                    ask p {
                                        if has_desire(des_tenir_pos)   { do remove_desire(des_tenir_pos); }
                                        if has_desire(des_revenir_pos) { do remove_desire(des_revenir_pos); }
                                        do add_belief(b_en_arrestation);
                                        do add_desire(des_proteger, 5.0);
                                        do recevoir_ordre(cf, pf);
                                    }
                                }
                                nouvelle <- self;
                            }
                        }

                        if nouvelle != nil {
                            unites_actives <- unites_actives + [nouvelle];
                            deja           <- deja + [cible_finale];
                        }

                        //  ARTICLE (team.consider_dispatching_arrest_team) :
                        //  l'equipe ne depeche QU'UNE unite par cycle, quel que
                        //  soit le nombre de violents detectes. Sans cette
                        //  limite, une equipe pouvait creer trois a six unites
                        //  dans le meme cycle et la foule fondait : 150 a 210
                        //  arrestations par simulation contre 0 a 45 dans
                        //  l'article.
                        continuer <- false;
                    }
                }
            }
        }
    }

    aspect base {
        draw circle(0.35) at: centre_secteur color: rgb(200, 200, 210)
             border: rgb(90, 90, 100);
    }
}

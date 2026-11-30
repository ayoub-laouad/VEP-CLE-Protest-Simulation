/**
 * VEP — Violence Emergence in Protests (v4.0)
 *
 * Sujet PFE   : Modelisation et simulation multi-agents de l'emergence
 *               de la violence dans des manifestations.
 * Encadrants  : Julien Saunier (LITIS Rouen) & Gregory Bonnet (GREYC Caen).
 * Auteur      : Ayoub Laouad.
 *
 * Reference   : Rosenberger / Saunier / Sabouret 2024-2025 (depot
 *               github.com/julien-rsbrg/ModelViolenceEmergenceInProtests
 *               et JFSMA 2025).
 *
 * ============================================================
 *  NOUVEAUTES v4.0 - INTEGRATION ALGORITHME POLICIER V2
 * ============================================================
 *
 *  Objet : brancher la modelisation theorique des forces de l'ordre
 *  (cf. THEORIE_COMPLETE.md §4 et §5) sur le clone VEP v3.5.
 *
 *  Point clef demande par l'auteur :
 *    "Respecter la solution ou l'attente de l'ordre cumule des
 *     parametres au lieu d'intervenir des qu'un violent est vu."
 *
 *  [POLICIER - algorithme V2, §4]
 *    Architecture BEN complete : BDI + emotions BEN + personnalite
 *    OCEAN. On ajoute par-dessus :
 *      - Deux etats : "attente" (defaut) et "intervention".
 *      - Variables cumulatives stress sigma et colere gamma :
 *           sigma += k_sigma * V^t(p) - r_sigma * sigma
 *           gamma += k_gamma * A^t(p) - r_gamma * gamma
 *        OU V^t = nb violents percus, A^t = nb collegues en
 *        intervention difficile percus.
 *      - L'accumulation est PERMANENTE, dans les deux etats. Pas
 *        de reset entre ordres : c'est ce qui modelise la tension
 *        qui monte pendant l'attente.
 *      - Agressivite alpha = w_s sigma + w_g gamma + w_C (1-C).
 *      - Au moment de l'ordre :
 *           alpha < theta_p  -> cible designee (violent)
 *           alpha >= theta_p -> manifestant le plus proche
 *                              (peut etre passif -> Trouillard 2022)
 *
 *  [EQUIPE - declenchement V2, §5]
 *    Plus de dispatch inconditionnel. Trois conditions disjonctives :
 *      A) vandalisme    : nb_obj_detruits >= N_SEUIL   (Nassauer 2019)
 *      B) atteinte cop  : d(violent, policier) < d_contact (Della Porta 1998)
 *      C) masse crit.   : ratio violents/total >= rho  (Della Porta 2013)
 *    Aucun ordre tant qu'aucune condition n'est satisfaite. La
 *    latence laisse sigma/gamma s'accumuler.
 *
 *  [UNITE D'ARRESTATION]
 *    cible_designee (par equipe) vs cible (effective). Trace
 *    cible_passive_a_arrestation -> compteur nb_arrestations_passives.
 *
 *  Boucle de causalite circulaire (Nassauer 2016) : les arrestations
 *  passives font chuter L_p chez les voisins (mecanisme social_liking
 *  par policier deja en place v3.5), donc plus de basculements violents,
 *  donc plus de stress policier, donc plus d'arrestations passives.
 *
 * ============================================================
 *  HISTORIQUE - CHANGEMENTS v3.5 (encadrants 19 mai 2026)
 * ============================================================
 *
 *  Diagnostic des resultats v3.4 (cf. screenshots transmis) :
 *  - Nasse  : ~170/200 arrestations, violents quasi-invisibles
 *             sur la courbe (red ~ 0), pas de "vague" de violence.
 *  - Defile : meme symptome, et compression visuelle du couloir.
 *
 *  Cause racine : les parametres model avaient ete tordus dans le
 *  mauvais sens (T_v ~ U(0.30,0.60), grievance ~ U(0.15,0.55),
 *  k_liking = 8e-3) ce qui inverse le mecanisme du papier. Dans le
 *  papier le SEUIL EST FIXE A 1.0 et c'est le LIKING qui evolue dans
 *  le temps pour amorcer la violence. Resultat de l'inversion : les
 *  agents basculent en violent immediatement (G > seuil au demarrage)
 *  et sont arretes avant qu'on les voie. Aucune phase de "tension
 *  building" (Nassauer) n'apparait dans les courbes.
 *
 *  Corrections appliquees en v3.5 (alignement strict sur le depot
 *  de reference, simulations/.../simulation_*_manual.gaml) :
 *
 *  [PARAMETRES]
 *    grievance     : U(0.15, 0.55)  ->  U(0, 1)   (heterogeneite max)
 *    risk_aversion : U(0.35, 0.90)  ->  U(0, 1)
 *    attack_th     : U(0.30, 0.60)  ->  1.0       (FIXE pour tous)
 *    retreat_th    : U(0.55, 0.90)  ->  0.7       (FIXE)
 *    k_liking      : 8e-3           ->  1.7e-3    (~1h de tension)
 *    f(L) coef     : 0.8 (v3.4)     ->  0.5       (papier §3.2)
 *    RATIO_INFER.  : 2.0            ->  3.0       (Nassauer)
 *    DELAI_FUITE   : 60 cycles      ->  300       (5min, papier §4.1)
 *
 *  [MECANISMES]
 *    - Liking police : un scalaire global Lt_police -> map<policier,
 *      float> police_social_liking_with + agrege aggregated_psl.
 *      C'est le mecanisme exact de la reference (rioter.gaml l.522).
 *    - Cooldown anti-flipflop SUPPRIME. Les transitions sont gerees
 *      par les lifetimes des desirs BDI + le decay des emotions BEN.
 *    - Trigger de peur "police_proche" RETIRE de source_peur (la
 *      reference desactive any_police_officer_around). On garde les
 *      vrais triggers : intrusion proxemique, inferiorite, encerclement,
 *      ciblage par unite d'arrestation.
 *
 *  [STRUCTURE PRESERVEE]
 *    Les decisions d'environnement validees aux reunions precedentes
 *    sont CONSERVEES (ce n'etait pas la source du probleme) :
 *    - Nasse : murs uniquement gauche/droite, fermeture par barrages.
 *    - Defile : torus sur X, trottoirs en T/B.
 *    - Boids 3 regles + repulsion murs.
 *    - Arrestation : 3 policiers + delai + contributions.
 *    - Fichier unique (encadrants : "fais ta propre version plutot
 *      que de repartir direct de celle de Julien").
 *
 * ============================================================
 *  Pistes restantes (extensions PFE Feld/Lemos)
 * ============================================================
 *   (A) Facteurs doctrinaires cote police (Feld 1970) : se branche sur
 *       les beliefs/desires de l'espece policier.
 *   (B) Couplage griefs <-> legitimite percue (Lemos 2016) : l'attribut
 *       aggregated_psl est deja calcule, il reste a en faire un input
 *       du grievance dynamique.
 */

model VEP_v3


global torus: false {

    // ============================================================
    //  Parametres scenario (exposes dans l'IHM)
    // ============================================================
    string scenario       <- "nasse";   // "nasse" | "defile"
    int    nb_manifestants <- 200;
    int    nb_policiers    <- 30;       // multiple de 2 conseille (split haut/bas en nasse)
    bool   avec_contagion_emotionnelle <- true;
    bool   avec_objets     <- true;

    // ============================================================
    //  Parametres modele (cf. Rosenberger 2025 §4.1)
    // ============================================================
    //  v3.5 — RECALIBRATION COMPLETE selon le depot de reference.
    //
    //  Diagnostic v3.0..v3.4 : on cherchait a forcer l'emergence en
    //  baissant ATTACK_TH (~U(0.30, 0.60)) et en serrant grievance a
    //  U(0.15, 0.55), ce qui produit l'inverse du papier : les agents
    //  basculent sur le premier contact avec un policier, sont
    //  arretes immediatement, et on n'observe JAMAIS la phase de
    //  montee de tension. Cf. courbes : violents ~ 0 en permanence,
    //  arrestations 170/200, pas de "vague" emotionnelle.
    //
    //  Mecanisme correct du papier (§3.2, eq. 1 de l'Algorithme 1) :
    //     (G - R * P) > T_v * f(L_p)
    //  ou T_v est FIXE A 1.0 pour tout le monde. La transition est
    //  pilotee par f(L_p) qui ne baisse qu'avec le TEMPS, au fur et
    //  a mesure que les emotions negatives induites par les policiers
    //  s'accumulent. Sans cette baisse de L_p, personne ne devient
    //  violent (G < 1.0 par construction). C'est ce qui produit la
    //  phase de montee de tension de 1-3h observee par Nassauer [26].
    //
    //  Calibration appliquee (cf. simulations/.../simulation_*_manual.gaml
    //  dans le depot Rosenberger) :
    //    grievance     ~ U(0, 1)        -> heterogeneite complete
    //    risk_aversion ~ U(0, 1)        -> heterogeneite complete
    //    T_v           = 1.0 (fixe)     -> "Tv pour tous les manifestants"
    //    T_r           = 0.7 (fixe)
    //    k_liking      = 0.0017         -> ~1h pour faire baisser L a -0.5
    //    f(L) = 1 - 0.5 * |L|  (L<0)    -> max_liking_influence = 0.5
    float GRIEVANCE_MIN     <- 0.0;     // v3.5 : U(0,1) complet, comme le papier
    float GRIEVANCE_MAX     <- 1.0;
    float RISK_AV_MIN       <- 0.0;     // v3.5 : U(0,1) complet
    float RISK_AV_MAX       <- 1.0;
    float ATTACK_TH_FIXE    <- 1.0;     // v3.5 : T_v FIXE = 1.0 (papier)
    float RETREAT_TH_FIXE   <- 0.7;     // v3.5 : T_r FIXE = 0.7 (papier)

    // Constantes physiques / cognitives
    float k_epstein <- 2.3;             // Epstein 2002, civil violence
    // v3.5 : k_liking divise par ~5 (etait 8e-3, est maintenant 1.7e-3).
    // Calibration de reference : "1h de tension avant que L soit divise
    // par 2 quand le policier induit peur+tristesse en permanence".
    float k_liking  <- 1.7e-3;
    // v3.5 : facteur d'influence du liking sur le seuil de violence,
    // = max_liking_influence_to_violence dans le code de reference.
    // f(L) = 1 - LIKING_INFLUENCE * |L| * 1_{L<0}
    // Avec 0.5, le seuil passe de 1.0 (L>=0) a 0.5 (L=-1).
    float LIKING_INFLUENCE  <- 0.5;
    // v3.5 : ratio applique en violent->pacifique pour rendre la
    // sortie de l'etat violent moins facile que l'entree (papier §3.2,
    // algorithme 1, transition 2).
    float RATIO_V_TO_NEUTRAL <- 0.5;
    float emotion_decay <- 0.25;        // v3.5 : 1/4 par cycle -> emotion dure ~4 cycles (papier : "4 secondes")

    float VISION         <- 7.0;        // distance de perception (Torrens, Moussaid)
    float DIST_INTRUSION <- 1.2;        // proxemie Hall 1971 (intime)
    float DIST_ARREST    <- 0.7;        // distance d'engagement physique
    float DIST_HIT       <- 1.5;        // distance d'attaque sur objet/policier
    int   N_MIN_UNIT     <- 3;          // taille min d'une unite d'arrestation (papier §3.3)
    float DELAI_ENGAGEMENT <- 1.0;

    // v3.5 : TRANSITION_COOLDOWN supprime. Le BDI gere naturellement la
    // duree des desirs via le parametre 'lifetime' de add_desire. Le
    // cooldown manuel etait une beequille pour cacher le fait que les
    // seuils etaient trop bas (cf. bloc grievance/attack_threshold
    // ci-dessus).

    // Calibration Boids (separation/cohesion/imitation/repulsion mur)
    float BOID_SEPARATION <- 1.8;
    float BOID_COHESION   <- 2.5;
    float BOID_IMITATION  <- 3.5;
    float MARGE_MUR       <- 4.0;

    // Limites comportementales
    // v3.5 : ratio cop/manifestant remonte a 3.0 (Nassauer 2016 : c'est le
    // ratio "generalement necessaire pour une arrestation"). Etait baisse
    // a 2.0 pour declencher la peur plus tot, mais devient inutile une fois
    // qu'on suit le mecanisme de liking du papier.
    float RATIO_INFERIORITE <- 3.0;
    int   DUREE_EMOTION     <- 4;       // v3.5 : 4 cycles ~ 4s (papier "4 secondes")
    float ENERGIE_MAX       <- 300.0;
    int   DELAI_FUITE       <- 300;     // v3.5 : 5min = papier §4.1
    int   NB_OBJETS         <- 8;

    // ============================================================
    //  V4.0 - PARAMETRES POLICIER V2 (cf. THEORIE_COMPLETE §4)
    // ============================================================
    //  Dynamique cumulative de stress et colere chez le policier en
    //  attente. Calibration : §9 du document theorique. Hypotheses
    //  informees, a raffiner empiriquement.
    float K_STRESS       <- 0.05;   // accumulation par violent percu
    float K_ANGER        <- 0.05;   // accumulation par collegue en intervention
    float R_STRESS       <- 0.02;   // decroissance naturelle stress
    float R_ANGER        <- 0.02;   // decroissance naturelle colere
    float W_STRESS       <- 0.4;    // poids sigma dans alpha
    float W_ANGER        <- 0.4;    // poids gamma dans alpha
    float W_CONSC        <- 0.2;    // poids (1 - conscientiousness) dans alpha
    //  theta_p : seuil d'agressivite a partir duquel l'unite abandonne
    //  la cible designee et choisit le manifestant le plus proche
    //  (arrestation potentiellement passive - Trouillard 2022).
    float SEUIL_AGGRESS  <- 0.6;

    // ============================================================
    //  V4.0 - DECLENCHEMENT DES ORDRES (cf. THEORIE_COMPLETE §5)
    // ============================================================
    //  L'equipe transmet un ordre uniquement si au moins une des
    //  3 conditions empiriquement documentees est satisfaite.
    int   N_SEUIL_VANDALE    <- 1;     // Cond A : Nassauer 2019 ch.5
    float D_CONTACT_POLICE   <- 1.5;   // Cond B : Della Porta & Reiter 1998
    float RHO_SEUIL_VIOLENT  <- 0.10;  // Cond C : Della Porta 2013

    // ============================================================
    //  Geometrie
    // ============================================================
    // Les deux scenarios ont des proportions tres differentes :
    //   - Nasse  : rectangle VERTICAL (35 large x 75 haut). Le couloir
    //              est encadre a gauche/droite par des MURS EPAIS (4m),
    //              ferme en haut/bas par des barrages humains. C'est la
    //              configuration de la figure (b) du papier. La taille
    //              a ete augmentee v3.2 pour rendre les murs visiblement
    //              plus epais a l'ecran.
    //   - Defile : rectangle HORIZONTAL (60 long x 25 large). La rue
    //              s'etire en X (avec bouclage torus). Les trottoirs
    //              sont en haut/bas et la police escorte le long.
    float route_longueur <- (scenario = "nasse") ? 35.0 : 60.0;  // axe X
    float route_largeur  <- (scenario = "nasse") ? 75.0 : 25.0;  // axe Y
    geometry shape       <- rectangle(route_longueur, route_largeur);
    geometry zone_route  <- shape;
    geometry free_space  <- shape;   // zone navigable, mise a jour apres creation des murs

    // ============================================================
    //  Predicats BDI — manifestant
    // ============================================================
    //  3 etats mutuellement exclusifs (algorithme 1 du papier).
    predicate b_etat_pacifique <- new_predicate("etat_pacifique");
    predicate b_etat_violent   <- new_predicate("etat_violent");
    predicate b_etat_retraite  <- new_predicate("etat_retraite");

    //  Desirs : un par macro-comportement.
    predicate des_marcher  <- new_predicate("marcher_paisiblement");
    predicate des_attaquer <- new_predicate("attaquer_cible");
    predicate des_fuir     <- new_predicate("fuir_danger");
    predicate des_choisir_cible <- new_predicate("choisir_victime");

    //  Beliefs sur les evenements perçus (cf. §3.2 du papier).
    predicate b_intrusion       <- new_predicate("intrusion_policiere");
    predicate b_inferiorite     <- new_predicate("inferiorite_numerique");
    predicate b_encercle        <- new_predicate("encerclement");
    predicate b_arret_imminent  <- new_predicate("arret_imminent");
    predicate b_unjust_arrest   <- new_predicate("arrestation_injuste");
    predicate b_police_proche   <- new_predicate("police_a_proximite");

    // ============================================================
    //  Predicats BDI — policier
    // ============================================================
    //  Le policier alterne entre 3 desirs principaux. tenir_position
    //  est le defaut. proteger arrive quand on est dispatche dans une
    //  unite. revenir_position ferme la boucle quand l'unite se dissout.
    predicate des_tenir_pos       <- new_predicate("tenir_formation");
    predicate des_proteger        <- new_predicate("proteger_secteur");
    predicate des_revenir_pos     <- new_predicate("revenir_a_position");
    predicate des_se_replier      <- new_predicate("se_replier");

    predicate b_violent_percu     <- new_predicate("violent_dans_secteur");
    predicate b_en_arrestation    <- new_predicate("affecte_a_arrestation");
    predicate b_blesse            <- new_predicate("blesse_par_manifestant");

    //  V4.0 : etats explicites attente / intervention (algorithme V2
    //  symetrique a l'algorithme 1 du manifestant).
    predicate b_etat_attente      <- new_predicate("etat_attente");
    predicate b_etat_intervention <- new_predicate("etat_intervention");
    //  V4.0 : ordre formellement recu de l'equipe parente.
    predicate b_ordre_recu        <- new_predicate("ordre_arrestation_recu");

    //  V4.0 : emotions BEN cote policier. On les enregistre pour la
    //  visibilite de l'architecture BEN ; les calculs eux-memes se
    //  font sur les scalaires stress et anger pour rester aligne
    //  sur la formulation du papier §4.3.
    emotion em_stress_p   <- new_emotion("stress_policier");
    emotion em_colere_p   <- new_emotion("colere_policier");

    // ============================================================
    //  Emotions BEN
    // ============================================================
    //  Tableau 1 du papier : 4 emotions de base sur lesquelles repose
    //  la dynamique psychologique.
    emotion em_peur       <- new_emotion("peur");
    emotion em_peur_conf  <- new_emotion("peur_confirmee");
    emotion em_colere     <- new_emotion("colere");
    emotion em_tristesse  <- new_emotion("tristesse");

    // ============================================================
    //  Compteurs (utilises pour les courbes et les monitors)
    // ============================================================
    int nb_violents     <- 0;
    int nb_retraite     <- 0;
    int nb_arrestations <- 0;
    int nb_objets_detruits <- 0;
    // V4.0 : indicateur cle de la boucle de causalite circulaire.
    // Chaque arrestation d'un manifestant non-violent (etat_label
    // != "violent" au moment de la mise a mort) est comptee ici.
    int nb_arrestations_passives <- 0;
    // V4.0 : indicateur de l'activite tactique. Permet de voir
    // dans les courbes a partir de quel moment l'equipe a commence
    // a dispatcher des unites.
    int nb_ordres_emis <- 0;

    // ============================================================
    //  Bootstrap
    // ============================================================
    init {
        // Selon le scenario, on cable une geometrie differente. Tout
        // est isole dans deux actions dediees pour la lisibilite.
        if scenario = "nasse" {
            do init_nasse;
        } else {
            do init_defile;
        }
    }

    // ============================================================
    //  Construction du scenario "nasse" (kettling)
    // ============================================================
    //  Specifications encadrants :
    //   - murs ENTIERS sur les cotes gauche et droite,
    //   - PAS de murs en haut/bas : c'est la police qui ferme,
    //   - 2 equipes (haut + bas) en barrage humain compact,
    //   - manifestants au centre, ne peuvent pas franchir les murs L/R
    //     ni les barrages policiers.
    //
    //  Note importante : avec 30 policiers on alloue 15 hommes par
    //  barrage, repartis en 3 lignes de 5 sur toute la largeur de
    //  la rue (60m). Ca fait un policier tous les ~12m, ce qui suffit
    //  pour saturer la perception des manifestants proches.
    // ============================================================
    action init_nasse {
        // ---- Murs : sur les deux cotes lateraux (gauche et droite)
        // Le couloir nasse est vertical : 35m de large, 75m de haut.
        // Les "murs" sont en fait les facades des batiments qui bordent
        // la rue. Epaisseur 4m pour qu'ils soient visiblement epais a
        // l'ecran et qu'on ne puisse pas les tunneler.
        // Mur gauche  : x in [0, 4]   (centre a x=2)
        // Mur droit   : x in [31, 35] (centre a x=33)
        // Couloir navigable : x in [4, 31] = 27m de large
        do creer_mur(rectangle(4.0, route_largeur)
                     at_location {2.0, route_largeur / 2.0, 0.0});
        do creer_mur(rectangle(4.0, route_largeur)
                     at_location {route_longueur - 2.0, route_largeur / 2.0, 0.0});

        // Mise a jour de l'espace navigable.
        do recompute_free_space;

        // ---- Deux equipes : sud (en bas) et nord (en haut).
        // Chaque equipe forme UN SEUL BARRAGE LINEAIRE traversant la
        // largeur du couloir. C'est la formation montree dans la
        // figure (b) du papier : une ligne fine d'agents en travers,
        // pas un bloc compact.
        create equipe with: [
            formation_type::"barrage_sud",
            indice_equipe::0,
            centre_secteur::{route_longueur / 2.0, 2.0, 0.0}
        ];
        create equipe with: [
            formation_type::"barrage_nord",
            indice_equipe::1,
            centre_secteur::{route_longueur / 2.0, route_largeur - 2.0, 0.0}
        ];

        // ---- Placement des policiers en LIGNE UNIQUE
        // Chaque equipe recoit nb_policiers/2 hommes, alignes a peu
        // pres regulierement le long de la largeur du couloir (axe X).
        list<equipe> les_equipes <- list<equipe>(equipe);
        int nb_par_eq <- nb_policiers div length(les_equipes);

        loop iEq from: 0 to: length(les_equipes) - 1 {
            equipe eq <- les_equipes[iEq];
            // y de la ligne : au sud, y=2 (juste au-dessus du bord bas) ;
            // au nord, y=route_largeur-2 (juste en-dessous du bord haut).
            float y_ligne <- (eq.formation_type = "barrage_sud")
                             ? 2.0 : (route_largeur - 2.0);

            // Distribution reguliere sur la largeur (axe X).
            // Marge de 5m de chaque cote (les murs font 4m d'epais).
            float largeur_utile <- route_longueur - 10.0;  // 35 - 10 = 25m
            loop j from: 0 to: nb_par_eq - 1 {
                float frac <- (float(j) + 0.5) / float(nb_par_eq);
                float x_pos <- 5.0 + frac * largeur_utile;
                point pos <- {x_pos, y_ligne, 0.0};
                create policier {
                    equipe_affiliee   <- eq;
                    location          <- pos;
                    position_assignee <- pos;
                    position_origine  <- pos;
                    // Heading : sud regarde vers le haut, nord vers le bas.
                    heading <- (eq.formation_type = "barrage_sud") ? 90.0 : 270.0;
                }
            }
        }
        do enregistrer_policiers;

        // ---- Manifestants au centre du couloir
        // Repartis sur toute la longueur du couloir, mais a distance
        // des deux barrages. Heading initial randomise pour eviter le
        // biais "tous vers l'est" du heading par defaut.
        create manifestant number: nb_manifestants {
            location <- {rnd(6.0, route_longueur - 6.0),
                         rnd(6.0, route_largeur - 6.0), 0.0};
            heading <- rnd(360.0);
        }

        // ---- Objets : pas de respawn en nasse (remarque encadrants)
        if avec_objets {
            create objet_destructible number: NB_OBJETS {
                location <- {rnd(7.0, route_longueur - 7.0),
                             rnd(8.0, route_largeur - 8.0), 0.0};
                respawn_actif <- false;
            }
        }
    }

    // ============================================================
    //  Construction du scenario "defile" (path)
    // ============================================================
    //  Specifications encadrants :
    //   - murs ENTIERS sur les cotes haut et bas (trottoirs),
    //   - les manifestants ne peuvent PAS sauter par-dessus,
    //   - environnement TORIQUE en X : si on sort a gauche, on reentre
    //     a droite (et vice-versa), comme si la rue continuait.
    //   - deux escortes policieres le long des trottoirs.
    // ============================================================
    action init_defile {
        // Murs : trottoirs. Aussi epais qu'en nasse pour pas qu'on les
        // traverse par mauvaise discretisation du mouvement.
        do creer_mur(rectangle(route_longueur, 1.2)
                     at_location {route_longueur / 2.0, 0.6, 0.0});
        do creer_mur(rectangle(route_longueur, 1.2)
                     at_location {route_longueur / 2.0, route_largeur - 0.6, 0.0});

        free_space <- shape;
        ask mur { free_space <- free_space - shape; }

        // Deux escortes : sud et nord, le long des trottoirs.
        create equipe with: [
            formation_type::"escorte_sud",
            indice_equipe::0,
            centre_secteur::{route_longueur / 2.0, 2.5, 0.0}
        ];
        create equipe with: [
            formation_type::"escorte_nord",
            indice_equipe::1,
            centre_secteur::{route_longueur / 2.0, route_largeur - 2.5, 0.0}
        ];

        list<equipe> les_equipes <- list<equipe>(equipe);
        int nb_par_eq <- nb_policiers div length(les_equipes);

        loop iEq from: 0 to: length(les_equipes) - 1 {
            equipe eq <- les_equipes[iEq];
            // En defile, on aligne les hommes sur 1 ligne, espaces
            // regulierement le long de la rue.
            loop j from: 0 to: nb_par_eq - 1 {
                float frac <- (float(j) + 0.5) / float(nb_par_eq);
                point pos <- {frac * route_longueur, eq.centre_secteur.y, 0.0};
                create policier {
                    equipe_affiliee   <- eq;
                    location          <- pos;
                    position_assignee <- pos;
                    position_origine  <- pos;
                    heading <- (eq.formation_type = "escorte_sud") ? 90.0 : 270.0;
                }
            }
        }
        do enregistrer_policiers;

        // Manifestants : dans toute la rue, hors trottoirs.
        create manifestant number: nb_manifestants {
            location <- {rnd(5.0, route_longueur - 5.0),
                         rnd(4.0, route_largeur - 4.0), 0.0};
            // Petit biais initial vers l'est (manifestation qui defile).
            // Ce n'est pas obligatoire, mais ca donne un mouvement
            // collectif des le debut, plus parlant en demo.
            heading <- gauss(0.0, 30.0);
        }

        if avec_objets {
            create objet_destructible number: NB_OBJETS {
                location <- {rnd(5.0, route_longueur - 5.0),
                             rnd(4.0, route_largeur - 4.0), 0.0};
                respawn_actif <- true;     // mobilier urbain qui se reconstruit
            }
        }
    }

    // Petite fabrique pour ne pas repeter `create mur with: [shape::...]`.
    action creer_mur(geometry g) {
        create mur with: [shape::g];
    }

    // NOTE : l'action de clamp est definie LOCALEMENT dans chaque
    // species qui en a besoin (manifestant, policier). En GAMA, on ne
    // peut pas appeler facilement une action globale qui retourne un
    // point depuis une species (le compilateur essaie d'en faire un
    // operator). On duplique donc la logique dans `do clamp_loc` dans
    // les deux especes : ça reste 5 lignes et ça evite les
    // contortions de syntaxe.

    // Recalcule la zone navigable en soustrayant chaque mur de la
    // forme totale. Appele a la fin de init_nasse / init_defile,
    // une fois que tous les murs ont ete crees.
    action recompute_free_space {
        geometry tmp <- shape;
        loop m over: list<mur>(mur) {
            tmp <- tmp - m.shape;
        }
        free_space <- tmp;
    }

    // Apres creation, on rattache chaque policier a son equipe. On le
    // fait en deux temps pour eviter une concurrence sur la liste
    // members pendant la boucle de creation.
    action enregistrer_policiers {
        ask policier {
            ask equipe_affiliee {
                membres <- membres + [myself];
            }
        }
    }

    // ============================================================
    //  Stats : tenues a jour pour les courbes.
    // ============================================================
    reflex update_stats {
        nb_violents <- manifestant count (each.etat_label = "violent");
        nb_retraite <- manifestant count (each.etat_label = "retraite");
        // nb_arrestations et nb_objets_detruits sont incrementes
        // depuis unite_arrestation.terminer_arrestation et
        // objet_destructible.etre_attaque respectivement.
    }
}


// =====================================================================
//  MUR — agent purement statique. Sert a tracer la nasse et les
//  trottoirs du defile. Aucun comportement : juste un obstacle.
// =====================================================================
species mur {
    aspect base {
        draw shape color: #darkgray border: #black;
    }
}


// =====================================================================
//  OBJET DESTRUCTIBLE — mobilier urbain.
//  Un manifestant violent a proximite fait perdre des points de
//  resistance par cycle. Quand la resistance tombe a 0 l'objet est
//  detruit. En defile il reapparait au bout de 5 minutes ; en nasse
//  il reste detruit (cf. remarque encadrants).
// =====================================================================
species objet_destructible {
    int  resistance         <- rnd(8, 16);
    int  resistance_max     <- 16;
    int  timer_reapparition <- 0;
    bool detruit            <- false;
    bool respawn_actif      <- false;

    reflex etre_attaque when: not detruit {
        // Combien de violents sont assez proches pour taper l'objet.
        int attaquants <- length((manifestant at_distance DIST_HIT)
                                 where (each.etat_label = "violent"
                                        and each.cible_attaque = self));
        if attaquants > 0 {
            resistance <- resistance - attaquants;
        }
        if resistance <= 0 {
            detruit            <- true;
            timer_reapparition <- 300;
            nb_objets_detruits <- nb_objets_detruits + 1;
        }
    }

    reflex reapparaitre when: detruit and respawn_actif {
        timer_reapparition <- timer_reapparition - 1;
        if timer_reapparition <= 0 {
            detruit    <- false;
            resistance <- rnd(8, 16);
        }
    }

    aspect base {
        if not detruit {
            // Taille proportionnelle aux PV restants, ça permet de voir
            // l'objet se "ronger" sous les coups dans l'IHM.
            draw square(0.3 + 0.05 * resistance) color: #yellow border: #orange;
        }
    }
}


// =====================================================================
//  EQUIPE — agent non physique. Coordonne ses policiers et dispatche
//  les unites d'arrestation. C'est la couche tactique : un policier
//  individuel ne decide pas tout seul d'aller arreter quelqu'un, c'est
//  son equipe qui lui en donne l'ordre (cf. modele de reference,
//  team.gaml.dispatch_arrest_team).
// =====================================================================
species equipe {
    string formation_type      <- "barrage_sud";
    int    indice_equipe       <- 0;
    point  centre_secteur      <- {0.0, 0.0, 0.0};
    list<policier>          membres        <- [];
    list<unite_arrestation> unites_actives <- [];

    // Distance max d'engagement : au-dela, l'unite est trop loin du
    // secteur pour valoir la peine d'etre dispatchee.
    float portee_engagement <- 70.0;

    // V4.0 : etat des 3 conditions au cycle courant. Permet de
    // visualiser quelle condition a declenche l'ordre dans les
    // monitors et de debugger la dynamique en demo.
    bool cond_A_active <- false;
    bool cond_B_active <- false;
    bool cond_C_active <- false;

    reflex gerer_arrestations {
        // 1) Purge des unites terminees. dead(each) en premier pour
        //    eviter d'evaluer .terminee sur un agent mort.
        unites_actives <- unites_actives where (
            each != nil and not dead(each) and not each.terminee
        );

        // 2) Cibles deja en arrestation par n'importe quelle equipe.
        list<manifestant> deja_cibles <-
            (unite_arrestation where (each != nil and not dead(each)
                                       and each.cible != nil
                                       and not dead(each.cible)))
            collect each.cible;

        // ============================================================
        //  V4.0 - EVALUATION DES 3 CONDITIONS DE DECLENCHEMENT
        //  (cf. THEORIE_COMPLETE.md §5.2)
        // ============================================================
        //  Le mecanisme central du PFE : la police n'intervient pas
        //  sur simple perception de violence. Elle attend qu'au
        //  moins une des 3 conditions documentees soit satisfaite.
        //  Tant qu'aucune ne l'est, les policiers restent en
        //  attente et leurs scalaires stress/anger s'accumulent
        //  (cf. policier.evoluer_emotions_v2).
        // ============================================================

        // --- Condition A : vandalisme (Nassauer 2019, ch.5)
        //  On utilise le compteur global nb_objets_detruits comme
        //  proxy. Raffinable en comptant uniquement les objets
        //  detruits a portee du secteur.
        cond_A_active <- nb_objets_detruits >= N_SEUIL_VANDALE;

        // --- Condition B : un violent en contact d'un membre de
        //  l'equipe (Della Porta & Reiter 1998).
        //  Formulation sans break : on teste l'existence d'un couple
        //  (violent, membre_equipe) a distance < D_CONTACT_POLICE.
        list<policier> membres_vivants <- membres where (
            each != nil and not dead(each)
        );
        list<manifestant> violents_globaux <- manifestant where (
            each.etat_label = "violent"
        );
        // Pour chaque violent, le membre le plus proche est-il sous
        // la distance de contact ?
        bool contact_detecte <- false;
        if not empty(violents_globaux) and not empty(membres_vivants) {
            loop v over: violents_globaux {
                if not contact_detecte {
                    policier plus_proche <- membres_vivants with_min_of (each distance_to v);
                    if (plus_proche distance_to v) < D_CONTACT_POLICE {
                        contact_detecte <- true;
                    }
                }
            }
        }
        cond_B_active <- contact_detecte;

        // --- Condition C : masse violente critique dans le secteur
        //  (Della Porta 2013, Fillieule & Jobard 2020).
        list<manifestant> manif_secteur <- manifestant where (
            (each distance_to centre_secteur) < portee_engagement
        );
        if empty(manif_secteur) {
            cond_C_active <- false;
        } else {
            int nb_v_sec <- length(manif_secteur where (
                each.etat_label = "violent"
            ));
            float rho_local <- float(nb_v_sec) / float(length(manif_secteur));
            cond_C_active <- rho_local >= RHO_SEUIL_VIOLENT;
        }

        // Regle disjonctive §5.3 : ordre actif si au moins une cond.
        bool ordre_actif <- cond_A_active or cond_B_active or cond_C_active;

        // Si aucune condition satisfaite : aucun ordre ce cycle.
        // Les policiers restent en attente, leur stress/anger
        // continue de s'accumuler (cf. evoluer_emotions_v2).
        // Si ordre_actif est faux, le bloc de dispatch ci-dessous
        // ne s'execute jamais (peut_continuer reste a false).

        // 3) Boucle de dispatch : on cree AUTANT d'unites qu'on peut
        //    ce cycle. Avant on n'en creait qu'une par cycle, ce qui
        //    laissait les violents s'accumuler plus vite que les
        //    arrestations (equilibre a ~20 violents permanents).
        //    Avec cette boucle, le barrage envoie immediatement
        //    plusieurs trios si plusieurs violents sont detectes.
        //
        //  IMPORTANT V4.0 : on ne demarre la boucle que si ordre_actif.
        //  C'est ce qui materialise "la police attend un ordre".
        bool peut_continuer <- ordre_actif;
        loop while: peut_continuer {
            list<policier> dispos <- membres where (each.unite_courante = nil
                                                    and not dead(each));
            list<manifestant> cibles_pot <- manifestant where (
                each.etat_label = "violent"
                and (each distance_to centre_secteur) < portee_engagement
                and not (deja_cibles contains each)
            );

            if length(dispos) < N_MIN_UNIT or empty(cibles_pot) {
                peut_continuer <- false;
            } else {
                manifestant cible_choisie <- cibles_pot
                                              with_min_of (each distance_to centre_secteur);
                list<policier> trio <- N_MIN_UNIT first_of (
                    dispos sort_by (each distance_to cible_choisie)
                );
                equipe parent_ref <- self;
                unite_arrestation nouvelle_u <- nil;

                create unite_arrestation {
                    // V4.0 : on conserve la cible "officielle" (le
                    // violent designe par l'equipe) ET on calcule
                    // une cible effective qui peut differer si
                    // l'unite est sous tension. Coeur de l'algorithme
                    // V2 §4.5.
                    cible_designee   <- cible_choisie;
                    membres_unite    <- trio;
                    equipe_parent    <- parent_ref;
                    cycle_creation   <- cycle;

                    // Agressivite agregee de l'unite : on prend le MAX
                    // des trois alpha. Hypothese : la dynamique de
                    // l'unite est dominee par le membre le plus tendu
                    // (effet de contagion entre policiers - Feld 1970).
                    // Une alternative est la moyenne, mais le max
                    // produit un effet plus tranche, plus visible en
                    // demo.
                    float alpha_unit <- max(trio collect each.aggressivite);

                    if alpha_unit >= SEUIL_AGGRESS {
                        // Intervention sous tension : la cible
                        // effective devient le manifestant le plus
                        // proche du barycentre du trio, qu'il soit
                        // violent ou pas. Mecanisme par lequel la
                        // police devient elle-meme source de violence
                        // (Trouillard 2022).
                        point centre_trio <- mean(trio collect each.location);
                        list<manifestant> candidats <- (manifestant at_distance 6.0)
                                                       where (each != nil
                                                              and not dead(each)
                                                              and not (deja_cibles contains each));
                        if empty(candidats) {
                            cible <- cible_designee;
                        } else {
                            cible <- candidats with_min_of (each distance_to centre_trio);
                        }
                    } else {
                        // Intervention controlee : on respecte la
                        // consigne de l'equipe.
                        cible <- cible_designee;
                    }

                    // Trace si la cible reelle etait passive au
                    // moment du dispatch (la verification finale
                    // est refaite dans terminer_arrestation).
                    if cible != nil and not dead(cible)
                       and cible.etat_label != "violent" {
                        cible_passive_a_arrestation <- true;
                    }

                    loop p over: membres_unite {
                        p.unite_courante <- self;
                        ask p {
                            if has_desire(des_tenir_pos)   { do remove_desire(des_tenir_pos); }
                            if has_desire(des_revenir_pos) { do remove_desire(des_revenir_pos); }
                            do add_belief(b_en_arrestation);
                            do add_belief(b_ordre_recu);
                            do add_desire(des_proteger, 5.0);
                            // V4.0 : transition attente -> intervention
                            do transition_vers("intervention");
                        }
                    }
                    nouvelle_u <- self;
                }
                nb_ordres_emis <- nb_ordres_emis + 1;
                unites_actives <- unites_actives + [nouvelle_u];
                // On marque la cible comme prise pour la prochaine
                // iteration de la boucle.
                deja_cibles <- deja_cibles + [cible_choisie];
            }
        }
    }

    aspect base {
        // L'equipe n'a pas de representation physique propre — c'est
        // une entite tactique. On dessine juste un petit marqueur au
        // centre du secteur pour debug visuel.
        draw circle(0.3) at: centre_secteur color: #lightgray border: #darkgray;
    }
}


// =====================================================================
//  UNITE D'ARRESTATION — agent ephemere. Vit le temps d'une arrestation
//  puis disparait, ce qui rend ses 3 policiers a la formation d'origine.
//
//  Mecanisme (algorithme 2 du papier) :
//    - delai d'engagement (DELAI_ENGAGEMENT) pendant lequel l'unite se
//      met en place sans encore "compter" les coups,
//    - accumulation de contributions : chaque policier au contact de
//      la cible ajoute +1 par cycle,
//    - quand contributions >= resistance_init de la cible, arrestation,
//    - la cible meurt (sortie du modele).
// =====================================================================
species unite_arrestation {
    manifestant    cible           <- nil;   // V4.0 : cible effective (apres calcul alpha)
    manifestant    cible_designee  <- nil;   // V4.0 : cible designee par l'equipe (toujours un violent)
    bool           cible_passive_a_arrestation <- false;   // V4.0 : trace boucle causalite
    list<policier> membres_unite   <- [];
    equipe         equipe_parent   <- nil;
    int            contributions   <- 0;
    int            resist_init     <- 9;     // v3.3 : reduit de 15 a 9 -> ~3s d'arrestation
    int            cycle_creation  <- 0;
    bool           terminee        <- false;

    // Le delai d'engagement c'est le temps qu'il faut a l'unite pour
    // se positionner avant de "compter" les contributions. Ca evite
    // qu'un policier qui se trouve par hasard a cote de la cible au
    // moment du dispatch arrete tout en un cycle.
    bool engagee {
        return (cycle - cycle_creation) >= int(DELAI_ENGAGEMENT);
    }

    reflex progresser when: not terminee {
        // Si la cible a disparu (autre unite plus rapide, ou agent
        // qui a fui la simu en defile torique), on se dissout.
        if cible = nil or dead(cible) {
            do dissoudre;
        } else if engagee() {
            // Chaque policier au contact de la cible contribue.
            loop p over: membres_unite {
                if p != nil and not dead(p)
                   and (p distance_to cible) < DIST_ARREST {
                    contributions <- contributions + 1;
                }
            }
            if contributions >= resist_init {
                do terminer_arrestation;
            }
        }
        // Si pas encore engagee, l'unite "attend" sa mise en place.
        // Les policiers continuent de se rapprocher (cf. plan
        // proteger_secteur), mais on ne decompte rien.
    }

    action terminer_arrestation {
        // V4.0 : avant le die, on capte l'etat de la cible pour
        // savoir si on vient d'arreter un passif (pacifique ou en
        // retraite). Indicateur cle de la boucle de causalite §6.
        bool etait_passive <- (cible != nil and not dead(cible)
                                and cible.etat_label != "violent");
        if cible != nil and not dead(cible) {
            ask cible { do die; }
        }
        nb_arrestations <- nb_arrestations + 1;
        if etait_passive {
            nb_arrestations_passives <- nb_arrestations_passives + 1;
        }
        do dissoudre;
    }

    action dissoudre {
        // On libere chaque policier. Le plan revenir_a_position
        // (priorite intermediaire) se chargera de les ramener.
        loop p over: membres_unite {
            if p != nil and not dead(p) {
                ask p {
                    if has_belief(b_en_arrestation) { do remove_belief(b_en_arrestation); }
                    if has_belief(b_ordre_recu)     { do remove_belief(b_ordre_recu); }
                    if has_desire(des_proteger)     { do remove_desire(des_proteger); }
                    do remove_intention(des_proteger, true);
                    do add_desire(des_revenir_pos, 4.0);
                    unite_courante <- nil;
                    // V4.0 : retour explicite a l'etat attente.
                    // Le stress et la colere NE SONT PAS reinitialises :
                    // ils continuent leur dynamique cumulative.
                    do transition_vers("attente");
                }
            }
        }
        terminee <- true;
        do die;
    }

    aspect base {
        // Marqueur visuel discret : un anneau autour de la cible pour
        // qu'on voie "qui est en train de se faire arreter".
        if cible != nil and not dead(cible) {
            draw circle(1.2) at: cible.location
                 color: rgb(0, 0, 0, 0) border: #darkred;
        }
    }
}


// =====================================================================
//  POLICIER — agent BDI/BEN.
//
//  4 plans hierarchises par priorite de desir :
//    proteger_secteur (5)    > se_replier (4)
//    > revenir_a_position(3) > tenir_formation (1)
//
//  Note sur le simple_bdi vs BEN : on utilise control:simple_bdi avec
//  use_emotions_architecture + use_personality. En GAMA c'est ce qu'on
//  obtient de plus proche de BEN "complet" — les emotions et la
//  personnalite OCEAN sont gerees par le moteur BEN, sous le capot.
// =====================================================================
species policier skills: [moving] control: simple_bdi {

    // ---- Affiliations -----------------------------------------------
    equipe            equipe_affiliee   <- nil;
    unite_arrestation unite_courante    <- nil;
    point             position_assignee <- nil;
    point             position_origine  <- nil;

    // ---- Personnalite OCEAN -----------------------------------------
    //  Forces de l'ordre : on suppose une conscienciosite un peu
    //  superieure a la moyenne (discipline, suit les ordres) et un
    //  neuroticisme un peu inferieur. Ce sont des hypotheses a
    //  challenger avec les encadrants — c'est l'angle "facteurs
    //  doctrinaires" de Feld 1970 qu'il faudra brancher la-dessus.
    bool  use_emotions_architecture <- true;
    bool  use_personality           <- true;
    float openness          <- gauss(0.50, 0.10);
    float conscientiousness <- gauss(0.70, 0.10);
    float agreeableness     <- gauss(0.50, 0.10);
    float extroversion      <- gauss(0.50, 0.10);
    float neurotism         <- gauss(0.35, 0.10);

    // ---- Etat physique ----------------------------------------------
    float resistance      <- 10.0;
    float vitesse_marche  <- 1.0;
    float vitesse_engagement <- 1.6;

    // ---- V4.0 - ALGORITHME V2 : etat, stress, colere, agressivite ---
    //
    //  Variables continues de l'algorithme V2 (cf. THEORIE_COMPLETE
    //  §4.2). Toutes initialisees a 0 : le policier commence
    //  l'experience parfaitement calme.
    //
    //  La dynamique (cf. §4.3) :
    //     sigma_{t+1} = clip(sigma + K_STRESS * V - R_STRESS * sigma, 0, 1)
    //     gamma_{t+1} = clip(gamma + K_ANGER  * A - R_ANGER  * gamma, 0, 1)
    //
    //  Et l'agressivite (recalculee a chaque cycle, mais c'est sa
    //  valeur AU MOMENT DE L'ORDRE qui compte pour le choix de cible) :
    //     alpha = W_STRESS * sigma + W_ANGER * gamma + W_CONSC * (1 - C)
    //
    //  L'accumulation se fait DANS LES DEUX ETATS (attente comme
    //  intervention). C'est volontaire : c'est la garantie que les
    //  parametres se cumulent pendant l'attente, comme exige par le
    //  mecanisme V2 et conforme a la note d'auteur.
    float stress       <- 0.0;
    float anger        <- 0.0;
    float aggressivite <- 0.0;

    //  Etat courant (miroir des beliefs b_etat_*). Sert pour les
    //  monitors et pour la perception croisee entre policiers
    //  (un policier en intervention influence anger des collegues).
    string etat_label <- "attente";

    // ---- Init BDI ---------------------------------------------------
    init {
        // Desir de routine : tenir la formation. Le BDI selectionnera
        // ce plan tant qu'il n'y a pas de violent a arreter.
        do add_desire(des_tenir_pos, 1.0);
        // V4.0 : etat initial = attente.
        do add_belief(b_etat_attente);
    }

    // ---- V4.0 - bascule d'etat propre (attente <-> intervention) ----
    //  Etats mutuellement exclusifs. Les desirs sont geres
    //  separement (par l'equipe au dispatch, par les plans au
    //  retour). Cette action met juste a jour le belief et le
    //  miroir etat_label.
    action transition_vers(string nouveau) {
        if has_belief(b_etat_attente)      { do remove_belief(b_etat_attente); }
        if has_belief(b_etat_intervention) { do remove_belief(b_etat_intervention); }
        etat_label <- nouveau;
        if nouveau = "attente" {
            do add_belief(b_etat_attente);
        } else if nouveau = "intervention" {
            do add_belief(b_etat_intervention);
        }
    }

    // ---- Filet de securite : on clampe la position dans le couloir
    //  navigable apres chaque goto (qui n'accepte pas bounds:).
    //  Empeche un policier qui poursuit une cible pres d'un mur de
    //  finir lui-meme dans le mur.
    action clamp_loc {
        if scenario = "nasse" {
            float x_min <- 4.5;                       // 0.5m apres la bordure interieure du mur
            float x_max <- route_longueur - 4.5;
            float y_min <- 0.5;
            float y_max <- route_largeur - 0.5;
            location <- {min([x_max, max([x_min, location.x])]),
                         min([y_max, max([y_min, location.y])]),
                         0.0};
        } else {
            float y_min <- 1.5;                       // au-dessus du trottoir bas
            float y_max <- route_largeur - 1.5;
            location <- {location.x,
                         min([y_max, max([y_min, location.y])]),
                         0.0};
        }
    }

    // ---- Perception : violents dans le secteur ----------------------
    //  On utilise un reflex plutot qu'un bloc perceive parce qu'on
    //  veut juste maintenir un belief booleen (et pas creer un belief
    //  par violent percu, ce qui surchargerait la base de croyances).
    reflex percevoir_violents {
        list<manifestant> violents <- (manifestant at_distance VISION)
                                      where (each.etat_label = "violent");
        if not empty(violents) {
            if not has_belief(b_violent_percu) { do add_belief(b_violent_percu); }
        } else {
            if has_belief(b_violent_percu) { do remove_belief(b_violent_percu); }
        }
    }

    // ============================================================
    //  V4.0 - REFLEX V2 : EVOLUTION CUMULATIVE STRESS + COLERE
    // ============================================================
    //
    //  Mise en oeuvre directe des equations §4.3 du document
    //  THEORIE_COMPLETE :
    //
    //     sigma_{t+1} = clip(sigma + K_STRESS * V - R_STRESS * sigma, 0, 1)
    //     gamma_{t+1} = clip(gamma + K_ANGER  * A - R_ANGER  * gamma, 0, 1)
    //
    //  V = nb manifestants violents percus (rayon VISION)
    //  A = nb collegues en intervention percus (proxy "collegue en
    //      difficulte"). Si un collegue est en intervention, on
    //      considere qu'il est expose, donc qu'il declenche de la
    //      colere empathique chez les autres.
    //
    //  ATTENTION : ce reflex tourne EN PERMANENCE, dans les deux
    //  etats (attente comme intervention). C'est volontaire. C'est
    //  la garantie que les parametres se cumulent pendant l'attente,
    //  comme exige par le mecanisme V2 (note d'auteur).
    // ============================================================
    reflex evoluer_emotions_v2 {
        // V = violents percus
        int V_t <- length((manifestant at_distance VISION)
                          where (each.etat_label = "violent"));
        // A = collegues en intervention percus (sauf moi-meme)
        int A_t <- length((policier at_distance VISION)
                          where (each != self
                                 and each.etat_label = "intervention"));

        // Mise a jour cumulative bornee [0, 1].
        stress <- max([0.0,
                       min([1.0,
                            stress + K_STRESS * float(V_t) - R_STRESS * stress])]);
        anger  <- max([0.0,
                       min([1.0,
                            anger  + K_ANGER  * float(A_t) - R_ANGER  * anger])]);

        // Recalcul de l'agressivite (visible dans les monitors et
        // utilise par l'equipe au moment du dispatch).
        aggressivite <- W_STRESS * stress
                       + W_ANGER  * anger
                       + W_CONSC  * (1.0 - conscientiousness);

        // Enregistrement des emotions BEN pour visibilite cognitive.
        // On ne le fait qu'au-dela d'un seuil minimal pour ne pas
        // polluer la base d'emotions BEN.
        if stress > 0.10 { do add_emotion(em_stress_p); }
        if anger  > 0.10 { do add_emotion(em_colere_p); }
    }

    // ---- Plans -------------------------------------------------------

    // Plan par defaut : on rejoint la position assignee si on en est
    // trop loin, sinon on fait un micro-wander pour donner un peu de
    // vie au barrage (sinon les policiers ressemblent a des poteaux).
    //
    // Le wander est borne par free_space pour qu'on ne traverse pas
    // un mur. La distance max a l'origine empeche qu'on derive trop.
    plan tenir_formation intention: des_tenir_pos priority: 1 {
        if position_assignee != nil {
            float d <- self distance_to position_assignee;
            if d > 0.4 {
                do goto target: position_assignee speed: vitesse_marche;
            } else {
                do wander speed: 0.12 amplitude: 5.0 bounds: free_space;
                if (self distance_to position_origine) > 1.0 {
                    do goto target: position_origine speed: 0.8;
                }
            }
            do clamp_loc;
        }
    }

    // Plan d'arrestation. Tant que la cible designee par l'unite est
    // valide on la poursuit. Si on s'eloigne trop de notre origine on
    // lache (cf. papier §3.3 — un policier ne court pas indefiniment
    // apres une cible, il faut tenir le secteur).
    plan proteger_secteur intention: des_proteger priority: 5 {
        // Protection contre les references stale : si l'unite a ete
        // dissoute juste avant ce plan, on se rabat sur revenir_pos.
        bool unite_invalide <- (unite_courante = nil
                                or dead(unite_courante)
                                or unite_courante.cible = nil
                                or dead(unite_courante.cible));

        if unite_invalide {
            if has_belief(b_en_arrestation) { do remove_belief(b_en_arrestation); }
            do remove_intention(des_proteger, true);
            unite_courante <- nil;
            do add_desire(des_revenir_pos, 3.0);
        } else {
            // On poursuit la cible. Vitesse d'engagement plus elevee
            // que la vitesse de marche normale. Note : goto n'accepte
            // pas bounds: en GAMA, donc on clamp manuellement apres
            // pour eviter qu'un policier ne traverse un mur en
            // poursuivant un manifestant coince contre la facade.
            do goto target: unite_courante.cible.location
                    speed: vitesse_engagement;
            do clamp_loc;

            // Garde-fou : trop loin de l'origine, on abandonne.
            // v3.3 : releve de 20m a 50m parce que le couloir nasse
            // fait 75m de haut. Avec 20m, les policiers abandonnaient
            // toute poursuite vers le milieu du couloir, laissant les
            // violents en milieu de zone jamais arretes. 50m permet
            // a chaque barrage (sud y=2 / nord y=73) de couvrir tout
            // le couloir avec un peu de chevauchement au centre.
            if (self distance_to position_origine) > 50.0 {
                ask unite_courante {
                    membres_unite <- membres_unite - myself;
                }
                if has_belief(b_en_arrestation) { do remove_belief(b_en_arrestation); }
                do remove_intention(des_proteger, true);
                unite_courante <- nil;
                do add_desire(des_revenir_pos, 3.0);
            }
        }
    }

    // Plan de retour en formation. Une fois proche de l'origine, on
    // remet le desir tenir_formation pour reprendre la routine.
    plan revenir_a_position intention: des_revenir_pos priority: 3 {
        if position_origine != nil {
            do goto target: position_origine speed: 1.3;
            do clamp_loc;
            if (self distance_to position_origine) < 0.6 {
                position_assignee <- position_origine;
                do remove_intention(des_revenir_pos, true);
                if not has_desire(des_tenir_pos) {
                    do add_desire(des_tenir_pos, 1.0);
                }
            }
        }
    }

    // Plan de repli (pas utilise en regime nominal, mais defini pour
    // l'extension Feld 1970 : un policier blesse ou qui se sent en
    // sous-effectif peut decider de reculer).
    plan se_replier intention: des_se_replier priority: 4 {
        // Recule vers l'arriere de la formation (centre_secteur).
        if equipe_affiliee != nil {
            do goto target: equipe_affiliee.centre_secteur speed: 0.8;
        }
        // Sortie du plan : si on est revenu pres du centre, on rentre
        // en routine.
        if equipe_affiliee != nil
           and (self distance_to equipe_affiliee.centre_secteur) < 3.0 {
            do remove_intention(des_se_replier, true);
            do add_desire(des_revenir_pos, 3.0);
        }
    }

    aspect base {
        // Triangle pointant dans la direction de marche. Plus gros
        // (1.8 vs 1.5) et avec bordure pour mieux ressortir sur le
        // fond gris meme quand les manifestants violents (rouges)
        // s'agglutinent autour.
        rgb couleur <- has_belief(b_en_arrestation) ? #orange : #darkblue;
        draw triangle(1.8) color: couleur border: #black rotate: heading - 90;
    }
}


// =====================================================================
//  MANIFESTANT — agent BDI/BEN. Coeur du modele VEP.
//
//  3 etats mutuellement exclusifs (algorithme 1 du papier) :
//    pacifique : marche en groupe (boids 3 regles)
//    violent   : choisit une cible (policier ou objet) et la frappe
//    retraite  : fuit la zone des policiers
//
//  Transitions (cf. §3.2 et formule 1 du papier) :
//    pacifique -> violent  : (G - R * P_arrest) > T_attack * f(L)
//    pacifique -> retraite : EmN > T_retreat
//    violent   -> retraite : EmN > T_retreat
//    violent   -> pacifique: arret imminent percu et G - R*P faible
//    retraite  -> violent  : G - R*P*(1+enc) > T_attack
//    retraite  -> pacifique: EmN faible
//
//  ou G = grievance, R = risk_aversion, P_arrest = proba d'arrestation
//  perçue, T_attack/T_retreat = seuils individuels, L = liking police,
//  EmN = detresse emotionnelle, enc = booleen "encerclement".
// =====================================================================
species manifestant skills: [moving] control: simple_bdi {

    // ---- Personnalite + parametres Epstein --------------------------
    //
    //  v3.5 - REFONTE DE LA CALIBRATION (cf. depot Rosenberger,
    //  simulations/.../simulation_*_manual.gaml lignes 226-235) :
    //
    //  grievance ~ U(0, 1)                : HETEROGENEITE COMPLETE.
    //                                       C'est la source principale de
    //                                       variabilite individuelle.
    //  risk_aversion ~ U(0, 1)            : idem.
    //  attack_threshold = 1.0 (FIXE)      : "Tv pour tous les manifestants,
    //                                       permettant la violence
    //                                       uniquement via une baisse de
    //                                       l'appreciation sociale envers
    //                                       la police" (papier §4.1).
    //  retreat_threshold = 0.7 (FIXE)     : "ne fuient que quand peurs et
    //                                       tristesses atteignent le max
    //                                       d'intensite en meme temps"
    //                                       (papier §4.1).
    //
    //  PIEGE A EVITER : avant la v3.5 on avait attack_threshold variable
    //  ~ U(0.30, 0.60), ce qui faisait que beaucoup d'agents avaient deja
    //  G > seuil des l'initialisation et basculaient en violence sur le
    //  premier contact. C'est l'inverse du mecanisme du papier qui
    //  s'appuie sur la dynamique TEMPORELLE de L_p pour amorcer la
    //  violence.
    float grievance        <- rnd(GRIEVANCE_MIN, GRIEVANCE_MAX);
    float risk_aversion    <- rnd(RISK_AV_MIN, RISK_AV_MAX);
    float attack_threshold <- ATTACK_TH_FIXE;
    float retreat_threshold<- RETREAT_TH_FIXE;

    // v3.5 : cooldown_transition SUPPRIME. Le BDI gere les transitions
    // via le 'lifetime' des desirs (cf. add_desire(..., 5) plus bas)
    // et le decay naturel des emotions. Pas besoin de cooldown manuel
    // une fois les seuils correctement calibres.

    bool  use_emotions_architecture <- true;
    bool  use_social_architecture   <- true;
    bool  use_personality           <- true;
    float openness          <- gauss(0.5, 0.12);
    float conscientiousness <- gauss(0.5, 0.12);
    float agreeableness     <- gauss(0.5, 0.12);
    float extroversion      <- gauss(0.5, 0.12);
    float neurotism         <- gauss(0.5, 0.12);

    // Charisme et receptivite pour la contagion (Barsade 2002).
    // Seuil releve de 0.3 a 0.5 : seules les emotions vraiment
    // intenses se propagent. Sans ça, des qu'un manifestant voit un
    // flic et a un peu peur, toute la foule attrape la peur, et la
    // detresse explose.
    float charisma           <- extroversion;
    float receptivity        <- 1.0 - neurotism;
    float contagion_threshold <- 0.5;

    // ---- Etat (miroir des beliefs, pour count et display) -----------
    string etat_label <- "pacifique";

    // ---- Energie : 5 minutes max de fuite (papier §4.1) -------------
    float energie     <- float(ENERGIE_MAX);
    int   timer_fuite <- DELAI_FUITE + 1;     // dispo des le debut

    // ---- Liking envers la police ------------------------------------
    //
    //  v3.5 - REFONTE COMPLETE selon le mecanisme de reference (cf.
    //  rioter.gaml ligne 522-619 dans le depot Rosenberger).
    //
    //  Avant la v3.5, on avait un seul scalaire Lt_police qui agregeait
    //  globalement les emotions induites par TOUS les policiers. Le
    //  papier (et le code de Julien) tient en realite UNE VALEUR
    //  D'APPRECIATION PAR POLICIER : c'est police_social_liking_with,
    //  une map {nom_du_policier -> liking dans [-1, 1]}.
    //
    //  Quand un policier P induit une emotion negative chez moi,
    //  SEULE l'entree pour P est mise a jour, pas le score global.
    //  C'est plus realiste : un manifestant peut detester un policier
    //  brutal sans devenir hostile a toute la police.
    //
    //  Pour les decisions (algorithme 1, f(L)), on agrege a la volee :
    //    aggregated_psl = mean(values du map)
    //  Cette moyenne est ce qui est utilise dans f(L_p).
    map<string, float> police_social_liking_with;
    float aggregated_psl <- 0.0;
    // Retro-compat : Lt_police garde le meme nom pour les courbes
    // (display "Liking police (Lt)"). On le maintient = aggregated_psl.
    float Lt_police <- 0.0;

    // ---- Timers d'emotions ------------------------------------------
    // GAMA gere les emotions via BEN, mais on veut aussi une "duree
    // d'activation" pour decider quand declencher les transitions.
    // D'ou ces booleens + timers paralleles.
    bool em_peur_active      <- false;  int timer_peur      <- 0;
    bool em_peur_conf_active <- false;  int timer_peur_conf <- 0;
    bool em_colere_active    <- false;  int timer_colere    <- 0;

    // ---- Cible courante (objet ou policier vise) --------------------
    agent cible_attaque <- nil;

    // ---- Biais individuel de marche (uniquement utile en defile)
    //  Chaque manifestant a un petit decalage angulaire personnel par
    //  rapport a la direction generale de la manif. Resultat : la foule
    //  avance globalement vers la droite (defile) mais chaque agent
    //  zigzague legerement, ce qui evite l'effet "tous a la queue leu
    //  leu sur une seule ligne".
    //  Tire au hasard a l'init (gaussienne centree en 0, ecart-type 25°).
    float biais_marche_deg <- gauss(0.0, 25.0);

    init {
        // Etat initial : pacifique.
        do add_belief(b_etat_pacifique);
        do add_desire(des_marcher, 3.0);

        // Si on a desactive la contagion globalement, on neutralise
        // le seuil individuel (jamais atteint).
        if not avec_contagion_emotionnelle {
            contagion_threshold <- 1.1;
        }
    }

    // ---- Clamp de securite (idem species policier) -----------------
    //  En nasse : confiner x dans [4.5, route_longueur-4.5] et y dans
    //  [0.5, route_largeur-0.5]. En defile : confiner y seulement,
    //  laisser x libre pour permettre le wrap torique.
    action clamp_loc {
        if scenario = "nasse" {
            float x_min <- 4.5;
            float x_max <- route_longueur - 4.5;
            float y_min <- 0.5;
            float y_max <- route_largeur - 0.5;
            location <- {min([x_max, max([x_min, location.x])]),
                         min([y_max, max([y_min, location.y])]),
                         0.0};
        } else {
            float y_min <- 1.5;
            float y_max <- route_largeur - 1.5;
            location <- {location.x,
                         min([y_max, max([y_min, location.y])]),
                         0.0};
        }
    }

    // ============================================================
    //  Petites fonctions utilitaires
    // ============================================================

    // P^t(a) du papier : proba d'arrestation perçue.
    // 1 - exp(-k * (C/A)) ou C = policiers visibles, A = violents
    // visibles (au moins 1 pour eviter la division par zero).
    float calc_proba_arrestation {
        int C <- length(policier at_distance VISION);
        int A <- max([1, length((manifestant at_distance VISION)
                                  where (each.etat_label = "violent"))]);
        return 1.0 - exp(-k_epstein * (float(C) / float(A)));
    }

    // f(L_p) du papier : modulation du seuil de violence par le
    // liking. Cf. papier §3.2 :
    //     f(x) = 1 - 0.5 * |x| * 1_{R-}(x)
    // c'est-a-dire 1 - LIKING_INFLUENCE * |L| quand L < 0, sinon 1.
    //
    // v3.5 - REVENU AU FACTEUR 0.5 (etait monte a 0.8 en v3.4) :
    //   - Le papier prescrit explicitement 0.5 ("decroit lineairement
    //     de 1 a 0.5 quand L est negatif").
    //   - Avec 0.8 on rendait la baisse trop brutale, et la simulation
    //     "explosait" en un seul pic de violence.
    //   - Avec 0.5 le seuil va de 1.0 (L=0) a 0.5 (L=-1) : il faut
    //     vraiment un L tres negatif pour amorcer une vague de violence,
    //     ce qui correspond a la phase de "tension building" de Nassauer.
    float f_appreciation(float x) {
        return (x < 0.0) ? (1.0 - LIKING_INFLUENCE * abs(x)) : 1.0;
    }

    // Detresse = somme ponderee des emotions negatives, cappee a 1.
    // L'ancienne version retournait 1.0 des qu'une seule emotion etait
    // active, ce qui faisait basculer en retraite dans tous les cas
    // ou un policier passait pres d'un manifestant (la peur s'active
    // immediatement). Ici on differencie :
    //   - peur "basique"     : 0.30 (intrusion / police proche)
    //   - peur "confirmee"   : 0.55 (etre cible par une arrestation)
    //   - colere             : 0.35 (etre cible alors qu'on est calme)
    // Les emotions s'additionnent (un agent encercle + cible aura
    // detresse 0.30 + 0.55 = 0.85), mais le total est cappe a 1.0.
    // Avec retreat_threshold ~ U(0.55, 0.90), une seule peur basique
    // ne suffit plus a declencher la fuite — il faut une vraie
    // accumulation.
    float detresse {
        float d <- 0.0;
        if em_peur_active      { d <- d + 0.30; }
        if em_peur_conf_active { d <- d + 0.55; }
        if em_colere_active    { d <- d + 0.35; }
        return min([1.0, d]);
    }

    // Bascule d'etat propre : on retire l'ancien belief, on en pose
    // un nouveau, on re-aligne les desirs.
    //
    // v3.5 - SUPPRESSION DU COOLDOWN. Cf. depot Rosenberger
    // (rioter.gaml/handle_state_transition lignes 702-766) : il n'y a
    // PAS de cooldown manuel. Les transitions sont controlees par les
    // desirs BDI avec leur 'lifetime' propre (le 5 dans add_desire(...,
    // 10.0, 5) signifie "ce desir s'eteint apres 5 cycles s'il n'est
    // pas renouvele"). Combine au decay des emotions BEN, ca produit
    // des transitions stables sans avoir besoin de cooldown.
    action transition_vers(string nouveau) {
        // Reset des beliefs d'etat (ils sont mutuellement exclusifs).
        if has_belief(b_etat_pacifique) { do remove_belief(b_etat_pacifique); }
        if has_belief(b_etat_violent)   { do remove_belief(b_etat_violent); }
        if has_belief(b_etat_retraite)  { do remove_belief(b_etat_retraite); }
        // Reset des desirs de mouvement.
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
        } else if nouveau = "retraite" {
            do add_belief(b_etat_retraite);
            do add_desire(des_fuir, 4.5);
            timer_fuite <- 0;
        }
    }

    // Met a jour la cible d'attaque. On la stocke aussi comme belief
    // parametré pour rester coherent avec l'architecture BDI (les
    // encadrants insistent sur "les cibles doivent etre des beliefs,
    // pas des simples variables"). Le pointeur direct cible_attaque
    // sert juste de raccourci pour les plans.
    action set_cible(agent c) {
        cible_attaque <- c;
        // Purge des anciens beliefs "cible_attaque".
        list<mental_state> anciennes <- get_beliefs_with_name("cible_attaque");
        loop a over: anciennes { do remove_belief(a.predicate); }
        if c != nil {
            do add_belief(new_predicate("cible_attaque", ["agent"::c]));
        }
    }

    // ============================================================
    //  Perception : contagion emotionnelle (Barsade 2002)
    // ============================================================
    //  Quand un voisin a peur, ça se propage. La GAMA-fonction
    //  emotional_contagion gere le mecanisme : si l'intensite de
    //  l'emotion du voisin > threshold, on copie l'emotion (en
    //  ajustant par charisme * receptivite).
    perceive target: manifestant in: VISION {
        if avec_contagion_emotionnelle {
            emotional_contagion emotion_detected: em_peur
                                threshold: contagion_threshold;
            emotional_contagion emotion_detected: em_peur_conf
                                threshold: contagion_threshold;
            socialize liking: 0.2;
        }
    }

    // ============================================================
    //  Mise a jour des beliefs (evenements perçus)
    // ============================================================
    //  C'est le coeur de la perception "VEP" : intrusion proxemique,
    //  inferiorite numerique, encerclement, et "une unite me cible".
    reflex update_beliefs {
        // (1) Intrusion proxemique : un policier dans la bulle intime
        //     (1.2 m). Source du sentiment de "violation de l'espace".
        bool intr <- not empty(policier at_distance DIST_INTRUSION);
        if intr     and not has_belief(b_intrusion) { do add_belief(b_intrusion); }
        if not intr and     has_belief(b_intrusion) { do remove_belief(b_intrusion); }

        // (2) Inferiorite numerique locale : si dans le rayon de
        //     vision il y a plus de RATIO_INFERIORITE policiers par
        //     manifestant, on se sent en sous-nombre.
        int p_loc <- length(policier at_distance VISION);
        int m_loc <- max([1, length(manifestant at_distance VISION)]);
        bool inf <- p_loc > int(RATIO_INFERIORITE * m_loc);
        if inf     and not has_belief(b_inferiorite) { do add_belief(b_inferiorite); }
        if not inf and     has_belief(b_inferiorite) { do remove_belief(b_inferiorite); }

        // (3) Encerclement : on regarde si 3 des 4 directions
        //     cardinales sont bloquees (par un policier ou un mur).
        //     C'est une approximation cheap mais visuellement
        //     suffisante. Le papier utilise une projection a 8
        //     directions, on pourra etoffer plus tard.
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

        // (4) "Une unite me cible" : on filtre les unites mortes
        //     (`dead(each)`) pour les memes raisons que dans
        //     equipe.gerer_arrestations.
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

        // (5) Police proche : utile pour declencher la peur basale.
        bool pol_pres <- p_loc > 0;
        if pol_pres     and not has_belief(b_police_proche) { do add_belief(b_police_proche); }
        if not pol_pres and     has_belief(b_police_proche) { do remove_belief(b_police_proche); }

        // (6) Decompte des timers d'emotion (duree fixe DUREE_EMOTION).
        //     Si on les laisse "actifs" en permanence, l'agent ne
        //     redescend jamais et reste piege en retraite.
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

        // v3.5 : pas de decrement de cooldown (supprime).
    }

    // ============================================================
    //  Declenchement d'emotions (Tableau 1 du papier)
    // ============================================================
    //
    //  v3.5 - ALIGNEMENT SUR LE DEPOT DE REFERENCE.
    //
    //  Cf. simulation_kettling_manual.gaml ligne 247 :
    //     parameter "Shoul detect any_police_officer_around" var:
    //               P_any_police_officer_around_to_detect init:false;
    //
    //  Autrement dit : dans le modele de reference, la simple presence
    //  d'un policier en vision NE DECLENCHE PAS DE PEUR. C'est seulement
    //  l'intrusion proxemique (<1.2m), l'inferiorite numerique (ratio
    //  cop/manif > 3), l'encerclement, le fait d'etre cible par une
    //  unite d'arrestation et le fait d'etre arrete qui declenchent
    //  les emotions.
    //
    //  Avant v3.5 on avait b_police_proche -> source_peur, ce qui faisait
    //  que chaque manifestant avait peur en permanence (la plupart sont
    //  toujours a portee de vision d'au moins un policier). Resultat :
    //  detresse() saturee a 0.30 en permanence, donc retreat declenche
    //  des le premier ratio risque tres faible, donc fuite en masse.
    //  Ce n'est PAS le comportement observe par Nassauer.
    reflex declencher_emotions {
        // Peur "basique" : intrusion proxemique, inferiorite numerique,
        // encerclement. (police_proche RETIRE en v3.5.)
        bool source_peur <- has_belief(b_intrusion)
                             or has_belief(b_inferiorite)
                             or has_belief(b_encercle);
        if source_peur {
            if not em_peur_active { timer_peur <- 0; }
            em_peur_active <- true;
            do add_emotion(em_peur);
        }

        // Peur confirmee + colere : quand on se sait cible par une
        // unite d'arrestation. Suit Table 1 du papier :
        //   - en etat "pacifique" ou "retraite" : peur_confirmee + colere
        //     (la cible se sent injustement vise, d'ou la colere)
        //   - en etat "violent" : peur seulement (pas de colere, le
        //     violent considere son arrestation comme legitime au sens
        //     procedural meme s'il la fuit)
        if has_belief(b_arret_imminent) {
            if etat_label = "violent" {
                if not em_peur_active { timer_peur <- 0; }
                em_peur_active <- true;
                do add_emotion(em_peur);
            } else {
                if not em_peur_conf_active { timer_peur_conf <- 0; }
                em_peur_conf_active <- true;
                if not em_colere_active    { timer_colere <- 0; }
                em_colere_active <- true;
                do add_emotion(em_peur_conf);
                do add_emotion(em_colere);
            }
        }

        // Mise a jour du Lt_police PAR POLICIER (eq. Rosenberger §3.2) :
        //
        //   psl[p] = psl[p] + k_liking * (1 - N) * (emP[p] - emN[p])
        //                                       * (1 - |psl[p]|)
        //
        // v3.5 - REFONTE selon update_police_liking de la reference
        // (rioter.gaml lignes 522-619). On itere sur les policiers en
        // vision et on met a jour leur entree individuelle dans le map.
        // Puis on agrege en faisant la moyenne pour avoir aggregated_psl
        // qui sera utilise dans f(L).
        //
        // Intuition : un manifestant qui n'a jamais croise un policier
        // n'a aucun grief contre lui. Le liking ne baisse QUE pour les
        // policiers qu'on a effectivement perçus en train de causer une
        // emotion negative.
        list<policier> pol_visibles <- policier at_distance VISION;
        float emN_courant <- detresse();
        loop p over: pol_visibles {
            string nom_p <- p.name;
            if not (nom_p in police_social_liking_with.keys) {
                police_social_liking_with[nom_p] <- 0.0;
            }
            float L_p <- police_social_liking_with[nom_p];
            // emP = 0 (pas d'emotions positives induites par police dans
            // notre modele -> simplification papier §3.2 : "Aucun
            // evenement ne declenche d'emotion positive"). emN = detresse
            // courante (somme ponderee des emotions negatives).
            float delta_p <- k_liking * (1.0 - neurotism)
                              * (-emN_courant)
                              * (1.0 - abs(L_p));
            police_social_liking_with[nom_p] <- max([-1.0,
                                                 min([1.0, L_p + delta_p])]);
        }
        // Agregation : moyenne des values du map. Si vide -> 0.
        if length(police_social_liking_with) > 0 {
            aggregated_psl <- mean(police_social_liking_with.values);
        } else {
            aggregated_psl <- 0.0;
        }
        // Miroir pour les courbes existantes.
        Lt_police <- aggregated_psl;
    }

    // ============================================================
    //  Algorithme 1 du papier : transitions d'etat
    // ============================================================
    //
    //  v3.5 - ALIGNEMENT EXACT SUR LE PAPIER ET LE CODE DE REFERENCE
    //  (rioter.gaml/handle_state_transition lignes 702-766).
    //
    //  Mecanisme :
    //    - T_v est FIXE a 1.0 pour tous, T_r FIXE a 0.7
    //    - L'heterogeneite vient de G et R (uniformes sur [0,1])
    //    - f(L) = 1 - 0.5 * |L| * 1_{L<0}  (papier §3.2)
    //    - La transition vers la violence necessite que L baisse,
    //      ce qui prend du temps -> emergence progressive
    //
    //  Plus de cooldown : la stabilite vient de la conjonction de
    //    (a) seuils eleves -> peu de bascules spontanees
    //    (b) decay des emotions BEN -> les peurs/coleres s'estompent
    //    (c) seuil violent->pacifique = 0.5 * T_v * f(L) (asymetrie
    //        deliberee : on entre plus vite qu'on ne sort de l'etat
    //        violent, papier algorithme 1, transition 2)
    reflex transitions_etat {
        float Pt    <- calc_proba_arrestation();
        float fL    <- f_appreciation(aggregated_psl);
        float seuil_attaque  <- attack_threshold * fL;
        float EmN   <- detresse();
        float risque <- grievance - risk_aversion * Pt;

        if etat_label = "pacifique" {
            // Transition 1 : pacifique -> violent
            //   (G - R*P) > T_v * f(L)
            if risque > seuil_attaque and energie > 0.0 {
                do transition_vers("violent");
            }
            // Transition 3 : pacifique -> retraite (panique)
            else if EmN > retreat_threshold and timer_fuite > DELAI_FUITE {
                do transition_vers("retraite");
            }

        } else if etat_label = "violent" {
            // Transition 5 : violent -> retraite (panique)
            if EmN > retreat_threshold and timer_fuite > DELAI_FUITE {
                do set_cible(nil);
                do transition_vers("retraite");
            }
            // Transition 2 : violent -> pacifique
            //   (G - R*P) < T_v * RATIO_V_TO_NEUTRAL * f(L)
            // L'asymetrie (entree T_v vs sortie 0.5 * T_v) cree de la
            // PERSISTANCE : une fois violent, l'agent ne redevient pas
            // pacifique au moindre changement de contexte. Cf. papier
            // §3.2, algorithme 1.
            else if has_belief(b_arret_imminent)
                    and risque < RATIO_V_TO_NEUTRAL * seuil_attaque {
                do set_cible(nil);
                do transition_vers("pacifique");
            }

        } else if etat_label = "retraite" {
            // Transition 6 : retraite -> violent
            //   (G - R*P*encercle) > T_v * f(L)
            // L'encerclement multiplie le terme de risque, ce qui le
            // rend en general defavorable a la violence (R*P grossit).
            // Sauf si l'agent est tres aggrieve : il "n'a plus rien a
            // perdre" et bascule en violent (papier §3.2).
            float risque_enc <- grievance - risk_aversion * Pt
                                 * (has_belief(b_encercle) ? 1.5 : 1.0);
            if risque_enc > seuil_attaque and energie > 0.0 {
                do transition_vers("violent");
            }
            // Transition 4 : retraite -> pacifique (calme retrouve)
            else if EmN < 0.15 {
                do transition_vers("pacifique");
            }
        }
    }

    // ================================================================
    //  PLANS BDI
    // ================================================================

    // ---- Marche pacifique : boids 3 regles --------------------------
    //
    //  L'idee : on combine 4 forces unitaires.
    //    - separation : repousse les voisins trop proches,
    //    - cohesion   : tend vers le barycentre des pacifiques voisins,
    //    - imitation  : aligne le heading sur la moyenne circulaire
    //                   des voisins,
    //    - repulsion mur : pousse vers le centre du rectangle quand
    //                      on s'approche d'un bord.
    //
    //  Les vecteurs sont TOUS normalises avant ponderation, sinon
    //  v_coh grossit lineairement avec la distance au centroide et
    //  finit par ecraser les autres regles — c'etait le bug visuel
    //  de la v2 (toute la foule sur un point).
    plan marcher_paisiblement intention: des_marcher priority: 1 {
        list<manifestant> tous <- (manifestant at_distance VISION)
                                   where (each != self);
        list<manifestant> trop_proches <- tous
                                          where ((each distance_to self) < BOID_SEPARATION);
        list<manifestant> pac_voisins  <- tous
                                          where (each.etat_label = "pacifique");
        list<manifestant> coh_zone <- pac_voisins
                                       where ((each distance_to self) < BOID_COHESION);
        list<manifestant> ali_zone <- pac_voisins
                                       where ((each distance_to self) < BOID_IMITATION);

        // (1) Separation : vecteur unitaire qui pointe loin du centroide
        //     des voisins trop proches.
        point v_sep <- {0.0, 0.0, 0.0};
        if not empty(trop_proches) {
            point centre_sep <- mean(trop_proches collect each.location);
            float sx <- location.x - centre_sep.x;
            float sy <- location.y - centre_sep.y;
            float n <- sqrt(sx * sx + sy * sy);
            if n > 0.01 { v_sep <- {sx / n, sy / n, 0.0}; }
        }

        // (2) Cohesion : vecteur unitaire vers le centroide du groupe.
        point v_coh <- {0.0, 0.0, 0.0};
        if not empty(coh_zone) {
            point centre <- mean(coh_zone collect each.location);
            float cx <- centre.x - location.x;
            float cy <- centre.y - location.y;
            float n <- sqrt(cx * cx + cy * cy);
            if n > 0.01 { v_coh <- {cx / n, cy / n, 0.0}; }
        }

        // (3) Imitation. Piege classique : faire `mean(each.heading)`
        //     puis cos/sin donne une direction fausse a cause de la
        //     nature circulaire des angles. Si la moitie va a 10° et
        //     l'autre a 350°, la moyenne arithmetique vaut 180° (=
        //     ouest) alors que la moyenne circulaire correcte vaut 0°.
        //     On convertit donc chaque heading en vecteur unitaire
        //     AVANT de moyenner.
        point v_imi <- {0.0, 0.0, 0.0};
        if not empty(ali_zone) {
            v_imi <- mean(ali_zone collect
                          {cos(each.heading), sin(each.heading), 0.0});
        }

        // (4) Repulsion des murs. La zone de declenchement depend du
        //     scenario (les murs sont sur des axes differents et ont
        //     des epaisseurs differentes).
        //     - Nasse  : murs L/R epais de 4m -> zone de repulsion
        //                commence a 6m du bord (= 4m mur + 2m buffer).
        //                Si on declenche seulement a x<4 on est deja
        //                DANS le mur, c'est trop tard.
        //     - Defile : trottoirs T/B epais de 1.2m -> zone de
        //                repulsion a 3.5m du bord.
        //     L'axe oppose (Y en nasse, X en defile) ne genere pas de
        //     repulsion (barrages humains gerent le confinement Y en
        //     nasse, torus gere X en defile).
        point v_wall <- {0.0, 0.0, 0.0};
        if scenario = "nasse" {
            float marge_x_nasse <- 6.0;
            if location.x < marge_x_nasse                  { v_wall <- v_wall + { 1.0,  0.0, 0.0}; }
            if location.x > route_longueur - marge_x_nasse { v_wall <- v_wall + {-1.0,  0.0, 0.0}; }
            // Petite repulsion des barrages humains pour limiter la
            // pression sur la police (sans empecher d'aller s'y heurter).
            float marge_y_nasse <- 3.5;
            if location.y < marge_y_nasse                  { v_wall <- v_wall + { 0.0,  1.0, 0.0}; }
            if location.y > route_largeur - marge_y_nasse  { v_wall <- v_wall + { 0.0, -1.0, 0.0}; }
        } else {
            float marge_y_defile <- 3.5;
            if location.y < marge_y_defile                  { v_wall <- v_wall + { 0.0,  1.0, 0.0}; }
            if location.y > route_largeur - marge_y_defile  { v_wall <- v_wall + { 0.0, -1.0, 0.0}; }
        }

        // (5) Marche directionnelle (defile uniquement).
        //  Un defile, c'est une foule qui AVANCE dans une direction
        //  globale. Sans biais directionnel, les boids tournent en
        //  rond. Ici on ajoute une force constante vers l'est (axe X
        //  positif) avec un decalage individuel `biais_marche_deg`
        //  (~25° d'ecart-type) pour que chaque agent zigzague un peu.
        //  Resultat attendu : la foule entiere derive vers la droite,
        //  sort par le bord droit et reapparait a gauche (torus),
        //  formant une "vague" continue. C'est la remarque encadrants.
        point v_march <- {0.0, 0.0, 0.0};
        if scenario = "defile" {
            // En GAMA cos/sin attendent des degres (pas des radians).
            // Donc on passe directement biais_marche_deg.
            v_march <- {cos(biais_marche_deg), sin(biais_marche_deg), 0.0};
        }

        // Combinaison ponderee. v3.2 : on remonte la force de
        // repulsion des murs (mur 4.0 au lieu de 2.5) parce qu'on
        // voyait encore des manifestants colles aux facades en demo.
        //   - separation 3.0 : dispersion nette, pas de grappes
        //   - cohesion   0.15: sentiment de groupe minimal
        //   - imitation  1.2 : direction commune
        //   - mur        4.0 : repulsion FORTE des bordures
        //   - marche     2.0 : derive vers l'est (defile uniquement)
        point v <- v_sep * 3.0 + v_coh * 0.15 + v_imi * 1.2 + v_wall * 4.0 + v_march * 2.0;

        // ---- Mouvement reel ----------------------------------------
        //  Probleme decouvert v3.3 : meme sans bounds:, do move clippe
        //  la position a la shape du monde (parce que global:torus=false).
        //  Le wrap manuel qui suivait do move ne se declenchait donc
        //  JAMAIS en defile : tous les agents s'accumulaient au bord
        //  droit. v3.4 : on calcule la position cible dans des variables
        //  LOCALES, on applique le wrap X et le clamp Y AVANT d'assigner
        //  location. Comme ça GAMA ne voit jamais de coordonnee hors-bornes.
        //
        //  Vitesse en defile : 0.7 m/cycle en marche, 0.4 en wander.
        //  En nasse on conserve do move + bounds:free_space (les murs
        //  lateraux sont reels, le clipping GAMA est notre ami ici).
        if (v.x * v.x + v.y * v.y) < 0.0001 {
            if scenario = "defile" {
                // Wander manuel : on perturbe legerement le heading
                // puis on avance.
                heading <- heading + rnd(-15.0, 15.0);
                float new_x <- location.x + 0.4 * cos(heading);
                float new_y <- location.y + 0.4 * sin(heading);
                // Wrap X (mirror): tout au bout a droite -> reapparait
                // a gauche. Tout au bout a gauche -> reapparait a droite.
                if new_x < 0.0              { new_x <- new_x + route_longueur; }
                if new_x >= route_longueur  { new_x <- new_x - route_longueur; }
                // Clamp Y : trottoirs en dur en haut et en bas.
                if new_y < 1.5                       { new_y <- 1.5; }
                if new_y > route_largeur - 1.5       { new_y <- route_largeur - 1.5; }
                location <- {new_x, new_y, 0.0};
            } else {
                do wander speed: 0.4 amplitude: 30.0 bounds: free_space;
            }
        } else {
            float h <- atan2(v.y, v.x);
            if scenario = "defile" {
                heading <- h;
                float new_x <- location.x + 0.7 * cos(h);
                float new_y <- location.y + 0.7 * sin(h);
                if new_x < 0.0              { new_x <- new_x + route_longueur; }
                if new_x >= route_longueur  { new_x <- new_x - route_longueur; }
                if new_y < 1.5                       { new_y <- 1.5; }
                if new_y > route_largeur - 1.5       { new_y <- route_largeur - 1.5; }
                location <- {new_x, new_y, 0.0};
            } else {
                do move heading: h speed: 0.7 bounds: free_space;
            }
        }
    }

    // ---- Plan d'attaque ---------------------------------------------
    //
    //  Choix de cible via la fonction d'utilite U du papier
    //  (proche + peu d'autres dessus = score eleve), puis poursuite
    //  jusqu'a portee de frappe (DIST_HIT). On consomme de l'energie
    //  a chaque cycle d'attaque ; si elle tombe a 0, on redevient
    //  pacifique (epuisement physique).
    plan attaquer_cible intention: des_attaquer priority: 3 {
        if energie <= 0.0 {
            // Epuisement physique : on redevient pacifique. Le plan
            // s'arretera "naturellement" au prochain tick puisque
            // l'intention attaquer_cible n'existera plus.
            do transition_vers("pacifique");
        } else {
            // Si pas de cible (ou cible morte), on en choisit une.
            if cible_attaque = nil or dead(cible_attaque) {
                do choisir_cible;
            }

            if cible_attaque != nil and not dead(cible_attaque) {
                float d <- self distance_to cible_attaque;
                if d > DIST_HIT {
                    // goto n'accepte pas bounds:. On clamp apres pour
                    // garantir qu'on ne traverse pas un mur en
                    // chargeant sur un policier qui en serait proche.
                    do goto target: cible_attaque speed: 1.3;
                    do clamp_loc;
                } else {
                    // A portee : on "tape". Pour les objets c'est gere
                    // par leur reflex etre_attaque (qui detecte les
                    // violents proches dont cible_attaque = self).
                    if scenario = "defile" {
                        do wander speed: 0.2 amplitude: 60.0;
                    } else {
                        do wander speed: 0.2 amplitude: 60.0 bounds: free_space;
                    }
                }
                energie <- energie - 1.0;
            } else {
                // Aucune cible viable : wander frustre.
                if scenario = "defile" {
                    do wander speed: 0.8 amplitude: 60.0;
                } else {
                    do wander speed: 0.8 amplitude: 60.0 bounds: free_space;
                }
                energie <- energie - 0.5;
            }
        }
    }

    // Selection de la cible : fonction d'utilite U.
    // U(c) = ln(2 + nb_autres_attaquants(c)) / d(self, c)^2
    // Plus c'est proche, mieux c'est. Plus il y a d'autres qui
    // attaquent la meme cible, mieux c'est (effet de meute).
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
                float U_c <- ln(2.0 + float(nb_a)) / (d * d);
                if U_c > meilleur_U {
                    meilleur_U <- U_c;
                    meilleure  <- c;
                }
            }
            do set_cible(meilleure);
        }
    }

    // ---- Plan de fuite ----------------------------------------------
    //
    //  On s'eloigne du barycentre des policiers proches. Si aucun
    //  policier en vue (cas typique : panique par contagion), on
    //  wander rapide pour evacuer la zone. La fuite consomme aussi
    //  de l'energie, sinon un agent reste en retraite indefiniment.
    plan fuir_danger intention: des_fuir priority: 4 {
        list<policier> pol_proches <- policier at_distance VISION;
        if not empty(pol_proches) {
            point centre_pol <- mean(pol_proches collect each.location);
            float dx <- location.x - centre_pol.x;
            float dy <- location.y - centre_pol.y;
            float h_fuite <- atan2(dy, dx);
            if scenario = "defile" {
                // v3.4 : on calcule new_x/new_y et on applique le wrap
                // X + clamp Y AVANT d'assigner location, sinon GAMA
                // clippe a la shape du monde et le wrap ne marche pas.
                heading <- h_fuite;
                float new_x <- location.x + 1.7 * cos(h_fuite);
                float new_y <- location.y + 1.7 * sin(h_fuite);
                if new_x < 0.0              { new_x <- new_x + route_longueur; }
                if new_x >= route_longueur  { new_x <- new_x - route_longueur; }
                if new_y < 1.5                       { new_y <- 1.5; }
                if new_y > route_largeur - 1.5       { new_y <- route_largeur - 1.5; }
                location <- {new_x, new_y, 0.0};
            } else {
                // En nasse on conserve goto + clamp_loc.
                float norm <- max([0.01, sqrt(dx * dx + dy * dy)]);
                point dest <- {location.x + dx / norm * 3.0,
                               location.y + dy / norm * 3.0, 0.0};
                dest <- {min([route_longueur - 4.5, max([4.5, dest.x])]),
                         min([route_largeur - 0.5, max([0.5, dest.y])]),
                         0.0};
                do goto target: dest speed: 1.7;
                do clamp_loc;
            }
        } else {
            if scenario = "defile" {
                heading <- heading + rnd(-30.0, 30.0);
                float new_x <- location.x + 1.2 * cos(heading);
                float new_y <- location.y + 1.2 * sin(heading);
                if new_x < 0.0              { new_x <- new_x + route_longueur; }
                if new_x >= route_longueur  { new_x <- new_x - route_longueur; }
                if new_y < 1.5                       { new_y <- 1.5; }
                if new_y > route_largeur - 1.5       { new_y <- route_largeur - 1.5; }
                location <- {new_x, new_y, 0.0};
            } else {
                do wander speed: 1.2 amplitude: 60.0 bounds: free_space;
            }
        }
        energie <- energie - 0.5;
    }

    // ---- Aspect graphique -------------------------------------------
    aspect base {
        rgb couleur <- (etat_label = "violent")  ? #red :
                       ((etat_label = "retraite") ? #green : #black);
        draw circle(0.7) color: couleur border: #darkgray;
    }
}


// =====================================================================
//  EXPERIENCE
// =====================================================================
experiment VEP_v3_GUI type: gui {

    parameter "Scenario"               var: scenario among: ["nasse", "defile"];
    parameter "Nb manifestants"        var: nb_manifestants min: 50 max: 400;
    parameter "Nb policiers"           var: nb_policiers    min: 6  max: 60;
    parameter "Contagion emotionnelle" var: avec_contagion_emotionnelle;
    parameter "Objets destructibles"   var: avec_objets;

    output {

        display "Manifestation" type: 2d {
            graphics "fond" {
                draw zone_route color: #lightgray border: #darkgray;
            }
            species mur                aspect: base;
            species objet_destructible aspect: base;
            species manifestant        aspect: base;
            species policier           aspect: base;
            species equipe             aspect: base transparency: 0.7;
            species unite_arrestation  aspect: base;
        }

        display "Dynamique des etats" type: 2d {
            chart "Manifestants par etat" type: series background: #white {
                data "Pacifiques"   value: manifestant count (each.etat_label = "pacifique") color: #black;
                data "Violents"     value: nb_violents      color: #red;
                data "Retraite"     value: nb_retraite      color: #green;
                data "Arrestations" value: nb_arrestations  color: #orange;
                data "Objets dets"  value: nb_objets_detruits color: #purple;
            }
        }

        display "Liking police (Lt)" type: 2d {
            chart "Appreciation envers la police" type: series background: #white {
                data "max L"
                     value: empty(manifestant) ? 0.0 : max(manifestant collect each.Lt_police)
                     color: #green;
                data "moyenne L"
                     value: empty(manifestant) ? 0.0 : mean(manifestant collect each.Lt_police)
                     color: #blue;
                data "min L"
                     value: empty(manifestant) ? 0.0 : min(manifestant collect each.Lt_police)
                     color: #red;
            }
        }

        // V4.0 : courbes cote police (algorithme V2).
        display "Etat emotionnel police" type: 2d {
            chart "Stress / Colere / Agressivite (moyennes)" type: series background: #white {
                data "Stress moyen"
                     value: empty(policier) ? 0.0 : mean(policier collect each.stress)
                     color: #orange;
                data "Colere moyenne"
                     value: empty(policier) ? 0.0 : mean(policier collect each.anger)
                     color: #red;
                data "Agressivite moyenne"
                     value: empty(policier) ? 0.0 : mean(policier collect each.aggressivite)
                     color: #darkred;
                data "Seuil theta_p"
                     value: SEUIL_AGGRESS
                     color: #gray;
            }
        }

        display "Arrestations" type: 2d {
            chart "Arrestations cumulees" type: series background: #white {
                data "Total arrestations"
                     value: nb_arrestations
                     color: #orange;
                data "Arrestations passives (illegitimes)"
                     value: nb_arrestations_passives
                     color: #red;
                data "Ordres emis par l'equipe"
                     value: nb_ordres_emis
                     color: #blue;
            }
        }

        monitor "Cycle"            value: cycle;
        monitor "Nb pacifiques"    value: manifestant count (each.etat_label = "pacifique");
        monitor "Nb violents"      value: nb_violents;
        monitor "Nb retraite"      value: nb_retraite;
        monitor "Nb arrestations"  value: nb_arrestations;
        monitor "Nb objets dets."  value: nb_objets_detruits;
        monitor "Ratio violents"
                value: (nb_manifestants > 0)
                       ? (float(nb_violents) / float(nb_manifestants))
                       : 0.0;

        // V4.0 : monitors algorithme policier V2.
        monitor "Nb arrestations passives" value: nb_arrestations_passives;
        monitor "Nb ordres emis"           value: nb_ordres_emis;
        monitor "Stress moyen police"
                value: empty(policier) ? 0.0 : mean(policier collect each.stress);
        monitor "Colere moyenne police"
                value: empty(policier) ? 0.0 : mean(policier collect each.anger);
        monitor "Agressivite moyenne"
                value: empty(policier) ? 0.0 : mean(policier collect each.aggressivite);
        monitor "Nb policiers en intervention"
                value: policier count (each.etat_label = "intervention");
        // Indicateurs de declenchement (lus sur la 1ere equipe).
        monitor "Cond A (vandalisme)"
                value: empty(equipe) ? false : first(equipe).cond_A_active;
        monitor "Cond B (contact policier)"
                value: empty(equipe) ? false : first(equipe).cond_B_active;
        monitor "Cond C (masse critique)"
                value: empty(equipe) ? false : first(equipe).cond_C_active;
    }
}
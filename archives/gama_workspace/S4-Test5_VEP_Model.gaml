/**
 * VEP — Violence Emergence in Protests (v3)
 *
 * Sujet PFE   : Modelisation et simulation multi-agents de l'emergence
 *               de la violence dans des manifestations.
 * Encadrants  : Julien Saunier (LITIS Rouen) & Gregory Bonnet (GREYC Caen).
 * Auteur      : Ayoub Laouad.
 *
 * Cette version (v3) reprend fidelement la structure du modele de
 * reference Rosenberger / Saunier / Sabouret (cf. depot
 * github.com/julien-rsbrg/ModelViolenceEmergenceInProtests) et corrige
 * les ecueils de la v2 (S3-Test6) :
 *
 *   - Nasse : on retire les murs en haut et en bas. La fermeture du
 *     rectangle se fait UNIQUEMENT par les barrages humains (police).
 *     Seuls les murs gauche et droite subsistent. C'est le point
 *     reformule par les encadrants : "ce sont les flics qui ferment,
 *     pas les murs".
 *
 *   - Defile : environnement torique sur l'axe X. Quand un manifestant
 *     sort par la gauche, il reapparait par la droite (et inversement).
 *     Les murs en haut et en bas ne sont jamais franchissables.
 *
 *   - Police passee en architecture BDI/BEN complete (et plus seulement
 *     "BDI light"). Chaque policier a ses propres beliefs/desires/plans
 *     et ses propres emotions. C'est la base sur laquelle on pourra
 *     greffer ensuite les facteurs doctrinaires de Feld 1970.
 *
 *   - L'etat (pacifique / violent / retraite) et la cible sont portes
 *     par des beliefs/predicats. La variable etat_label survit en miroir
 *     uniquement pour les courbes et la couleur d'affichage.
 *
 *   - Boids 3 regles + repulsion murs : separation, cohesion, imitation
 *     (alignment). Sans la 3e regle, la cohesion seule fait converger
 *     toute la foule au centroide — c'etait LE bug visuel de la v2.
 *
 *   - Transition vers la violence graduelle : seuils tires par agent
 *     U(0, 0.15) au lieu d'un seuil global Tv. Resultat : certains
 *     basculent vite (seuil bas), d'autres jamais. La diffusion par
 *     contagion emotionnelle prend ensuite le relais.
 *
 *   - Arrestation : 3 policiers + delai d'engagement + accumulation
 *     de contributions, comme dans le papier (algorithme 2 et §3.3).
 *     Quand l'unite se dissout, les policiers rentrent en formation.
 *
 *   - Fuite (retreat) : declenchee quand la detresse emotionnelle
 *     depasse retreat_threshold. La fuite consomme de l'energie et
 *     finit par ramener l'agent au pacifique quand la pression baisse.
 *
 * Calibration : on reste sur les ordres de grandeur du papier.
 *   attack_threshold ~ U(0, 0.15)    (seuil de basculement violent)
 *   retreat_threshold ~ U(0.3, 0.7)  (seuil de basculement retraite)
 *   k_epstein         = 2.3          (Epstein 2002, civil violence)
 *   k_liking          = 0.0017       (configuration Julien)
 *
 * Pistes restantes (extensions PFE) :
 *   (A) Facteurs doctrinaires cote police (Feld 1970) : se branche sur
 *       les beliefs/desires de l'espece policier.
 *   (B) Couplage griefs <-> legitimite percue (Lemos 2016) : l'attribut
 *       Lt_police est deja calcule, il reste a en faire un input du
 *       grievance dynamique.
 */

model VEP_v3


global torus: false {

    // ============================================================
    //  Parametres scenario (exposes dans l'IHM)
    // ============================================================
    string scenario       <- "nasse";   // "nasse" | "defile"
    int    nb_manifestants <- 200;
    int    nb_policiers    <- 30;       // total, reparti en deux equipes
    bool   avec_contagion_emotionnelle <- true;
    bool   avec_objets     <- true;
    bool   enregistrer_logs <- false;   // sortie CSV legere, inspiree de common_simulation.gaml
    int    periode_logs     <- 50;

    // ============================================================
    //  Parametres modele (cf. Rosenberger 2025 §4.1)
    // ============================================================
    // Calibration des seuils par agent. La premiere version avait des
    // seuils trop bas (mean attack_threshold ~ 0.075) qui faisaient
    // basculer toute la foule en violence des le premier cycle. Les
    // valeurs ci-dessous donnent une emergence progressive : quelques
    // violents apparaissent vers 30-60s, le reste suit par contagion
    // sur 2-4 minutes simulees.
    //
    // grievance ~ U(0.2, 0.7)         : la plupart des manifestants
    //                                    ne sont pas a un niveau extreme
    //                                    de ressentiment initial.
    // risk_aversion ~ U(0.3, 0.9)     : la majorite preferent eviter
    //                                    l'arrestation.
    // attack_threshold ~ U(0.20, 0.45): il faut une marge nette entre
    //                                    griefs et risque pour basculer.
    // retreat_threshold ~ U(0.55, 0.90): il faut une vraie panique
    //                                    accumulee, pas juste un policier
    //                                    qui passe.
    // ATTENTION : ces 4 intervalles sont co-calibres. Si on remonte
    // grievance, il faut remonter attack_threshold en consequence.
    // Sinon on retombe sur le bug v3.0 (tout le monde violent au
    // premier cycle parce que grievance > seuil_attaque sans contact
    // avec la police).
    // Valeurs reprises des configurations testees de Julien :
    // simulations_*_{0,1,2,3,4,5,010,013,100,103}.gaml
    // Dans ces runs, grievance et risk_aversion couvrent [0,1],
    // attack_threshold est fixe a 1.0, retreat_threshold a 0.7.
    // La violence n'apparait donc pas "par magie" au cycle 1 : elle
    // emerge quand les evenements policiers degradent le liking L.
    float GRIEVANCE_MIN     <- 0.0;
    float GRIEVANCE_MAX     <- 1.0;
    float RISK_AV_MIN       <- 0.0;
    float RISK_AV_MAX       <- 1.0;
    float ATTACK_TH_MIN     <- 1.0;
    float ATTACK_TH_MAX     <- 1.0;
    float RETREAT_TH_MIN    <- 0.7;
    float RETREAT_TH_MAX    <- 0.7;

    // Constantes physiques / cognitives
    float k_epstein <- 2.3;             // Epstein 2002, civil violence
    float k_liking  <- 0.0017;          // valeur des configurations kettling/path de Julien
    float MAX_LIKING_INFLUENCE <- 0.5;  // P_max_liking_influence_to_violence
    float emotion_decay <- 0.25;        // step/4 dans le projet reference

    float VISION         <- 7.0;       // distance de perception
    float DIST_INTRUSION <- 1.2;       // proxemie Hall 1971 (intime)
    float DIST_ARREST    <- 0.5;       // distance d'engagement physique, P_arrest_dist
    float DIST_HIT       <- 1.5;       // distance d'attaque sur objet/policier
    int   N_MIN_UNIT     <- 3;         // taille minimum d'une unite d'arrestation
    float DELAI_ENGAGEMENT <- 1.0;     // v3.3 : reduit de 2 a 1 cycle. Une fois en place, l'arrestation commence quasi-immediatement
    float PORTEE_ENGAGEMENT_EQUIPE <- 20.0;  // P_dmax_my_position_team
    int   ARREST_COOLDOWN_EQUIPE <- 10;      // evite le dispatch massif d'unites en un seul cycle
    float DIST_MAX_ORIGINE_POLICE <- 22.0;   // garde les policiers rattaches au secteur

    // ---- Cooldown anti-flip-flop ----------------------------------
    // Apres une transition d'etat, on bloque toute autre bascule
    // pendant TRANSITION_COOLDOWN cycles. Sinon les agents oscillent
    // pacifique <-> violent <-> retraite a chaque tick, ce qui donne
    // les pics verticaux qu'on voit sur les courbes de la v3.0.
    int   TRANSITION_COOLDOWN <- 25;

    // Calibration Boids (separation/cohesion/imitation/repulsion mur)
    // Densite cible : ~3m entre voisins. Si BOID_COHESION depasse,
    // chaque agent voit "trop" de monde et la foule s'agglutine.
    float BOID_SEPARATION <- 1.8;     // remontee depuis 1.5
    float BOID_COHESION   <- 2.5;     // baissee depuis 3.0
    float BOID_IMITATION  <- 3.5;
    float MARGE_MUR       <- 4.0;   // augmente : la zone de repulsion deborde franchement sur le couloir (les boids voient le mur de plus loin et ont le temps de l'eviter)

    // Limites comportementales
    float RATIO_INFERIORITE <- 3.0;     // valeur Nassauer / config Julien
    int   DUREE_EMOTION     <- 4;       // emotion_decay=step/4 dans le projet reference
    float ENERGIE_MAX       <- 300.0;
    int   DELAI_FUITE       <- 300;     // lifetime_triedRetreat = 5 minutes
    int   NB_OBJETS         <- 5;

    // ============================================================
    //  Geometrie
    // ============================================================
    // Les deux scenarios ont des proportions tres differentes :
    //   - Nasse  : espace 50x50 avec couloir VERTICAL de 20m. Le couloir
    //              est encadre a gauche/droite par deux masses baties,
    //              ferme en haut/bas par des barrages humains. C'est la
    //              configuration de la figure (b) du papier. La taille
    //              a ete augmentee v3.2 pour rendre les murs visiblement
    //              plus epais a l'ecran.
    //   - Defile : espace 50x50 avec rue HORIZONTALE de 20m. La rue
    //              s'etire en X (avec bouclage torus). Les batiments
    //              sont en haut/bas et la police escorte le long.
    // Geometrie de reference : espace 50x50, couloir de 20m.
    // - nasse  : batiments gauche/droite, couloir vertical.
    // - defile : batiments haut/bas, rue horizontale torique.
    float ENV_SIZE        <- 50.0;
    float COULOIR_LARGEUR <- 20.0;
    float obstacle_epaisseur <- (ENV_SIZE - COULOIR_LARGEUR) / 2.0;

    float route_longueur <- ENV_SIZE;  // axe X
    float route_largeur  <- ENV_SIZE;  // axe Y
    geometry shape       <- rectangle(route_longueur, route_largeur);
    geometry zone_route  <- shape;
    geometry free_space  <- shape;   // zone navigable, mise a jour apres creation des murs
    float x_couloir_min <- (scenario = "nasse")  ? obstacle_epaisseur : 0.0;
    float x_couloir_max <- (scenario = "nasse")  ? route_longueur - obstacle_epaisseur : route_longueur;
    float y_couloir_min <- (scenario = "defile") ? obstacle_epaisseur : 0.0;
    float y_couloir_max <- (scenario = "defile") ? route_largeur - obstacle_epaisseur : route_largeur;

    string log_run_id <- string(#now, "yyyy-MM-dd_HH-mm-ss");
    string dossier_logs <- "./results/vep_v3";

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
    float moyenne_Lt_police <- 0.0;
    float min_Lt_police <- 0.0;
    float max_Lt_police <- 0.0;
    float indice_epstein <- 0.0;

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
        if enregistrer_logs {
            do sauver_configuration;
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
    //  barrage, repartis sur 20m de couloir. C'est proche des fichiers
    //  simulation_kettling_2/3 du projet de Julien.
    // ============================================================
    action init_nasse {
        // ---- Murs : sur les deux cotes lateraux (gauche et droite)
        // Geometrie de Julien : monde 50x50, couloir central de 20m.
        // Les "murs" sont les batiments/facades lateraux.
        do creer_mur(rectangle(obstacle_epaisseur, route_largeur)
                     at_location {obstacle_epaisseur / 2.0, route_largeur / 2.0, 0.0});
        do creer_mur(rectangle(obstacle_epaisseur, route_largeur)
                     at_location {route_longueur - obstacle_epaisseur / 2.0,
                                  route_largeur / 2.0, 0.0});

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
            centre_secteur::{route_longueur / 2.0, 1.0, 0.0}
        ];
        create equipe with: [
            formation_type::"barrage_nord",
            indice_equipe::1,
            centre_secteur::{route_longueur / 2.0, route_largeur - 1.0, 0.0}
        ];

        // ---- Placement des policiers en LIGNE UNIQUE
        // Chaque equipe recoit nb_policiers/2 hommes, alignes a peu
        // pres regulierement le long de la largeur du couloir (axe X).
        list<equipe> les_equipes <- list<equipe>(equipe);
        int nb_par_eq <- nb_policiers div length(les_equipes);

        loop iEq from: 0 to: length(les_equipes) - 1 {
            equipe eq <- les_equipes[iEq];
            // y de la ligne : au sud, y=1 ; au nord, y=route_largeur-1.
            float y_ligne <- (eq.formation_type = "barrage_sud")
                             ? 1.0 : (route_largeur - 1.0);

            // Distribution reguliere sur la largeur (axe X).
            float largeur_utile <- x_couloir_max - x_couloir_min - 1.0;
            loop j from: 0 to: nb_par_eq - 1 {
                float frac <- (float(j) + 0.5) / float(nb_par_eq);
                float x_pos <- x_couloir_min + 0.5 + frac * largeur_utile;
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
            location <- {rnd(x_couloir_min + 1.0, x_couloir_max - 1.0),
                         rnd(4.0, route_largeur - 4.0), 0.0};
            heading <- rnd(360.0);
        }

        // ---- Objets : pas de respawn en nasse (remarque encadrants)
        if avec_objets {
            create objet_destructible number: NB_OBJETS {
                location <- {rnd(x_couloir_min + 2.0, x_couloir_max - 2.0),
                             rnd(6.0, route_largeur - 6.0), 0.0};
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
        // Batiments haut/bas comme dans protest_configuration/path.gaml :
        // ils laissent une rue centrale de 20m.
        do creer_mur(rectangle(route_longueur, obstacle_epaisseur)
                     at_location {route_longueur / 2.0, obstacle_epaisseur / 2.0, 0.0});
        do creer_mur(rectangle(route_longueur, obstacle_epaisseur)
                     at_location {route_longueur / 2.0,
                                  route_largeur - obstacle_epaisseur / 2.0, 0.0});

        free_space <- shape;
        ask mur { free_space <- free_space - shape; }

        // Deux escortes : sud et nord, le long des trottoirs.
        create equipe with: [
            formation_type::"escorte_sud",
            indice_equipe::0,
            centre_secteur::{route_longueur / 2.0, y_couloir_min + 1.0, 0.0}
        ];
        create equipe with: [
            formation_type::"escorte_nord",
            indice_equipe::1,
            centre_secteur::{route_longueur / 2.0, y_couloir_max - 1.0, 0.0}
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
                         rnd(y_couloir_min + 2.0, y_couloir_max - 2.0), 0.0};
            // Petit biais initial vers l'est (manifestation qui defile).
            // Ce n'est pas obligatoire, mais ca donne un mouvement
            // collectif des le debut, plus parlant en demo.
            heading <- gauss(0.0, 30.0);
        }

        if avec_objets {
            create objet_destructible number: NB_OBJETS {
                location <- {rnd(5.0, route_longueur - 5.0),
                             rnd(y_couloir_min + 2.0, y_couloir_max - 2.0), 0.0};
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
        if empty(manifestant) {
            moyenne_Lt_police <- 0.0;
            min_Lt_police <- 0.0;
            max_Lt_police <- 0.0;
            indice_epstein <- 0.0;
        } else {
            moyenne_Lt_police <- mean(manifestant collect each.Lt_police);
            min_Lt_police <- min(manifestant collect each.Lt_police);
            max_Lt_police <- max(manifestant collect each.Lt_police);
            float mean_grievance <- mean(manifestant collect each.grievance);
            float mean_risk <- max([0.01, mean(manifestant collect each.risk_aversion)]);
            indice_epstein <- (float(nb_violents) / float(max([1, length(manifestant)])))
                              * mean_grievance / mean_risk;
        }
        // nb_arrestations et nb_objets_detruits sont incrementes
        // depuis unite_arrestation.terminer_arrestation et
        // objet_destructible.etre_attaque respectivement.
    }

    action sauver_configuration {
        save [
            "scenario"::scenario,
            "nb_manifestants"::nb_manifestants,
            "nb_policiers"::nb_policiers,
            "grievance_min"::GRIEVANCE_MIN,
            "grievance_max"::GRIEVANCE_MAX,
            "risk_aversion_min"::RISK_AV_MIN,
            "risk_aversion_max"::RISK_AV_MAX,
            "attack_threshold_min"::ATTACK_TH_MIN,
            "attack_threshold_max"::ATTACK_TH_MAX,
            "retreat_threshold_min"::RETREAT_TH_MIN,
            "retreat_threshold_max"::RETREAT_TH_MAX,
            "k_liking"::k_liking,
            "distance_arrestation"::DIST_ARREST,
            "portee_engagement_equipe"::PORTEE_ENGAGEMENT_EQUIPE
        ]
        to: dossier_logs + "/" + log_run_id + "_configuration.json"
        format: "json"
        rewrite: true;
    }

    reflex enregistrer_metrics when: enregistrer_logs and ((cycle mod periode_logs) = 0) {
        save [
            "cycle"::cycle,
            "time"::time,
            "scenario"::scenario,
            "pacifiques"::(manifestant count (each.etat_label = "pacifique")),
            "violents"::nb_violents,
            "retraite"::nb_retraite,
            "arrestations"::nb_arrestations,
            "objets_detruits"::nb_objets_detruits,
            "unites_arrestation"::length(unite_arrestation),
            "moyenne_Lt_police"::moyenne_Lt_police,
            "min_Lt_police"::min_Lt_police,
            "max_Lt_police"::max_Lt_police,
            "indice_epstein"::indice_epstein
        ]
        to: dossier_logs + "/" + log_run_id + "_metrics.csv"
        format: "csv"
        rewrite: false
        header: cycle = 0;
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
    int  resistance         <- 180;     // P_resistance_init_items = 3*1*60/step
    int  resistance_max     <- 180;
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
            resistance <- resistance_max;
        }
    }

    aspect base {
        if not detruit {
            // Taille proportionnelle aux PV restants, ça permet de voir
            // l'objet se "ronger" sous les coups dans l'IHM.
            draw square(0.5) color: #yellow border: #orange;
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
    int cycle_dernier_dispatch <- -100000;

    // Distance max d'engagement : au-dela, l'unite est trop loin du
    // secteur pour valoir la peine d'etre dispatchee.
    float portee_engagement <- PORTEE_ENGAGEMENT_EQUIPE;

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

        // 3) Dispatch cadence comme dans le modele de reference :
        //    une equipe ne cree qu'une unite a la fois par fenetre de
        //    decision. L'ancienne boucle creait plusieurs trios dans
        //    le meme cycle, ce qui expliquait la courbe orange qui
        //    avalait presque toute la population.
        if (cycle - cycle_dernier_dispatch) >= ARREST_COOLDOWN_EQUIPE {
            list<policier> dispos <- membres where (each.unite_courante = nil
                                                    and not dead(each));
            list<manifestant> cibles_pot <- manifestant where (
                each.etat_label = "violent"
                and not (deja_cibles contains each)
            );

            if length(dispos) >= N_MIN_UNIT and not empty(cibles_pot) {
                manifestant cible_choisie <- nil;
                float meilleure_distance <- 1e9;
                loop c over: cibles_pot {
                    float dmin <- 1e9;
                    loop p over: dispos {
                        float dx_dist <- abs(p.location.x - c.location.x);
                        if scenario = "defile" {
                            dx_dist <- min([dx_dist, route_longueur - dx_dist]);
                        }
                        float dy_dist <- abs(p.location.y - c.location.y);
                        float dpc <- sqrt(dx_dist * dx_dist + dy_dist * dy_dist);
                        if dpc < dmin { dmin <- dpc; }
                    }
                    if dmin < portee_engagement and dmin < meilleure_distance {
                        meilleure_distance <- dmin;
                        cible_choisie <- c;
                    }
                }
                if cible_choisie != nil {
                    list<policier> trio <- N_MIN_UNIT first_of (
                        dispos sort_by (each distance_to cible_choisie)
                    );
                    equipe parent_ref <- self;
                    unite_arrestation nouvelle_u <- nil;

                create unite_arrestation {
                    cible            <- cible_choisie;
                    membres_unite    <- trio;
                    equipe_parent    <- parent_ref;
                    cycle_creation   <- cycle;
                    loop p over: membres_unite {
                        p.unite_courante <- self;
                        ask p {
                            if has_desire(des_tenir_pos)   { do remove_desire(des_tenir_pos); }
                            if has_desire(des_revenir_pos) { do remove_desire(des_revenir_pos); }
                            do add_belief(b_en_arrestation);
                            do add_desire(des_proteger, 5.0);
                        }
                    }
                    nouvelle_u <- self;
                }
                    unites_actives <- unites_actives + [nouvelle_u];
                    cycle_dernier_dispatch <- cycle;
                    deja_cibles <- deja_cibles + [cible_choisie];
                }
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
    manifestant    cible          <- nil;
    list<policier> membres_unite  <- [];
    equipe         equipe_parent  <- nil;
    int            contributions  <- 0;
    int            resist_init    <- 15;    // int(5*3/step) dans les configurations de Julien
    int            cycle_creation <- 0;
    bool           terminee       <- false;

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
                if p != nil and not dead(p) {
                    float dx_dist <- abs(p.location.x - cible.location.x);
                    if scenario = "defile" {
                        dx_dist <- min([dx_dist, route_longueur - dx_dist]);
                    }
                    float dy_dist <- abs(p.location.y - cible.location.y);
                    if sqrt(dx_dist * dx_dist + dy_dist * dy_dist) < DIST_ARREST {
                        contributions <- contributions + 1;
                    }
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
        if cible != nil and not dead(cible) {
            ask cible { do die; }
        }
        nb_arrestations <- nb_arrestations + 1;
        do dissoudre;
    }

    action dissoudre {
        // On libere chaque policier. Le plan revenir_a_position
        // (priorite intermediaire) se chargera de les ramener.
        loop p over: membres_unite {
            if p != nil and not dead(p) {
                ask p {
                    if has_belief(b_en_arrestation) { do remove_belief(b_en_arrestation); }
                    if has_desire(des_proteger)    { do remove_desire(des_proteger); }
                    do remove_intention(des_proteger, true);
                    do add_desire(des_revenir_pos, 4.0);
                    unite_courante <- nil;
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
    float resistance      <- 1000.0;    // P_police_resistance_init, policiers non destructibles en v1
    float vitesse_marche  <- 1.0;
    float vitesse_engagement <- 1.6;

    // ---- Init BDI ---------------------------------------------------
    init {
        // Desir de routine : tenir la formation. Le BDI selectionnera
        // ce plan tant qu'il n'y a pas de violent a arreter.
        do add_desire(des_tenir_pos, 1.0);
    }

    // ---- Filet de securite : on clampe la position dans le couloir
    //  navigable apres chaque goto (qui n'accepte pas bounds:).
    //  Empeche un policier qui poursuit une cible pres d'un mur de
    //  finir lui-meme dans le mur.
    action clamp_loc {
        if scenario = "nasse" {
            float x_min <- x_couloir_min + 0.5;
            float x_max <- x_couloir_max - 0.5;
            float y_min <- 0.5;
            float y_max <- route_largeur - 0.5;
            location <- {min([x_max, max([x_min, location.x])]),
                         min([y_max, max([y_min, location.y])]),
                         0.0};
        } else {
            float y_min <- y_couloir_min + 0.5;
            float y_max <- y_couloir_max - 0.5;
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
            if scenario = "defile" {
                point cible_loc <- unite_courante.cible.location;
                float dx <- cible_loc.x - location.x;
                if dx > route_longueur / 2.0  { dx <- dx - route_longueur; }
                if dx < -route_longueur / 2.0 { dx <- dx + route_longueur; }
                float dy <- cible_loc.y - location.y;
                float h <- atan2(dy, dx);
                heading <- h;
                float new_x <- location.x + vitesse_engagement * cos(h);
                float new_y <- location.y + vitesse_engagement * sin(h);
                if new_x < 0.0             { new_x <- new_x + route_longueur; }
                if new_x >= route_longueur { new_x <- new_x - route_longueur; }
                if new_y < y_couloir_min + 0.5 { new_y <- y_couloir_min + 0.5; }
                if new_y > y_couloir_max - 0.5 { new_y <- y_couloir_max - 0.5; }
                location <- {new_x, new_y, 0.0};
            } else {
                do goto target: unite_courante.cible.location
                        speed: vitesse_engagement;
                do clamp_loc;
            }

            // Garde-fou : trop loin de l'origine, on abandonne.
            // v3.3 : releve de 20m a 50m parce que le couloir nasse
            // fait 75m de haut. Avec 20m, les policiers abandonnaient
            // toute poursuite vers le milieu du couloir, laissant les
            // violents en milieu de zone jamais arretes. 50m permet
            // a chaque barrage (sud y=2 / nord y=73) de couvrir tout
            // le couloir avec un peu de chevauchement au centre.
            if (self distance_to position_origine) > DIST_MAX_ORIGINE_POLICE {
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
    // Variabilite des seuils PAR AGENT : c'est ça qui produit la
    // gradualite de la transition. Calibration revue dans la v3.1
    // (cf. constantes globales en haut du fichier).
    float grievance        <- rnd(GRIEVANCE_MIN, GRIEVANCE_MAX);
    float risk_aversion    <- rnd(RISK_AV_MIN, RISK_AV_MAX);
    float attack_threshold <- rnd(ATTACK_TH_MIN, ATTACK_TH_MAX);
    float retreat_threshold<- rnd(RETREAT_TH_MIN, RETREAT_TH_MAX);

    // ---- Cooldown anti-flip-flop -----------------------------------
    // Compteur en cycles. A chaque transition, on le remet a
    // TRANSITION_COOLDOWN puis il decremente. Tant qu'il est positif,
    // les transitions sont bloquees. Sans ce mecanisme, un agent qui
    // passe en violent et qui a peur juste apres rebascule en retraite
    // au cycle suivant, puis redevient violent quand sa peur retombe...
    // ad libitum. C'est ce qui produit les pics verticaux sur la courbe.
    int cooldown_transition <- 0;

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
    float contagion_threshold <- 0.25;

    // ---- Etat (miroir des beliefs, pour count et display) -----------
    string etat_label <- "pacifique";

    // ---- Energie : 5 minutes max de fuite (papier §4.1) -------------
    float energie     <- float(ENERGIE_MAX);
    int   timer_fuite <- DELAI_FUITE + 1;     // dispo des le debut

    // ---- Liking envers la police ------------------------------------
    // Mis a jour par les emotions induites par les policiers. Decroit
    // (devient negatif) quand les emotions induites sont negatives.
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
    //  En nasse : confiner x dans le couloir central et y dans
    //  [0.5, route_largeur-0.5]. En defile : confiner y dans la rue,
    //  laisser x libre pour permettre le wrap torique.
    action clamp_loc {
        if scenario = "nasse" {
            float x_min <- x_couloir_min + 0.5;
            float x_max <- x_couloir_max - 0.5;
            float y_min <- 0.5;
            float y_max <- route_largeur - 0.5;
            location <- {min([x_max, max([x_min, location.x])]),
                         min([y_max, max([y_min, location.y])]),
                         0.0};
        } else {
            float y_min <- y_couloir_min + 0.5;
            float y_max <- y_couloir_max - 0.5;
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
    // liking. Si L < 0 (police peu appreciee), le seuil baisse,
    // l'agent passe plus vite a la violence.
    // v3.4 : on rend la fonction plus agressive. Avant on faisait
    // 1 - 0.5*|L| qui donnait f=0.91 quand L=-0.18 (10% de baisse
    // seulement). Resultat : la simulation se figeait apres la
    // premiere vague d'arrestations. Maintenant on fait 1 - 0.8*|L|
    // borne a 0.2 minimum. A L=-0.5 on a f=0.6 (-40% de seuil),
    // a L=-1.0 on a f=0.2 (-80%). Ça relance des vagues successives
    // de violence au fil de la simulation (sense of injustice qui
    // monte apres chaque arrestation perçue).
    float f_appreciation(float x) {
        return (x < 0.0) ? max([0.5, 1.0 - MAX_LIKING_INFLUENCE * abs(x)]) : 1.0;
    }

    // Detresse = somme ponderee des emotions negatives, cappee a 1.
    // L'ancienne version retournait 1.0 des qu'une seule emotion etait
    // active, ce qui faisait basculer en retraite dans tous les cas
    // ou un policier passait pres d'un manifestant (la peur s'active
    // immediatement). Ici on differencie :
    //   - peur "basique"     : 0.30 (intrusion / inferiorite / encerclement)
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
    // un nouveau, on re-aligne les desirs. Active aussi le cooldown
    // anti-flip-flop.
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
        // Verrou anti-bascule : on bloque toute autre transition
        // pendant TRANSITION_COOLDOWN cycles. Le decrement se fait
        // dans update_beliefs.
        cooldown_transition <- TRANSITION_COOLDOWN;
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

        // (7) Decrement du cooldown de transition. Quand il atteint 0,
        //     l'agent peut a nouveau changer d'etat.
        if cooldown_transition > 0 {
            cooldown_transition <- cooldown_transition - 1;
        }
    }

    // ============================================================
    //  Declenchement d'emotions (Tableau 1 du papier)
    // ============================================================
    reflex declencher_emotions {
        // Peur "basique" : intrusion / inferiorite / encerclement.
        // Dans les configurations de Julien, le detecteur "any police
        // officer around" est desactive : voir simplement un policier
        // ne suffit pas a creer une emotion negative continue.
        bool source_peur <- has_belief(b_intrusion)
                             or has_belief(b_inferiorite)
                             or has_belief(b_encercle);
        if source_peur {
            if not em_peur_active { timer_peur <- 0; }
            em_peur_active <- true;
            do add_emotion(em_peur);
        }

        // Peur confirmee + colere : quand on se sait cible par une
        // unite d'arrestation (et qu'on n'est pas deja violent).
        if has_belief(b_arret_imminent) and etat_label != "violent" {
            if not em_peur_conf_active { timer_peur_conf <- 0; }
            em_peur_conf_active <- true;
            if not em_colere_active    { timer_colere <- 0; }
            em_colere_active <- true;
            do add_emotion(em_peur_conf);
            do add_emotion(em_colere);
        }

        // Mise a jour du Lt_police (eq. Rosenberger §3.2) :
        //   delta = k_liking * (1 - neuroticisme) * (emP - emN) * (1 - |L|)
        // Ici emP = 0 (on n'a pas modelise d'emotions positives induites
        // par la police), donc le terme se reduit a -emN. L diminue
        // continuellement quand on a des emotions negatives.
        float delta_L <- k_liking * (1.0 - neurotism)
                          * (-detresse())
                          * (1.0 - abs(Lt_police));
        Lt_police <- max([-1.0, min([1.0, Lt_police + delta_L])]);
    }

    // ============================================================
    //  Algorithme 1 du papier : transitions d'etat
    // ============================================================
    //  IMPORTANT : on utilise un attack_threshold INDIVIDUEL (pas un
    //  Tv global), ce qui produit la gradualite de l'emergence. Les
    //  agents les plus susceptibles (grievance haute, seuil bas)
    //  basculent d'abord, ce qui declenche la contagion sur les
    //  autres via le liking et les emotions copiees.
    reflex transitions_etat {
        // Pendant le cooldown post-transition, on ne fait rien. C'est
        // ce qui empeche les oscillations rapides : un agent qui vient
        // de devenir violent ne peut pas redevenir pacifique 2 cycles
        // plus tard parce que l'unite d'arrestation arrive — il prend
        // au moins TRANSITION_COOLDOWN cycles pour reflechir.
        if cooldown_transition > 0 {
            // pas de transition possible
        } else {
            float Pt    <- calc_proba_arrestation();
            float seuil_attaque  <- attack_threshold * f_appreciation(Lt_police);
            float EmN   <- detresse();
            float risque <- grievance - risk_aversion * Pt;

            if etat_label = "pacifique" {
                // Transition 1 : pacifique -> violent
                if risque > seuil_attaque and energie > 0.0 {
                    do transition_vers("violent");
                }
                // Transition 3 : pacifique -> retraite
                else if EmN > retreat_threshold and timer_fuite > DELAI_FUITE {
                    do transition_vers("retraite");
                }

            } else if etat_label = "violent" {
                // Transition 5 : violent -> retraite (panique)
                if EmN > retreat_threshold and timer_fuite > DELAI_FUITE {
                    do set_cible(nil);
                    do transition_vers("retraite");
                }
                // Transition 2 : violent -> pacifique (apparente arrestation imminente)
                else if has_belief(b_arret_imminent) and risque < 0.5 * seuil_attaque {
                    do set_cible(nil);
                    do transition_vers("pacifique");
                }

            } else if etat_label = "retraite" {
                // Transition 6 : retraite -> violent (encercle et grieve)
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
            float marge_x_nasse <- 2.0;
            if location.x < x_couloir_min + marge_x_nasse { v_wall <- v_wall + { 1.0,  0.0, 0.0}; }
            if location.x > x_couloir_max - marge_x_nasse { v_wall <- v_wall + {-1.0,  0.0, 0.0}; }
            // Petite repulsion des barrages humains pour limiter la
            // pression sur la police (sans empecher d'aller s'y heurter).
            float marge_y_nasse <- 3.5;
            if location.y < marge_y_nasse                  { v_wall <- v_wall + { 0.0,  1.0, 0.0}; }
            if location.y > route_largeur - marge_y_nasse  { v_wall <- v_wall + { 0.0, -1.0, 0.0}; }
        } else {
            float marge_y_defile <- 2.0;
            if location.y < y_couloir_min + marge_y_defile { v_wall <- v_wall + { 0.0,  1.0, 0.0}; }
            if location.y > y_couloir_max - marge_y_defile { v_wall <- v_wall + { 0.0, -1.0, 0.0}; }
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
                if new_y < y_couloir_min + 0.5       { new_y <- y_couloir_min + 0.5; }
                if new_y > y_couloir_max - 0.5       { new_y <- y_couloir_max - 0.5; }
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
                if new_y < y_couloir_min + 0.5       { new_y <- y_couloir_min + 0.5; }
                if new_y > y_couloir_max - 0.5       { new_y <- y_couloir_max - 0.5; }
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
                float dx_dist <- abs(cible_attaque.location.x - location.x);
                if scenario = "defile" {
                    dx_dist <- min([dx_dist, route_longueur - dx_dist]);
                }
                float dy_dist <- abs(cible_attaque.location.y - location.y);
                float d <- sqrt(dx_dist * dx_dist + dy_dist * dy_dist);
                if d > DIST_HIT {
                    if scenario = "defile" {
                        float dx <- cible_attaque.location.x - location.x;
                        if dx > route_longueur / 2.0  { dx <- dx - route_longueur; }
                        if dx < -route_longueur / 2.0 { dx <- dx + route_longueur; }
                        float dy <- cible_attaque.location.y - location.y;
                        float h <- atan2(dy, dx);
                        heading <- h;
                        float new_x <- location.x + 1.3 * cos(h);
                        float new_y <- location.y + 1.3 * sin(h);
                        if new_x < 0.0             { new_x <- new_x + route_longueur; }
                        if new_x >= route_longueur { new_x <- new_x - route_longueur; }
                        if new_y < y_couloir_min + 0.5 { new_y <- y_couloir_min + 0.5; }
                        if new_y > y_couloir_max - 0.5 { new_y <- y_couloir_max - 0.5; }
                        location <- {new_x, new_y, 0.0};
                    } else {
                        // goto n'accepte pas bounds:. On clamp apres pour
                        // garantir qu'on ne traverse pas un mur en
                        // chargeant sur un policier qui en serait proche.
                        do goto target: cible_attaque speed: 1.3;
                        do clamp_loc;
                    }
                } else {
                    // A portee : on "tape". Pour les objets c'est gere
                    // par leur reflex etre_attaque (qui detecte les
                    // violents proches dont cible_attaque = self).
                    if scenario = "defile" {
                        do wander speed: 0.2 amplitude: 60.0;
                        do clamp_loc;
                    } else {
                        do wander speed: 0.2 amplitude: 60.0 bounds: free_space;
                    }
                }
                energie <- energie - 1.0;
            } else {
                // Aucune cible viable : wander frustre.
                if scenario = "defile" {
                    do wander speed: 0.8 amplitude: 60.0;
                    do clamp_loc;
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
                float dx_dist <- abs(c.location.x - location.x);
                if scenario = "defile" {
                    dx_dist <- min([dx_dist, route_longueur - dx_dist]);
                }
                float dy_dist <- abs(c.location.y - location.y);
                float d  <- max([0.1, sqrt(dx_dist * dx_dist + dy_dist * dy_dist)]);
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
                if new_y < y_couloir_min + 0.5       { new_y <- y_couloir_min + 0.5; }
                if new_y > y_couloir_max - 0.5       { new_y <- y_couloir_max - 0.5; }
                location <- {new_x, new_y, 0.0};
            } else {
                // En nasse on conserve goto + clamp_loc.
                float norm <- max([0.01, sqrt(dx * dx + dy * dy)]);
                point dest <- {location.x + dx / norm * 3.0,
                               location.y + dy / norm * 3.0, 0.0};
                dest <- {min([x_couloir_max - 0.5, max([x_couloir_min + 0.5, dest.x])]),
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
                if new_y < y_couloir_min + 0.5       { new_y <- y_couloir_min + 0.5; }
                if new_y > y_couloir_max - 0.5       { new_y <- y_couloir_max - 0.5; }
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
    parameter "Enregistrer logs CSV"   var: enregistrer_logs;
    parameter "Periode logs"           var: periode_logs min: 1 max: 500;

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
    }
}

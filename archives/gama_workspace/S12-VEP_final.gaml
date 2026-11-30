/**
 * =====================================================================
 *  VERSION FINALE 2/2 — AVEC l'algorithme policier du PFE
 * =====================================================================
 *  Police EMOTIONNELLE (contribution PFE) :
 *    - stress sigma et colere gamma accumules pendant l'attente,
 *    - agressivite alpha = w_sigma*sigma + w_gamma*gamma + w_C*(1-C),
 *      avec seuil theta_p PROPRE A CHAQUE POLICIER (~U(0,1)),
 *    - si alpha >= theta_p, la cible peut devenir un manifestant PASSIF
 *      (police source de violence : Trouillard 2022, Nassauer 2016),
 *    - ordres declenches par 3 conditions A/B/C (Couche 3) avec delai
 *      hierarchique et delai refractaire.
 *
 *  A comparer avec VEP_FINAL_police_base.gaml (police reactive de
 *  l'article). Le modele des MANIFESTANTS est IDENTIQUE dans les deux.
 * =====================================================================
 *
 * VEP — Violence Emergence in Protests (v5.2 — S7-Test4)
 *
 * v5.2 = v5.1 + demandes de suivi :
 *   (a) Seuils HETEROGENES par agent, tires dans [0,1] : attack_threshold
 *       (manifestant) et theta_p (policier) ne sont plus des constantes
 *       globales mais des variables aleatoires propres a chaque agent
 *       (retour a l'heterogeneite du modele de reference Epstein/Rosenberger).
 *   (b) Indicateur "policiers agressifs" : proportion de policiers dont
 *       l'agressivite courante depasse leur propre seuil theta_p. Ajoute
 *       au chart "Masse critique" (en regard du ratio de violents) et aux
 *       monitors (nombre + ratio).
 *
 * VEP — Violence Emergence in Protests (v5 — S7, corrections reunion 05/06)
 *
 * v5 = v4 + corrections demandees a la reunion du 05/06/2026 :
 *   (1) Reset des compteurs de conditions + delai refractaire au moment
 *       de l'ordre (corrige "police toujours en intervention" lie a un
 *       seuil bas non reinitialise).
 *   (2) Un ordre = mobilisation de TOUTE l'equipe disponible (charge),
 *       pas seulement un trio.
 *   (3) Conditions A et C evaluees sur la VISION des policiers : on ne
 *       compte un objet detruit ou un manifestant que s'il est vu par
 *       au moins un membre de l'equipe (perception partagee entre eux).
 *   (4) Mode de combinaison logique parametrable : (A ou B ou C) vs
 *       (A ou (B et C)).
 *   (5) Tableau 1 du papier integre fidelement : les emotions des
 *       manifestants dependent maintenant de leur etat courant, et on
 *       distingue "se sentir arrete" (cible) de "etre arrete" (au contact).
 *   (6) Charts : lignes de seuil (THETA_P, RHO_SEUIL) + courbe des
 *       arrestations de manifestants pacifiques.
 *
 * v4 = v3 + integration de l'algorithme policier V2 valide par les
 *      encadrants (cf. THEORIE_COMPLETE.md §4 et §5). Trois apports :
 *
 *   (1) Le policier accumule un STRESS sigma et une COLERE gamma pendant
 *       l'attente (Feld 1970). Sigma croit avec V (violents percus),
 *       gamma avec A (collegues en intervention). Les deux decroissent
 *       en l'absence de stimulus.
 *
 *   (2) Au moment de la reception de l'ordre, on calcule l'agressivite
 *       alpha = w_sigma*sigma + w_gamma*gamma + w_C*(1-conscientiousness).
 *       Si alpha >= THETA_P, la cible_effective devient le manifestant
 *       le plus proche (possiblement pacifique). Sinon, cible designee.
 *       Mecanisme qui materialise le role de la police comme source
 *       de violence (Trouillard 2022, Nassauer 2016).
 *
 *   (3) Le species equipe evalue trois conditions de declenchement
 *       disjonctives (Couche 3 du document theorique) :
 *         A. Vandalisation     : N_obj_detruits >= N_SEUIL
 *         B. Atteinte policier : distance(violent, policier) < D_CONTACT
 *         C. Masse critique    : ratio violents/manifestants >= RHO_SEUIL
 *       L'ordre est emis des qu'une seule des trois est vraie.
 *
 * Couche 1 (manifestants) inchangee par rapport a v3.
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
 *   k_liking          = 0.5e-2       (vitesse d'erosion du L_p)
 *
 * Pistes restantes (extensions PFE) :
 *   (A) Facteurs doctrinaires cote police (Feld 1970) : se branche sur
 *       les beliefs/desires de l'espece policier.
 *   (B) Couplage griefs <-> legitimite percue (Lemos 2016) : l'attribut
 *       Lt_police est deja calcule, il reste a en faire un input du
 *       grievance dynamique.
 */

model VEP_minimal


global torus: false {

    // ============================================================
    //  Parametres scenario (exposes dans l'IHM)
    // ============================================================
    // v5.4 — PILOTE UNIQUE du batch. Les parametres string/booleens
    // n'etaient pas tous explores par GAMA ; on encode donc
    // scenario x contagion x objets dans un SEUL entier config3 (0..7),
    // que le batch explore de facon fiable (comme nb_policiers) :
    //   bit0 = objets, bit1 = contagion, bit2 = scenario (0=nasse, 1=defile)
    //   defaut 3 = nasse + avec contagion + avec objets (anciens defauts).
    // ============================================================
    //  v8 — PLAN FACTORIEL COMPLET (remarque encadrant : equilibrer les
    //  scenarios). On croise TOUS les facteurs ; chaque cellule = 5 replications
    //  (repeat de l'experience). Chaque scenario apparait autant de fois, a
    //  tous les ratios, dans toutes les conditions.
    //   COEUR (points 0-63) : mode {PFE, base} x config3 {8 = scenario x
    //     contagion x objets} x ratio {0.05,0.10,0.15,0.20 -> 10/20/30/40 pol.} ;
    //     theta_p moyen fixe a 0.50.
    //   BALAYAGE theta (points 64-71) : PFE, config3 {3=nasse, 7=defile} avec
    //     contagion+objets, 20 policiers, theta_p moyen {0.35,0.45,0.55,0.65}.
    //   config3 : bit0=objets, bit1=contagion, bit2=scenario (0=nasse, 1=defile).
    //     3=nasse+cont+obj 2=nasse+cont 1=nasse+obj 0=nasse |
    //     7=defile+cont+obj 6=defile+cont 5=defile+obj 4=defile
    //   => 72 configurations x 5 replications = 360 simulations.
    // ============================================================
    // v18-serveur — ORDRE PROTEGE contre la perte de la derniere vague
    // (parallel:40 -> GAMA perd les ecritures de la vague finale) :
    //   points 0-7   : BALAYAGE THETA (le plus precieux -> premieres vagues)
    //   points 8-39  : coeur PFE  (config {3,2,1,0,7,6,5,4} x ratio)
    //   points 40-71 : coeur base (memes 32 configs)
    //   points 72-79 : SENTINELLES (theta = 0.99, a FILTRER dans l'analyse).
    // 80 points x 3 replications = 240 sims = EXACTEMENT 6 vagues de 40 :
    // la vague perdue ne contient que des sentinelles + quelques points
    // base-defile aisement re-runnables. Cout en temps : NUL (216 sims
    // occupaient deja 6 vagues, les sentinelles remplissent les slots vides).
    int point_etoile <- 0;
    list<int>   ET_mode   <- [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
    list<int>   ET_config <- [3, 3, 3, 3, 7, 7, 7, 7, 3, 3, 3, 3, 2, 2, 2, 2, 1, 1, 1, 1, 0, 0, 0, 0, 7, 7, 7, 7, 6, 6, 6, 6, 5, 5, 5, 5, 4, 4, 4, 4, 3, 3, 3, 3, 2, 2, 2, 2, 1, 1, 1, 1, 0, 0, 0, 0, 7, 7, 7, 7, 6, 6, 6, 6, 5, 5, 5, 5, 4, 4, 4, 4, 0, 0, 0, 0, 0, 0, 0, 0];
    list<int>   ET_police <- [20, 20, 20, 20, 20, 20, 20, 20, 10, 20, 30, 40, 10, 20, 30, 40, 10, 20, 30, 40, 10, 20, 30, 40, 10, 20, 30, 40, 10, 20, 30, 40, 10, 20, 30, 40, 10, 20, 30, 40, 10, 20, 30, 40, 10, 20, 30, 40, 10, 20, 30, 40, 10, 20, 30, 40, 10, 20, 30, 40, 10, 20, 30, 40, 10, 20, 30, 40, 10, 20, 30, 40, 10, 10, 10, 10, 10, 10, 10, 10];
    list<float> ET_theta  <- [0.35, 0.45, 0.55, 0.65, 0.35, 0.45, 0.55, 0.65, 0.50, 0.50, 0.50, 0.50, 0.50, 0.50, 0.50, 0.50, 0.50, 0.50, 0.50, 0.50, 0.50, 0.50, 0.50, 0.50, 0.50, 0.50, 0.50, 0.50, 0.50, 0.50, 0.50, 0.50, 0.50, 0.50, 0.50, 0.50, 0.50, 0.50, 0.50, 0.50, 0.50, 0.50, 0.50, 0.50, 0.50, 0.50, 0.50, 0.50, 0.50, 0.50, 0.50, 0.50, 0.50, 0.50, 0.50, 0.50, 0.50, 0.50, 0.50, 0.50, 0.50, 0.50, 0.50, 0.50, 0.50, 0.50, 0.50, 0.50, 0.50, 0.50, 0.50, 0.50, 0.99, 0.99, 0.99, 0.99, 0.99, 0.99, 0.99, 0.99];

    //  v6 — seuils d'hysteresis de l'intervention (proportion de violents vus).
    float SEUIL_HAUT <- 0.05;   // au-dessus -> l'intervention se DECLENCHE. Abaisse de 0.20 a 0.05 : la violence FIDELE plafonne ~4 % (comme l'article), un seuil a 20 % n'etait JAMAIS atteint -> 0 arrestation. Reglable en GUI. (Parametre PFE, hors-article.)
    float SEUIL_BAS  <- 0.02;   // en-dessous -> l'intervention se CASSE (hysteresis). Abaisse de 0.05 a 0.02.

    int    config3        <- ET_config[point_etoile];
    int    mode_id        <- ET_mode[point_etoile];
    int    id_scenario    <- int(config3 / 4) mod 2;
    string scenario       <- (id_scenario = 0) ? "nasse" : "defile";   // "nasse" | "defile"
    int    nb_manifestants <- 200;
    int    nb_policiers    <- ET_police[point_etoile];
    bool   avec_contagion_emotionnelle <- (int(config3 / 2) mod 2) = 1;
    bool   avec_objets     <- (config3 mod 2) = 1;
    float  THETA_MEAN      <- ET_theta[point_etoile];   // v7 : moyenne du seuil d'agressivite policiere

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
    float GRIEVANCE_MIN     <- 0.15;
    float GRIEVANCE_MAX     <- 0.55;
    float RISK_AV_MIN       <- 0.35;
    float RISK_AV_MAX       <- 0.90;
    // v5.2 (S7-Test4) — seuil d'attaque RETIRE du global : il redevient
    // une variable ALEATOIRE PAR AGENT, tiree uniformement dans [0, 1]
    // (cf. heterogeneite du modele de reference Epstein/Rosenberger).
    // Les bornes sont exposees ici pour rester reglables.
    float ATTACK_TH_MIN     <- 0.0;
    float ATTACK_TH_MAX     <- 1.0;
    float RETREAT_TH_MIN    <- 0.55;
    float RETREAT_TH_MAX    <- 0.90;
    // === Calibration FIDELE a l'article Rosenberger 2025 (§4) ===
    //  Tv : seuil d'inhibition GLOBAL. Comme G-R*P <= 1, la violence ne
    //  peut emerger QUE si f(Lp) < 1, donc QUE si l'appreciation Lp a
    //  chute (via les emotions negatives propagees par CONTAGION).
    float Tv <- 1.0;   // seuil d'inhibition (article : 1.0, identique pour tous)
    float Tr <- 0.7;   // resistance a fuir (article : 0.7, identique pour tous)

    // Constantes physiques / cognitives
    float k_epstein <- 2.3;             // Epstein 2002, civil violence
    float k_liking  <- 8.5e-4;          // ARTICLE Rosenberger 2025 : kL = 8.5e-4
    float emotion_decay <- 0.05;        // decay des emotions par cycle

    float VISION         <- 7.0;       // distance de perception
    float DIST_INTRUSION <- 1.2;       // proxemie Hall 1971 (intime)
    float DIST_ARREST    <- 0.5;       // ARTICLE : 0.5 m
    float DIST_HIT       <- 1.5;       // distance d'attaque sur objet/policier
    int   N_MIN_UNIT     <- 3;         // taille minimum d'une unite d'arrestation
    float DELAI_ENGAGEMENT <- 1.0;     // v3.3 : reduit de 2 a 1 cycle. Une fois en place, l'arrestation commence quasi-immediatement
    //  v5.1 (S7-Test1) — Duree de vie max d'une unite d'arrestation.
    //  Garde-fou anti-zombie : si une unite n'a pas abouti au bout de ce
    //  nombre de cycles (cible qui fuit sans jamais etre rattrapee), elle
    //  se dissout et rend ses policiers a la formation. Evite les unites
    //  qui ne se terminent jamais et gardent leur cible marquee "arret
    //  imminent" indefiniment.
    int   DUREE_MAX_UNITE  <- 150;

    // ---- Cooldown anti-flip-flop ----------------------------------
    // Apres une transition d'etat, on bloque toute autre bascule
    // pendant TRANSITION_COOLDOWN cycles. Sinon les agents oscillent
    // pacifique <-> violent <-> retraite a chaque tick, ce qui donne
    // les pics verticaux qu'on voit sur les courbes de la v3.0.
    int   TRANSITION_COOLDOWN <- 25;

    // Calibration Boids (separation/cohesion/imitation/repulsion mur)
    // Densite cible : ~3m entre voisins. Si BOID_COHESION depasse,
    // chaque agent voit "trop" de monde et la foule s'agglutine.
    float BOID_SEPARATION <- 0.5;     // ARTICLE : portee de separation 0.5 m
    float BOID_COHESION   <- 1.5;     // v6 : portee reduite pour limiter les agglutinements
    float BOID_IMITATION  <- 3.5;
    float MARGE_MUR       <- 4.0;   // augmente : la zone de repulsion deborde franchement sur le couloir (les boids voient le mur de plus loin et ont le temps de l'eviter)

    // Limites comportementales
    float RATIO_INFERIORITE <- 2.0;     // baisse depuis 3.0 (declenche peur plus tot, mais cooldown gere la stabilite)
    int   DUREE_EMOTION     <- 12;     // double : pour que l'emotion ne disparaisse pas trop vite
    float ENERGIE_MAX       <- 300.0;
    int   DELAI_FUITE       <- 300;    // ARTICLE : 5 minutes
    int   NB_OBJETS         <- 8;

    // ============================================================
    //  Constantes V2 — algorithme policier (cf. THEORIE_COMPLETE.md §4)
    // ============================================================
    //  Dynamique emotionnelle policiere :
    //    sigma^{t+1} = clip(sigma^t + K_SIGMA * V - R_SIGMA * sigma^t, 0, 1)
    //    gamma^{t+1} = clip(gamma^t + K_GAMMA * A - R_GAMMA * gamma^t, 0, 1)
    //  ou V = nb violents percus, A = nb collegues en intervention difficile.
    //
    //  Formule d'agressivite (General Aggression Model, Anderson 2002) :
    //    alpha = W_SIGMA * sigma + W_GAMMA * gamma + W_C * (1 - conscientiousness)
    //
    //  Choix de cible :
    //    alpha <  THETA_P : cible_effective = cible designee (violent)
    //    alpha >= THETA_P : cible_effective = manifestant le plus proche
    //                       (potentiellement pacifique)
    //
    //  Valeurs initiales : section 9 du document theorique. A raffiner
    //  par essai-erreur sur les phenomenes stylises (a)-(e).
    //  Recalibration v4.1 : K=0.05 saturait sigma en 2 cycles (50%/cycle
    //  avec 10 violents percus). On baisse a 0.01 pour etaler la montee
    //  sur ~30-60 cycles, ce qui laisse le temps a l'accumulation de
    //  produire un effet visible AVANT que l'ordre n'arrive.
    float K_SIGMA  <- 0.01;     // gain de stress par violent percu / cycle
    // v14 — STRESS DE PRESSION DE FOULE (Feld 1970 : tension de la confrontation
    // prolongee). Chaque manifestant au contact (< DIST_PRESSION) ajoute
    // K_PRESSION de stress par cycle. Equilibre : sigma* = K_PRESSION*P/R_SIGMA
    // (ex. P=4 manifestants au contact -> sigma* ~ 0,53 -> alpha ~ 0,27).
    // C'est ce qui rend le balayage theta {0.35..0.65} discriminant meme avec
    // une foule calme. Regle en GUI.
    float K_PRESSION    <- 0.0008;  // v16 : 0.002 -> 0.0008 (a 0.002, 17/20 policiers agressifs = saturation). sigma* ~ 0.37 pour un cordon presse -> ~4-5 agressifs/20 a theta=0.35.
    float DIST_PRESSION <- 2.0;     // distance de "contact de cordon" (m)
    float K_GAMMA  <- 0.002;    // v17 : 0.01 -> 0.002. A 0.01, UNE poursuite difficile de 150 cycles saturait gamma=1.0 chez TOUS les observateurs -> 17/20 agressifs (boucle de retroaction). A 0.002, gamma plafonne ~0.25.
    float R_SIGMA  <- 0.015;    // v7 : 0.02->0.015, emotions plus persistantes (sigma* = K/R*V plus haut)
    float R_GAMMA  <- 0.015;    // v7 : 0.02->0.015, idem pour la colere
    float W_SIGMA  <- 0.4;      // poids du stress dans l'agressivite
    float W_GAMMA  <- 0.4;      // poids de la colere
    float W_C      <- 0.2;      // poids dispositionnel (1 - conscientiousness)
    // v5.2 (S7-Test4) — THETA_P global DEPRECIE : le seuil d'agressivite
    // est desormais tire PAR POLICIER (attribut theta_p ~ U(0,1)). On
    // garde cette constante uniquement comme valeur de reference / defaut.
    float THETA_P  <- 0.6;      // (deprecie) ancien seuil global
    float SEUIL_BEN_EMOTION_POL <- 0.5;  // au-dela on emet l'emotion BEN (visible pour les autres)

    // ============================================================
    //  Constantes Couche 3 — declenchement des ordres
    //  (cf. THEORIE_COMPLETE.md §5 et NOTE_DECLENCHEMENT_ORDRE)
    // ============================================================
    //  Trois conditions disjonctives, chacune adossee a la litterature :
    //    A. Vandalisation        (Nassauer 2019 ch.5)
    //    B. Atteinte a un policier (Della Porta & Reiter 1998)
    //    C. Masse critique de violents (Della Porta 2013, Fillieule & Jobard 2020)
    //
    //  v4.1 : seuils releves (N=1 et rho=0.10 declenchaient l'ordre
    //  des le cycle 1-2 ; α restait bas car σ/γ n'avaient pas eu le
    //  temps d'accumuler). Avec N=3 et rho=0.20, les conditions
    //  sortent plus tard, et le delai hierarchique ci-dessous complete
    //  le mecanisme.
    int   N_SEUIL    <- 2;      // abaisse de 3 a 2 (violence fidele faible) — condition A affichee
    float RHO_SEUIL  <- 0.05;   // abaisse de 0.20 a 0.05 : aligne sur la violence fidele (~4 %) — condition C affichee. Reglable en GUI.
    float D_CONTACT  <- 0.5;    // distance en metres pour "atteinte policier"

    //  Delai hierarchique : une condition doit etre soutenue pendant
    //  ce nombre de cycles avant que l'ordre soit effectivement emis.
    //  Materialise le temps de traitement de la chaine de commandement
    //  (Della Porta & Reiter 1998). C'est ce qui rend visible la
    //  dynamique d'attente du policier : entre l'apparition des violents
    //  et l'ordre, σ et γ ont DELAI_HIERARCHIQUE cycles pour accumuler.
    int   DELAI_HIERARCHIQUE <- 30;  // ~30 secondes de traitement hierarchique

    //  -------------------------------------------------------------
    //  v5 (S7) — Mode de combinaison logique des trois conditions.
    //  Question ouverte de la reunion du 05/06 : faut-il declencher
    //  sur (A ou B ou C), ou sur (A ou (B et C)) ? On l'expose en
    //  parametre pour pouvoir comparer les deux regimes en simulation.
    //    "A_ou_B_ou_C"     : disjonction simple (regle initiale).
    //    "A_ou_(B_et_C)"   : la vandalisation declenche seule, mais
    //                        atteinte-policier et masse-critique ne
    //                        declenchent qu'ensemble.
    //  -------------------------------------------------------------
    string MODE_DECLENCHEMENT <- "A_ou_B_ou_C";  // | "A_ou_(B_et_C)"

    //  v5 (S7) — Delai refractaire apres l'emission d'un ordre.
    //  Corrige le bug "police toujours en intervention" : une fois la
    //  charge lancee, l'equipe ne peut pas re-emettre d'ordre pendant
    //  COOLDOWN_ORDRE cycles, ET les compteurs dur_cond_* sont remis a
    //  zero. Sans ce mecanisme, une condition qui reste vraie (ex.
    //  N_SEUIL=1 et un objet deja detruit) redeclenchait un ordre a
    //  chaque cycle, gardant les policiers indefiniment en intervention.
    int   COOLDOWN_ORDRE <- 50;  // ~50 cycles avant un nouvel ordre possible
    // v16 — Delai refractaire SPECIFIQUE au derapage individuel (hors cadre) :
    // un derapage est un evenement EXCEPTIONNEL (Nassauer), pas une routine.
    // Max 1 interpellation autonome par equipe toutes les ~5 minutes. Le
    // reste du temps, les policiers tiennent le cordon (conditions A/B/C).
    int   COOLDOWN_DERAPAGE <- 300;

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
    // ARTICLE (Rosenberger 2025, §4) : route principale 50 x 20 m.
    //  Nasse  : couloir ~20 m (X navigable) x 50 m (Y) => ~1000 m2 pour 200
    //           manifestants (foule DENSE, comme l'article). Police aux 2 bouts.
    //  Defile : route 50 (X) x 20 (Y), TORIQUE en X, 3 routes laterales tenues
    //           par la police.
    float route_longueur <- (scenario = "nasse") ? 24.0 : 50.0;  // axe X (nasse : ~20 m de large + murs 4 m)
    float route_largeur  <- (scenario = "nasse") ? 50.0 : 30.0;  // axe Y (nasse : 50 m de long, police aux 2 bouts ; article 50x20)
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

    //  Etats theoriques V2 — symetriques aux trois etats du manifestant.
    //  Le passage attente -> intervention est declenche par l'equipe
    //  (ordre recu). Le retour intervention -> attente est automatique
    //  en fin d'unite d'arrestation.
    predicate b_etat_attente      <- new_predicate("policier_attente");
    predicate b_etat_intervention <- new_predicate("policier_intervention");
    predicate b_collegue_difficulte <- new_predicate("collegue_en_difficulte");

    // ============================================================
    //  Emotions BEN
    // ============================================================
    //  Tableau 1 du papier : 4 emotions de base sur lesquelles repose
    //  la dynamique psychologique.
    emotion em_peur       <- new_emotion("peur");
    emotion em_peur_conf  <- new_emotion("peur_confirmee");
    emotion em_colere     <- new_emotion("colere");
    emotion em_tristesse  <- new_emotion("tristesse");

    //  Emotions BEN — policier (V2). Materialisees comme emotions BEN
    //  pour que (a) la trace BEN les visualise, (b) la contagion entre
    //  policiers reste possible si on l'active plus tard. La dynamique
    //  d'accumulation reste portee par les float sigma / gamma : les
    //  appels add_emotion ne sont declenches qu'au-dela d'un seuil.
    emotion em_stress     <- new_emotion("stress_pol");
    emotion em_colere_pol <- new_emotion("colere_pol");

    // ============================================================
    //  Compteurs (utilises pour les courbes et les monitors)
    // ============================================================
    int nb_violents     <- 0;
    int nb_retraite     <- 0;
    int nb_arrestations <- 0;
    int nb_objets_detruits <- 0;
    //  Indicateurs PFE — apport cote police (cf. THEORIE_COMPLETE.md §7).
    int nb_arrestations_passives <- 0;   // cibles pacifiques au moment de l'ordre
    int cycles_condition_A       <- 0;   // cycles ou la condition A a ete vraie
    int cycles_condition_B       <- 0;
    int cycles_condition_C       <- 0;

    // ===== Indicateurs & sauvegarde pour les experiences batch (Figure 3) =====
    int   DUREE_SIMU         <- 14400;  // 4 h (consigne Julien). 1 cycle = 1 s. A lancer sur machine fixe GREYC via screen + headless.
    float ratio_max_violents <- 0.0;    // max sur la simu de violents / manifestants
    int   max_policiers_agressifs <- 0;   // pic de policiers agressifs sur la simu
    bool  resultats_sauves   <- false;
    bool  LOG_MINIMAL_ON     <- false;  // log_minimal.csv toutes les 10 cycles. FALSE par defaut (BATCH : 360 sims n'ecrivent PAS dans un fichier commun). Mis a TRUE par les experiences GUI.

    //  Met a jour a chaque cycle le ratio MAX de manifestants violents
    //  (et, en version PFE, le pic de policiers agressifs).
    reflex suivre_indicateurs {
        int v <- manifestant count (each.etat_label = "violent");
        if nb_manifestants > 0 {
            float r <- float(v) / float(nb_manifestants);
            if r > ratio_max_violents { ratio_max_violents <- r; }
        }
        int na <- policier count (each.alpha_courant >= each.theta_p);
        if na > max_policiers_agressifs { max_policiers_agressifs <- na; }
    }

    //  En fin de simulation (cycle = DUREE_SIMU), ecrit UNE ligne dans le CSV.
    //  Colonnes (pas d'en-tete ; cf. script de visualisation) :
    //  mode;scenario;contagion;objets;nb_policiers;nb_manifestants;ratio_pm;
    //  ratio_max_violents;nb_arrestations;nb_policiers_agressifs;nb_arrestations_indues;theta_mean
    // v11 — Cumul des cycles ou chaque condition A/B/C est vraie (>= 1 equipe).
    //  Alimente le graphe "Cycles cumules" (avant : jamais mis a jour -> plat).
    reflex maj_cycles_conditions {
        // v19.1 — blindage nil-safe (erreur headless "target agent is nil") :
        // on filtre les agents nil/morts AVANT d'evaluer cond_*_now.
        list<equipe> eqs_ok <- equipe where (each != nil and not dead(each));
        if not empty(eqs_ok where (each.cond_A_now)) { cycles_condition_A <- cycles_condition_A + 1; }
        if not empty(eqs_ok where (each.cond_B_now)) { cycles_condition_B <- cycles_condition_B + 1; }
        if not empty(eqs_ok where (each.cond_C_now)) { cycles_condition_C <- cycles_condition_C + 1; }
    }

    reflex sauvegarder_resultats when: (cycle >= DUREE_SIMU and not resultats_sauves) {
        resultats_sauves <- true;
        save [
            (mode_id = 1 ? "PFE" : "base"),
            scenario, avec_contagion_emotionnelle, avec_objets,
            nb_policiers, nb_manifestants,
            (float(nb_policiers) / float(nb_manifestants)),
            ratio_max_violents, nb_arrestations,
            max_policiers_agressifs, nb_arrestations_passives,
            THETA_MEAN
        ] to: ("resultats_" + scenario + ".csv") format: "csv" rewrite: false header: false;   // remarque 3 : CSV SEPARE par scenario (resultats_nasse.csv / resultats_defile.csv)
    }

    // ============================================================
    //  LOG MINIMAL — etat complet du systeme toutes les 10 cycles.
    //  Ecrit une ligne CSV (en-tete au cycle 0) dans log_minimal.csv.
    // ============================================================
    // v12 — LOG DETAILLE : tout ce qu'il faut pour diagnostiquer une derive
    // (moyennes ET max de chaque variable interne, manifestants ET policiers).
    // Un fichier PAR MODE : log_detail_PFE.csv / log_detail_base.csv.
    string nom_log { return "log_detail_" + (mode_id = 1 ? "PFE" : "base") + ".csv"; }
    reflex log_minimal when: (cycle mod 10 = 0) and LOG_MINIMAL_ON {
        if cycle = 0 {
            save "cycle,pacifiques,violents,retraite,arrestations,arrest_indues,objets_detruits," +
                 "EmN_moy,EmN_max,nb_EmN_sup_Tr,peur_moy,peur_max,tristesse_moy,tristesse_max," +
                 "Lt_moy,Lt_min,fL_moy,risque_moy,risque_max,nb_risque_sup_seuil,energie_moy," +
                 "sigma_moy,sigma_max,gamma_moy,gamma_max,alpha_moy,alpha_max,theta_moy," +
                 "nb_pol_agressifs,nb_equipes_intervention,nb_unites_actives,nb_pol_dispo"
                 to: nom_log() format: "text" rewrite: true;
        }
        list<manifestant> M <- list<manifestant>(manifestant);
        list<policier>    Po <- list<policier>(policier);
        save [
            cycle,
            M count (each.etat_label = "pacifique"),
            nb_violents, nb_retraite, nb_arrestations, nb_arrestations_passives, nb_objets_detruits,
            // --- emotions manifestants (le coeur du diagnostic fuite) ---
            (empty(M) ? 0.0 : mean(M collect ((each.int_peur + each.int_tristesse) / 2.0))),
            (empty(M) ? 0.0 : max(M collect ((each.int_peur + each.int_tristesse) / 2.0))),
            (M count (((each.int_peur + each.int_tristesse) / 2.0) > Tr)),
            (empty(M) ? 0.0 : mean(M collect each.int_peur)),
            (empty(M) ? 0.0 : max(M collect each.int_peur)),
            (empty(M) ? 0.0 : mean(M collect each.int_tristesse)),
            (empty(M) ? 0.0 : max(M collect each.int_tristesse)),
            // --- appreciation & seuil de violence ---
            (empty(M) ? 0.0 : mean(M collect each.Lt_police)),
            (empty(M) ? 0.0 : min(M collect each.Lt_police)),
            (empty(M) ? 0.0 : mean(M collect ((each.Lt_police < 0.0) ? (1.0 - 0.5 * abs(each.Lt_police)) : 1.0))),
            (empty(M) ? 0.0 : mean(M collect (each.grievance - each.risk_aversion))),
            (empty(M) ? 0.0 : max(M collect (each.grievance - each.risk_aversion))),
            (M count ((each.grievance - each.risk_aversion)
                       > (Tv * ((each.Lt_police < 0.0) ? (1.0 - 0.5 * abs(each.Lt_police)) : 1.0)))),
            (empty(M) ? 0.0 : mean(M collect each.energie)),
            // --- policiers (diagnostic arrestations indues) ---
            (empty(Po) ? 0.0 : mean(Po collect each.sigma)),
            (empty(Po) ? 0.0 : max(Po collect each.sigma)),
            (empty(Po) ? 0.0 : mean(Po collect each.gamma)),
            (empty(Po) ? 0.0 : max(Po collect each.gamma)),
            (empty(Po) ? 0.0 : mean(Po collect each.alpha_courant)),
            (empty(Po) ? 0.0 : max(Po collect each.alpha_courant)),
            (empty(Po) ? 0.0 : mean(Po collect each.theta_p)),
            (Po count (each.alpha_courant >= each.theta_p)),
            (equipe count (each.en_intervention)),
            length(unite_arrestation),
            (Po count (each.unite_courante = nil and each.pret_a_intervenir))
        ] to: nom_log() format: "csv" rewrite: false header: false;
    }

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
                             ? 5.0 : (route_largeur - 5.0);   // AU BORD de la foule (kettling) : incursion 1,2 m atteignable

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
                respawn_actif <- true;    // ARTICLE : objets reapparaissent apres 5 min (comme en defile)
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
        // ARTICLE : route principale HORIZONTALE (50 x 20) OUVERTE, ou la foule
        // DEFILE (torique en X). Des ROUTES LATERALES perpendiculaires debouchent
        // dans les batiments (haut et bas) ; la POLICE les BLOQUE en se tenant
        // DANS ces ouvertures. La route principale n'est PAS barree.
        //
        //  route_largeur = 30 :  route principale y in [5, 25] (20 m),
        //  batiments y in [0,5] (bas) et [25,30] (haut), 3 ouvertures laterales
        //  de 8 m (routes secondaires) centrees en x = 10, 25, 40, tenues par la police.

        float y_bas  <- 2.5;                  // centre bande batiment bas (y in [0,5])
        float y_haut <- route_largeur - 2.5;  // centre bande batiment haut (y in [25,30])
        list<float> xc_lat <- [route_longueur / 5.0, route_longueur / 2.0,
                               4.0 * route_longueur / 5.0];   // 10, 25, 40
        float demi <- 4.0;                    // demi-largeur d'une route laterale (8 m)

        // ---- Batiments : bandes haut/bas DECOUPEES autour des 3 ouvertures.
        list<float> bornes <- [0.0];
        loop xc over: xc_lat { bornes <- bornes + (xc - demi) + (xc + demi); }
        bornes <- bornes + route_longueur;
        int k <- 0;
        loop while: k < length(bornes) - 1 {
            float x0 <- bornes[k];
            float x1 <- bornes[k + 1];
            if (x1 - x0) > 0.1 {
                do creer_mur(rectangle(x1 - x0, 5.0)
                             at_location {(x0 + x1) / 2.0, y_haut, 0.0});
                do creer_mur(rectangle(x1 - x0, 5.0)
                             at_location {(x0 + x1) / 2.0, y_bas, 0.0});
            }
            k <- k + 2;   // segments impairs = ouvertures laterales (pas de mur)
        }
        free_space <- shape;
        ask mur { free_space <- free_space - shape; }

        // ---- 3 equipes : une par route laterale ; chacune BLOQUE son ouverture
        //      (moitie des hommes en haut, moitie en bas).
        loop iEq from: 0 to: 2 {
            create equipe with: [
                formation_type::"barrage_lateral",
                indice_equipe::iEq,
                centre_secteur::{xc_lat[iEq], route_largeur / 2.0, 0.0}
            ];
        }
        list<equipe> les_equipes <- list<equipe>(equipe);
        int nb_par_eq <- nb_policiers div length(les_equipes);
        loop iEq from: 0 to: length(les_equipes) - 1 {
            equipe eq <- les_equipes[iEq];
            float xc <- eq.centre_secteur.x;
            loop j from: 0 to: nb_par_eq - 1 {
                float frac <- (float(j) + 0.5) / float(nb_par_eq);
                float xpos <- xc - demi + frac * (2.0 * demi);
                float ypos <- (j mod 2 = 0) ? (route_largeur - 6.0) : 6.0;   // AU BORD de la route (contact foule qui defile -> incursion 1,2 m)
                point pos <- {xpos, ypos, 0.0};
                create policier {
                    equipe_affiliee   <- eq;
                    location          <- pos;
                    position_assignee <- pos;
                    position_origine  <- pos;
                    heading <- (ypos > route_largeur / 2.0) ? 270.0 : 90.0;
                }
            }
        }
        do enregistrer_policiers;

        // ---- Manifestants : sur la route principale (y in [6, 24]), torus X.
        create manifestant number: nb_manifestants {
            location <- {rnd(1.0, route_longueur - 1.0),
                         rnd(6.0, route_largeur - 6.0), 0.0};
            heading <- gauss(0.0, 30.0);
        }
        if avec_objets {
            create objet_destructible number: NB_OBJETS {
                // Objets PLACES AUX OUVERTURES (pres des cordons) : ils attirent
                // les violents vers la police -> contact -> incursion (mecanisme
                // de l'article pour animer le defile).
                float xo <- xc_lat[rnd(length(xc_lat) - 1)];
                location <- {xo + rnd(-3.0, 3.0),
                             (flip(0.5) ? 7.0 : (route_largeur - 7.0)), 0.0};
                respawn_actif <- true;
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
    int  resistance         <- 180;   // ARTICLE : ~1 min par 3 violents (60 cy x 3), ~3 min par 1 seul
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
            resistance <- 180;
        }
    }

    aspect base {
        if not detruit {
            // Taille proportionnelle aux PV restants, ça permet de voir
            // l'objet se "ronger" sous les coups dans l'IHM.
            draw square(0.4 + 0.8 * (float(resistance) / float(resistance_max))) color: #yellow border: #orange;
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

    //  Compteurs de DUREE des conditions A/B/C. Incrementes a chaque
    //  cycle ou la condition est vraie, remis a 0 sinon. Une condition
    //  ne declenche un ordre que si sa duree >= DELAI_HIERARCHIQUE.
    //  C'est ce qui materialise l'attente : pendant ces N cycles, les
    //  policiers de l'equipe accumulent du stress sans encore intervenir.
    int dur_cond_A <- 0;
    int dur_cond_B <- 0;
    int dur_cond_C <- 0;
    bool cond_A_now <- false;   // v11 — etat courant des conditions (reconnecte l'affichage A/B/C + declenchement)
    bool cond_B_now <- false;
    bool cond_C_now <- false;

    //  v5 (S7) — Compteur du delai refractaire. > 0 = l'equipe vient
    //  d'emettre un ordre et ne peut pas en re-emettre tant qu'il n'est
    //  pas retombe a 0. Decremente a chaque cycle dans gerer_arrestations.
    int cooldown_restant <- 0;
    int cooldown_derapage <- 0;   // v16 — refractaire du derapage individuel (300 cy)

    //  v6 — Etat d'intervention de l'equipe (hysteresis a 2 seuils) :
    //  bascule a true quand la tension > SEUIL_HAUT, a false quand < SEUIL_BAS.
    bool en_intervention <- false;

    // ============================================================
    //  v5 (S7) — Perception partagee de l'equipe
    // ============================================================
    //  Renvoie la liste des manifestants vus par AU MOINS UN membre de
    //  l'equipe (union des champs de vision). Materialise le partage
    //  d'information entre policiers demande a la reunion : un objet ou
    //  un manifestant ne "compte" que s'il est effectivement observe par
    //  l'un des membres, et l'info est mutualisee au niveau de l'equipe.
    //
    //  Note GAML : on utilise des boucles explicites (et non des `where`
    //  imbriques) car un `where` interne masque le `each` externe et il
    //  n'existe pas de `myself` dans un `where`. Le pattern double-boucle
    //  est le meme que celui deja utilise pour la Condition B.
    list<manifestant> manifestants_vus {
        list<policier> actifs <- membres where (each != nil and not dead(each));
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
    //  Idem pour les objets detruits vus par au moins un membre.
    list<objet_destructible> objets_detruits_vus {
        list<policier> actifs <- membres where (each != nil and not dead(each));
        list<objet_destructible> res <- [];
        loop o over: (objet_destructible where (each.detruit)) {
            bool vu <- false;
            loop p over: actifs {
                if not vu and (o distance_to p) < VISION { vu <- true; }
            }
            if vu { res <- res + o; }
        }
        return res;
    }

    // ============================================================
    //  Evaluation des 3 conditions de declenchement (Couche 3, §5.2)
    // ============================================================
    //  Renvoie un triplet (A, B, C) sous forme de map. Chaque condition
    //  est independante. La regle disjonctive est appliquee dans le
    //  reflex gerer_arrestations : il suffit d'UNE seule condition vraie
    //  pour declencher un ordre.
    map<string, bool> evaluer_conditions {
        // v5 (S7) — On ne raisonne plus sur "le secteur geometrique"
        // (distance au centre) mais sur ce que les policiers VOIENT
        // reellement. Perception partagee entre membres (cf. reunion 05/06).
        list<manifestant> tous_vus     <- manifestants_vus();
        list<manifestant> violents_vus <- tous_vus where (each.etat_label = "violent");

        // ---- Condition A : Vandalisation (Nassauer 2019, ch. 5) -----
        //  Au moins N_SEUIL objets detruits VUS par au moins un policier
        //  de l'equipe. Avant v5 on utilisait le compteur global, qui
        //  comptait meme des destructions hors champ de vision. Desormais
        //  seul ce que l'equipe observe declenche (info partagee).
        bool cond_A <- length(objets_detruits_vus()) >= N_SEUIL;

        // ---- Condition B : Atteinte a un policier (Della Porta 1998) -
        //  Au moins un violent est en contact physique avec un policier
        //  de l'equipe (distance < D_CONTACT). Intrinsequement "vu".
        bool cond_B <- false;
        loop v over: violents_vus {
            if not cond_B {
                loop p over: membres where (each != nil and not dead(each)) {
                    if not cond_B and (v distance_to p) < D_CONTACT {
                        cond_B <- true;
                    }
                }
            }
        }

        // ---- Condition C : Masse violente critique (Della Porta 2013) -
        //  Proportion de violents PARMI LES MANIFESTANTS VUS >= RHO_SEUIL.
        bool cond_C <- false;
        if not empty(tous_vus) {
            cond_C <- (float(length(violents_vus)) / float(length(tous_vus)))
                       >= RHO_SEUIL;
        }

        return ["A"::cond_A, "B"::cond_B, "C"::cond_C];
    }

    reflex gerer_arrestations {
        // 1) Purge des unites terminees. dead(each) en premier pour
        //    eviter d'evaluer .terminee sur un agent mort.
        unites_actives <- unites_actives where (
            each != nil and not dead(each) and not each.terminee
        );

        // === v6 — INTERVENTION A 2 SEUILS (hysteresis) — remplace A/B/C ===
        // TENSION = proportion de manifestants violents PERCUS par l'equipe.
        list<manifestant> tous_vus_t <- manifestants_vus();
        list<manifestant> viol_vus_t <- tous_vus_t where (each.etat_label = "violent");
        float tension <- empty(tous_vus_t) ? 0.0
                         : (float(length(viol_vus_t)) / float(length(tous_vus_t)));

        // v11 — RECONNEXION des conditions A/B/C (Couche 3) : evaluees chaque
        // cycle pour nourrir l'affichage ET participer au declenchement.
        map<string,bool> conds <- evaluer_conditions();
        cond_A_now <- conds["A"]; cond_B_now <- conds["B"]; cond_C_now <- conds["C"];
        dur_cond_A <- cond_A_now ? dur_cond_A + 1 : 0;
        dur_cond_B <- cond_B_now ? dur_cond_B + 1 : 0;
        dur_cond_C <- cond_C_now ? dur_cond_C + 1 : 0;

        // Cooldown VARIABLE : retombe plus VITE quand la tension est basse.
        int dec_cd <- (tension < SEUIL_BAS) ? 4 : 1;
        if cooldown_restant > 0 { cooldown_restant <- max([0, cooldown_restant - dec_cd]); }
        if cooldown_derapage > 0 { cooldown_derapage <- cooldown_derapage - 1; }   // v16

        bool declenchement <- false;
        if mode_id = 1 {
            // --- MODE PFE : hysteresis a 2 seuils (zone morte entre les 2) ---
            if not en_intervention {
                if tension > SEUIL_HAUT or cond_A_now or cond_B_now { en_intervention <- true; }   // DECLENCHE : C (masse critique) OU A (vandalisation) OU B (atteinte policier)
            } else {
                if tension < SEUIL_BAS {                               // CASSE
                    en_intervention <- false;
                    // Rappel : dissolution des unites en cours, retour des policiers.
                    loop u over: (unites_actives where (each != nil and not dead(each))) {
                        ask u { do dissoudre; }
                    }
                    unites_actives <- [];
                }
            }
            declenchement <- en_intervention and (cooldown_restant <= 0);
            // v15 — DERAPAGE INDIVIDUEL HORS CADRE (Nassauer 2019 ; ESIM).
            // Un policier dont l'agressivite depasse SON seuil theta_p peut
            // declencher une interpellation MEME SANS ordre d'intervention
            // de l'equipe : il agit hors cadre hierarchique. Sans cela, la
            // foule fidele (calme, tension ~ 0) ne mettait jamais l'equipe
            // en intervention et les policiers agressifs restaient SANS
            // EFFET (log : 3 agressifs, 0 unite, 0 indue).
            bool agressif_existe <- not empty(membres where (
                each.unite_courante = nil and not dead(each)
                and each.pret_a_intervenir
                and ((W_SIGMA * each.sigma + W_GAMMA * each.gamma
                      + W_C * (1.0 - each.conscientiousness)) >= each.theta_p)));
            if (not declenchement) and agressif_existe
               and (cooldown_restant <= 0) and (cooldown_derapage <= 0) {
                declenchement <- true;
                cooldown_derapage <- COOLDOWN_DERAPAGE;   // v16 : derapage exceptionnel (1 / ~5 min / equipe)
            }
            if declenchement { cooldown_restant <- COOLDOWN_ORDRE; }
        } else {
            // --- MODE BASE : reactif (un violent percu suffit) ---
            declenchement <- not empty(viol_vus_t);
        }

        // 3) Cibles deja en arrestation par n'importe quelle equipe.
        list<manifestant> deja_cibles <-
            (unite_arrestation where (each != nil and not dead(each)
                                       and each.cible != nil
                                       and not dead(each.cible)))
            collect each.cible;

        // 4) Boucle de dispatch : on cree autant d'unites que possible
        //    tant qu'il reste des violents et des policiers dispos.
        //    Conditionne par 'declenchement' : si aucune condition A/B/C
        //    n'est vraie, on saute entierement la boucle.
        bool peut_continuer <- declenchement;
        loop while: peut_continuer {
            // v5.3 (S7-Test4) — un policier n'est dispatchable que s'il
            // est REVENU a sa formation (pret_a_intervenir). Ceux qui
            // rentrent encore d'une arrestation precedente ne sont pas
            // re-envoyes : ils doivent d'abord rejoindre la ligne.
            list<policier> dispos <- membres where (each.unite_courante = nil
                                                    and not dead(each)
                                                    and each.pret_a_intervenir);
            // Cibles potentielles : violents du secteur, non deja prises.
            list<manifestant> cibles_pot <- manifestant where (
                each.etat_label = "violent"
                and (each distance_to centre_secteur) < portee_engagement
                and not (deja_cibles contains each)
            );

            // v12 — AGRESSION DEPLACEE AUTONOME (PFE) : cause des 0 arrestations
            // indues identifiee -> le dispatch EXIGEAIT un violent a portee ;
            // un policier agressif sans violent proche ne pouvait donc JAMAIS
            // interpeller un passif. Desormais (mode PFE), un policier dispo
            // dont l'agressivite courante depasse SON seuil theta_p peut
            // declencher une interpellation MEME SANS violent (derapage pur,
            // Nassauer 2019 ; ESIM Reicher & Stott).
            policier agressif_dispo <- nil;
            if mode_id = 1 and length(dispos) >= N_MIN_UNIT {
                list<policier> agr_dispo <- dispos where (
                    (W_SIGMA * each.sigma + W_GAMMA * each.gamma
                     + W_C * (1.0 - each.conscientiousness)) >= each.theta_p);
                if not empty(agr_dispo) {
                    agressif_dispo <- agr_dispo with_max_of (
                        W_SIGMA * each.sigma + W_GAMMA * each.gamma
                        + W_C * (1.0 - each.conscientiousness));
                }
            }

            if length(dispos) < N_MIN_UNIT or (empty(cibles_pot) and agressif_dispo = nil) {
                peut_continuer <- false;
            } else {
                // 4a) Cible DESIGNEE : violent le plus proche du centre (§5.3) ;
                //     sinon (aucun violent mais policier agressif) : manifestant
                //     le plus proche du policier agressif (agression deplacee).
                manifestant cible_designee <- nil;
                if not empty(cibles_pot) {
                    cible_designee <- cibles_pot
                                      with_min_of (each distance_to centre_secteur);
                } else {
                    // v17 — l'interpellation de derapage se fait AU CONTACT
                    // (< 3 m) : le policier agressif empoigne le manifestant
                    // qui presse le cordon devant lui. PAS de poursuite au
                    // milieu (les chasses de 150 cycles sans capture faisaient
                    // monter gamma chez tous les observateurs).
                    list<manifestant> proches_ag <- manifestant where (
                        each != nil and not dead(each)
                        and (each distance_to agressif_dispo) < 3.0
                        and not (deja_cibles contains each));
                    if not empty(proches_ag) {
                        cible_designee <- proches_ag
                                          with_min_of (each distance_to agressif_dispo);
                    }
                }
                if cible_designee = nil {
                    peut_continuer <- false;
                } else {
                // 4b) Trio des policiers : N_MIN_UNIT plus proches.
                list<policier> trio <- N_MIN_UNIT first_of (
                    dispos sort_by (each distance_to cible_designee)
                );

                // 4c) Decision V2 : on prend le policier "leader" du
                //     trio = celui qui a l'alpha le plus eleve. C'est
                //     le plus agite, et c'est lui qui drive le risque
                //     de derapage. Si son alpha >= THETA_P, l'unite
                //     part sur le manifestant le plus proche du leader
                //     (potentiellement pacifique). Sinon, sur la cible
                //     designee.
                //
                //  Note GAMA : on ecrit la formule en inline plutot que
                //  d'appeler each.calculer_alpha() pour rester sur des
                //  expressions au sens GAMA (with_max_of n'accepte que
                //  des expressions arithmetiques, pas des appels d'action).
                policier leader <- trio with_max_of (
                    W_SIGMA * each.sigma
                    + W_GAMMA * each.gamma
                    + W_C * (1.0 - each.conscientiousness)
                );
                float alpha_lead <- W_SIGMA * leader.sigma
                                  + W_GAMMA * leader.gamma
                                  + W_C * (1.0 - leader.conscientiousness);

                manifestant cible_eff <- cible_designee;
                bool cible_passive <- false;
                // v8 — AGRESSION DEPLACEE / interpellation indiscriminee.
                // Quand l'agressivite du leader depasse SON seuil individuel
                // theta_p, il ne vise plus le violent designe mais le
                // manifestant NON VIOLENT le plus proche de lui (badaud,
                // manifestant pacifique ou en fuite) : c'est le derapage
                // documente par la litterature (Nassauer 2019 ; ESIM,
                // Reicher & Stott). Il ne se rabat sur le violent designe
                // que si AUCUN passif n'est a portee de perception.
                // REUNION : un policier agressif (alpha >= theta) voit TOUS les
                // manifestants et arrete le PLUS PROCHE (violent OU passif), pas
                // seulement le violent designe. Si le plus proche est passif ->
                // arrestation indue.
                if (mode_id = 1 and alpha_lead >= leader.theta_p) {
                    list<manifestant> tous_proches <- manifestant where (
                        each != nil and not dead(each)
                        and (each distance_to leader) < VISION
                        and not (deja_cibles contains each)
                    );
                    if not empty(tous_proches) {
                        cible_eff <- tous_proches with_min_of (each distance_to leader);
                        cible_passive <- (cible_eff.etat_label != "violent");
                    }
                }

                equipe parent_ref <- self;
                bool   passive_flag <- cible_passive;
                manifestant cible_final <- cible_eff;
                unite_arrestation nouvelle_u <- nil;

                create unite_arrestation {
                    cible                <- cible_final;
                    cible_etait_passive  <- passive_flag;
                    membres_unite        <- trio;
                    equipe_parent        <- parent_ref;
                    cycle_creation       <- cycle;
                    loop p over: membres_unite {
                        p.unite_courante <- self;
                        // v5.3 (S7-Test4) — marque le policier comme "parti
                        // en intervention" : il ne sera re-dispatchable
                        // qu'une fois revenu a sa ligne (cf. revenir_a_position).
                        p.pret_a_intervenir <- false;
                        ask p {
                            if has_desire(des_tenir_pos)   { do remove_desire(des_tenir_pos); }
                            if has_desire(des_revenir_pos) { do remove_desire(des_revenir_pos); }
                            do add_belief(b_en_arrestation);
                            do add_desire(des_proteger, 5.0);
                            // Reception V2 : enregistre alpha, fixe la
                            // cible_effective et bascule en intervention.
                            do recevoir_ordre(cible_final, passive_flag);
                        }
                    }
                    nouvelle_u <- self;
                }
                unites_actives <- unites_actives + [nouvelle_u];
                deja_cibles    <- deja_cibles + [cible_final];
                // v17 — un DERAPAGE (pas de violent designe) ne cree qu'UNE
                // seule unite par declenchement : on sort de la boucle.
                if empty(cibles_pot) { peut_continuer <- false; }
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
    manifestant    cible               <- nil;
    //  V2 : flag indiquant si la cible_effective etait pacifique au moment
    //  de la creation de l'unite. Permet de comptabiliser nb_arrestations_passives
    //  dans terminer_arrestation.
    bool           cible_etait_passive <- false;
    list<policier> membres_unite       <- [];
    equipe         equipe_parent       <- nil;
    int            contributions       <- 0;
    int            resist_init         <- 15;    // ARTICLE : arrestation en 5 s par 3 policiers (3 x 5)
    int            cycle_creation      <- 0;
    bool           terminee            <- false;

    // Le delai d'engagement c'est le temps qu'il faut a l'unite pour
    // se positionner avant de "compter" les contributions. Ca evite
    // qu'un policier qui se trouve par hasard a cote de la cible au
    // moment du dispatch arrete tout en un cycle.
    bool engagee {
        return (cycle - cycle_creation) >= int(DELAI_ENGAGEMENT);
    }

    reflex progresser when: not terminee {
        // v5.1 (S7-Test1) — Membres encore RATTACHES a cette unite (ceux
        // qui n'ont pas abandonne la poursuite). Un policier qui a lache
        // a remis son unite_courante a nil ; on ne le compte plus.
        list<policier> membres_actifs <- membres_unite where (
            each != nil and not dead(each) and each.unite_courante = self);

        // Si la cible a disparu (autre unite plus rapide, ou agent
        // qui a fui la simu en defile torique), on se dissout.
        if cible = nil or dead(cible) {
            do dissoudre;
        }
        // v5.1 — Plus aucun policier rattache : unite zombie -> dissolution.
        // C'est le cas ou tous les membres ont abandonne (cible > 50 m).
        else if empty(membres_actifs) {
            do dissoudre;
        }
        // v5.1 — Garde-fou de duree : cible qui fuit sans jamais etre
        // rattrapee. On lache au bout de DUREE_MAX_UNITE cycles.
        else if (cycle - cycle_creation) > DUREE_MAX_UNITE {
            do dissoudre;
        }
        else if engagee() {
            // Chaque policier rattache au contact de la cible contribue.
            loop p over: membres_actifs {
                if (p distance_to cible) < DIST_ARREST {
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
        if cible != nil and not dead(cible) {
            ask cible { do die; }
        }
        nb_arrestations <- nb_arrestations + 1;
        // Comptabilisation des arrestations passives — indicateur cle
        // de la contribution PFE (cf. section 7 du document theorique).
        if cible_etait_passive {
            nb_arrestations_passives <- nb_arrestations_passives + 1;
        }
        do dissoudre;
    }

    action dissoudre {
        // On libere chaque policier. Le plan revenir_a_position
        // (priorite intermediaire) se chargera de les ramener. On appelle
        // aussi retour_attente pour basculer son etat theorique V2.
        loop p over: membres_unite {
            if p != nil and not dead(p) {
                ask p {
                    if has_belief(b_en_arrestation) { do remove_belief(b_en_arrestation); }
                    if has_desire(des_proteger)    { do remove_desire(des_proteger); }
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
    // v5.3 (S7-Test4) — CORRECTIF "policiers bloques au milieu".
    // La vitesse de poursuite etait 1.6, INFERIEURE a la vitesse de fuite
    // d'un manifestant (1.7). Quand la cible d'une arrestation passe en
    // retraite (ce que l'arrestation elle-meme declenche), elle fuyait
    // plus vite que les policiers ne couraient : ils ne la rattrapaient
    // jamais et tournaient sans fin au milieu du couloir (orange "coince",
    // semblant revenir et rester a la fois). On passe a 2.0 : une unite
    // d'arrestation (3 hommes lances) va plus vite qu'un fuyard isole,
    // donc l'arrestation aboutit et le policier rentre en formation.
    float vitesse_engagement <- 2.0;

    // ---- Variables emotionnelles V2 ---------------------------------
    //  Accumulees en continu pendant l'etat 'attente'. Decroissent en
    //  l'absence de stimulus. Cf. THEORIE_COMPLETE.md §4.3.
    float sigma <- 0.0;     // stress       (Feld 1970 - sentiment de mise en danger)
    float gamma <- 0.0;     // colere       (empathie envers collegues en difficulte)
    float alpha <- 0.0;     // agressivite calculee au moment de l'ordre (figee)
    // v5.2 (S7-Test4) — seuil d'agressivite PROPRE A CHAQUE POLICIER,
    // tire dans [0, 1]. Au-dela de ce seuil le policier peut viser une
    // cible passive. Remplace le THETA_P global : restaure l'heterogeneite
    // (certains policiers derapent vite, d'autres tres tard).
    float theta_p <- min(1.0, max(0.0, gauss(THETA_MEAN, 0.15)));   // v7 : moyenne = THETA_MEAN (axe d'experience)
    // v5.2 — agressivite COURANTE recalculee a chaque cycle (meme en
    // attente), sert a mesurer la proportion de policiers "agressifs"
    // (alpha_courant >= theta_p) a tout instant, pas seulement pendant
    // une intervention. alpha (ci-dessus) reste la valeur figee a l'ordre.
    float alpha_courant <- 0.0;
    // v5.3 (S7-Test4) — REGROUPEMENT apres arrestation. Passe a false au
    // moment du dispatch ; ne repasse a true que lorsque le policier est
    // revenu a sa position de formation. Tant qu'il est false, l'equipe
    // ne peut pas le re-dispatcher : il doit d'abord rejoindre sa ligne.
    // Empeche les policiers de stationner en grappe au centre du couloir
    // (ils font des allers-retours barrage <-> centre, comme une vraie
    // unite qui se reforme avant la charge suivante).
    bool pret_a_intervenir <- true;
    //  Miroir de b_etat_* : sert aux courbes et aux conditions externes.
    string etat_label_p <- "attente";
    //  Cible effective : depend de alpha. Vaut nil quand on est en attente.
    //  Quand l'equipe nous dispatche, c'est elle qui appelle do recevoir_ordre
    //  qui fixe cible_effective.
    manifestant cible_effective <- nil;
    //  Drapeau pour les stats : la cible_effective etait-elle pacifique
    //  au moment de la prise de decision ?
    bool ordre_etait_passif <- false;

    // ---- Init BDI ---------------------------------------------------
    init {
        // Desir de routine : tenir la formation. Le BDI selectionnera
        // ce plan tant qu'il n'y a pas de violent a arreter.
        do add_desire(des_tenir_pos, 1.0);
        // Etat theorique initial : attente. Symetrique au b_etat_pacifique
        // du manifestant.
        do add_belief(b_etat_attente);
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

        // Collegues en difficulte : policiers en intervention dont la
        // distance a la cible est encore grande, ou qui ont du contact
        // avec un violent. C'est ce qui nourrit la colere gamma.
        list<policier> collegues_diff <- (policier at_distance VISION)
            where (each != self
                   and each.etat_label_p = "intervention"
                   and each.cible_effective != nil
                   and not dead(each.cible_effective)
                   and (each distance_to each.cible_effective) > DIST_ARREST);
        if not empty(collegues_diff) {
            if not has_belief(b_collegue_difficulte) { do add_belief(b_collegue_difficulte); }
        } else {
            if has_belief(b_collegue_difficulte) { do remove_belief(b_collegue_difficulte); }
        }
    }

    // ============================================================
    //  Dynamique emotionnelle V2 (cf. THEORIE_COMPLETE.md §4.3)
    // ============================================================
    //  Tourne a chaque cycle, INDEPENDAMMENT de l'etat courant (attente
    //  ou intervention). Le stress et la colere ne sont pas remises a
    //  zero quand on passe en intervention : elles continuent leur
    //  trajectoire et sont consommees au moment du calcul d'agressivite.
    reflex dynamique_emotionnelle {
        // V^t : nombre de manifestants violents percus dans VISION.
        int V_percus <- length((manifestant at_distance VISION)
                                where (each.etat_label = "violent"));
        // A^t : nombre de collegues en intervention difficile percus.
        int A_percus <- length((policier at_distance VISION)
                                where (each != self
                                       and each.etat_label_p = "intervention"
                                       and each.cible_effective != nil
                                       and not dead(each.cible_effective)
                                       and (each distance_to each.cible_effective) > DIST_ARREST));
        // v14 — P^t : PRESSION DE FOULE (Feld 1970). Le stress du policier en
        // maintien de l'ordre vient aussi de la confrontation PROLONGEE avec
        // la foule qui presse le cordon (nasse !), pas seulement des violents.
        // Sans ce terme, la foule fidele (calme, ~1 violent sporadique) laisse
        // sigma ~ 0 -> alpha ~ 0,1 -> AUCUN policier n'atteint jamais theta_p
        // -> 0 arrestation indue meme a theta=0,35 (observe en GUI).
        int P_pression <- min(10, length(manifestant at_distance DIST_PRESSION));

        // v5.5 — selon le MODE : PFE (emotions completes) ou BASE (0).
        if mode_id = 1 {
            sigma <- max([0.0, min([1.0,
                      sigma + K_SIGMA * float(V_percus)
                            + K_PRESSION * float(P_pression) - R_SIGMA * sigma])]);
            gamma <- max([0.0, min([1.0,
                      gamma + K_GAMMA * float(A_percus) - R_GAMMA * gamma])]);
            alpha_courant <- calculer_alpha();
        } else {
            sigma <- 0.0; gamma <- 0.0; alpha_courant <- 0.0;
        }

        // Materialisation BEN : au-dela d'un seuil, on emet l'emotion
        // dans l'architecture BEN (visible par les traces et la
        // contagion eventuelle entre collegues).
        if sigma >= SEUIL_BEN_EMOTION_POL { do add_emotion(em_stress); }
        if gamma >= SEUIL_BEN_EMOTION_POL { do add_emotion(em_colere_pol); }
    }

    // ============================================================
    //  Actions de transition d'etat (attente <-> intervention)
    // ============================================================

    //  Calcule l'agressivite a partir des emotions accumulees et de la
    //  consciencieusite. Decomposition GAM (Anderson 2002) : deux
    //  contributions situationnelles + une contribution dispositionnelle.
    float calculer_alpha {
        return W_SIGMA * sigma
             + W_GAMMA * gamma
             + W_C * (1.0 - conscientiousness);
    }

    //  Appele par l'equipe au moment du dispatch, APRES que l'equipe
    //  ait determine la cible_effective de l'unite (cf. §4.5). Cette
    //  decision est prise au niveau de l'unite a partir du policier
    //  "leader" (le plus agite, i.e. celui qui a l'alpha le plus eleve).
    //  Ici on enregistre l'alpha individuel pour les courbes, on note
    //  la cible recue, et on bascule en intervention.
    action recevoir_ordre(manifestant cible_unite, bool cible_etait_passive) {
        alpha               <- calculer_alpha();
        cible_effective     <- cible_unite;
        ordre_etait_passif  <- cible_etait_passive;

        // Bascule d'etat : attente -> intervention.
        if has_belief(b_etat_attente)      { do remove_belief(b_etat_attente); }
        if not has_belief(b_etat_intervention) { do add_belief(b_etat_intervention); }
        etat_label_p <- "intervention";
    }

    //  Appele a la fin de l'unite d'arrestation (par unite_arrestation.dissoudre).
    //  Reset des marqueurs et retour en attente.
    action retour_attente {
        cible_effective    <- nil;
        ordre_etait_passif <- false;
        alpha              <- 0.0;
        // v16 — DECHARGE post-intervention (Feld 1970 : la tension se libere
        // dans l'action). Empeche un meme policier d'enchainer les derapages.
        sigma <- sigma * 0.5;
        gamma <- gamma * 0.5;
        if has_belief(b_etat_intervention) { do remove_belief(b_etat_intervention); }
        if not has_belief(b_etat_attente)  { do add_belief(b_etat_attente); }
        etat_label_p <- "attente";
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
            // v5.1 (S7-Test1) — CORRECTIF BUG "police fantome" : on remet
            // l'etat V2 a 'attente' et on reset alpha. Sans cet appel, le
            // policier qui lache sa cible restait marque "intervention" a
            // vie (alpha fige), ce qui (1) gonflait la colere gamma des
            // collegues et (2) faussait le compteur d'interventions.
            do retour_attente;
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
                // v5.1 (S7-Test1) — meme correctif que ci-dessus : reset
                // de l'etat V2 quand on abandonne la poursuite (trop loin).
                do retour_attente;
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
                // v5.3 (S7-Test4) — de retour a la ligne : le policier
                // redevient dispatchable. C'est ce qui materialise le
                // regroupement de l'unite avant une nouvelle charge.
                pret_a_intervenir <- true;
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
    float grievance        <- rnd(0.0, 1.0);              // ARTICLE : G ~ U(0,1)
    float risk_aversion    <- rnd(0.0, 1.0);              // ARTICLE : R ~ U(0,1)
    // retreat_threshold supprime : on utilise le seuil GLOBAL Tr (article)
    // ARTICLE : pas de seuil d'attaque par agent. Le seuil est GLOBAL (Tv=1.0).
    // La violence n'emerge que par la chute de l'appreciation Lp (contagion).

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
    float neurotism         <- rnd(0.0, 1.0);   // ARTICLE : N ~ U(0,1)

    // Charisme et receptivite pour la contagion (Barsade 2002).
    // Seuil releve de 0.3 a 0.5 : seules les emotions vraiment
    // intenses se propagent. Sans ça, des qu'un manifestant voit un
    // flic et a un peu peur, toute la foule attrape la peur, et la
    // detresse explose.
    float charisma           <- extroversion;
    float receptivity        <- 1.0 - neurotism;
    float contagion_threshold <- 0.25;   // ARTICLE : emotional_contagion_threshold = 0.25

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
    // v10 — EMOTIONS A INTENSITE (fidele article : fear + sadness).
    // Les intensites decroissent (une emotion vit ~4 s). La detresse EmN
    // = moyenne des intensites des emotions negatives {peur, tristesse}.
    // Les booleens em_* sont DERIVES (affichage/log inchanges).
    float int_peur      <- 0.0;
    float int_tristesse <- 0.0;
    bool em_peur_active      <- false update: int_peur      > 0.1;
    bool em_peur_conf_active <- false update: int_tristesse > 0.1;
    bool em_colere_active    <- false update: int_tristesse > 0.1;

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
    float phase_zigzag     <- rnd(0.0, 360.0);   // dephasage individuel pour le ZIGZAG (defile) : les agents ne serpentent pas en synchro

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
    //  [5.0, route_largeur-5.0] = LA LIGNE DES CORDONS. Les fuyards ne
    //  peuvent PLUS passer derriere la police (la nasse contient vraiment).
    //  En defile : confiner y seulement, laisser x libre (wrap torique).
    action clamp_loc {
        if scenario = "nasse" {
            float x_min <- 4.5;
            float x_max <- route_longueur - 4.5;
            float y_min <- 5.0;                      // = ligne des cordons (barrage sud) : pas de fuite au-dela
            float y_max <- route_largeur - 5.0;      // = ligne des cordons (barrage nord)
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
        return (x < 0.0) ? (1.0 - 0.5 * abs(x)) : 1.0;   // ARTICLE : f(x)=1-0.5|x|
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
    // Detresse EmN = moyenne des intensites des emotions negatives (article).
    float detresse {
        return (int_peur + int_tristesse) / 2.0;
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
    // Contagion emotionnelle FIDELE (article : process_emotional_contagion).
    // facteur = voisin.charisma * ma_receptivite ; si > seuil (0.25) on
    // AJOUTE l'intensite du voisin (fear, sadness) ponderee par le facteur.
    // v13 — CONTAGION EN MAX (fix "tristesse eternelle / retraite de masse").
    // AVANT : int_x += SOMME sur tous les voisins, chaque cycle. Dans une foule
    // dense (~20 voisins), gain ~3,0/cycle contre un decay de 0,25/cycle ->
    // amplification infinie : 1 arrestation saturait la foule entiere en
    // tristesse POUR TOUJOURS (log : tristesse_moy 0,47 pendant 3000 cycles).
    // ARTICLE (BEN) : les emotions sont des INSTANCES separees et EmN prend le
    // MAX des intensites (update_felt_negative_emotions), PAS une somme.
    // => on recoit au plus (intensite_voisin x facteur), jamais un cumul.
    // Consequence : voisin d'un arrete -> tristesse 1,0x~0,4 = 0,4 -> EmN 0,45
    // < Tr -> PAS de fuite ; 2e degre 0,16 -> s'eteint. Fuite = LOCALE,
    // et le decay (-0,25/cycle) fait revenir les fuyards a pacifique.
    reflex contagion_emotionnelle when: avec_contagion_emotionnelle {
        loop v over: ((manifestant at_distance VISION) where (each != self)) {
            float facteur <- v.charisma * receptivity;
            if facteur > contagion_threshold {
                int_peur      <- min(1.0, max(int_peur,      v.int_peur      * facteur));
                int_tristesse <- min(1.0, max(int_tristesse, v.int_tristesse * facteur));
            }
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

        // (5) [RETIRE — fidelite article] Le proxy "police proche a 3 m" est
        //     supprime. La peur d'incursion vient desormais UNIQUEMENT de
        //     b_intrusion (< 1,2 m, Tableau 1), rendu atteignable en placant
        //     les cordons au bord de la foule (cf. init_nasse / init_defile).

        // (6) Decompte des timers d'emotion (duree fixe DUREE_EMOTION).
        //     Si on les laisse "actifs" en permanence, l'agent ne
        //     redescend jamais et reste piege en retraite.
        // Decroissance des emotions : une emotion vit ~4 s (article).
        // 1 cycle = 1 s -> -0.25/cycle => disparait en 4 s si l'evenement cesse.
        timer_fuite <- timer_fuite + 1;
        int_peur      <- max(0.0, int_peur      - 0.25);
        int_tristesse <- max(0.0, int_tristesse - 0.25);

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
        // ============================================================
        //  v5 (S7) — Implementation FIDELE du Tableau 1 du papier.
        //  L'emotion declenchee depend a la fois de l'EVENEMENT percu
        //  et de l'ETAT courant du manifestant :
        //
        //    Evenement              | pacifique        | violent      | retraite
        //    -----------------------+------------------+--------------+------------------
        //    Incursion spatiale     | peur             | peur         | peur
        //    Inferiorite numerique  | peur             | peur         | peur
        //    Encerclement           | peur             | peur         | peur
        //    Se sentir arrete       | peur conf+colere | peur         | peur conf+colere
        //    Etre arrete            | peur conf+colere | peur conf    | peur conf+colere
        //
        //  (police proche : extension hors-tableau, conservee comme
        //   amorce basale de peur — a discuter avec les encadrants.)
        // ============================================================

        // ---- Evenements declencheurs ------------------------------
        // "peur" basale (lignes 1-3 du tableau, identiques pour les 3 etats)
        // Evenements (Tableau 1) — SANS l'extension hors-article b_police_proche.
        bool evt_peur_basale <- has_belief(b_intrusion)
                             or has_belief(b_inferiorite)
                             or has_belief(b_encercle);
        bool se_sentir_arrete <- has_belief(b_arret_imminent);
        bool etre_arrete <- se_sentir_arrete
                            and not empty(policier at_distance DIST_ARREST);

        // v12 — INTENSITES FIDELES A L'ARTICLE (fix "retraite explosive").
        // Dans le code de l'article, la peur nait d'une INCERTITUDE de force
        // 0,5 (add_uncertainty("safe",0.5)), PAS d'une emotion a 1,0.
        // Consequence article : un agent simplement effraye a
        //   EmN = (0,5 + 0)/2 = 0,25  <<  Tr = 0,7  ->  il ne fuit PAS.
        // Seul un agent ARRETE (tristesse en plus) atteint
        //   EmN = (0,5 + 1,0)/2 = 0,75  >  0,7  ->  il fuit (local, pas la foule).
        // Avant : int_peur <- 1.0 saturait EmN a 0,5 des la moindre frayeur,
        // et la contagion de tristesse faisait basculer TOUTE la foule.
        if evt_peur_basale or se_sentir_arrete or etre_arrete {
            int_peur <- max(int_peur, 0.5);   // ARTICLE : force 0,5 (pas 1,0)
            do add_emotion(em_peur);
        }
        // TRISTESSE : uniquement les agents reellement cibles/arretes (article).
        if ((etat_label != "violent") and (se_sentir_arrete or etre_arrete))
           or (etat_label = "violent" and etre_arrete) {
            int_tristesse <- max(int_tristesse, 1.0);
            do add_emotion(em_tristesse);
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
            float seuil_attaque  <- Tv * f_appreciation(Lt_police);   // ARTICLE : Tv * f(Lp)
            float EmN   <- detresse();
            float risque <- grievance - risk_aversion * Pt;

            if etat_label = "pacifique" {
                // Transition 1 : pacifique -> violent
                if risque > seuil_attaque and energie > 0.0 {
                    do transition_vers("violent");
                }
                // Transition 3 : pacifique -> retraite
                else if EmN > Tr and timer_fuite > DELAI_FUITE {
                    do transition_vers("retraite");
                }

            } else if etat_label = "violent" {
                // Transition 5 : violent -> retraite (panique)
                if EmN > Tr and timer_fuite > DELAI_FUITE {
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
                                     * (has_belief(b_encercle) ? 1.0 : 0.0);   // ARTICLE : delta_encercle (0/1)
                if risque_enc > Tv and energie > 0.0 {   // ARTICLE : > Tv (sans f)
                    do transition_vers("violent");
                }
                // Transition 4 : retraite -> pacifique (calme retrouve)
                else if EmN <= Tr {   // ARTICLE : retraite->pacifique si EmN <= Tr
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
            float marge_x_nasse <- 6.0;
            if location.x < marge_x_nasse                  { v_wall <- v_wall + { 1.0,  0.0, 0.0}; }
            if location.x > route_longueur - marge_x_nasse { v_wall <- v_wall + {-1.0,  0.0, 0.0}; }
            // Petite repulsion des barrages humains pour limiter la
            // pression sur la police (sans empecher d'aller s'y heurter).
            float marge_y_nasse <- 3.5;
            if location.y < marge_y_nasse                  { v_wall <- v_wall + { 0.0,  1.0, 0.0}; }
            if location.y > route_largeur - marge_y_nasse  { v_wall <- v_wall + { 0.0, -1.0, 0.0}; }
        } else {
            // v19 — FIX "DEFILE MORT" (observation Ayoub, video 21/07 + Figure 3
            // article) : la marge de repulsion 8,0 creait un SANCTUAIRE de ~2 m
            // devant les cordons (police a y=6/24, repulsion des y>22 / y<8 avec
            // poids 4,0 dominant) -> la foule longeait une ligne invisible SOUS
            // les policiers, hors de portee d'incursion (1,2 m) -> EmN ~ 0,003,
            // L plat, ni violence ni arrestation (contraire a la Fig. 3 de
            // l'article ou le defile fait PLUS d'arrestations que la nasse).
            // Marge reduite a 5,8 : evite seulement les facades (deja clampees
            // en dur a y=5/25) et laisse la foule FROLER les cordons aux
            // ouvertures -> l'incursion se declenche au passage.
            if location.y < 5.8                             { v_wall <- v_wall + { 0.0,  1.0, 0.0}; }
            if location.y > route_largeur - 5.8             { v_wall <- v_wall + { 0.0, -1.0, 0.0}; }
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
            // ZIGZAG : la direction de marche OSCILLE dans le temps autour du
            // biais individuel (+-35 deg, periode ~36 cycles, dephasage propre a
            // chaque agent) -> chacun SERPENTE au lieu d'aller tout droit.
            // (cos/sin en GAMA attendent des DEGRES.)
            float dir_marche <- biais_marche_deg + 35.0 * sin((cycle + phase_zigzag) * 10.0);
            v_march <- {cos(dir_marche), sin(dir_marche), 0.0};
        }

        // Combinaison ponderee. v3.2 : on remonte la force de
        // repulsion des murs (mur 4.0 au lieu de 2.5) parce qu'on
        // voyait encore des manifestants colles aux facades en demo.
        //   - separation 3.0 : dispersion nette, pas de grappes
        //   - cohesion   0.15: sentiment de groupe minimal
        //   - imitation  1.2 : direction commune
        //   - mur        4.0 : repulsion FORTE des bordures
        //   - marche     2.0 : derive vers l'est (defile uniquement)
        point v <- v_sep * 3.0 + v_coh * 0.05 + v_imi * 1.2 + v_wall * 4.0 + v_march * 2.0;   // v6 : cohesion baissee (anti-agglutinement)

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
                if new_y < 5.0                       { new_y <- 5.0; }
                if new_y > route_largeur - 5.0       { new_y <- route_largeur - 5.0; }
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
                if new_y < 5.0                       { new_y <- 5.0; }
                if new_y > route_largeur - 5.0       { new_y <- route_largeur - 5.0; }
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
            // Si pas de cible, cible morte, OU objet deja DETRUIT (invisible,
            // en attente de reapparition), on en rechoisit une.
            // v9.1 — CORRECTIF POINT ROUGE IMMOBILE : sans le test "detruit",
            // le violent restait fixe a "attaquer" un objet fantome pendant
            // 300 cycles (l'objet passe detruit=true mais l'agent n'est ni nil
            // ni mort), donc il wander sur place sans jamais changer de cible.
            if cible_attaque = nil or dead(cible_attaque)
               or ((cible_attaque is objet_destructible)
                    and objet_destructible(cible_attaque).detruit) {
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
        // v9 — PRIORITE AU VANDALISME. Un manifestant violent cherche d'abord a
        // DETRUIRE un objet : il vise le meilleur objet destructible via la
        // fonction d'utilite U, MEME hors de sa VISION immediate (un emeutier va
        // chercher une cible materielle). Il ne "confronte" un policier que s'il
        // ne reste AUCUN objet a casser. Corrige le cas ou les violents erraient
        // en visant les policiers proches sans jamais toucher un objet.
        list<objet_destructible> obj_ok <- [];
        if avec_objets {
            obj_ok <- objet_destructible where (not each.detruit);
        }
        if not empty(obj_ok) {
            agent meilleure  <- nil;
            float meilleur_U <- -1.0;
            loop c over: obj_ok {
                float d  <- max([0.1, self distance_to c]);
                int nb_a <- length((manifestant at_distance 2.0)
                                    where (each.cible_attaque = c));
                float U_c <- ln(2.0 + float(nb_a)) / (d * d);
                if U_c > meilleur_U { meilleur_U <- U_c; meilleure <- c; }
            }
            do set_cible(meilleure);
        } else {
            // Aucun objet a casser : confrontation avec le policier le plus proche.
            list<policier> pol_proches <- policier at_distance VISION;
            if empty(pol_proches) {
                do set_cible(nil);
            } else {
                agent meilleure  <- nil;
                float meilleur_d <- 1e9;
                loop c over: pol_proches {
                    float d <- self distance_to c;
                    if d < meilleur_d { meilleur_d <- d; meilleure <- c; }
                }
                do set_cible(meilleure);
            }
        }
    }

    // ---- Plan de fuite ----------------------------------------------
    //
    //  On s'eloigne du barycentre des policiers proches. Si aucun
    //  policier en vue (cas typique : panique par contagion), on
    //  wander rapide pour evacuer la zone. La fuite consomme aussi
    //  de l'energie, sinon un agent reste en retraite indefiniment.
    plan fuir_danger intention: des_fuir priority: 4 {
        // v18 — SAISIE PHYSIQUE : un manifestant CIBLE par une unite et avec
        // un policier au contact (< 1 m) est RETENU : il se debat sur place,
        // il ne court plus. Sans cela, la cible d'une interpellation fuyait a
        // 1,7 m/s avec un biais VERS LE CENTRE du couloir (correctif v5.1
        // anti-coin) et TRAINAIT l'unite au milieu pendant 150 cycles sans
        // capture — c'etait le "voyage au milieu" observe en video.
        bool saisi <- has_belief(b_arret_imminent)
                      and (not empty(policier at_distance 1.0));
        if saisi {
            energie <- energie - 0.5;   // se debattre fatigue aussi
        } else {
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
                if new_y < 5.0                       { new_y <- 5.0; }
                if new_y > route_largeur - 5.0       { new_y <- route_largeur - 5.0; }
                location <- {new_x, new_y, 0.0};
            } else {
                // En nasse on conserve goto + clamp_loc.
                float norm <- max([0.01, sqrt(dx * dx + dy * dy)]);
                float ux <- dx / norm;
                float uy <- dy / norm;
                // v5.1 (S7-Test1) — CORRECTIF "fuyards bloques aux barrages".
                // Quand un manifestant est colle a un barrage (meme y que la
                // ligne de police), la repulsion (ux, uy) devient purement
                // TANGENTIELLE (uy ~ 0) : l'agent glisse le long du barrage
                // et finit pince dans un coin, immobile. On ajoute un biais
                // vers le CENTRE du couloir (zone refuge en nasse), qui
                // garantit une composante perpendiculaire au barrage et
                // sort l'agent du piege. Une fois au centre, il s'eloigne
                // des policiers, sa detresse retombe et il peut repasser
                // pacifique (transition 4).
                float vers_centre_y <- (route_largeur / 2.0) - location.y;
                float by <- (abs(vers_centre_y) < 0.01)
                            ? 0.0 : (vers_centre_y / abs(vers_centre_y));
                point dest <- {location.x + ux * 3.0,
                               location.y + (uy + 0.8 * by) * 3.0, 0.0};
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
                if new_y < 5.0                       { new_y <- 5.0; }
                if new_y > route_largeur - 5.0       { new_y <- route_largeur - 5.0; }
                location <- {new_x, new_y, 0.0};
            } else {
                do wander speed: 1.2 amplitude: 60.0 bounds: free_space;
            }
        }
        energie <- energie - 0.5;
        }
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
experiment VEP_complet_GUI type: gui {

    parameter "Scenario"               var: scenario among: ["nasse", "defile"];
    parameter "Mode police (0=base,1=PFE)" var: mode_id min: 0 max: 1 step: 1;
    // v5.2 (S7-Test4) — le parametre global "attack_TH" est retire :
    // le seuil d'attaque est maintenant tire par agent dans [0,1]
    // (bornes ATTACK_TH_MIN/MAX reglables dans le code).
    parameter "Nb manifestants"        var: nb_manifestants min: 50 max: 400;
    parameter "Nb policiers"           var: nb_policiers    min: 6  max: 60;
    parameter "Contagion emotionnelle" var: avec_contagion_emotionnelle;
    parameter "Objets destructibles"   var: avec_objets;

    // v5 (S7) — Reglages exposes pour la calibration en direct.
    parameter "Mode declenchement"  var: MODE_DECLENCHEMENT
              among: ["A_ou_B_ou_C", "A_ou_(B_et_C)"]    category: "Couche 3 — ordres";
    parameter "N_SEUIL (vandalisation A)"   var: N_SEUIL  min: 1   max: 10 category: "Couche 3 — ordres";
    parameter "RHO_SEUIL (masse critique C)" var: RHO_SEUIL min: 0.0 max: 1.0 category: "Couche 3 — ordres";
    parameter "SEUIL_HAUT (declenche interv. PFE)" var: SEUIL_HAUT min: 0.0 max: 0.5 category: "Couche 3 — ordres";
    parameter "SEUIL_BAS (casse interv. PFE)"      var: SEUIL_BAS  min: 0.0 max: 0.5 category: "Couche 3 — ordres";
    parameter "D_CONTACT (atteinte B, m)"   var: D_CONTACT min: 0.2 max: 3.0 category: "Couche 3 — ordres";
    parameter "Delai hierarchique (cycles)" var: DELAI_HIERARCHIQUE min: 0 max: 120 category: "Couche 3 — ordres";
    parameter "Cooldown ordre (cycles)"     var: COOLDOWN_ORDRE min: 0 max: 200 category: "Couche 3 — ordres";
    // v5.2 (S7-Test4) — plus de parametre THETA_P global : seuil par agent.
    parameter "Ecrire log_minimal.csv (10 cycles)" var: LOG_MINIMAL_ON init: true;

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
                // v5 (S7) — courbe des arrestations de manifestants PACIFIQUES
                // (indicateur cle de l'apport PFE : police source de violence).
                data "Arrest. passives" value: nb_arrestations_passives color: #magenta;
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
 
        // ============================================================
        //  Apport PFE — indicateurs cote police (§7 du doc theorique)
        // ============================================================
        display "Emotions police (V2)" type: 2d {
            chart "Stress sigma et colere gamma" type: series background: #white {
                data "sigma moyen"
                     value: empty(policier) ? 0.0 : mean(policier collect each.sigma)
                     color: #orange;
                data "sigma max"
                     value: empty(policier) ? 0.0 : max(policier collect each.sigma)
                     color: #darkorange;
                data "gamma moyen"
                     value: empty(policier) ? 0.0 : mean(policier collect each.gamma)
                     color: #purple;
                data "gamma max"
                     value: empty(policier) ? 0.0 : max(policier collect each.gamma)
                     color: #magenta;
                data "alpha moyen"
                     value: empty(policier) ? 0.0 : mean(policier collect each.alpha)
                     color: #red;
                data "alpha max"
                     value: empty(policier) ? 0.0 : max(policier collect each.alpha)
                     color: #darkred;
                // v5.2 (S7-Test4) — agressivite COURANTE moyenne (calculee
                // chaque cycle pour tous, meme en attente). Contrairement a
                // alpha (fige a l'ordre), elle montre la tension de fond.
                data "alpha courant moy"
                     value: empty(policier) ? 0.0 : mean(policier collect each.alpha_courant)
                     color: #orange;
                // v5.2 — le seuil theta etant desormais propre a chaque
                // policier, on trace sa MOYENNE (ligne de reference), et non
                // plus une constante globale.
                data "theta moyen" value: empty(policier) ? 0.0 : mean(policier collect each.theta_p)
                     color: #gray marker: false;
                data "seuil BEN emotion" value: SEUIL_BEN_EMOTION_POL color: #lightgray marker: false;
            }
        }

        // v5 (S7) — Ratio de violents EN DIRECT vs seuil RHO_SEUIL de la
        // Condition C. Permet de voir quand la masse critique est franchie.
        display "Masse critique (Condition C)" type: 2d {
            chart "Ratio de violents vs seuil RHO_SEUIL" type: series background: #white {
                // v5.1 (S7-Test1) — denominateur = manifestants VIVANTS
                // (et non nb_manifestants initial, constant), sinon le
                // ratio est sous-estime a mesure que la foule diminue.
                data "ratio violents"
                     value: (length(manifestant) > 0)
                            ? (float(nb_violents) / float(length(manifestant)))
                            : 0.0
                     color: #blue;
                data "seuil RHO_SEUIL" value: RHO_SEUIL color: #gray marker: false;
                // v5.2 (S7-Test4) — RATIO DE POLICIERS AGRESSIFS : proportion
                // de policiers dont l'agressivite courante depasse leur propre
                // seuil theta_p (donc susceptibles de viser une cible passive
                // s'ils recoivent l'ordre maintenant). Indicateur cle de
                // l'apport PFE, en regard du ratio de violents.
                data "ratio policiers agressifs"
                     value: empty(policier) ? 0.0 :
                            (float(policier count (each.alpha_courant >= each.theta_p))
                             / float(length(policier)))
                     color: #red;
            }
        }

        // ATTENTION : ce chart est CUMULATIF par construction (total des
        // cycles ou chaque condition a ete vraie depuis le debut). Il est
        // donc MONOTONE CROISSANT et ne redescend jamais — c'est normal,
        // ce n'est pas le compteur de reset. Pour voir le reset, cf. le
        // chart "Compteurs de duree (avec reset)" ci-dessous.
        display "Conditions — cumul total (Couche 3)" type: 2d {
            chart "Cycles cumules ou chaque condition est vraie"
                  type: series background: #white {
                data "A — vandalisation"     value: cycles_condition_A color: #brown;
                data "B — atteinte policier" value: cycles_condition_B color: #red;
                data "C — masse critique"    value: cycles_condition_C color: #blue;
            }
        }

        // v5.1 (S7-Test1) — Compteurs de DUREE qui RESETTENT. Chacun monte
        // d'un cran par cycle ou la condition tient, et RETOMBE a 0 quand
        // la condition cesse OU quand l'ordre est emis. On agrege sur les
        // equipes (max). La ligne DELAI_HIERARCHIQUE marque le seuil de
        // declenchement : quand une courbe la franchit, l'ordre part et le
        // compteur retombe (dent de scie). C'est ICI qu'on verifie le reset.
        display "Compteurs de duree (avec reset)" type: 2d {
            chart "Duree des conditions (reset a l'ordre)" type: series background: #white {
                data "dur A" value: empty(equipe) ? 0 : (equipe max_of each.dur_cond_A) color: #brown;
                data "dur B" value: empty(equipe) ? 0 : (equipe max_of each.dur_cond_B) color: #red;
                data "dur C" value: empty(equipe) ? 0 : (equipe max_of each.dur_cond_C) color: #blue;
                data "cooldown" value: empty(equipe) ? 0 : (equipe max_of each.cooldown_restant) color: #green;
                data "seuil DELAI_HIERARCHIQUE" value: DELAI_HIERARCHIQUE color: #gray marker: false;
            }
        }
 
        monitor "Cycle"            value: cycle;
        monitor "Nb pacifiques"    value: manifestant count (each.etat_label = "pacifique");
        monitor "Nb violents"      value: nb_violents;
        monitor "Nb retraite"      value: nb_retraite;
        monitor "Nb arrestations"  value: nb_arrestations;
        monitor "  dont passives"  value: nb_arrestations_passives;
        monitor "  ratio passives" value: (nb_arrestations > 0)
                ? (float(nb_arrestations_passives) / float(nb_arrestations)) : 0.0;
        monitor "Mode declenchement" value: MODE_DECLENCHEMENT;
        monitor "Nb objets dets."  value: nb_objets_detruits;
        monitor "Ratio violents"
                value: (nb_manifestants > 0)
                       ? (float(nb_violents) / float(nb_manifestants))
                       : 0.0;
        monitor "Sigma moyen"
                value: empty(policier) ? 0.0 : mean(policier collect each.sigma);
        monitor "Gamma moyen"
                value: empty(policier) ? 0.0 : mean(policier collect each.gamma);
        monitor "Nb policiers en intervention"
                value: policier count (each.etat_label_p = "intervention");
        // v5.2 (S7-Test4) — nombre de policiers "agressifs" : agressivite
        // courante >= leur propre seuil theta_p (susceptibles de deraper).
        monitor "Nb policiers agressifs"
                value: policier count (each.alpha_courant >= each.theta_p);
        monitor "  ratio agressifs"
                value: empty(policier) ? 0.0 :
                       (float(policier count (each.alpha_courant >= each.theta_p))
                        / float(length(policier)));
        monitor "Cycles cond. A" value: cycles_condition_A;
        monitor "Cycles cond. B" value: cycles_condition_B;
        monitor "Cycles cond. C" value: cycles_condition_C;
    }
}


// =====================================================================
//  EXPERIENCE BATCH — reproduction des experiences de la Figure 3.
//  Balaie scenario x contagion x objets x nb_policiers (ratio = nb/200),
//  avec 5 replications par configuration. Chaque simulation ecrit une
//  ligne dans resultats_pfe.csv a la fin de son deroulement (DUREE_SIMU cycles).
//  Lancer cette experience (pas la GUI) pour produire les donnees.
// =====================================================================
experiment Batch_complet type: batch repeat: 3 keep_seed: false parallel: 40 until: (cycle >= DUREE_SIMU) {
    // v18-serveur : repeat 5 -> 3 (216 sims, ~3,5 jours) pour avoir les
    // resultats AVANT la reunion du jeudi 23. Completer a 5 apres si demande.
    // v8 — PLAN FACTORIEL COMPLET : un seul parametre entier (72 points).
    //  72 configurations x 5 replications = 360 simulations (coeur equilibre + balayage theta).
    //  NB : DUREE_SIMU = 14400 (4 h, consigne Julien) -> 360 sims longues ;
    //  au besoin, baisser repeat (5 -> 3) ou decouper le plan sur 2 screens.
    parameter "point (0-79)" var: point_etoile min: 0 max: 79 step: 1;   // v18-serveur : 72 reels + 8 sentinelles (theta 0.99)
}

// =====================================================================
//  EXPERIENCE GUI MINIMALE — pour observer sur PC (peu d'agents).
//  La theorie et la construction BEN des agents restent COMPLETES.
//  log_minimal.csv est ecrit toutes les 10 cycles.
// =====================================================================
experiment Demo_minimal type: gui {
    parameter "Scenario"                     var: scenario among: ["nasse", "defile"];
    parameter "Mode (0=base article, 1=PFE)" var: mode_id min: 0 max: 1 step: 1;
    parameter "Nb manifestants (reduit)"     var: nb_manifestants init: 40 min: 10 max: 200;
    parameter "Nb policiers (reduit)"        var: nb_policiers    init: 8  min: 2  max: 40;
    parameter "Contagion emotionnelle"       var: avec_contagion_emotionnelle;
    parameter "Objets destructibles"         var: avec_objets;
    parameter "THETA moyen (agressivite police)" var: THETA_MEAN init: 0.5 min: 0.0 max: 1.0 step: 0.05;
    parameter "Ecrire log_minimal.csv (10 cycles)" var: LOG_MINIMAL_ON init: true;
    output {
        display "Manifestation" type: 2d {
            graphics "fond" { draw zone_route color: #lightgray border: #darkgray; }
            species mur                aspect: base;
            species objet_destructible aspect: base;
            species manifestant        aspect: base;
            species policier           aspect: base;
            species equipe             aspect: base transparency: 0.7;
            species unite_arrestation  aspect: base;
        }
        display "Etats des manifestants" type: 2d {
            chart "Manifestants par etat" type: series background: #white {
                data "Pacifiques"       value: manifestant count (each.etat_label = "pacifique") color: #black;
                data "Violents"         value: nb_violents             color: #red;
                data "Retraite (verts)" value: nb_retraite             color: #green;
                data "Arrestations"     value: nb_arrestations         color: #orange;
                data "Arrest. passives" value: nb_arrestations_passives color: #magenta;
                data "Objets detruits"  value: nb_objets_detruits      color: #purple;
            }
        }
        display "Appreciation L et peur" type: 2d {
            chart "L (police) et peur dans la foule" type: series background: #white {
                data "L moyen" value: empty(manifestant) ? 0.0 : mean(manifestant collect each.Lt_police) color: #blue;
                data "L min"   value: empty(manifestant) ? 0.0 : min(manifestant collect each.Lt_police)  color: #red;
                data "nb peur" value: manifestant count (each.em_peur_active) color: #orange;
            }
        }
        monitor "Cycle"               value: cycle;
        monitor "Violents"            value: nb_violents;
        monitor "Retraite (verts)"    value: nb_retraite;
        monitor "Arrestations"        value: nb_arrestations;
        monitor "  dont passives"     value: nb_arrestations_passives;
        monitor "Objets detruits"     value: nb_objets_detruits;
        monitor "Policiers agressifs" value: policier count (each.alpha_courant >= each.theta_p);
    }
}

// =====================================================================
//  v12 — DEUX EXPERIENCES GUI JUMELLES pour la validation finale.
//  GUI_Base : police mecanique de l'article (mode_id = 0).
//  GUI_PFE  : police emotionnelle du PFE     (mode_id = 1).
//  Chacune ecrit un CSV DETAILLE toutes les 10 cycles
//  (log_detail_base.csv / log_detail_PFE.csv) : moyennes ET max de
//  toutes les variables internes -> reperer ce qui explose.
// =====================================================================
experiment GUI_Base type: gui {
    parameter "Mode (0=base)"       var: mode_id init: 0 min: 0 max: 1;
    parameter "Scenario"            var: scenario among: ["nasse", "defile"];
    parameter "Nb manifestants"     var: nb_manifestants init: 200 min: 10 max: 400;
    parameter "Nb policiers"        var: nb_policiers    init: 20  min: 2  max: 60;
    parameter "Contagion"           var: avec_contagion_emotionnelle init: true;
    parameter "Objets"              var: avec_objets init: true;
    parameter "Log CSV (10 cycles)" var: LOG_MINIMAL_ON init: true;
    output {
        display "Manifestation" type: 2d {
            graphics "fond" { draw zone_route color: #lightgray border: #darkgray; }
            species mur aspect: base;   species objet_destructible aspect: base;
            species manifestant aspect: base; species policier aspect: base;
            species equipe aspect: base transparency: 0.7; species unite_arrestation aspect: base;
        }
        display "Etats" type: 2d {
            chart "Manifestants par etat (BASE)" type: series background: #white {
                data "Pacifiques"  value: manifestant count (each.etat_label = "pacifique") color: #black;
                data "Violents"    value: nb_violents     color: #red;
                data "Retraite"    value: nb_retraite     color: #green;
                data "Arrestations" value: nb_arrestations color: #orange;
            }
        }
        display "Emotions (diagnostic fuite)" type: 2d {
            chart "EmN / peur / tristesse (moyennes)" type: series background: #white {
                data "EmN moy"       value: empty(manifestant) ? 0.0 : mean(manifestant collect ((each.int_peur + each.int_tristesse) / 2.0)) color: #red;
                data "peur moy"      value: empty(manifestant) ? 0.0 : mean(manifestant collect each.int_peur)      color: #orange;
                data "tristesse moy" value: empty(manifestant) ? 0.0 : mean(manifestant collect each.int_tristesse) color: #blue;
                data "seuil Tr"      value: Tr color: #black;
                data "nb EmN>Tr (/10)" value: float(manifestant count (((each.int_peur + each.int_tristesse) / 2.0) > Tr)) / 10.0 color: #green;
            }
        }
        monitor "Cycle"         value: cycle;
        monitor "Violents"      value: nb_violents;
        monitor "Retraite"      value: nb_retraite;
        monitor "Arrestations"  value: nb_arrestations;
    }
}

experiment GUI_PFE type: gui {
    parameter "Mode (1=PFE)"        var: mode_id init: 1 min: 0 max: 1;
    parameter "Scenario"            var: scenario among: ["nasse", "defile"];
    parameter "Nb manifestants"     var: nb_manifestants init: 200 min: 10 max: 400;
    parameter "Nb policiers"        var: nb_policiers    init: 20  min: 2  max: 60;
    parameter "THETA moyen"         var: THETA_MEAN init: 0.5 min: 0.0 max: 1.0 step: 0.05;
    parameter "K_PRESSION (stress foule)" var: K_PRESSION min: 0.0 max: 0.01 step: 0.0005;
    parameter "Contagion"           var: avec_contagion_emotionnelle init: true;
    parameter "Objets"              var: avec_objets init: true;
    parameter "Log CSV (10 cycles)" var: LOG_MINIMAL_ON init: true;
    output {
        display "Manifestation" type: 2d {
            graphics "fond" { draw zone_route color: #lightgray border: #darkgray; }
            species mur aspect: base;   species objet_destructible aspect: base;
            species manifestant aspect: base; species policier aspect: base;
            species equipe aspect: base transparency: 0.7; species unite_arrestation aspect: base;
        }
        display "Etats" type: 2d {
            chart "Manifestants par etat (PFE)" type: series background: #white {
                data "Pacifiques"   value: manifestant count (each.etat_label = "pacifique") color: #black;
                data "Violents"     value: nb_violents     color: #red;
                data "Retraite"     value: nb_retraite     color: #green;
                data "Arrestations" value: nb_arrestations color: #orange;
                data "Arrest. indues" value: nb_arrestations_passives color: #magenta;
            }
        }
        display "Emotions (diagnostic fuite)" type: 2d {
            chart "EmN / peur / tristesse (moyennes)" type: series background: #white {
                data "EmN moy"       value: empty(manifestant) ? 0.0 : mean(manifestant collect ((each.int_peur + each.int_tristesse) / 2.0)) color: #red;
                data "peur moy"      value: empty(manifestant) ? 0.0 : mean(manifestant collect each.int_peur)      color: #orange;
                data "tristesse moy" value: empty(manifestant) ? 0.0 : mean(manifestant collect each.int_tristesse) color: #blue;
                data "seuil Tr"      value: Tr color: #black;
                data "nb EmN>Tr (/10)" value: float(manifestant count (((each.int_peur + each.int_tristesse) / 2.0) > Tr)) / 10.0 color: #green;
            }
        }
        display "Police (diagnostic indues)" type: 2d {
            chart "sigma / gamma / alpha / theta" type: series background: #white {
                data "alpha moy"  value: empty(policier) ? 0.0 : mean(policier collect each.alpha_courant) color: #red;
                data "alpha max"  value: empty(policier) ? 0.0 : max(policier collect each.alpha_courant)  color: #darkred;
                data "theta moy"  value: empty(policier) ? 0.0 : mean(policier collect each.theta_p)       color: #black;
                data "sigma moy"  value: empty(policier) ? 0.0 : mean(policier collect each.sigma)         color: #orange;
                data "gamma moy"  value: empty(policier) ? 0.0 : mean(policier collect each.gamma)         color: #purple;
                data "nb agressifs" value: float(policier count (each.alpha_courant >= each.theta_p))      color: #magenta;
            }
        }
        monitor "Cycle"            value: cycle;
        monitor "Violents"         value: nb_violents;
        monitor "Retraite"         value: nb_retraite;
        monitor "Arrestations"     value: nb_arrestations;
        monitor "Arrest. INDUES"   value: nb_arrestations_passives;
        monitor "Policiers agressifs" value: policier count (each.alpha_courant >= each.theta_p);
    }
}

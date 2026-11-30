/**
* Name:        VEP_parametres
* Projet:      VEP-Police_BEN-Active
* Auteur:      Ayoub Laouad (PFE 2026) -- GREYC / LITIS
* Description: Point unique de declaration des parametres, des predicats BDI,
*              des emotions BEN et des compteurs globaux.
*
*              AUCUNE espece n'est declaree ici : ce fichier est la racine de
*              la chaine d'import et peut etre lu seul.
*
* Reference:   Rosenberger J., Sabouret N., Saunier J. (2025)
*              "Simulation multi-agents de l'emergence de violence dans les
*              manifestations", JFSMA 2025.
*/

model VEP_parametres

global torus: false {

    // =================================================================
    //  0. SENTINELLES -- protection contre la perte de la derniere vague
    // =================================================================
    //  GAMA lance les simulations par paquets de `parallel:` et ferme la
    //  machine virtuelle avant que le DERNIER paquet n'ait ecrit ses lignes.
    //  Mesure sur la campagne du 6 aout : 21 simulations perdues sur 288
    //  (7 %), toutes sur les deux dernieres cellules du plan -- et le
    //  rattrapage lui-meme a reperdu 11 de ses 24 lignes.
    //
    //  Parade : le plan comporte une dimension `id_sentinelle`, declaree EN
    //  PREMIER dans chaque experience batch. GAMA fait varier le premier
    //  parametre le PLUS LENTEMENT (verifie sur la campagne du 6 aout : le
    //  scenario, declare en 3e position, a produit ses 144 simulations nasse
    //  avant la premiere simulation defile). Toutes les simulations
    //  `id_sentinelle = 1` s'executent donc EN DERNIER.
    //
    //  Une sentinelle ne dure que 10 cycles et n'ecrit RIEN. C'est elle qui
    //  se fait couper a la fermeture, pas une vraie simulation.
    //  Cout : quelques secondes pour la campagne entiere.
    int  id_sentinelle <- 0;
    bool SENTINELLE    <- (id_sentinelle = 1);

    // =================================================================
    //  0 bis. UNITE DE TEMPS
    // =================================================================
    //  1 cycle = 1 seconde. Les campagnes de l'article durent 4 h
    //  (until: cycle*step > 4*3600 dans simulation_kettling_*.gaml,
    //  meme si le texte de l'article annonce 3 h).
    float step       <- 1.0;
    //  4 h = valeur du CODE de l'article. Les sentinelles sont ecourtees a
    //  10 cycles : elles ne servent qu'a occuper la derniere vague.
    int   DUREE_SIMU <- SENTINELLE ? 10 : 14400;

    // =================================================================
    //  1. PILOTAGE DES CAMPAGNES
    // =================================================================
    //  TOUS les facteurs experimentaux sont pilotes par des ENTIERS. Le
    //  moteur batch de GAMA explore de facon fiable les entiers (via
    //  min/max/step ou among:) mais se comporte mal avec les chaines et
    //  les booleens. Les valeurs "metier" (chaine, booleen, flottant non
    //  regulier) en sont derivees par de simples expressions ternaires,
    //  evaluees a la creation de la simulation, donc APRES l'injection
    //  des parametres par le batch.
    //
    //  Consequence pratique : pour ajouter un facteur a une campagne, on
    //  ajoute une ligne `parameter ... var: id_xxx` dans le fichier
    //  simulations/EXP_batch_*.gaml -- jamais ici.

    int id_campagne <- 0;    // 0 manuel | 1 figure3 | 2 sensibilite | 3 theta
                             // 4 rattrapage (fichier de sortie SEPARE)
    int point_exp   <- 0;    // libre : sert a etiqueter les lignes de resultat

    //  Numero du test du protocole de validation (docs/06_protocole_validation.md).
    //  Il est repris dans le nom du journal, ce qui evite que deux essais du
    //  meme scenario s'ecrasent l'un l'autre.
    int id_test <- 0;

    //  En interface, la simulation se met en PAUSE d'elle-meme a DUREE_SIMU
    //  cycles : plus besoin de surveiller le compteur. Toujours false en batch.
    bool PAUSE_FIN <- false;

    string nom_campagne <- (id_campagne = 1) ? "figure3"
                           : ((id_campagne = 2) ? "sensibilite"
                              : ((id_campagne = 3) ? "theta"
                                 : ((id_campagne = 4) ? "rattrapage" : "manuel")));

    // =================================================================
    //  2. FACTEURS EXPERIMENTAUX
    // =================================================================
    int id_scenario  <- 0;   // 0 = nasse (kettling) | 1 = defile (path)
    int id_contagion <- 1;   // 0 = contagion desactivee | 1 = activee
    int id_objets    <- 1;   // 0 = sans mobilier urbain | 1 = avec
    int mode_police  <- 1;   // 0 = BASE (Rosenberger) | 1 = BEN (contribution PFE)
    int nb_policiers <- 10;  // ARTICLE : 10 a 56 pour 200 manifestants
    int nb_manifestants <- 200;

    string scenario <- (id_scenario = 0) ? "nasse" : "defile";
    bool   avec_contagion_emotionnelle <- (id_contagion = 1);
    bool   avec_objets                 <- (id_objets = 1);
    bool   MODE_BEN                    <- (mode_police = 1);

    // =================================================================
    //  3. DRAPEAUX DE FIDELITE / CORRECTIFS
    // =================================================================
    //  Chacun de ces drapeaux isole UN mecanisme identifie comme decisif
    //  lors de l'audit code-a-code entre VEP_2025 (Rosenberger) et la
    //  version PFE v19. Ils permettent de reproduire l'article, la version
    //  v19, ou la version corrigee, dans une meme campagne.
    //  Voir docs/03_ecarts_et_correctifs.md.

    //  (C1) Semantique de la contagion emotionnelle.
    //       L'article ECRIT : "une emotion ressentie par un agent peut venir
    //                          de plusieurs sources et se voit affecter une
    //                          intensite egale a l'intensite MAXIMALE venant
    //                          de ces sources" -> aucune attenuation.
    //       L'article CODE  : accumulation ADDITIVE attenuee (sature la foule).
    //       La v19 PFE      : max ATTENUE -> la peur meurt avant le 1er voisin.
    //       id_beta : 0 -> 0,0 (v19)   1 -> 0,5 (intermediaire)   2 -> 1,0 (texte)
    int   id_beta <- 2;
    float CONTAGION_BETA <- (id_beta = 0) ? 0.0 : ((id_beta = 1) ? 0.5 : 1.0);
    //       Attenuation propre a la tristesse / colere : permet d'amortir la
    //       propagation des emotions liees a l'arrestation sans toucher a la
    //       peur (Hatfield et al. : la peur est l'affect le plus contagieux).
    //       DEFAUT = 1 (0,5). Avec beta = 1 et l'operateur `max`, la tristesse
    //       (intensite 1,0) devient un ETAT ABSORBANT dans une foule connexe :
    //       un agent decroit de 1,0 a 0,75 puis relit un voisin encore a 1,0
    //       (activation melangee) et remonte a 1,0 -- la decroissance ne gagne
    //       jamais. Observe en simulation : EmN passe de 0,19 a 0,55 en moins
    //       de 70 cycles apres la premiere arrestation et 130 agents sur 200
    //       restent en fuite definitivement.
    //       A beta_t = 0,5 le gain de relais vaut ~0,75 : le voisin d'une cible
    //       recoit une tristesse de 0,75, donc EmN = 0,625 < Tr = 0,7. Seul
    //       l'agent REELLEMENT vise fuit ; les temoins voient leur appreciation
    //       s'eroder sans paniquer. C'est la semantique voulue par l'article.
    int   id_beta_tristesse <- 1;
    float CONTAGION_BETA_TRISTESSE <- (id_beta_tristesse = 0) ? 0.0
                                      : ((id_beta_tristesse = 1) ? 0.5 : 1.0);

    //  (C2) Detection de la violence par la police.
    //       ARTICLE : par l'ACTE. breakable_item.receive_injuries diffuse
    //                 "X est violent" a tous les policiers ET manifestants
    //                 a moins de 7 m de la CIBLE FRAPPEE, et la memoire
    //                 tactique est purgee a chaque cycle.
    //       v19     : par l'ETAT (each.etat_label = "violent") -> la police
    //                 traque une intention, jamais un acte.
    int   id_detection <- 1;
    bool  DETECTION_PAR_ACTE <- (id_detection = 1);
    float PORTEE_SIGNALEMENT <- 7.0;

    //  (C3) Perimetre emotionnel d'une arrestation.
    //       ARTICLE : tout manifestant dans le CONE (90 deg, 7 m) de l'unite
    //                 se croit vise -> peur confirmee + colere.
    //       v19     : seule la cible reelle.
    int   id_perimetre <- 1;
    bool  PERIMETRE_CONE_ACTIF   <- (id_perimetre = 1);
    float PERIMETRE_ARRESTATION  <- 7.0;
    float ANGLE_CONE_ARRESTATION <- 90.0;

    //  (C4) Garde-fous de poursuite policiere (valeurs de l'article).
    float DIST_ABANDON_POSITION <- 20.0;  // ARTICLE P_dmax_my_position_team
    float DIST_PERTE_CIBLE      <- 7.0;   // ARTICLE arrest_team.update_lose_target
    bool  SAISIE_PHYSIQUE       <- false; // v19 ; hors article
    int   DUREE_MAX_UNITE       <- 300;   // garde-fou anti-zombie (secours)

    //  (C5) Verrou anti-oscillation. Hors article : 0 = fidele.
    int   COOLDOWN_TRANSITION <- 0;

    // =================================================================
    //  4. CONSTANTES DU MODELE MANIFESTANT (article Sec. 3.2 et 4.1)
    // =================================================================
    float Tv        <- 1.0;      // seuil d'inhibition, identique pour tous
    float Tr        <- 0.7;      // resistance a fuir
    float K_EPSTEIN <- 2.3;      // Epstein 2002 -- P = 1 - exp(-2,3 C/A)

    //  Vitesse d'erosion de l'appreciation sociale L.
    //  ARTICLE TEXTE : 8,5e-4 (L -> -1 en 1 h 30 sous deux emotions negatives max)
    //  ARTICLE CODE  : 1,7e-3 dans les 10 fichiers d'experience -> c'est
    //                  cette valeur qui a produit la Figure 3.
    //  id_kL : 0 -> 8,5e-4 (texte de l'article) | 1 -> 1,7e-3 (code de l'article)
    //
    //  DEFAUT = 1. C'est la valeur presente dans les DIX fichiers d'experience
    //  du depot de reference, donc celle qui a produit la Figure 3. Le texte
    //  annonce 8,5e-4, mais ce reglage divise par deux la vitesse d'erosion :
    //  a 14 400 cycles f(L) vaut alors 0,58 au lieu de 0,51, soit 40 % d'agents
    //  eligibles a la violence au lieu de 50 %. Comprimer ainsi la plage
    //  dynamique ecrase mecaniquement TOUS les contrastes de l'experience
    //  (avec / sans contagion, avec / sans objets, nasse / defile) : les
    //  conditions finissent par se ressembler parce qu'aucune ne produit assez
    //  de violence pour se distinguer. On garde 8,5e-4 comme facteur de
    //  sensibilite, pas comme reglage de reference.
    int   id_kL    <- 1;
    float K_LIKING <- (id_kL = 0) ? 8.5e-4 : 1.7e-3;

    float MAX_INFLUENCE_L <- 0.5;   // f(L) = 1 - 0,5|L| si L < 0
    float RATIO_VIOLENT_VERS_NEUTRE <- 0.5;   // ARTICLE threshold_ratio_violence_to_neutral

    float VISION            <- 7.0;    // distance de perception (article)
    float DIST_INTRUSION    <- 1.2;    // proxemie intime, Hall 1971
    float RATIO_INFERIORITE <- 3.0;    // ARTICLE : 3 policiers par manifestant (Nassauer)
    float RAYON_ENCERCLEMENT <- 7.0;   // ARTICLE : is_surrounded sur view_dist
    bool  ENCERCLEMENT_INCLUT_MURS <- false;  // ARTICLE (code) : policiers seulement

    float DECAY_EMOTION <- 0.25;   // une emotion vit ~4 s (article)
    float INTENSITE_PEUR      <- 0.5;   // add_uncertainty("safe", 0.5)
    float INTENSITE_TRISTESSE <- 1.0;   // belief de force 1,0
    float INTENSITE_COLERE    <- 1.0;   // colere = reproche + tristesse (article Sec. 3.2)
    float SEUIL_CONTAGION     <- 0.25;  // emotional_contagion_threshold

    float ENERGIE_MAX        <- 300.0;  // 5 min de fuite (article)
    float COUT_ENERGIE_COUP  <- 1.0;    // ARTICLE energy_attack_consumption
    float COUT_ENERGIE_FUITE <- 0.0;    // ARTICLE : declare mais JAMAIS applique
    int   DELAI_RETRAITE_TENTEE <- 300; // B_retraiteTentee, duree de vie 5 min

    //  ARTICLE : rioter.attack_dist = 5,0 m -- un manifestant violent peut
    //  frapper de loin (jet de projectile). MAIS, dans le code de reference,
    //  le plan d'attaque AVANCE vers la cible a chaque cycle et ne teste la
    //  portee qu'ensuite : l'agresseur finit donc au contact.
    //  Sans cela on observe un violent immobile a 5 m et un objet qui se
    //  detruit sans agresseur visible a cote -- exactement le symptome releve
    //  en simulation.
    float DIST_HIT       <- 5.0;   // portee de frappe
    //  Distance a laquelle l'agresseur cesse d'avancer. Elle DIFFERE selon la
    //  cible, et c'est important :
    //   - contre un OBJET, on va au contact (1 m) : c'est ce qu'on voit a l'ecran,
    //     et il n'y a aucun risque a s'en approcher ;
    //   - contre un POLICIER, on s'arrete a portee de frappe (5 m). Un manifestant
    //     ne se jette pas dans les bras du cordon : il lance des projectiles a
    //     distance. Mesure a l'appui : avec un arret a 1 m, le violent se collait
    //     au policier et l'unite d'arrestation le cueillait en 5 secondes, d'ou
    //     150 a 210 arrestations par simulation contre 0 a 45 dans l'article.
    float DIST_APPROCHE_OBJET    <- 1.0;
    float DIST_APPROCHE_POLICIER <- 5.0;
    //  ARTICLE : une seule vitesse desiree pour TOUS les agents,
    //  `P_v0_mean = 1,3 m/s` (Moussaid et al.), aussi bien pour les
    //  manifestants (`rioter.speed`) que pour les policiers
    //  (`basic_pedestrian.v0`). Cette EGALITE des vitesses est un mecanisme a
    //  part entiere : un manifestant qui fuit ne peut PAS etre rattrape en
    //  terrain libre, et l'unite d'arrestation se dissout des qu'elle le perd
    //  a 7 m. Seuls les agents qui restent sur place -- ceux qui frappent --
    //  ou qui sont accules contre un mur sont effectivement interpelles.
    //  Mesure a l'appui : avec une poursuite a 2,0 contre une fuite a 1,7, la
    //  cible etait toujours rattrapee et on projetait 124 a 176 arrestations
    //  par simulation contre 19 a 47 dans l'article.
    float VITESSE_MARCHE_M  <- 0.7;   // allure de deambulation dans la foule
    float VITESSE_CHARGE_M  <- 1.3;   // ARTICLE : v0
    float VITESSE_FUITE_M   <- 1.3;   // ARTICLE : v0

    //  ------------------------------------------------------------------
    //  Deplacement -- deux regimes de flocage
    //  ------------------------------------------------------------------
    //  id_boids = 1 (DEFAUT) : regle du modele de reference
    //     (base_pedestrian.influence_boid). L'agent ne considere QUE son
    //     voisin LE PLUS PROCHE. Sous la distance de separation celui-ci le
    //     repousse fortement ; au-dela il l'attire et l'aligne tres
    //     faiblement (ratio_efficiency = 1/100 dans le code de reference).
    //     L'agent conserve donc l'essentiel de son cap d'un cycle sur
    //     l'autre : c'est cette INERTIE qui empeche la foule de s'agglutiner.
    //
    //  id_boids = 0 : trois regles classiques sur TOUS les voisins.
    //     Plus proche de Reynolds, mais l'imitation collective produit une
    //     derive de groupe : observe en simulation, les 200 manifestants se
    //     rassemblent en un bloc unique dans le quart du couloir et le second
    //     cordon ne voit plus personne.
    int   id_boids      <- 1;
    bool  BOIDS_ARTICLE <- (id_boids = 1);

    float BOID_SEPARATION <- 0.5;   // ARTICLE P_flocking_dist_repulsion
    //  Regime "article"
    float P_INERTIE           <- 1.0;    // conservation du cap
    float P_REPULSION_PROCHE  <- 4.0;    // ARTICLE ratio_efficiency = 10
    float P_IMITATION_PROCHE  <- 0.05;   // ARTICLE ratio_efficiency = 1/100
    float P_ATTRACTION_PROCHE <- 0.05;   // idem
    float P_BRUIT             <- 0.15;   // agitation residuelle
    float RATIO_CHARISME_MAX  <- 5.0;    // borne de other_charisma / charisma
    //  Regime "trois regles"
    float BOID_COHESION   <- 1.5;
    float BOID_IMITATION  <- 3.5;
    float P_SEPARATION <- 3.0;
    float P_COHESION   <- 0.05;
    float P_IMITATION  <- 1.2;
    //  Communs
    float P_MUR        <- 4.0;
    float P_MARCHE     <- 2.0;
    //  Marges de repulsion des facades. VALEURS CRITIQUES : si la zone de
    //  repulsion recouvre la ligne de police, elle cree un "sanctuaire" ou la
    //  foule longe une frontiere invisible hors de portee d'incursion (1,2 m)
    //  -- l'evenement declencheur de peur ne se produit alors jamais et le
    //  moteur emotionnel reste eteint. C'est le piege qui avait tue le
    //  scenario du defile dans la version precedente.
    //    defile : cordons a y = 8,6 et 27,4  -> repulsion a partir de 9,2 / 26,8
    //    nasse  : cordons a x = 3 et L - 3   -> repulsion a partir de 2,6
    float MARGE_MUR_Y       <- 1.2;
    float MARGE_MUR_X_NASSE <- 2.6;

    // =================================================================
    //  5. CONSTANTES POLICE -- SOCLE COMMUN (article Sec. 3.3)
    // =================================================================
    float DIST_ARREST        <- 0.5;   // ARTICLE P_arrest_dist
    int   RESIST_ARRESTATION <- 15;    // 5 s x 3 policiers
    int   N_MIN_UNITE        <- 3;     // ARTICLE P_team_n_members_per_arrest_team
    float DELAI_ENGAGEMENT   <- 1.0;
    float VITESSE_MARCHE_P   <- 1.0;
    float VITESSE_CHARGE_P   <- 1.3;   // ARTICLE : v0, identique aux manifestants

    // =================================================================
    //  6. CONSTANTES POLICE BEN -- CONTRIBUTION PFE
    // =================================================================
    //  Stress   : sigma(t+1) = clip(sigma + K_SIGMA*V + K_PRESSION*P - R_SIGMA*sigma)
    //  Colere   : gamma(t+1) = clip(gamma + K_GAMMA*A - R_GAMMA*gamma)
    //  Agressivite (General Aggression Model, Anderson 2002) :
    //             alpha = W_SIGMA*sigma + W_GAMMA*gamma + W_C*(1 - conscienciosite)
    //  Seuil individuel : theta_p ~ N(THETA_MEAN, 0,15)
    //  RECALIBRAGE 1.2.0 -- mesure sur 4 100 cycles reels : avec les gains
    //  precedents, sigma plafonnait a 0,22 (defile) et 0,09 (nasse), donc
    //  alpha a 0,17 contre un seuil moyen theta_p de 0,40 : le derapage ne se
    //  declenchait presque jamais (1 arrestation indue en 4 100 cycles).
    //  Deux causes : la foule bien repartie ne presse que faiblement le cordon
    //  (P ~ 2-3 manifestants a moins de 2 m), et le terme V etait alimente par
    //  la liste de signalements, purgee a chaque cycle, donc quasiment toujours
    //  vide. Les gains sont releves et V est desormais lu sur la PERCEPTION.
    float K_SIGMA       <- 0.01;    // par manifestant violent PERCU
    float K_PRESSION    <- 0.0025;  // par manifestant au contact du cordon (Feld 1970)
    float DIST_PRESSION <- 2.0;
    float K_GAMMA       <- 0.005;   // par collegue en difficulte
    float R_SIGMA       <- 0.015;
    float R_GAMMA       <- 0.015;
    float W_SIGMA       <- 0.4;
    float W_GAMMA       <- 0.4;
    float W_C           <- 0.2;
    //  id_theta : 0 -> 0,35 | 1 -> 0,45 | 2 -> 0,50 | 3 -> 0,55 | 4 -> 0,65
    int   id_theta   <- 2;
    float THETA_MEAN <- (id_theta = 0) ? 0.35 : ((id_theta = 1) ? 0.45
                        : ((id_theta = 2) ? 0.50 : ((id_theta = 3) ? 0.55 : 0.65)));
    float THETA_ECART   <- 0.15;
    float FACTEUR_DECHARGE <- 0.5;  // sigma, gamma divises par 2 apres intervention
    float SEUIL_EMOTION_BEN_POL <- 0.5;

    //  Couche tactique (declenchement d'un ordre d'intervention)
    int    N_SEUIL_OBJETS   <- 2;      // condition A : vandalisation (Nassauer 2019)
    float  D_CONTACT        <- 0.5;    // condition B : atteinte a un policier
    float  RHO_SEUIL        <- 0.05;   // condition C : masse critique de violents
    float  SEUIL_HAUT       <- 0.05;   // hysteresis : entree en intervention
    float  SEUIL_BAS        <- 0.02;   // hysteresis : sortie d'intervention
    int    DELAI_HIERARCHIQUE <- 30;
    int    COOLDOWN_ORDRE     <- 50;
    int    COOLDOWN_DERAPAGE  <- 300;  // un derapage est exceptionnel (~1 / 5 min / equipe)
    //  Au-dela, l'unite serait de toute facon dissoute par la laisse de 20 m
    //  (DIST_ABANDON_POSITION) : inutile de la creer.
    float  PORTEE_ENGAGEMENT  <- 25.0;
    //  Garde-fou : un policier qui n'est rattache a aucune unite redevient
    //  dispatchable au bout de ce delai, meme s'il n'a pas rejoint sa ligne.
    int    DELAI_REPRISE      <- 200;

    // =================================================================
    //  7. EXTENSION PFE : DESESCALADE ET EMOTIONS POSITIVES
    // =================================================================
    //  L'article note (Sec. 3.2) : "Aucun evenement ne declenche d'emotion
    //  positive, ce qui pourrait faire l'objet d'une etude ulterieure."
    //  On ouvre cette voie : un policier peu agressif (alpha < theta_p) qui
    //  SE DESENGAGE volontairement (recul, dissolution d'unite sans
    //  arrestation) genere un SOULAGEMENT chez les temoins -> EmP > 0 ->
    //  L remonte (terme (EmP - EmN) de l'equation de Rosenberger).
    //
    //  Hypothese testable : la relation entre THETA_MEAN et la violence
    //  devient NON MONOTONE -- une police trop dure declenche l'escalade,
    //  une police trop molle perd le controle.
    int   id_desescalade   <- 0;
    bool  AVEC_DESESCALADE <- (id_desescalade = 1);
    //  RECALIBRAGE 1.3.0 : a 0,5, le soulagement DEPASSAIT la detresse moyenne
    //  (EmN ~ 0,25). Le terme (EmP - EmN) de l'equation de L devenait positif en
    //  permanence, l'appreciation remontait vers +0,38 et la violence tombait a
    //  ZERO : la desescalade agissait comme un interrupteur, pas comme un levier,
    //  et l'hypothese H3 devenait triviale. A 0,15, elle ralentit l'erosion de L
    //  d'environ 60 % sans jamais l'inverser.
    float INTENSITE_SOULAGEMENT <- 0.15;
    float PORTEE_DESESCALADE    <- 7.0;
    float SEUIL_ALPHA_DESESCALADE <- 0.5;  // fraction de theta_p sous laquelle on se desengage

    // =================================================================
    //  8. OBJETS DESTRUCTIBLES
    // =================================================================
    int  RESISTANCE_OBJET <- 180;   // ~1 min pour 3 violents (article)
    int  DELAI_RESPAWN    <- 300;   // 5 min (article)
    int  NB_OBJETS        <- 5;     // ARTICLE : 5 positions fixes par scenario

    // =================================================================
    //  9. GEOMETRIE (article Sec. 4.1)
    // =================================================================
    //  Nasse  : route principale 50 m x 20 m, fermee aux deux extremites
    //           par des cordons humains. Batiments 8 m de chaque cote.
    //  Defile : route principale 50 m x 20 m, TORIQUE en X, plus trois
    //           routes laterales de 10 m de large tenues par la police.
    float LARGEUR_ROUTE   <- 20.0;   // largeur navigable, identique aux 2 scenarios
    float EPAISSEUR_MUR   <- 8.0;
    float LONGUEUR_NASSE  <- 50.0;
    float LONGUEUR_DEFILE <- 50.0;
    float LARGEUR_LATERALE <- 10.0;  // routes secondaires du defile
    int   NB_ROUTES_LATERALES <- 3;

    //  Repere de travail : X = axe long de la rue, Y = largeur.
    //  monde_l  = etendue en X ; monde_h = etendue en Y.
    float monde_l <- (scenario = "nasse") ? LONGUEUR_NASSE : LONGUEUR_DEFILE;
    float monde_h <- LARGEUR_ROUTE + 2.0 * EPAISSEUR_MUR;   // 20 + 16 = 36
    float y_route_min <- EPAISSEUR_MUR;                     // 8
    float y_route_max <- EPAISSEUR_MUR + LARGEUR_ROUTE;     // 28

    //  NB : utilise comme forme du monde, `rectangle(l, h)` definit les bornes
    //  [0, l] x [0, h]. Ne pas y ajouter `at_location`, qui decalerait le repere.
    geometry shape      <- rectangle(monde_l, monde_h);
    geometry zone_route <- rectangle(monde_l, LARGEUR_ROUTE)
                             at_location {monde_l / 2.0, monde_h / 2.0, 0.0};
    geometry free_space <- copy(shape);

    // =================================================================
    //  10. PREDICATS BDI
    // =================================================================
    //  --- Manifestant : etats (mutuellement exclusifs) ---
    predicate b_etat_pacifique <- new_predicate("etat_pacifique");
    predicate b_etat_violent   <- new_predicate("etat_violent");
    predicate b_etat_retraite  <- new_predicate("etat_retraite");

    //  --- Manifestant : desirs ---
    predicate des_marcher  <- new_predicate("marcher_paisiblement");
    predicate des_attaquer <- new_predicate("attaquer_cible");
    predicate des_fuir     <- new_predicate("fuir_danger");

    //  --- Manifestant : croyances d'evenement (Tableau 1 de l'article) ---
    predicate b_intrusion         <- new_predicate("incursion_spatiale");
    predicate b_inferiorite       <- new_predicate("inferiorite_numerique");
    predicate b_encercle          <- new_predicate("encerclement");
    predicate b_se_sentir_arrete  <- new_predicate("se_sentir_arrete");
    predicate b_etre_arrete       <- new_predicate("etre_arrete");
    predicate b_arrestation_proche <- new_predicate("arrestation_autour");
    predicate b_arrestation_injuste <- new_predicate("arrestation_injuste");
    predicate b_retraite_tentee   <- new_predicate("retraite_tentee");
    predicate b_desescalade       <- new_predicate("desescalade_percue");

    //  --- Policier : desirs ---
    predicate des_tenir_pos   <- new_predicate("tenir_formation");
    predicate des_proteger    <- new_predicate("proteger_secteur");
    predicate des_revenir_pos <- new_predicate("revenir_a_position");
    predicate des_se_replier  <- new_predicate("se_replier");

    //  --- Policier : croyances ---
    predicate b_violent_percu       <- new_predicate("violent_dans_secteur");
    predicate b_en_arrestation      <- new_predicate("affecte_a_arrestation");
    predicate b_blesse              <- new_predicate("blesse_par_manifestant");
    predicate b_collegue_difficulte <- new_predicate("collegue_en_difficulte");
    predicate b_etat_attente        <- new_predicate("policier_attente");
    predicate b_etat_intervention   <- new_predicate("policier_intervention");

    // =================================================================
    //  11. EMOTIONS BEN
    // =================================================================
    emotion em_peur          <- new_emotion("peur");
    emotion em_peur_conf     <- new_emotion("peur_confirmee");
    emotion em_tristesse     <- new_emotion("tristesse");
    emotion em_colere        <- new_emotion("colere");
    emotion em_soulagement   <- new_emotion("soulagement");
    emotion em_stress_pol    <- new_emotion("stress_policier");
    emotion em_colere_pol    <- new_emotion("colere_policier");

    // =================================================================
    //  12. COMPTEURS GLOBAUX
    // =================================================================
    int nb_violents            <- 0;
    int nb_retraite            <- 0;
    int nb_arrestations        <- 0;
    int nb_arrestations_indues <- 0;
    int nb_objets_detruits     <- 0;
    int nb_coups_portes        <- 0;
    int nb_desengagements      <- 0;
    int nb_violents_cumul      <- 0;   // nb d'agents devenus violents au moins une fois
    int cycles_violence_cumul  <- 0;   // somme sur le temps du nb de violents

    int cycles_condition_A <- 0;
    int cycles_condition_B <- 0;
    int cycles_condition_C <- 0;

    float ratio_max_violents      <- 0.0;
    float ratio_max_retraite      <- 0.0;
    int   max_policiers_agressifs <- 0;

    bool resultats_sauves <- false;
    bool LOG_DETAILLE     <- false;
}

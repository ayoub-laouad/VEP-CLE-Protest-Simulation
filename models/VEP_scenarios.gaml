/**
* Name:        VEP_scenarios
* Projet:      VEP-Police_BEN-Active
* Description: Construction des deux configurations de manifestation et
*              ordonnancement asynchrone des agents.
*
* GEOMETRIE (article Sec. 4.1) :
*   "L'environnement du scenario de la nasse comporte une route principale
*    de 50 metres sur 20 metres a laquelle s'ajoute trois routes laterales
*    de 10 metres de large pour le scenario du defile. Les policiers sont
*    repartis equitablement pour bloquer les extremites dans le premier
*    scenario et uniquement les routes secondaires dans le second.
*    L'environnement est torique pour le scenario du defile."
*
* Repere commun : X = axe long de la rue (50 m), Y = largeur (20 m de
* chaussee entre deux bandes de facades de 8 m). Monde : 50 x 36.
*
*   y = 36 ---------------------------------------------- 
*         |                 facades  (8 m)               |
*   y = 28 ============ chaussee 20 m ===================
*         |                                              |
*   y =  8 ============================================== 
*         |                 facades  (8 m)               |
*   y =  0 ----------------------------------------------
*        x=0                                          x=50
*
* NASSE  : boite fermee. Facades haut/bas + murs aux deux extremites
*          (comme kettling.gaml, ou le couloir est ferme par des `wall`).
*          Deux cordons de police se tiennent JUSTE DEVANT ces murs, au
*          contact du bord de la foule (l'incursion a 1,2 m est donc
*          atteignable des l'initialisation).
* DEFILE : chaussee ouverte et torique en X. Les bandes de facades sont
*          decoupees par trois routes laterales de 10 m dont l'embouchure
*          est tenue par une equipe de police, moitie en haut, moitie en bas.
*/

model VEP_scenarios

import "VEP_environnement.gaml"
import "VEP_foule.gaml"
import "VEP_police.gaml"


global {

    //  Positions fixes du mobilier urbain, renseignees a la construction.
    list<point> positions_objets <- [];

    // =================================================================
    //  Point d'entree
    // =================================================================
    action construire_monde {
        if scenario = "nasse" { do construire_nasse; } else { do construire_defile; }
        do recalculer_espace_libre;
        do rattacher_policiers;
        do creer_objets;
    }

    action creer_mur (geometry g) {
        create mur with: [shape :: g];
    }

    action recalculer_espace_libre {
        geometry tmp <- copy(shape);
        loop m over: list<mur>(mur) { tmp <- tmp - m.shape; }
        free_space <- tmp;
    }

    action rattacher_policiers {
        ask policier {
            if equipe_affiliee != nil {
                ask equipe_affiliee { membres <- membres + [myself]; }
            }
        }
    }

    action creer_objets {
        if avec_objets and not empty(positions_objets) {
            loop i from: 0 to: length(positions_objets) - 1 {
                create objet_destructible with: [
                    location      :: positions_objets[i],
                    respawn_actif :: true
                ];
            }
        }
    }

    // =================================================================
    //  NASSE (kettling)
    // =================================================================
    action construire_nasse {
        float ep_bout <- 2.0;   // epaisseur des murs de fermeture

        // ---- Facades haut et bas -------------------------------------
        do creer_mur(rectangle(monde_l, EPAISSEUR_MUR)
                     at_location {monde_l / 2.0, EPAISSEUR_MUR / 2.0, 0.0});
        do creer_mur(rectangle(monde_l, EPAISSEUR_MUR)
                     at_location {monde_l / 2.0, monde_h - EPAISSEUR_MUR / 2.0, 0.0});

        // ---- Murs de fermeture aux deux extremites --------------------
        do creer_mur(rectangle(ep_bout, LARGEUR_ROUTE)
                     at_location {ep_bout / 2.0, monde_h / 2.0, 0.0});
        do creer_mur(rectangle(ep_bout, LARGEUR_ROUTE)
                     at_location {monde_l - ep_bout / 2.0, monde_h / 2.0, 0.0});

        // ---- Deux equipes : ouest et est ------------------------------
        create equipe with: [formation_type :: "cordon_ouest", indice_equipe :: 0,
                             centre_secteur :: {3.0, monde_h / 2.0, 0.0}];
        create equipe with: [formation_type :: "cordon_est",   indice_equipe :: 1,
                             centre_secteur :: {monde_l - 3.0, monde_h / 2.0, 0.0}];

        list<equipe> eqs <- list<equipe>(equipe);

        loop i from: 0 to: length(eqs) - 1 {
            equipe eq <- eqs[i];
            //  Repartition EXACTE : le reste de la division est distribue sur
            //  les premieres equipes, sinon `nb_policiers div nb_equipes`
            //  perdait jusqu'a deux hommes (18 au lieu de 20 en defile).
            int par_eq <- (nb_policiers div length(eqs))
                          + ((i < (nb_policiers mod length(eqs))) ? 1 : 0);
            par_eq <- max([1, par_eq]);
            float x_cordon <- (i = 0) ? 3.0 : (monde_l - 3.0);
            float cap      <- (i = 0) ? 0.0 : 180.0;
            loop j from: 0 to: par_eq - 1 {
                float frac <- (float(j) + 0.5) / float(par_eq);
                point pos <- {x_cordon, y_route_min + frac * LARGEUR_ROUTE, 0.0};
                create policier with: [
                    equipe_affiliee   :: eq,
                    location          :: pos,
                    position_assignee :: pos,
                    position_origine  :: pos,
                    heading           :: cap
                ];
            }
        }

        // ---- Manifestants : toute la longueur, a 1 m des cordons ------
        create manifestant number: nb_manifestants {
            location <- {rnd(4.0, monde_l - 4.0),
                         rnd(y_route_min + 0.5, y_route_max - 0.5), 0.0};
            heading  <- rnd(360.0);
        }

        // ---- Mobilier : AU MILIEU du couloir, loin des cordons --------
        //  C'est le placement du modele de reference. Il est essentiel :
        //  en nasse, la vandalisation se produit hors de vue des cordons,
        //  ce qui laisse les comportements violents s'accumuler.
        positions_objets <- [
            {monde_l * 0.30, y_route_min + LARGEUR_ROUTE * 0.30, 0.0},
            {monde_l * 0.40, y_route_min + LARGEUR_ROUTE * 0.70, 0.0},
            {monde_l * 0.50, y_route_min + LARGEUR_ROUTE * 0.50, 0.0},
            {monde_l * 0.60, y_route_min + LARGEUR_ROUTE * 0.25, 0.0},
            {monde_l * 0.70, y_route_min + LARGEUR_ROUTE * 0.75, 0.0}
        ];
    }

    // =================================================================
    //  DEFILE (path)
    // =================================================================
    action construire_defile {
        float demi <- LARGEUR_LATERALE / 2.0;
        list<float> xc <- [monde_l / 6.0, monde_l / 2.0, 5.0 * monde_l / 6.0];

        // ---- Facades decoupees par les trois routes laterales ---------
        list<float> bornes <- [0.0];
        loop c over: xc { bornes <- bornes + (c - demi) + (c + demi); }
        bornes <- bornes + monde_l;
        int k <- 0;
        loop while: k < length(bornes) - 1 {
            float x0 <- bornes[k];
            float x1 <- bornes[k + 1];
            if (x1 - x0) > 0.1 {
                do creer_mur(rectangle(x1 - x0, EPAISSEUR_MUR)
                             at_location {(x0 + x1) / 2.0, EPAISSEUR_MUR / 2.0, 0.0});
                do creer_mur(rectangle(x1 - x0, EPAISSEUR_MUR)
                             at_location {(x0 + x1) / 2.0, monde_h - EPAISSEUR_MUR / 2.0, 0.0});
            }
            k <- k + 2;   // les segments impairs sont les embouchures
        }

        // ---- Une equipe par route laterale ----------------------------
        loop i from: 0 to: NB_ROUTES_LATERALES - 1 {
            create equipe with: [formation_type :: "barrage_lateral",
                                 indice_equipe  :: i,
                                 centre_secteur :: {xc[i], monde_h / 2.0, 0.0}];
        }
        list<equipe> eqs <- list<equipe>(equipe);

        loop i from: 0 to: length(eqs) - 1 {
            equipe eq <- eqs[i];
            //  Repartition EXACTE (cf. remarque dans construire_nasse).
            int par_eq <- (nb_policiers div length(eqs))
                          + ((i < (nb_policiers mod length(eqs))) ? 1 : 0);
            par_eq <- max([2, par_eq]);
            float centre <- xc[i];
            loop j from: 0 to: par_eq - 1 {
                float frac <- (float(j div 2) + 0.5) / float(max([1, par_eq div 2]));
                float x <- centre - demi + frac * LARGEUR_LATERALE;
                //  Les policiers bloquent l'embouchure : ils se tiennent au
                //  bord de la chaussee, donc au contact du defile qui passe.
                float y <- (j mod 2 = 0) ? (y_route_min + 0.6) : (y_route_max - 0.6);
                point pos <- {x, y, 0.0};
                create policier with: [
                    equipe_affiliee   :: eq,
                    location          :: pos,
                    position_assignee :: pos,
                    position_origine  :: pos,
                    heading           :: ((j mod 2 = 0) ? 90.0 : 270.0)
                ];
            }
        }

        // ---- Manifestants repartis sur toute la chaussee ---------------
        create manifestant number: nb_manifestants {
            location <- {rnd(0.5, monde_l - 0.5),
                         rnd(y_route_min + 0.5, y_route_max - 0.5), 0.0};
            heading  <- gauss(0.0, 30.0);
        }

        // ---- Mobilier reparti dans la chaussee -------------------------
        //  ARTICLE (path.gaml) : les cinq pieces sont placees a des abscisses
        //  DIFFERENTES de celles des routes laterales, et au quart ou aux trois
        //  quarts de la largeur de la chaussee -- donc au milieu de la route,
        //  pas devant les cordons.
        //  Les placer face aux embouchures (version 1.0) mettait un policier a
        //  portee immediate de tout casseur : les violents attaquaient la police
        //  plutot que le mobilier, et se faisaient interpeller aussitot.
        //  Embouchures : [3,3 ; 13,3], [20 ; 30], [36,7 ; 46,7]. Les cinq pieces
        //  sont placees dans les intervalles LIBRES entre elles.
        positions_objets <- [
            {monde_l * 0.03, y_route_min + LARGEUR_ROUTE * 0.25, 0.0},
            {monde_l * 0.33, y_route_min + LARGEUR_ROUTE * 0.75, 0.0},
            {monde_l * 0.36, y_route_min + LARGEUR_ROUTE * 0.30, 0.0},
            {monde_l * 0.66, y_route_min + LARGEUR_ROUTE * 0.70, 0.0},
            {monde_l * 0.96, y_route_min + LARGEUR_ROUTE * 0.40, 0.0}
        ];
    }
}


// =====================================================================
//  ORDONNANCEUR
// =====================================================================
//  ARTICLE (Sec. 4.1) : "l'execution est realisee de maniere asynchrone et
//  l'ordre d'execution des agents est melange a chaque etape".
//
//  Les quatre especes de simulation sont declarees `schedules: []`, donc
//  jamais activees par le monde. C'est cette espece qui fixe l'ordre :
//  manifestants et policiers melanges, puis les equipes (couche tactique),
//  puis les unites d'arrestation.
//
//  Sans ce mecanisme, GAMA active les especes dans leur ordre de
//  declaration : les equipes decideraient AVANT que les manifestants
//  n'aient joue leur cycle, ce qui introduit un biais systematique.
// =====================================================================
species ordonnanceur schedules: shuffle(manifestant + policier) + equipe + unite_arrestation;

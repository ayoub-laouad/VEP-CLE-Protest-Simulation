/**
* Name:        VEP_environnement
* Projet:      VEP-Police_BEN-Active
* Description: Entites inanimees : murs / facades et mobilier urbain
*              destructible.
*
* Choix de conception : contrairement au modele de reference, l'objet
* destructible ne connait NI les policiers NI les manifestants. C'est
* l'agresseur qui appelle `recevoir_coup` et qui diffuse le signalement
* de violence (cf. VEP_foule.gaml, action diffuser_signalement). Cela
* supprime la dependance circulaire items <-> police du projet VEP_2025
* tout en conservant exactement la meme semantique.
*/

model VEP_environnement

import "VEP_parametres.gaml"


// =====================================================================
//  MUR -- facade de batiment. Obstacle purement statique.
// =====================================================================
species mur schedules: [] {
    bool est_facade <- true;

    aspect base {
        draw shape color: rgb(120, 120, 125) border: rgb(60, 60, 65);
    }
}


// =====================================================================
//  OBJET DESTRUCTIBLE -- mobilier urbain (abribus, poubelle, panneau).
//
//  ARTICLE : resistance calibree pour qu'un objet soit detruit en
//  ~1 minute par trois manifestants violents (3 x 60 = 180), et
//  reapparaisse au bout de 5 minutes.
// =====================================================================
//  NB : cette espece est ordonnancee normalement par GAMA (elle porte le
//  reflexe de reapparition). Seules les especes reprises par l'ordonnanceur
//  de VEP_scenarios.gaml sont declarees `schedules: []`.
species objet_destructible {
    int  resistance     <- RESISTANCE_OBJET;
    int  resistance_max <- RESISTANCE_OBJET;
    bool detruit        <- false;
    int  timer_respawn  <- 0;
    bool respawn_actif  <- true;

    //  Appele par un manifestant violent au contact. L'appelant verifie
    //  `detruit` avant l'appel (cf. manifestant.frapper).
    action recevoir_coup (float degats) {
        if not detruit {
            resistance <- resistance - int(degats);
            if resistance <= 0 {
                detruit            <- true;
                timer_respawn      <- DELAI_RESPAWN;
                nb_objets_detruits <- nb_objets_detruits + 1;
            }
        }
    }

    reflex reapparaitre when: detruit and respawn_actif {
        timer_respawn <- timer_respawn - 1;
        if timer_respawn <= 0 {
            detruit    <- false;
            resistance <- resistance_max;
        }
    }

    aspect base {
        if not detruit {
            float t <- 0.4 + 0.8 * (float(resistance) / float(resistance_max));
            draw square(t) color: rgb(240, 200, 60) border: rgb(180, 130, 20);
        }
    }
}

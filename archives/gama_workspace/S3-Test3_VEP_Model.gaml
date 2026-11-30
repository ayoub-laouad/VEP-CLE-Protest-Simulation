/**
* Name: VEPEvolution
* Description: Modèle VEP multi-agents de l'émergence de violence dans les manifestations, Implémentation basée sur l'article d'Adrian Rensing (INSA Rouen, 2026).
* Auteur: Ayoub
* Concepts: Contagion émotionnelle inter/intra-espèce, topologies Nasse/Défilé, Boids, FSM.
*/

model VEPEvolution

global {
    // -----------------------------------------------------
    // VARIABLES GLOBALES (Paramètres)
    // -----------------------------------------------------
    string type_configuration <- "Défilé" among: ["Défilé", "Nasse"];
    float ratio_police_manifestants <- 0.1 min: 0.05 max: 0.3;
    int nb_manifestants <- 300;
    
    bool active_contagion <- true;
    bool active_evenements_policiers <- true;
    
    // -----------------------------------------------------
    // VARIABLES GLOBALES (Métriques)
    // -----------------------------------------------------
    int total_arrestations <- 0;
    int nb_actes_violents <- 0;
    float peur_moyenne_manifestants -> empty(manifestant) ? 0.0 : mean(manifestant collect each.peur);
    float colere_moyenne_manifestants -> empty(manifestant) ? 0.0 : mean(manifestant collect each.colere);
    
    geometry shape <- square(100.0);

    // -----------------------------------------------------
    // INITIALISATION
    // -----------------------------------------------------
    init {
        int nb_policiers <- int(nb_manifestants * ratio_police_manifestants);

        // --- GÉNÉRATION DE L'ENVIRONNEMENT (Slide 4) ---
        if (type_configuration = "Défilé") {
            // Création d'une rue (murs en haut et en bas)
            create mur number: 1 { shape <- rectangle(100, 20) at_location {50, 10}; }
            create mur number: 1 { shape <- rectangle(100, 20) at_location {50, 90}; }
            
            // Placement : Manifestants à gauche, Policiers au centre
            create manifestant number: nb_manifestants {
                location <- {rnd(5.0, 30.0), rnd(25.0, 75.0)};
                cible_deplacement <- {100.0, location.y}; // Avancent vers la droite
            }
            create policier number: nb_policiers {
                location <- {rnd(50.0, 60.0), rnd(25.0, 75.0)};
            }
        } else {
            // Création d'une nasse (espace fermé avec une petite ouverture)
            create mur number: 1 { shape <- rectangle(20, 100) at_location {10, 50}; }
            create mur number: 1 { shape <- rectangle(80, 20) at_location {60, 10}; }
            create mur number: 1 { shape <- rectangle(80, 20) at_location {60, 90}; }
            create mur number: 1 { shape <- rectangle(20, 30) at_location {90, 30}; } // Mur incomplet pour former la nasse
            
            // Placement : Manifestants au centre, Policiers encerclant la sortie
            create manifestant number: nb_manifestants {
                location <- {rnd(30.0, 70.0), rnd(30.0, 70.0)};
                cible_deplacement <- {90.0, 50.0}; // Tentent de sortir
            }
            create policier number: nb_policiers {
                location <- {rnd(75.0, 85.0), rnd(40.0, 60.0)};
            }
        }
        
        // Création de quelques objets destructibles
        create objet_destructible number: 10 {
            location <- any_location_in(shape - (mur as geometry));
        }
    }
}

// =========================================================================
// ESPÈCE : MANIFESTANT (Comportements de Foule et FSM)
// =========================================================================
species manifestant skills: [moving] control: fsm {
    // --- Attributs émotionnels ---
    float peur <- 0.0;
    float colere <- 0.0;
    float espoir <- 0.0;
    float tristesse <- 0.0;
    float joie <- 0.0;
    float ressentiment <- rnd(0.0, 0.3);
    
    // --- Paramètres de déplacement (Boids simplifié) ---
    point cible_deplacement;
    float distance_perception <- 10.0;
    float taux_transmission_emotions <- 0.1;

    // --- ACTIONS COMMUNES ---
    action contagion_emotionnelle {
        if (!active_contagion) { return; }
        
        // 1. CE Intra-espèce (Manifestant <-> Manifestant)
        list<manifestant> voisins <- manifestant at_distance distance_perception;
        if (!empty(voisins)) {
            peur <- peur + mean(voisins collect each.peur) * taux_transmission_emotions;
            colere <- colere + mean(voisins collect each.colere) * taux_transmission_emotions;
        }

        // 2. CE Inter-espèce (Policier -> Manifestant) - Matrice Slide 10
        list<policier> policiers_visibles <- policier at_distance distance_perception;
        loop p over: policiers_visibles {
            // Seuil de détection arbitraire de 5% (0.05) selon l'article
            if (p.colere >= 0.05) { peur <- peur + (p.colere * taux_transmission_emotions); }
            if (p.peur >= 0.05) { 
                espoir <- espoir + (p.peur * taux_transmission_emotions * 0.5); 
                colere <- colere + (p.peur * taux_transmission_emotions * 0.5); 
            }
            if (p.tristesse >= 0.05) { joie <- joie + (p.tristesse * taux_transmission_emotions); }
        }
        
        // Normalisation (max 1.0)
        peur <- min(1.0, peur); colere <- min(1.0, colere);
    }

    action mouvement_boids {
        // Répulsion des murs et des policiers, attraction vers la cible
        list<mur> murs_proches <- mur at_distance 5.0;
        if (!empty(murs_proches)) { 
            mur mur_proche <- closest_to(murs_proches, self);
            do move heading: (self towards mur_proche) + 180.0 speed: 1.5; 
        }
        else { do goto target: cible_deplacement speed: 1.0 + rnd(-0.2, 0.2); }
    }

    // --- ÉTATS (FSM) ---
    state pacifique initial: true {
        do contagion_emotionnelle;
        do mouvement_boids;
        
        // Transitions (Montée en tension)
        transition to: violent when: (colere + ressentiment > 0.8 and peur < 0.6);
        transition to: fuite when: (peur > 0.8);
    }

    state violent {
        do contagion_emotionnelle;
        nb_actes_violents <- nb_actes_violents + 1; // Tracking statistique
        
        // Cible les objets ou les policiers
        list<objet_destructible> cibles <- objet_destructible at_distance 5.0;
        if (!empty(cibles)) { ask first(cibles) { do die; } }
        else { do wander amplitude: 90.0 speed: 1.5; }
        
        // Transitions
        transition to: fuite when: (peur > 0.9);
        transition to: pacifique when: (colere < 0.4);
    }

    state fuite {
        do contagion_emotionnelle;
        // S'éloigne de la police
        policier p <- closest_to(policier, self);
        if (p != nil) { 
            do move heading: (self towards p) + 180.0 speed: 2.0; 
        }
        else { do wander speed: 1.5; }
        
        peur <- peur - 0.01; // La peur diminue avec le temps
        
        // Transition
        transition to: pacifique when: (peur < 0.3);
    }

    aspect base {
        rgb state_color <- (state = "pacifique") ? #green : ((state = "violent") ? #red : #yellow);
        draw circle(0.8) color: state_color border: #black;
    }
}

// =========================================================================
// ESPÈCE : POLICIER (Cognitif, BEN simplifié et FSM)
// =========================================================================
species policier skills: [moving] control: fsm {
    // --- Attributs émotionnels ---
    float peur <- 0.0;
    float colere <- 0.0;
    float espoir <- 0.0;
    float tristesse <- 0.0;
    
    // Seuils plus élevés que les manifestants (Slide 9)
    float seuil_receptivite <- rnd(0.2, 0.8); // Perspectives Slide 20
    float seuil_peur <- rnd(0.5, 0.9);
    float seuil_colere <- rnd(0.5, 0.9);
    
    float distance_perception <- 15.0;
    float taux_transmission <- 0.1;

    action evaluation_cognitive {
        if (!active_evenements_policiers) { return; }

        // --- 3 ÉVÉNEMENTS DÉCLENCHEURS (Slide 9) ---
        list<manifestant> m_proches <- manifestant at_distance distance_perception;
        list<policier> p_proches <- policier at_distance distance_perception;
        
        // 1. Incursion spatiale
        bool incursion <- !empty(m_proches) and (closest_to(m_proches, self) distance_to self < 3.0);
        
        // 2. Infériorité numérique
        bool inferiorite <- length(m_proches) > (length(p_proches) * 3);
        
        // 3. Encerclement (Simplifié : manifestants présents dans plusieurs directions)
        bool encerclement <- length(manifestant at_distance 5.0) >= 5;

        // Génération d'émotions internes suite aux événements
        if (incursion) { colere <- colere + 0.05; peur <- peur + 0.02; }
        if (inferiorite) { peur <- peur + 0.08; }
        if (encerclement) { peur <- peur + 0.1; colere <- colere + 0.05; }
    }

    action contagion_inter_espece {
        if (!active_contagion) { return; }
        
        // Matrice Inter-Espèce (Manifestant -> Policier)
        list<manifestant> manifs <- manifestant at_distance distance_perception;
        loop m over: manifs {
            // Seuil de réceptivité (Les policiers sont moins perméables aux émotions)
            if (m.colere >= seuil_receptivite) { peur <- peur + (m.colere * taux_transmission); }
            if (m.peur >= seuil_receptivite) { espoir <- espoir + (m.peur * taux_transmission); }
            // etc... selon la matrice
        }
        peur <- min(1.0, peur); colere <- min(1.0, colere);
    }

    // --- ÉTATS POLICIERS (Slide 16 & 21 : 4 états) ---
    state calm initial: true {
        do evaluation_cognitive;
        do contagion_inter_espece;
        
        // Garder la ligne
        do wander amplitude: 10.0 speed: 0.2;
        
        // Transition: Si les événements ou la contagion font monter les stats au dessus du seuil
        transition to: alert when: (peur > seuil_peur or colere > seuil_colere);
    }

    state alert {
        do evaluation_cognitive;
        do contagion_inter_espece;
        
        // Comportement: Se tourner vers les manifestants violents
        manifestant cible <- closest_to(manifestant where (each.state = "violent"), self);
        if (cible != nil) { do goto target: cible speed: 0.5; }
        
        // Transitions
        transition to: violent when: (colere > seuil_colere + 0.2);
        transition to: retreat when: (peur > seuil_peur + 0.2);
        transition to: calm when: (peur < seuil_peur and colere < seuil_colere);
    }

    state violent {
        // Représente le maintien de l'ordre actif / Arrestation
        do evaluation_cognitive;
        do contagion_inter_espece;
        
        list<manifestant> cibles <- manifestant at_distance 3.0 where (each.state = "violent");
        if (!empty(cibles)) {
            ask first(cibles) { do die; } // Arrestation
            total_arrestations <- total_arrestations + 1;
        } else {
            do wander speed: 1.0;
        }
        
        // Transitions
        transition to: retreat when: (peur > 0.95);
        transition to: alert when: (colere < seuil_colere);
    }

    state retreat {
        // Repli tactique dû à la peur (Contradiction ordre/émotion abordée en perspective)
        do evaluation_cognitive;
        do contagion_inter_espece;
        
        manifestant m <- closest_to(manifestant, self);
        if (m != nil) { 
            do move heading: (self towards m) + 180.0 speed: 1.5; 
        }
        
        peur <- peur - 0.05;
        
        // Transition
        transition to: alert when: (peur < seuil_peur);
    }

    aspect base {
        rgb state_color <- (state = "calm") ? #blue : ((state = "alert") ? #cyan : ((state = "violent") ? #magenta : #white));
        draw square(1.2) color: state_color border: #black;
        
        // Indicateur visuel d'émotion forte (Peur/Colère) : On dessine un anneau jaune
        if (peur > 0.5) { draw circle(1.5) color: #transparent border: rgb(255, 255, 0, 100); }
    }
}

// =========================================================================
// ESPÈCES ENVIRONNEMENTALES
// =========================================================================
species mur {
    aspect base { draw shape color: #black; }
}

species objet_destructible {
    aspect base { draw triangle(1.5) color: #orange; }
}

// =========================================================================
// EXPÉRIENCES (UI et Graphiques)
// =========================================================================
experiment Sim_VEP_Article type: gui {
    
    // Déclaration des paramètres d'interface liés aux variables globales
    parameter "Configuration spatiale" var: type_configuration category: "Environnement";
    parameter "Ratio Police/Manifestants" var: ratio_police_manifestants category: "Population";
    parameter "Nombre de manifestants" var: nb_manifestants category: "Population";
    parameter "Activer la Contagion Émotionnelle" var: active_contagion category: "Mécanismes";
    parameter "Activer les événements policiers" var: active_evenements_policiers category: "Mécanismes";

    output {
        display "Terrain de Manifestation" {
            species mur aspect: base;
            species objet_destructible aspect: base;
            species manifestant aspect: base;
            species policier aspect: base;
        }
        
        display "Métriques Statistiques" refresh: every(5 #cycles) {
            chart "Évolution de la Violence et Arrestations (Slide 17)" type: series size: {1, 0.5} position: {0, 0} {
                data "Actes Violents" value: nb_actes_violents color: #red;
                data "Arrestations" value: total_arrestations color: #blue;
            }
            
            chart "Dynamique Émotionnelle Globale" type: series size: {1, 0.5} position: {0, 0.5} {
                data "Peur Moy. (Manifestants)" value: peur_moyenne_manifestants color: #yellow;
                data "Colère Moy. (Manifestants)" value: colere_moyenne_manifestants color: #red;
            }
        }
    }
}
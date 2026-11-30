/**
* Name: VEP_Model
* Réimplémentation du modèle de Rosenberger
* Author: ayoub
*/

model VEP_Model

global {
    // Paramètres simulation
    int nb_protesters <- 50;
    int nb_officers <- 5;
    //string scenario <- "defile";
    string scenario <- "nasse";
    float step <- 1#s;
    float vision_dist <- 7.0;

    // Prédicats BDI manifestants
    predicate p_safe <- new_predicate("en_securite");
    predicate p_protest <- new_predicate("manifester");
    predicate p_flee <- new_predicate("fuir");
    predicate p_attack <- new_predicate("attaquer");

    // Émotions
    emotion e_peur <- new_emotion("peur");
    emotion e_colere <- new_emotion("colere");
    emotion e_tristesse <- new_emotion("tristesse");

    // Seuils
    float Tv <- 1.0;
    float Tr <- 0.7;
    float kL <- 8.5e-4;

    geometry shape <- rectangle(50, 50);

    init {
        // Objets destructibles
        create destructible_object number: 5 {
            location <- any_location_in(shape);
        }

        if scenario = "nasse" {
            // Policiers bloquent les deux extrémités
            create team number: 2 { }
            int idx <- 0;
            create officer number: nb_officers {
                my_team <- team[idx mod 2];
                if idx mod 2 = 0 {
                    location <- {rnd(2.0, 5.0), rnd(0.0, 20.0)};
                } else {
                    location <- {rnd(45.0, 50.0), rnd(0.0, 20.0)};
                }
                idx <- idx + 1;
            }
        } else {
            // Défilé : policiers sur les côtés
            create team number: 1 { }
            create officer number: nb_officers {
                my_team <- team[0];
                location <- {rnd(0.0, 50.0), rnd(0.0, 2.0) + (rnd(2) = 0 ? 0.0 : 18.0)};
            }
        }

        create protester number: nb_protesters {
            location <- {rnd(10.0, 40.0), rnd(3.0, 17.0)};
        }
    }

    reflex stop when: (length(protester) = 0) {
        do pause;
    }
}

// ─────────────────────────────────────────────
// OBJETS DESTRUCTIBLES
// ─────────────────────────────────────────────
species destructible_object {
    float resistance <- rnd(50.0, 100.0);
    bool destroyed <- false;
    int respawn_timer <- 0;

    reflex respawn when: destroyed {
        respawn_timer <- respawn_timer + 1;
        if respawn_timer >= 300 {
            destroyed <- false;
            resistance <- rnd(50.0, 100.0);
            respawn_timer <- 0;
            location <- any_location_in(shape);
        }
    }

    aspect base {
        if not destroyed {
            draw square(1.5) color: (resistance < 30) ? #orange : #yellow border: #black;
        }
    }
}

// ─────────────────────────────────────────────
// ÉQUIPE (agent non physique)
// ─────────────────────────────────────────────
species team {
    list<officer> members <- [];
    list<protester> targets_to_arrest <- [];

    reflex detect_violent {
        targets_to_arrest <- [];
        loop m over: members {
            loop p over: m.perceived_violent {
                if not (targets_to_arrest contains p) {
                    targets_to_arrest <- targets_to_arrest + [p];
                }
            }
        }
    }

    reflex create_arrest_units when: not empty(targets_to_arrest) and length(members) >= 3 {
        loop target over: targets_to_arrest {
            bool already_targeted <- false;
            ask arrest_unit {
                if self.target_protester = target { already_targeted <- true; }
            }
            if not already_targeted {
                list<officer> available <- members where (each.my_arrest_unit = nil);
                if length(available) >= 3 {
                    list<officer> assigned <- 3 among (available sort_by (each distance_to target.location));
                    create arrest_unit number: 1 {
                        target_protester <- target;
                        my_officers <- assigned;
                        ask assigned { my_arrest_unit <- myself; }
                    }
                }
            }
        }
    }
}

// ─────────────────────────────────────────────
// UNITÉ D'ARRESTATION (agent non physique)
// ─────────────────────────────────────────────
species arrest_unit {
    protester target_protester;
    list<officer> my_officers <- [];
    float arrest_progress <- 0.0;
    float arrest_init <- 15.0;

    reflex arrest when: target_protester != nil and not (target_protester.state = "arrested") {
        float dist <- location distance_to target_protester.location;
        if dist < 1.0 {
            arrest_progress <- arrest_progress + length(my_officers) * 0.5;
            ask target_protester {
                do add_belief(new_predicate("being_arrested"));
            }
        }
        if arrest_progress >= arrest_init {
            ask target_protester { do die; }
            ask my_officers { my_arrest_unit <- nil; }
            do die;
        }
    }

    reflex dissolve when: target_protester = nil or dead(target_protester) {
        ask my_officers { my_arrest_unit <- nil; }
        do die;
    }
}

// ─────────────────────────────────────────────
// POLICIER
// ─────────────────────────────────────────────
species officer skills: [moving] {
    team my_team;
    arrest_unit my_arrest_unit <- nil;
    list<protester> perceived_violent <- [];
    point formation_position;

    init {
        formation_position <- location;
        if my_team != nil {
            my_team.members <- my_team.members + [self];
        }
    }

    reflex perceive {
        perceived_violent <- protester at_distance vision_dist
            where (each.state = "violent");
    }

    reflex follow_arrest when: my_arrest_unit != nil {
        do goto target: my_arrest_unit.target_protester speed: 1.5;
    }

    reflex return_to_formation when: my_arrest_unit = nil {
        do goto target: formation_position speed: 1.0;
    }

    aspect base {
        draw circle(0.8) color: #blue border: #black;
        draw circle(vision_dist) color: #blue border: #black wireframe: true;
    }
}

// ─────────────────────────────────────────────
// MANIFESTANT — Cœur du modèle VEP
// ─────────────────────────────────────────────
species protester skills: [moving] control: simple_bdi {
    // État : "pacifique" | "violent" | "retraite" | "arrested"
    string state <- "pacifique";

    // Attributs Epstein + BEN
    float grievance <- rnd(0.0, 1.0);      // G : rancœur vs gouvernement
    float risk_aversion <- rnd(0.0, 1.0);  // R : aversion au risque
    float neurotism <- rnd(0.0, 1.0);      // N : neuroticisme OCEAN

    // Appréciation sociale envers les policiers
    float liking_police <- 0.0;

    // Probabilité d'arrestation (ratio policiers/manifestants violents)
    float arrest_probability <- 0.0;

    // Énergie pour fuir (5 minutes = 300 cycles)
    float energy <- 300.0;

    // Contagion émotionnelle
    bool use_social_architecture <- true;
    bool use_emotions_architecture <- true;
    bool use_personality <- true;
    float openness <- gauss(0.5, 0.12);
    float conscientiousness <- gauss(0.5, 0.12);
    float agreeableness <- gauss(0.5, 0.12);
    float extroversion <- gauss(0.5, 0.12);

    // Perceptions courantes
    list<officer> nearby_officers <- [];
    list<protester> nearby_protesters <- [];
    destructible_object nearest_object <- nil;

    init {
        do add_desire(p_protest, 1.0);
    }
    
    
    // ── ASPECT VISUEL ──
    aspect base {
    	rgb c <- nil;
    	if state = "violent" { c <- #red; } else { c <- state = "retraite" ? #green : #black; }
        draw triangle(1.0) color: c border: #white;
        if state = "retraite" {
            draw circle(vision_dist) color: #green wireframe: true border: #green;
        }
    }

    // ── RÈGLES D'INFÉRENCE ──
    rule belief: new_predicate("feu_percu")
        new_desire: p_flee strength: 3.0
        remove_desire: p_protest;

    // ── PERCEPTIONS ──
    perceive target: officer in: vision_dist {
        // Incursion spatiale < 1.2m → peur
        if (self distance_to myself) < 1.2 {
            ask myself {
                if not has_emotion(e_peur) { do add_emotion(e_peur); }
                do update_liking_police(-0.1);
            }
        }
        ask myself { nearby_officers <- nearby_officers + [self]; }
        //ask myself { nearby_officers <- list<officer>(nearby_officers + [self]); }
    }

    perceive target: protester in: vision_dist {
        // Contagion émotionnelle
        emotional_contagion emotion_detected: e_peur;
        emotional_contagion emotion_detected: e_colere;
        ask myself { nearby_protesters <- nearby_protesters + [self]; }
    }

    perceive target: destructible_object in: vision_dist {
    	destructible_object obj <- self; 
        ask myself {
            if state = "violent" and not obj.destroyed {
                nearest_object <- obj;
            }
        }
    }

    // ── ACTION : calcul probabilité arrestation ──
	reflex compute_arrest_prob {
	    list<protester> valid_protesters <- nearby_protesters where (each != nil and not dead(each));
	    list<officer> valid_officers <- nearby_officers where (each != nil and not dead(each));
	    int nb_violent_around <- length(valid_protesters where (each.state = "violent")) + 1;
	    int nb_police_around <- length(valid_officers);
	    arrest_probability <- nb_violent_around > 0
	        ? min(1.0, nb_police_around / (nb_violent_around * 3.0))
	        : 0.0;
	}

    // ── TRANSITIONS D'ÉTAT (Algorithme 1) ──
    reflex state_transitions {
        float f_liking <- 1.0 - 0.5 * abs(liking_police) * (liking_police < 0 ? 1.0 : 0.0);
        float negative_emotion_intensity <- emotion_intensity();
        bool retreat_attempted <- has_belief(new_predicate("retraite_tentee"));

        if state = "pacifique" {
            // → violent si ressentiment > risque ET énergie > 0
            if (grievance - risk_aversion * arrest_probability) >
               (Tv * f_liking) and energy > 0 {
                state <- "violent";
                do add_desire(p_attack, 4.0);
                do remove_desire(p_protest);
            }
            // → retraite si émotions négatives trop fortes
            else if negative_emotion_intensity > Tr and not retreat_attempted {
                state <- "retraite";
                do add_desire(p_flee, 3.0);
                do remove_desire(p_protest);
            }
        }
        else if state = "violent" {
            // → retraite si émotions trop fortes
            if negative_emotion_intensity > Tr and not retreat_attempted {
                state <- "retraite";
                do remove_desire(p_attack);
                do add_desire(p_flee, 3.0);
            }
            // → pacifique si arrestation d'un autre vu + situation trop risquée
            else if has_belief(new_predicate("arrestation_autre")) and
                    (grievance - risk_aversion * arrest_probability) < 0.5 * Tv * f_liking {
                state <- "pacifique";
                do remove_desire(p_attack);
                do add_desire(p_protest, 1.0);
            }
        }
        else if state = "retraite" {
            bool encircled <- length(nearby_officers) >= 3;
            // → violent si encerclé ET ressentiment suffisant
            if (grievance - risk_aversion * arrest_probability * (encircled ? 1.5 : 1.0))
               > Tv {
                state <- "violent";
                do remove_desire(p_flee);
                do add_desire(p_attack, 4.0);
            }
            // → pacifique si émotions se calment
            else if negative_emotion_intensity <= Tr {
                state <- "pacifique";
                do remove_desire(p_flee);
                do add_desire(p_protest, 1.0);
            }
        }
        // Reset perceptions
        nearby_officers <- [];
        nearby_protesters <- [];
    }

    // ── ACTION : mise à jour appréciation police ──
    action update_liking_police(float delta) {
        liking_police <- liking_police + kL * (1.0 - neurotism) * delta *
                         (1.0 - abs(liking_police));
        liking_police <- max(-1.0, min(1.0, liking_police));
    }

    // ── FONCTION : intensité émotions négatives ──
    float emotion_intensity {
        float intensity <- 0.0;
        if has_emotion(e_peur) { intensity <- max(intensity, 0.8); }
        if has_emotion(e_colere) { intensity <- max(intensity, 0.7); }
        if has_emotion(e_tristesse) { intensity <- max(intensity, 0.6); }
        return intensity;
    }

    // ── PLANS BDI ──
    plan do_protest intention: p_protest priority: 1 {
	    list<protester> valid_protesters <- nearby_protesters where (each != nil and not dead(each));
	    point center <- not empty(valid_protesters) ? mean(valid_protesters collect each.location) : nil;
	    if center != nil {
	        float cohesion_x <- (center.x - location.x) * 0.01;
	        float cohesion_y <- (center.y - location.y) * 0.01;
	        do move heading: (atan2(cohesion_y, cohesion_x)) speed: 0.5;
	    } else {
	        do wander speed: 0.5;
	    }
	}

    plan do_flee intention: p_flee priority: 3 {
	    energy <- energy - 1.0;
	    if energy <= 0 {
	        do add_belief(new_predicate("retraite_tentee"));
	        state <- "pacifique";
	        do remove_desire(p_flee);
	        do add_desire(p_protest, 1.0);
	    }
	    // Filtrer les agents valides avant collect
	    list<officer> valid_officers <- nearby_officers where (each != nil and not dead(each));
	    if not empty(valid_officers) {
	        point center_police <- mean(valid_officers collect each.location);
	        float dx <- location.x - center_police.x;
	        float dy <- location.y - center_police.y;
	        do move heading: atan2(dy, dx) speed: 1.5;
	    } else {
	        do wander speed: 1.0;
	    }
	}

    plan do_attack intention: p_attack priority: 2 {
        if nearest_object != nil and not nearest_object.destroyed {
            // Attaquer l'objet le plus proche
            do goto target: nearest_object speed: 1.0;
            if location distance_to nearest_object < 1.0 {
                nearest_object.resistance <- nearest_object.resistance - 1.0;
                if nearest_object.resistance <= 0 {
                    nearest_object.destroyed <- true;
                    nearest_object <- nil;
                }
            }
        } else {
            // Attaquer le policier le plus proche
            officer target_officer <- officer closest_to self;
            if target_officer != nil {
                do goto target: target_officer speed: 1.0;
                if location distance_to target_officer < 0.5 {
                    if not has_emotion(e_colere) { do add_emotion(e_colere); }
                }
            } else {
                do wander speed: 0.5;
            }
        }
    }
}

// ─────────────────────────────────────────────
// EXPÉRIENCE
// ─────────────────────────────────────────────
experiment VEP_Simulation type: gui {
    parameter "Scénario" var: scenario among: ["defile", "nasse"];
    parameter "Nb manifestants" var: nb_protesters min: 50 max: 200;
    parameter "Nb policiers" var: nb_officers min: 10 max: 40;

    output {
        display main_view type: 2d {
            species destructible_object aspect: base;
            species officer aspect: base;
            species protester aspect: base;
        }

        display stats type: 2d {
            chart "États des manifestants" type: series {
                data "Pacifiques" value: length(protester where (each.state = "pacifique"))
                    color: #black;
                data "Violents"   value: length(protester where (each.state = "violent"))
                    color: #red;
                data "En retraite" value: length(protester where (each.state = "retraite"))
                    color: #green;
            }
        }
    }
}


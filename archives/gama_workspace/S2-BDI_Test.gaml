/**
* Name: TestBEN
* première prise en main sur model BDI, avec l'exemple de Fire Escape
* Author: ayoub
*/

model FireEsc_BDI

global {
    init {
        create smoke_source with: [location:: {20, 50}];
        create exit_point with: [location:: {90, 50}];
        create person number: 5;
    }
}

species smoke_source { aspect default { draw circle(5) color: #gray; } }
species exit_point { aspect default { draw square(4) color: #green; } }

species person control: simple_bdi skills: [moving] {
    
    // --- 1. ÉTATS MENTAUX ---
    predicate p_smoke <- new_predicate("smoke");
    predicate p_flee  <- new_predicate("flee");
    predicate p_safe  <- new_predicate("stay_safe");
    
    init {
        // Désir initial : rester en sécurité
        do add_desire(p_safe);
    }

    // --- 2. PERCEPTION ---
    perceive target: smoke_source in: 15 {
        // On crée une croyance à partir de ce qu'on voit
        focus id: "smoke" strength: 1.0;
    }

    // --- 3. RÈGLE D'INFÉRENCE ---
    // Si l'agent croit qu'il y a de la fumée, il adopte le désir de fuir
    rule belief: p_smoke new_desire: p_flee strength: 4; //chercher comment le mettre avec priority 
    //rule belief: p_smoke remove_desire: p_safe;

    // --- 4. PLANS (INTENTIONS) ---
	plan escape intention: p_flee {
	    // On définit une cible locale (le premier agent exit_point trouvé)
	    exit_point target_exit <- any(exit_point); 
	
	    if (target_exit != nil) {
	        do goto target: target_exit speed: 0.2;
	        
	        if (self distance_to target_exit = 0) { 
	            do die; 
	        }
	    }
	}

    // Plan par défaut
    plan wander_around intention: p_safe finished_when: has_desire(p_flee) {
        do wander speed: 0.5;
        if (has_desire(p_flee)) { 
            do remove_intention(p_safe);
        }
    }

    aspect default {
        rgb agent_color <- has_desire(p_flee) ? #red : #blue;
        draw circle(2) color: agent_color;
    }
}

experiment Demo type: gui {
    output {
        display map {
            species smoke_source;
            species exit_point;
            species person;
        }
    }
}
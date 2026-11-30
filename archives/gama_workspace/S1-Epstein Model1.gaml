/**
* Name: EpsteinModel1
* Description: Civil Violence Model I (Generalized Rebellion Against Central Authority)
*/

model EpsteinModel1

global {
    // Paramètres initiaux
    float initial_agent_density <- 0.7;
    float initial_cop_density <- 0.04;
    
    // Paramètres manipulables
    float legitimacy <- 0.90 min: 0.0 max: 1.0;
    float threshold <- 0.1;
    float k <- 2.3;
    
    int max_jail_term <- 15;
    int agent_vision <- 2;
    int cop_vision <- 2;

    init {
        // Initialisation propre de la liste des cellules
        list<cell> free_cells <- list(cell);
        
        int nb_agents <- int(length(cell) * initial_agent_density);
        int nb_cops <- int(length(cell) * initial_cop_density);
        
        create citizen number: nb_agents {
            cell my_cell <- one_of(free_cells);
            location <- my_cell.location;
            remove my_cell from: free_cells;
        }
        
        create cop number: nb_cops {
            cell my_cell <- one_of(free_cells);
            location <- my_cell.location;
            remove my_cell from: free_cells;
        }
    }
}

// Définition de la grille spatiale
grid cell width: 40 height: 40 neighbors: 4 {
    rgb color <- #khaki; 
}

species citizen {
    float hardship <- rnd(0.0, 1.0);
    float risk_aversion <- rnd(0.0, 1.0);
    
    bool is_active <- false;
    int jail_term <- 0;
    
    aspect base {
        if (jail_term <= 0) {
            rgb agent_color <- is_active ? #red : #blue;
            draw circle(0.8) color: agent_color;
        }
    }
    
    aspect grievance_view {
        if (jail_term <= 0) {
            float G <- hardship * (1.0 - legitimacy);
            rgb g_color <- blend(#darkred, #white, G);
            draw square(0.8) color: g_color; 
        }
    }
    
    reflex spend_time_in_jail when: jail_term > 0 {
        jail_term <- jail_term - 1;
        if (jail_term = 0) {
            is_active <- false;
        }
    }

    reflex act when: jail_term <= 0 {
        // Règle M (Mouvement sécurisé)
        list<cell> empty_cells <- (cell at_distance agent_vision) where (empty(citizen inside each) and empty(cop inside each));
        if (!empty(empty_cells)) {
            location <- one_of(empty_cells).location;
        }

        // Règle A (Décision)
        float G <- hardship * (1.0 - legitimacy);

        list<citizen> visible_citizens <- (citizen at_distance agent_vision) where (each.jail_term <= 0);
        list<cop> visible_cops <- cop at_distance agent_vision;

        int C <- length(visible_cops);
        int A <- 1 + length(visible_citizens where each.is_active);

        // FORÇAGE EN FLOAT : Empêche la division entière de renvoyer 0
        float P <- 1.0 - exp(-k * (C / float(A)));
        float N <- risk_aversion * P;

        is_active <- (G - N) > threshold;
    }
}

species cop {
    aspect base {
        draw square(1.0) color: #black;
    }
    
    reflex act {
        // Règle M (Mouvement)
        list<cell> empty_cells <- (cell at_distance cop_vision) where (empty(citizen inside each) and empty(cop inside each));
        if (!empty(empty_cells)) {
            location <- one_of(empty_cells).location;
        }

        // Règle C (Arrestation)
        list<citizen> visible_actives <- (citizen at_distance cop_vision) where (each.is_active and each.jail_term <= 0);

        if (!empty(visible_actives)) {
            // Utilisation de one_of au lieu de any pour la compatibilité GAML
            citizen target <- one_of(visible_actives);
            target.jail_term <- rnd(1, max_jail_term); // rnd(1, ...) garantit au moins 1 tour de prison
            target.is_active <- false;
        }
    }
}

experiment Civil_Violence_GUI type: gui {
    parameter "Légitimité de l'État (L)" var: legitimacy min: 0.0 max: 1.0 step: 0.01 category: "Société";
    parameter "Peine de prison max (J_max)" var: max_jail_term min: 1 max: 50 category: "Autorité";
    parameter "Vision des citoyens (v)" var: agent_vision min: 1 max: 10 category: "Société";
    parameter "Vision des policiers (v*)" var: cop_vision min: 1 max: 10 category: "Autorité";
    parameter "Seuil de rébellion (T)" var: threshold min: 0.0 max: 1.0 step: 0.05 category: "Société";

    output {
        display "Écran de Gauche : Action Publique" {
            grid cell border: #darkgray;
            species citizen aspect: base;
            species cop aspect: base;
        }

        display "Écran de Droite : Grief Privé" type: 2d {
            grid cell border: #darkgray;
            species citizen aspect: grievance_view;
            species cop aspect: base;
        }

        display "Dynamique des Rébellions" type: 2d {
            chart "Actifs vs Prisonniers" type: series background: #white {
                data "Rebelles actifs" value: citizen count (each.is_active and each.jail_term <= 0) color: #red marker: false style: line;
                data "Agents en prison" value: citizen count (each.jail_term > 0) color: #black marker: false style: line;
            }
        }
    }
}
/**
* Name: NewModel
* Based on the internal empty template. 
* Author: ayoub
* Tags: 
*/


model Epstein_M1

global {
    int nb_agent_init <- 200;
    int nb_cop_init <- 20;
    float L <- 0.5;
    float k <- 2.3;
    float T <- 0.1;
    float vision <- 5.0;

    init {
        create Agent number: nb_agent_init;
        create cop number: nb_cop_init;
    }
}


species Agent skills: [moving]{
    float size <- 0.5;
    rgb color <- #blue;
    float H <- rnd(1.0);
    float R <- rnd(1.0);
    float G <- 0.0;
    float P <- 0.0;
    float N <- 0.0;
    bool active <- false;

    aspect base {
        draw circle(size) color: (active ? #red : #blue);
    }
    
    reflex move_random {
        do wander;
    }
    
    // Rule A
    reflex update_state {
        G <- H * (1.0 - L);

        list<Agent> local_actives <- Agent at_distance vision where (each.active);
        list<cop> local_cops <- cop at_distance vision;

        int A_loc <- length(local_actives) + 1;
        int C_loc <- length(local_cops);

        float ratio <- (A_loc = 0) ? 0.0 : (C_loc / (A_loc * 1.0));
        P <- 1.0 - exp(-k * ratio);

        N <- R * P;

        active <- (G - N > T);
    }
    
}

species cop skills: [moving]{
	float size <- 1.0;
	rgb color <- #black;
		
	aspect base {
		draw circle(size) color: color;
	}
	
	reflex move_random {
        do wander;
    }
    
    // Rule C
    reflex arrest_one {
    	list<Agent> local_actives <- Agent at_distance 3.0 where (each.active);
        if (!empty(local_actives)) {
            Agent target <- one_of(local_actives);
            target.active <- false;
        }
    }
    
}

grid background width: 50 height: 50 neighbors: 4 {
	rgb color <- #white;
}

experiment Rebellion type: gui {
    parameter "Initial number of Agent" var: nb_agent_init min: 1 max: 1000 category: "Agent";
    parameter "Initial number of cop" var: nb_cop_init min: 1 max: 100 category: "Cop";

    output {
        display main_display {
            grid background;
            species Agent aspect: base;
            species cop aspect: base;
        }
    }
}
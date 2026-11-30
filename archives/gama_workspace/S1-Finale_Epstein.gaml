/**
* Name: Epstein
* Model 1 de Epstein
* Author: ayoub
*/

model Epstein

global {
    float L <- 0.8; //legitimacy
    float k <- 2.3; //constant to ensure a plausible estimate 
    float T <- 0.1; //threshold
    int J_max <- 30000; //value for the maximum jail term
    int nb_citizens <- 400;
    int nb_cops <- 20;
    geometry shape <- rectangle(60, 40) at_location {30, 20}; 
    geometry city_area <- polygon([{0,0}, {40,0}, {40,40}, {0,40}]);
    geometry jail_area <- polygon([{45,0}, {55,0}, {55,40}, {45,40}]); 

    init {
        create citizen number: nb_citizens {
            location <- any_location_in(city_area); 
        }
        create cop number: nb_cops {
            location <- any_location_in(city_area); 
        }
    }
}

species citizen skills: [moving] {
    float H <- rnd(0.0, 1.0); //hardship
    float R <- rnd(0.0, 1.0); //level of risk aversion 
    float G <- H * (1 - L); //grievance
    bool is_active <- false;
    int J <- 0; //jail term
    float v <- 7.0; //vision of agents v
    
    aspect base {
        rgb agent_color;
        if (J > 0) {
            agent_color <- #gray; 
        } else {
            agent_color <- is_active ? #red : #blue; 
        }
        draw circle(0.6) color: agent_color;
    }

	//Movement rule M
    reflex move when: J <= 0 {
        do wander speed: 1.0 amplitude: 90.0 bounds: city_area; 
    }

    reflex determine_behavior when: J <= 0 {
        int C <- length(cop at_distance v); //number des policiers
        int A <- length(citizen at_distance v where (each.is_active)) + 1; //number des agents
        float P <- 1 - exp(-k * (C / float(A))); //arrest probability 
        float N <- R * P; //the agent’s net risk
        
        //Agent rule A
        if (G - N > T) {
            is_active <- true;
        } else {
            is_active <- false;
        }
    }
    
    reflex in_jail when: J > 0 {
        J <- J - 1;
        if (J <= 0) {
            location <- any_location_in(city_area);
            is_active <- false; 
        }
    }
}

species cop skills: [moving] {
    float V <- 7.0; //the cop vision v*
    
    aspect base {
        draw square(1.0) color: #black;
    }

    //Movement rule M
    reflex move {
        do wander speed: 1.0 amplitude: 90.0 bounds: city_area; 
    }

	//Cop rule C
    reflex arrest {
        //Inspect all sites within v* 
        list<citizen> targets <- citizen at_distance V where (each.is_active);
        //arrest a random active agent
        if (!empty(targets)) {
            citizen potential_arrest <- one_of(targets); 
            ask potential_arrest {
                is_active <- false;
                J <- rnd(1, J_max); 
                location <- any_location_in(jail_area);
            }
        }
    }
}

experiment Civil_Violence_GUI type: gui {
    output {
        display "Écran de Gauche : Action Publique" {
            graphics "Zones" {
                draw city_area color: #transparent border: #darkgray;
                draw jail_area color: #lightgray border: #black;
            }
            species citizen aspect: base;
            species cop aspect: base;
        }
        display "Statistiques" {
            chart "Dynamique de la Population" type: series {
                data "Actifs (Rebelles)" value: citizen count (each.is_active) color: #red;
                data "En Prison" value: citizen count (each.J > 0) color: #gray;
                data "Pacifiques" value: citizen count (!each.is_active and each.J <= 0) color: #blue;
            }
        }
    }
}
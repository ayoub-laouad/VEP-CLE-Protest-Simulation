/**
* Name: BDI_Tutorial
* Tutorial de model BDI, prise en main sur model BDI, avec l'exemple de Fire Escape
* Author: ayoub
* Tags: 
*/

model BDI_Tutorial

global {
    int nb_person <- 5;
    string fire_at_location <- "emplacement du feu";
    string smoke_at_location <- "fumée perçue";
    string exit_at_location <- "emplacement de sortie";

    predicate fire_location <- new_predicate(fire_at_location);
    predicate exit_location <- new_predicate(exit_at_location);
    predicate smoke_perceived <- new_predicate(smoke_at_location);
    predicate fleeing <- new_predicate("fuite");
    predicate safe <- new_predicate("en sécurité");
    predicate share_information <- new_predicate("partager des informations");
    
    emotion peur <- new_emotion("peur");
    

    geometry shape <- square(100);

    init {
        create smoke;
        create fire with: [location:: smoke(0).location];
        create exit_point;
        create person number: nb_person;
    }
}

species fire {
    aspect base {
        draw circle(2) color: #red;
    }
}

species smoke {
    aspect base {
        draw circle(8) color: #gray;
    }
}

species exit_point {
    aspect base {
        draw square(5) color: #green;
    }
}

species person skills: [moving] control: simple_bdi {
    float vision <- 10.0;
    float threshold_law <- 1.0;
    float threshold_obligation <- 1.0;
	float threshold_norm <- 1.0;
	agent agent_perceived<-nil;
    bool use_social_architecture <- true;
    bool use_emotions_architecture <- true;
    bool use_personality <- true;

    // rule belief: smoke_perceived new_belief: fire_location strength: 1.0;
    // rule belief: fire_location new_desire: fleeing strength: 4.0;
    law fuir belief: fire_location new_obligation: fleeing 
       when:not has_obligation(fleeing) and not has_belief(fleeing) strength: 4.0 threshold: threshold_law;

    aspect base {
        rgb person_color <- has_desire(fleeing) ? #red : #blue;
        draw triangle(2) color: person_color;
        draw circle(vision) color: person_color border: #black wireframe: true;
    }

    init {
        do add_desire(safe, 1.0);
        // Personality => OCEAN model
        openness <- rnd(0.0, 1.0);
	    conscientiousness <- rnd(0.0, 1.0);
	    agreeableness <- rnd(0.0, 1.0);
	    extroversion <- rnd(0.0, 1.0);
	    neurotism <- rnd(0.0, 1.0);
    }

    perceive target: fire in: vision {
        focus id: fire_at_location var: location strength: 2.0;
    	//write ("fire");
        ask myself {
        	if not has_emotion(peur) { do add_emotion(peur); }
	        do add_desire(predicate: share_information, strength: 5.0);
	        //do add_intention(share_information);
            do remove_desire(safe);
            do add_desire(fleeing, 4.0);
    	}
    }

    perceive target: smoke in: vision {
        focus id: smoke_at_location var: location strength: 2.0;
    	//write ("smoke");
        ask myself {
        	if not has_emotion(peur) { do add_emotion(peur); }
	        do add_desire(predicate: share_information, strength: 5.0);
	        //do add_intention(share_information);
        }
    }

    perceive target: exit_point in: vision {
    	focus id: exit_at_location var: location strength: 2.0;
    	//write ("exit");
    	ask myself {
	        do add_desire(predicate: share_information, strength: 5.0);
	        //do add_intention(share_information);
    	}
    }
    
    perceive target: person in: vision {
    	//emotional_contagion emotion_detected:peur;
    	socialize liking: rnd(0.0, 1.0);
    	myself.agent_perceived <- self;
    	enforcement norm:"share_information" sanction:"sanction_to_norm" reward:"reward_to_norm";
    	//write ("relation");
    	ask myself {
        	// if (has_emotion(peur)) { write self.name + " est peur!"; }
	        do add_desire(predicate: share_information, strength: 5.0);
	        do remove_intention(fleeing);
	        //do add_intention(share_information);
	    }
    }
    
    sanction sanction_to_norm{
		do change_liking(agent_perceived,-0.1);
    }	
	
    sanction reward_to_norm{
		do change_liking(agent_perceived,0.1);
    }

    plan lets_wander intention: safe priority: 1 {
        do wander speed: 1.0;
    	//write ("random");
    }
    
    //norm run_to_exit obligation: fleeing finished_when: has_belief(fleeing) threshold: threshold_obligation priority: 2 {
    	//write("Norm 1 marche");
    plan run_to_exit intention: fleeing priority: 2 {
	    if not empty(get_beliefs_with_name(exit_at_location)) {
	        exit_point closest_exit <- exit_point closest_to self;
	        do goto target: closest_exit speed: 2.0;
	        if (closest_exit != nil and location distance_to closest_exit < 1.0) {
	            do die;
	        }
    		//write ("sortie exit");
	    } else {
	        do wander speed: 2.0;
    		//write ("sortie random");
	    }
	}
	
	//norm share_information intention: share_information threshold: threshold_norm instantaneous: true priority: 3 {
		//write("Norm 2 marche");
	plan share_information_to_friends intention: share_information instantaneous: true priority: 3 {
	    person initiator <- self;
	    list<person> my_friends <- list<person>((social_link_base where (each.liking > 0)) collect each.agent);
	    list<mental_state> my_fire_beliefs <- get_beliefs_with_name(fire_at_location);
	    list<mental_state> my_exit_beliefs <- get_beliefs_with_name(exit_at_location);
	    ask my_friends {
	        loop known_fire over: my_fire_beliefs {
        		if not has_emotion(peur) { do add_emotion(peur); }
	            do add_directly_belief(known_fire);
	            //write ("fire 1: "+known_fire);
	        }
	        loop known_exit over: my_exit_beliefs {
	            do add_directly_belief(known_exit);
                //write ("exit 1: "+known_exit);
	        }
	        if not empty(my_fire_beliefs) {
        		if not has_emotion(peur) { do add_emotion(peur); }
		        do remove_desire(safe);
		        do add_desire(fleeing, 4.0);
		    }       
	        list<mental_state> friend_fire <- get_beliefs_with_name(fire_at_location);
	        list<mental_state> friend_exit <- get_beliefs_with_name(exit_at_location);
	        ask initiator {
	            loop fire_back over: friend_fire {
        			if not has_emotion(peur) { do add_emotion(peur); }
	            	do add_directly_belief(fire_back);
	            	//write ("fire 2: "+fire_back);
	            }
	            loop exit_back over: friend_exit { 
	            	do add_directly_belief(exit_back);
	            	//write ("exit 2: "+exit_back);
	            }
	            if not empty(friend_fire) {
			        do remove_desire(safe);
			        do add_desire(fleeing, 4.0);
        			if not has_emotion(peur) { do add_emotion(peur); }
			    }
	        }
	    }
	    do remove_intention(share_information, true);
	}
}

experiment FireEsc_BDI type: gui {
    output {
        display club type: 2d {
            species smoke aspect: base;
            species fire aspect: base;
            species exit_point aspect: base;
            species person aspect: base;
        }
    }
}

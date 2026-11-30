/**
* Name: VEP_model
* Based on the internal empty template. 
* Author: ayoub
*/


model VEP_model

global{
	float v <- 7.0; // vision
	float k <- 2.3; // constant to ensure a plausible estimate 
	
	emotion peur <- new_emotion("peur");
}

species Mur{}

species ObjetDestructible{
	int resistance <- rnd(2,15);
	aspect base { draw square(0.5*resistance) color: #yellow  border: #black;}
}

species EquipePolice skills:[moving]{
	list<Policier> members update: members select !dead(each);
	list<Policier> members_dispatched update: members_dispatched select !dead(each);
	
}

species UniteArrestation skills:[moving]{
	list<Policier> members;
}

species Policier skills:[moving]{
	
}

species Manifestant{
	string etat <- "pacifique"; // pacifique, violent, retraite
	float g <- rnd(0.0,1.0); // ressentiment envers le gouvernement
	float r <- rnd(0.0,1.0); // aversion au risque
	float n <- rnd(0.0,1.0); // neuroticisme
	float Tv <- 1.0; // seuil d'inhibition de la violence
	float Tr <- 0.7; // résistance à fuir
	float E <- 300.0; // énergie pour fuir
	float kL <- 8.5e-4; // vitesse de variation de l'appréciation sociale   
	float Lt_b <- rnd(-1.0,1.0); // appréciation sociale de l'agent b par a
	string Lt_p; // moyenne des Lt_b pour tous les policiers perçus
	string EmNt; // détresse, moyenne des émotions négatives courantes
	
	int C <- length(Policier at_distance v); // number des policiers
	int A <- length(Manifestant at_distance v) + 1; // number des agents
	float Pt <- 1 - exp(-k * (C / float(A))); // probabilité d'arrestation
	
}






















/**
* Name:        VEP_modele
* Projet:      VEP-Police_BEN-Active
* Description: Point d'entree unique du modele. Agrege tous les modules et
*              declenche la construction du monde.
*
* Aucune experience n'est definie ici : les experiences vivent dans les
* fichiers EXP_*.gaml qui importent ce fichier. Cela permet de lancer une
* campagne serveur sans charger les interfaces graphiques.
*
* Chaine d'import :
*   VEP_parametres  (aucune espece -- parametres, predicats, emotions)
*        v
*   VEP_environnement (mur, objet_destructible)
*        v
*   VEP_foule <-> VEP_police     (dependance mutuelle assumee, comme
*        v                        rioter <-> police_officer dans VEP_2025)
*   VEP_scenarios (geometries + ordonnanceur)
*   VEP_metriques (indicateurs + CSV)
*        v
*   VEP_modele  ->  EXP_*.gaml
*/

model VEP_modele

import "../models/VEP_scenarios.gaml"
import "../models/VEP_metriques.gaml"

global {
    init {
        do construire_monde;
        write "[VEP] campagne=" + nom_campagne + " point=" + point_exp
            + " scenario=" + scenario + " mode=" + (MODE_BEN ? "BEN" : "base")
            + " policiers=" + nb_policiers + " manifestants=" + nb_manifestants
            + " contagion=" + avec_contagion_emotionnelle + " objets=" + avec_objets
            + " beta=" + CONTAGION_BETA + " kL=" + K_LIKING
            + " acte=" + DETECTION_PAR_ACTE + " theta=" + THETA_MEAN;
    }
}

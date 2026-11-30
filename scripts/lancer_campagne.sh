#!/usr/bin/env bash
#
#  lancer_campagne.sh -- lancement d'une campagne GAMA headless sur le
#  serveur de calcul du GREYC.
#
#  Usage :
#     ./lancer_campagne.sh <experience> [fichier_modele] [nb_coeurs]
#
#  Exemples :
#     ./lancer_campagne.sh Figure3_e_f
#     ./lancer_campagne.sh Sensibilite EXP_batch_sensibilite.gaml 40
#     ./lancer_campagne.sh Balayage_theta EXP_batch_theta.gaml 40
#
#  Le script :
#     1. verifie l'installation de GAMA et le fichier de modele ;
#     2. archive les CSV existants (GAMA ecrit en mode append) ;
#     3. lance l'experience dans un `screen` detache ;
#     4. affiche les commandes de suivi.
#
set -euo pipefail

EXPERIENCE="${1:-}"
MODELE="${2:-}"
COEURS="${3:-40}"

if [[ -z "$EXPERIENCE" ]]; then
    echo "Usage : $0 <experience> [fichier_modele] [nb_coeurs]" >&2
    echo "Experiences disponibles :" >&2
    echo "   Figure3_complet | Figure3_a_b | Figure3_c_d | Figure3_e_f   (EXP_batch_figure3.gaml)" >&2
    echo "   Sensibilite | Sensibilite_contagion_OFF                      (EXP_batch_sensibilite.gaml)" >&2
    echo "   Balayage_theta                                               (EXP_batch_theta.gaml)" >&2
    exit 1
fi

#  Deduction automatique du fichier de modele a partir du nom d'experience
if [[ -z "$MODELE" ]]; then
    case "$EXPERIENCE" in
        Figure3*)      MODELE="EXP_batch_figure3.gaml" ;;
        Sensibilite*)  MODELE="EXP_batch_sensibilite.gaml" ;;
        Balayage*)     MODELE="EXP_batch_theta.gaml" ;;
        *) echo "Impossible de deduire le fichier de modele ; passez-le en 2e argument." >&2; exit 1 ;;
    esac
fi

RACINE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CHEMIN_MODELE="$RACINE/simulations/$MODELE"
GAMA_HEADLESS="${GAMA_HEADLESS:-$HOME/gama/headless/gama-headless.sh}"
HORODATAGE="$(date +%Y%m%d_%H%M%S)"
JOURNAL="$RACINE/resultats/console_${EXPERIENCE}_${HORODATAGE}.log"

echo "=========================================================="
echo " Campagne     : $EXPERIENCE"
echo " Modele       : $CHEMIN_MODELE"
echo " GAMA         : $GAMA_HEADLESS"
echo " Coeurs       : $COEURS"
echo " Journal      : $JOURNAL"
echo "=========================================================="

[[ -f "$CHEMIN_MODELE" ]]  || { echo "ERREUR : modele introuvable : $CHEMIN_MODELE" >&2; exit 1; }
[[ -x "$GAMA_HEADLESS" ]] || { echo "ERREUR : gama-headless.sh introuvable ou non executable : $GAMA_HEADLESS" >&2
                               echo "         definissez GAMA_HEADLESS=/chemin/vers/gama-headless.sh" >&2; exit 1; }

#  GAMA ecrit les CSV en mode APPEND (rewrite: false). On archive donc
#  systematiquement les resultats existants pour ne pas melanger deux
#  campagnes dans un meme fichier.
mkdir -p "$RACINE/resultats/archives"
for f in "$RACINE"/resultats/*.csv; do
    [[ -e "$f" ]] || continue
    mv "$f" "$RACINE/resultats/archives/$(basename "${f%.csv}")_$HORODATAGE.csv"
    echo "  archive : $(basename "$f")"
done

NOM_SCREEN="vep_${EXPERIENCE,,}"
echo
echo "Lancement dans le screen '$NOM_SCREEN'..."
screen -dmS "$NOM_SCREEN" bash -c \
    "'$GAMA_HEADLESS' -batch '$EXPERIENCE' '$CHEMIN_MODELE' 2>&1 | tee '$JOURNAL'"

sleep 2
echo
echo "Campagne lancee. Suivi :"
echo "   screen -r $NOM_SCREEN          # rattacher la console (Ctrl+A puis D pour detacher)"
echo "   tail -f $JOURNAL               # suivre le journal"
echo "   bash $RACINE/scripts/suivi.sh  # compter les simulations terminees"

#!/usr/bin/env bash
#
#  suivi.sh -- etat d'avancement d'une campagne en cours.
#
set -euo pipefail
RACINE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

echo "=== Screens actifs ==="
screen -ls 2>/dev/null | grep -i vep || echo "  (aucun)"

echo
echo "=== Simulations terminees (une ligne = une simulation) ==="
shopt -s nullglob
FICHIERS=("$RACINE"/resultats/*.csv)
if [[ ${#FICHIERS[@]} -eq 0 ]]; then
    echo "  (aucun fichier de resultat)"
else
    for f in "${FICHIERS[@]}"; do
        printf "  %-46s %6d lignes\n" "$(basename "$f")" "$(wc -l < "$f")"
    done
fi

echo
echo "=== Charge machine ==="
uptime
echo
echo "=== Processus GAMA ==="
pgrep -af "gama" | head -5 || echo "  (aucun)"

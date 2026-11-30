#!/usr/bin/env python3
"""
fusionner_resultats.py -- assemble les CSV bruts produits par GAMA en un
seul tableau propre, typé et nommé.

GAMA écrit une ligne par simulation, sans en-tête et en mode append
(``rewrite: false``). Ce script :
  * concatène tous les fichiers ``resultats/<campagne>_<scenario>.csv`` ;
  * pose les noms de colonnes ;
  * convertit les types ;
  * supprime les doublons exacts (relances partielles) ;
  * écrit ``resultats/<campagne>_fusionne.csv`` et un résumé console.

Usage :
    python3 scripts/fusionner_resultats.py figure3
    python3 scripts/fusionner_resultats.py sensibilite --racine /chemin/projet
"""
from __future__ import annotations

import argparse
import sys
from pathlib import Path

import pandas as pd

#  Ordre EXACT du `save [...]` de models/VEP_metriques.gaml
COLONNES = [
    "campagne", "point_exp", "mode", "scenario", "contagion", "objets",
    "nb_policiers", "manifestants_restants", "manifestants_init", "ratio_pm",
    "ratio_max_violents", "nb_arrestations", "nb_arrestations_indues",
    "max_policiers_agressifs", "nb_violents_cumul", "cycles_violence_cumul",
    "ratio_max_retraite", "nb_objets_detruits", "nb_coups_portes",
    "nb_desengagements", "L_moyen", "L_min", "EmN_moyen",
    "sigma_moyen", "gamma_moyen", "alpha_moyen",
    "theta_mean", "contagion_beta", "k_liking", "detection_par_acte",
    "avec_desescalade", "cycles_cond_A", "cycles_cond_B", "cycles_cond_C",
    "graine",
]

BOOLEENNES = ["contagion", "objets", "detection_par_acte", "avec_desescalade"]


def charger(racine: Path, campagne: str) -> pd.DataFrame:
    fichiers = sorted((racine / "resultats").glob(f"{campagne}_*.csv"))
    fichiers = [f for f in fichiers if not f.name.endswith("_fusionne.csv")]
    if not fichiers:
        sys.exit(f"Aucun fichier resultats/{campagne}_*.csv trouvé dans {racine}")

    morceaux = []
    for f in fichiers:
        try:
            d = pd.read_csv(f, header=None, names=COLONNES)
        except pd.errors.ParserError as exc:
            print(f"  !! {f.name} illisible ({exc}) — ignoré", file=sys.stderr)
            continue
        print(f"  {f.name:<44} {len(d):5d} lignes")
        morceaux.append(d)

    d = pd.concat(morceaux, ignore_index=True)

    for c in BOOLEENNES:
        d[c] = d[c].astype(str).str.strip().str.lower().isin(["true", "1"])
    for c in d.columns:
        if c not in BOOLEENNES + ["campagne", "mode", "scenario"]:
            d[c] = pd.to_numeric(d[c], errors="coerce")

    avant = len(d)
    d = d.drop_duplicates()
    if len(d) != avant:
        print(f"  {avant - len(d)} doublon(s) supprimé(s)")
    return d


def resumer(d: pd.DataFrame) -> None:
    print("\n=== Résumé ===")
    print(f"{len(d)} simulations, "
          f"{d['scenario'].nunique()} scénario(s), "
          f"{d['mode'].nunique()} mode(s) de police")
    cles = [c for c in ["mode", "scenario"] if c in d]
    mesures = ["ratio_max_violents", "nb_arrestations", "nb_arrestations_indues",
               "nb_violents_cumul", "L_moyen"]
    print(d.groupby(cles)[mesures].mean().round(4).to_string())

    manquants = d.isna().sum()
    manquants = manquants[manquants > 0]
    if len(manquants):
        print("\nValeurs manquantes :")
        print(manquants.to_string())


def main() -> None:
    p = argparse.ArgumentParser(description=__doc__,
                                formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("campagne", help="figure3 | sensibilite | theta | manuel")
    p.add_argument("--racine", default=Path(__file__).resolve().parents[1], type=Path)
    a = p.parse_args()

    print(f"Fusion de la campagne « {a.campagne} »")
    d = charger(a.racine, a.campagne)
    sortie = a.racine / "resultats" / f"{a.campagne}_fusionne.csv"
    d.to_csv(sortie, index=False)
    resumer(d)
    print(f"\nÉcrit : {sortie}")


if __name__ == "__main__":
    main()

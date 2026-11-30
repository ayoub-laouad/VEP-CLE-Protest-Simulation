#!/usr/bin/env python3
"""
verifier_plan.py -- contrôle de complétude d'une campagne batch.

GAMA lance les simulations par vagues de ``parallel:`` et peut fermer la machine
virtuelle avant que la **dernière vague** n'ait écrit ses lignes. La perte est
faible en proportion mais elle se concentre sur les dernières cellules du plan,
qui sont donc systématiquement sous-représentées.

Ce script compare ce qui a été écrit au plan factoriel théorique, liste les
cellules incomplètes et affiche les bornes ``parameter`` à recopier dans une
expérience de rattrapage.

Usage :
    python3 scripts/verifier_plan.py sensibilite
    python3 scripts/verifier_plan.py figure3 --repetitions 6
"""
from __future__ import annotations

import argparse
import itertools
import sys
from pathlib import Path

import pandas as pd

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

#  Correspondance valeur métier -> indice du paramètre entier, pour pouvoir
#  écrire directement les bornes du rattrapage.
INDICES = {
    "scenario":           {"nasse": 0, "defile": 1},
    "mode":               {"base": 0, "BEN": 1},
    "contagion":          {False: 0, True: 1},
    "objets":             {False: 0, True: 1},
    "contagion_beta":     {0.0: 0, 0.5: 1, 1.0: 2},
    "k_liking":           {0.00085: 0, 0.0017: 1},
    "detection_par_acte": {False: 0, True: 1},
    "avec_desescalade":   {False: 0, True: 1},
    "theta_mean":         {0.35: 0, 0.45: 1, 0.5: 2, 0.55: 3, 0.65: 4},
}

VARIABLE = {
    "scenario": "id_scenario", "mode": "mode_police",
    "contagion": "id_contagion", "objets": "id_objets",
    "contagion_beta": "id_beta", "k_liking": "id_kL",
    "detection_par_acte": "id_detection", "avec_desescalade": "id_desescalade",
    "theta_mean": "id_theta", "nb_policiers": "nb_policiers",
}


def fmt(v) -> str:
    """Affichage lisible : pandas rend des np.float64 / np.bool_."""
    if isinstance(v, (bool,)) or str(type(v)).endswith("bool_'>"):
        return "oui" if bool(v) else "non"
    try:
        f = float(v)
        return str(int(f)) if f == int(f) else f"{f:g}"
    except (TypeError, ValueError):
        return str(v)


def charger(racine: Path, campagne: str) -> pd.DataFrame:
    fichiers = [f for f in sorted((racine / "resultats").glob(f"{campagne}_*.csv"))
                if not f.name.endswith(("_fusionne.csv", "_tableau.csv"))]
    if not fichiers:
        sys.exit(f"Aucun fichier resultats/{campagne}_*.csv")
    d = pd.concat([pd.read_csv(f, header=None, names=COLONNES) for f in fichiers],
                  ignore_index=True)
    for c in BOOLEENNES:
        d[c] = d[c].astype(str).str.strip().str.lower().eq("true")
    for c in d.columns:
        if c not in BOOLEENNES + ["campagne", "mode", "scenario"]:
            d[c] = pd.to_numeric(d[c], errors="coerce")
    print(f"  {len(d)} simulations lues dans {len(fichiers)} fichier(s)")
    return d


def facteurs_varies(d: pd.DataFrame) -> list[str]:
    """Colonnes qui prennent plus d'une valeur : ce sont les facteurs du plan."""
    candidats = ["mode", "scenario", "contagion", "objets", "nb_policiers",
                 "contagion_beta", "k_liking", "detection_par_acte",
                 "avec_desescalade", "theta_mean"]
    return [c for c in candidats if c in d and d[c].nunique() > 1]


def main() -> None:
    p = argparse.ArgumentParser(description=__doc__,
                                formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("campagne")
    p.add_argument("--repetitions", type=int, default=6)
    p.add_argument("--racine", default=Path(__file__).resolve().parents[1], type=Path)
    a = p.parse_args()

    print(f"Campagne « {a.campagne} »")
    d = charger(a.racine, a.campagne)

    facs = facteurs_varies(d)
    print(f"  facteurs explorés : {', '.join(facs)}")
    niveaux = {f: sorted(d[f].dropna().unique()) for f in facs}
    for f in facs:
        print(f"     {f:20s} {[fmt(v) for v in niveaux[f]]}")

    plan = list(itertools.product(*(niveaux[f] for f in facs)))
    obtenu = d.groupby(facs).size()

    #  Le nombre de lignes attendu par cellule n'est pas forcément `repeat` :
    #  certains facteurs du plan ne sont pas enregistrés dans le CSV (par
    #  exemple `id_perimetre`), et multiplient donc silencieusement le compte.
    #  On le déduit du MODE des effectifs observés, qui est robuste à quelques
    #  cellules tronquées.
    attendu = int(obtenu.mode().iloc[0]) if len(obtenu) else a.repetitions
    if attendu != a.repetitions:
        print(f"  effectif par cellule déduit : {attendu} "
              f"(soit {attendu // a.repetitions} facteur(s) non enregistré(s) "
              f"x {a.repetitions} réplications)")

    manquantes = []
    for cle in plan:
        n = int(obtenu.get(cle if len(facs) > 1 else cle[0], 0))
        if n < attendu:
            manquantes.append((cle, n))

    total_attendu = len(plan) * attendu
    print(f"\n  plan complet : {len(plan)} cellules x {attendu} = {total_attendu} simulations")
    print(f"  obtenues     : {len(d)}  ->  {total_attendu - len(d)} manquantes "
          f"({100 * (total_attendu - len(d)) / max(1, total_attendu):.0f} %)")

    if not manquantes:
        print("\n  Plan COMPLET. Rien à rattraper.")
        return

    print(f"\n  {len(manquantes)} cellule(s) incomplète(s) :")
    for cle, n in manquantes:
        desc = ", ".join(f"{f}={fmt(v)}" for f, v in zip(facs, cle))
        print(f"     {desc}   ->  {n}/{attendu}")

    print("\n  --- Bornes à recopier dans l'expérience de rattrapage ---")
    for f in facs:
        vals = sorted({c[facs.index(f)] for c, _ in manquantes})
        var = VARIABLE.get(f, f)
        if f in INDICES:
            idx = sorted({INDICES[f][v] for v in vals})
        else:
            idx = [int(v) for v in vals]
        lo, hi = min(idx), max(idx)
        commentaire = (f"   // {f} = {[fmt(v) for v in vals]}"
                       if len(vals) <= 4 else "")
        print(f'    parameter "{f}" var: {var:15s} min: {lo} max: {hi} step: 1;{commentaire}')
    print("\n  Les facteurs NON listés ci-dessus doivent être figés à leur valeur")
    print("  de campagne (min = max), sinon le rattrapage explorera trop large.")


if __name__ == "__main__":
    main()

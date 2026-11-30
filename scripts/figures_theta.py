#!/usr/bin/env python3
"""
figures_theta.py -- résultats de la contribution PFE : la police comme
source de violence, et la désescalade comme mécanisme de réparation.

Produit :
  1. theta_contribution.png -- 4 panneaux : arrestations indues, policiers
     agressifs, violence des manifestants et appréciation L, en fonction du
     seuil moyen de dérapage theta, avec et sans désescalade.
  2. theta_tableau.csv      -- moyennes par cellule.

Hypothèses testées (cf. simulations/EXP_batch_theta.gaml) :
  H1 arrestations indues et policiers agressifs décroissent avec theta ;
  H2 la violence des manifestants est NON MONOTONE en theta ;
  H3 la désescalade réduit la violence à theta donné.

Usage :
    python3 scripts/figures_theta.py
"""
from __future__ import annotations

import argparse
import sys
from pathlib import Path

import pandas as pd
import matplotlib.pyplot as plt

sys.path.insert(0, str(Path(__file__).resolve().parent))
from vep_style import appliquer_style, dossier_figures, MESURES  # noqa: E402

PANNEAUX = [
    ("nb_arrestations_indues",   "(a)  arrestations indues"),
    ("max_policiers_agressifs",  "(b)  pic de policiers agressifs"),
    ("ratio_max_violents",       "(c)  violence des manifestants"),
    ("L_moyen",                  "(d)  appréciation de la police"),
]


def charger(racine: Path, campagne: str) -> pd.DataFrame:
    f = racine / "resultats" / f"{campagne}_fusionne.csv"
    if not f.exists():
        sys.exit(f"{f} introuvable — lancez d'abord "
                 f"scripts/fusionner_resultats.py {campagne}")
    return pd.read_csv(f)


def construire(d: pd.DataFrame, sortie: Path) -> None:
    fig, axes = plt.subplots(2, 2, figsize=(10.5, 7.6))
    styles = {
        ("nasse", False):  ("#1f77b4", "o", "-",  "nasse"),
        ("nasse", True):   ("#1f77b4", "o", "--", "nasse + désescalade"),
        ("defile", False): ("#d62728", "D", "-",  "défilé"),
        ("defile", True):  ("#d62728", "D", "--", "défilé + désescalade"),
    }

    for ax, (mesure, titre) in zip(axes.flat, PANNEAUX):
        for (scenario, desesc), (couleur, marqueur, trait, nom) in styles.items():
            sous = d[(d["scenario"] == scenario) & (d["avec_desescalade"] == desesc)]
            if sous.empty:
                continue
            agr = sous.groupby("theta_mean")[mesure].agg(["mean", "std", "count"])
            erreur = agr["std"] / agr["count"].clip(lower=1) ** 0.5
            ax.errorbar(agr.index, agr["mean"], yerr=erreur, marker=marqueur,
                        linestyle=trait, color=couleur, capsize=3,
                        linewidth=1.4, markersize=5, label=nom)
        ax.set_xlabel(r"$\bar{\theta}$ — seuil moyen de dérapage policier")
        ax.set_ylabel(MESURES.get(mesure, mesure))
        ax.set_title(titre, fontsize=9)
        ax.legend(fontsize=7)

    fig.suptitle("Contribution PFE — la police comme source de violence, "
                 "et l'effet de la désescalade",
                 fontsize=12, fontweight="bold")
    fig.tight_layout(rect=(0, 0, 1, 0.95))
    fig.savefig(sortie)
    plt.close(fig)
    print(f"  écrit : {sortie}")


def tableau(d: pd.DataFrame, sortie: Path) -> None:
    mesures = ["nb_arrestations_indues", "max_policiers_agressifs",
               "ratio_max_violents", "nb_arrestations", "nb_violents_cumul",
               "L_moyen", "nb_desengagements"]
    t = (d.groupby(["scenario", "avec_desescalade", "theta_mean", "ratio_pm"])[mesures]
           .agg(["mean", "std", "count"]).round(4))
    t.to_csv(sortie)
    print(f"  écrit : {sortie}")

    print("\n=== H1/H2 : effet de theta (moyennes) ===")
    print(d.groupby(["scenario", "theta_mean"])[
        ["nb_arrestations_indues", "ratio_max_violents", "L_moyen"]]
        .mean().round(4).to_string())
    if d["avec_desescalade"].nunique() > 1:
        print("\n=== H3 : effet de la désescalade ===")
        print(d.groupby(["scenario", "avec_desescalade"])[
            ["ratio_max_violents", "nb_arrestations_indues", "L_moyen"]]
            .mean().round(4).to_string())


def main() -> None:
    p = argparse.ArgumentParser(description=__doc__,
                                formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--campagne", default="theta")
    p.add_argument("--racine", default=Path(__file__).resolve().parents[1], type=Path)
    a = p.parse_args()

    appliquer_style()
    d = charger(a.racine, a.campagne)
    construire(d, dossier_figures(a.racine) / "theta_contribution.png")
    tableau(d, a.racine / "resultats" / "theta_tableau.csv")


if __name__ == "__main__":
    main()

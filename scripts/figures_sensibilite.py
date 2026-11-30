#!/usr/bin/env python3
"""
figures_sensibilite.py -- analyse de sensibilité aux quatre mécanismes
identifiés par l'audit code-à-code VEP_2025 <-> v19.

Produit trois figures :
  1. sensibilite_grille.png   -- 4 facteurs x 2 mesures, boîtes à moustaches
  2. sensibilite_beta.png     -- effet détaillé de la sémantique de contagion
  3. sensibilite_tableau.csv  -- moyennes par cellule (matière pour le mémoire)

Question à laquelle la figure répond : la Figure 3 de l'article est-elle
robuste, ou dépend-elle de choix d'implémentation non documentés ?

Usage :
    python3 scripts/figures_sensibilite.py
"""
from __future__ import annotations

import argparse
import sys
from pathlib import Path

import pandas as pd
import matplotlib.pyplot as plt

sys.path.insert(0, str(Path(__file__).resolve().parent))
from vep_style import appliquer_style, dossier_figures, MESURES  # noqa: E402

#  (colonne, libellé, {valeur: étiquette})
FACTEURS = [
    ("contagion_beta", "sémantique de la contagion",
     {0.0: "0,0\n(v19 : atténué)", 0.5: "0,5\n(mixte)", 1.0: "1,0\n(texte article)"}),
    ("k_liking", "vitesse d'érosion $k_L$",
     {0.00085: "8,5e-4\n(texte)", 0.0017: "1,7e-3\n(code)"}),
    ("detection_par_acte", "détection de la violence",
     {False: "par l'ÉTAT\n(v19)", True: "par l'ACTE\n(article)"}),
    ("avec_desescalade", "désescalade policière",
     {False: "désactivée", True: "activée"}),
]

MESURES_CLES = ["ratio_max_violents", "nb_arrestations"]


def charger(racine: Path, campagne: str) -> pd.DataFrame:
    f = racine / "resultats" / f"{campagne}_fusionne.csv"
    if not f.exists():
        sys.exit(f"{f} introuvable — lancez d'abord "
                 f"scripts/fusionner_resultats.py {campagne}")
    return pd.read_csv(f)


def grille(d: pd.DataFrame, sortie: Path) -> None:
    facteurs = [f for f in FACTEURS if d[f[0]].nunique() > 1]
    if not facteurs:
        print("  (aucun facteur ne varie) — grille ignorée")
        return

    fig, axes = plt.subplots(len(MESURES_CLES), len(facteurs),
                             figsize=(3.4 * len(facteurs), 3.6 * len(MESURES_CLES)),
                             squeeze=False)
    for i, mesure in enumerate(MESURES_CLES):
        for j, (col, libelle, etiquettes) in enumerate(facteurs):
            ax = axes[i][j]
            valeurs = sorted(d[col].dropna().unique())
            groupes = [d[d[col] == v][mesure].dropna().values for v in valeurs]
            bp = ax.boxplot(groupes, patch_artist=True, widths=0.55,
                            medianprops=dict(color="black", linewidth=1.3))
            for k, boite in enumerate(bp["boxes"]):
                boite.set_facecolor(plt.cm.viridis(0.15 + 0.7 * k / max(1, len(groupes) - 1)))
                boite.set_alpha(0.75)
            ax.set_xticklabels([etiquettes.get(v, str(v)) for v in valeurs], fontsize=7.5)
            if j == 0:
                ax.set_ylabel(MESURES.get(mesure, mesure))
            if i == 0:
                ax.set_title(libelle, fontsize=9)
    fig.suptitle("Sensibilité aux mécanismes d'implémentation "
                 "(police de l'article, ratio 0,10)",
                 fontsize=12, fontweight="bold")
    fig.tight_layout(rect=(0, 0, 1, 0.955))
    fig.savefig(sortie)
    plt.close(fig)
    print(f"  écrit : {sortie}")


def detail_beta(d: pd.DataFrame, sortie: Path) -> None:
    if d["contagion_beta"].nunique() < 2:
        print("  (beta ne varie pas) — figure détaillée ignorée")
        return
    fig, axes = plt.subplots(1, 3, figsize=(12, 3.8))
    mesures = ["ratio_max_violents", "nb_arrestations", "L_moyen"]

    for ax, mesure in zip(axes, mesures):
        for scenario, nom, couleur, marqueur in (
                ("nasse", "nasse", "#1f77b4", "o"),
                ("defile", "défilé", "#ff7f0e", "D")):
            sous = d[d["scenario"] == scenario]
            if sous.empty:
                continue
            agr = sous.groupby("contagion_beta")[mesure].agg(["mean", "std", "count"])
            erreur = agr["std"] / agr["count"].clip(lower=1) ** 0.5
            ax.errorbar(agr.index, agr["mean"], yerr=erreur, marker=marqueur,
                        color=couleur, capsize=3, linewidth=1.4, label=nom)
        ax.set_xlabel(r"$\beta$ (atténuation du relais de contagion)")
        ax.set_ylabel(MESURES.get(mesure, mesure))
        ax.set_xticks(sorted(d["contagion_beta"].dropna().unique()))
        ax.legend()

    fig.suptitle("Le relais de la contagion décide de l'émergence "
                 r"($\beta=0$ : v19 — $\beta=1$ : texte de l'article)",
                 fontsize=11, fontweight="bold")
    fig.tight_layout(rect=(0, 0, 1, 0.9))
    fig.savefig(sortie)
    plt.close(fig)
    print(f"  écrit : {sortie}")


def tableau(d: pd.DataFrame, sortie: Path) -> None:
    cles = [c for c in ["scenario", "contagion_beta", "k_liking",
                        "detection_par_acte", "contagion"] if c in d]
    mesures = ["ratio_max_violents", "nb_arrestations", "nb_arrestations_indues",
               "nb_violents_cumul", "L_moyen", "EmN_moyen"]
    t = d.groupby(cles)[mesures].agg(["mean", "std", "count"]).round(4)
    t.to_csv(sortie)
    print(f"  écrit : {sortie}")
    apercu = d.groupby(["scenario", "contagion_beta"])[
        ["ratio_max_violents", "nb_arrestations", "L_moyen"]].mean().round(4)
    print("\n=== Effet de beta ===")
    print(apercu.to_string())


def main() -> None:
    p = argparse.ArgumentParser(description=__doc__,
                                formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--campagne", default="sensibilite")
    p.add_argument("--racine", default=Path(__file__).resolve().parents[1], type=Path)
    a = p.parse_args()

    appliquer_style()
    d = charger(a.racine, a.campagne)
    dossier = dossier_figures(a.racine)
    grille(d, dossier / "sensibilite_grille.png")
    detail_beta(d, dossier / "sensibilite_beta.png")
    tableau(d, a.racine / "resultats" / "sensibilite_tableau.csv")


if __name__ == "__main__":
    main()

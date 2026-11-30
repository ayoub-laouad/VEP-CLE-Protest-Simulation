#!/usr/bin/env python3
"""
figures_figure3.py -- reproduction de la Figure 3 de Rosenberger et al. (2025).

Six panneaux :
  (a)(b) effet de la contagion émotionnelle
  (c)(d) effet de la présence d'objets destructibles
  (e)(f) effet du scénario et du ratio policiers-manifestants
Colonne de gauche : ratio maximum de manifestants violents.
Colonne de droite : nombre d'arrestations.
Chaque marqueur représente le résultat d'une simulation.

Usage :
    python3 scripts/figures_figure3.py                 # les deux modes
    python3 scripts/figures_figure3.py --mode base     # police de l'article
    python3 scripts/figures_figure3.py --mode BEN      # police émotionnelle PFE
"""
from __future__ import annotations

import argparse
import sys
from pathlib import Path

import pandas as pd
import matplotlib.pyplot as plt

sys.path.insert(0, str(Path(__file__).resolve().parent))
from vep_style import appliquer_style, dossier_figures, nuage_decale  # noqa: E402

DECALAGES = [-0.0075, -0.0025, 0.0025, 0.0075]


def charger(racine: Path, campagne: str) -> pd.DataFrame:
    f = racine / "resultats" / f"{campagne}_fusionne.csv"
    if not f.exists():
        sys.exit(f"{f} introuvable — lancez d'abord "
                 f"scripts/fusionner_resultats.py {campagne}")
    return pd.read_csv(f)


def panneau(ax, d: pd.DataFrame, mesure: str, facteur: str,
            titre: str, etiquette_facteur: tuple[str, str]) -> None:
    """Trace un panneau : 4 séries = scénario x présence du facteur."""
    i = 0
    for scenario, nom_scenario in (("nasse", "nasse"), ("defile", "défilé")):
        for present in (False, True):
            sous = d[(d["scenario"] == scenario) & (d[facteur] == present)]
            libelle = (f"{nom_scenario} "
                       f"{etiquette_facteur[1] if present else etiquette_facteur[0]}")
            style = {
                ("nasse", False):  ("#1f77b4", "o"),
                ("nasse", True):   ("#ff7f0e", "^"),
                ("defile", False): ("#2ca02c", "s"),
                ("defile", True):  ("#d62728", "D"),
            }[(scenario, present)]
            nuage_decale(ax, sous, "ratio_pm", mesure, DECALAGES[i],
                         style[0], style[1], libelle)
            i += 1
    ax.set_xlabel("ratio policiers-manifestants")
    ax.set_ylabel(_libelle(mesure))
    ax.set_title(titre, fontsize=9)
    ax.legend(loc="best", ncols=1)


def panneau_scenario(ax, d: pd.DataFrame, mesure: str, titre: str) -> None:
    for i, (scenario, nom, couleur, marqueur) in enumerate(
            [("nasse", "nasse", "#1f77b4", "o"),
             ("defile", "défilé", "#ff7f0e", "D")]):
        sous = d[d["scenario"] == scenario]
        nuage_decale(ax, sous, "ratio_pm", mesure,
                     -0.004 + 0.008 * i, couleur, marqueur, nom)
    ax.set_xlabel("ratio policiers-manifestants")
    ax.set_ylabel(_libelle(mesure))
    ax.set_title(titre, fontsize=9)
    ax.legend(loc="best")


def _libelle(mesure: str) -> str:
    from vep_style import MESURES
    return MESURES.get(mesure, mesure)


def construire(d: pd.DataFrame, mode: str, sortie: Path) -> None:
    d = d[d["mode"] == mode]
    if d.empty:
        print(f"  (aucune donnée pour le mode « {mode} ») — figure ignorée")
        return

    fig, axes = plt.subplots(3, 2, figsize=(10.5, 12))

    #  (a)(b) contagion : on ne garde que les points avec objets
    ab = d[d["objets"]]
    panneau(axes[0][0], ab, "ratio_max_violents", "contagion",
            "(a)  effet : contagion émotionnelle", ("sans CE", "avec CE"))
    panneau(axes[0][1], ab, "nb_arrestations", "contagion",
            "(b)  effet : contagion émotionnelle", ("sans CE", "avec CE"))

    #  (c)(d) objets : on ne garde que les points avec contagion
    cd = d[d["contagion"]]
    panneau(axes[1][0], cd, "ratio_max_violents", "objets",
            "(c)  effet : objets destructibles", ("sans objets", "avec objets"))
    panneau(axes[1][1], cd, "nb_arrestations", "objets",
            "(d)  effet : objets destructibles", ("sans objets", "avec objets"))

    #  (e)(f) scénario : contagion ET objets actifs
    ef = d[d["contagion"] & d["objets"]]
    panneau_scenario(axes[2][0], ef, "ratio_max_violents", "(e)  effet : scénario")
    panneau_scenario(axes[2][1], ef, "nb_arrestations", "(f)  effet : scénario")

    titre = ("police de l'article (mode base)" if mode == "base"
             else "police émotionnelle BEN (contribution PFE)")
    fig.suptitle(f"FIGURE 3 — violence et arrestations — {titre}",
                 fontsize=12, fontweight="bold")
    fig.tight_layout(rect=(0, 0, 1, 0.975))
    fig.savefig(sortie)
    plt.close(fig)
    print(f"  écrit : {sortie}")


def main() -> None:
    p = argparse.ArgumentParser(description=__doc__,
                                formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--campagne", default="figure3")
    p.add_argument("--mode", choices=["base", "BEN", "tous"], default="tous")
    p.add_argument("--racine", default=Path(__file__).resolve().parents[1], type=Path)
    a = p.parse_args()

    appliquer_style()
    d = charger(a.racine, a.campagne)
    dossier = dossier_figures(a.racine)
    modes = ["base", "BEN"] if a.mode == "tous" else [a.mode]
    for m in modes:
        construire(d, m, dossier / f"figure3_{m}.png")


if __name__ == "__main__":
    main()

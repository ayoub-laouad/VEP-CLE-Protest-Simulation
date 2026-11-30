#!/usr/bin/env python3
"""
vep_style.py -- réglages graphiques communs à toutes les figures du projet.

Objectif : des figures lisibles en noir et blanc comme en couleur, au format
d'un article scientifique (police 9 pt, 1 ou 2 colonnes).
"""
from __future__ import annotations

from pathlib import Path

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

#  Palette : un marqueur ET une couleur par série, pour rester lisible
#  en niveaux de gris (contrainte fréquente des actes de conférence).
SERIES = {
    ("nasse",  False): dict(couleur="#1f77b4", marqueur="o", nom="nasse"),
    ("nasse",  True):  dict(couleur="#ff7f0e", marqueur="^", nom="nasse"),
    ("defile", False): dict(couleur="#2ca02c", marqueur="s", nom="défilé"),
    ("defile", True):  dict(couleur="#d62728", marqueur="D", nom="défilé"),
}

MESURES = {
    "ratio_max_violents":     "ratio maximum de manifestants violents",
    "nb_arrestations":        "nombre d'arrestations",
    "nb_arrestations_indues": "arrestations indues (manifestant passif)",
    "max_policiers_agressifs": "pic de policiers agressifs",
    "nb_violents_cumul":      "manifestants devenus violents (cumul)",
    "L_moyen":                "appréciation moyenne de la police $L_p$",
    "EmN_moyen":              "détresse émotionnelle moyenne $EmN$",
}


def appliquer_style() -> None:
    plt.rcParams.update({
        "figure.dpi": 130,
        "savefig.dpi": 200,
        "savefig.bbox": "tight",
        "font.size": 9,
        "axes.titlesize": 9,
        "axes.labelsize": 9,
        "legend.fontsize": 7.5,
        "xtick.labelsize": 8,
        "ytick.labelsize": 8,
        "axes.grid": True,
        "grid.alpha": 0.25,
        "grid.linewidth": 0.5,
        "axes.spines.top": False,
        "axes.spines.right": False,
        "legend.framealpha": 0.9,
    })


def dossier_figures(racine: Path) -> Path:
    d = racine / "figures"
    d.mkdir(exist_ok=True)
    return d


def nuage_decale(ax, donnees, x, y, decalage: float,
                 couleur: str, marqueur: str, etiquette: str) -> None:
    """Nuage de points avec décalage horizontal (jitter) pour séparer les séries.

    C'est la convention de la Figure 3 de l'article : chaque marqueur est le
    résultat d'UNE simulation, les séries sont décalées pour rester lisibles.
    """
    if donnees.empty:
        return
    ax.scatter(donnees[x] + decalage, donnees[y],
               s=16, c=couleur, marker=marqueur, label=etiquette,
               alpha=0.85, linewidths=0.4, edgecolors="white")

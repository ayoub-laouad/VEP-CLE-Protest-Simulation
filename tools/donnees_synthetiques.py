#!/usr/bin/env python3
"""
donnees_synthetiques.py -- genere un jeu de resultats factice au format exact
produit par GAMA.

Sert a deux choses :
  * eprouver la chaine d'analyse (fusion, figures) sans lancer de simulation,
    notamment dans l'integration continue ;
  * verifier que le format de sortie de VEP_metriques.gaml et celui attendu
    par scripts/fusionner_resultats.py restent alignes.

Les valeurs n'ont AUCUNE signification scientifique : ne jamais les utiliser
pour illustrer un resultat.

Usage :
    python3 tools/donnees_synthetiques.py [campagne ...]
"""
from __future__ import annotations

import itertools
import random
import sys
from pathlib import Path

RACINE = Path(__file__).resolve().parents[1]
SORTIE = RACINE / "resultats"


def ligne(campagne, mode, scenario, contagion, objets, npol,
          beta, kL, detection, desescalade, theta):
    n0 = 200
    restants = n0 - random.randint(5, 50)
    base = (0.06 if beta > 0.5 else 0.008) * (1.6 if contagion else 0.15)
    base *= 1.3 if scenario == "nasse" else 1.0
    ratio = round(base * random.uniform(0.6, 1.6), 4)
    arrestations = int(random.uniform(5, 55)
                       * (1.2 if scenario == "defile" else 0.7)
                       * (1.0 if contagion else 0.1))
    indues = 0
    if mode == "BEN" and not desescalade:
        indues = max(0, int(random.uniform(0, 14) * (0.7 - theta) * 4))
    return [
        campagne, 0, mode, scenario, str(contagion).lower(), str(objets).lower(),
        npol, restants, n0, round(npol / n0, 4), ratio, arrestations, indues,
        random.randint(0, 6), random.randint(10, 90), random.randint(1000, 90000),
        round(random.uniform(0, 0.2), 3), random.randint(0, 12),
        random.randint(0, 900), random.randint(0, 20),
        round(-random.uniform(0.1, 0.95), 3), round(-random.uniform(0.5, 1.0), 3),
        round(random.uniform(0, 0.4), 3), round(random.uniform(0, 0.6), 3),
        round(random.uniform(0, 0.3), 3), round(random.uniform(0, 0.5), 3),
        theta, beta, kL, str(detection).lower(), str(desescalade).lower(),
        random.randint(0, 9000), random.randint(0, 900), random.randint(0, 9000),
        random.randint(1, 10 ** 6),
    ]


def ecrire(campagne: str, lignes: dict[str, list]) -> None:
    SORTIE.mkdir(exist_ok=True)
    for scenario, contenu in lignes.items():
        f = SORTIE / f"{campagne}_{scenario}.csv"
        f.write_text("\n".join(",".join(map(str, r)) for r in contenu) + "\n",
                     encoding="utf-8")
        print(f"  {f.relative_to(RACINE)} : {len(contenu)} lignes")


def figure3(n=3):
    lignes = {"nasse": [], "defile": []}
    for mode, sc, cont, obj, npol in itertools.product(
            ["base", "BEN"], ["nasse", "defile"], [True, False], [True, False],
            [10, 20, 30, 40, 48, 56]):
        for _ in range(n):
            lignes[sc].append(ligne("figure3", mode, sc, cont, obj, npol,
                                    1.0, 0.0017, True, False, 0.5))
    ecrire("figure3", lignes)


def sensibilite(n=3):
    lignes = {"nasse": [], "defile": []}
    for sc, beta, kL, det in itertools.product(
            ["nasse", "defile"], [0.0, 0.5, 1.0], [0.00085, 0.0017], [True, False]):
        for _ in range(n):
            lignes[sc].append(ligne("sensibilite", "base", sc, True, True, 20,
                                    beta, kL, det, False, 0.5))
    ecrire("sensibilite", lignes)


def theta(n=3):
    lignes = {"nasse": [], "defile": []}
    for sc, th, des, npol in itertools.product(
            ["nasse", "defile"], [0.35, 0.45, 0.5, 0.55, 0.65], [False, True], [10, 40]):
        for _ in range(n):
            lignes[sc].append(ligne("theta", "BEN", sc, True, True, npol,
                                    1.0, 0.0017, True, des, th))
    ecrire("theta", lignes)


CAMPAGNES = {"figure3": figure3, "sensibilite": sensibilite, "theta": theta}

if __name__ == "__main__":
    random.seed(20260801)
    demandees = sys.argv[1:] or list(CAMPAGNES)
    for nom in demandees:
        if nom not in CAMPAGNES:
            sys.exit(f"Campagne inconnue : {nom} (parmi {', '.join(CAMPAGNES)})")
        print(f"Campagne « {nom} » :")
        CAMPAGNES[nom]()
    print("\nATTENTION : donnees FACTICES, sans aucune valeur scientifique.")

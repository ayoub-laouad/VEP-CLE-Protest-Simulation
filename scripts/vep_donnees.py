"""
vep_donnees.py -- lecture des CSV bruts produits par GAMA.

GAMA ecrit une ligne par simulation, sans en-tete, en mode append
(`rewrite: false`). Ce module pose les 35 noms de colonnes, convertit les
types et rend un DataFrame. Il est le point d'entree commun de
`analyser.py` et `figures_memoire.py`.

Pour un tableau fusionne, type et lisible dans un tableur, utiliser plutot
`fusionner_resultats.py`, qui ecrit `resultats/<campagne>_fusionne.csv`.

Les fichiers sont cherches dans <projet>/resultats/, quel que soit le
repertoire courant.
"""
import pandas as pd, glob, numpy as np
from pathlib import Path

RESULTATS = Path(__file__).resolve().parent.parent / "resultats"
COLS = ["campagne","point_exp","mode","scenario","contagion","objets","nb_policiers",
        "manif_restants","manif_init","ratio_pm","ratio_max_violents","arrestations",
        "arrest_indues","max_pol_agressifs","nb_violents_cumul","cycles_violence_cumul",
        "ratio_max_retraite","objets_detruits","coups","desengagements","L_moy","L_min",
        "EmN_moy","sigma_moy","gamma_moy","alpha_moy","theta_mean","beta","k_liking",
        "detection_acte","desescalade","cyc_A","cyc_B","cyc_C","seed"]
BOOL = ["contagion","objets","detection_acte","desescalade"]

#  Les scripts d'exploration ecrivent aussi dans `resultats/`
#  (`*_fusionne.csv`, `*_tableau.csv`). Un fichier de campagne se reconnait a
#  son scenario dans le nom : on ne lit que ceux-la, sinon le glob avale les
#  tableaux derives et fausse les comptages.
def fichiers_campagne(motif):
    return [f for f in sorted(glob.glob(str(RESULTATS / motif)))
            if any(sc in Path(f).stem for sc in ("_nasse", "_defile"))
            and not Path(f).stem.endswith(("_fusionne", "_tableau"))]


def lire(motif):
    d = []
    for f in fichiers_campagne(motif):
        x = pd.read_csv(f, header=None, names=COLS)
        x["fichier"] = f
        d.append(x)
    d = pd.concat(d, ignore_index=True)
    for c in BOOL:
        d[c] = d[c].astype(str).str.strip().str.lower().eq("true")
    for c in COLS:
        if c not in BOOL + ["campagne","mode","scenario"]:
            d[c] = pd.to_numeric(d[c], errors="coerce")
    return d

CELLULE = ["scenario", "beta", "k_liking", "detection_acte"]


def sensibilite_equilibree(n: int = 12):
    """Campagne 1 (avec contagion) + rattrapage + temoin (sans contagion).

    Le plan factoriel `contagion = true` est ramene a `n` lignes par cellule :
    la cellule rejouee apres correction du defaut 1.4.3 en compte davantage
    (16 replications au lieu de 12) et un plan desequilibre fausserait les
    comparaisons entre facteurs.

    Le temoin `contagion = false` n'est pas tronque : ce n'est pas un plan
    factoriel mais un groupe de controle, servi tel quel a la section 1.
    """
    import pandas as pd
    d = pd.concat([lire("sensibilite_*.csv"), lire("rattrapage_*.csv")], ignore_index=True)
    plan = (d[d.contagion].sort_values("seed")
            .groupby(CELLULE, group_keys=False).head(n))
    return pd.concat([plan, d[~d.contagion]], ignore_index=True)


if __name__ == "__main__":
    for nom, motif in [("sensibilite", "sensibilite_*.csv"), ("rattrapage", "rattrapage_*.csv"),
                       ("figure3", "figure3_*.csv"), ("theta", "theta_*.csv")]:
        d = lire(motif)
        print(f"\n{'=' * 66}\n{nom.upper()} : {len(d)} lignes")
        print(d.groupby(["scenario", "contagion"]).size().to_string())

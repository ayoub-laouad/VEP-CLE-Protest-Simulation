#!/usr/bin/env python3
"""
analyser.py -- analyse statistique complete des trois campagnes.

Produit le contenu chiffre de `docs/08_resultats.md` : moyennes par cellule,
ecarts relatifs, tailles d'effet (d de Cohen), tests de Mann-Whitney et
correlations de Spearman.

    python3 scripts/analyser.py                 # a l'ecran
    python3 scripts/analyser.py > sortie.txt    # pour archivage

Le plan de sensibilite est ramene a 12 replications par cellule : la cellule
rejouee apres correction du defaut 1.4.3 en compte davantage, et un plan
desequilibre fausserait les comparaisons entre facteurs.
"""
import numpy as np
import pandas as pd
from scipy import stats

from vep_donnees import CELLULE, lire, sensibilite_equilibree

pd.set_option("display.width", 220)


def d_cohen(a, b):
    na, nb = len(a), len(b)
    sp = np.sqrt(((na-1)*a.var(ddof=1) + (nb-1)*b.var(ddof=1)) / (na+nb-2))
    return 0.0 if sp == 0 else (a.mean()-b.mean())/sp

def comparer(d, col, groupe, titre, cles=None):
    cles = cles or ["ratio_max_violents","nb_violents_cumul","cycles_violence_cumul",
                    "arrestations","objets_detruits","coups","L_moy","EmN_moy"]
    vals = sorted(d[groupe].unique())
    if len(vals) != 2: return
    A, B = d[d[groupe]==vals[0]], d[d[groupe]==vals[1]]
    print(f"\n--- {titre}  ({groupe}: {vals[0]} n={len(A)}  vs  {vals[1]} n={len(B)}) ---")
    print(f"{'indicateur':<26}{str(vals[0]):>12}{str(vals[1]):>12}{'Δ%':>9}{'d':>8}{'p':>10}")
    for k in cles:
        a, b = A[k].dropna(), B[k].dropna()
        if a.empty or b.empty: continue
        dm = 100*(b.mean()-a.mean())/a.mean() if a.mean() else float('nan')
        p = stats.mannwhitneyu(a, b).pvalue
        print(f"{k:<26}{a.mean():>12.3f}{b.mean():>12.3f}{dm:>8.0f}%{d_cohen(b,a):>8.2f}{p:>10.4f}")


sens = sensibilite_equilibree(12)
plan = sens[sens.contagion].groupby(CELLULE).size()
print(f"SENSIBILITE : {len(sens)} lignes -- plan factoriel {plan.sum()} "
      f"({len(plan)} cellules de {plan.min()} a {plan.max()} replications), "
      f"temoin {(~sens.contagion).sum()}")

print("\n" + "="*90)
print(" 1. AFFIRMATION CENTRALE DE L'ARTICLE -- sans contagion, la violence disparait")
print("="*90)
ref = sens[(sens.beta==1.0) & (sens.k_liking==0.0017)]
for sc in ["nasse","defile"]:
    sub = pd.concat([sens[(sens.scenario==sc) & (~sens.contagion)],
                     ref[(ref.scenario==sc) & (ref.contagion)]])
    comparer(sub, None, "contagion", f"scenario {sc.upper()}")

print("\n" + "="*90)
print(" 2. CONTRASTE NASSE / DEFILE  (avec contagion, plan complet)")
print("="*90)
comparer(sens[sens.contagion], None, "scenario", "nasse vs defile")

print("\n" + "="*90)
print(" 3. SENSIBILITE AUX MECANISMES NON DOCUMENTES")
print("="*90)
c = sens[sens.contagion]
comparer(c[c.beta.isin([0.0,1.0])], None, "beta", "relais de contagion : attenue vs sans perte")
comparer(c, None, "k_liking", "k_L : texte (8,5e-4) vs code (1,7e-3)")
comparer(c, None, "detection_acte", "detection : sur l'ETAT vs sur l'ACTE")


f = lire("figure3_*.csv")
print("="*92)
print(" CAMPAGNE 2 -- FIGURE 3 : effet du ratio policiers-manifestants (144 simulations)")
print("="*92)
for sc in ["nasse","defile"]:
    d = f[f.scenario==sc]
    print(f"\n  {sc.upper()}")
    print(f"  {'ratio':>7}{'polic.':>8}{'rmv':>10}{'arrest.':>10}{'indues':>9}"
          f"{'viol.cum':>11}{'objets':>9}{'coups':>10}{'L_moy':>9}")
    for r, g in d.groupby("ratio_pm"):
        print(f"  {r:>7.2f}{g.nb_policiers.iloc[0]:>8.0f}{g.ratio_max_violents.mean():>10.4f}"
              f"{g.arrestations.mean():>10.1f}{g.arrest_indues.mean():>9.1f}"
              f"{g.nb_violents_cumul.mean():>11.1f}{g.objets_detruits.mean():>9.1f}"
              f"{g.coups.mean():>10.0f}{g.L_moy.mean():>9.3f}")
    for k in ["ratio_max_violents","arrestations","nb_violents_cumul","coups"]:
        rho, p = stats.spearmanr(d.ratio_pm, d[k])
        print(f"    Spearman ratio vs {k:<22} rho={rho:+.3f}  p={p:.4f}")

print("\n" + "="*92)
print(" CAMPAGNE 3 -- CONTRIBUTION PFE : balayage du seuil de derapage theta (120 simulations)")
print("="*92)
t = lire("theta_*.csv")
for sc in ["nasse","defile"]:
    d = t[t.scenario==sc]
    print(f"\n  {sc.upper()}  (police BEN, 20 policiers)")
    print(f"  {'theta':>7}{'desesc.':>9}{'alpha_moy':>11}{'pol.agr.max':>13}{'indues':>9}"
          f"{'arrest.':>9}{'rmv':>9}{'viol.cum':>10}{'sigma':>8}{'L_moy':>9}{'deseng.':>9}")
    for (th, de), g in d.groupby(["theta_mean","desescalade"]):
        print(f"  {th:>7.2f}{str(de):>9}{g.alpha_moy.mean():>11.3f}{g.max_pol_agressifs.mean():>13.1f}"
              f"{g.arrest_indues.mean():>9.1f}{g.arrestations.mean():>9.1f}"
              f"{g.ratio_max_violents.mean():>9.4f}{g.nb_violents_cumul.mean():>10.1f}"
              f"{g.sigma_moy.mean():>8.3f}{g.L_moy.mean():>9.3f}{g.desengagements.mean():>9.1f}")
    for k in ["max_pol_agressifs","arrest_indues","ratio_max_violents","nb_violents_cumul","L_moy"]:
        rho, p = stats.spearmanr(d.theta_mean, d[k])
        print(f"    Spearman theta vs {k:<20} rho={rho:+.3f}  p={p:.4f}")
    A, B = d[~d.desescalade], d[d.desescalade]
    print(f"    -- desescalade OFF (n={len(A)}) vs ON (n={len(B)}) --")
    for k in ["L_moy","ratio_max_violents","nb_violents_cumul","arrestations","arrest_indues",
              "desengagements","coups"]:
        p = stats.mannwhitneyu(A[k], B[k]).pvalue
        dm = 100*(B[k].mean()-A[k].mean())/A[k].mean() if A[k].mean() else float('nan')
        print(f"      {k:<22}{A[k].mean():>10.3f}{B[k].mean():>10.3f}{dm:>8.0f}%"
              f"{d_cohen(B[k],A[k]):>8.2f}{p:>10.4f}")

#!/usr/bin/env python3
"""
figures_memoire.py -- les six figures retenues pour le memoire.

Contrairement aux figures d'exploration (`figures_figure3.py`,
`figures_sensibilite.py`, `figures_theta.py`) qui montrent chaque simulation,
celles-ci montrent des MOYENNES avec intervalle de confiance a 95 %, au format
d'un article scientifique, en PNG et en PDF.

    python3 scripts/figures_memoire.py

Correspondance avec docs/08_resultats.md :
    fig1_ratio_policiers    section 4
    fig2_contagion_temoin   section 1
    fig3_mecanismes         section 3
    fig4_theta_derapage     section 5, H1 et H2
    fig5_desescalade        section 5, H3
    fig6_scenarios          section 2
"""
import matplotlib; matplotlib.use("Agg")
import matplotlib.pyplot as plt, pandas as pd, numpy as np
from vep_donnees import lire, sensibilite_equilibree
from pathlib import Path

plt.rcParams.update({"font.family":"DejaVu Sans","font.size":9,"axes.grid":True,
    "grid.alpha":.25,"grid.linewidth":.5,"axes.spines.top":False,"axes.spines.right":False,
    "figure.dpi":150,"savefig.bbox":"tight","axes.labelsize":9,"axes.titlesize":9.5})
OUT = Path(__file__).resolve().parent.parent / "figures"
OUT.mkdir(exist_ok=True)
BLEU, ORANGE, GRIS, VERT = "#2A4B7C", "#C1571E", "#8A8A8A", "#2E7D5B"
LBL = {"nasse":"Nasse","defile":"Défilé"}

def enr(fig, nom):
    for ext in ("png","pdf"): fig.savefig(OUT/f"{nom}.{ext}")
    plt.close(fig); print("  ", nom)

def moy_ic(g, k):
    m = g[k].mean(); s = g[k].std(ddof=1); n = len(g)
    return m, 1.96*s/np.sqrt(n) if n > 1 else 0.0

sens = sensibilite_equilibree(12)
f3 = lire("figure3_*.csv"); th = lire("theta_*.csv")

# ---------------------------------------------------------------- FIGURE 1
fig, ax = plt.subplots(1, 2, figsize=(7.2, 2.9))
for a, (k, ylab) in zip(ax, [("ratio_max_violents","Ratio maximum de manifestants violents"),
                             ("arrestations","Nombre d'arrestations")]):
    for sc, col, mk in [("nasse",BLEU,"o"), ("defile",ORANGE,"s")]:
        d = f3[f3.scenario==sc].groupby("ratio_pm")
        x = [r for r,_ in d]; y=[]; e=[]
        for _, g in d:
            m, ic = moy_ic(g, k); y.append(m); e.append(ic)
        a.errorbar(x, y, yerr=e, marker=mk, ms=4, lw=1.4, capsize=2.5,
                   color=col, label=LBL[sc])
    a.set_xlabel("Ratio policiers / manifestants"); a.set_ylabel(ylab)
ax[0].set_ylim(bottom=0); ax[1].set_ylim(bottom=0); ax[0].legend(frameon=False, fontsize=8)
fig.suptitle("Figure 3 — effet du ratio policiers-manifestants (144 simulations, 6 réplications, IC 95 %)",
             fontsize=9, y=1.04)
enr(fig, "fig1_ratio_policiers")

# ---------------------------------------------------------------- FIGURE 2
ref = sens[(sens.beta==1.0)&(sens.k_liking==0.0017)]
IND = [("nb_violents_cumul","Manifestants devenus\nviolents (cumul)"),
       ("arrestations","Arrestations"),
       ("EmN_moy","Émotions négatives\nmoyennes"),
       ("ratio_max_violents","Ratio maximum\nde violents")]
fig, ax = plt.subplots(1, 4, figsize=(8.4, 2.7))
for a, (k, t) in zip(ax, IND):
    for i, sc in enumerate(["nasse","defile"]):
        off = sens[(sens.scenario==sc)&(~sens.contagion)]
        on  = ref[(ref.scenario==sc)&(ref.contagion)]
        for j, (d, c, lab) in enumerate([(off,GRIS,"sans"),(on,[BLEU,ORANGE][i],"avec")]):
            m, ic = moy_ic(d, k)
            a.bar(i*2.6+j, m, yerr=ic, width=.85, color=c, capsize=3,
                  label=lab if i==0 else None, edgecolor="white", linewidth=.6)
    a.set_xticks([0.5, 3.1]); a.set_xticklabels(["Nasse","Défilé"]); a.set_title(t, fontsize=8.5)
ax[0].legend(title="Contagion", frameon=False, fontsize=7.5, title_fontsize=7.5)
fig.suptitle("Effet de la contagion émotionnelle — β = 1,0 et k_L = 1,7·10⁻³ contre témoin sans contagion",
             fontsize=9, y=1.06)
enr(fig, "fig2_contagion_temoin")

# ---------------------------------------------------------------- FIGURE 3
c = sens[sens.contagion]
FACT = [("beta","Relais de contagion β",[0.0,0.5,1.0],["0,0","0,5","1,0"]),
        ("k_liking","Érosion de l'appréciation k_L",[0.00085,0.0017],["8,5·10⁻⁴\n(texte)","1,7·10⁻³\n(code)"]),
        ("detection_acte","Détection de la violence",[False,True],["sur l'état","sur l'acte"])]
fig, ax = plt.subplots(2, 3, figsize=(7.6, 4.4), sharey="row")
for j, (fa, titre, vals, lab) in enumerate(FACT):
    for i, (k, ylab) in enumerate([("nb_violents_cumul","Flux\n(violents cumulés)"),
                                   ("ratio_max_violents","Stock\n(ratio max de violents)")]):
        a = ax[i, j]
        for x, v in enumerate(vals):
            g = c[c[fa]==v]; m, ic = moy_ic(g, k)
            a.bar(x, m, yerr=ic, width=.6, color=[BLEU,ORANGE][i], capsize=3,
                  edgecolor="white", linewidth=.6)
        a.set_xticks(range(len(vals))); a.set_xticklabels(lab, fontsize=7.5)
        if j == 0: a.set_ylabel(ylab)
        if i == 0: a.set_title(titre, fontsize=8.5)
fig.suptitle("Le flux répond aux paramètres émotionnels, le stock répond à la détection",
             fontsize=9, y=1.0)
enr(fig, "fig3_mecanismes")

# ---------------------------------------------------------------- FIGURE 4
fig, ax = plt.subplots(1, 3, figsize=(8.2, 2.9))
for a, (k, ylab) in zip(ax, [("max_pol_agressifs","Policiers en dérapage (pic, /20)"),
                             ("arrest_indues","Arrestations indues"),
                             ("ratio_max_violents","Ratio maximum de violents")]):
    for sc, col, mk in [("nasse",BLEU,"o"), ("defile",ORANGE,"s")]:
        d = th[(th.scenario==sc)&(~th.desescalade)].groupby("theta_mean")
        x=[t for t,_ in d]; y=[]; e=[]
        for _, g in d:
            m, ic = moy_ic(g, k); y.append(m); e.append(ic)
        a.errorbar(x, y, yerr=e, marker=mk, ms=4, lw=1.4, capsize=2.5, color=col, label=LBL[sc])
    a.set_xlabel("Seuil moyen de dérapage θ̄"); a.set_ylabel(ylab); a.set_ylim(bottom=0)
ax[2].axvspan(0.48, 0.52, color=VERT, alpha=.12, lw=0)
ax[2].annotate("optimum", xy=(0.50, ax[2].get_ylim()[1]*.15), fontsize=7.5,
               color=VERT, ha="center")
ax[0].legend(frameon=False, fontsize=8)
fig.suptitle("Contribution PFE — le seuil de dérapage policier gouverne les arrestations indues, "
             "et la violence est minimale à θ̄ ≈ 0,50", fontsize=9, y=1.04)
enr(fig, "fig4_theta_derapage")

# ---------------------------------------------------------------- FIGURE 5
fig, ax = plt.subplots(1, 3, figsize=(8.2, 2.9))
for a, (k, ylab) in zip(ax, [("L_moy","Appréciation moyenne de la police L"),
                             ("ratio_max_violents","Ratio maximum de violents"),
                             ("nb_violents_cumul","Violents cumulés")]):
    for sc, col in [("nasse",BLEU), ("defile",ORANGE)]:
        for de, ls, mk in [(False,"--","o"), (True,"-","^")]:
            d = th[(th.scenario==sc)&(th.desescalade==de)].groupby("theta_mean")
            x=[t for t,_ in d]; y=[moy_ic(g,k)[0] for _,g in d]
            a.plot(x, y, ls, marker=mk, ms=4, lw=1.4, color=col, alpha=1 if de else .55,
                   label=f"{LBL[sc]} — désesc. {'ON' if de else 'OFF'}")
    a.set_xlabel("Seuil moyen de dérapage θ̄"); a.set_ylabel(ylab)
ax[0].legend(frameon=False, fontsize=7)
fig.suptitle("Extension — la posture de désescalade répare l'appréciation L et abaisse la violence",
             fontsize=9, y=1.04)
enr(fig, "fig5_desescalade")

# ---------------------------------------------------------------- FIGURE 6
fig, ax = plt.subplots(1, 3, figsize=(7.8, 2.8))
for a, (k, ylab) in zip(ax, [("ratio_max_violents","Ratio maximum de violents"),
                             ("arrestations","Arrestations"),
                             ("objets_detruits","Objets détruits")]):
    for i, sc in enumerate(["nasse","defile"]):
        g = c[c.scenario==sc]; m, ic = moy_ic(g, k)
        a.bar(i, m, yerr=ic, width=.55, color=[BLEU,ORANGE][i], capsize=3,
              edgecolor="white", linewidth=.6)
    a.set_xticks([0,1]); a.set_xticklabels(["Nasse","Défilé"]); a.set_ylabel(ylab)
fig.suptitle("Contraste entre scénarios — 288 simulations, plan de sensibilité complet",
             fontsize=9, y=1.03)
enr(fig, "fig6_scenarios")
print("\nFigures ecrites dans", OUT)

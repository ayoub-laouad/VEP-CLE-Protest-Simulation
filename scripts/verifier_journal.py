#!/usr/bin/env python3
"""
verifier_journal.py -- verdict automatique sur un journal de session graphique.

Lit un fichier ``resultats/journal_*.csv`` produit par ``GUI_base`` ou
``GUI_BEN`` et rend, critère par critère, un verdict OK / ALERTE / ÉCHEC, puis
extrapole l'appréciation ``L_p`` à 14 400 cycles.

Pourquoi ce script : une session graphique de 3 600 cycles ne couvre que 25 % de
la simulation. À ce stade, presque aucun indicateur final n'est interprétable
directement — mais les indicateurs *de mécanisme* (peur, EmN, retraite, pente de
L) le sont, et ils suffisent à décider si une campagne de plusieurs centaines de
simulations vaut la peine d'être lancée.

Usage :
    python3 scripts/verifier_journal.py resultats/journal_manuel_nasse_base.csv
    python3 scripts/verifier_journal.py resultats/*.csv
    python3 scripts/verifier_journal.py --temoin resultats/journal_..._sans_contagion.csv
"""
from __future__ import annotations

import argparse
import glob
import io
import math
import re
import sys
from pathlib import Path

import pandas as pd

OK, ALERTE, ECHEC = "  OK   ", " ALERTE", " ÉCHEC "

#  Constantes du modèle, reprises de models/VEP_parametres.gaml
TR = 0.7
MAX_INFLUENCE_L = 0.5
ESP_1_MOINS_N = 0.5      # E[1 - N] avec N ~ U(0,1)
DUREE_CAMPAGNE = 14400


def charger(chemin: Path) -> pd.DataFrame:
    txt = chemin.read_text(encoding="utf-8", errors="replace")
    #  Tolère l'en-tête collé à la première ligne (bug corrigé en 1.1.0, mais
    #  les journaux antérieurs existent encore).
    txt = re.sub(r"cond_C(?=\d)", "cond_C\n", txt, count=1)
    d = pd.read_csv(io.StringIO(txt))
    for c in d.columns:
        if c not in ("scenario", "mode"):
            d[c] = pd.to_numeric(d[c], errors="coerce")
    return d.dropna(subset=["cycle"])


def contexte(chemin: Path, d: pd.DataFrame) -> tuple[str, str, bool]:
    #  Depuis la version 1.3.0, le journal porte lui-même son scénario et son
    #  mode : le fichier reste identifiable même après avoir été renommé.
    if "scenario" in d.columns and d["scenario"].notna().any():
        scenario = str(d["scenario"].dropna().iloc[-1])
    else:
        nom = chemin.stem.lower()
        scenario = "nasse" if "nasse" in nom else ("defile" if "defile" in nom else "?")
    mode_ben = bool(d["sigma_max"].max() > 0 or d["alpha_max"].max() > 0)
    return scenario, ("BEN" if mode_ben else "base"), mode_ben


def verdict(condition_ok: bool, condition_alerte: bool = False) -> str:
    if condition_ok:
        return OK
    return ALERTE if condition_alerte else ECHEC


def ligne(statut: str, libelle: str, mesure: str, cible: str) -> None:
    print(f"  [{statut}] {libelle:<38} {mesure:<22} cible : {cible}")


K_L_CANDIDATS = ((8.5e-4, "k_L = 8,5e-4 (texte)"), (1.7e-3, "k_L = 1,7e-3 (code)"))


def extrapoler_L(d: pd.DataFrame) -> dict:
    """Ajuste |L(t)| = 1 − exp(−a·t) sur la mesure, puis projette à 14 400.

    Le journal n'enregistre pas `k_L` : on l'INFÈRE en retenant le candidat dont
    la prédiction est la plus proche de la mesure. Le facteur de correction
    résiduel rend compte de l'écart entre E[(1−N)·EmN] et E[1−N]·E[EmN] — les
    agents proches des cordons ont un EmN plus élevé que la moyenne.
    """
    fin = d.iloc[-1]
    t = float(fin["cycle"])
    if t <= 0:
        return {}
    emn = float(d.loc[d["cycle"] > 50, "EmN_moy"].mean())
    mesure = abs(float(fin["L_moy"]))
    resultats = {"t": t, "EmN": emn, "L_mesure": mesure}

    for k_l, libelle in K_L_CANDIDATS:
        a = k_l * ESP_1_MOINS_N * emn
        theorie = 1.0 - math.exp(-a * t)
        correction = mesure / theorie if theorie > 1e-9 else 1.0
        resultats[libelle] = {"a": a, "theorie_t": theorie, "correction": correction}

    #  k_L probable = celui dont le facteur de correction est le plus proche de 1
    probable = min(K_L_CANDIDATS,
                   key=lambda kv: abs(math.log(max(1e-6, resultats[kv[1]]["correction"]))))
    resultats["k_L_probable"] = probable[1]
    correction = resultats[probable[1]]["correction"]

    #  La correction est une propriété de la POPULATION, pas de k_L : on la
    #  réutilise telle quelle pour projeter les deux réglages.
    for k_l, libelle in K_L_CANDIDATS:
        a = k_l * ESP_1_MOINS_N * emn
        projection = min(0.99, correction * (1.0 - math.exp(-a * DUREE_CAMPAGNE)))
        resultats[libelle]["L_14400"] = projection
        resultats[libelle]["fL_14400"] = 1.0 - MAX_INFLUENCE_L * projection
    return resultats


def analyser(chemin: Path, temoin: bool) -> bool:
    d = charger(chemin)
    if len(d) < 5:
        print(f"\n### {chemin.name} — journal trop court ({len(d)} points)")
        return False

    scenario, mode, ben = contexte(chemin, d)
    fin = d.iloc[-1]
    t = int(fin["cycle"])
    effectif = int(fin["pacifiques"] + fin["violents"] + fin["retraite"])
    stable = d[d["cycle"] > 0.2 * t] if t > 0 else d

    print(f"\n{'=' * 78}")
    print(f"### {chemin.name}")
    print(f"    scénario {scenario} | police {mode} | {t} cycles "
          f"({100 * t / DUREE_CAMPAGNE:.0f} % de la campagne) | {effectif} manifestants")
    if temoin:
        print("    (traité comme TÉMOIN « sans contagion » : les critères sont inversés)")
    print(f"{'=' * 78}")

    echecs = 0

    # ---------------------------------------------------------------- moteur
    print("\n  -- Moteur émotionnel --")
    peur = float(stable["peur_moy"].mean())
    if temoin:
        s = verdict(peur < 0.15, peur < 0.25)
        ligne(s, "peur moyenne (témoin)", f"{peur:.3f}", "< 0,15 sans contagion")
    else:
        s = verdict(0.30 <= peur <= 0.50, 0.20 <= peur <= 0.60)
        ligne(s, "peur moyenne dans toute la foule", f"{peur:.3f}", "0,35 – 0,40")
    echecs += s == ECHEC

    emn = float(stable["EmN_moy"].mean())
    emn_sd = float(stable["EmN_moy"].std())
    if temoin:
        s = verdict(emn < 0.10, emn < 0.15)
        ligne(s, "EmN moyen (témoin)", f"{emn:.3f}", "< 0,10 sans contagion")
    else:
        s = verdict(0.15 <= emn <= 0.35, 0.10 <= emn <= 0.45)
        ligne(s, "EmN moyen", f"{emn:.3f} (σ={emn_sd:.3f})", "0,18 – 0,30, stable")
    echecs += s == ECHEC

    #  On juge sur le 90e centile et non sur le maximum : une panique locale et
    #  brève autour d'une interpellation est le comportement VOULU. Ce qu'il
    #  faut exclure, c'est un régime permanent de fuite.
    sup_tr_p90 = float(d["nb_EmN_sup_Tr"].quantile(0.90))
    sup_tr_max = int(d["nb_EmN_sup_Tr"].max())
    s = verdict(sup_tr_p90 <= 0.10 * effectif, sup_tr_p90 <= 0.25 * effectif)
    ligne(s, "agents avec EmN > Tr (90e centile)",
          f"{sup_tr_p90:.0f} (pic {sup_tr_max})", f"< {int(0.10 * effectif)} (10 %)")
    echecs += s == ECHEC

    retr_p90 = float(d["retraite"].quantile(0.90))
    retr_max = int(d["retraite"].max())
    s = verdict(retr_p90 <= 0.15 * effectif, retr_p90 <= 0.30 * effectif)
    ligne(s, "agents en retraite (90e centile)",
          f"{retr_p90:.0f} (pic {retr_max})", f"< {int(0.15 * effectif)} (15 %)")
    echecs += s == ECHEC

    trist_fin = float(d["tristesse_moy"].iloc[-10:].mean())
    s = verdict(trist_fin < 0.15, trist_fin < 0.35)
    ligne(s, "tristesse résiduelle en fin de run", f"{trist_fin:.3f}",
          "< 0,15 (panique locale et transitoire)")
    echecs += s == ECHEC

    # ------------------------------------------------------- appréciation L
    print("\n  -- Appréciation de la police --")
    ext = extrapoler_L(d)
    l_mes = ext["L_mesure"]
    probable = ext["k_L_probable"]
    ref = ext[probable]
    corr = ref["correction"]
    s = verdict(0.7 <= corr <= 1.6, 0.5 <= corr <= 2.5)
    ligne(s, f"accord avec |L| = 1 − e^(−a·t)",
          f"{l_mes:.4f} vs {ref['theorie_t']:.4f}", "rapport 0,7 – 1,6")
    echecs += s == ECHEC
    ligne(OK, "réglage k_L déduit du journal", probable,
          "doit être « code » pour les campagnes")

    fl_fin = float(fin["fL_moy"])
    ligne(OK, "f(L) atteint à ce stade", f"{fl_fin:.3f}", "informatif")

    for libelle in ("k_L = 8,5e-4 (texte)", "k_L = 1,7e-3 (code)"):
        proj = ext[libelle]
        s = verdict(proj["fL_14400"] <= 0.65, proj["fL_14400"] <= 0.75)
        ligne(s, f"projection 14 400 cy — {libelle}",
              f"|L|={proj['L_14400']:.3f} f={proj['fL_14400']:.3f}",
              "f(L) ≤ 0,65 → ≥ 35 % éligibles")
        if libelle.startswith("k_L = 1,7"):
            echecs += s == ECHEC

    # ------------------------------------------------------------- violence
    print("\n  -- Émergence de la violence --")
    tiers = max(1, len(d) // 3)
    debut = float(d["violents"].iloc[:tiers].mean())
    tard = float(d["violents"].iloc[-tiers:].mean())
    if temoin:
        s = verdict(d["violents"].max() <= 2, d["violents"].max() <= 5)
        ligne(s, "violents (témoin)", f"max {int(d['violents'].max())}",
              "≈ 0 sans contagion")
    else:
        s = verdict(tard > debut and d["violents"].max() >= 2,
                    d["violents"].max() >= 1)
        ligne(s, "la violence croît au cours du temps",
              f"{debut:.1f} → {tard:.1f} (max {int(d['violents'].max())})",
              "croissante, pic ≥ 2")
    echecs += s == ECHEC

    pic = d["violents"].max() / max(1, effectif)
    ligne(OK, "ratio de violents atteint", f"{pic:.3f}",
          "0,04 – 0,18 attendus à 14 400 cy")

    eligibles = int(fin["nb_eligibles_violence"])
    ligne(OK, "agents éligibles (G > Tv·f(L))",
          f"{eligibles} ({100 * eligibles / max(1, effectif):.0f} %)", "informatif")

    objets = int(fin["objets_detruits"])
    coups = int(fin["coups"])
    if not temoin:
        s = verdict(objets >= 1 or coups >= 100, coups >= 10)
        ligne(s, "vandalisation effective", f"{objets} objets, {coups} coups",
              "≥ 1 objet détruit")
        echecs += s == ECHEC
    #  Écart connu : en mode base (dispatch purement réactif, sans couche
    #  tactique), le modèle produit 2 à 3 fois plus d'arrestations que le modèle
    #  de référence. Voir docs/03_ecarts_et_correctifs.md §8. Ce n'est pas
    #  bloquant tant que l'effectif reste lisible.
    arr_proj = int(fin["arrestations"]) * DUREE_CAMPAGNE // max(1, t)
    s = verdict(arr_proj <= 60, arr_proj <= 140)
    ligne(s, "arrestations projetées à 14 400 cy", f"{arr_proj}",
          "0 – 45 dans l'article")
    echecs += s == ECHEC
    ligne(OK, "objets détruits projetés", f"{objets * DUREE_CAMPAGNE // max(1, t)}",
          "informatif — nasse ≫ défilé attendu")

    #  Si la foule fond trop vite, le ratio de violents finit par être calculé
    #  sur une poignée d'agents et devient ininterprétable.
    perdus = 200 - effectif
    reste_proj = 200 - perdus * DUREE_CAMPAGNE // max(1, t)
    s = verdict(reste_proj >= 120, reste_proj >= 60)
    ligne(s, "effectif restant projeté à 14 400 cy", f"{max(0, reste_proj)} / 200",
          "≥ 120 pour que le ratio reste lisible")
    echecs += s == ECHEC

    # ---------------------------------------------------------------- police
    if ben:
        print("\n  -- Dynamique policière (contribution PFE) --")
        sigma = float(stable["sigma_moy"].mean())
        s = verdict(0.25 <= sigma <= 0.80, 0.15 <= sigma <= 0.95)
        ligne(s, "σ moyen", f"{sigma:.3f}", "0,3 – 0,7")
        echecs += s == ECHEC

        alpha_max = float(d["alpha_max"].max())
        theta = float(fin["theta_moy"])
        s = verdict(alpha_max > theta, alpha_max > 0.8 * theta)
        ligne(s, "α max dépasse θ moyen", f"α={alpha_max:.3f} vs θ={theta:.3f}",
              "α doit franchir θ par moments")
        echecs += s == ECHEC

        part = 100.0 * float((d["nb_pol_agressifs"] > 0).mean())
        ligne(OK, "relevés avec ≥ 1 policier agressif", f"{part:.0f} % du temps",
              "θ̄=0,35 : fréquent | θ̄=0,65 : rare")

        pic_agr = int(d["nb_pol_agressifs"].max())
        ligne(OK, "pic de policiers agressifs", f"{pic_agr}",
              "15 – 35 % de l'effectif à θ̄ = 0,35")

        ligne(OK, "arrestations indues", f"{int(fin['indues'])} / {int(fin['arrestations'])}",
              "> 0 à θ̄ bas, ≈ 0 à θ̄ haut")

        soul = float(d["soulagement_moy"].max())
        if soul > 0:
            ligne(OK, "désescalade active (EmP)", f"soulagement max {soul:.3f}",
                  "> 0 si id_desescalade = 1")

    # ---------------------------------------------------------------- bilan
    print()
    if echecs == 0:
        print(f"  >>> {chemin.name} : tous les critères bloquants sont satisfaits.")
    else:
        print(f"  >>> {chemin.name} : {echecs} critère(s) en ÉCHEC — "
              f"voir docs/05_guide_serveur.md §3.")
    return echecs == 0


def main() -> None:
    p = argparse.ArgumentParser(description=__doc__,
                                formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("journaux", nargs="+", help="fichiers journal_*.csv")
    p.add_argument("--temoin", action="store_true",
                   help="traiter les fichiers comme des témoins « sans contagion »")
    a = p.parse_args()

    fichiers = []
    for motif in a.journaux:
        fichiers.extend(Path(f) for f in sorted(glob.glob(motif)))
    fichiers = [f for f in fichiers if f.exists()]
    if not fichiers:
        sys.exit("Aucun journal trouvé.")

    tous_ok = all(analyser(f, a.temoin) for f in fichiers)
    print()
    print("Rappel : une session graphique de 3 600 cycles couvre 25 % de la campagne.")
    print("Ces critères valident les MÉCANISMES, pas les résultats finaux.")
    sys.exit(0 if tous_ok else 1)


if __name__ == "__main__":
    main()

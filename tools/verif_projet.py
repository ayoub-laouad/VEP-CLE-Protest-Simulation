#!/usr/bin/env python3
"""
verif_projet.py -- verification statique du projet avant envoi sur le serveur.

GAMA est le seul validateur faisant autorite pour GAML ; ce script attrape en
amont les erreurs les plus couteuses (une erreur de compilation decouverte
apres trois jours de file d'attente sur le serveur, c'est trois jours perdus) :

  1. equilibre des accolades, parentheses et crochets, fichier par fichier ;
  2. chaines de caracteres non fermees ;
  3. presence de la declaration `model` en tete ;
  4. resolution des `import` (chemins relatifs existants) ;
  5. especes affichees dans un `display` mais jamais declarees ;
  6. correspondance entre les colonnes du `save [...]` de VEP_metriques.gaml et
     la liste COLONNES de scripts/fusionner_resultats.py ;
  7. caracteres non ASCII dans les fichiers GAML (GAMA headless y est sensible
     selon la locale du serveur).

Usage :
    python3 tools/verif_projet.py
    python3 tools/verif_projet.py --strict     # sortie non nulle au moindre avertissement
"""
from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

PAIRES = {"}": "{", ")": "(", "]": "["}
OUVRANTS = set(PAIRES.values())

erreurs: list[str] = []
avertissements: list[str] = []


def sans_commentaires_ni_chaines(texte: str) -> tuple[str, list[int]]:
    """Retire commentaires et chaines ; renvoie le texte nettoye et les lignes
    ou une chaine reste ouverte en fin de ligne."""
    sortie = []
    lignes_suspectes = []
    i, n = 0, len(texte)
    ligne = 1
    dans_bloc = False
    while i < n:
        c = texte[i]
        if c == "\n":
            ligne += 1
            sortie.append(c)
            i += 1
        elif dans_bloc:
            if texte.startswith("*/", i):
                dans_bloc = False
                i += 2
            else:
                i += 1
        elif texte.startswith("/*", i):
            dans_bloc = True
            i += 2
        elif texte.startswith("//", i):
            while i < n and texte[i] != "\n":
                i += 1
        elif c == '"':
            debut = ligne
            i += 1
            while i < n and texte[i] != '"':
                if texte[i] == "\n":
                    lignes_suspectes.append(debut)
                    break
                if texte[i] == "\\":
                    i += 1
                i += 1
            i += 1
        else:
            sortie.append(c)
            i += 1
    return "".join(sortie), lignes_suspectes


def verifier_equilibre(chemin: Path) -> None:
    texte = chemin.read_text(encoding="utf-8")
    propre, chaines = sans_commentaires_ni_chaines(texte)
    for l in chaines:
        erreurs.append(f"{chemin.name}:{l} chaine de caracteres non fermee")

    pile: list[tuple[str, int]] = []
    ligne = 1
    for c in propre:
        if c == "\n":
            ligne += 1
        elif c in OUVRANTS:
            pile.append((c, ligne))
        elif c in PAIRES:
            if not pile:
                erreurs.append(f"{chemin.name}:{ligne} « {c} » sans ouvrant")
            elif pile[-1][0] != PAIRES[c]:
                o, lo = pile[-1]
                erreurs.append(f"{chemin.name}:{ligne} « {c} » ferme « {o} » "
                               f"ouvert ligne {lo}")
                pile.pop()
            else:
                pile.pop()
    for o, lo in pile:
        erreurs.append(f"{chemin.name}:{lo} « {o} » jamais ferme")


def verifier_entete(chemin: Path) -> None:
    if not re.search(r"^\s*model\s+\w+", chemin.read_text(encoding="utf-8"), re.MULTILINE):
        erreurs.append(f"{chemin.name} : declaration `model <nom>` absente")


def imports_de(chemin: Path) -> list[Path]:
    cibles = []
    for m in re.finditer(r'^\s*import\s+"([^"]+)"',
                         chemin.read_text(encoding="utf-8"), re.MULTILINE):
        cible = (chemin.parent / m.group(1)).resolve()
        if not cible.exists():
            erreurs.append(f"{chemin.name} : import introuvable « {m.group(1)} »")
        else:
            cibles.append(cible)
    return cibles


def cloture_imports(depart: Path) -> set[Path]:
    vus: set[Path] = set()
    pile = [depart.resolve()]
    while pile:
        f = pile.pop()
        if f in vus or not f.exists():
            continue
        vus.add(f)
        pile.extend(imports_de(f))
    return vus


def verifier_especes(racine: Path) -> None:
    for exp in sorted((racine / "simulations").glob("EXP_*.gaml")):
        fichiers = cloture_imports(exp)
        declarees: set[str] = set()
        for f in fichiers:
            texte, _ = sans_commentaires_ni_chaines(f.read_text(encoding="utf-8"))
            declarees |= set(re.findall(r"^\s*species\s+(\w+)", texte, re.MULTILINE))
        texte, _ = sans_commentaires_ni_chaines(exp.read_text(encoding="utf-8"))
        referencees = set(re.findall(r"\bspecies\s+(\w+)\s+aspect", texte))
        for e in sorted(referencees - declarees):
            erreurs.append(f"{exp.name} : espece « {e} » affichee mais jamais declaree")
        print(f"  {exp.name:<30} {len(fichiers)} fichiers, "
              f"{len(declarees)} especes : {', '.join(sorted(declarees))}")


def verifier_colonnes(racine: Path) -> None:
    gaml = (racine / "models" / "VEP_metriques.gaml").read_text(encoding="utf-8")
    debut = gaml.find("save [")
    if debut < 0:
        avertissements.append("VEP_metriques.gaml : aucun `save [` trouve")
        return
    profondeur, i = 0, debut + 5
    while i < len(gaml):
        if gaml[i] == "[":
            profondeur += 1
        elif gaml[i] == "]":
            profondeur -= 1
            if profondeur == 0:
                break
        i += 1
    bloc, _ = sans_commentaires_ni_chaines(gaml[debut + 6:i])
    prof, elements = 0, 1
    for c in bloc:
        if c in "([{":
            prof += 1
        elif c in ")]}":
            prof -= 1
        elif c == "," and prof == 0:
            elements += 1

    py = (racine / "scripts" / "fusionner_resultats.py").read_text(encoding="utf-8")
    m = re.search(r"COLONNES\s*=\s*\[(.*?)\n\]", py, re.S)
    n_py = len(re.findall(r'"[^"]+"', m.group(1))) if m else -1

    if elements != n_py:
        erreurs.append(f"Desaccord de colonnes : VEP_metriques.gaml ecrit {elements} "
                       f"champs, fusionner_resultats.py en attend {n_py}")
    else:
        print(f"  colonnes CSV coherentes : {elements} champs")


def verifier_ascii(chemin: Path) -> None:
    for num, ligne in enumerate(chemin.read_text(encoding="utf-8").splitlines(), 1):
        if not ligne.isascii():
            hors = sorted({c for c in ligne if not c.isascii()})
            avertissements.append(f"{chemin.name}:{num} caracteres non ASCII {hors}")


def main() -> None:
    p = argparse.ArgumentParser(description=__doc__,
                                formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--strict", action="store_true")
    p.add_argument("--racine", default=Path(__file__).resolve().parents[1], type=Path)
    a = p.parse_args()
    racine = a.racine

    fichiers = sorted(racine.glob("models/*.gaml")) + sorted(racine.glob("simulations/*.gaml"))
    if not fichiers:
        sys.exit(f"Aucun fichier GAML sous {racine}")

    print(f"=== {len(fichiers)} fichiers GAML ===")
    total = 0
    for f in fichiers:
        verifier_equilibre(f)
        verifier_entete(f)
        imports_de(f)
        verifier_ascii(f)
        n = len(f.read_text(encoding="utf-8").splitlines())
        total += n
        print(f"  {str(f.relative_to(racine)):<40} {n:5d} lignes")
    print(f"  {'TOTAL':<40} {total:5d} lignes")

    print("\n=== Clotures d'import et especes ===")
    verifier_especes(racine)

    print("\n=== Coherence GAML <-> Python ===")
    verifier_colonnes(racine)

    print()
    if avertissements:
        print(f"--- {len(avertissements)} avertissement(s) ---")
        for m in avertissements[:15]:
            print(f"  ! {m}")
        if len(avertissements) > 15:
            print(f"  ... et {len(avertissements) - 15} autres")
    if erreurs:
        print(f"--- {len(erreurs)} ERREUR(S) ---")
        for m in erreurs:
            print(f"  X {m}")
        sys.exit(1)

    print("Aucune erreur bloquante.")
    print("Rappel : seule la validation GAMA (« Clear and validate all projects ») "
          "fait autorite pour GAML.")
    if avertissements and a.strict:
        sys.exit(2)


if __name__ == "__main__":
    main()

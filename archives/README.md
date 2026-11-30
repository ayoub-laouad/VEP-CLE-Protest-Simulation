# archives/ — l'histoire du modèle avant ce dépôt

Ce dossier n'est pas du code vivant. Il contient l'**intégralité du travail
GAMA réalisé entre le 9 avril et le 23 juillet 2026**, avant la reconstruction
modulaire du 1er août qui a donné naissance à ce dépôt.

Il est versionné pour trois raisons :

1. **Traçabilité.** Un mémoire de fin d'études doit pouvoir montrer son
   cheminement, pas seulement son résultat. Les 56 fichiers ci-dessous
   documentent onze étapes de conception, du modèle d'Epstein à trois pages
   jusqu'au fichier unique de 158 ko.
2. **Provenance des dates.** Les dates du `CHANGELOG.md` ne sont pas
   reconstituées de mémoire : ce sont les dates de modification réelles des
   fichiers, telles qu'archivées depuis l'espace de travail GAMA.
3. **Comparaison.** `VEP_final_v19.gaml` est la version dont les résultats
   s'écartaient de ceux de l'article ; c'est le point de départ de l'audit
   code-à-code documenté dans `docs/03_ecarts_et_correctifs.md`. Le conserver
   rend cet audit vérifiable.

**Aucun de ces fichiers ne compile dans ce projet** : ils ont été écrits pour
un espace de travail GAMA différent, sans les `import` du projet modulaire. Ils
s'ouvrent seuls, dans leur propre projet GAMA.

---

## Contenu

| Fichier | Rôle |
|---|---|
| `VEP_final_v19.gaml` | dernière version monofichier, 21 juillet 2026, 160 ko — point de départ de l'audit |
| `gama_workspace/` | 56 fichiers, onze étapes de conception, avril à juillet 2026 |

---

## Les onze étapes

Le préfixe `Sn` est celui de l'espace de travail de l'auteur. Il correspond
approximativement aux séances de travail et aux réunions d'encadrement.

| Étape | Période | Ce qui s'y est joué |
|---|---|---|
| **S1** | 9 – 27 avril | Réimplémentation du modèle d'Epstein (2002) : grief, aversion au risque, prison, `k = 2,3`. Prise en main de GAML. |
| **S2** | 28 avril – 4 mai | Architecture BDI puis BEN sur les tutoriels GAMA (évacuation incendie) : prédicats, émotions, bases mentales. |
| **S3** | 27 avril – 3 juin | Premier squelette VEP : espèce `Mur`, vision, émotion `peur`. Six itérations, de 2 ko à 50 ko. |
| **S4** | 18 mai – 3 juin | Géométrie conforme à la Figure 2 de l'article (nasse fermée par les cordons, défilé avec routes latérales), suite à la 2ᵉ réunion d'encadrement. |
| **S5 – S6** | 4 – 11 juin | Consolidation : le modèle passe de 79 à 105 ko. Conditions de déclenchement des ordres. |
| **S7** | 10 – 16 juin | Seuils **hétérogènes par agent** : `attack_threshold` du manifestant et `theta_p` du policier cessent d'être des constantes. |
| **S8** | 16 – 18 juin | **Séparation en deux modèles jumeaux** : `SansP` (police réactive de l'article) et `AvecP` (police émotionnelle du PFE), manifestants identiques. Décision d'architecture la plus structurante du stage. |
| **S9** | 19 juin – 6 juillet | `VEP_Complete` : réunification des deux jumeaux en un fichier à commutateur. Premières campagnes sur le serveur GREYC. |
| **S10** | 14 – 21 juillet | `VEP_minimal` : tentative de simplification, six versions. |
| **S11** | 18 – 23 juillet | `VEP_model` v1 à v9, qui deviennent `VEP_final_v12` à `v19` dans le dossier de travail. |

---

## Index daté complet

#### S1

| Date de modification | Fichier | Taille |
|---|---|---:|
| 2026-04-09 11:12 | `S1-Test Model1.gaml` | 2 ko |
| 2026-04-27 14:25 | `S1-Epstein Model1.gaml` | 5 ko |
| 2026-04-27 14:26 | `S1-Finale_Epstein.gaml` | 3 ko |

#### S2

| Date de modification | Fichier | Taille |
|---|---|---:|
| 2026-04-28 21:20 | `S2-BDI_Test.gaml` | 2 ko |
| 2026-04-29 02:47 | `S2-BEN_Test.gaml` | 8 ko |
| 2026-05-04 20:15 | `S2-BDI_Tutorial.gaml` | 7 ko |

#### S3

| Date de modification | Fichier | Taille |
|---|---|---:|
| 2026-04-27 16:18 | `S3-Test1_VEP_Model.gaml` | 17 ko |
| 2026-04-29 02:47 | `S3-VEP_model.gaml` | 2 ko |
| 2026-05-18 20:37 | `S3-Test3_VEP_Model.gaml` | 14 ko |
| 2026-05-18 20:37 | `S3-Test4_VEP_Model.gaml` | 20 ko |
| 2026-05-18 20:37 | `S3-Test5_VEP_Model.gaml` | 52 ko |
| 2026-06-03 19:31 | `S3-Test6_VEP_Model.gaml` | 50 ko |

#### S4

| Date de modification | Fichier | Taille |
|---|---|---:|
| 2026-05-18 14:29 | `S4-Test1_VEP_Model.gaml` | 54 ko |
| 2026-05-18 14:45 | `S4-Test2_VEP_Model.gaml` | 39 ko |
| 2026-05-19 11:58 | `S4-Test3_VEP_Model.gaml` | 71 ko |
| 2026-06-03 19:31 | `S4-Test4_VEP_Model.gaml` | 71 ko |
| 2026-06-03 19:31 | `S4-Test5_VEP_Model.gaml` | 86 ko |

#### S5

| Date de modification | Fichier | Taille |
|---|---|---:|
| 2026-06-04 21:56 | `S5-Test2_VEP_Model.gaml` | 79 ko |
| 2026-06-04 21:57 | `S5-Test1_VEP_Model.gaml` | 85 ko |

#### S6

| Date de modification | Fichier | Taille |
|---|---|---:|
| 2026-06-04 21:58 | `S6-Test1_VEP_Model.gaml` | 105 ko |
| 2026-06-11 00:02 | `S6-Test2_VEP_Model.gaml` | 99 ko |

#### S7

| Date de modification | Fichier | Taille |
|---|---|---:|
| 2026-06-10 15:25 | `S7-Test1_VEP_Model.gaml` | 109 ko |
| 2026-06-10 19:53 | `S7-Test2_VEP_Model.gaml` | 114 ko |
| 2026-06-12 10:48 | `S7-Test3_VEP_Model.gaml` | 114 ko |
| 2026-06-16 00:17 | `S7-Test4_VEP_Model.gaml` | 120 ko |

#### S8

| Date de modification | Fichier | Taille |
|---|---|---:|
| 2026-06-16 12:35 | `S8-Test1_VEP_SansP.gaml` | 112 ko |
| 2026-06-17 02:44 | `S8-Resultats1_VEP_AvecP.gaml` | 124 ko |
| 2026-06-17 02:50 | `S8-Resultats1_VEP_SansP.gaml` | 114 ko |
| 2026-06-17 02:59 | `S8-Resultats_Combiner.gaml` | 125 ko |
| 2026-06-18 10:09 | `S8-Test1_VEP_AvecP.gaml` | 121 ko |

#### S9

| Date de modification | Fichier | Taille |
|---|---|---:|
| 2026-06-19 01:50 | `S9-Test1_VEP_SansP.gaml` | 115 ko |
| 2026-06-19 04:23 | `S9-Test1_VEP_AvecP.gaml` | 0 ko |
| 2026-06-19 04:38 | `S9-Test1-Resultats_Combiner.gaml` | 125 ko |
| 2026-06-23 16:25 | `S9-Test2_VEP_AvecP.gaml` | 125 ko |
| 2026-06-23 19:40 | `S9-VEP_Complete_P1-Test1.gaml` | 127 ko |
| 2026-06-23 20:35 | `S9-VEP_Complete_P2-Test1.gaml` | 127 ko |
| 2026-06-23 21:47 | `S9-VEP_Complete_P3-Test1.gaml` | 127 ko |
| 2026-06-23 21:47 | `S9-VEP_Complete_P4-Test1.gaml` | 127 ko |
| 2026-06-23 22:28 | `S9-Test2-Resultats_Combiner.gaml` | 127 ko |
| 2026-07-06 11:08 | `S9-VEP_Complete-Resultats.gaml` | 130 ko |
| 2026-07-06 14:11 | `S9-VEP_Complete.gaml` | 128 ko |

#### S10

| Date de modification | Fichier | Taille |
|---|---|---:|
| 2026-07-14 02:52 | `S10-VEP_minimal-v1.gaml` | 134 ko |
| 2026-07-15 01:30 | `S10-VEP_minimal-v2.gaml` | 134 ko |
| 2026-07-15 03:25 | `S10-VEP_minimal-v3.gaml` | 135 ko |
| 2026-07-15 04:31 | `S10-VEP_minimal-v4.gaml` | 135 ko |
| 2026-07-15 04:52 | `S10-VEP_minimal-v5.gaml` | 136 ko |
| 2026-07-21 12:54 | `S10-VEP_minimal-v6.gaml` | 138 ko |

#### S11

| Date de modification | Fichier | Taille |
|---|---|---:|
| 2026-07-18 18:31 | `S11-VEP_model-v2.gaml` | 152 ko |
| 2026-07-20 11:18 | `S11-VEP_model-v6.gaml` | 156 ko |
| 2026-07-20 11:21 | `S11-VEP_model-v5.gaml` | 155 ko |
| 2026-07-20 11:22 | `S11-VEP_model-v3.gaml` | 153 ko |
| 2026-07-20 11:22 | `S11-VEP_model-v4.gaml` | 154 ko |
| 2026-07-20 15:08 | `S11-VEP_model-v7.gaml` | 157 ko |
| 2026-07-21 12:54 | `S11-VEP_model-v1.gaml` | 149 ko |
| 2026-07-21 14:46 | `S11-VEP_model-v8.gaml` | 158 ko |
| 2026-07-23 10:31 | `S11-VEP_model-v9.gaml` | 158 ko |
---

Archive extraite de `models.rar` (espace de travail GAMA de l'auteur), 12 aout 2026.
Les dates sont celles enregistrees dans l'archive, non reconstituees.

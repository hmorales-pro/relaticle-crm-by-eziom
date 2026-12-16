# Fichiers modifiés par Eziom

À vérifier à chaque mise à jour depuis l'amont : `eziom/scripts/maj-amont.sh` affiche la liste réelle
(`git diff --name-only upstream eziom -- . ':!eziom'`).

## Fichiers du cœur de Relaticle modifiés

Aucun (vérifié le 16 décembre 2026 sur la fusion avec l'étiquette amont v3.17.1, commit 906dd0ff7).

## Fichiers ajoutés hors de `eziom/`

| Fichier | Raison |
|---|---|
| `.github/workflows/eziom-image.yml` | publication de l'image versionnée sur GHCR à chaque étiquette `v*-eziom.*` |

## Règles

- Une modification du cœur doit être légère, générique et publiable (AGPL) : idéalement proposée à l'amont.
- Jamais de logique métier ni de secret client dans le fork.
- Toute modification du cœur est ajoutée ici avec sa raison et le lien de la proposition amont.

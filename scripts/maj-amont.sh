#!/usr/bin/env bash
# Met à jour le fork depuis Relaticle :
#   1. avance la branche `upstream` jusqu'à une étiquette amont (avance rapide uniquement) ;
#   2. fusionne `upstream` dans `eziom` (ou dans la branche indiquée par --branche) ;
#   3. affiche les fichiers du cœur modifiés par Eziom, à comparer avec eziom/FICHIERS-MODIFIES.md.
# Usage : eziom/scripts/maj-amont.sh v3.15.0 [--branche eziom]
# Rien n'est poussé : vérifier, construire l'image, tester, puis pousser à la main (voir eziom/docs/mise-a-jour.md).
set -euo pipefail
cible="${1:?usage : maj-amont.sh <étiquette amont, ex. v3.15.0> [--branche eziom]}"
branche=eziom
[ "${2:-}" = "--branche" ] && branche="${3:?nom de branche}"
cd "$(dirname "$0")/../.."

[ -z "$(git status --porcelain)" ] || { echo "Arbre de travail modifié : valider ou ranger d'abord." >&2; exit 1; }
git remote get-url amont >/dev/null 2>&1 || git remote add amont https://github.com/relaticle/relaticle.git
git fetch amont --tags --quiet
git fetch origin --quiet || true
git rev-parse -q --verify "refs/tags/$cible" >/dev/null || { echo "Étiquette amont inconnue : $cible" >&2; exit 1; }

git checkout -q upstream
git merge --ff-only -q "$cible" || { echo "La branche upstream a divergé de l'amont : à examiner, aucune réécriture automatique." >&2; exit 1; }
echo "upstream -> $cible ($(git rev-parse --short HEAD))"

git checkout -q "$branche"
if ! git merge --no-ff -q -m "Fusion de Relaticle $cible" upstream; then
    echo "Conflits de fusion : les résoudre, puis git commit. Fichiers en conflit :" >&2
    git diff --name-only --diff-filter=U >&2
    exit 1
fi

echo "Fusion faite dans $branche. Fichiers du cœur modifiés par Eziom (hors eziom/ et workflow Eziom) :"
git diff --name-only upstream "$branche" -- . ':!eziom' ':!.github/workflows/eziom-image.yml' | sed 's/^/  /'
echo "(liste vide attendue ; sinon mettre à jour eziom/FICHIERS-MODIFIES.md)"
echo "Migrations ajoutées par cette version :"
git diff --name-only --diff-filter=A "ORIG_HEAD" HEAD -- database/migrations | sed 's/^/  /'

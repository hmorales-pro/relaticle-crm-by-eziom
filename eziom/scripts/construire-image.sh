#!/usr/bin/env bash
# Construit l'image d'une version Eziom : image amont (Dockerfile du cœur, non modifié) puis couche eziom/docker.
#   eziom/scripts/construire-image.sh v3.17.1-eziom.1 [--pousser]
# Image produite : ${EZIOM_IMAGE:-ghcr.io/hmorales-pro/relaticle-crm-by-eziom}:<version>
# BASE_DOCKERFILE permet d'utiliser une variante (bac à sable sans accès direct au réseau), jamais en production.
set -euo pipefail
version="${1:?usage : construire-image.sh <version> [--pousser]}"
racine="$(cd "$(dirname "$0")/../.." && pwd)"
image="${EZIOM_IMAGE:-ghcr.io/hmorales-pro/relaticle-crm-by-eziom}"

if [ -n "$(git -C "$racine" status --porcelain -- . ':!eziom/tests/.local')" ] && [ "${EZIOM_AUTORISER_SALE:-0}" != 1 ]; then
    echo "Arbre git modifié : une image de version se construit depuis un commit propre (EZIOM_AUTORISER_SALE=1 pour forcer)." >&2
    exit 1
fi
commit=$(git -C "$racine" rev-parse --short HEAD)

# Contexte = fichiers suivis par git seulement : jamais les secrets de test de eziom/tests/.local.
ctx=$(mktemp -d)
trap 'rm -rf "$ctx"' EXIT
arbre=$(git -C "$racine" stash create)
git -C "$racine" archive "${arbre:-HEAD}" | tar -x -C "$ctx"
base_df="${BASE_DOCKERFILE:-$ctx/Dockerfile}"
# Version amont nue (ex. 3.17.1) : la forme que Relaticle attend dans APP_VERSION.
amont="${version#v}"; amont="${amont%%-eziom*}"

docker build ${DOCKER_BUILD_ARGS:-} --build-arg APP_VERSION="$amont" -f "$base_df" -t "relaticle-base:$version" "$ctx"
docker build ${DOCKER_BUILD_ARGS:-} -f "$ctx/eziom/docker/Dockerfile" \
    --build-arg BASE_IMAGE="relaticle-base:$version" \
    --build-arg EZIOM_VERSION="$version+$commit" \
    -t "$image:$version" "$ctx"

echo "Image : $image:$version (commit $commit)"
if [ "${2:-}" = "--pousser" ]; then docker push "$image:$version"; fi

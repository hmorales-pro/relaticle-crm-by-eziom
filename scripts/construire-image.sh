#!/usr/bin/env bash
# Construit l'image d'une version Eziom : image officielle de Relaticle (épinglée dans docker/Dockerfile) + couche Eziom.
#   scripts/construire-image.sh v3.17.1-eziom.1 [--pousser]
# Image produite : ${EZIOM_IMAGE:-ghcr.io/hmorales-pro/relaticle-crm-by-eziom}:<version>
set -euo pipefail
version="${1:?usage : construire-image.sh <version> [--pousser]}"
racine="$(cd "$(dirname "$0")/.." && pwd)"
image="${EZIOM_IMAGE:-ghcr.io/hmorales-pro/relaticle-crm-by-eziom}"

if [ -n "$(git -C "$racine" status --porcelain -- . ':!tests/.local')" ] && [ "${EZIOM_AUTORISER_SALE:-0}" != 1 ]; then
    echo "Arbre git modifié : une image de version se construit depuis un commit propre (EZIOM_AUTORISER_SALE=1 pour forcer)." >&2
    exit 1
fi

# Une étiquette vX.Y.Z-eziom.N doit correspondre à la version de Relaticle épinglée.
relaticle=$(sed -n 's|^FROM ghcr.io/relaticle/relaticle:\([0-9.]*\)@.*|\1|p' "$racine/docker/Dockerfile")
if [[ "$version" =~ ^v([0-9]+\.[0-9]+\.[0-9]+)-eziom\.[0-9]+$ ]] && [ "${BASH_REMATCH[1]}" != "$relaticle" ]; then
    echo "L'étiquette $version ne correspond pas à Relaticle $relaticle épinglé dans docker/Dockerfile." >&2
    exit 1
fi
commit=$(git -C "$racine" rev-parse --short HEAD)

# Contexte = fichiers suivis par git seulement : jamais les secrets de test de tests/.local.
ctx=$(mktemp -d)
trap 'rm -rf "$ctx"' EXIT
arbre=$(git -C "$racine" stash create)
git -C "$racine" archive "${arbre:-HEAD}" | tar -x -C "$ctx"

docker build ${DOCKER_BUILD_ARGS:-} -f "$ctx/docker/Dockerfile" \
    --build-arg EZIOM_VERSION="$version+$commit" \
    -t "$image:$version" "$ctx"

echo "Image : $image:$version (Relaticle $relaticle, commit $commit)"
if [ "${2:-}" = "--pousser" ]; then docker push "$image:$version"; fi

#!/usr/bin/env bash
# Construit l'image d'une version Eziom : image officielle de Relaticle (épinglée dans docker/Dockerfile) + couche Eziom.
#   scripts/construire-image.sh v3.17.1-eziom.1 [--pousser]
# Image produite : ${EZIOM_IMAGE:-ghcr.io/hmorales-pro/relaticle-crm-by-eziom}:<version>
set -euo pipefail
version="${1:?usage : construire-image.sh <version> [--pousser]}"
pousser=0; [ "${2:-}" = "--pousser" ] && pousser=1
racine="$(cd "$(dirname "$0")/.." && pwd)"
image="${EZIOM_IMAGE:-ghcr.io/hmorales-pro/relaticle-crm-by-eziom}"

sale=""
if [ -n "$(git -C "$racine" status --porcelain -- . ':!tests/.local')" ]; then
    if [ "${EZIOM_AUTORISER_SALE:-0}" != 1 ]; then
        echo "Arbre git modifié : une image de version se construit depuis un commit propre (EZIOM_AUTORISER_SALE=1 pour forcer)." >&2
        exit 1
    fi
    sale="-modifie"
fi

# Une image publiée correspond à un commit publié et à la version de Relaticle épinglée.
base=$(sed -n 's|^FROM \(ghcr.io/relaticle/relaticle:[0-9.]*@sha256:[0-9a-f]*\)$|\1|p' "$racine/docker/Dockerfile")
[ -n "$base" ] || { echo "Ligne FROM de docker/Dockerfile illisible (attendu : ghcr.io/relaticle/relaticle:X.Y.Z@sha256:…)." >&2; exit 1; }
relaticle="${base#*:}"; relaticle="${relaticle%%@*}"
if [ "$pousser" = 1 ]; then
    [ -z "$sale" ] || { echo "Arbre modifié : pas de publication." >&2; exit 1; }
    [[ "$version" =~ ^v([0-9]+\.[0-9]+\.[0-9]+)-eziom\.[0-9]+$ ]] || { echo "Étiquette de version invalide : $version (attendu vX.Y.Z-eziom.N)." >&2; exit 1; }
    [ "$(git -C "$racine" rev-parse -q --verify "refs/tags/$version^{commit}")" = "$(git -C "$racine" rev-parse HEAD)" ] \
        || { echo "Le commit courant ne porte pas l'étiquette $version : publication refusée." >&2; exit 1; }
    if docker manifest inspect "$image:$version" >/dev/null 2>&1; then
        echo "$image:$version est déjà publiée : une version publiée ne se remplace pas, prendre le suffixe suivant." >&2
        exit 1
    fi
fi
if [[ "$version" =~ ^v([0-9]+\.[0-9]+\.[0-9]+)-eziom\. ]] && [ "${BASH_REMATCH[1]}" != "$relaticle" ]; then
    echo "L'étiquette $version ne correspond pas à Relaticle $relaticle épinglé dans docker/Dockerfile." >&2
    exit 1
fi
commit=$(git -C "$racine" rev-parse HEAD)

# Contexte = fichiers suivis par git seulement : jamais les secrets de test de tests/.local.
ctx=$(mktemp -d)
trap 'rm -rf "$ctx"' EXIT
arbre=$(git -C "$racine" stash create)
git -C "$racine" archive "${arbre:-HEAD}" | tar -x -C "$ctx"

docker build ${DOCKER_BUILD_ARGS:-} -f "$ctx/docker/Dockerfile" \
    --build-arg EZIOM_VERSION="$version+${commit:0:9}$sale" \
    --build-arg EZIOM_COMMIT="$commit$sale" \
    --build-arg EZIOM_CREE="$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
    --build-arg RELATICLE_BASE="${base%@*}" \
    --build-arg RELATICLE_DIGEST="${base#*@}" \
    -t "$image:$version" "$ctx"

echo "Image : $image:$version (Relaticle $relaticle, commit ${commit:0:9}$sale)"
if [ "$pousser" = 1 ]; then docker push "$image:$version"; fi

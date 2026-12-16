#!/usr/bin/env bash
# Prochaine version à publier pour une partie, ou rien si elle n'a pas changé depuis sa dernière version.
#   scripts/prochaine-version.sh crm          ->  v3.17.1-eziom.N (N suivant pour la version de Relaticle épinglée)
#   scripts/prochaine-version.sh sauvegarde   ->  sauvegarde-vX.Y.Z (correctif suivant ; 1.0.0 la première fois)
# Utilisé par .github/workflows/publier.yml ; lit les étiquettes du dépôt local (checkout complet).
set -euo pipefail
racine="$(cd "$(dirname "$0")/.." && pwd)"
partie="${1:?usage : prochaine-version.sh crm|sauvegarde}"
g() { git -C "$racine" "$@"; }

case "$partie" in
    crm)
        motif='v*-eziom.*'
        chemins=(docker provisioning gabarits scripts/construire-image.sh)
        ;;
    sauvegarde)
        motif='sauvegarde-v*'
        chemins=(sauvegarde)
        ;;
    *) echo "partie inconnue : $partie (crm ou sauvegarde)" >&2; exit 2 ;;
esac

# Déjà publiée sur ce commit : rien à faire.
if [ -n "$(g tag --points-at HEAD -l "$motif")" ]; then exit 0; fi

# Rien de changé dans cette partie depuis sa dernière version : rien à faire.
derniere=$(g describe --tags --abbrev=0 --match "$motif" HEAD 2>/dev/null || true)
if [ -n "$derniere" ] && g diff --quiet "$derniere" HEAD -- "${chemins[@]}"; then exit 0; fi

if [ "$partie" = crm ]; then
    relaticle=$(sed -n 's|^FROM ghcr.io/relaticle/relaticle:\([0-9.]*\)@.*|\1|p' "$racine/docker/Dockerfile")
    [ -n "$relaticle" ] || { echo "version de Relaticle illisible dans docker/Dockerfile" >&2; exit 1; }
    n=$(g tag -l "v$relaticle-eziom.*" | sed -n "s|^v$relaticle-eziom\.\([0-9][0-9]*\)$|\1|p" | sort -n | tail -1)
    echo "v$relaticle-eziom.$(( ${n:-0} + 1 ))"
else
    der=$(g tag -l 'sauvegarde-v*' | sed -n 's|^sauvegarde-v\([0-9]*\.[0-9]*\.[0-9]*\)$|\1|p' | sort -t. -k1,1n -k2,2n -k3,3n | tail -1)
    if [ -z "$der" ]; then echo "sauvegarde-v1.0.0"; else echo "sauvegarde-v${der%.*}.$(( ${der##*.} + 1 ))"; fi
fi

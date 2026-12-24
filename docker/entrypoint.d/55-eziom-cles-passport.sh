#!/bin/sh
# Clés OAuth de Passport (connecteur MCP, applications OAuth) quand PASSPORT_PRIVATE_KEY est vide :
# générées une seule fois par le conteneur app dans le volume des fichiers (sauvegardé et restauré avec la
# base), puis reliées là où Passport les cherche (storage/oauth-*.key), dans chaque conteneur.
# Une instance qui renseigne PASSPORT_PRIVATE_KEY et PASSPORT_PUBLIC_KEY garde ses clés : rien ne change.
# Ne fait jamais échouer le démarrage : l'image de base arrête le conteneur sur tout code non nul.

if [ -n "${PASSPORT_PRIVATE_KEY:-}" ]; then
    exit 0
fi

dossier=/var/www/html/storage/app/eziom
prive="$dossier/oauth-private.key"
public="$dossier/oauth-public.key"

# Seul le conteneur app génère (les workers démarrent après lui). Verrou sur le volume : deux conteneurs app
# lancés ensemble sur un volume neuf ne produisent jamais une paire incohérente.
generer() {
    [ -s "$prive" ] && [ -s "$public" ] && return 0
    tmp_prive=$(mktemp -p "$dossier" .oauth-private.XXXXXX) && tmp_public=$(mktemp -p "$dossier" .oauth-public.XXXXXX) \
        && openssl genrsa -out "$tmp_prive" 4096 2>/dev/null \
        && openssl rsa -in "$tmp_prive" -pubout -out "$tmp_public" 2>/dev/null \
        && chmod 600 "$tmp_prive" "$tmp_public" \
        && mv -f "$tmp_public" "$public" \
        && mv -f "$tmp_prive" "$prive" \
        && echo "🔑 eziom-cles : clés OAuth générées dans storage/app/eziom (sauvegardées avec les fichiers)."
    code=$?
    rm -f "${tmp_prive:-}" "${tmp_public:-}"
    return $code
}

if [ "${AUTORUN_ENABLED:-false}" = "true" ] && { [ ! -s "$prive" ] || [ ! -s "$public" ]; }; then
    if ! { mkdir -p "$dossier" && (flock -w 120 9 && generer) 9>"$dossier/.oauth.verrou"; }; then
        echo "❌ eziom-cles : génération des clés OAuth impossible ; OAuth et connecteur MCP indisponibles." >&2
    fi
fi

if [ -s "$prive" ] && [ -s "$public" ] && ! openssl rsa -in "$prive" -pubout 2>/dev/null | cmp -s - "$public"; then
    echo "❌ eziom-cles : $public ne correspond pas à $prive ; OAuth refusera tous les jetons (voir docs/runbook.md)." >&2
fi

if [ -s "$prive" ] && [ -s "$public" ]; then
    ln -sf "$prive" /var/www/html/storage/oauth-private.key
    ln -sf "$public" /var/www/html/storage/oauth-public.key
fi
exit 0

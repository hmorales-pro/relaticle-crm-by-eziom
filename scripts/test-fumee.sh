#!/usr/bin/env bash
# Test de fumée d'une instance : santé, page de connexion, API (lecture, puis création et suppression si le jeton le permet).
# Usage : scripts/test-fumee.sh https://crm.client.fr [jeton]
#         (le jeton peut aussi venir de EZIOM_JETON_FUMEE)
# Code de sortie 0 si tout passe, 1 sinon. Aucune donnée n'est laissée derrière : la fiche de test est supprimée.
# grep lit des variables (<<<), jamais un tube : avec pipefail, grep -q qui sort tôt ferait échouer
# l'écrivain (SIGPIPE) sur une réponse de plus de 64 Ko, d'où de faux échecs.
set -uo pipefail

url="${1:?usage : test-fumee.sh URL [jeton]}"
url="${url%/}"
jeton="${2:-${EZIOM_JETON_FUMEE:-}}"
echecs=0

ok()    { printf '  OK     %s\n' "$1"; }
ko()    { printf '  ÉCHEC  %s\n' "$1"; echecs=$((echecs + 1)); }
code()  { curl -s -o /dev/null -w '%{http_code}' --max-time 15 "$@"; }

echo "Test de fumée de $url"

[ "$(code "$url/up")" = 200 ] && ok "santé (/up)" || ko "santé (/up)"

page=$(curl -s -L --max-time 15 "$url/app/login")
if grep -q 'data\.email' <<<"$page"; then
    ok "page de connexion"
else
    ko "page de connexion (formulaire introuvable sur /app/login)"
fi

if [ -z "$jeton" ]; then
    echo "  --     API non testée (aucun jeton fourni)"
else
    auth=(-H "Authorization: Bearer $jeton" -H "Accept: application/json")
    [ "$(code "${auth[@]}" "$url/api/v1/companies?per_page=1")" = 200 ] && ok "API lecture (companies)" || ko "API lecture (companies)"

    # Les deux gabarits créent l'attribut SIREN : son absence signale un provisioning en échec.
    attributs=$(curl -s --max-time 15 "${auth[@]}" "$url/api/v1/custom-attributes?entity_type=company&per_page=100")
    if grep -q '"code": *"siren"' <<<"$attributs"; then
        ok "gabarit appliqué (attribut siren)"
    else
        ko "gabarit appliqué (attribut siren absent : voir les lignes eziom-provision du service app)"
    fi

    nom="Fumée $(date +%s)"
    reponse=$(curl -s --max-time 15 "${auth[@]}" -H "Content-Type: application/json" \
        -X POST "$url/api/v1/companies" -d "{\"name\":\"$nom\"}")
    reponse=$(printf '%s' "$reponse" | tr -d '\n' | sed 's/": */":/g; s/{ */{/g')
    id=$(printf '%s' "$reponse" | sed -n 's/.*"data":{"id":"\([^"]*\)".*/\1/p')
    if [ -n "$id" ]; then
        ok "API création de fiche (company $id)"
        [ "$(code "${auth[@]}" -X DELETE "$url/api/v1/companies/$id")" = 204 ] && ok "API suppression de la fiche de test" || ko "API suppression de la fiche de test $id"
    elif grep -q '"message"' <<<"$reponse"; then
        echo "  --     API écriture non testée : $(printf '%s' "$reponse" | sed -n 's/.*"message":"\([^"]*\)".*/\1/p')"
    else
        ko "API création de fiche"
    fi
fi

if [ "$echecs" -eq 0 ]; then echo "Résultat : OK"; exit 0; fi
echo "Résultat : $echecs échec(s)"
exit 1

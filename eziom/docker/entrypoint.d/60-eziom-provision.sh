#!/bin/sh
# Provisioning Eziom au démarrage du seul conteneur app (après les migrations du script 50).
# Idempotent : relancé à chaque démarrage, il ne crée que ce qui manque et n'écrase rien.
set -e

: "${AUTORUN_ENABLED:=false}"
: "${EZIOM_PROVISION_ON_BOOT:=false}"

if [ "$AUTORUN_ENABLED" != "true" ] || [ "$EZIOM_PROVISION_ON_BOOT" != "true" ]; then
    exit 0
fi

if [ -z "$EZIOM_ADMIN_EMAIL" ]; then
    echo "⚠️  eziom-provision : EZIOM_ADMIN_EMAIL vide, provisioning ignoré."
    exit 0
fi

echo "🚀 eziom-provision : vérification de l'administrateur, de l'espace et du gabarit..."
# L'image de base arrête le conteneur sur tout code non nul : un échec de provisioning ne doit pas couper l'application.
if ! php /var/www/html/eziom/provisioning/provision.php; then
    echo "❌ eziom-provision : ÉCHEC, voir l'erreur ci-dessus. L'application démarre sans provisioning complet." >&2
fi

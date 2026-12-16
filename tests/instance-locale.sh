#!/usr/bin/env bash
# Lance une instance complète en local (app, workers, base, Redis, sauvegarde, S3 simulé).
# L'image vient de EZIOM_IMAGE et EZIOM_VERSION dans tests/.local/test.env (eziom-crm:local par défaut).
#   tests/instance-locale.sh up         démarre (secrets de test générés une fois dans .local/)
#   tests/instance-locale.sh down       arrête (les volumes sont gardés)
#   tests/instance-locale.sh detruire   arrête et supprime les volumes (demande confirmation)
#   tests/instance-locale.sh compose …  toute autre commande docker compose
set -euo pipefail
ici="$(cd "$(dirname "$0")" && pwd)"
local_dir="$ici/.local"; mkdir -p "$local_dir"
env_file="$local_dir/test.env"
projet="${EZIOM_PROJET_LOCAL:-eziom-test}"

if [ ! -f "$env_file" ]; then
    alea() { openssl rand -hex "$1"; }
    tmp=$(mktemp -d); openssl genrsa -out "$tmp/k" 2048 2>/dev/null; openssl rsa -in "$tmp/k" -pubout -out "$tmp/p" 2>/dev/null
    cat > "$env_file" <<EOT
EZIOM_IMAGE=eziom-crm
EZIOM_VERSION=local
EZIOM_BACKUP_IMAGE=eziom-sauvegarde
EZIOM_BACKUP_VERSION=test
EZIOM_INSTANCE=test
APP_NAME="CRM Test"
APP_URL=http://localhost:${PORT_LOCAL:-8080}
APP_KEY=base64:$(openssl rand -base64 32)
TRUSTED_HOSTS=localhost,127.0.0.1
REQUIRE_EMAIL_VERIFICATION=true
DB_PASSWORD=$(alea 16)
REDIS_PASSWORD=$(alea 16)
PASSPORT_PRIVATE_KEY="$(awk 'BEGIN{ORS="\\n"}{print}' "$tmp/k")"
PASSPORT_PUBLIC_KEY="$(awk 'BEGIN{ORS="\\n"}{print}' "$tmp/p")"
MAIL_MAILER=log
EZIOM_ADMIN_EMAIL=admin@exemple.fr
EZIOM_ADMIN_NAME="Admin Test"
EZIOM_ADMIN_PASSWORD=MotDePasseDeTest-2026
EZIOM_WORKSPACE_NAME="Société Test"
EZIOM_GABARIT=devis-jalons
RESTIC_REPOSITORY=s3:http://minio:9000/sauvegardes/test
RESTIC_PASSWORD=$(alea 24)
BACKUP_S3_ACCESS_KEY=minio$(alea 4)
BACKUP_S3_SECRET_KEY=$(alea 16)
EOT
    rm -rf "$tmp"
fi

dc() { docker compose -p "$projet" --env-file "$env_file" -f "$ici/../dokploy/docker-compose.yml" -f "$ici/compose.local.yml" "$@"; }

case "${1:-up}" in
    up) dc up -d --wait --wait-timeout 300 ;;
    down) dc down ;;
    detruire)
        read -r -p "Supprimer les volumes de $projet (base, fichiers, sauvegardes MinIO) ? Taper oui : " r
        [ "$r" = oui ] && dc down -v ;;
    compose) shift; dc "$@" ;;
    *) echo "commande inconnue"; exit 2 ;;
esac

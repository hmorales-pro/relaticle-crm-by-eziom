#!/usr/bin/env bash
# Génère le fichier de variables d'une nouvelle instance client, à coller dans l'onglet Environment de Dokploy.
# Tous les secrets sont tirés au hasard ici ; le fichier produit ne doit JAMAIS entrer dans un dépôt git.
#
# Usage :
#   eziom/scripts/nouvelle-instance.sh --client acme --domaine crm.acme.fr --admin jeanne@acme.fr \
#       [--nom "Jeanne Martin"] [--espace "Acme"] [--gabarit standard] [--version v3.14.1-eziom.1] \
#       [--bucket eziom-sauvegardes] [--sortie ~/.eziom/instances]
set -euo pipefail

client="" domaine="" admin="" nom="" espace="" gabarit="standard" version="" bucket="eziom-sauvegardes"
sortie="${HOME}/.eziom/instances"
s3_endpoint="${EZIOM_S3_ENDPOINT:-https://s3.gra.io.cloud.ovh.net}"

while [ $# -gt 0 ]; do
    case "$1" in
        --client) client="$2"; shift ;;
        --domaine) domaine="$2"; shift ;;
        --admin) admin="$2"; shift ;;
        --nom) nom="$2"; shift ;;
        --espace) espace="$2"; shift ;;
        --gabarit) gabarit="$2"; shift ;;
        --version) version="$2"; shift ;;
        --bucket) bucket="$2"; shift ;;
        --sortie) sortie="$2"; shift ;;
        -h|--help) sed -n '2,9p' "$0"; exit 0 ;;
        *) echo "option inconnue : $1" >&2; exit 2 ;;
    esac
    shift
done

[[ "$client" =~ ^[a-z0-9][a-z0-9-]{1,40}$ ]] || { echo "--client : identifiant court en minuscules (ex. acme)" >&2; exit 2; }
[[ "$domaine" =~ ^[a-z0-9.-]+\.[a-z]{2,}$ ]] || { echo "--domaine : nom de domaine (ex. crm.acme.fr)" >&2; exit 2; }
[[ "$admin" =~ ^[^@[:space:]]+@[^@[:space:]]+\.[a-z]{2,}$ ]] || { echo "--admin : adresse e-mail du premier administrateur" >&2; exit 2; }

if [ -z "$version" ]; then
    version=$(git -C "$(dirname "$0")/../.." describe --tags --abbrev=0 --match 'v*-eziom.*' 2>/dev/null || true)
    [ -n "$version" ] || { echo "--version : aucune étiquette v*-eziom.* trouvée, préciser la version d'image" >&2; exit 2; }
fi

mkdir -p "$sortie"
chmod 700 "$sortie"
fichier="$sortie/${client}.env"
[ ! -e "$fichier" ] || { echo "$fichier existe déjà : refus d'écraser les secrets d'une instance existante." >&2; exit 1; }

alea() { openssl rand -base64 48 | tr -dc 'A-Za-z0-9' | head -c "$1"; }

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
openssl genrsa -out "$tmp/prive.pem" 4096 2>/dev/null
openssl rsa -in "$tmp/prive.pem" -pubout -out "$tmp/public.pem" 2>/dev/null
# Clés PEM sur une ligne : Docker Compose rétablit les « \n » dans une valeur entre guillemets doubles.
pem_ligne() { awk 'BEGIN{ORS="\\n"} {print}' "$1"; }

umask 077
cat > "$fichier" <<EOF
# Instance ${client} générée le $(date -Iseconds). À coller dans Dokploy > projet ${client} > Compose > Environment.
# Conserver une copie de ce fichier dans le coffre-fort Eziom : sans RESTIC_PASSWORD, les sauvegardes sont illisibles.
EZIOM_VERSION=${version}
EZIOM_INSTANCE=${client}
APP_NAME="${espace:-CRM}"
APP_URL=https://${domaine}
APP_KEY=base64:$(openssl rand -base64 32)
APP_LOCALE=fr
TRUSTED_HOSTS=localhost,${domaine}
PASSKEYS_USER_HANDLE_SECRET=$(openssl rand -base64 32)
DB_PASSWORD=$(alea 40)
REDIS_PASSWORD=$(alea 40)
PASSPORT_PRIVATE_KEY="$(pem_ligne "$tmp/prive.pem")"
PASSPORT_PUBLIC_KEY="$(pem_ligne "$tmp/public.pem")"

EZIOM_ADMIN_EMAIL=${admin}
EZIOM_ADMIN_NAME="${nom}"
EZIOM_WORKSPACE_NAME="${espace:-CRM}"
EZIOM_GABARIT=${gabarit}
# Laisser vide : un mot de passe est généré et affiché une seule fois dans les journaux du premier démarrage.
EZIOM_ADMIN_PASSWORD=

# SMTP obligatoire (vérification des e-mails, invitations, mots de passe oubliés).
MAIL_HOST=ssl0.ovh.net
MAIL_PORT=587
MAIL_ENCRYPTION=tls
MAIL_USERNAME=
MAIL_PASSWORD=
MAIL_FROM_ADDRESS=crm@${domaine#crm.}
MAIL_FROM_NAME="${espace:-CRM}"

# Sauvegardes : bucket OVH Object Storage distinct du serveur, une clé d'accès par client si possible.
RESTIC_REPOSITORY=s3:${s3_endpoint}/${bucket}/${client}
RESTIC_PASSWORD=$(alea 48)
BACKUP_S3_ACCESS_KEY=
BACKUP_S3_SECRET_KEY=
BACKUP_S3_REGION=gra
BACKUP_HEURE=03:15
BACKUP_ALERTE_URL=
EOF

echo "Fichier créé : $fichier"
echo "À compléter : MAIL_USERNAME, MAIL_PASSWORD, BACKUP_S3_ACCESS_KEY, BACKUP_S3_SECRET_KEY."
echo "Étapes suivantes : eziom/docs/nouvelle-instance.md"

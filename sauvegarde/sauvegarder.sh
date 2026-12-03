#!/bin/sh
# Une sauvegarde complète : base (pg_dump format custom) + fichiers envoyés (volume storage), puis rétention.
set -eu
: "${INSTANCE:=crm}"
: "${BACKUP_RETENTION:=--keep-daily 14 --keep-weekly 8 --keep-monthly 12}"
debut=$(date +%s)

alerte() {
    echo "[sauvegarde] ÉCHEC : $1" >&2
    if [ -n "${BACKUP_ALERTE_URL:-}" ]; then
        curl -fsS -m 10 -X POST --data-urlencode "message=Sauvegarde ${INSTANCE} en échec : $1" "$BACKUP_ALERTE_URL" >/dev/null || true
    fi
    exit 1
}

echo "[sauvegarde] $(date -Iseconds) base ${PGDATABASE}..."
# Le dump passe par un fichier vérifié : un pg_dump en échec ne doit jamais produire d'instantané vide.
dump=$(mktemp /tmp/base.XXXXXX)
trap 'rm -f "$dump"' EXIT
pg_dump -Fc --no-owner --no-privileges -f "$dump" || alerte "pg_dump"
pg_restore --list "$dump" >/dev/null || alerte "dump illisible"
restic backup --stdin --stdin-filename "${INSTANCE}.dump" --tag base --tag "$INSTANCE" --host "$INSTANCE" -q < "$dump" \
    || alerte "envoi de la base vers restic"
rm -f "$dump"

echo "[sauvegarde] fichiers..."
restic backup /data/storage --tag fichiers --tag "$INSTANCE" --host "$INSTANCE" -q || alerte "envoi des fichiers"

echo "[sauvegarde] rétention : $BACKUP_RETENTION"
# shellcheck disable=SC2086
restic forget --host "$INSTANCE" --group-by host,tags $BACKUP_RETENTION --prune -q || alerte "rétention"

# Vérifie chaque jour un échantillon des données envoyées (5 %), la structure complète une fois par semaine.
if [ "$(date +%u)" = "7" ]; then restic check -q || alerte "contrôle restic"; else restic check --read-data-subset=5% -q || alerte "contrôle restic"; fi

date +%s > /var/lib/sauvegarde/derniere-reussite
echo "[sauvegarde] terminée en $(( $(date +%s) - debut )) s"

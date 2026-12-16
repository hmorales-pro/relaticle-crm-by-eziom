#!/bin/sh
# Restaure une sauvegarde restic. Action destructrice : exige --confirmer.
#   restaurer --lister                       liste les instantanés
#   restaurer --confirmer [--instantane ID]  restaure la base ET les fichiers (dernier instantané par défaut)
#   restaurer --confirmer --base-seule | --fichiers-seuls
# Les fichiers sont restaurés dans /restauration/storage : le conteneur doit monter le volume storage en écriture
# à cet endroit (voir eziom/docs/runbook.md, procédure de restauration).
set -eu
: "${INSTANCE:=crm}"
confirmer=0; instantane=latest; base=1; fichiers=1
while [ $# -gt 0 ]; do
    case "$1" in
        --lister) restic snapshots --host "$INSTANCE"; exit 0 ;;
        --confirmer) confirmer=1 ;;
        --instantane) instantane="$2"; shift ;;
        --base-seule) fichiers=0 ;;
        --fichiers-seuls) base=0 ;;
        *) echo "option inconnue : $1"; exit 2 ;;
    esac
    shift
done
[ "$confirmer" = 1 ] || { echo "Refus : la restauration écrase la base et les fichiers. Relancer avec --confirmer."; exit 2; }

if [ "$base" = 1 ]; then
    id=$instantane
    [ "$id" = latest ] && id=$(restic snapshots --host "$INSTANCE" --tag base --latest 1 --json | sed -n 's/.*"short_id":"\([0-9a-f]*\)".*/\1/p' | tail -1)
    echo "[restauration] base depuis l'instantané $id..."
    restic dump "$id" "/${INSTANCE}.dump" > /tmp/restauration.dump
    pg_restore --list /tmp/restauration.dump >/dev/null || { echo "[restauration] dump illisible : base laissée intacte" >&2; rm -f /tmp/restauration.dump; exit 4; }
    # Base recréée à vide : --clean ne supprimerait que les objets du dump et laisserait les tables d'une version plus récente.
    psql -v ON_ERROR_STOP=1 -d postgres -c "DROP DATABASE IF EXISTS \"$PGDATABASE\" WITH (FORCE)" -c "CREATE DATABASE \"$PGDATABASE\" TEMPLATE template0"
    pg_restore --no-owner --no-privileges --single-transaction -d "$PGDATABASE" /tmp/restauration.dump
    rm -f /tmp/restauration.dump
fi

if [ "$fichiers" = 1 ]; then
    [ -d /restauration/storage ] || { echo "/restauration/storage non monté : fichiers non restaurés"; exit 3; }
    id=$instantane
    [ "$id" = latest ] && id=$(restic snapshots --host "$INSTANCE" --tag fichiers --latest 1 --json | sed -n 's/.*"short_id":"\([0-9a-f]*\)".*/\1/p' | tail -1)
    echo "[restauration] fichiers depuis l'instantané $id..."
    rm -rf /tmp/restauration-fichiers && mkdir -p /tmp/restauration-fichiers
    restic restore "$id" --target /tmp/restauration-fichiers
    # Remplace le contenu du volume en gardant le propriétaire www-data (uid 33) de l'image applicative.
    find /restauration/storage -mindepth 1 -delete
    cp -a /tmp/restauration-fichiers/data/storage/. /restauration/storage/
    chown -R 33:33 /restauration/storage
    rm -rf /tmp/restauration-fichiers
fi
echo "[restauration] terminée"

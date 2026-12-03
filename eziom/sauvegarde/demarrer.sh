#!/bin/sh
# Initialise le dépôt restic si besoin, puis planifie une sauvegarde quotidienne à BACKUP_HEURE (HH:MM, heure de Paris).
set -eu
: "${BACKUP_HEURE:=03:15}"

if ! restic cat config >/dev/null 2>&1; then
    echo "[sauvegarde] dépôt restic absent : initialisation de $RESTIC_REPOSITORY"
    restic init
fi

heure=$(echo "${BACKUP_HEURE%%:*}" | sed 's/^0\([0-9]\)/\1/')
minute=$(echo "${BACKUP_HEURE##*:}" | sed 's/^0\([0-9]\)/\1/')
mkdir -p /etc/crontabs /var/lib/sauvegarde
# crond ne transmet pas l'environnement : on le fige dans un fichier lisible par root seul.
export -p | grep -E 'PG|RESTIC|AWS|BACKUP|INSTANCE|TZ' > /var/lib/sauvegarde/env
chmod 600 /var/lib/sauvegarde/env
echo "$minute $heure * * * . /var/lib/sauvegarde/env; /usr/local/bin/sauvegarder >> /proc/1/fd/1 2>&1" > /etc/crontabs/root
echo "[sauvegarde] planifiée chaque jour à ${BACKUP_HEURE} (${TZ})"
exec crond -f -l 8
